extends RefCounted
## Banque sonore de la chasse : 120 sons de tools/assets/make_sounds.py (enregistrements CC0, voir CREDITS.md).
## pick("step") tire une variante au hasard, jamais deux fois la même de suite. Les anciens noms restent valables :
## si un son manque, l'appelant garde sa synthèse.
const DIR := "res://kit/son/"
## ancien nom -> [racine, nombre de variantes (0 : fichier unique), gain en dB]
const NAMES := {
	"step": ["pas_terre", 6, 0.0], "stone": ["pas_pierre", 6, -1.0], "wood": ["pas_bois", 4, 0.0], "puddle": ["pas_eau", 3, 1.0], "heavy": ["pas_lourd", 4, 3.0],
	"creak": ["porte", 3, 0.0], "branch": ["craquement", 4, 0.0], "strike": ["chair", 4, 0.0], "scream": ["cri", 5, 0.0], "death": ["mort", 4, 0.0],
	"transform": ["mue", 0, 0.0], "whisper": ["murmure", 3, 2.0], "eat": ["devore", 3, 1.0], "thunder": ["tonnerre", 2, 2.0], "howlscream": ["hurlement", 0, 0.0],
	"knock": ["coups", 2, 0.0], "sob": ["plainte", 3, -3.0], "bell": ["cloche", 0, 1.0], "breath": ["souffle", 2, 1.0], "sting": ["cordes", 0, -3.0],
	"owl": ["chouette", 2, -3.0], "crow": ["corbeau", 3, -3.0], "dog": ["chien", 3, -2.0], "wolf": ["loup", 2, -1.0], "frog": ["grenouille", 0, -4.0],
	"shot": ["fusil", 0, 2.0], "heart": ["coeur", 0, 2.0], "roar": ["geant", 0, 2.0], "stomp": ["geant_pas", 2, 2.0],
	"choir": ["choeur", 0, 0.0], "musicbox": ["boite_a_musique", 0, -2.0], "hum": ["berceuse", 0, -2.0], "train": ["train", 0, 4.0], "straw": ["paille", 3, -1.0],
	"splash": ["eclaboussure", 3, 0.0],
	"drone": ["grondement", 0, 0.0], "wind": ["vent", 0, 0.0], "gale": ["bourrasque", 0, 0.0], "rain": ["pluie", 0, 0.0], "night": ["nuit", 0, 0.0],
}
const LOOPS := ["drone", "wind", "gale", "rain", "night"]
static var _streams := {}
static var _last := {}

static func has(kind: String) -> bool:
	return NAMES.has(kind) or kind.begins_with("rale") or kind.begins_with("attaque")

static func gain(kind: String) -> float:
	return NAMES[kind][2] if NAMES.has(kind) else 0.0

static func files(kind: String) -> PackedStringArray:
	var e: Array = NAMES.get(kind, [kind, 2, 0.0])
	var out := PackedStringArray()
	if e[1] == 0:
		out.append(DIR + e[0] + ".ogg")
	for i in e[1]:
		out.append("%s%s_%d.ogg" % [DIR, e[0], i + 1])
	return out

static func pick(kind: String) -> AudioStream:
	if not has(kind):
		return null
	var list := files(kind)
	var i := randi() % list.size()
	if list.size() > 1 and i == int(_last.get(kind, -1)):
		i = (i + 1) % list.size()
	_last[kind] = i
	if not _streams.has(list[i]):
		var s: AudioStream = load(list[i]) if ResourceLoader.exists(list[i]) else null
		if s is AudioStreamOggVorbis:
			s.loop = kind in LOOPS
		_streams[list[i]] = s
	return _streams[list[i]]
