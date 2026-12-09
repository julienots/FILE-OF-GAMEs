extends RefCounted
## Le Registre (Claude) : moteur SQL écrit de zéro pour les jeux Super Essence.
##
##   var db = Registre.ouvrir("partie.reg")            # user://registre/partie.reg
##   db.exec("CREATE TABLE IF NOT EXISTS veilleurs (id INTEGER PRIMARY KEY, nom TEXT, nuits INTEGER)")
##   db.exec("INSERT INTO veilleurs (nom, nuits) VALUES (?, ?)", ["Odile", 3])
##   var lignes = db.query("SELECT nom FROM veilleurs WHERE nuits > ?", [2])   # [{"nom": "Odile"}]
##
## exec() renvoie {ok, error, columns, rows, changes, plan, pages}. Chaque instruction hors
## transaction explicite est atomique et durable (journal d'annulation, voir pages.gd).
## Pile : valeur.gd (valeurs), disque.gd (stockage), pages.gd (pages + journal), arbre.gd (B+tree),
## sql.gd (analyse), ce fichier (catalogue, planification, exécution).

const V = preload("res://registre/valeur.gd")
const Sql = preload("res://registre/sql.gd")
const Pages = preload("res://registre/pages.gd")
const Arbre = preload("res://registre/arbre.gd")
const Disque = preload("res://registre/disque.gd")

const CATALOG_ROOT := 2
const AGGREGATES := ["count", "sum", "avg", "total", "min", "max", "group_concat"]

var pager
var tree
var disk
var error := ""            # erreur d'ouverture
var tables := {}           # nom en minuscules -> définition
var indexes := {}          # nom en minuscules -> définition
var explicit := false      # BEGIN en cours
var params := []
var _err := ""
var _plan := ""
var rng := RandomNumberGenerator.new()

# ---------------- Ouverture ----------------

## Ouvre (ou crée) un registre dans un dossier de user://.
static func ouvrir(fichier: String, dossier := "user://registre"):
	return open_on(Disque.Fichiers.new(dossier), fichier)

## Registre en mémoire (tests). disk : un Disque.Memoire existant pour rouvrir après un « plantage ».
static func en_memoire(d = null, fichier := "base.reg"):
	return open_on(d if d != null else Disque.Memoire.new(), fichier)

static func open_on(d, fichier: String):
	var db = load("res://registre/registre.gd").new()
	db._open(d, fichier)
	return db

func _open(d, fichier: String) -> void:
	disk = d
	pager = Pages.new()
	tree = Arbre.new(pager)
	error = pager.open(d, fichier)
	if error != "":
		return
	if pager.is_new():
		pager.begin()
		pager.allocate()           # page 1 : en-tête
		tree.create()              # page 2 : catalogue
		pager.commit()
	_load_schema()

func close() -> void:
	if explicit:
		pager.rollback()
		explicit = false
	if disk:
		disk.close()

## Vrai si l'ouverture a rejoué un journal (transaction interrompue annulée).
func recovered() -> bool:
	return pager != null and pager.recovered

# ---------------- API ----------------

func exec(sql: String, p := []) -> Dictionary:
	if error != "":
		return _fail("registre non ouvert : " + error)
	params = []
	for v in p:
		params.append(int(v) if typeof(v) == TYPE_BOOL else v)
	var parsed := Sql.parse(sql)
	if parsed.error != "":
		return _fail("syntaxe : " + parsed.error)
	if parsed.params > params.size():
		return _fail("%d paramètres attendus, %d fournis" % [parsed.params, params.size()])
	var res := _ok()
	for st in parsed.stmts:
		res = _run(st)
		if not res.ok:
			break
	return res

## Lignes sous forme de dictionnaires ; [] en cas d'erreur (voir push_error).
func query(sql: String, p := []) -> Array:
	var r := exec(sql, p)
	if not r.ok:
		push_error("registre: " + r.error)
		return []
	var out := []
	for row in r.rows:
		var d := {}
		for i in r.columns.size():
			d[r.columns[i]] = row[i]
		out.append(d)
	return out

func _ok(extra := {}) -> Dictionary:
	var r := {"ok": true, "error": "", "columns": [], "rows": [], "changes": 0, "plan": "", "pages": 0}
	r.merge(extra, true)
	return r

func _fail(m: String) -> Dictionary:
	return {"ok": false, "error": m, "columns": [], "rows": [], "changes": 0, "plan": "", "pages": 0}

func _run(st: Dictionary) -> Dictionary:
	match st.k:
		"begin":
			if explicit:
				return _fail("une transaction est déjà ouverte")
			pager.begin()
			explicit = true
			return _ok()
		"commit":
			if not explicit:
				return _fail("aucune transaction ouverte")
			pager.commit()
			explicit = false
			return _ok()
		"rollback":
			if not explicit:
				return _fail("aucune transaction ouverte")
			pager.rollback()
			explicit = false
			_load_schema()
			return _ok()
	if explicit:
		pager.stmt_begin()
	else:
		pager.begin()
	_err = ""
	_plan = ""
	pager.touched = 0
	var res := _dispatch(st)
	if _err != "" and res.ok:
		res = _fail(_err)
	if res.ok:
		if explicit:
			pager.stmt_end()
		else:
			pager.commit()
		res.plan = _plan
		res.pages = pager.touched
	else:
		if explicit:
			pager.stmt_rollback()
		else:
			pager.rollback()
		if st.k in ["create_table", "create_index", "drop"]:
			_load_schema()
	return res

func _dispatch(st: Dictionary) -> Dictionary:
	match st.k:
		"select": return _select(st)
		"insert": return _insert(st)
		"update": return _update(st)
		"delete": return _delete(st)
		"create_table": return _create_table(st)
		"create_index": return _create_index(st)
		"drop": return _drop(st)
		"pragma": return _pragma(st)
	return _fail("instruction non prise en charge")

# ---------------- Catalogue ----------------

