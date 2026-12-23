class_name Perso extends Node3D
## Personnage réaliste : corps riggé, animations captées, et poses de pouvoir calculées par-dessus (bras qui visent, vol, chocs).
const DIR := "res://models/human/"
static var _c := {}
static var _lib: AnimationLibrary
static var _info := {}
var nom := "soldat"
var vit := 0.0
var clip := ""
var force_clip := ""          # impose une animation
var mode := "sol"             # sol, vol, mort
var fusil := false
var pench := 0.0              # inclinaison avant en vol, 0 à 1
var roulis := 0.0
var bras := {"l": [Vector3.ZERO, 0.0], "r": [Vector3.ZERO, 0.0]}   # direction visée (monde), poids
var parle := 0.0
var regard := Vector3.INF
var proche := 34.0
var sk: Skeleton3D
var anim: AnimationPlayer
var mat: ShaderMaterial
var racine: Node3D
var arme: MeshInstance3D
var _b := {}
var _t := 0.0
var _cl := 2.0
var _du := 0.0
var _w := {"l": 0.0, "r": 0.0}
var _d := {"l": Vector3.FORWARD, "r": Vector3.FORWARD}
var _choc := 0.0
var _vol := 0.0
var _px := 0.0
var _rx := 0.0
var _fin := false

static func modele(n: String) -> Dictionary:
	if _info.is_empty(): _info = JSON.parse_string(FileAccess.get_file_as_string("res://data/corps.json"))
	if not _c.has(n):
		var s: Node = (load(DIR + n + ".glb") as PackedScene).instantiate(); var k: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]; var d := {"os": []}
		for m in k.get_children(): if m is MeshInstance3D: d[str(m.name)] = m.mesh; d["skin"] = m.skin
		for i in k.get_bone_count(): d["os"].append([k.get_bone_name(i), k.get_bone_parent(i), k.get_bone_rest(i)])
		s.free(); d["a"] = load(DIR + n + "_a.webp"); d["n"] = load(DIR + n + "_n.jpg"); d["o"] = load(DIR + n + "_o.webp"); _c[n] = d
	return _c[n]
static func creer(n: String, lueur := Color(1, 0.5, 0.2), arme_ := false) -> Perso:
	var p := Perso.new(); p.nom = n; p.fusil = arme_; p.set_meta("lueur", lueur); return p

func _ready() -> void:
	var d := modele(nom); var info: Dictionary = _info[nom]
	mat = ShaderMaterial.new(); mat.shader = load("res://shaders/perso.gdshader"); mat.set_shader_parameter("albedo_tex", d["a"]); mat.set_shader_parameter("normal_tex", d["n"]); mat.set_shader_parameter("orm_tex", d["o"]); mat.set_shader_parameter("lueur", get_meta("lueur", Color(1, 0.5, 0.2)))
	racine = Node3D.new(); racine.name = "Corps"; racine.position.y = info["lift"]; add_child(racine)
	sk = Skeleton3D.new(); sk.name = "Skeleton3D"
	for o in d["os"]: var i := sk.add_bone(o[0]); _b[o[0]] = i; sk.set_bone_parent(i, o[1]); sk.set_bone_rest(i, o[2])
	sk.reset_bone_poses(); sk.motion_scale = info["scale"]; racine.add_child(sk)
	for k in ["near", "far"]:
		var m := MeshInstance3D.new(); m.mesh = d[k]; m.skin = d["skin"]; m.material_override = mat; m.custom_aabb = AABB(Vector3(-1.5, -1.2, -1.9), Vector3(3, 3.4, 3.8)); sk.add_child(m); m.skeleton = NodePath("..")
		if k == "near": m.visibility_range_end = proche
		else: m.visibility_range_begin = proche; m.visibility_range_end = 260.0
	if _lib == null: _lib = load(DIR + "anims.res")
	anim = AnimationPlayer.new(); anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL; racine.add_child(anim); anim.root_node = NodePath(".."); anim.add_animation_library("", _lib); _t = randf() * 20
	if fusil: arme = Objets.noeud("fusil"); sk.add_child(arme)
	_du = 1.0; _process(0.001)

func jouer(n: String, fondu := 0.18, v := 1.0) -> void:
	if clip != n and anim.has_animation(n): clip = n; anim.play(n, fondu)
	anim.speed_scale = v
