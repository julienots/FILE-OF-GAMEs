extends RefCounted
## Le Registre (Claude) : valeurs SQL, comparaisons, affinités, encodage des enregistrements.
## Une valeur est null (NULL), int (INTEGER 64 bits), float (REAL) ou String (TEXT, UTF-8).
## Ordre de tri commun aux index et aux requêtes : NULL < nombres < textes (comme SQLite, collation BINARY).

const AFF_NONE := 0      # BLOB / aucune affinité
const AFF_TEXT := 1
const AFF_NUMERIC := 2
const AFF_INTEGER := 3
const AFF_REAL := 4

const INT_MAX := 9223372036854775807
const INT_MIN := -9223372036854775807 - 1

static var _num_re: RegEx
static var _int_re: RegEx

static func _res() -> void:
	if _num_re == null:
		_num_re = RegEx.create_from_string("^[+-]?([0-9]+(\\.[0-9]*)?|\\.[0-9]+)([eE][+-]?[0-9]+)?$")
		_int_re = RegEx.create_from_string("^[+-]?[0-9]+$")

static func rank(v) -> int:
	match typeof(v):
		TYPE_NIL: return 0
		TYPE_INT, TYPE_FLOAT: return 1
	return 2

## -1, 0, 1. Les entiers et les réels se comparent numériquement (1 = 1.0).
static func cmp(a, b) -> int:
	var ra := rank(a)
	var rb := rank(b)
	if ra != rb:
		return -1 if ra < rb else 1
	if ra == 0:
		return 0
	var ta := typeof(a)
	var tb := typeof(b)
	if ta != tb and ra == 1:
		# entier contre réel : comparaison exacte (un int64 ne tient pas toujours dans un double)
		return _int_float_cmp(a, b) if ta == TYPE_INT else -_int_float_cmp(b, a)
	if a < b:
		return -1
	if a > b:
		return 1
	return 0

static func _int_float_cmp(i: int, f: float) -> int:
	if is_nan(f):
		return 1
	if f < -9223372036854775808.0:
		return 1
	if f >= 9223372036854775808.0:
		return -1
	var fi := int(floor(f))
	if i < fi:
		return -1
	if i > fi:
		return 1
	return 0 if f == floor(f) else -1

## Compare deux clés (tableaux de valeurs). Une clé préfixe d'une autre est plus petite.
static func cmp_keys(a: Array, b: Array) -> int:
	var n := mini(a.size(), b.size())
	for i in n:
		var c := cmp(a[i], b[i])
		if c != 0:
			return c
	return signi(a.size() - b.size())

## Compare seulement les len(b) premières valeurs de a (recherche par préfixe dans un index).
static func cmp_prefix(a: Array, b: Array) -> int:
	var n := mini(a.size(), b.size())
	for i in n:
		var c := cmp(a[i], b[i])
		if c != 0:
			return c
	return 0 if a.size() >= b.size() else -1

static func affinity_of(decl: String) -> int:
	var t := decl.to_upper()
	if t.contains("INT"):
		return AFF_INTEGER
	if t.contains("CHAR") or t.contains("CLOB") or t.contains("TEXT"):
		return AFF_TEXT
	if t == "" or t.contains("BLOB"):
		return AFF_NONE
	if t.contains("REAL") or t.contains("FLOA") or t.contains("DOUB"):
		return AFF_REAL
	return AFF_NUMERIC

static func looks_numeric(s: String) -> bool:
	_res()
	return _num_re.search(s.strip_edges()) != null

## Texte → nombre si le texte entier est un nombre (affinité NUMERIC) ; sinon renvoie s inchangé.
static func text_to_number(s: String):
	_res()
	var t := s.strip_edges()
	if _num_re.search(t) == null:
		return s
	if _int_re.search(t) != null:
		var digits := t.lstrip("+-").lstrip("0")
		if digits.length() < 19 or (digits.length() == 19 and digits <= "9223372036854775807"):
			return t.to_int()
		return t.to_float()
	var f := t.to_float()
	return f

static func real_to_int_if_exact(f: float):
	if is_finite(f) and f == floor(f) and f >= -9223372036854775808.0 and f < 9223372036854775808.0:
		return int(f)
	return f

## Affinité appliquée à une valeur stockée dans une colonne.
static func apply_affinity(v, aff: int):
	match aff:
		AFF_TEXT:
			if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
				return to_text(v)
		AFF_NUMERIC, AFF_INTEGER:
			if typeof(v) == TYPE_STRING:
				var n = text_to_number(v)
				if typeof(n) == TYPE_FLOAT:
					return real_to_int_if_exact(n)
				return n
			if typeof(v) == TYPE_FLOAT:
				return real_to_int_if_exact(v)
		AFF_REAL:
			if typeof(v) == TYPE_STRING:
				var n = text_to_number(v)
				return float(n) if typeof(n) != TYPE_STRING else n
			if typeof(v) == TYPE_INT:
				return float(v)
	return v

## Texte d'un nombre, au format de SQLite (%!.15g : un réel garde toujours sa partie décimale).
static func to_text(v) -> String:
	match typeof(v):
		TYPE_NIL:
			return ""
		TYPE_INT:
			return str(v)
		TYPE_FLOAT:
			return real_text(v)
	return v

