extends Node3D
## Porte battante ou coulissante (ascenseur).
## Origine au sol au milieu de l'encadrement, +Z = côté d'approche. La feuille a une collision
## « monde » seulement : elle arrête le joueur mais ne masque pas les caméras (règle unique :
## seules les collisions prévues à cet effet masquent).
const Tuning = preload("res://ciel/core/tuning.gd")
const Interactable = preload("res://ciel/world/interactable.gd")

signal opened(by_player: bool)
signal closed

@export var door_id := "porte"
@export var width := 1.0
@export var height := 2.1
@export var slide := false
@export var color := Color("6d4c3d")
var locked := false
var locked_text := "C'est fermé."
var is_open := false
var auto_close := 0.0                    # secondes avant refermeture (0 = jamais)
var on_try: Callable                     # appelé quand on actionne (peut refuser) : func(player) -> bool
var leaf := AnimatableBody3D.new()
var leaf2: AnimatableBody3D               # deuxième vantail pour l'ascenseur
var interact := Interactable.new()
var _t := 0.0                            # 0 fermé .. 1 ouvert
var _close_timer := 0.0
var say: Callable                        # affiche un message (fourni par le jeu)

func _ready() -> void:
	add_to_group("doors")
	_make_leaf(leaf, width if not slide else width * 0.5)
	add_child(leaf)
	if slide:
		leaf2 = AnimatableBody3D.new()
		_make_leaf(leaf2, width * 0.5)
		add_child(leaf2)
	interact.label_fn = func(): return "Fermer" if is_open else ("Appeler l'ascenseur" if slide else "Ouvrir")
	interact.action = func(p): toggle(p)
	interact.height = 1.1
	interact.radius = 2.4
	interact.add_to_group("interactable")
	add_child(interact)
	interact.position = Vector3(0, 0, 0.35)
	_pose()

func _make_leaf(body: AnimatableBody3D, w: float) -> void:
	body.collision_layer = Tuning.LAYER_WORLD
	body.collision_mask = 0
	body.sync_to_physics = false
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(w, height, 0.06)
	mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	mi.position = Vector3(w * 0.5 if not slide else 0.0, height * 0.5, 0)
	mi.layers = 2                    # vantaux invisibles des vues de passage
	body.add_child(mi)
	if not slide:
		var knob := MeshInstance3D.new()
		var km := SphereMesh.new()
		km.radius = 0.04
		km.height = 0.08
		knob.mesh = km
		knob.position = Vector3(w - 0.1, 1.0, 0.06)
		knob.material_override = StandardMaterial3D.new()
		knob.material_override.albedo_color = Color("c9b37e")
		knob.layers = 2
		body.add_child(knob)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(w, height, 0.08)
	cs.shape = sh
	cs.position = mi.position
	body.add_child(cs)

func toggle(player: Node3D = null) -> void:
	if is_open:
		close()
		return
	if on_try.is_valid() and not on_try.call(player):
		return
	if locked:
		if say.is_valid():
			say.call(locked_text)
		return
	open(player != null)

func open(by_player := false) -> void:
	if is_open:
		return
	is_open = true
	_close_timer = auto_close
	opened.emit(by_player)

func close() -> void:
	if not is_open:
		return
	is_open = false
	closed.emit()

func _physics_process(delta: float) -> void:
	var goal := 1.0 if is_open else 0.0
	if absf(_t - goal) > 0.001:
		_t = move_toward(_t, goal, delta * (1.6 if slide else 2.2))
		_pose()
	if is_open and auto_close > 0.0:
		_close_timer -= delta
		if _close_timer <= 0.0 and not _blocked():
			close()

func _blocked() -> bool:
	# ne jamais refermer sur quelqu'un
	for b in get_tree().get_nodes_in_group("door_blockers"):
		var l: Vector3 = global_transform.affine_inverse() * b.global_position
		if absf(l.x) < width * 0.5 + 0.5 and absf(l.z) < 0.9:
			return true
	return false

func _pose() -> void:
	var e := ease(_t, -1.8)
	if slide:
		leaf.position = Vector3(-width * 0.25 - e * width * 0.48, 0, 0)
		leaf2.position = Vector3(width * 0.25 + e * width * 0.48, 0, 0)
	else:
		leaf.position = Vector3(-width * 0.5, 0, 0)
		leaf.rotation.y = e * deg_to_rad(100.0)   # s'ouvre vers l'arrière (loin du joueur qui approche)

func openness() -> float:
	return _t
