extends RefCounted
## Le Registre (Claude) : épreuves.
##  - différentielles : rejoue les scénarios générés par oracle/generer.py et compare chaque
##    résultat à celui de SQLite ;
##  - plantages : coupe le courant à une écriture tirée au hasard pendant un COMMIT, rouvre la
##    base et vérifie qu'elle est exactement dans l'état d'avant ou d'après la transaction.
## Utilisé par tests/claude/registre_*_test.gd (CI) et par l'écran « Épreuves » sur téléphone.

const R = preload("res://registre/registre.gd")
const V = preload("res://registre/valeur.gd")
const Disque = preload("res://registre/disque.gd")
const CASES := "res://registre/epreuves/cas.json"

static func load_cases(path := CASES) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if typeof(d) == TYPE_DICTIONARY else {}

static func untag(v):
	if v == null:
		return null
	match v[0]:
		"i": return (v[1] as String).to_int()
		"r": return float(v[1])
	return v[1]

## lenient : 7 et 7.0 sont acceptés comme équivalents. Sert pour DISTINCT, GROUP BY et min()/max(),
## où le doublon renvoyé dépend de l'ordre de parcours (index ou table), que SQLite ne fixe pas.
static func same_value(a, b, lenient := false) -> bool:
	if typeof(a) != typeof(b):
		var na := typeof(a) == TYPE_INT or typeof(a) == TYPE_FLOAT
		var nb := typeof(b) == TYPE_INT or typeof(b) == TYPE_FLOAT
		return lenient and na and nb and V.cmp(a, b) == 0
	if typeof(a) == TYPE_FLOAT:
		if a == b:
			return true
		return absf(a - b) <= 1e-9 * maxf(1.0, maxf(absf(a), absf(b)))
	return a == b

static func _row_key(row: Array) -> String:
	var parts := PackedStringArray()
	for v in row:
		match typeof(v):
			TYPE_NIL: parts.append("N")
			TYPE_INT: parts.append("I%d" % v)
			TYPE_FLOAT: parts.append("R%.6f" % (0.0 if v == 0.0 else v))
			_: parts.append("T" + v)
	return "\u001f".join(parts)

static func same_rows(want: Array, got: Array, ordered: bool, lenient := false) -> bool:
	if want.size() != got.size():
		return false
	var a := want
	var b := got
	if not ordered:
		a = want.duplicate()
		b = got.duplicate()
		a.sort_custom(func(x, y): return _row_key(x) < _row_key(y))
		b.sort_custom(func(x, y): return _row_key(x) < _row_key(y))
	for i in a.size():
		var ra: Array = a[i]
		var rb: Array = b[i]
		if ra.size() != rb.size():
			return false
		for j in ra.size():
			if not same_value(ra[j], rb[j], lenient):
				return false
	return true

static func show(v) -> String:
	if v is Array:
		var parts := PackedStringArray()
		for x in v:
			parts.append(show(x))
		return "[" + ", ".join(parts) + "]"
	match typeof(v):
		TYPE_NIL: return "NULL"
		TYPE_STRING: return "'%s'" % v
		TYPE_FLOAT: return V.real_text(v)
	return str(v)

## Rejoue un scénario. Rouvre la base toutes les `reopen` instructions (hors transaction)
## pour vérifier que tout ce qui est validé est bien sur « disque ».
static func run_case(c: Dictionary, reopen := 40) -> Dictionary:
	var disk := Disque.Memoire.new()
	var db = R.en_memoire(disk)
	var passed := 0
	var fails := []
	var steps: Array = c.steps
	for i in steps.size():
		var st: Dictionary = steps[i]
		var r: Dictionary = db.exec(st.sql)
		var ok := true
		var want := ""
		var got := ""
		if st.has("error"):
			ok = not r.ok
			want = "erreur (%s)" % st.error
			got = "succès" if r.ok else "erreur (%s)" % r.error
		elif st.has("rows"):
			var rows := []
			for row in st.rows:
				var u := []
				for v in row:
					u.append(untag(v))
				rows.append(u)
			var sql_up := (st.sql as String).to_upper()
			ok = r.ok and same_rows(rows, r.rows, st.ordered, sql_up.contains("DISTINCT") or sql_up.contains("GROUP BY") or sql_up.contains("MIN(") or sql_up.contains("MAX("))
			want = show(rows)
			got = show(r.rows) if r.ok else "erreur (%s)" % r.error
		else:
			var verb := (st.sql as String).get_slice(" ", 0).to_upper()
			ok = r.ok and (not (verb in ["INSERT", "UPDATE", "DELETE"]) or int(st.changes) == r.changes)
			want = "succès, %d changement(s)" % int(st.changes)
			got = ("succès, %d changement(s)" % r.changes) if r.ok else "erreur (%s)" % r.error
		if ok:
			passed += 1
		else:
			fails.append({"seed": c.seed, "i": i, "sql": st.sql, "want": want, "got": got})
		if reopen > 0 and i % reopen == reopen - 1 and not db.explicit:
			db.close()
			db = R.en_memoire(disk)
			if db.error != "":
				fails.append({"seed": c.seed, "i": i, "sql": "(réouverture)", "want": "ok", "got": db.error})
				return {"passed": passed, "fails": fails, "total": steps.size()}
	var errs: Array = db.check()
	for e in errs:
		fails.append({"seed": c.seed, "i": steps.size(), "sql": "PRAGMA integrity_check", "want": "ok", "got": e})
	return {"passed": passed, "fails": fails, "total": steps.size()}

