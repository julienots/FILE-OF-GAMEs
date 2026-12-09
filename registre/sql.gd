extends RefCounted
## Le Registre (Claude) : analyse lexicale et syntaxique du SQL.
## parse(texte) -> {"stmts": [...], "error": ""}. Chaque instruction et chaque expression est un
## dictionnaire (champ "k" pour le genre). Paramètres « ? » numérotés dans l'ordre d'apparition.

var toks := []
var pos := 0
var err := ""
var nparam := 0
var src := ""

const KEYWORDS := ["SELECT", "FROM", "WHERE", "GROUP", "BY", "HAVING", "ORDER", "LIMIT", "OFFSET",
	"INSERT", "INTO", "VALUES", "UPDATE", "SET", "DELETE", "CREATE", "TABLE", "INDEX", "ON", "AND",
	"OR", "NOT", "NULL", "IS", "IN", "LIKE", "BETWEEN", "ASC", "DESC", "DISTINCT", "AS", "BEGIN",
	"COMMIT", "ROLLBACK", "END", "TRANSACTION", "CASE", "WHEN", "THEN", "ELSE", "PRIMARY", "KEY",
	"IF", "EXISTS", "ALL", "PRAGMA", "DROP", "UNIQUE"]

static func parse(text: String) -> Dictionary:
	var p = load("res://registre/sql.gd").new()
	return p._run(text)

func _run(text: String) -> Dictionary:
	src = text
	_lex(text)
	var stmts := []
	while err == "" and pos < toks.size():
		if _accept_op(";"):
			continue
		var s := _statement()
		if err != "":
			break
		stmts.append(s)
		if pos < toks.size() and not _accept_op(";"):
			_fail("« ; » attendu")
	return {"stmts": stmts, "error": err, "params": nparam}

# ---------------- Lexique ----------------

func _lex(s: String) -> void:
	var i := 0
	var n := s.length()
	while i < n and err == "":
		var c := s[i]
		if c == " " or c == "\t" or c == "\n" or c == "\r":
			i += 1
		elif c == "-" and i + 1 < n and s[i + 1] == "-":
			while i < n and s[i] != "\n":
				i += 1
		elif _is_digit(c) or (c == "." and i + 1 < n and _is_digit(s[i + 1])):
			var j := i
			var real := false
			while j < n and _is_digit(s[j]):
				j += 1
			if j < n and s[j] == ".":
				real = true
				j += 1
				while j < n and _is_digit(s[j]):
					j += 1
			if j < n and (s[j] == "e" or s[j] == "E"):
				var k := j + 1
				if k < n and (s[k] == "+" or s[k] == "-"):
					k += 1
				if k < n and _is_digit(s[k]):
					real = true
					j = k
					while j < n and _is_digit(s[j]):
						j += 1
			var t := s.substr(i, j - i)
			var v
			if real:
				v = t.to_float()
			else:
				var d := t.lstrip("0")
				if d.length() > 19 or (d.length() == 19 and d > "9223372036854775807"):
					v = t.to_float()
				else:
					v = t.to_int()
			toks.append({"t": "num", "v": v, "s": t})
			i = j
		elif c == "'":
			var j := i + 1
			var out := ""
			while true:
				if j >= n:
					_fail("texte non terminé")
					return
				if s[j] == "'":
					if j + 1 < n and s[j + 1] == "'":
						out += "'"
						j += 2
						continue
					break
				out += s[j]
				j += 1
			toks.append({"t": "str", "v": out})
			i = j + 1
		elif c == "\"" or c == "`" or c == "[":
			var close := "]" if c == "[" else c
			var j := s.find(close, i + 1)
			if j < 0:
				_fail("identifiant non terminé")
				return
			toks.append({"t": "id", "v": s.substr(i + 1, j - i - 1), "q": true})
			i = j + 1
		elif _is_alpha(c):
			var j := i
			while j < n and (_is_alpha(s[j]) or _is_digit(s[j])):
				j += 1
			toks.append({"t": "id", "v": s.substr(i, j - i), "q": false})
			i = j
		elif c == "?":
			toks.append({"t": "param"})
			i += 1
		else:
			var two := s.substr(i, 2)
			if two in ["<=", ">=", "<>", "!=", "==", "||"]:
				toks.append({"t": "op", "v": two})
				i += 2
			elif c in ["(", ")", ",", ";", "*", "+", "-", "/", "%", "=", "<", ">", "."]:
				toks.append({"t": "op", "v": c})
				i += 1
			else:
				_fail("caractère inattendu « %s »" % c)

