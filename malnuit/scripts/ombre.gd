class_name Ombre extends Node3D
## Le corps de la Malnuit : squelette animé par ressorts, étoffe qui traîne, fumée noire, apparition.
var colere := 0.0
var voile := 0.0
var vitesse := Vector3.ZERO    # monde, écrite par le joueur
var geste := ""                # "", tendre, griffer, peser
var sk: Skeleton3D
var _m: Array[ShaderMaterial] = []
var _b := {}
var _r := {}
var _t := 0.0
var _g := 0.0
var _tr := Vector3.ZERO
var _tv := Vector3.ZERO
var _lac := 0.0
var _yaw := 0.0
var _tour := 0.0
var _reg := Vector2.ZERO
var regard: Node3D
var fumee: CPUParticles3D
var yeux: Array[MeshInstance3D] = []

func _ready() -> void:
	var s: Node3D = load("res://models/malnuit.glb").instantiate()
	add_child(s)
	sk = s.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = s.find_children("*", "MeshInstance3D", true, false)[0]
	mi.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4.5, 4))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in mi.mesh.get_surface_count():
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/ombre.gdshader")
		m.set_shader_parameter("etoffe", 1.0 if mi.mesh.surface_get_material(i).resource_name == "drap" else 0.0)
		mi.set_surface_override_material(i, m)
		_m.append(m)
	mi.layers = 1 | 2 | 4 | 8 | 16
	for i in sk.get_bone_count():
		_b[sk.get_bone_name(i)] = i
		_r[sk.get_bone_name(i)] = sk.get_bone_rest(i).basis.get_rotation_quaternion()
	var at := BoneAttachment3D.new()
	at.bone_name = "tete"
	sk.add_child(at)
	for x in [-0.040, 0.040]:
		var h := Fx.halo(at, Vector3.ZERO, 0.11, Color(0.55, 0.72, 1.0, 0.75))
		var g := sk.get_bone_global_rest(_b["tete"]).affine_inverse() * Vector3(x, 1.858, -0.245)
		h.position = g
		yeux.append(h)
	fumee = CPUParticles3D.new()
	fumee.amount = 34; fumee.lifetime = 1.7; fumee.local_coords = false
	fumee.mesh = Fx.carte(1.0, Fx.mat_fumee(true))
	fumee.position = Vector3(0, 0.35, 0.15)
	fumee.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; fumee.emission_box_extents = Vector3(0.3, 0.4, 0.3)
	fumee.direction = Vector3.UP; fumee.spread = 60.0
	fumee.initial_velocity_min = 0.05; fumee.initial_velocity_max = 0.3
	fumee.gravity = Vector3(0, -0.12, 0)
	fumee.angle_min = -180; fumee.angle_max = 180; fumee.angular_velocity_min = -30; fumee.angular_velocity_max = 30
	fumee.scale_amount_min = 0.35; fumee.scale_amount_max = 0.8
	fumee.scale_amount_curve = Fx.courbe([[0, 0.5], [1, 1.3]])
	fumee.color_ramp = Fx.degrade([[0.0, Color(0.006, 0.008, 0.012, 0)], [0.2, Color(0.006, 0.008, 0.012, 0.5)], [1.0, Color(0.01, 0.012, 0.018, 0)]])
	fumee.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fumee.layers = 1
	add_child(fumee)

func agir(g: String) -> void:
	geste = g
	_g = 1.0

