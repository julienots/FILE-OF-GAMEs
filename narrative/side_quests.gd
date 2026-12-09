extends RefCounted
## Quêtes secondaires (lot Claude). Logique pure, sans nœud ni rendu : testable en headless.
##
## Le jeu signale ce qui se passe via push(event) ; le moteur fait avancer les quêtes et
## renvoie les messages à afficher. Vocabulaire des événements (chaînes séparées par « : ») :
##   talk:<Nom>                 parler à un témoin (forme humaine)
##   scare:<Nom>:<Pouvoir>      un pouvoir a effrayé un témoin (Murmure, Double, Clameur)
##   echo:<Nom>                 écho recueilli
##   visit:lake | visit:lair | visit:altar
##   relic:<0-2>                archive trouvée
##   lair:slot:<k>:<v>          décoration k du repaire passée à la variante v
##   form:monster | form:human  changement de forme
##   night | day                bascule de l'horloge
##   secret:lake                secret du bassin révélé
##   fragment:<Site>            fragment de mémoire d'un lieu mystérieux (Puits, Bornes, Barque)
## Un motif de besoin accepte « * » pour un segment quelconque (ex. "scare:*:Murmure").
##
## Contrat : push(event) -> Array[String], objective() -> String, journal() -> String,
##           serialize_state() -> Dictionary, restore_state(data) -> bool, signal changed.

signal changed

const VERSION := 1

## start : événement qui déclenche la quête (null = disponible dès le début).
## Étape : text, need (motif), count (défaut 1), distinct (compter des événements différents),
##         reset (motif qui remet le compteur de l'étape à zéro).
const QUESTS := [
	{
		"id": "lettre", "title": "La lettre qui revient", "giver": "Alma", "start": "talk:Alma",
		"intro": "Alma jure qu'une lettre revient chaque nuit dans sa sacoche, trempée.",
		"steps": [
			{"text": "Va voir d'où vient l'eau : le lac, la nuit.", "need": "visit:lake"},
			{"text": "Murmure à Alma le nom écrit sur l'enveloppe.", "need": "scare:Alma:Murmure"},
		],
		"done": "Alma a brûlé la lettre. Au matin, une autre l'attendait, sèche cette fois. Elle sourit presque.",
	},
	{
		"id": "battant", "title": "Le battant perdu", "giver": "Soline", "start": "talk:Soline",
		"intro": "Soline cherche le battant de sa cloche. « Il n'a pas pu partir tout seul. »",
		"steps": [
			{"text": "Expose la cloche fêlée au repaire, comme un trophée.", "need": "lair:slot:1:1"},
			{"text": "Fais-lui entendre la cloche : une Clameur près de Soline.", "need": "scare:Soline:Clameur"},
		],
		"done": "Soline sonne désormais à mains nues, une fois par nuit, pour quelqu'un qu'elle ne nomme pas.",
	},
	{
		"id": "meunier", "title": "Le meunier qui ne dort plus", "giver": "Basile", "start": "talk:Basile",
		"intro": "Basile compte ses sacs de farine. Il en manque toujours un. Il compte depuis trois nuits.",
		"steps": [
			{"text": "Reviens lui parler de nuit, sous visage humain.", "need": "talk:Basile", "after": "night"},
			{"text": "Montre-lui son double : un Double près de Basile.", "need": "scare:Basile:Double"},
		],
		"done": "Basile a enfin dormi. Il raconte à qui veut l'entendre qu'un sac de farine l'a bordé.",
	},
	{
		"id": "vanne", "title": "La clé de la vanne", "giver": "Noé", "start": "talk:Noé",
		"intro": "Noé refuse de dire où il a caché la clé de la vanne. « Les archives savent. »",
		"steps": [
			{"text": "Trouve une archive dorée dans une maison.", "need": "relic:*"},
			{"text": "Va lire l'eau au bord du lac.", "need": "visit:lake"},
			{"text": "Rapporte à Noé ce que tu sais.", "need": "talk:Noé"},
		],
		"done": "Noé a jeté la clé dans le lac. « Qu'ils l'ouvrent eux-mêmes, s'ils veulent sortir. »",
	},
	{
		"id": "nid", "title": "Un nid pour l'hiver", "giver": "", "start": "visit:lair",
		"intro": "Le repaire est froid. Une créature a le droit d'avoir ses habitudes.",
		"steps": [
			{"text": "Essaie trois couches différentes.", "need": "lair:slot:0:*", "count": 3, "distinct": true},
		],
		"done": "Tu as choisi. Les racines se resserrent un peu au-dessus de ta couche.",
	},
	{
		"id": "rumeur", "title": "Trois voix, une rumeur", "giver": "", "start": "form:monster",
		"intro": "Une seule nuit suffit pour qu'un village change d'histoire.",
		"steps": [
			{"text": "Effraie trois témoins différents en une seule nuit.", "need": "scare:*:*", "count": 3,
				"distinct_segment": 1, "reset": "day"},
		],
		"done": "Au café, ils ne parlent plus que de toi. Chacun a sa version ; aucune n'est la bonne.",
	},
	{
		"id": "reflet", "title": "Ce que garde le bassin", "giver": "", "start": "secret:lake",
		"intro": "Un cinquième nom flotte sous l'eau du repaire.",
		"steps": [
			{"text": "Porte ce nom à l'autel, sous ta vraie forme.", "need": "visit:altar", "after": "form:monster"},
		],
		"done": "À l'autel, l'eau a laissé une trace : tu n'es pas venu de la forêt. Tu y es retourné.",
	},
	{
		"id": "cinquieme", "title": "Le cinquième nom", "giver": "", "start": "fragment:*",
		"intro": "Un lieu de la forêt t'a rendu un morceau de souvenir. Il y en a d'autres.",
		"steps": [
			{"text": "Rassemble les trois fragments : le puits, les bornes, la barque.", "need": "fragment:*", "count": 3,
				"distinct": true, "counts_start": true},
			{"text": "Rapporte-les au repaire, près du bassin.", "need": "visit:lair"},
		],
		"done": "Au repaire, les trois fragments s'assemblent : un passeur, une barque, une nuit de crue. Le cinquième nom était le tien. Le bourg ne t'a pas oublié ; il t'a noyé avec lui.",
	},
]