static func _is_digit(c: String) -> bool:
	return c >= "0" and c <= "9"

static func _is_alpha(c: String) -> bool:
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or c == "_" or c.unicode_at(0) > 127

# ---------------- Outils ----------------

func _fail(m: String) -> void:
	if err == "":
		var near := ""
		if pos < toks.size():
			var t: Dictionary = toks[pos]
			near = " près de « %s »" % str(t.get("v", t.t))
		err = m + near

func _peek(o := 0) -> Dictionary:
	return toks[pos + o] if pos + o < toks.size() else {"t": "eof"}

func _is_kw(w: String, o := 0) -> bool:
	var t := _peek(o)
	return t.t == "id" and not t.q and (t.v as String).to_upper() == w

func _accept_kw(w: String) -> bool:
	if _is_kw(w):
		pos += 1
		return true
	return false

func _expect_kw(w: String) -> void:
	if not _accept_kw(w):
		_fail("%s attendu" % w)

func _is_op(o: String, k := 0) -> bool:
	var t := _peek(k)
	return t.t == "op" and t.v == o

func _accept_op(o: String) -> bool:
	if _is_op(o):
		pos += 1
		return true
	return false

func _expect_op(o: String) -> void:
	if not _accept_op(o):
		_fail("« %s » attendu" % o)

func _ident() -> String:
	var t := _peek()
	if t.t == "id" and (t.q or not ((t.v as String).to_upper() in KEYWORDS)):
		pos += 1
		return t.v
	_fail("nom attendu")
	return ""

# ---------------- Instructions ----------------

func _statement() -> Dictionary:
	if _accept_kw("SELECT"):
		return _select()
	if _accept_kw("INSERT"):
		return _insert()
	if _accept_kw("UPDATE"):
		return _update()
	if _accept_kw("DELETE"):
		_expect_kw("FROM")
		var t := _ident()
		var w = null
		if _accept_kw("WHERE"):
			w = _expr()
		return {"k": "delete", "table": t, "where": w}
	if _accept_kw("CREATE"):
		var unique := _accept_kw("UNIQUE")
		if _accept_kw("TABLE"):
			if unique:
				_fail("UNIQUE TABLE n'existe pas")
			return _create_table()
		if _accept_kw("INDEX"):
			return _create_index(unique)
		_fail("TABLE ou INDEX attendu")
		return {}
	if _accept_kw("DROP"):
		var what := "table" if _accept_kw("TABLE") else ""
		if what == "" and _accept_kw("INDEX"):
			what = "index"
		if what == "":
			_fail("TABLE ou INDEX attendu")
		var ife := false
		if _accept_kw("IF"):
			_expect_kw("EXISTS")
			ife = true
		return {"k": "drop", "what": what, "name": _ident(), "if_exists": ife}
	if _accept_kw("BEGIN"):
		_accept_kw("TRANSACTION")
		return {"k": "begin"}
	if _accept_kw("COMMIT") or _accept_kw("END"):
		_accept_kw("TRANSACTION")
		return {"k": "commit"}
	if _accept_kw("ROLLBACK"):
		_accept_kw("TRANSACTION")
		return {"k": "rollback"}
	if _accept_kw("PRAGMA"):
		var name := _ident().to_lower()
		var val = null
		if _accept_op("="):
			val = _expr()
		return {"k": "pragma", "name": name, "value": val}
	_fail("instruction inconnue")
	return {}

