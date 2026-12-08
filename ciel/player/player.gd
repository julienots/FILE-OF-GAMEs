extends CharacterBody3D
## Joueur à la première personne.
## Entrées : `move` (Vector2, -1..1) et `look` (delta en degrés) fournis par l'interface tactile,
## ou ZQSD/WASD (touches physiques : la disposition AZERTY marche d'office) et la souris sur PC.
## Le joueur ne connaît ni l'histoire ni les règles : il marche, regarde, et signale ses pas.
const Tuning = preload("res://ciel/core/tuning.gd")
const Loop = preload("res://ciel/rules/loop.gd")

signal step(surface: String)
signal looped(direction: int)
signal warped

var camera := Camera3D.new()
var pivot := Node3D.new()
var feet := Node3D.new()
var yaw := 0.0
var pitch := 0.0
var move := Vector2.ZERO           # entrée tactile
var enabled := true
var sensitivity := 1.0
var invert_y := false
var reduced_motion := false
var carrying: Node3D = null
var socks := false:
	set(v):
		socks = v
		_build_feet()
var _bob := 0.0
var _stride := 0.0
var _gravity := 9.8
var _last_floor := Vector3.ZERO
var _air := 0.0
var safe_position := Vector3.ZERO

func _ready() -> void:
	collision_layer = Tuning.LAYER_PLAYER
	collision_mask = Tuning.LAYER_WORLD | Tuning.LAYER_PEOPLE
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	shape.shape = cap
	shape.position.y = 0.875
	add_child(shape)
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(48.0)
	floor_stop_on_slope = true
	add_child(pivot)
	pivot.position.y = Tuning.EYE_HEIGHT
	pivot.add_child(camera)
	camera.fov = 72.0
	camera.near = 0.05
	camera.far = 260.0
	camera.current = true
	add_child(feet)
	_build_feet()

func _build_feet() -> void:
	if not is_instance_valid(feet):
		return
	for c in feet.get_children():
		c.queue_free()
	# Baskets à scratch (ou chaussettes, plus tard). Visibles en baissant les yeux.
	for side in [-1, 1]:
		var shoe := MeshInstance3D.new()
		var m := BoxMesh.new()
		if socks:
			m.size = Vector3(0.1, 0.08, 0.24)
			shoe.material_override = _mat(Color("d9d4c7"))
		else:
			m.size = Vector3(0.12, 0.1, 0.29)
			shoe.material_override = _mat(Color("2f4a6d"))
			var strap := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.125, 0.02, 0.06)
			strap.mesh = sm
			strap.position = Vector3(0, 0.05, -0.03)
			strap.material_override = _mat(Color("f2e6cf"))
			shoe.add_child(strap)
		shoe.mesh = m
		shoe.position = Vector3(0.12 * side, 0.05, -0.12)
		shoe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		feet.add_child(shoe)

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m

func set_view(new_yaw: float, new_pitch := 0.0) -> void:
	yaw = new_yaw
	pitch = new_pitch
	_apply_view()

func _apply_view() -> void:
	rotation = Vector3(0, yaw, 0)
	pitch = clampf(pitch, deg_to_rad(-80), deg_to_rad(75))
	pivot.rotation = Vector3(pitch, 0, 0)

func add_look(delta_deg: Vector2) -> void:
	if not enabled:
		return
	yaw -= deg_to_rad(delta_deg.x * sensitivity)
	pitch -= deg_to_rad(delta_deg.y * sensitivity * (-1.0 if invert_y else 1.0))
	_apply_view()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		add_look(e.relative * 0.12)

func _keys() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1
	return v.limit_length(1.0)

func _physics_process(delta: float) -> void:
	var input := move if move.length() > 0.05 else _keys()
	if not enabled:
		input = Vector2.ZERO
	var speed := Tuning.RUN_SPEED if input.length() > 0.92 and not carrying else Tuning.WALK_SPEED
	if carrying:
		speed *= 0.75
	var dir := (global_transform.basis * Vector3(input.x, 0, input.y))
	dir.y = 0
	var target := dir * speed
	velocity.x = move_toward(velocity.x, target.x, 24.0 * delta)
	velocity.z = move_toward(velocity.z, target.z, 24.0 * delta)
	if is_on_floor():
		velocity.y = -0.5
		_air = 0.0
	else:
		velocity.y -= _gravity * delta
		_air += delta
	var before := global_position
	move_and_slide()
	_step_up(before, target * delta)
	# boucle du rond-point : translation pure, invisible
	var off := Loop.wrap_offset(global_position)
	if off != Vector3.ZERO:
		global_position += off
		if carrying:
			carrying.global_position += off
		looped.emit(Loop.direction(off))
	if is_on_floor():
		_last_floor = global_position
	_footsteps(delta)
	_bobbing(delta)

## Marche d'escalier : bordures de trottoir, seuils (jusqu'à STEP_MAX). Si le pas est bloqué par un mur
## bas, on essaie le même pas un peu plus haut ; s'il passe, on monte et le collage au sol fait le reste.
const STEP_MAX := 0.32
func _step_up(before: Vector3, wanted: Vector3) -> void:
	if not is_on_floor() or not is_on_wall() or wanted.length() < 0.001:
		return
	var moved := global_position - before
	moved.y = 0
	if moved.length() > wanted.length() * 0.6:
		return
	var up := Transform3D(basis, before + Vector3.UP * STEP_MAX)
	if test_move(Transform3D(basis, before), Vector3.UP * STEP_MAX):
		return
	var fwd := wanted.normalized() * maxf(wanted.length(), 0.06)
	if test_move(up, fwd):
		return
	# il y a du sol sous le pas surélevé ?
	var col := KinematicCollision3D.new()
	var probe := Transform3D(basis, up.origin + fwd)
	if test_move(probe, Vector3.DOWN * (STEP_MAX + 0.05), col) and col.get_normal().y > 0.7:
		global_position = probe.origin + col.get_travel()
		velocity.y = 0.0

func _footsteps(delta: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or flat < 0.4:
		_stride = 0.0
		return
	_stride += flat * delta
	if _stride > 0.72:
		_stride = 0.0
		step.emit(_surface())

func _surface() -> String:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.4, Tuning.LAYER_WORLD)
	var r := space.intersect_ray(q)
	if r.is_empty():
		return "pierre"
	var c: Object = r.collider
	return String(c.get_meta("surface", "pierre")) if c.has_meta("surface") else "pierre"

func _bobbing(delta: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	if reduced_motion or flat < 0.3 or not is_on_floor():
		_bob = lerpf(_bob, 0.0, 8.0 * delta)
	else:
		_bob += delta * flat * 2.6
	var amp := 0.0 if reduced_motion else 0.035
	camera.position = Vector3(0, sin(_bob * 2.0) * amp, 0)

## Appelé par un passage : transformation rigide (rotation autour de Y + translation).
func passage_warp(m: Transform3D) -> void:
	global_transform = Transform3D(m.basis * global_transform.basis, m * global_position)
	yaw = rotation.y
	velocity = m.basis * velocity
	if carrying:
		carrying.global_transform = Transform3D(m.basis * carrying.global_transform.basis, m * carrying.global_position)
	reset_physics_interpolation()
	warped.emit()

## Placement direct (point de reprise, sortie de secours).
func place(pos: Vector3, new_yaw: float) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	set_view(new_yaw, 0.0)
	reset_physics_interpolation()

func looking_at_dir() -> Vector3:
	return -camera.global_transform.basis.z

func eye() -> Vector3:
	return camera.global_position

func is_lost() -> bool:
	return global_position.y < -6.0 or _air > 4.0