func _pose(b: String, e: Vector3) -> void:
	# Rotation donnée dans le repère du corps (x : penche en avant si négatif), appliquée autour de l'os.
	if not _b.has(b): return
	var i: int = _b[b]
	var rest := sk.get_bone_global_rest(i).basis.get_rotation_quaternion()
	var q := rest.inverse() * Quaternion.from_euler(e) * rest
	sk.set_bone_pose_rotation(i, (_r[b] * q).normalized())

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_t += dt
	_g = maxf(0.0, _g - dt / 0.75)
	var v := global_basis.inverse() * vitesse if is_inside_tree() else Vector3.ZERO
	# Étoffe : un ressort suit la vitesse avec retard.
	var but := Vector3(clampf(-v.x * 0.16, -0.9, 0.9), clampf(-v.y * 0.12, -0.5, 0.7), clampf(-v.z * 0.16, -1.0, 1.0))
	_tv += ((but - _tr) * 38.0 - _tv * 7.5) * dt
	_tr += _tv * dt
	var y := global_rotation.y
	_lac = lerpf(_lac, clampf(angle_difference(_yaw, y) / maxf(dt, 0.001), -6, 6), 1.0 - exp(-6.0 * dt))
	_yaw = y
	for m in _m:
		m.set_shader_parameter("traine", _tr + Vector3(_lac * 0.05, 0, 0))
		m.set_shader_parameter("voile", voile)
		m.set_shader_parameter("colere", colere)
	var allure := clampf(Vector2(v.x, v.z).length() / 6.0, 0.0, 1.0)
	var av := clampf(-v.z / 6.0, -1.0, 1.0)
	var c := colere
	var res := sin(_t * 1.15)
	position.y = 0.045 * sin(_t * 1.5) + 0.12 * c
	scale = Vector3.ONE * (1.0 + 0.16 * c)
	var spasme := c * sin(_t * 47.0) * 0.05
	_pose("racine", Vector3(-0.10 * av, 0, clampf(-v.x * 0.03, -0.2, 0.2)))
	_pose("buste", Vector3(-0.30 * av - 0.05 + 0.03 * res + 0.22 * c, 0.05 * sin(_t * 0.7), _lac * 0.03 + spasme))
	var but_r := Vector2.ZERO
	if regard and is_instance_valid(regard):
		var q := to_local(regard.global_position + Vector3.UP * 1.4) - Vector3(0, 1.8, 0)
		if q.z < 0.6 * q.length(): but_r = Vector2(clampf(atan2(-q.x, -q.z), -1.1, 1.1), clampf(atan2(q.y, Vector2(q.x, q.z).length()), -0.6, 0.5))
	_reg = _reg.lerp(but_r, 1.0 - exp(-5.0 * dt))
	_pose("cou", Vector3(0.22 * av + _reg.y * 0.4 - 0.2 * c, _reg.x * 0.4, 0.04 * sin(_t * 0.53)))
	_pose("tete", Vector3(0.12 * av + _reg.y * 0.6 - 0.1 * c, _reg.x * 0.6, 0.10 * sin(_t * 0.41 + 1.0) + 0.32 * c * sin(_t * 2.1) + spasme * 2.0))
	_pose("machoire", Vector3(-0.06 - 0.03 * res - 0.62 * c, 0, spasme))
	var g := sin(_g * PI)
	for s in [["g", -1.0], ["d", 1.0]]:
		var n: String = s[0]
		var k: float = s[1]
		var w := sin(_t * 0.9 + k)
		var tend := g if geste == "tendre" and k > 0 or geste == "peser" else 0.0
		var grif := g if geste == "griffer" else 0.0
		_pose("bras_" + n, Vector3(-0.35 * allure + 0.06 * w + 0.5 * c + 1.25 * tend + 1.0 * grif, 0.0, k * (0.10 + 0.05 * w + 0.85 * c + 0.1 * allure + 0.5 * grif * k)))
		_pose("avant_" + n, Vector3(0.18 + 0.08 * w + 0.35 * allure + 0.75 * c - 0.1 * tend, 0, -k * 0.25 * c))
		_pose("main_" + n, Vector3(0.1 * w - 0.35 * c + 0.35 * tend, 0, 0))
		for f in 5:
			var o := sin(_t * 1.7 + f * 0.9 + k) * 0.10
			var serre := 0.10 + o - 0.45 * c - 0.3 * tend + 0.8 * grif * smoothstep(0.5, 0.2, _g)
			_pose("doigt%da_%s" % [f, n], Vector3(-serre * 0.6, 0, k * (f - 1.7) * (0.05 + 0.16 * c + 0.12 * tend)))
			_pose("doigt%db_%s" % [f, n], Vector3(-serre * 0.8 - 0.25 * c, 0, 0))
	for h in yeux:
		h.scale = Vector3.ONE * (0.11 + 0.16 * c) * (1.0 - voile)
		h.visible = voile < 0.6
	fumee.emitting = voile < 0.9
