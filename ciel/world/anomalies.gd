extends Node3D
## Les incohérences du quartier : peu nombreuses, fiables, rejouables, sans texte de débogage.
##  - L'avion : la même courbe au-dessus de la cheminée des Ferrand, toutes les PLANE_PERIOD s.
##  - L'oiseau : depuis le toit, il passe à hauteur de la rambarde ; son ombre traverse un nuage.
##  - Le relais : dans le local du toit, un clac, puis la lumière du dehors baisse.
##  - Le chien, puis le volet : même ordre, même intervalle, toutes les DOG_PERIOD s.
##  - La voiture grise : sur la rue du Stade, elle laisse passer et fait le même signe de la main.
## Une observation n'est comptée que si le joueur a réellement vu (cadrage) ou entendu (distance).
const Tuning = preload("res://ciel/core/tuning.gd")
const Kit = preload("res://ciel/world/kit.gd")
const SkyBox = preload("res://ciel/world/sky.gd")

signal observed(what: String)            # "plane", "bird", "relay", "dog", "car"
signal caption(text_key: String, pos: Vector3)

var player: Node3D
var sky: Node3D
var sfx: Node
var sun: DirectionalLight3D
var env: Environment
var points := {}
var plane := Node3D.new()
var trail := MeshInstance3D.new()
var _trail_pts: Array = []
var bird := Node3D.new()
var car := Node3D.new()
var car_body := AnimatableBody3D.new()
var driver_arm := Node3D.new()
var shutter := Node3D.new()
var t := 0.0
var _plane_t := -1.0
var _plane_seen := 0.0
var _plane_counted := false
var _bird_t := -1.0
var _bird_seen := false
var _relay_t := -1.0
var _relay_inside := false
var _dog_t := 0.0
var _car_path := PackedVector3Array()
var _car_wait := 0.0
var _car_waved := false
var _car_near := false
var car_active := false
var car_cooldown := 0.0
var base_sun := 1.0
var base_ambient := 1.0
var dim_factor := 1.0
var relay_enabled := true

func setup(p: Node3D, s: Node3D, fx: Node, light: DirectionalLight3D, e: Environment, pts: Dictionary) -> void:
	player = p
	sky = s
	sfx = fx
	sun = light
	env = e
	points = pts
	base_sun = sun.light_energy
	base_ambient = env.ambient_light_energy
	_build_plane()
	_build_bird()
	_build_car()
	_build_shutter()

