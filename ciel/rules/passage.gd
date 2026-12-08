extends Node3D
## Un passage : deux seuils (A et B) que Nora peut relier.
## Règle unique, la même pour toutes les énigmes :
##   - un seuil est « vu » si au moins une caméra active voit au moins un de ses points de contrôle ;
##   - Nora ne relie A et B que si aucun des deux n'est vu, et le lien tombe dès que l'un l'est ;
##   - chaque changement vu / non vu doit tenir PASSAGE_TOLERANCE secondes (pas de clignotement) ;
##   - une traversée commencée est toujours terminée : le lien est tenu tant qu'un corps est dans un seuil.
## Convention des seuils : origine au sol au milieu de la porte, +Z local = côté d'approche (devant).
## Entrer dans A par devant fait sortir de B par devant (et inversement).
const Tuning = preload("res://ciel/core/tuning.gd")

signal state_changed(state: int)
signal link_failed(reason: String, cam_label: String)
signal traversed(body: Node3D, from_end: String)

enum { NORMAL, LINKING, LINKED }

@export var passage_id := "passage"
@export var width := 1.1
@export var height := 2.1
var end_a: Node3D
var end_b: Node3D
var state := NORMAL
var tolerance := Tuning.PASSAGE_TOLERANCE

# visibilité : brute (dernière mesure) et stable (après tolérance)
var raw := {"a": false, "b": false}
var stable := {"a": false, "b": false}
var seen_by := {"a": [], "b": []}       # libellés des caméras qui voient (mesure brute)
var _pending := {"a": 0.0, "b": 0.0}
var _link_timer := 0.0
var _hold := 0.0
var _revert_pending := false
var _bodies := {}                        # corps suivis -> {"end": "a"/"b"/"", "side": float}

func setup(a: Node3D, b: Node3D) -> void:
	end_a = a
	end_b = b

func track(body: Node3D) -> void:
	_bodies[body] = {"end": "", "z": 0.0}

func untrack(body: Node3D) -> void:
	_bodies.erase(body)

## Points de contrôle d'un seuil, en coordonnées globales.
func checkpoints(which: String) -> Array:
	var e := end_a if which == "a" else end_b
	var w := width * 0.36
	var pts := [Vector3(-w, 1.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(w, 1.0, 0.0), Vector3(0.0, 0.35, 0.0), Vector3(0.0, height - 0.3, 0.0)]
	var out := []
	for p in pts:
		out.append(e.global_transform * p)
	return out

## Appelé par la surveillance à chaque mesure.
func set_raw(which: String, seen: bool, labels: Array) -> void:
	raw[which] = seen
	seen_by[which] = labels

func is_seen() -> bool:
	return stable["a"] or stable["b"]

func is_linked() -> bool:
	return state == LINKED

## Transformation qui envoie l'espace derrière A vers l'espace devant B.
func map_a_to_b() -> Transform3D:
	return end_b.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * end_a.global_transform.affine_inverse()

func map_b_to_a() -> Transform3D:
	return map_a_to_b().affine_inverse()

## Nora commence à relier. Renvoie "" si le travail commence, sinon la raison du refus.
func begin_link() -> String:
	if state != NORMAL:
		return "busy"
	if raw["a"] or stable["a"]:
		return "seen_a"
	if raw["b"] or stable["b"]:
		return "seen_b"
	state = LINKING
	_link_timer = Tuning.LINK_TIME
	state_changed.emit(state)
	return ""

func cancel_link() -> void:
	if state == NORMAL:
		return
	if _in_transit():
		_revert_pending = true
		return
	_set_state(NORMAL)

func _set_state(s: int) -> void:
	state = s
	_revert_pending = false
	state_changed.emit(s)

func _in_transit() -> bool:
	for body in _bodies:
		if _bodies[body]["end"] != "":
			return true
	return false

## Le seuil est-il occupé par quelqu'un (hors des corps suivis qui traversent) ?
func occupied_by(people: Array) -> Node3D:
	for p in people:
		if not is_instance_valid(p):
			continue
		for e in [end_a, end_b]:
			var l: Vector3 = e.global_transform.affine_inverse() * p.global_position
			if absf(l.x) < width * 0.5 + Tuning.OCCUPY_RADIUS and absf(l.z) < Tuning.OCCUPY_RADIUS and absf(l.y) < 2.0:
				return p
	return null

func step(delta: float) -> void:
	_update_stable(delta)
	match state:
		LINKING:
			if stable["a"] or stable["b"] or raw["a"] or raw["b"]:
				var w := "a" if (raw["a"] or stable["a"]) else "b"
				var labels: Array = seen_by[w]
				_set_state(NORMAL)
				link_failed.emit("seen_" + w, labels[0] if labels.size() > 0 else "")
			else:
				_link_timer -= delta
				if _link_timer <= 0.0:
					_hold = Tuning.LINK_HOLD
					_set_state(LINKED)
		LINKED:
			_hold -= delta
			if is_seen() or _hold <= 0.0 or _revert_pending:
				if _in_transit():
					_revert_pending = true
				else:
					_set_state(NORMAL)
	_follow_bodies()

func _update_stable(delta: float) -> void:
	for w in ["a", "b"]:
		if raw[w] == stable[w]:
			_pending[w] = 0.0
		else:
			_pending[w] += delta
			if _pending[w] >= tolerance:
				stable[w] = raw[w]
				_pending[w] = 0.0

func _local(e: Node3D, p: Vector3) -> Vector3:
	return e.global_transform.affine_inverse() * p

func _in_zone(l: Vector3) -> bool:
	return absf(l.x) < width * 0.5 + 0.25 and l.y > -0.6 and l.y < height + 0.4 and absf(l.z) < Tuning.THRESHOLD_DEPTH

func _follow_bodies() -> void:
	for body in _bodies.keys():
		if not is_instance_valid(body):
			_bodies.erase(body)
			continue
		if not body.is_inside_tree():
			continue
		var info: Dictionary = _bodies[body]
		var p: Vector3 = body.global_position
		if info["end"] == "":
			# entrée dans un seuil, uniquement par devant et seulement si le lien existe
			if state == LINKED and not _revert_pending:
				for w in ["a", "b"]:
					var l := _local(end_a if w == "a" else end_b, p)
					if _in_zone(l) and l.z > 0.0:
						info["end"] = w
						info["z"] = l.z
						break
			continue
		var e := end_a if info["end"] == "a" else end_b
		var l := _local(e, p)
		if not _in_zone(l):
			if l.z <= 0.0 and absf(l.x) < width * 0.5 + 0.25:
				_warp(body, info["end"])  # sorti par derrière : on termine le transfert
			info["end"] = ""
			continue
		if l.z <= 0.0:
			_warp(body, info["end"])
			info["end"] = ""
		else:
			info["z"] = l.z

func _warp(body: Node3D, from_end: String) -> void:
	var m := map_a_to_b() if from_end == "a" else map_b_to_a()
	if body.has_method("passage_warp"):
		body.passage_warp(m)
	else:
		body.global_transform = m * body.global_transform
	traversed.emit(body, from_end)

func serialize_state() -> Dictionary:
	# Un lien n'est jamais sauvegardé : au chargement, le passage reprend sa destination habituelle.
	return {"id": passage_id}

func restore_state(_d: Dictionary) -> void:
	for body in _bodies:
		_bodies[body] = {"end": "", "z": 0.0}
	raw = {"a": false, "b": false}
	stable = {"a": false, "b": false}
	_set_state(NORMAL)