func _load_schema() -> void:
	tables.clear()
	indexes.clear()
	var later := []
	for kv in tree.scan(CATALOG_ROOT):
		var v: Array = kv[1]
		var ast = str_to_var(v[3])
		if v[0] == "table":
			_define_table(ast, v[2])
		else:
			later.append([ast, v[2]])
	for x in later:
		_define_index(x[0], x[1])

func _define_table(ast: Dictionary, root: int) -> Dictionary:
	var t := {"name": ast.name, "key": (ast.name as String).to_lower(), "root": root, "cols": [],
		"colmap": {}, "pk": -1, "indexes": [], "ast": ast}
	for c in ast.cols:
		var col := {"name": c.name, "key": (c.name as String).to_lower(), "type": c.type,
			"aff": V.affinity_of(c.type), "notnull": c.notnull}
		t.colmap[col.key] = t.cols.size()
		if c.pk and (c.type as String).to_upper() == "INTEGER":
			t.pk = t.cols.size()
		t.cols.append(col)
	tables[t.key] = t
	return t

func _define_index(ast: Dictionary, root: int) -> void:
	var t: Dictionary = tables.get((ast.table as String).to_lower(), {})
	if t.is_empty():
		return
	var cols := []
	for c in ast.cols:
		cols.append(t.colmap[(c as String).to_lower()])
	var ix := {"name": ast.name, "key": (ast.name as String).to_lower(), "table": t.key, "root": root,
		"cols": cols, "unique": ast.unique, "ast": ast}
	indexes[ix.key] = ix
	t.indexes.append(ix)

func _catalog_put(name: String, kind: String, table: String, root: int, ast: Dictionary) -> void:
	tree.insert(CATALOG_ROOT, [name.to_lower()], [kind, table.to_lower(), root, var_to_str(ast)])

func _create_table(st: Dictionary) -> Dictionary:
	var key := (st.name as String).to_lower()
	if tables.has(key) or indexes.has(key):
		if st.if_not_exists and tables.has(key):
			return _ok()
		return _fail("la table %s existe déjà" % st.name)
	if key.begins_with("registre_"):
		return _fail("nom réservé : " + st.name)
	var seen := {}
	var npk := 0
	for c in st.cols:
		var ck := (c.name as String).to_lower()
		if seen.has(ck):
			return _fail("colonne en double : " + c.name)
		seen[ck] = true
		if c.pk:
			npk += 1
	if npk > 1:
		return _fail("une seule colonne PRIMARY KEY est prise en charge")
	var root: int = tree.create()
	_catalog_put(st.name, "table", st.name, root, st)
	var t := _define_table(st, root)
	for c in st.cols:
		if c.pk and (c.type as String).to_upper() != "INTEGER":
			var ast := {"k": "create_index", "name": "registre_auto_%s_%s" % [st.name, c.name],
				"table": st.name, "cols": [c.name], "unique": true, "if_not_exists": false}
			var r := _create_index(ast)
			if not r.ok:
				return r
	_plan = "CREATE TABLE %s (racine page %d)" % [t.name, root]
	return _ok()

func _create_index(st: Dictionary) -> Dictionary:
	var key := (st.name as String).to_lower()
	if indexes.has(key) or tables.has(key):
		if st.if_not_exists and indexes.has(key):
			return _ok()
		return _fail("l'index %s existe déjà" % st.name)
	var t: Dictionary = tables.get((st.table as String).to_lower(), {})
	if t.is_empty():
		return _fail("table inconnue : " + st.table)
	for c in st.cols:
		if not t.colmap.has((c as String).to_lower()):
			return _fail("colonne inconnue : " + c)
	var root: int = tree.create()
	_catalog_put(st.name, "index", st.table, root, st)
	_define_index(st, root)
	var ix: Dictionary = indexes[key]
	for kv in tree.scan(t.root):
		var e := _ix_key(ix, kv[1], kv[0][0])
		if ix.unique and _unique_clash(ix, e, kv[0][0]):
			return _fail("UNIQUE constraint failed: %s" % _ix_cols_text(t, ix))
		tree.insert(ix.root, e, [])
	return _ok()

func _drop(st: Dictionary) -> Dictionary:
	var key := (st.name as String).to_lower()
	if st.what == "table":
		if not tables.has(key):
			return _ok() if st.if_exists else _fail("table inconnue : " + st.name)
		for ix in tables[key].indexes:
			tree.remove(CATALOG_ROOT, [ix.key])
		tree.remove(CATALOG_ROOT, [key])
	else:
		if not indexes.has(key):
			return _ok() if st.if_exists else _fail("index inconnu : " + st.name)
		if key.begins_with("registre_auto_"):
			return _fail("index interne d'une clé primaire")
		tree.remove(CATALOG_ROOT, [key])
	# v1 : les pages libérées ne sont pas réutilisées.
	_load_schema()
	return _ok()

func _pragma(st: Dictionary) -> Dictionary:
	match st.name:
		"user_version":
			if st.value != null:
				pager.set_user_version(V.to_int(_ev(st.value, {})))
				return _ok()
			return _ok({"columns": ["user_version"], "rows": [[pager.user_version]]})
		"integrity_check":
			var errs := check()
			var rows := []
			for e in errs:
				rows.append([e])
			if rows.is_empty():
				rows.append(["ok"])
			return _ok({"columns": ["integrity_check"], "rows": rows})
		"page_count":
			return _ok({"columns": ["page_count"], "rows": [[pager.page_count]]})
	return _fail("PRAGMA inconnu : " + st.name)

## Vérification complète : structure de chaque arbre, et chaque index correspond à sa table.
func check() -> Array:
	var errs := []
	var stats := {}
	errs.append_array(tree.check(CATALOG_ROOT, stats))
	for k in tables:
		var t: Dictionary = tables[k]
		errs.append_array(tree.check(t.root, stats))
		var rows: Array = tree.scan(t.root)
		for ix in t.indexes:
			errs.append_array(tree.check(ix.root, stats))
			var want := []
			for kv in rows:
				want.append(_ix_key(ix, kv[1], kv[0][0]))
			want.sort_custom(func(a, b): return V.cmp_keys(a, b) < 0)
			var have := []
			for kv in tree.scan(ix.root):
				have.append(kv[0])
			if want.size() != have.size():
				errs.append("index %s : %d entrées pour %d lignes" % [ix.name, have.size(), want.size()])
			else:
				for i in want.size():
					if V.cmp_keys(want[i], have[i]) != 0:
						errs.append("index %s : entrée %d différente de la table" % [ix.name, i])
						break
	return errs

