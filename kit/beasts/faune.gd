extends Node3D
## Cerf, biche, sanglier, loup, lapin, corbeau : modèle, pelage, allures et gestes. hunt/fauna.gd garde les règles et
## règle seulement 'kind' (avant add_child), 'state' et 'far', puis appelle animate() à chaque image.
const GAIT = preload("res://kit/beasts/gait.gd")
const SHADER = preload("res://kit/beasts/beast.gdshader")
const NEAR := 24.0                                       # au-delà : maillage léger
## allure : vitesses de référence, foulées, appuis, levers, balancements ; cou : [guet, course, chasse] ; nez (repère de la tête)
const DATA := {
	"cerf": {"top": [1.2, 3.2, 8.2], "stride": [1.30, 2.2, 4.6], "duty": [0.65, 0.45, 0.27], "lift": [0.09, 0.15, 0.24], "bob": [0.010, 0.035, 0.075], "toe": -0.055, "len": 1.0, "flex": 0.20,
		"neck": [[-0.16, 0.02, 0.10], [-0.48, -0.10, 0.28], [-0.30, -0.10, 0.10]], "nose": Vector3(0, -0.20, -0.30), "graze": [0.80, 0.42, -0.22], "crouch": 0.02},
	"biche": {"top": [1.2, 3.0, 8.4], "stride": [1.20, 2.0, 4.3], "duty": [0.65, 0.45, 0.27], "lift": [0.08, 0.14, 0.24], "bob": [0.010, 0.035, 0.08], "toe": -0.05, "len": 0.88, "flex": 0.22,
		"neck": [[-0.20, 0.04, 0.12], [-0.46, -0.10, 0.26], [-0.30, -0.10, 0.10]], "nose": Vector3(0, -0.18, -0.27), "graze": [0.80, 0.42, -0.22], "crouch": 0.02},
	"sanglier": {"top": [1.0, 2.6, 6.4], "stride": [0.85, 1.35, 2.7], "duty": [0.64, 0.46, 0.32], "lift": [0.05, 0.09, 0.15], "bob": [0.008, 0.022, 0.05], "toe": -0.045, "len": 0.72, "flex": 0.16,
		"neck": [[0.10, 0.05, 0.05], [0.0, -0.05, 0.05], [-0.22, -0.12, -0.10]], "nose": Vector3(0, -0.21, -0.36), "graze": [0.60, 0.40, 0.0], "crouch": 0.01},
	"loup": {"top": [1.4, 3.2, 6.9], "stride": [1.05, 1.7, 3.5], "duty": [0.63, 0.44, 0.26], "lift": [0.07, 0.11, 0.18], "bob": [0.008, 0.024, 0.06], "toe": -0.045, "len": 0.70, "flex": 0.32,
		"neck": [[0.08, 0.05, 0.0], [-0.48, -0.16, 0.36], [-0.70, -0.22, 0.50]], "nose": Vector3(0, -0.03, -0.34), "graze": [0.80, 0.35, -0.15], "crouch": 0.015},
	"lapin": {"top": [0.8, 2.5, 6.5], "stride": [0.42, 0.80, 1.65], "duty": [0.58, 0.42, 0.26], "lift": [0.035, 0.06, 0.09], "bob": [0.022, 0.05, 0.10], "toe": -0.015, "len": 0.22, "flex": 0.38,
		"neck": [[0.22, 0.15, 0.0], [-0.15, -0.05, 0.12], [0, 0, 0]], "nose": Vector3(0, -0.03, -0.08), "graze": [0.4, 0.4, 0.2], "crouch": 0.0},
	"corbeau": {},
}
static var _mats := {}
static var _graze := {}