# ------------------------------------------------------------------ construction
func _box(parent: Node3D, size: Vector3, c: Color, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = Kit.mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi

func _build_plane() -> void:
	add_child(plane)
	_box(plane, Vector3(0.5, 0.45, 3.2), Color("e9ecef"), Vector3.ZERO)
	_box(plane, Vector3(4.4, 0.08, 0.7), Color("d6dadf"), Vector3(0, 0, 0.2))
	_box(plane, Vector3(1.4, 0.08, 0.4), Color("d6dadf"), Vector3(0, 0.1, 1.4))
	var blink := _box(plane, Vector3(0.12, 0.12, 0.12), Color("ff5a4f"), Vector3(2.2, 0, 0.2))
	blink.material_override = Kit.mat(Color("ff5a4f"), true)
	plane.visible = false
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := Kit.mat(Color(1, 1, 1), true, 0.55)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	trail.material_override = m
	trail.mesh = ImmediateMesh.new()
	add_child(trail)

## La courbe de l'avion (fonction pure : identique à chaque passage).
static func plane_at(u: float) -> Vector3:
	var a := Vector3(-120, 28.6, -46)
	var c := Vector3(-26.8, 28.6, -12.0)      # au-dessus de la cheminée des Ferrand
	var b := Vector3(70, 28.6, 52)
	var k := Vector3(-60, 28.6, 40)           # point de contrôle : la courbe
	# Bézier quadratique a → k → b, recalée pour passer exactement par c à u = 0,5
	var mid := 0.25 * a + 0.5 * k + 0.25 * b
	var shift := c - mid
	return (1.0 - u) * (1.0 - u) * a + 2.0 * (1.0 - u) * u * (k + shift * 2.0) + u * u * b

func _build_bird() -> void:
	add_child(bird)
	_box(bird, Vector3(0.12, 0.1, 0.3), Color("3a3a40"), Vector3.ZERO)
	for s in [-1, 1]:
		var w := _box(bird, Vector3(0.36, 0.02, 0.14), Color("45454c"), Vector3(s * 0.2, 0, 0))
		w.name = "W%d" % (s + 1)
	bird.visible = false

func _build_car() -> void:
	add_child(car)
	_box(car, Vector3(1.8, 0.7, 4.0), Color("8d9196"), Vector3(0, 0.6, 0))
	_box(car, Vector3(1.6, 0.6, 2.0), Color("7c8085"), Vector3(0, 1.2, 0.2))
	_box(car, Vector3(1.5, 0.5, 0.05), Color("2a3238"), Vector3(0, 1.2, -0.82))
	for x in [-0.85, 0.85]:
		for z in [-1.3, 1.3]:
			_box(car, Vector3(0.25, 0.6, 0.6), Color("1f1f22"), Vector3(x, 0.3, z))
	_box(car, Vector3(0.3, 0.12, 0.05), Color("f4e7b0"), Vector3(-0.55, 0.65, -2.01))
	_box(car, Vector3(0.3, 0.12, 0.05), Color("f4e7b0"), Vector3(0.55, 0.65, -2.01))
	# conducteur (à gauche) et son bras
	var head := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.13
	hs.height = 0.26
	head.mesh = hs
	head.material_override = Kit.mat(Color("e6c4a6"))
	head.position = Vector3(-0.4, 1.35, 0.1)
	car.add_child(head)
	driver_arm.position = Vector3(-0.62, 1.15, 0.0)
	car.add_child(driver_arm)
	_box(driver_arm, Vector3(0.08, 0.45, 0.08), Color("8a8d91"), Vector3(0, 0.22, 0))
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.8, 1.5, 4.0)
	cs.shape = sh
	cs.position.y = 0.75
	car_body.add_child(cs)
	car_body.collision_layer = Tuning.LAYER_WORLD
	car_body.collision_mask = 0
	car.add_child(car_body)
	car.visible = false
	car_body.process_mode = Node.PROCESS_MODE_DISABLED

func _build_shutter() -> void:
	add_child(shutter)
	shutter.position = points.get("volet", Vector3(32.5, 4.5, -7.9)) + Vector3(0.78, 0, 0)
	var leaf := _box(shutter, Vector3(0.5, 1.35, 0.06), Color("b98c6e"), Vector3(0.25, 0, 0))
	leaf.name = "Leaf"

# ------------------------------------------------------------------ chaque trame
func _process(delta: float) -> void:
	t += delta
	_plane(delta)
	_bird(delta)
	_relay(delta)
	_dog(delta)
	_car(delta)
	_shutter_anim(delta)

func _visible_to_player(p: Vector3, max_dist := 120.0) -> bool:
	if player == null:
		return false
	var cam: Camera3D = player.camera
	return cam.is_position_in_frustum(p) and cam.global_position.distance_to(p) < max_dist

func _plane(delta: float) -> void:
	if _plane_t < 0.0:
		if fmod(t + Tuning.PLANE_PERIOD - 20.0, Tuning.PLANE_PERIOD) < delta:
			_plane_t = 0.0
			_plane_seen = 0.0
			_plane_counted = false
			_trail_pts.clear()
			plane.visible = true
			caption.emit("plane", plane_at(0.5))
		_draw_trail(delta)
		return
	_plane_t += delta / 22.0
	var u := _plane_t
	if u >= 1.0:
		_plane_t = -1.0
		plane.visible = false
		return
	var p := plane_at(u)
	var ahead := plane_at(minf(u + 0.01, 1.0))
	plane.global_position = p
	if ahead.distance_to(p) > 0.01:
		plane.look_at(ahead, Vector3.UP)
	if _trail_pts.is_empty() or _trail_pts[-1]["p"].distance_to(p) > 2.0:
		_trail_pts.append({"p": p, "age": 0.0})
	_draw_trail(delta)
	# observé : l'avion est à l'écran quand il passe au-dessus de la cheminée
	if absf(u - 0.5) < 0.16 and _visible_to_player(p, 140.0):
		_plane_seen += delta
		if _plane_seen > 1.2 and not _plane_counted:
			_plane_counted = true
			observed.emit("plane")