func _if_not_exists() -> bool:
	if _accept_kw("IF"):
		_expect_kw("NOT")
		_expect_kw("EXISTS")
		return true
	return false

func _create_table() -> Dictionary:
	var ine := _if_not_exists()
	var name := _ident()
	_expect_op("(")
	var cols := []
	while err == "":
		var col := {"name": _ident(), "type": "", "pk": false, "notnull": false}
		var words := PackedStringArray()
		while _peek().t == "id" and not _is_kw("PRIMARY") and not _is_kw("NOT") and not _is_kw("UNIQUE") and not _is_kw("NULL"):
			words.append(_peek().v)
			pos += 1
		if _accept_op("("):   # VARCHAR(20)
			while err == "" and not _accept_op(")"):
				pos += 1
		col.type = " ".join(words)
		while err == "":
			if _accept_kw("PRIMARY"):
				_expect_kw("KEY")
				col.pk = true
				if _accept_kw("ASC") or _accept_kw("DESC"):
					pass
			elif _accept_kw("NOT"):
				_expect_kw("NULL")
				col.notnull = true
			elif _accept_kw("NULL"):
				pass
			else:
				break
		cols.append(col)
		if not _accept_op(","):
			break
	_expect_op(")")
	return {"k": "create_table", "name": name, "cols": cols, "if_not_exists": ine}

func _create_index(unique: bool) -> Dictionary:
	var ine := _if_not_exists()
	var name := _ident()
	_expect_kw("ON")
	var table := _ident()
	_expect_op("(")
	var cols := []
	while err == "":
		cols.append(_ident())
		if _accept_kw("ASC") or _accept_kw("DESC"):
			pass
		if not _accept_op(","):
			break
	_expect_op(")")
	return {"k": "create_index", "name": name, "table": table, "cols": cols, "unique": unique, "if_not_exists": ine}

func _insert() -> Dictionary:
	_expect_kw("INTO")
	var table := _ident()
	var cols = null
	if _accept_op("("):
		cols = []
		while err == "":
			cols.append(_ident())
			if not _accept_op(","):
				break
		_expect_op(")")
	_expect_kw("VALUES")
	var rows := []
	while err == "":
		_expect_op("(")
		var row := []
		while err == "":
			row.append(_expr())
			if not _accept_op(","):
				break
		_expect_op(")")
		rows.append(row)
		if not _accept_op(","):
			break
	return {"k": "insert", "table": table, "cols": cols, "rows": rows}

func _update() -> Dictionary:
	var table := _ident()
	_expect_kw("SET")
	var sets := []
	while err == "":
		var c := _ident()
		_expect_op("=")
		sets.append([c, _expr()])
		if not _accept_op(","):
			break
	var w = null
	if _accept_kw("WHERE"):
		w = _expr()
	return {"k": "update", "table": table, "sets": sets, "where": w}

func _select() -> Dictionary:
	var s := {"k": "select", "distinct": false, "cols": [], "from": null, "where": null,
		"group": [], "having": null, "order": [], "limit": null, "offset": null}
	if _accept_kw("DISTINCT"):
		s.distinct = true
	else:
		_accept_kw("ALL")
	while err == "":
		if _accept_op("*"):
			s.cols.append({"star": true})
		else:
			var start := pos
			var e := _expr()
			var text := _text_of(start, e)
			var alias := ""
			if _accept_kw("AS"):
				alias = _ident()
			elif _peek().t == "id" and (_peek().q or not ((_peek().v as String).to_upper() in KEYWORDS)):
				alias = _ident()
			s.cols.append({"expr": e, "alias": alias, "text": text})
		if not _accept_op(","):
			break
	if _accept_kw("FROM"):
		s.from = _ident()
	if _accept_kw("WHERE"):
		s.where = _expr()
	if _accept_kw("GROUP"):
		_expect_kw("BY")
		while err == "":
			s.group.append(_expr())
			if not _accept_op(","):
				break
		if _accept_kw("HAVING"):
			s.having = _expr()
	if _accept_kw("ORDER"):
		_expect_kw("BY")
		while err == "":
			var e := _expr()
			var desc := false
			if _accept_kw("DESC"):
				desc = true
			else:
				_accept_kw("ASC")
			s.order.append({"expr": e, "desc": desc})
			if not _accept_op(","):
				break
	if _accept_kw("LIMIT"):
		s.limit = _expr()
		if _accept_kw("OFFSET"):
			s.offset = _expr()
		elif _accept_op(","):   # LIMIT décalage, nombre
			s.offset = s.limit
			s.limit = _expr()
	return s