var kind := "cerf"
var state := "graze"
var far := 0.0                       # distance à la caméra
var fly := 0.0                       # 0 posé, 1 en vol (corbeau)
var body: MeshInstance3D
var body_far: MeshInstance3D
var sk: Skeleton3D
var gait
var rng := RandomNumberGenerator.new()
var _d: Dictionary
var _id := {}
var _acc := 0.0
var _skip := 0
var _age := 0.0
var _w := 1.0                        # poids « tête basse »
var _want_low := true
var _switch := 0.0
var _look := 0.0
var _look_to := 0.0
var _jolt := 0.0
var _bite := 0.0
var _ear := 0.0
var _was := "graze"
var _n := PackedFloat32Array([0, 0, 0])
var _flap := 0.0
var _hop := 0.0
var _crow := false
var _i_neck1 := -1; var _i_neck2 := -1; var _i_head := -1; var _i_jaw := -1; var _i_ear_l := -1; var _i_ear_r := -1; var _i_breath := -1
var _tail: Array[int] = []
var _len := 1.0; var _v2 := 8.0; var _gz := Vector2.ZERO

static func fur(k := "cerf") -> ShaderMaterial:
	if not _mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		for t in ["albedo", "normal", "orm"]:
			m.set_shader_parameter(t + "_tex", load("res://kit/beasts/%s_%s.png" % [k, t]))
		m.set_shader_parameter("glow", 0.35)
		m.set_shader_parameter("glow_color", Vector3(0.55, 0.75, 0.45) if k != "loup" else Vector3(0.95, 0.7, 0.25))
		m.set_shader_parameter("flesh", 0.12)
		m.set_shader_parameter("fuzz", 0.0 if k == "corbeau" else 0.45)
		_mats[k] = m
	return _mats[k]

func _ready() -> void:
	rng.randomize()
	_d = DATA[kind]
	_crow = kind == "corbeau"
	var n: Node3D = (load("res://kit/beasts/%s.glb" % kind) as PackedScene).instantiate()
	add_child(n)
	sk = n.find_children("*", "Skeleton3D", true, false)[0]
	for m in n.find_children("*", "MeshInstance3D", true, false):
		m.material_override = fur(kind)
		m.extra_cull_margin = 0.4
		if "_far" in m.name: body_far = m
		else: body = m
	fur(kind).set_shader_parameter("rest_size", body.mesh.get_aabb().size)
	body_far.visible = false
	body_far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_age = rng.randf() * 20.0
	_switch = rng.randf_range(1.0, 7.0)
	for i in sk.get_bone_count(): _id[sk.get_bone_name(i)] = i
	if _crow:
		_wings(0.0)
		return
	gait = GAIT.new()
	for q in ["top", "stride", "duty", "lift", "bob", "toe", "crouch"]: gait.set(q, _d[q])
	gait.scale_len = _d["len"]; gait.spine_flex = _d["flex"]; gait.idle_step = 0.13 * _d["len"]
	gait.up_trot = _d["top"][0] * 1.75; gait.up_gallop = lerpf(_d["top"][1], _d["top"][2], 0.35)
	if kind == "lapin":
		gait.offs = [[0.50, 0.56, 0.0, 0.03], [0.50, 0.57, 0.0, 0.03], [0.46, 0.56, 0.0, 0.04]]; gait.up_trot = 1.6
	gait.setup(sk)
	if not _graze.has(kind): _graze[kind] = _reach()
	_gz = _graze[kind]; _len = _d["len"]; _v2 = _d["top"][2]
	for o in ["neck1", "neck2", "head", "jaw", "ear_l", "ear_r", "breath"]: set("_i_" + o, _id[o])
	while _id.has("tail%d" % (_tail.size() + 1)): _tail.append(_id["tail%d" % (_tail.size() + 1)])

func _reach() -> Vector2:
	## (angle du cou, bascule du tronc) qui posent le museau au sol sans replier le cou sous le corps.
	var g: Array = _d["graze"]
	var best := Vector2(-1.0, 0.0)
	var low := 9.0
	for j in 9:
		var t := -0.04 * j
		var q0 := Quaternion(Vector3.RIGHT, t)
		var base: Vector3 = gait.rest["hips"] + Vector3(0, t * 0.12 * float(_d["len"]), 0) + q0 * (gait.rest["neck1"] - gait.rest["hips"])
		for i in 60:
			var a := -0.04 * i
			var q := q0 * Quaternion(Vector3.RIGHT, a * g[0])
			var n: Vector3 = q * (gait.rest["neck2"] - gait.rest["neck1"])
			q = q * Quaternion(Vector3.RIGHT, a * g[1])
			var m: Vector3 = q * (gait.rest["head"] - gait.rest["neck2"])
			if m.z > -0.25 * m.length(): break
			q = q * Quaternion(Vector3.RIGHT, a * g[2])
			var y: float = (base + n + m + q * (_d["nose"] as Vector3)).y
			if y < low - 0.004:
				low = y
				best = Vector2(a, t)
			if y < 0.03: return best
	return best

