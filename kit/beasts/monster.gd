extends Node3D
## Base des trois monstres quadrupèdes : modèle, matière, allures dérangées, attaque, cri, gestes de repos.
## Interface : animate(delta, speed, phase, clock, fright, lean, bank), strike(), cry(), set_fx(gore, dissolve, wet, glow).
const GAIT = preload("res://kit/beasts/gait.gd")
const SHADER = preload("res://kit/beasts/beast.gdshader")
const STRIKE := 0.74
const HIT := 0.36                    # instant du choc

var gait = GAIT.new()
var sk: Skeleton3D
var body: MeshInstance3D
var mat: ShaderMaterial
var rng := RandomNumberGenerator.new()
var age := 0.0
# cou et tête : angles courants, visés, vitesse de rappel
var pose := PackedFloat32Array([0, 0, 0, 0, 0, 0.1])       # cou1, cou2, tête (tangage) ; lacet ; roulis ; gueule
var goal := PackedFloat32Array([0, 0, 0, 0, 0, 0.1])
var pull := 6.0
var idle_neck := [0.0, 0.0, 0.0]     # réglages d'espèce (radians, + = vers le haut)
var run_neck := [0.0, 0.0, 0.0]
var low_neck := [-0.25, -0.35, -0.25]
var jaw_rest := 0.12
var jaw_max := 0.75
var jaw_side := 0.0                  # mâchoire décrochée : déport latéral
var lunge := Vector3(0, -0.10, -0.55)
var windup := Vector3(0, -0.12, 0.26)
var strike_neck := [[0.35, 0.30, -0.45], [-0.32, -0.25, 0.35]]
var glow_base := 2.2
var event := ""
var ev_t := 0.0
var ev_len := 1.0
var ev_a := 1.0
var next_ev := 2.0
var strike_t := -1.0
var cry_t := -1.0
var frozen := 0.0
var spasm := 0.0
var glow := 1.0
var _wag := 0.0
var _fear := 0.0
var _tail: Array[int] = []
var _n1: int; var _n2: int; var _hd: int; var _jw: int; var _br: int
var tail_curve := 0.0
var tail_amp := 0.16

func model() -> PackedScene: return null
func sheets() -> Array: return []
func tune() -> void: pass

func _ready() -> void:
	rng.randomize()
	var n: Node3D = model().instantiate()
	add_child(n)
	sk = n.find_children("*", "Skeleton3D", true, false)[0]
	body = n.find_children("*", "MeshInstance3D", true, false)[0]
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	var t := sheets()
	mat.set_shader_parameter("albedo_tex", t[0])
	mat.set_shader_parameter("normal_tex", t[1])
	mat.set_shader_parameter("orm_tex", t[2])
	mat.set_shader_parameter("rest_size", body.mesh.get_aabb().size)
	mat.set_shader_parameter("glow", glow_base)
	body.material_override = mat
	body.extra_cull_margin = 1.0
	gait.setup(sk)
	_n1 = gait.ids["neck1"]; _n2 = gait.ids["neck2"]; _hd = gait.ids["head"]; _jw = gait.ids["jaw"]; _br = gait.ids["breath"]
	for i in range(1, 9):
		if gait.ids.has("tail%d" % i): _tail.append(gait.ids["tail%d" % i])
	tune()
	next_ev = rng.randf_range(1.0, 3.0)
	animate(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)

func strike() -> void:
	strike_t = 0.0
	event = ""
	frozen = 0.0

func striking() -> bool:
	return strike_t >= 0.0

func cry() -> void:
	cry_t = 0.0
	event = ""

func set_fx(gore: float, dissolve: float, wet: float, g: float) -> void:
	mat.set_shader_parameter("gore", gore)
	mat.set_shader_parameter("dissolve", dissolve)
	mat.set_shader_parameter("wet", wet)
	glow = g

func mouth() -> Vector3:
	## Position de la gueule dans le repère de la créature.
	return sk.get_bone_global_pose(_jw).origin.lerp(sk.get_bone_global_pose(_hd) * mouth_off, 0.75)
var mouth_off := Vector3(0, -0.1, -0.45)