var _state := {}   # id -> {"step": int, "n": int, "seen": Array[String], "done": bool, "flags": Array[String]}
var _night := false
var _monster := false

func _init() -> void:
	reset()

func reset() -> void:
	## Nouvelle partie : progression effacée, forme humaine. La nuit suit l'horloge du monde
	## (non remise à zéro), game.gd la renvoie au prochain basculement.
	_state.clear()
	_monster = false
	for q in QUESTS:
		if q["start"] == null:
			_state[q["id"]] = _fresh()

static func _fresh() -> Dictionary:
	return {"step": 0, "n": 0, "seen": [], "done": false}

static func matches(pattern: String, event: String) -> bool:
	var a := pattern.split(":")
	var b := event.split(":")
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i] != "*" and a[i] != b[i]:
			return false
	return true

static func quest_def(id: String) -> Dictionary:
	for q in QUESTS:
		if q["id"] == id:
			return q
	return {}

func push(event: String) -> Array[String]:
	var out: Array[String] = []
	if event == "night":
		_night = true
	elif event == "day":
		_night = false
	elif event == "form:monster":
		_monster = true
	elif event == "form:human":
		_monster = false
	var dirty := false
	for q in QUESTS:
		var id: String = q["id"]
		if not _state.has(id):
			if q["start"] != null and matches(q["start"], event):
				_state[id] = _fresh()
				out.append("Nouvelle quête · %s — %s" % [q["title"], q["intro"]])
				dirty = true
				if q["steps"][0].get("counts_start", false):
					# L'événement de départ compte aussi pour la première étape.
					_state[id]["n"] = 1
					_state[id]["seen"] = [event]
			continue
		var s: Dictionary = _state[id]
		if s["done"]:
			continue
		var step: Dictionary = q["steps"][s["step"]]
		if step.has("reset") and matches(step["reset"], event) and (s["n"] > 0 or not s["seen"].is_empty()):
			s["n"] = 0
			s["seen"] = []
			dirty = true
			continue
		if not matches(step["need"], event):
			continue
		if step.has("after") and not _condition(step["after"]):
			continue
		if step.has("distinct") or step.has("distinct_segment"):
			var key := event
			if step.has("distinct_segment"):
				key = event.split(":")[int(step["distinct_segment"])]
			if key in s["seen"]:
				continue
			s["seen"].append(key)
		s["n"] += 1
		dirty = true
		if s["n"] < int(step.get("count", 1)):
			out.append("%s · %d/%d" % [q["title"], s["n"], int(step["count"])])
			continue
		s["n"] = 0
		s["seen"] = []
		s["step"] += 1
		if s["step"] >= q["steps"].size():
			s["done"] = true
			s["step"] = q["steps"].size() - 1
			out.append("Quête terminée · %s — %s" % [q["title"], q["done"]])
		else:
			out.append("%s · %s" % [q["title"], q["steps"][s["step"]]["text"]])
	if dirty:
		changed.emit()
	return out