func startle() -> void: _jolt = 1.0
func bite() -> void: _bite = 1.0
func lift_y() -> float: return 0.0

func die() -> void:
	## Pose de carcasse : pattes repliées, cou relâché. Le nœud est couché par hunt/fauna.gd.
	state = "dead"
	body_far.visible = false; body.visible = true
	if _crow: return
	var r := func(b: String, x: float, z := 0.0) -> void: sk.set_bone_pose_rotation(_id[b], Quaternion.from_euler(Vector3(x, 0, z)))
	sk.set_bone_pose_position(_id["hips"], gait.rest["hips"])
	for b in ["hips", "spine", "chest"]: r.call(b, 0.05)
	r.call("neck1", -0.25, 0.10); r.call("neck2", 0.20, 0.12); r.call("head", 0.35, 0.1); r.call("jaw", -0.30)
	for s in ["l", "r"]:
		var u := rng.randf_range(0.7, 1.2)
		r.call("scap_" + s, 0.15 * u); r.call("hum_" + s, 0.35 * u); r.call("rad_" + s, 0.25 * u); r.call("can_" + s, -0.75 * u); r.call("fpaw_" + s, -0.6)
		r.call("fem_" + s, -0.35 * u); r.call("tib_" + s, 0.30 * u); r.call("met_" + s, -0.25 * u); r.call("hpaw_" + s, -0.6)

