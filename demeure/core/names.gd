extends RefCounted
## Langues procédurales : chaque peuple reçoit son propre jeu de syllabes,
## ce qui donne une couleur sonore constante à ses villes, ses doyens et ses fêtes.

const ONSETS := ["b", "br", "c", "ch", "d", "dr", "f", "fl", "g", "gr", "j", "l", "m", "n", "p", "pr",
	"r", "s", "t", "tr", "v", "vr", "z", "qu", "gu", "h", "k", "st"]
const VOWELS := ["a", "e", "i", "o", "u", "ou", "ai", "au", "eu", "é", "è", "an", "on", "in", "ei", "ia"]
const CODAS := ["", "", "", "l", "n", "r", "s", "rd", "lt", "m", "x", "nt", "c", "ss"]
const SUFFIXES := ["ac", "ois", "ange", "euil", "ière", "ville", "mont", "bourg", "ec", "az", "ennes",
	"oux", "ade", "elle", "ignan", "ost", "aure", "y", "or", "un"]

static func make_language(rng: RandomNumberGenerator) -> Dictionary:
	return {
		"o": _pick_n(ONSETS, 9, rng),
		"v": _pick_n(VOWELS, 6, rng),
		"c": _pick_n(CODAS, 5, rng),
		"s": _pick_n(SUFFIXES, 3, rng),
	}

## Dérive une langue voisine (schisme) : garde l'essentiel, change quelques sons.
static func derive_language(lang: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var l := lang.duplicate(true)
	for key in ["o", "v", "c", "s"]:
		var arr: Array = l[key]
		if arr.size() > 0:
			var src: Array = {"o": ONSETS, "v": VOWELS, "c": CODAS, "s": SUFFIXES}[key]
			arr[rng.randi() % arr.size()] = src[rng.randi() % src.size()]
	return l

static func _pick_n(src: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var pool := src.duplicate()
	var out := []
	for i in mini(n, pool.size()):
		var k := rng.randi() % pool.size()
		out.append(pool[k])
		pool.remove_at(k)
	return out

static func cap(s: String) -> String:
	if s.is_empty():
		return s
	return s.substr(0, 1).to_upper() + s.substr(1)

static func word(lang: Dictionary, rng: RandomNumberGenerator, syll := 2) -> String:
	var o: Array = lang.get("o", ONSETS)
	var v: Array = lang.get("v", VOWELS)
	var c: Array = lang.get("c", CODAS)
	var w := ""
	for i in syll:
		w += String(o[rng.randi() % o.size()]) + String(v[rng.randi() % v.size()])
	w += String(c[rng.randi() % c.size()])
	return w

static func place(lang: Dictionary, rng: RandomNumberGenerator) -> String:
	var w := word(lang, rng, 1 + rng.randi() % 2)
	if rng.randf() < 0.6:
		var s: Array = lang.get("s", SUFFIXES)
		w += String(s[rng.randi() % s.size()])
	return cap(w)

static func person(lang: Dictionary, rng: RandomNumberGenerator) -> String:
	return cap(word(lang, rng, 1 + rng.randi() % 2))

static func people(lang: Dictionary, rng: RandomNumberGenerator) -> String:
	return cap(word(lang, rng, 2))