func _condition(c: String) -> bool:
	match c:
		"night": return _night
		"form:monster": return _monster
	return true

func is_done(id: String) -> bool:
	return _state.has(id) and _state[id]["done"]

func is_active(id: String) -> bool:
	return _state.has(id) and not _state[id]["done"]

func completed_count() -> int:
	var n := 0
	for id in _state:
		if _state[id]["done"]:
			n += 1
	return n

func objective() -> String:
	## Première quête active, pour la ligne d'objectif du HUD ("" si aucune).
	for q in QUESTS:
		if is_active(q["id"]):
			var s: Dictionary = _state[q["id"]]
			var step: Dictionary = q["steps"][s["step"]]
			var txt: String = step["text"]
			if int(step.get("count", 1)) > 1:
				txt += " (%d/%d)" % [s["n"], int(step["count"])]
			return "%s · %s" % [q["title"], txt]
	return ""

func journal() -> String:
	var lines: Array[String] = []
	for q in QUESTS:
		var id: String = q["id"]
		if not _state.has(id):
			continue
		var s: Dictionary = _state[id]
		if s["done"]:
			lines.append("%s (terminée) — %s" % [q["title"], q["done"]])
		else:
			lines.append("%s — %s" % [q["title"], q["steps"][s["step"]]["text"]])
	lines.append("Quêtes secondaires · %d/%d" % [completed_count(), QUESTS.size()])
	return "\n".join(lines)

func serialize_state() -> Dictionary:
	var q := {}
	for id in _state:
		var s: Dictionary = _state[id]
		q[id] = {"step": s["step"], "n": s["n"], "seen": s["seen"].duplicate(), "done": s["done"]}
	return {"v": VERSION, "night": _night, "monster": _monster, "q": q}

func restore_state(data) -> bool:
	## Atomique : en cas de refus, l'état courant est conservé.
	if not data is Dictionary or _int(data.get("v"), VERSION, VERSION) < 0:
		return false
	if not data.get("night") is bool or not data.get("monster") is bool or not data.get("q") is Dictionary:
		return false
	var next := {}
	for id in data["q"]:
		if not id is String:
			return false
		var q := quest_def(id)
		if q.is_empty():
			continue   # quête retirée d'une version future : ignorée sans invalider la sauvegarde
		var s = data["q"][id]
		if not s is Dictionary or not s.get("done") is bool or not s.get("seen") is Array:
			return false
		var step := _int(s.get("step"), 0, q["steps"].size() - 1)
		if step < 0:
			return false
		var need := int(q["steps"][step].get("count", 1))
		var n := _int(s.get("n"), 0, need - 1)
		if n < 0:
			return false
		var seen: Array[String] = []
		for x in s["seen"]:
			if not x is String or seen.size() >= need:
				return false
			seen.append(x)
		next[id] = {"step": step, "n": n, "seen": seen, "done": s["done"]}
	for q in QUESTS:
		if q["start"] == null and not next.has(q["id"]):
			next[q["id"]] = _fresh()
	_state = next
	_night = data["night"]
	_monster = data["monster"]
	return true

static func _int(x, lo: int, hi: int) -> int:
	if x is int:
		return x if x >= lo and x <= hi else -1
	if x is float and is_finite(x) and x == floorf(x):
		var n := int(x)
		return n if n >= lo and n <= hi else -1
	return -1
