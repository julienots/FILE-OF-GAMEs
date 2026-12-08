extends CharacterBody3D
## Objet conçu pour les énigmes : conteneur à roulettes, chariot de chaises, panneau.
## Sa collision est sur la couche OCCLUDER : posé entre une caméra et un seuil, il la masque.
## Le joueur le pousse devant lui (zone d'action généreuse) puis le lâche ; il peut aussi le tourner.
const Tuning = preload("res://ciel/core/tuning.gd")
const Interactable = preload("res://ciel/world/interactable.gd")

@export var object_id := "objet"
@export var size := Vector3(1.0, 1.3, 0.8)
@export var color := Color("3e6b4a")
@export var title := "le conteneur"
var holder: Node3D = null
var interact := Interactable.new()
var home := Transform3D.IDENTITY
var mesh := Node3D.new()

func _ready() -> void:
	add_to_group("movables")
	collision_layer = Tuning.LAYER_WORLD | Tuning.LAYER_OCCLUDER
	collision_mask = Tuning.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position.y = size.y * 0.5
	add_child(cs)
	add_child(mesh)
	interact.label_fn = func(): return "Lâcher " + title if holder else "Pousser " + title
	interact.action = func(p): toggle(p)
	interact.height = size.y * 0.6
	interact.radius = maxf(size.x, size.z) * 0.5 + 1.6
	interact.add_to_group("interactable")
	add_child(interact)
	home = global_transform

func toggle(player: Node3D) -> void:
	if holder:
		release()
	else:
		grab(player)

func grab(player: Node3D) -> void:
	holder = player
	player.carrying = self
	player.add_collision_exception_with(self)
	add_collision_exception_with(player)

func release() -> void:
	if holder:
		holder.carrying = null
		holder.remove_collision_exception_with(self)
		remove_collision_exception_with(holder)
	holder = null

func _physics_process(delta: float) -> void:
	if holder == null:
		velocity = Vector3.ZERO
		if not is_on_floor():
			velocity.y = -4.0
			move_and_slide()
		return
	var fwd: Vector3 = -holder.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var goal: Vector3 = holder.global_position + fwd * (maxf(size.x, size.z) * 0.5 + 0.75)
	var d := goal - global_position
	d.y = 0
	velocity = d * 10.0
	velocity.y = -2.0
	rotation.y = lerp_angle(rotation.y, holder.rotation.y, 6.0 * delta)
	move_and_slide()
	# trop loin (coincé) : on lâche plutôt que de traverser un mur
	if Vector2(d.x, d.z).length() > 2.2:
		release()

func serialize_state() -> Dictionary:
	var p := global_position
	return {"x": p.x, "y": p.y, "z": p.z, "r": rotation.y}

func restore_state(d: Dictionary) -> void:
	release()
	global_position = Vector3(float(d.get("x", home.origin.x)), float(d.get("y", home.origin.y)), float(d.get("z", home.origin.z)))
	rotation.y = float(d.get("r", 0.0))