func animate(delta: float, speed: float, _phase := 0.0, _clock := 0.0, fright := 0.0, lean := 0.0, bank := 0.0) -> void:
	if state == "dead" or sk == null: return
	_acc += delta
	_skip += 1
	var every := 1 if far < 14.0 else (2 if far < 28.0 else (4 if far < 50.0 else 8))
	if _skip < every: return
	_skip = 0
	var dt := minf(_acc, 0.25)
	_acc = 0.0
	var light := far > NEAR
	if light == body.visible:
		body.visible = not light
		body_far.visible = light
	_age += dt
	if state != _was:
		if state in ["flee", "charge", "hunt"] and _was == "graze": _jolt = 1.0
		_was = state
	_jolt = move_toward(_jolt, 0.0, dt * 3.0)
	_bite = move_toward(_bite, 0.0, dt * 3.2)
	if _crow: _bird(dt, speed); return
	# tête : broute, guette, court
	_switch -= dt
	if _switch <= 0.0:
		_want_low = not _want_low
		_switch = rng.randf_range(4.0, 11.0) if _want_low else rng.randf_range(1.2, 4.5)
		_look_to = rng.randf_range(-0.9, 0.9)
	var low := 1.0 if state == "graze" and speed < 0.2 and _want_low else 0.0
	if kind == "loup" and state == "graze": low = 0.6 * float(_want_low) if speed < 0.2 else 0.3
	_w = lerpf(_w, low, 1.0 - exp(-(2.6 if low > _w else 5.5) * dt))
	var run := clampf(speed / _v2, 0.0, 1.0)
	var N: Array = _d["neck"]
	var T: Array = N[2] if state in ["hunt", "charge"] else N[1]
	var rw := 1.0 if state in ["hunt", "charge"] else smoothstep(0.1, 0.6, run)
	var a: float = _gz.x
	var g: Array = _d["graze"]
	var k := 1.0 - exp(-9.0 * dt)
	for i in 3:
		var up: float = lerpf(N[0][i], T[i], rw) + (0.16 if i < 2 else -0.1) * _jolt
		_n[i] = lerpf(_n[i], lerpf(up, a * g[i], _w), k)
	_look = lerpf(_look, 0.0 if speed > 0.3 else _look_to * (1.0 - 0.65 * _w), 1.0 - exp(-5.0 * dt))
	gait.shift = Vector3(0, 0.12 * _gz.y * _w * _len - 0.05 * _jolt * _len, 0.08 * _bite * -1.0)
	gait.tilt = Vector3(lean + _gz.y * _w, 0.0, bank)
	gait.update(dt, global_transform, speed)
	var e: Vector3 = gait.q_chest.get_euler()
	var nod := 0.05 * sin(TAU * gait.cyc * 2.0 + 0.4) * clampf(speed, 0.0, 1.0) * (1.0 - rw)
	var tear := 0.05 * sin(_age * 5.2) * maxf(sin(_age * 0.9), 0.0) * _w
	_q(_i_neck1, Vector3(_n[0] - e.x * 0.6 * (1.0 - _w) + nod, _look * 0.3, 0.0))
	_q(_i_neck2, Vector3(_n[1] - e.x * 0.3 * (1.0 - _w) - nod * 0.4, _look * 0.3, 0.0))
	_q(_i_head, Vector3(_n[2] - nod * 0.6 + tear - 0.3 * _bite, _look * 0.4, 0.08 * sin(_age * 0.37) + tear))
	if far > NEAR: return
	var chew := maxf(0.0, sin(_age * 9.0)) * 0.10 * (1.0 if kind != "loup" else 0.2) * maxf(sin(_age * 0.45 + 1.0), 0.0) * (1.0 - run)
	_q(_i_jaw, Vector3(-chew - (0.28 * rw if kind == "loup" else 0.05 * rw) - 0.75 * sin(PI * _bite), 0, 0))
	_ear -= dt
	if _ear < -0.25: _ear = rng.randf_range(0.6, 4.0)
	var fl := sin(PI * clampf(-_ear / 0.25, 0.0, 1.0))
	var back := (0.75 * rw if kind != "lapin" else 1.05 * rw)
	_q(_i_ear_l, Vector3(back - 0.12 * (1.0 - _w), 0.25 * sin(_age * 0.7) + fl * 0.7, 0)); _q(_i_ear_r, Vector3(back - 0.12 * (1.0 - _w) - 0.5 * fl, 0.25 * sin(_age * 0.53 + 2.0), 0))
	var tw := sin(_age * 3.1) * maxf(sin(_age * 0.61), 0.0)
	var i := 0
	for t in _tail:
		i += 1
		var base := (0.55 * rw if kind == "loup" else (1.1 * rw if kind in ["biche", "cerf", "sanglier"] else 0.0)) if i == 1 else 0.0
		_q(t, Vector3(base + 0.05 * sin(_age * 2.2 - i), (0.10 + 0.05 * i) * sin(_age * (1.9 + 3.0 * run) - i * 0.8) * (0.5 + run) + (0.4 * tw if kind != "loup" else 0.0), 0))
	var b := 1.0 + 0.016 * sin(_age * (1.6 + 5.0 * run)) + 0.02 * fright
	sk.set_bone_pose_scale(_i_breath, Vector3(b, 1.0 + (b - 1.0) * 0.5, 1.0))

func _r(b: String, e: Vector3) -> void:
	sk.set_bone_pose_rotation(_id[b], Quaternion.from_euler(e))

func _q(b: int, e: Vector3) -> void:
	sk.set_bone_pose_rotation(b, Quaternion.from_euler(e))

# --- Corbeau --------------------------------------------------------------------------------------------------

func _wings(w: float) -> void:
	var a := maxf(w, 0.001)
	var c := maxf(1.0 - w, 0.001)
	for s in ["_l", "_r"]:
		sk.set_bone_pose_scale(_id["wa" + s], Vector3(a, a, a))
		sk.set_bone_pose_scale(_id["fold" + s], Vector3(c, c, c))