static func real_text(f: float) -> String:
	if is_nan(f):
		return "NaN"
	if is_inf(f):
		return "Inf" if f > 0 else "-Inf"
	if f == 0.0:
		return "0.0"
	# 15 chiffres significatifs, ou plus si nécessaire pour retrouver exactement la valeur
	var s := ""
	for p in [15, 16, 17]:
		s = _fmt_g(f, p)
		if s.to_float() == f:
			break
	return s

static func _fmt_g(f: float, p: int) -> String:
	var e := int(floor(log(absf(f)) / log(10.0)))
	var m := f / pow(10.0, e)
	if absf(m) >= 10.0:
		m /= 10.0
		e += 1
	elif absf(m) < 1.0:
		m *= 10.0
		e -= 1
	# arrondi de la mantisse à p chiffres : peut donner 10.0
	var mr := snappedf(m, pow(10.0, -(p - 1)))
	if absf(mr) >= 10.0:
		e += 1
	if e < -4 or e >= p:
		var ms := String.num(f / pow(10.0, e), p - 1)
		if not ms.contains("."):
			ms += ".0"
		return "%se%s%02d" % [ms, "+" if e >= 0 else "-", absi(e)]
	var s := String.num(f, maxi(0, p - 1 - e))
	if not s.contains("."):
		s += ".0"
	return s

## Conversion numérique pour l'arithmétique : le plus long préfixe numérique d'un texte, sinon 0.
static func to_number(v):
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			return v
		TYPE_NIL:
			return null
	_res()
	var s: String = (v as String).strip_edges()
	var best := ""
	var r := RegEx.create_from_string("^[+-]?([0-9]+(\\.[0-9]*)?|\\.[0-9]+)([eE][+-]?[0-9]+)?")
	var m := r.search(s)
	if m:
		best = m.get_string()
	if best == "":
		return 0
	var n = text_to_number(best)
	return n if typeof(n) != TYPE_STRING else 0

static func to_int(v) -> int:
	var n = to_number(v)
	if typeof(n) == TYPE_FLOAT:
		if is_nan(n):
			return 0
		if n >= 9.2233720368547758e18:
			return INT_MAX
		if n <= -9.2233720368547758e18:
			return INT_MIN
		return int(n)
	return 0 if n == null else n

## Vérité SQL : null → null, sinon nombre ≠ 0.
static func truth(v):
	if v == null:
		return null
	var n = to_number(v)
	return n != 0

## Changement de casse limité à l'ASCII, comme upper()/lower() de SQLite.
static func ascii_case(s: String, up: bool) -> String:
	var b := s.to_utf8_buffer()
	for i in b.size():
		var c := b[i]
		if up and c >= 97 and c <= 122:
			b[i] = c - 32
		elif not up and c >= 65 and c <= 90:
			b[i] = c + 32
	return b.get_string_from_utf8()

static func type_name(v) -> String:
	match typeof(v):
		TYPE_NIL: return "null"
		TYPE_INT: return "integer"
		TYPE_FLOAT: return "real"
	return "text"

## Clé d'égalité (GROUP BY, DISTINCT) : 1 et 1.0 sont le même groupe.
static func group_key(vals: Array) -> String:
	var parts := PackedStringArray()
	for v in vals:
		match typeof(v):
			TYPE_NIL:
				parts.append("N")
			TYPE_INT:
				parts.append("I%d" % v)
			TYPE_FLOAT:
				var k = real_to_int_if_exact(v)
				parts.append(("I%d" % k) if typeof(k) == TYPE_INT else ("R" + var_to_str(v)))
			_:
				parts.append("T" + str(v.length()) + ":" + v)
	return "|".join(parts)

# ---------- Encodage binaire d'un enregistrement ----------
# u16 nombre de valeurs, puis pour chaque valeur : u8 type (0 NULL, 1 INT, 2 REAL, 3 TEXT) + charge.

static func put_record(sp: StreamPeerBuffer, vals: Array) -> void:
	sp.put_u16(vals.size())
	for v in vals:
		match typeof(v):
			TYPE_NIL:
				sp.put_u8(0)
			TYPE_INT:
				sp.put_u8(1)
				sp.put_64(v)
			TYPE_FLOAT:
				sp.put_u8(2)
				sp.put_double(v)
			_:
				var b: PackedByteArray = str(v).to_utf8_buffer()
				sp.put_u8(3)
				sp.put_u16(b.size())
				sp.put_data(b)

static func get_record(sp: StreamPeerBuffer) -> Array:
	var n := sp.get_u16()
	var out := []
	out.resize(n)
	for i in n:
		match sp.get_u8():
			0:
				out[i] = null
			1:
				out[i] = sp.get_64()
			2:
				out[i] = sp.get_double()
			3:
				var len := sp.get_u16()
				out[i] = sp.get_utf8_string(len)
	return out

static func record_size(vals: Array) -> int:
	var s := 2
	for v in vals:
		match typeof(v):
			TYPE_NIL: s += 1
			TYPE_INT, TYPE_FLOAT: s += 9
			_: s += 3 + str(v).to_utf8_buffer().size()
	return s