# ---------------- Écritures ----------------

func _ix_key(ix: Dictionary, row: Array, rowid: int) -> Array:
	var k := []
	for c in ix.cols:
		k.append(row[c])
	k.append(rowid)
	return k

func _ix_cols_text(t: Dictionary, ix: Dictionary) -> String:
	var names := PackedStringArray()
	for c in ix.cols:
		names.append("%s.%s" % [t.name, t.cols[c].name])
	return ", ".join(names)

func _unique_clash(ix: Dictionary, key: Array, rowid: int) -> bool:
	var vals := key.slice(0, key.size() - 1)
	for v in vals:
		if v == null:
			return false
	for kv in tree.scan(ix.root, vals, true, vals, true):
		if kv[0][kv[0].size() - 1] != rowid:
			return true
	return false

func _table(name: String) -> Dictionary:
	var t: Dictionary = tables.get(name.to_lower(), {})
	if t.is_empty():
		_err = "table inconnue : " + name
	return t

func _next_rowid(t: Dictionary) -> int:
	var last = tree.last_key(t.root)
	if last == null:
		return 1
	if last[0] >= V.INT_MAX:
		_err = "plus de rowid disponible"
		return 0
	return last[0] + 1

## Écrit une ligne (affinités déjà appliquées). rowid = null pour en choisir un.
func _write_row(t: Dictionary, row: Array, rowid, old = null) -> bool:
	for i in t.cols.size():
		if t.cols[i].notnull and row[i] == null and i != t.pk:
			_err = "NOT NULL constraint failed: %s.%s" % [t.name, t.cols[i].name]
			return false
	if t.pk >= 0:
		if row[t.pk] == null:
			if old != null:
				_err = "datatype mismatch"
				return false
			rowid = _next_rowid(t)
		elif typeof(row[t.pk]) != TYPE_INT:
			_err = "datatype mismatch"
			return false
		else:
			rowid = row[t.pk]
		row[t.pk] = rowid
	elif rowid == null:
		rowid = _next_rowid(t)
	if _err != "":
		return false
	if tree.cell_too_big([rowid], row):
		_err = "ligne trop longue (%d octets max)" % Arbre.MAX_CELL
		return false
	var old_rowid = old[0] if old != null else null
	if rowid != old_rowid and tree.find(t.root, [rowid]) != null:
		_err = "UNIQUE constraint failed: %s.%s" % [t.name, t.cols[t.pk].name if t.pk >= 0 else "rowid"]
		return false
	for ix in t.indexes:
		var k := _ix_key(ix, row, rowid)
		if tree.cell_too_big(k, []):
			_err = "valeur trop longue pour l'index " + ix.name
			return false
		if ix.unique and _unique_clash(ix, k, old_rowid if old_rowid != null else rowid):
			_err = "UNIQUE constraint failed: " + _ix_cols_text(t, ix)
			return false
	if old != null:
		for ix in t.indexes:
			tree.remove(ix.root, _ix_key(ix, old[1], old[0]))
		if rowid != old_rowid:
			tree.remove(t.root, [old_rowid])
	tree.insert(t.root, [rowid], row, true)
	for ix in t.indexes:
		tree.insert(ix.root, _ix_key(ix, row, rowid), [])
	return true

func _insert(st: Dictionary) -> Dictionary:
	var t := _table(st.table)
	if t.is_empty():
		return _fail(_err)
	var map := []
	if st.cols == null:
		for i in t.cols.size():
			map.append(i)
	else:
		for c in st.cols:
			var k := (c as String).to_lower()
			if not t.colmap.has(k):
				return _fail("la table %s n'a pas de colonne %s" % [t.name, c])
			map.append(t.colmap[k])
	var n := 0
	for exprs in st.rows:
		if exprs.size() != map.size():
			return _fail("%d valeurs pour %d colonnes" % [exprs.size(), map.size()])
		var row := []
		row.resize(t.cols.size())
		for i in map.size():
			var v = _ev(exprs[i], {})
			if _err != "":
				return _fail(_err)
			row[map[i]] = V.apply_affinity(v, t.cols[map[i]].aff)
		if not _write_row(t, row, null):
			return _fail(_err)
		n += 1
	return _ok({"changes": n})

func _update(st: Dictionary) -> Dictionary:
	var t := _table(st.table)
	if t.is_empty():
		return _fail(_err)
	var sets := []
	for s in st.sets:
		var k := (s[0] as String).to_lower()
		if not t.colmap.has(k):
			return _fail("colonne inconnue : " + s[0])
		sets.append([t.colmap[k], s[1]])
	if not _check_cols(st.where, t):
		return _fail(_err)
	for s in sets:
		if not _check_cols(s[1], t):
			return _fail(_err)
	var rows := _matching(t, st.where)
	if _err != "":
		return _fail(_err)
	rows.sort_custom(func(a, b): return a[0] < b[0])
	var n := 0
	for r in rows:
		var env := {"t": t, "rowid": r[0], "row": r[1]}
		var nr: Array = (r[1] as Array).duplicate()
		for s in sets:
			var v = _ev(s[1], env)
			if _err != "":
				return _fail(_err)
			nr[s[0]] = V.apply_affinity(v, t.cols[s[0]].aff)
		if not _write_row(t, nr, r[0], r):
			return _fail(_err)
		n += 1
	return _ok({"changes": n})

