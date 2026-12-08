extends RefCounted
## État du chapitre : ce que le joueur a réellement observé, les événements marquants,
## ses décisions, le carnet, les indices demandés, la séquence et le point de reprise.
## Aucune référence aux nœuds de la scène : sérialisable tel quel.

signal changed
signal note_added(text: String)

const SEQUENCES := ["rondpoint", "oiseau", "passage", "bache", "ciel", "fin"]

var seq := "rondpoint"
var checkpoint := "cp_maison"
var objective := ""
var facts := {}           # observations du joueur : id -> heure du quartier (minutes)
var events := {}          # événements : id -> valeur
var decisions := {}       # décisions marquantes : id -> valeur
var notes: Array = []     # carnet : [{"kind": "obs"/"indice"/"message"/"fait", "text": ...}]
var hints := {}           # énigme -> niveau d'indice demandé (0..3)
var minutes := 0.0        # heure du quartier, en minutes depuis minuit
var spoken_line := ""     # réplique choisie par le joueur, rejouée par « l'autre » au-dessus du ciel

func reset(start_minutes: float) -> void:
	seq = "rondpoint"
	checkpoint = "cp_maison"
	objective = ""
	facts = {}
	events = {}
	decisions = {}
	notes = []
	hints = {}
	minutes = start_minutes
	spoken_line = ""
	changed.emit()

func has(fact: String) -> bool:
	return facts.has(fact)

## Le joueur a observé quelque chose. Note dans le carnet à la première fois seulement.
func observe(fact: String, note := "") -> bool:
	if facts.has(fact):
		return false
	facts[fact] = minutes
	if note != "":
		add_note("obs", note)
	changed.emit()
	return true

func event(id: String) -> Variant:
	return events.get(id)

func set_event(id: String, v: Variant = true) -> void:
	events[id] = v
	changed.emit()

func count(id: String) -> int:
	return int(events.get(id, 0))

func bump(id: String) -> int:
	events[id] = count(id) + 1
	changed.emit()
	return events[id]

func decide(id: String, v: Variant) -> void:
	decisions[id] = v
	changed.emit()

func add_note(kind: String, text: String) -> void:
	for n in notes:
		if n["text"] == text:
			return
	notes.append({"kind": kind, "text": text, "at": clock_text()})
	note_added.emit(text)
	changed.emit()

func set_objective(text: String) -> void:
	if objective == text:
		return
	objective = text
	changed.emit()

func clock_text() -> String:
	var m := int(minutes) % (24 * 60)
	return "%d h %02d" % [m / 60, m % 60]

## Le joueur a-t-il une preuve qu'il sait observer ? (ce que Nora attend)
func has_proof() -> bool:
	return has("bird") or has("car_twice") or has("plane_twice") or has("dog_twice")

func serialize_state() -> Dictionary:
	return {"seq": seq, "checkpoint": checkpoint, "objective": objective, "facts": facts.duplicate(),
		"events": events.duplicate(true), "decisions": decisions.duplicate(true), "notes": notes.duplicate(true),
		"hints": hints.duplicate(), "minutes": minutes, "spoken_line": spoken_line}

func restore_state(d: Dictionary) -> void:
	seq = String(d.get("seq", "rondpoint"))
	if not SEQUENCES.has(seq):
		seq = "rondpoint"
	checkpoint = String(d.get("checkpoint", "cp_maison"))
	objective = String(d.get("objective", ""))
	facts = Dictionary(d.get("facts", {}))
	events = Dictionary(d.get("events", {}))
	decisions = Dictionary(d.get("decisions", {}))
	notes = Array(d.get("notes", []))
	hints = Dictionary(d.get("hints", {}))
	minutes = float(d.get("minutes", 0.0))
	spoken_line = String(d.get("spoken_line", ""))
	changed.emit()
