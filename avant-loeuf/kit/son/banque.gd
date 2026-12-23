extends RefCounted
## Banque reprise d'un projet voisin (CC0) : seulement les sons d'appoint qui n'existent pas dans son/ (orage, pluie, corbeaux, pas sur le bois et dans l'eau).
## pick("pluie") tire une variante au hasard, jamais deux fois la même de suite. Un nom inconnu ou un fichier absent rend null.
const DIR := "res://kit/son/"
## nom : [nombre de variantes (0 : fichier unique), gain en dB]
const NAMES := {"pas_bois": [4, 0.0], "pas_eau": [3, 1.0], "paille": [3, -1.0], "eclaboussure": [3, 0.0], "corbeau": [3, -3.0], "tonnerre": [2, 2.0], "pluie": [0, 0.0], "bourrasque": [0, 0.0]}
const LOOPS := ["pluie", "bourrasque"]
static var _streams := {}
static var _last := {}

static func has(kind: String) -> bool: return NAMES.has(kind)

static func gain(kind: String) -> float: return NAMES[kind][1] if NAMES.has(kind) else 0.0

static func files(kind: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not NAMES.has(kind): return out
	if NAMES[kind][0] == 0: out.append(DIR + kind + ".ogg")
	for i in NAMES[kind][0]: out.append("%s%s_%d.ogg" % [DIR, kind, i + 1])
	return out

static func pick(kind: String) -> AudioStream:
	if not has(kind): return null
	var list := files(kind); var i := randi() % list.size()
	if list.size() > 1 and i == int(_last.get(kind, -1)): i = (i + 1) % list.size()
	_last[kind] = i
	if not _streams.has(list[i]):
		var s: AudioStream = load(list[i]) if ResourceLoader.exists(list[i]) else null
		if s is AudioStreamOggVorbis: s.loop = kind in LOOPS
		_streams[list[i]] = s
	return _streams[list[i]]