func _draw_trail(delta: float) -> void:
	var im: ImmediateMesh = trail.mesh
	im.clear_surfaces()
	for q in _trail_pts:
		q["age"] += delta
	while _trail_pts.size() > 0 and _trail_pts[0]["age"] > 55.0:
		_trail_pts.pop_front()
	if _trail_pts.size() < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for q in _trail_pts:
		var a := clampf(1.0 - q["age"] / 55.0, 0.0, 1.0) * 0.7
		var w: float = 0.25 + q["age"] * 0.02
		im.surface_set_color(Color(1, 1, 1, a))
		im.surface_add_vertex(q["p"] + Vector3(0, 0.3, -w))
		im.surface_set_color(Color(1, 1, 1, a))
		im.surface_add_vertex(q["p"] + Vector3(0, 0.3, w))
	im.surface_end()

func _on_roof() -> bool:
	var p: Vector3 = player.global_position
	return p.y > 11.0 and p.y < 16.0 and p.x > 5.5 and p.x < 23.0 and p.z > -22.5 and p.z < -5.5

func _bird(delta: float) -> void:
	if _bird_t < 0.0:
		if fmod(t, Tuning.BIRD_PERIOD) < delta:
			_bird_t = 0.0
			_bird_seen = false
			bird.visible = true
			sky.bird_shadow.visible = true
			if _on_roof():
				sfx.play_at("bird", Vector3(22, 13, -21.4), -4.0)
				caption.emit("bird", Vector3(22, 13, -21.4))
		return
	_bird_t += delta / 3.4
	if _bird_t >= 1.0:
		_bird_t = -1.0
		bird.visible = false
		sky.bird_shadow.visible = false
		return
	var u := _bird_t
	# l'oiseau longe la rambarde nord (hauteur 12,9 m), d'est en ouest
	var bp := Vector3(lerpf(23.5, 4.0, u), 12.95 + sin(u * 9.0) * 0.1, -21.6)
	bird.global_position = bp
	bird.rotation.y = PI * 0.5
	var flap := sin(t * 22.0) * 0.6
	bird.get_node("W0").rotation.z = flap
	bird.get_node("W2").rotation.z = -flap
	# … et son ombre glisse sur le nuage peint, là-haut (impossible : soleil bas, à l'ouest)
	var cloud: Vector3 = sky.painted_cloud.global_position
	var sp := cloud + Vector3(lerpf(12.0, -12.0, u), -0.05, sin(u * 3.0) * 0.8)
	sky.bird_shadow.global_position = sp
	if not _bird_seen and _on_roof() and _visible_to_player(sp, 90.0) and absf(u - 0.5) < 0.38:
		_bird_seen = true
		observed.emit("bird")

func _in_local() -> bool:
	var p: Vector3 = player.global_position
	return p.y > 11.5 and p.y < 15.0 and p.x > 8.2 and p.x < 11.9 and p.z > -19.9 and p.z < -16.1

func _relay(delta: float) -> void:
	var near := player.global_position.y > 10.0 and player.global_position.distance_to(Vector3(10, 13, -18)) < 30.0
	if _relay_t < 0.0:
		if relay_enabled and near and fmod(t, Tuning.RELAY_PERIOD) < delta:
			_relay_t = 0.0
			_relay_inside = _in_local()
			sfx.play_at("relay", Vector3(8.5, 13.4, -18.4), 2.0)
			if _relay_inside or player.global_position.distance_to(Vector3(10, 13, -18)) < 8.0:
				caption.emit("relay", Vector3(8.5, 13.4, -18.4))
		_apply_dim(delta, 1.0)
		return
	_relay_t += delta
	var target := 1.0
	if _relay_t > 1.3 and _relay_t < 6.0:
		target = 0.5
	_apply_dim(delta, target)
	if _relay_t > 2.4 and _relay_inside and _in_local():
		_relay_inside = false
		observed.emit("relay")
	if _relay_t > 7.5:
		_relay_t = -1.0

func _apply_dim(delta: float, target: float) -> void:
	dim_factor = move_toward(dim_factor, target, delta * 1.2)
	sun.light_energy = base_sun * dim_factor
	env.ambient_light_energy = base_ambient * (0.4 + 0.6 * dim_factor)
	sky.dim = 0.55 + 0.45 * dim_factor