## Texte d'origine approximatif d'une colonne de résultat (nom de colonne affiché).
func _text_of(start: int, e: Dictionary) -> String:
	if e.k == "col":
		return e.name
	var parts := PackedStringArray()
	for i in range(start, pos):
		var t: Dictionary = toks[i]
		match t.t:
			"str": parts.append("'%s'" % t.v)
			"num": parts.append(t.s)
			"param": parts.append("?")
			_: parts.append(str(t.v))
	return " ".join(parts).replace("( ", "(").replace(" )", ")").replace(" ,", ",")

# ---------------- Expressions (précédence de SQLite) ----------------
# OR < AND < NOT < (= == != <> IS IN LIKE BETWEEN) < (< <= > >=) < (+ -) < (* / %) < || < unaire

func _expr() -> Dictionary:
	return _or()

func _or() -> Dictionary:
	var a := _and()
	while err == "" and _accept_kw("OR"):
		a = {"k": "bin", "op": "OR", "a": a, "b": _and()}
	return a

func _and() -> Dictionary:
	var a := _not()
	while err == "" and _accept_kw("AND"):
		a = {"k": "bin", "op": "AND", "a": a, "b": _not()}
	return a

func _not() -> Dictionary:
	if _accept_kw("NOT"):
		return {"k": "un", "op": "NOT", "a": _not()}
	return _equality()

func _equality() -> Dictionary:
	var a := _relational()
	while err == "":
		if _is_op("=") or _is_op("==") or _is_op("!=") or _is_op("<>"):
			var op: String = _peek().v
			pos += 1
			op = "=" if op == "==" else ("!=" if op == "<>" else op)
			a = {"k": "bin", "op": op, "a": a, "b": _relational()}
		elif _is_kw("IS"):
			pos += 1
			var neg := _accept_kw("NOT")
			a = {"k": "bin", "op": "ISNOT" if neg else "IS", "a": a, "b": _relational()}
		elif _is_kw("NOT") and (_is_kw("IN", 1) or _is_kw("LIKE", 1) or _is_kw("BETWEEN", 1) or _is_kw("NULL", 1)):
			pos += 1
			a = _postfix(a, true)
		elif _is_kw("IN") or _is_kw("LIKE") or _is_kw("BETWEEN"):
			a = _postfix(a, false)
		elif _is_kw("ISNULL") or _is_kw("NOTNULL"):
			var nn := _is_kw("NOTNULL")
			pos += 1
			a = {"k": "bin", "op": "ISNOT" if nn else "IS", "a": a, "b": {"k": "lit", "v": null}}
		else:
			break
	return a

func _postfix(a: Dictionary, neg: bool) -> Dictionary:
	if _accept_kw("IN"):
		_expect_op("(")
		var list := []
		if not _is_op(")"):
			while err == "":
				list.append(_expr())
				if not _accept_op(","):
					break
		_expect_op(")")
		return {"k": "in", "a": a, "list": list, "not": neg}
	if _accept_kw("LIKE"):
		return {"k": "like", "a": a, "b": _relational(), "not": neg}
	if _accept_kw("BETWEEN"):
		var lo := _relational()
		_expect_kw("AND")
		var hi := _relational()
		return {"k": "between", "a": a, "lo": lo, "hi": hi, "not": neg}
	if _accept_kw("NULL"):   # NOT NULL
		return {"k": "bin", "op": "ISNOT", "a": a, "b": {"k": "lit", "v": null}}
	_fail("IN, LIKE ou BETWEEN attendu")
	return a