func choc(f := 1.0) -> void: _choc = maxf(_choc, f)
func geste(cote: String, dir: Vector3, duree := 0.35) -> void: bras[cote] = [dir, duree]
func mourir() -> void:
	mode = "mort"; if arme: arme.visible = false
	jouer(["death_back", "death_side", "death_front"][randi() % 3], 0.1)

func _process(dt: float) -> void:
	_du += dt; _t += dt
	var cam := get_viewport().get_camera_3d()
	if cam:
		var ds := cam.global_position.distance_to(global_position)
		if _du < (0.0 if ds < 22 else (0.045 if ds < 50 else 0.12)): return
		if ds > 8 and _du < 0.6 and not cam.is_position_in_frustum(global_position + Vector3.UP): return
	dt = minf(_du, 0.12); _du = 0.0
	if mode == "mort":
		anim.advance(dt); return
	if force_clip != "": jouer(force_clip, 0.3)
	elif mode == "vol": jouer("idle", 0.35, 0.6)
	elif vit > 2.3: jouer("run_rifle" if fusil else "run", 0.2, clampf(vit / 3.2 / scale.y, 0.7, 2.4))
	elif vit > 0.15: jouer("walk_rifle" if fusil else "walk", 0.22, clampf(vit / 1.26 / scale.y, 0.6, 1.8))
	else: jouer(("aim" if bras["r"][1] > 0 else "carry_rifle") if fusil else "idle", 0.25)
	anim.advance(dt); _dessus(dt)

func _tour(b: String, q: Quaternion) -> void: var i: int = _b[b]; sk.set_bone_pose_rotation(i, (sk.get_bone_pose_rotation(i) * q).normalized())
## Oriente un os pour que son enfant parte dans la direction voulue (repère du squelette).
func _vise(b: String, enfant: String, dir: Vector3, w: float) -> void:
	if w < 0.01: return
	var i: int = _b[b]; var g := sk.get_bone_global_pose(i); var c := (sk.get_bone_global_pose(_b[enfant]).origin - g.origin).normalized(); var q := Quaternion.IDENTITY.slerp(Quaternion(c, dir.normalized()), clampf(w, 0, 1)); var pg := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis.orthonormalized()
	sk.set_bone_pose_rotation(i, (pg.inverse() * Basis(q) * g.basis.orthonormalized()).get_rotation_quaternion())