func _delete(st: Dictionary) -> Dictionary:
	var t := _table(st.table)
	if t.is_empty():
		return _fail(_err)
	if not _check_cols(st.where, t):
		return _fail(_err)
	var rows := _matching(t, st.where)
	if _err != "":
		return _fail(_err)
	for r in rows:
		for ix in t.indexes:
			tree.remove(ix.root, _ix_key(ix, r[1], r[0]))
		tree.remove(t.root, [r[0]])
	return _ok({"changes": rows.size()})

# ---------------- Planification ----------------

## Lignes [rowid, ligne] de t qui vérifient where (null = toutes).
func _matching(t: Dictionary, where) -> Array:
	var out := []
	for r in _candidates(t, where):
		if where != null:
			var ok = V.truth(_ev(where, {"t": t, "rowid": r[0], "row": r[1]}))
			if _err != "":
				return []
			if ok != true:
				continue
		out.append(r)
	return out

static func _conjuncts(e, out: Array) -> void:
	if e == null:
		return
	if e.k == "bin" and e.op == "AND":
		_conjuncts(e.a, out)
		_conjuncts(e.b, out)
	else:
		out.append(e)

func _is_rowid_name(t: Dictionary, k: String) -> bool:
	return (k == "rowid" or k == "oid" or k == "_rowid_") and not t.colmap.has(k)

## Colonne de t désignée par l'expression : indice, -2 pour rowid, -1 sinon.
func _col_of(t: Dictionary, e: Dictionary) -> int:
	if e.k != "col":
		return -1
	var k := (e.name as String).to_lower()
	if t.colmap.has(k):
		var i: int = t.colmap[k]
		return -2 if i == t.pk else i
	return -2 if _is_rowid_name(t, k) else -1

static func _constant(e) -> bool:
	if e == null:
		return true
	match e.k:
		"col": return false
		"lit", "param": return true
		"un": return _constant(e.a)
		"bin": return _constant(e.a) and _constant(e.b)
		"fn":
			if e.name in AGGREGATES or e.name == "random":
				return false
			for a in e.args:
				if not _constant(a):
					return false
			return true
	return false

const FLIP := {"=": "=", "<": ">", "<=": ">=", ">": "<", ">=": "<="}

