extends RefCounted
## Moteur de conversation : parcourt les nœuds de lines_fr.gd.
## Les conditions et les effets sont délégués au jeu (cond / effect / subst), ce qui garde
## ce moteur indépendant et testable.
const Lines = preload("res://ciel/narrative/lines_fr.gd")

signal ended(npc: String)

var cond: Callable          # func(c: String) -> bool
var effect: Callable        # func(e: String, choice_text: String) -> void
var subst: Callable         # func(text: String) -> String
var npc := ""
var node_id := ""
var active := false

## Choisit le sujet d'un habitant et démarre. Renvoie false s'il n'a rien à dire.
func start_with(who: String) -> bool:
	var topics: Array = Lines.TOPICS.get(who, [])
	for t in topics:
		if all_true(t["if"]):
			return start(who, t["node"])
	return false

func start(who: String, id: String) -> bool:
	if not Lines.NODES.has(id):
		return false
	npc = who
	active = true
	_enter(id)
	return true

func all_true(conds: Array) -> bool:
	for c in conds:
		if not cond.call(c):
			return false
	return true

func _enter(id: String) -> void:
	node_id = id
	var n: Dictionary = Lines.NODES[id]
	for e in n.get("do", []):
		effect.call(e, n.get("text", ""))

func current() -> Dictionary:
	if not active:
		return {}
	var n: Dictionary = Lines.NODES[node_id]
	var who: String = n.get("who", npc)
	var out := {"who": who, "name": Lines.NAMES.get(who, who), "text": subst.call(n.get("text", "")), "choices": []}
	var i := 0
	for c in n.get("choices", []):
		if all_true(c.get("if", [])):
			out["choices"].append({"text": subst.call(c["text"]), "index": i})
		i += 1
	return out

## Avance (sans choix) ou choisit l'option d'index `i` (index dans la liste complète).
func advance(i := -1) -> void:
	if not active:
		return
	var n: Dictionary = Lines.NODES[node_id]
	var next := ""
	if n.has("choices"):
		var all: Array = n["choices"]
		if i < 0 or i >= all.size():
			return
		var c: Dictionary = all[i]
		for e in c.get("do", []):
			effect.call(e, c["text"])
		next = c.get("next", "")
	else:
		next = n.get("next", "")
	if next == "" or not Lines.NODES.has(next):
		stop()
	else:
		_enter(next)

func stop() -> void:
	if not active:
		return
	active = false
	var who := npc
	node_id = ""
	ended.emit(who)