func _dessus(dt: float) -> void:
	_cl -= dt; var paup := 0.0
	if _cl < 0: paup = 1.0; if _cl < -0.13: _cl = randf_range(1.8, 5.0)
	sk.set_bone_pose_rotation(_b["lids"], Quaternion(Vector3.RIGHT, -0.62 * paup)); parle = maxf(0, parle - dt)
	sk.set_bone_pose_rotation(_b["jaw"], Quaternion(Vector3.RIGHT, -0.30 * absf(sin(_t * 11.0) * sin(_t * 4.3 + 1.0)) * float(parle > 0)))
	var inv := sk.global_transform.basis.orthonormalized().inverse()
	_vol = move_toward(_vol, 1.0 if mode == "vol" else 0.0, dt * 3.5); _px = lerpf(_px, pench, 1 - exp(-7 * dt)); _rx = lerpf(_rx, roulis, 1 - exp(-6 * dt)); racine.rotation = Vector3(-_px * 1.25 * _vol, 0, _rx * _vol); racine.position.y = lerpf(racine.position.y, (_info[nom]["lift"] + _vol * (0.05 * sin(_t * 1.7) + _px * 0.7)), 1 - exp(-10 * dt))
	# La capture de repos penche : on redresse le buste.
	var dr := 0.85 if clip in ["idle", "idle_b"] else 0.0
	if dr > 0: _vise("spine_01", "neck_01", Vector3(0, 1, -0.05), dr); _vise("neck_01", "head", Vector3(0, 1, -0.22), 0.8)
	if _vol > 0.01:
		var s := sin(_t * 1.6) * 0.05
		_vise("thigh_l", "calf_l", Vector3(-0.10, -1, -0.30 + 0.45 * _px + s), _vol); _vise("thigh_r", "calf_r", Vector3(0.12, -1, 0.02 + 0.10 * _px - s), _vol); _vise("calf_l", "foot_l", Vector3(-0.04, -1, 0.75 - 0.6 * _px + s), _vol); _vise("calf_r", "foot_r", Vector3(0.05, -1, 0.28 - 0.15 * _px), _vol); _vise("foot_l", "ball_l", Vector3(0, -1, -0.35), _vol * 0.9); _vise("foot_r", "ball_r", Vector3(0, -1, -0.35), _vol * 0.9)
		for c in ["l", "r"]: var g := -1.0 if c == "l" else 1.0; _vise("upperarm_" + c, "lowerarm_" + c, Vector3(g * (0.75 - 0.35 * _px), -0.75, -0.12 + 0.35 * _px + s), _vol * 0.85); _vise("lowerarm_" + c, "hand_" + c, Vector3(g * (0.55 - 0.3 * _px), -0.65, -0.45 + 0.6 * _px), _vol * 0.85)
		_tour("neck_01", Quaternion(Vector3.RIGHT, _px * 0.55 * _vol)); _tour("head", Quaternion(Vector3.RIGHT, _px * 0.5 * _vol))
	for c in ["l", "r"]:
		bras[c][1] = maxf(0, bras[c][1] - dt); var actif: bool = bras[c][1] > 0; _w[c] = move_toward(_w[c], 1.0 if actif else 0.0, dt * (9.0 if actif else 4.0))
		if actif: _d[c] = _d[c].lerp(bras[c][0].normalized(), 1 - exp(-16 * dt)).normalized() if _d[c].dot(bras[c][0]) > -0.95 else bras[c][0].normalized()
		if _w[c] > 0.01 and not fusil:
			var d: Vector3 = inv * _d[c]; var w := smoothstep(0, 1, _w[c]); _vise("upperarm_" + c, "lowerarm_" + c, d + Vector3((-0.16 if c == "l" else 0.16), -0.14, 0), w); _vise("lowerarm_" + c, "hand_" + c, d + Vector3(0, 0.05, 0), w); _vise("hand_" + c, "fingers_a_" + c, d + Vector3(0, 0.75, 0), w * 0.9)
			_tour("fingers_a_" + c, Quaternion(Vector3.RIGHT, 0.15 * w))
	if fusil and arme and arme.visible:
		if bras["r"][1] > 0: var a: Vector3 = inv * _d["r"]; _tour("spine_03", Quaternion(Vector3.RIGHT, clampf(asin(clampf(a.normalized().y, -0.9, 0.9)), -0.7, 0.9) * 0.8 * _w["r"]))
		var r := sk.get_bone_global_pose(_b["hand_r"]); var l := sk.get_bone_global_pose(_b["hand_l"]); var o := r.origin.lerp(l.origin, 0.12) + Vector3(0, 0.045, 0); var v := l.origin - r.origin
		if v.length() > 0.05: arme.transform = Transform3D(Basis.looking_at(v, Vector3.UP if absf(v.normalized().y) < 0.95 else Vector3.RIGHT), o)
	if regard != Vector3.INF and mode != "mort":
		var r2 := inv * (regard - global_position - Vector3.UP * 1.6 * scale.y); var y := clampf(atan2(-r2.x, -r2.z), -1.0, 1.0); _tour("head", Quaternion(Vector3.UP, y * 0.55) * Quaternion(Vector3.RIGHT, clampf(atan2(r2.y, Vector2(r2.x, r2.z).length()), -0.5, 0.5) * 0.6)); _tour("neck_01", Quaternion(Vector3.UP, y * 0.35))
	if _choc > 0.01: _choc = maxf(0, _choc - dt * 4.0); _tour("spine_02", Quaternion(Vector3.RIGHT, 0.5 * _choc)); _tour("head", Quaternion(Vector3.RIGHT, 0.4 * _choc)); mat.set_shader_parameter("touche", _choc)
	elif _fin: pass
	else: mat.set_shader_parameter("touche", 0.0)
func centre_() -> Vector3: return global_position + Vector3.UP * 1.3
func main_(c: String) -> Vector3: return (sk.global_transform * sk.get_bone_global_pose(_b["hand_" + c])).origin
func os_(n: String) -> Vector3: return (sk.global_transform * sk.get_bone_global_pose(_b[n])).origin