func _bird(dt: float, speed: float) -> void:
	var want := 1.0 if state == "fly" else fly
	var open: float = _hop
	_hop = move_toward(_hop, want, dt * 7.0)
	if open != _hop: _wings(smoothstep(0.0, 1.0, _hop))
	if _hop > 0.0:
		# battements amples au départ, puis séries de coups d'aile et planés
		var glide := smoothstep(0.55, 0.8, sin(_age * 0.9)) if state == "fly" and far > 12.0 else 0.0
		_flap = fmod(_flap + dt * lerpf(27.0, 6.0, glide), TAU)
		var am := lerpf(0.85, 0.06, glide) * _hop
		var z := am * sin(_flap) + 0.14 * glide + 0.08
		var y := 0.22 * cos(_flap) * am
		for s in [["_l", -1.0], ["_r", 1.0]]:
			_r("wa" + s[0], Vector3(0.16 * am * cos(_flap), y * s[1], z * s[1]))
			_r("wb" + s[0], Vector3(0.0, -y * s[1], (0.55 * am * sin(_flap - 0.9) - 0.12 * am) * s[1]))
			_r("wc" + s[0], Vector3(0.20 * am * cos(_flap - 0.6), 0.25 * am * maxf(cos(_flap), 0.0) * s[1], (0.50 * am * sin(_flap - 1.5) + 0.10 * glide) * s[1]))
			_r("tib" + s[0], Vector3(1.3 * _hop, 0, 0)); _r("met" + s[0], Vector3(-0.4 * _hop, 0, 0)); _r("hpaw" + s[0], Vector3(-0.9 * _hop, 0, 0))
		sk.set_bone_pose_position(_id["hips"], sk.get_bone_rest(_id["hips"]).origin + Vector3(0, -0.028 * am * sin(_flap - 0.3), 0))
		_r("hips", Vector3(0.10 - 0.05 * sin(_flap), 0, 0)); _r("neck1", Vector3(-0.45, 0, 0)); _r("head", Vector3(0.30, 0, 0)); _r("tail1", Vector3(0.12 * sin(_age * 2.0), 0.08 * sin(_age * 1.3), 0))
		return
	# au sol : pas dandinés, coups de bec, regards secs d'oiseau
	_switch -= dt
	if _switch <= 0.0:
		_want_low = rng.randf() < 0.4
		_switch = rng.randf_range(0.5, 1.3) if _want_low else rng.randf_range(0.6, 3.0)
		_look_to = rng.randf_range(-1.1, 1.1)
	_w = lerpf(_w, 1.0 if _want_low and speed < 0.2 else 0.0, 1.0 - exp(-11.0 * dt))
	_look = lerpf(_look, _look_to * (1.0 - _w), 1.0 - exp(-24.0 * dt))
	_flap = fmod(_flap + dt * speed * 17.0, TAU)
	var st := clampf(speed * 2.0, 0.0, 1.0)
	var peck := 0.25 * maxf(sin(_age * 13.0), 0.0) * _w
	sk.set_bone_pose_position(_id["hips"], sk.get_bone_rest(_id["hips"]).origin + Vector3(0, -0.012 * _w + 0.006 * absf(sin(_flap)) * st, 0))
	_r("hips", Vector3(-0.62 * _w, 0.10 * sin(_flap) * st, 0.10 * sin(_flap) * st))
	for s in [["_l", 0.0], ["_r", PI]]:
		var u := sin(_flap + s[1])
		var v := maxf(cos(_flap + s[1]), 0.0)
		_r("tib" + s[0], Vector3(0.62 * _w + (0.5 * u - 0.15 * v) * st, 0, 0)); _r("met" + s[0], Vector3(0.6 * v * st - 0.1 * u * st, 0, 0)); _r("hpaw" + s[0], Vector3((-0.4 * u - 0.7 * v) * st, 0, 0))
	_r("neck1", Vector3(-0.55 * _w - peck + 0.12 * sin(_flap * 2.0) * st, _look * 0.4, 0)); _r("head", Vector3(-0.35 * _w - peck, _look * 0.6, 0.3 * _look * (1.0 - _w)))
	_r("tail1", Vector3(0.05 * sin(_age * 3.0) + 0.12 * _w, 0, 0)); _r("jaw", Vector3(-0.25 * maxf(sin(_age * 0.8) - 0.85, 0.0) * 6.0, 0, 0))