func _pick_event(moving: bool) -> void:
	## Jamais deux fois le même geste de suite ; durées et amplitudes tirées au sort.
	var all := ["guet", "devisse", "spasme", "flaire", "fige", "ebroue", "penche"] if not moving else ["spasme", "devisse", "fige"]
	var e: String = all[rng.randi() % all.size()]
	if e == _last: e = all[(all.find(e) + 1) % all.size()]
	_last = e
	event = e
	ev_t = 0.0
	ev_a = rng.randf_range(0.65, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	ev_len = {"guet": rng.randf_range(1.6, 4.0), "devisse": rng.randf_range(1.2, 2.6), "spasme": rng.randf_range(0.3, 0.8), "flaire": rng.randf_range(2.0, 4.5),
		"fige": rng.randf_range(0.25, 0.9), "ebroue": 0.9, "penche": rng.randf_range(1.5, 3.5)}[e]
	if moving: ev_len = minf(ev_len, 0.7)
	next_ev = ev_len + (rng.randf_range(1.0, 5.5) if not moving else rng.randf_range(2.0, 7.0))
var _last := ""

func animate(delta: float, speed: float, _phase: float, clock: float, fright: float, lean: float, bank: float) -> void:
	if sk == null: return
	age += delta
	var dt := minf(delta, 0.1)
	next_ev -= dt
	var moving := speed > 0.4
	if next_ev <= 0.0 and strike_t < 0.0 and cry_t < 0.0: _pick_event(moving)
	var run := clampf(speed / 6.0, 0.0, 1.0)
	_fear = lerpf(_fear, clampf(fright, 0.0, 1.0), 1.0 - exp(-8.0 * dt))
	pull = 6.0
	for i in 3: goal[i] = lerpf(idle_neck[i], run_neck[i], run)
	goal[3] = 0.10 * sin(age * 0.43) * (1.0 - run)
	goal[4] = 0.06 * sin(age * 0.31 + 1.0)
	goal[5] = jaw_rest + 0.05 * sin(age * 1.7) + 0.12 * run + 0.35 * _fear
	var sh := Vector3.ZERO
	var tl := Vector3(lean * 0.6, 0.0, bank)
	var cr := Vector3.ZERO
	spasm = 0.0
	if event != "":
		ev_t += dt
		var u := ev_t / ev_len
		if u >= 1.0: event = ""
		match event:
			"guet":
				goal[3] = 0.75 * ev_a; goal[0] += 0.18; goal[1] += 0.10; pull = 11.0
			"devisse":                                   # la tête se dévisse par crans, puis revient d'un coup sec
				goal[4] = ev_a * (0.6 + 1.3 * floorf(u * 5.0) / 5.0) if u < 0.86 else 0.0; pull = 22.0
			"spasme":
				spasm = sin(PI * u)
			"flaire":
				for i in 3: goal[i] = low_neck[i]
				goal[3] = 0.35 * sin(age * 1.3); goal[5] = jaw_rest * 0.6; pull = 3.5; sh.y = -0.06
			"fige":
				frozen = 0.05
			"ebroue":
				var q := sin(PI * u); goal[4] = sin(age * 38.0) * 0.55 * q; tl.z += sin(age * 38.0 + 1.0) * 0.10 * q; cr.z = -sin(age * 38.0) * 0.12 * q; pull = 40.0
			"penche":
				goal[4] = 0.7 * ev_a; goal[3] = -0.25 * ev_a; pull = 2.6
	var hit := 0.0
	if cry_t >= 0.0:
		cry_t += dt
		var u := cry_t / 1.5
		if u >= 1.0: cry_t = -1.0
		else:
			var q := smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.75, 1.0, u))
			goal[0] = lerpf(goal[0], 0.30, q); goal[1] = lerpf(goal[1], 0.35, q); goal[2] = lerpf(goal[2], 0.25, q)
			goal[5] = lerpf(goal[5], jaw_max, q); goal[4] += 0.09 * sin(age * 47.0) * q; goal[3] += 0.05 * sin(age * 53.0) * q; pull = 14.0
			sh += Vector3(0, -0.05, 0.08) * q
	if strike_t >= 0.0:
		strike_t += dt
		var t := strike_t
		if t >= STRIKE: strike_t = -1.0
		var a := smoothstep(0.0, 0.17, t) * (1.0 - smoothstep(0.20, 0.30, t))      # anticipation : le corps se ramasse
		hit = smoothstep(0.20, HIT, t) * (1.0 - smoothstep(0.42, STRIKE, t))        # détente
		sh += windup * a + lunge * hit
		tl.x += 0.10 * a - 0.12 * hit
		for i in 3: goal[i] = goal[i] + strike_neck[0][i] * a + strike_neck[1][i] * hit
		goal[3] *= 1.0 - a; goal[4] = 0.35 * a * ev_a - 0.2 * hit * ev_a
		goal[5] = lerpf(jaw_rest, jaw_max, maxf(a, smoothstep(0.18, 0.30, t))) if t < HIT + 0.02 else jaw_rest * 0.4
		pull = 30.0
	if strike_t < 0.0:
		frozen -= dt
	var jit := (spasm + _fear * 0.35) * 0.10
	if jit > 0.001:
		goal[3] += jit * 2.2 * sin(age * 61.0); goal[4] += jit * 2.6 * sin(age * 47.0 + 1.0); cr.y += jit * sin(age * 71.0); tl.z += jit * 0.5 * sin(age * 57.0); pull = maxf(pull, 26.0)
	sh.z -= 0.10 * _fear * -1.0
	if frozen <= 0.0 or strike_t >= 0.0:
		var k := 1.0 - exp(-pull * dt)
		for i in 5: pose[i] = lerpf(pose[i], goal[i], k)
		pose[5] = lerpf(pose[5], goal[5], 1.0 - exp(-26.0 * dt))
		gait.shift = gait.shift.lerp(sh, 1.0 - exp(-32.0 * dt))
		gait.tilt = gait.tilt.lerp(tl, 1.0 - exp(-24.0 * dt))
		gait.chest_rot = cr
	_extra(dt, speed, run, hit)
	gait.update(dt, global_transform, speed)
	# la tête compense le tronc ; le regard reste planté
	var e: Vector3 = gait.q_chest.get_euler()
	var nod := 0.045 * sin(TAU * gait.cyc * 2.0 + 0.4) * clampf(speed, 0.0, 1.0)
	sk.set_bone_pose_rotation(_n1, Quaternion.from_euler(Vector3(pose[0] - e.x * 0.6 + nod, pose[3] * 0.35 - e.y * 0.5, -e.z * 0.4)))
	sk.set_bone_pose_rotation(_n2, Quaternion.from_euler(Vector3(pose[1] - e.x * 0.3 - nod * 0.4, pose[3] * 0.35, pose[4] * 0.25)))
	sk.set_bone_pose_rotation(_hd, Quaternion.from_euler(Vector3(pose[2] - nod * 0.6, pose[3] * 0.40, pose[4] * 0.75)))
	sk.set_bone_pose_rotation(_jw, Quaternion.from_euler(Vector3(-pose[5], jaw_side * (1.0 + 0.4 * sin(age * 2.3)), jaw_side * 0.8)))
	if frozen <= 0.0:
		_wag += dt * (1.6 + 2.0 * run)
		var br := 1.0 + 0.022 * sin(age * (2.0 + 2.5 * run)) + 0.02 * _fear * sin(age * 14.0)
		sk.set_bone_pose_scale(_br, Vector3(br, 1.0 + (br - 1.0) * 0.6, 1.0))
		for i in _tail.size():
			var f := float(i)
			var whip := hit * 0.35 * sin(age * 24.0 - f * 0.9)
			sk.set_bone_pose_rotation(_tail[i], Quaternion.from_euler(Vector3(tail_curve + 0.07 * sin(_wag * 1.3 - f * 0.7) + 0.05 * gait.bounce * 10.0, tail_amp * sin(_wag - f * 0.85) * (0.6 + 0.25 * f) + whip, 0.0)))
	var fl := 0.82 + 0.18 * sin(age * 9.1) * sin(age * 5.3) + 0.8 * _fear + (0.7 if strike_t >= 0.0 else 0.0)
	mat.set_shader_parameter("glow", glow_base * glow * fl)
	var dr: Vector3 = global_transform.basis.inverse() * gait.vel * -0.11
	mat.set_shader_parameter("drift", dr.limit_length(0.9))

func _extra(_dt: float, _speed: float, _run: float, _hit: float) -> void: pass