func _candidates(t: Dictionary, where) -> Array:
	var conj := []
	_conjuncts(where, conj)
	# contraintes par cible : "r" (rowid) ou nom d'index (sur sa première colonne)
	var targets := {}
	for c in conj:
		var terms := []
		if c.k == "bin" and FLIP.has(c.op):
			terms.append([c.op, c.a, c.b])
		elif c.k == "between" and not c.not:
			terms.append([">=", c.a, c.lo])
			terms.append(["<=", c.a, c.hi])
		for tm in terms:
			var op: String = tm[0]
			var col := _col_of(t, tm[1])
			var other = tm[2]
			if col == -1 or not _constant(other):
				col = _col_of(t, tm[2])
				other = tm[1]
				op = FLIP[op]
				if col == -1 or not _constant(other):
					continue
			var v = _ev(other, {})
			if _err != "":
				return []
			var aff: int = V.AFF_INTEGER if col == -2 else t.cols[col].aff
			if aff in [V.AFF_INTEGER, V.AFF_REAL, V.AFF_NUMERIC]:
				if typeof(v) == TYPE_STRING:
					v = V.text_to_number(v)
			elif aff == V.AFF_TEXT and (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and other.k != "col":
				v = V.to_text(v)
			if v == null:
				_plan = "AUCUNE LIGNE (comparaison avec NULL)"
				return []
			var keys := []
			if col == -2:
				keys.append("r")
			else:
				for ix in t.indexes:
					if ix.cols[0] == col:
						keys.append(ix.key)
			for k in keys:
				var b: Dictionary = targets.get(k, {})
				if op == "=":
					b["eq"] = v
				elif op == ">" or op == ">=":
					if not b.has("lo"):
						b["lo"] = [v, op == ">="]
				elif not b.has("hi"):
					b["hi"] = [v, op == "<="]
				targets[k] = b
	var best := ""
	var score := 0
	for k in targets:
		var b: Dictionary = targets[k]
		var s := 6 if b.has("eq") else (2 if b.has("lo") and b.has("hi") else 1)
		if k == "r":
			s += 1
		if s > score:
			score = s
			best = k
	if best == "":
		_plan = "PARCOURS de %s" % t.name
		return _rows_of(tree.scan(t.root))
	var bd: Dictionary = targets[best]
	var lo = null
	var hi = null
	var lo_in := true
	var hi_in := true
	if bd.has("eq"):
		lo = [bd.eq]
		hi = [bd.eq]
	else:
		if bd.has("lo"):
			lo = [bd.lo[0]]
			lo_in = bd.lo[1]
		if bd.has("hi"):
			hi = [bd.hi[0]]
			hi_in = bd.hi[1]
	var how := "=" if bd.has("eq") else ("plage" if lo != null and hi != null else (">" if lo != null else "<"))
	if best == "r":
		_plan = "RECHERCHE dans %s par rowid (%s)" % [t.name, how]
		if lo == null:
			# un rowid est toujours un entier : rowid < x exclut les NULL et les textes d'eux-mêmes
			return _rows_of(tree.scan(t.root, null, true, hi, hi_in))
		return _rows_of(tree.scan(t.root, lo, lo_in, hi, hi_in))
	var ix: Dictionary = indexes[best]
	_plan = "RECHERCHE dans %s par l'index %s (%s)" % [t.name, ix.name, how]
	if lo == null:
		lo = [null]   # une borne haute seule exclut NULL : on démarre après les NULL
		lo_in = false
	var out := []
	for kv in tree.scan(ix.root, lo, lo_in, hi, hi_in):
		var rowid: int = kv[0][kv[0].size() - 1]
		var row = tree.find(t.root, [rowid])
		if row == null:
			_err = "index %s incohérent (rowid %d absent)" % [ix.name, rowid]
			return []
		out.append([rowid, row])
	return out

static func _rows_of(kvs: Array) -> Array:
	var out := []
	for kv in kvs:
		out.append([kv[0][0], kv[1]])
	return out

# ---------------- SELECT ----------------

static func _has_agg(e) -> bool:
	if e == null or typeof(e) != TYPE_DICTIONARY:
		return false
	match e.k:
		"fn":
			if e.name in AGGREGATES and (e.star or e.args.size() == 1 or e.name == "group_concat" or e.name == "count"):
				if not (e.name in ["min", "max"] and e.args.size() > 1):
					return true
			for a in e.args:
				if _has_agg(a):
					return true
		"un": return _has_agg(e.a)
		"bin": return _has_agg(e.a) or _has_agg(e.b)
		"in":
			if _has_agg(e.a):
				return true
			for x in e.list:
				if _has_agg(x):
					return true
		"like": return _has_agg(e.a) or _has_agg(e.b)
		"between": return _has_agg(e.a) or _has_agg(e.lo) or _has_agg(e.hi)
		"case":
			if _has_agg(e.base) or _has_agg(e.get("else")):
				return true
			for w in e.whens:
				if _has_agg(w[0]) or _has_agg(w[1]):
					return true
	return false

## Vérifie que les colonnes citées existent (t vide : aucune colonne permise).
func _check_cols(e, t: Dictionary, aliases := {}) -> bool:
	if e == null or typeof(e) != TYPE_DICTIONARY:
		return true
	match e.k:
		"col":
			var k := (e.name as String).to_lower()
			if aliases.has(k):
				return true
			if t.is_empty() or not (t.colmap.has(k) or _is_rowid_name(t, k)):
				_err = "colonne inconnue : " + e.name
				return false
			if e.has("table") and (e.table as String).to_lower() != t.key:
				_err = "table inconnue : " + e.table
				return false
			return true
		"un": return _check_cols(e.a, t, aliases)
		"bin": return _check_cols(e.a, t, aliases) and _check_cols(e.b, t, aliases)
		"like": return _check_cols(e.a, t, aliases) and _check_cols(e.b, t, aliases)
		"between": return _check_cols(e.a, t, aliases) and _check_cols(e.lo, t, aliases) and _check_cols(e.hi, t, aliases)
		"in":
			for x in e.list:
				if not _check_cols(x, t, aliases):
					return false
			return _check_cols(e.a, t, aliases)
		"fn":
			for a in e.args:
				if not _check_cols(a, t, aliases):
					return false
		"case":
			if not (_check_cols(e.base, t, aliases) and _check_cols(e.get("else"), t, aliases)):
				return false
			for w in e.whens:
				if not (_check_cols(w[0], t, aliases) and _check_cols(w[1], t, aliases)):
					return false
	return true

func _select(s: Dictionary) -> Dictionary:
	var t := {}
	if s.from != null:
		t = _table(s.from)
		if t.is_empty():
			return _fail(_err)
	var outs := []   # [expr, nom]
	for c in s.cols:
		if c.get("star", false):
			if t.is_empty():
				return _fail("SELECT * sans FROM")
			for col in t.cols:
				outs.append([{"k": "col", "name": col.name}, col.name])
		else:
			if not _check_cols(c.expr, t):
				return _fail(_err)
			outs.append([c.expr, c.alias if c.alias != "" else c.text])
	var aliases := {}
	for i in outs.size():
		aliases[(outs[i][1] as String).to_lower()] = i
	if not _check_cols(s.where, t):
		return _fail(_err)
	if _has_agg(s.where):
		return _fail("fonction d'agrégat interdite dans WHERE")
	var group := []
	for g in s.group:
		var num = _term_number(g)
		if num != null:
			if num < 1 or num > outs.size():
				return _fail("GROUP BY %d hors des colonnes (1 à %d)" % [num, outs.size()])
			g = outs[num - 1][0]
		group.append(g)
		if not _check_cols(g, t, aliases):
			return _fail(_err)
		if _has_agg(g):
			return _fail("fonction d'agrégat interdite dans GROUP BY")
	if not _check_cols(s.having, t, aliases):
		return _fail(_err)
	# ORDER BY : numéro de colonne, alias, ou expression
	var order := []
	for o in s.order:
		var e: Dictionary = o.expr
		var num = _term_number(e)
		if num != null:
			if num < 1 or num > outs.size():
				return _fail("ORDER BY %d hors des colonnes (1 à %d)" % [num, outs.size()])
			order.append([num - 1, o.desc])
		elif e.k == "col" and not e.has("table") and aliases.has((e.name as String).to_lower()):
			order.append([aliases[(e.name as String).to_lower()], o.desc])
		else:
			if not _check_cols(e, t):
				return _fail(_err)
			order.append([e, o.desc])
	var agg: bool = not s.group.is_empty() or s.having != null
	for o in outs:
		agg = agg or _has_agg(o[0])
	for o in order:
		agg = agg or (typeof(o[0]) == TYPE_DICTIONARY and _has_agg(o[0]))
	# lignes sources
	var envs := []
	if t.is_empty():
		_plan = "SANS TABLE"
		var env := {"t": t, "rowid": null, "row": []}
		if s.where == null or V.truth(_ev(s.where, env)) == true:
			envs.append(env)
	else:
		for r in _matching(t, s.where):
			envs.append({"t": t, "rowid": r[0], "row": r[1]})
	if _err != "":
		return _fail(_err)
	# groupes
	var units := []   # contextes d'évaluation des lignes de sortie
	if agg:
		var groups := {}
		var keys := []
		for env in envs:
			var kv := []
			for g in group:
				kv.append(_ev(_resolve_alias(g, outs, aliases), env))
			var gk := V.group_key(kv)
			if not groups.has(gk):
				groups[gk] = []
				keys.append(gk)
			groups[gk].append(env)
		if s.group.is_empty() and keys.is_empty():
			keys.append("")
			groups[""] = []
		# colonnes « nues » : première ligne du groupe, ou ligne du min()/max() s'il est seul (SQLite)
		var mm := []
		for o in outs:
			_minmax_nodes(o[0], mm)
		_minmax_nodes(s.having, mm)
		for o in order:
			if typeof(o[0]) == TYPE_DICTIONARY:
				_minmax_nodes(o[0], mm)
		for gk in keys:
			var members: Array = groups[gk]
			var rep: Dictionary = members[0] if not members.is_empty() else {"t": t, "rowid": null, "row": []}
			if mm.size() == 1 and members.size() > 1:
				var best = null
				for env in members:
					var v = _ev(mm[0].args[0], env)
					if v != null and (best == null or (V.cmp(v, best) < 0 if mm[0].name == "min" else V.cmp(v, best) > 0)):
						best = v
						rep = env
			var u := {"t": t, "rowid": rep.rowid, "row": rep.row, "group": members}
			if t.is_empty() == false and members.is_empty():
				var nulls := []
				nulls.resize(t.cols.size())
				u.row = nulls
			if s.having != null and V.truth(_ev(_resolve_alias(s.having, outs, aliases), u)) != true:
				continue
			units.append(u)
	else:
		units = envs
	if _err != "":
		return _fail(_err)
	# projection + clés de tri
	var rows := []
	for u in units:
		var vals := []
		for o in outs:
			vals.append(_ev(o[0], u))
		var sk := []
		for o in order:
			sk.append(vals[o[0]] if typeof(o[0]) == TYPE_INT else _ev(o[0], u))
		rows.append([vals, sk, rows.size()])
		if _err != "":
			return _fail(_err)
	if s.distinct:
		var seen := {}
		var kept := []
		for r in rows:
			var k := V.group_key(r[0])
			if not seen.has(k):
				seen[k] = true
				kept.append(r)
		rows = kept
	if not order.is_empty():
		rows.sort_custom(func(a, b):
			for i in order.size():
				var c := V.cmp(a[1][i], b[1][i])
				if c != 0:
					return (c > 0) if order[i][1] else (c < 0)
			return a[2] < b[2])
	var offset := 0
	var limit := -1
	if s.limit != null:
		limit = V.to_int(_ev(s.limit, {}))
		if s.offset != null:
			offset = maxi(0, V.to_int(_ev(s.offset, {})))
	var result := []
	for i in range(offset, rows.size()):
		if limit >= 0 and result.size() >= limit:
			break
		result.append(rows[i][0])
	var names := []
	for o in outs:
		names.append(o[1])
	return _ok({"columns": names, "rows": result})

## ORDER BY / GROUP BY : un entier constant (32 bits, signe compris) désigne une colonne de sortie.
static func _term_number(e: Dictionary):
	match e.k:
		"lit":
			if typeof(e.v) == TYPE_INT and e.v >= -2147483648 and e.v <= 2147483647:
				return e.v
		"un":
			if e.op == "-" or e.op == "+":
				var n = _term_number(e.a)
				if n != null:
					return -n if e.op == "-" else n
	return null

static func _minmax_nodes(e, out: Array) -> void:
	if e == null or typeof(e) != TYPE_DICTIONARY:
		return
	if e.k == "fn" and (e.name == "min" or e.name == "max") and e.args.size() == 1 and not e.star:
		out.append(e)
	for k in ["a", "b", "lo", "hi", "base", "else"]:
		if e.has(k) and typeof(e[k]) == TYPE_DICTIONARY:
			_minmax_nodes(e[k], out)
	for k in ["args", "list"]:
		if e.has(k):
			for x in e[k]:
				_minmax_nodes(x, out)
	if e.has("whens"):
		for w in e.whens:
			_minmax_nodes(w[0], out)
			_minmax_nodes(w[1], out)

## Dans GROUP BY / HAVING, un nom qui n'est pas une colonne peut désigner un alias de sortie.
func _resolve_alias(e: Dictionary, outs: Array, aliases: Dictionary) -> Dictionary:
	if e.k == "col" and not e.has("table"):
		var k := (e.name as String).to_lower()
		if aliases.has(k):
			return outs[aliases[k]][0]
	return e

# ---------------- Évaluation ----------------

func _aff(e: Dictionary, env: Dictionary) -> int:
	if e.k == "col" and env.has("t") and not (env.t as Dictionary).is_empty():
		var t: Dictionary = env.t
		var k := (e.name as String).to_lower()
		if t.colmap.has(k):
			return t.cols[t.colmap[k]].aff
		return V.AFF_INTEGER   # rowid
	return V.AFF_NONE

static func _numeric_aff(a: int) -> bool:
	return a == V.AFF_INTEGER or a == V.AFF_REAL or a == V.AFF_NUMERIC

## Conversions d'affinité avant comparaison (règles de SQLite).
func _coerce(a, b, fa: int, fb: int) -> Array:
	if _numeric_aff(fa) and not _numeric_aff(fb):
		if typeof(b) == TYPE_STRING:
			b = V.text_to_number(b)
	elif _numeric_aff(fb) and not _numeric_aff(fa):
		if typeof(a) == TYPE_STRING:
			a = V.text_to_number(a)
	elif fa == V.AFF_TEXT and fb == V.AFF_NONE:
		if typeof(b) == TYPE_INT or typeof(b) == TYPE_FLOAT:
			b = V.to_text(b)
	elif fb == V.AFF_TEXT and fa == V.AFF_NONE:
		if typeof(a) == TYPE_INT or typeof(a) == TYPE_FLOAT:
			a = V.to_text(a)
	return [a, b]

func _cmp_op(op: String, a, b):
	if op == "IS" or op == "ISNOT":
		var same := (a == null and b == null) or (a != null and b != null and V.cmp(a, b) == 0)
		return int(same == (op == "IS"))
	if a == null or b == null:
		return null
	var c := V.cmp(a, b)
	match op:
		"=": return int(c == 0)
		"!=": return int(c != 0)
		"<": return int(c < 0)
		"<=": return int(c <= 0)
		">": return int(c > 0)
		">=": return int(c >= 0)
	return null

func _ev(e: Dictionary, env: Dictionary):
	match e.k:
		"lit":
			return e.v
		"param":
			return params[e.i] if e.i < params.size() else null
		"col":
			var t: Dictionary = env.get("t", {})
			if t.is_empty():
				_err = "colonne inconnue : " + e.name
				return null
			var k := (e.name as String).to_lower()
			if t.colmap.has(k):
				return env.row[t.colmap[k]]
			return env.rowid
		"un":
			var a = _ev(e.a, env)
			match e.op:
				"NOT":
					var tv = V.truth(a)
					return null if tv == null else int(not tv)
				"-":
					if a == null:
						return null
					var n = V.to_number(a)
					if typeof(n) == TYPE_INT:
						return float(n) * -1.0 if n == V.INT_MIN else -n
					return -n
			return a
		"bin":
			return _bin(e, env)
		"between":
			var a = _ev(e.a, env)
			var lo = _ev(e.lo, env)
			var hi = _ev(e.hi, env)
			var fa := _aff(e.a, env)
			var p1 := _coerce(a, lo, fa, _aff(e.lo, env))
			var p2 := _coerce(a, hi, fa, _aff(e.hi, env))
			var r = _and3(V.truth(_cmp_op(">=", p1[0], p1[1])), V.truth(_cmp_op("<=", p2[0], p2[1])))
			if r == null:
				return null
			return int(r != e.not)
		"in":
			var a = _ev(e.a, env)
			if a == null:
				return null if not e.list.is_empty() else int(e.not)
			var fa := _aff(e.a, env)
			var saw_null := false
			for x in e.list:
				var v = _ev(x, env)
				if v == null:
					saw_null = true
					continue
				var p := _coerce(a, v, fa, _aff(x, env))
				if V.cmp(p[0], p[1]) == 0:
					return int(not e.not)
			if saw_null:
				return null
			return int(e.not)
		"like":
			var a = _ev(e.a, env)
			var b = _ev(e.b, env)
			if a == null or b == null:
				return null
			return int(_like(V.to_text(b), V.to_text(a)) != e.not)
		"fn":
			return _fn(e, env)
		"case":
			var base = null
			if e.base != null:
				base = _ev(e.base, env)
			for w in e.whens:
				var hit
				if e.base != null:
					var p := _coerce(base, _ev(w[0], env), _aff(e.base, env), _aff(w[0], env))
					hit = V.truth(_cmp_op("=", p[0], p[1]))
				else:
					hit = V.truth(_ev(w[0], env))
				if hit == true:
					return _ev(w[1], env)
			return _ev(e["else"], env) if e["else"] != null else null
	_err = "expression inconnue"
	return null

static func _and3(a, b):
	if a == false or b == false:
		return false
	if a == null or b == null:
		return null
	return true

static func _or3(a, b):
	if a == true or b == true:
		return true
	if a == null or b == null:
		return null
	return false

func _bin(e: Dictionary, env: Dictionary):
	var op: String = e.op
	if op == "AND" or op == "OR":
		var a = V.truth(_ev(e.a, env))
		var b = V.truth(_ev(e.b, env))
		var r = _and3(a, b) if op == "AND" else _or3(a, b)
		return null if r == null else int(r)
	var a = _ev(e.a, env)
	var b = _ev(e.b, env)
	match op:
		"=", "!=", "<", "<=", ">", ">=", "IS", "ISNOT":
			var p := _coerce(a, b, _aff(e.a, env), _aff(e.b, env))
			return _cmp_op(op, p[0], p[1])
		"||":
			if a == null or b == null:
				return null
			return V.to_text(a) + V.to_text(b)
	if a == null or b == null:
		return null
	return arith(op, V.to_number(a), V.to_number(b))

## Arithmétique de SQLite : entiers 64 bits, passage en réel au débordement, division par zéro = NULL.
static func arith(op: String, a, b):
	if typeof(a) == TYPE_INT and typeof(b) == TYPE_INT:
		match op:
			"+":
				var r: int = a + b
				if (a >= 0) == (b >= 0) and (r >= 0) != (a >= 0):
					return float(a) + float(b)
				return r
			"-":
				var r: int = a - b
				if (a >= 0) != (b >= 0) and (r >= 0) != (a >= 0):
					return float(a) - float(b)
				return r
			"*":
				if a == 0 or b == 0:
					return 0
				var r: int = a * b
				if (a == -1 and b == V.INT_MIN) or (b == -1 and a == V.INT_MIN) or r / b != a:
					return float(a) * float(b)
				return r
			"/":
				if b == 0:
					return null
				if a == V.INT_MIN and b == -1:
					return float(a) * -1.0
				return a / b
			"%":
				if b == 0:
					return null
				if b == -1:
					return 0
				return a % b
	var x := float(a)
	var y := float(b)
	var r := 0.0
	match op:
		"+": r = x + y
		"-": r = x - y
		"*": r = x * y
		"/":
			if y == 0.0:
				return null
			r = x / y
		"%":
			# chaque opérande est ramené à un entier ; un entier garde sa valeur exacte
			var ia: int = a if typeof(a) == TYPE_INT else V.to_int(x)
			var ib: int = b if typeof(b) == TYPE_INT else V.to_int(y)
			if ib == 0:
				return null
			if ib == -1:
				ib = 1
			r = float(ia % ib)
	if is_nan(r):
		return null
	return r

## LIKE : % et _ ; insensible à la casse pour l'ASCII (comme SQLite).
static func _like(pat: String, s: String) -> bool:
	return _like_at(V.ascii_case(pat, false), 0, V.ascii_case(s, false), 0)

static func _like_at(p: String, i: int, s: String, j: int) -> bool:
	while i < p.length():
		var c := p[i]
		if c == "%":
			while i < p.length() and p[i] == "%":
				i += 1
			if i == p.length():
				return true
			for k in range(j, s.length() + 1):
				if _like_at(p, i, s, k):
					return true
			return false
		if j >= s.length():
			return false
		if c != "_" and c != s[j]:
			return false
		i += 1
		j += 1
	return j == s.length()

func _fn(e: Dictionary, env: Dictionary):
	var name: String = e.name
	var nargs: int = e.args.size()
	var is_agg: bool = name in AGGREGATES and not (name in ["min", "max"] and nargs > 1)
	if is_agg:
		if not env.has("group"):
			_err = "fonction d'agrégat %s() mal placée" % name
			return null
		return _aggregate(e, env.group)
	var args := []
	for a in e.args:
		args.append(_ev(a, env))
	match name:
		"abs":
			if nargs != 1: return _argc(name)
			if args[0] == null: return null
			if typeof(args[0]) == TYPE_INT:
				if args[0] == V.INT_MIN:
					_err = "integer overflow"
					return null
				return absi(args[0])
			return absf(float(V.to_number(args[0])))   # texte et réel : résultat réel
		"length":
			if nargs != 1: return _argc(name)
			return null if args[0] == null else V.to_text(args[0]).length()
		"lower":
			if nargs != 1: return _argc(name)
			return null if args[0] == null else V.ascii_case(V.to_text(args[0]), false)
		"upper":
			if nargs != 1: return _argc(name)
			return null if args[0] == null else V.ascii_case(V.to_text(args[0]), true)
		"typeof":
			if nargs != 1: return _argc(name)
			return V.type_name(args[0])
		"coalesce", "ifnull":
			if nargs < 2 or (name == "ifnull" and nargs != 2): return _argc(name)
			for a in args:
				if a != null:
					return a
			return null
		"nullif":
			if nargs != 2: return _argc(name)
			var p := _coerce(args[0], args[1], _aff(e.args[0], env), _aff(e.args[1], env))
			if args[0] != null and args[1] != null and V.cmp(p[0], p[1]) == 0:
				return null
			return args[0]
		"min", "max":
			var best = null
			for a in args:
				if a == null:
					return null
				if best == null or (V.cmp(a, best) < 0 if name == "min" else V.cmp(a, best) > 0):
					best = a
			return best
		"substr", "substring":
			if nargs < 2 or nargs > 3: return _argc(name)
			if args[0] == null or args[1] == null or (nargs == 3 and args[2] == null): return null
			return _substr(V.to_text(args[0]), V.to_int(args[1]), V.to_int(args[2]) if nargs == 3 else 0x7fffffff)
		"trim":
			if nargs != 1: return _argc(name)
			return null if args[0] == null else V.to_text(args[0]).strip_edges()
		"round":
			if nargs < 1 or nargs > 2: return _argc(name)
			if args[0] == null: return null
			var d := V.to_int(args[1]) if nargs == 2 else 0
			var x := float(V.to_number(args[0]))
			var m := pow(10.0, clampi(d, 0, 15))
			return signf(x) * floor(absf(x) * m + 0.5) / m
		"random":
			return (rng.randi() << 31) ^ rng.randi()
		"instr":
			if nargs != 2: return _argc(name)
			if args[0] == null or args[1] == null: return null
			return V.to_text(args[0]).find(V.to_text(args[1])) + 1
		"replace":
			if nargs != 3: return _argc(name)
			if args[0] == null or args[1] == null: return null
			var needle := V.to_text(args[1])
			if needle == "": return args[0]
			if args[2] == null: return null
			return V.to_text(args[0]).replace(needle, V.to_text(args[2]))
	_err = "fonction inconnue : %s()" % name
	return null

func _argc(name: String):
	_err = "mauvais nombre d'arguments pour %s()" % name
	return null

## substr de SQLite (positions à partir de 1, négatives depuis la fin).
static func _substr(s: String, p1: int, p2: int) -> String:
	var n := s.length()
	var neg_len := p2 < 0
	if neg_len:
		p2 = -p2
	if p1 < 0:
		p1 += n
		if p1 < 0:
			p2 += p1
			p1 = 0
	elif p1 > 0:
		p1 -= 1
	elif p2 > 0:
		p2 -= 1
	if neg_len:
		p1 -= p2
		if p1 < 0:
			p2 += p1
			p1 = 0
	if p2 < 0:
		p2 = 0
	if p1 >= n:
		return ""
	return s.substr(p1, mini(p2, n - p1))

func _aggregate(e: Dictionary, group: Array):
	var name: String = e.name
	if e.star:
		if name != "count":
			_err = "%s(*) n'existe pas" % name
			return null
		return group.size()
	if e.args.is_empty() or (e.args.size() > 1 and name != "group_concat") or e.args.size() > 2:
		return _argc(name)
	var vals := []
	var seen := {}
	for env in group:
		var v = _ev(e.args[0], env)
		if v == null:
			continue
		if e.distinct:
			var k := V.group_key([v])
			if seen.has(k):
				continue
			seen[k] = true
		vals.append(v)
	match name:
		"count":
			return vals.size()
		"sum", "total", "avg":
			if vals.is_empty():
				return 0.0 if name == "total" else null
			var isum := 0
			var all_int := true
			var fsum := 0.0
			for v in vals:
				var n = V.to_number(v)
				if typeof(v) == TYPE_STRING:
					all_int = false
				fsum += float(n)
				if all_int and typeof(n) == TYPE_INT:
					var r = arith("+", isum, n)
					if typeof(r) == TYPE_FLOAT:
						if name == "sum":
							_err = "integer overflow"
							return null
						all_int = false
					else:
						isum = r
				else:
					all_int = false
			if name == "avg":
				return fsum / vals.size()
			if name == "total" or not all_int:
				return fsum
			return isum
		"min", "max":
			var best = null
			for v in vals:
				if best == null or (V.cmp(v, best) < 0 if name == "min" else V.cmp(v, best) > 0):
					best = v
			return best
		"group_concat":
			var sep := ","
			if e.args.size() == 2 and not group.is_empty():
				var sv = _ev(e.args[1], group[0])
				sep = "" if sv == null else V.to_text(sv)
			if vals.is_empty():
				return null
			var parts := PackedStringArray()
			for v in vals:
				parts.append(V.to_text(v))
			return sep.join(parts)
	return null
