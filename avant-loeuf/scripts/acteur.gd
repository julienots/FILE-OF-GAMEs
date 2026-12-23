class_name Acteur extends CharacterBody3D
## Base des bêtes et des gens : se déplace vers un point, contourne ce qui gêne, suit le sol, prévient quand il arrive.
signal arrive
var jeu: Node3D
var cap := 0.0
var but = null                        # Vector3 ou null
var allure := 1.0
var rayon := .25                      # distance d'arrivée
var tour := 5.0                       # vivacité du demi-tour
var libre := true                     # faux : porté, en film, couché : aucune physique
var _limite := 0.0
var _bloc := 0.0
var _ecart := 0.0
var _ecart_t := 0.0
var _v := 0.0
var vy := 0.0
var _forme := CapsuleShape3D.new()

func _corps(r: float, h: float) -> void:
	collision_layer = 4; collision_mask = 1; floor_max_angle = deg_to_rad(56); floor_snap_length = .15
	var c := CollisionShape3D.new(); _forme.radius = r; _forme.height = h; c.shape = _forme; c.position.y = h * .5 + .005; add_child(c)

## Va au point p à l'allure v. Garanti d'arriver : au bout du temps prévu, on l'y pose.
func va(p: Vector3, v := 1.0, r := .25) -> void:
	but = p; allure = v; rayon = r; _limite = 3.0 + global_position.distance_to(p) / maxf(v, .05) * 2.2; _bloc = 0.0
func stop() -> void: but = null
func place(p: Vector3, c := 0.0) -> void:
	global_position = p; cap = c; rotation.y = c; velocity = Vector3.ZERO; _v = 0.0; but = null; reset_physics_interpolation()
func vers(p: Vector3) -> void: cap = atan2(-(p.x - global_position.x), -(p.z - global_position.z))
func plat(p: Vector3) -> float: return Vector2(p.x - global_position.x, p.z - global_position.z).length()
func vitesse() -> float: return _v

func _physics_process(dt: float) -> void:
	if not libre: _v = 0.0; return
	var veut := 0.0; var a := cap
	if but != null:
		var d: Vector3 = but - global_position; d.y = 0; _limite -= dt
		if d.length() < rayon: but = null; arrive.emit()
		elif _limite < 0.0: var b: Vector3 = but; b.y = jeu.hauteur_sol(b); global_position = b; but = null; arrive.emit()
		else:
			veut = minf(allure, maxf(.12, d.length() * 3.0)); a = atan2(-d.x, -d.z)
			_ecart_t -= dt
			if _ecart_t < 0.0: _ecart_t = .18; _ecart = _contourne(a, minf(d.length(), .55 + allure * .35))
			a += _ecart
	var e := wrapf(a - cap, -PI, PI); cap += e * (1.0 - exp(-tour * dt)); rotation.y = cap
	_v = move_toward(_v, veut * clampf(cos(e) + .15, .1, 1.0), (2.5 + allure * 3.0) * dt)
	if _v < .01 and but == null and is_on_floor() and vy <= 0.0: velocity = Vector3.ZERO; return
	var f := -global_basis.z; vy = (vy - 9.8 * dt) if not is_on_floor() or vy > 0.0 else -.5
	velocity = Vector3(f.x * _v, vy, f.z * _v); move_and_slide()
	if is_on_floor() and vy < 0.0: vy = 0.0
	if but != null and get_real_velocity().length() < veut * .25:
		_bloc += dt
		if _bloc > .5: _bloc = 0.0; vy = 2.3; _ecart = (1.2 if randf() < .5 else -1.2); _ecart_t = .6
	else: _bloc = 0.0
	if global_position.y < -20.0: var p := global_position; p.y = jeu.hauteur_sol(p); global_position = p

func _contourne(a: float, l: float) -> float:
	var e := get_world_3d().direct_space_state; var o := global_position + Vector3.UP * minf(_forme.height * .55, .5)
	for k: float in [0.0, .5, -.5, 1.0, -1.0, 1.6, -1.6]:
		var s := signf(_ecart) if _ecart != 0.0 else 1.0; var b := a + k * s; var d := Vector3(-sin(b), 0, -cos(b)); var c := Vector3(d.z, 0, -d.x) * _forme.radius
		if not e.intersect_ray(PhysicsRayQueryParameters3D.create(o + c, o + c + d * l, 1)) and not e.intersect_ray(PhysicsRayQueryParameters3D.create(o - c, o - c + d * l, 1)): return k * s
	return 2.2