func _relational() -> Dictionary:
	var a := _additive()
	while err == "" and (_is_op("<") or _is_op("<=") or _is_op(">") or _is_op(">=")):
		var op: String = _peek().v
		pos += 1
		a = {"k": "bin", "op": op, "a": a, "b": _additive()}
	return a

func _additive() -> Dictionary:
	var a := _multiplicative()
	while err == "" and (_is_op("+") or _is_op("-")):
		var op: String = _peek().v
		pos += 1
		a = {"k": "bin", "op": op, "a": a, "b": _multiplicative()}
	return a

func _multiplicative() -> Dictionary:
	var a := _concat()
	while err == "" and (_is_op("*") or _is_op("/") or _is_op("%")):
		var op: String = _peek().v
		pos += 1
		a = {"k": "bin", "op": op, "a": a, "b": _concat()}
	return a

func _concat() -> Dictionary:
	var a := _unary()
	while err == "" and _accept_op("||"):
		a = {"k": "bin", "op": "||", "a": a, "b": _unary()}
	return a

func _unary() -> Dictionary:
	if _accept_op("-"):
		var e := _unary()
		if e.k == "lit" and (typeof(e.v) == TYPE_INT or typeof(e.v) == TYPE_FLOAT) and not e.get("neg", false):
			# -9223372036854775808 est un entier valide
			if typeof(e.v) == TYPE_FLOAT and e.get("s", "") == "9223372036854775808":
				return {"k": "lit", "v": -9223372036854775807 - 1, "neg": true}
		return {"k": "un", "op": "-", "a": e}
	if _accept_op("+"):
		return {"k": "un", "op": "+", "a": _unary()}
	return _primary()

func _primary() -> Dictionary:
	var t := _peek()
	if err != "":
		return {"k": "lit", "v": null}
	match t.t:
		"num":
			pos += 1
			return {"k": "lit", "v": t.v, "s": t.s}
		"str":
			pos += 1
			return {"k": "lit", "v": t.v}
		"param":
			pos += 1
			nparam += 1
			return {"k": "param", "i": nparam - 1}
		"op":
			if _accept_op("("):
				var e := _expr()
				_expect_op(")")
				return e
		"id":
			var w := (t.v as String).to_upper()
			if not t.q:
				if w == "NULL":
					pos += 1
					return {"k": "lit", "v": null}
				if w == "CASE":
					pos += 1
					return _case()
			if not t.q and w in KEYWORDS:
				_fail("expression attendue")
				return {"k": "lit", "v": null}
			pos += 1
			if _accept_op("("):
				var f := {"k": "fn", "name": (t.v as String).to_lower(), "args": [], "star": false, "distinct": false}
				if _accept_op("*"):
					f.star = true
				elif not _is_op(")"):
					if _accept_kw("DISTINCT"):
						f.distinct = true
					while err == "":
						f.args.append(_expr())
						if not _accept_op(","):
							break
				_expect_op(")")
				return f
			if _accept_op("."):   # table.colonne
				return {"k": "col", "name": _ident(), "table": t.v}
			return {"k": "col", "name": t.v}
	_fail("expression attendue")
	return {"k": "lit", "v": null}

func _case() -> Dictionary:
	var base = null
	if not _is_kw("WHEN"):
		base = _expr()
	var whens := []
	while err == "" and _accept_kw("WHEN"):
		var w := _expr()
		_expect_kw("THEN")
		whens.append([w, _expr()])
	if whens.is_empty():
		_fail("WHEN attendu")
	var other = null
	if _accept_kw("ELSE"):
		other = _expr()
	_expect_kw("END")
	return {"k": "case", "base": base, "whens": whens, "else": other}