func _dog(delta: float) -> void:
	var before := _dog_t
	_dog_t += delta
	var period := Tuning.DOG_PERIOD
	var dog_at := 9.0
	var shut_at := dog_at + 1.8
	var a := fmod(before, period)
	var b := fmod(_dog_t, period)
	var crossed := func(x: float) -> bool: return (a < x and b >= x) or (b < a and (a < x or b >= x))
	var dog_pos: Vector3 = points.get("chien", Vector3(-15, 0, -17))
	var shut_pos: Vector3 = points.get("volet", Vector3(32.5, 4.5, -7.9))
	if crossed.call(dog_at):
		sfx.play_at("dog", dog_pos + Vector3.UP, 0.0)
		if player.global_position.distance_to(dog_pos) < 45.0:
			caption.emit("dog", dog_pos)
	if crossed.call(shut_at):
		sfx.play_at("shutter", shut_pos, 0.0)
		shutter.set_meta("bang", 0.35)
		var p: Vector3 = player.global_position
		if p.distance_to(shut_pos) < 50.0:
			caption.emit("shutter", shut_pos)
		if p.distance_to(dog_pos) < 45.0 and p.distance_to(shut_pos) < 50.0:
			observed.emit("dog")

func _shutter_anim(delta: float) -> void:
	var b: float = shutter.get_meta("bang", 0.0)
	if b > 0.0:
		b -= delta
		shutter.set_meta("bang", b)
		shutter.rotation.y = -1.4 * clampf(b / 0.35, 0.0, 1.0)
	else:
		shutter.rotation.y = 0.0

# ------------------------------------------------------------------ la voiture
## Appelée quand le joueur s'engage sur la rue du Stade, vers l'est.
func maybe_start_car() -> void:
	if car_active or car_cooldown > 0.0:
		return
	car_active = true
	_car_waved = false
	_car_near = false
	_car_wait = 0.0
	var x0 := Tuning.LOOP_EXIT_PLANE - 20.0
	_car_path = PackedVector3Array([Vector3(x0 + 19.5, 0, 14.6), Vector3(x0 + 14.0, 0, 14.6), Vector3(x0 + 14.0, 0, -1.3),
		Vector3(44.0, 0, -1.6), Vector3(42.0, 0, -1.6), Vector3(42.0, 0, -8.5)])
	car.global_position = _car_path[0]
	car.visible = true
	car_body.process_mode = Node.PROCESS_MODE_INHERIT
	sfx.play_at("car", car.global_position, -2.0)
	caption.emit("car", car.global_position)

func _car(delta: float) -> void:
	car_cooldown = maxf(0.0, car_cooldown - delta)
	if not car_active:
		driver_arm.rotation.z = 0.0
		return
	if _car_path.size() == 0:
		car_active = false
		car_cooldown = 8.0
		return
	var target := _car_path[0]
	var d := target - car.global_position
	d.y = 0
	var speed := 5.0 if _car_path.size() > 1 else 2.0
	# laisser passer : si le joueur est devant, à moins de 8 m, on s'arrête et on fait signe
	var fwd := d.normalized() if d.length() > 0.01 else -car.global_transform.basis.z
	var to_p: Vector3 = player.global_position - car.global_position
	to_p.y = 0
	var ahead := fwd.dot(to_p)
	var lateral := (to_p - fwd * ahead).length()
	if ahead > 0.0 and ahead < 8.0 and lateral < 2.4:
		speed = 0.0
		_car_wait += delta
		if not _car_waved:
			_car_waved = true
			driver_arm.set_meta("wave", 1.6)
	if to_p.length() < 9.0 and not _car_near:
		_car_near = true
		observed.emit("car")
	var w: float = driver_arm.get_meta("wave", 0.0)
	if w > 0.0:
		driver_arm.set_meta("wave", w - delta)
		driver_arm.rotation.z = 2.4 + sin(w * 12.0) * 0.3
	else:
		driver_arm.rotation.z = 0.0
	var step := speed * delta
	if d.length() <= step:
		car.global_position = Vector3(target.x, 0, target.z)
		_car_path.remove_at(0)
	elif speed > 0.0:
		car.global_position += fwd * step
		car.rotation.y = lerp_angle(car.rotation.y, atan2(-fwd.x, -fwd.z), 6.0 * delta)
	car_body.global_transform = car.global_transform