## Contenu complet de la base, pour comparer deux états.
static func dump(db) -> String:
	var out := PackedStringArray()
	var names: Array = db.tables.keys()
	names.sort()
	for n in names:
		var r: Dictionary = db.exec("SELECT rowid, * FROM %s ORDER BY rowid" % n)
		out.append("%s:%s" % [n, show(r.rows)])
	return "\n".join(out)

## Une épreuve de plantage : transactions aléatoires, coupure à une écriture au hasard.
## Renvoie "" si la base rouverte est intègre et dans l'état d'avant ou d'après la transaction.
static func crash_once(seed: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var disk := Disque.Memoire.new()
	disk.rng.seed = seed
	var db = R.en_memoire(disk)
	db.exec("CREATE TABLE journal (id INTEGER PRIMARY KEY, nuit INTEGER, texte TEXT, poids REAL)")
	db.exec("CREATE INDEX j_nuit ON journal(nuit)")
	db.exec("CREATE INDEX j_texte ON journal(texte)")
	for k in rng.randi_range(0, 6):
		_random_txn(db, rng)
	var before := dump(db)
	# transaction de la coupure : on la rejoue d'abord sur une copie pour connaître l'état d'après
	var probe_disk: Disque.Memoire = disk.snapshot()
	var probe = R.en_memoire(probe_disk)
	var rng_state := rng.state
	_random_txn(probe, rng)
	var after := dump(probe)
	var writes_needed: int = probe_disk.writes
	rng.state = rng_state   # la même transaction sera rejouée
	var cut := RandomNumberGenerator.new()
	cut.seed = seed * 7 + 1
	var budget := cut.randi_range(0, maxi(0, writes_needed))
	disk.writes = 0
	disk.budget = budget
	_random_txn(db, rng)
	var survived: Disque.Memoire = disk.snapshot()   # ce qui est sur le « disque » à la coupure
	var db2 = R.en_memoire(survived)
	if db2.error != "":
		return "graine %d : réouverture impossible (%s)" % [seed, db2.error]
	var errs: Array = db2.check()
	if not errs.is_empty():
		return "graine %d : intégrité %s" % [seed, str(errs)]
	var now := dump(db2)
	if now != before and now != after:
		if OS.get_environment("REGISTRE_DEBUG") != "":
			var k := 0
			while k < now.length() and k < before.length() and now[k] == before[k]:
				k += 1
			print("diff à ", k, "/", before.length(), " ", now.length(), "\nAVANT ", before.substr(maxi(0, k - 80), 200), "\nMAINTENANT ", now.substr(maxi(0, k - 80), 200))
		return "graine %d : état ni avant ni après la transaction (coupure à l'écriture %d/%d)" % [seed, budget, writes_needed]
	# la base reste utilisable
	var w: Dictionary = db2.exec("INSERT INTO journal (nuit, texte) VALUES (99, 'après')")
	if not w.ok:
		return "graine %d : écriture impossible après reprise (%s)" % [seed, w.error]
	return ""

static func _random_txn(db, rng: RandomNumberGenerator) -> void:
	db.exec("BEGIN")
	for k in rng.randi_range(1, 25):
		var roll := rng.randf()
		if roll < 0.6:
			db.exec("INSERT INTO journal (nuit, texte, poids) VALUES (?, ?, ?)",
				[rng.randi_range(0, 50), "veille %d %s" % [rng.randi_range(0, 999), "x".repeat(rng.randi_range(0, 200))], rng.randf() * 10.0])
		elif roll < 0.8:
			db.exec("UPDATE journal SET nuit = nuit + 1, texte = texte || '!' WHERE nuit = ?", [rng.randi_range(0, 50)])
		else:
			db.exec("DELETE FROM journal WHERE nuit < ?", [rng.randi_range(0, 8)])
	db.exec("COMMIT")
