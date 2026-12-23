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
var allonge := -1.0            # 0 : vol debout, 1 : couché dans le vent ; -1 : suit pench
var vv := Vector3.ZERO         # vitesse en vol (monde) : inertie des jambes, assiette
var bras := {"l": [Vector3.ZERO, 0.0], "r": [Vector3.ZERO, 0.0]}   # direction visée (monde), poids
var parle := 0.0
var regard := Vector3.INF
var proche := 34.0
var sk: Skeleton3D
var anim: AnimationPlayer
var mat: ShaderMaterial
var mat_h: ShaderMaterial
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
var allure := Vector3.ZERO      # vitesse au sol (monde) : oriente les jambes
var combat := false
var chute := false
var cape: Cape
var _an := ""                  # geste en cours
var _at := 0.0
var _av := 1.0
var _aw := 0.0
var _aj := 0.0
var _ap := ""
var _apt := 0.0
var _apw := 0.0
var _plein := false
var _tenu := -1.0
var _cap := 0.0
var _ry := 0.0
var _om := 0.0
var _acc := 0.0
var _vp := 0.0
var _pd := 0.0
var _rg := Vector2.ZERO
var puiss := 0.0                # effort magnétique 0 à 1 : les joints rougeoient, les yeux brûlent
var _pu := 0.0
var _vs := Vector3.ZERO
var _in := Vector2.ZERO
var _as := 0.0
var _al := 0.0
var turbo := 0.0
var redresse := 0.0            # buste relevé, tête haute, par-dessus la pose à genoux
var _red := 0.0
static var _pistes := []
const ALLURES := ["walk", "run", "sprint", "walk_i", "run_i", "sprint_i", "walk_rifle", "run_rifle"]
const HAUT := ["spine_01", "spine_02", "spine_03", "neck_01", "head", "jaw", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r"]

static func modele(n: String) -> Dictionary:
	if _info.is_empty(): _info = JSON.parse_string(FileAccess.get_file_as_string("res://data/corps.json"))
	if not _c.has(n):
		var s: Node = (load(DIR + n + ".glb") as PackedScene).instantiate(); var k: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]; var d := {"os": []}
		for m in k.get_children(): if m is MeshInstance3D: d[str(m.name)] = m.mesh; d["skin"] = m.skin
		for i in k.get_bone_count(): d["os"].append([k.get_bone_name(i), k.get_bone_parent(i), k.get_bone_rest(i)])
		s.free(); d["a"] = load(DIR + n + "_a.webp"); d["n"] = load(DIR + n + "_n.jpg"); d["o"] = load(DIR + n + "_o.webp"); if _info[n].get("meches", false): d["h"] = load(DIR + n + "_h.webp")
		_c[n] = d
	return _c[n]
static func creer(n: String, lueur := Color(1, 0.5, 0.2), arme_ := false) -> Perso:
	var p := Perso.new(); p.nom = n; p.fusil = arme_; p.set_meta("lueur", lueur); return p

func _ready() -> void:
	var d := modele(nom); var info: Dictionary = _info[nom]
	mat = ShaderMaterial.new(); mat.shader = load("res://shaders/perso.gdshader"); mat.set_shader_parameter("albedo_tex", d["a"]); mat.set_shader_parameter("normal_tex", d["n"]); mat.set_shader_parameter("orm_tex", d["o"]); mat.set_shader_parameter("lueur", get_meta("lueur", Color(1, 0.5, 0.2)))
	if d.has("h"): mat_h = ShaderMaterial.new(); mat_h.shader = load("res://shaders/meches.gdshader"); mat_h.set_shader_parameter("meches_tex", d["h"])
	racine = Node3D.new(); racine.name = "Corps"; racine.position.y = info["lift"]; add_child(racine)
	sk = Skeleton3D.new(); sk.name = "Skeleton3D"
	for o in d["os"]: var i := sk.add_bone(o[0]); _b[o[0]] = i; sk.set_bone_parent(i, o[1]); sk.set_bone_rest(i, o[2])
	sk.reset_bone_poses(); sk.motion_scale = info["scale"]; racine.add_child(sk)
	for k in ["near", "far"]:
		var m := MeshInstance3D.new(); m.mesh = d[k]; m.skin = d["skin"]; m.set_surface_override_material(0, mat); if m.mesh.get_surface_count() > 1: m.set_surface_override_material(1, mat_h)
		m.custom_aabb = AABB(Vector3(-1.5, -1.2, -1.9), Vector3(3, 3.4, 3.8)); sk.add_child(m); m.skeleton = NodePath("..")
		if k == "near": m.visibility_range_end = proche
		else: m.visibility_range_begin = proche; m.visibility_range_end = 260.0
	if _lib == null: _lib = load(DIR + "anims.res")
	anim = AnimationPlayer.new(); anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL; racine.add_child(anim); anim.root_node = NodePath(".."); anim.add_animation_library("", _lib); _t = randf() * 20
	if fusil: arme = Objets.noeud("fusil"); sk.add_child(arme)
	if nom == "iskar": cape = Cape.poser(self, Color(0.030, 0.031, 0.036), Color(0.34, 0.016, 0.012))
	elif nom == "aster": cape = Cape.poser(self, Color(0.36, 0.03, 0.025), Color(0.035, 0.036, 0.045), 1.22, 0.38, Color(0.70, 0.50, 0.2)); cape._mt.set_shader_parameter("dechire", 0.12); cape._mt.set_shader_parameter("lames", 0.0)
	elif nom == "cendre": cape = Cape.poser(self, Color(0.11, 0.11, 0.115), Color(0.20, 0.02, 0.015), 1.05, 0.40); cape._mt.set_shader_parameter("lames", 0.0); cape._mt.set_shader_parameter("dechire", 1.5)
	_prepare_mains(); _ry = global_rotation.y; _du = 1.0; _process(0.001)

func jouer(n: String, fondu := 0.18, v := 1.0) -> void:
	if clip != n and anim.has_animation(n):
		var ph := -1.0; if n in ALLURES and clip in ALLURES: ph = fposmod(anim.current_animation_position / maxf(0.01, anim.current_animation_length), 1.0)
		clip = n; anim.play(n, fondu); if ph >= 0: anim.seek(ph * anim.current_animation_length, false)
	anim.speed_scale = v
## Quel pied vient de se poser (0 ou 1), -1 hors locomotion : le bruit de pas tombe sur le vrai contact.
func pied() -> int: return int(fposmod(anim.current_animation_position / maxf(0.01, anim.current_animation_length), 1.0) * 2.0) % 2 if clip in ALLURES else -1
func choc(f := 1.0) -> void:
	_choc = maxf(_choc, f); if f > 0.55 and _an == "" and not fusil: action("touche_a" if randf() < 0.5 else "touche_b")
func geste(cote: String, dir: Vector3, duree := 0.35) -> void: bras[cote] = [dir, duree]
## Geste joué par-dessus la locomotion. plein : tout le corps, même en mouvement.
func action(n: String, v := 1.0, plein := false) -> void:
	if not _lib.has_animation(n): return
	if _an != "" and _aw > 0.05: _ap = _an; _apt = _at; _apw = 1.0
	_an = n; _at = 0.0; _av = v; _plein = plein; _tenu = -1.0
## Pose tenue tant qu'on l'appelle à chaque image.
func tenir(n: String, plein := false) -> void:
	if _an != n: action(n, 1.0, plein)
	_tenu = 0.14
func libre_() -> bool: return _an == "" or _tenu > 0 or _at > _lib.get_animation(_an).length * 0.55
func mourir() -> void:
	mode = "mort"; _an = ""; if arme: arme.visible = false
	racine.rotation = Vector3.ZERO; jouer(["death_back", "death_side", "death_front"][randi() % 3], 0.1)

func _process(dt: float) -> void:
	_du += dt; _t += dt; var ds := 0.0
	var cam := get_viewport().get_camera_3d()
	if cam:
		ds = cam.global_position.distance_to(global_position)
		if _du < (0.0 if ds < 22 else (0.045 if ds < 50 else 0.12)): return
		if ds > 8 and _du < 0.6 and not cam.is_position_in_frustum(global_position + Vector3.UP): return
	dt = minf(_du, 0.12); _du = 0.0
	if mode == "mort":
		anim.advance(dt); if not _doigts.is_empty() and ds < 40: _mains()
		if cape: cape.simuler(dt)
		return
	var ec := scale.y * sk.motion_scale; var arr := absf(_cap) > 1.75
	if force_clip != "": jouer(force_clip, 0.3)
	elif mode == "vol":
		var al := allonge if allonge >= 0 else pench * 1.2
		if turbo > 0.55 and al > 0.5: jouer("fonce", 0.7)
		elif al > 0.5: jouer("file", 1.1 if allonge >= 0 else 0.4)
		elif chute: jouer("chute", 0.35)
		elif pench > 0.16: jouer("debout", 0.65)
		elif pench < -0.10: jouer("recul", 0.5)
		else: jouer("plane", 0.75)
	elif vit > 0.15:
		var f := "" if not fusil else "_rifle"
		if nom == "iskar" and not fusil: f = "_i"
		var n := "walk" + f if vit < 2.7 else (("run" + f) if vit < 5.8 or fusil else ("sprint" + f)); jouer(n, 0.22, clampf(vit / (_lib.get_animation(n).get_meta("vitesse", 3.0) * ec), 0.55, 1.7) * (-1.0 if arr else 1.0))
	else: jouer(("aim" if bras["r"][1] > 0 else "carry_rifle") if fusil else (("regne" if nom == "iskar" else "garde") if combat else "idle"), 0.28)
	anim.advance(dt); _jambes(dt); _geste_corps(dt); _dessus(dt); if ds < 16 and mode == "sol" and vit < 3.2 and force_clip == "" and Jeu.moi and Jeu.moi.en_jeu: _pieds(dt)
	if not _doigts.is_empty() and ds < 40: _mains()
	if cape: cape.visible = ds < 70; if ds < 45: cape.simuler(dt)
## Main complète (Iskar) : les animations donnent la fermeture, chaque doigt plie sur sa vraie jointure, le pouce se pose par-dessus.
const DOIGTS := ["index", "middle", "ring", "pinky"]
var _doigts := {}
func _prepare_mains() -> void:
	if not _b.has("index_01_r"): return
	for c in ["l", "r"]:
		var P := func(n: String) -> Vector3: return sk.get_bone_rest(_b[n + "_" + c]).origin
		var F: Vector3 = P.call("middle_01").normalized(); var K: Vector3 = P.call("pinky_01") - P.call("index_01"); K = (K - F * K.dot(F)).normalized(); var N := F.cross(K); var ref: Vector3 = -(P.call("fingers_a") as Vector3).cross(Vector3.UP).normalized()
		if ref.cross(F).dot(N) < 0: N = -N # N : du dos vers la paume
		var l := []
		for i in 4:
			var d: Vector3 = P.call(DOIGTS[i] + "_02").normalized(); var ax := d.cross(N).normalized(); l.append([_b[DOIGTS[i] + "_01_" + c], _b[DOIGTS[i] + "_02_" + c], _b[DOIGTS[i] + "_03_" + c], ax, N])
		var d1: Vector3 = P.call("thumb_02").normalized(); var d2: Vector3 = P.call("thumb_03").normalized(); var q1 := Quaternion(d1, (F * 0.80 + K * 0.10 + N * 0.55).normalized()); var q2 := Quaternion(d2, (F * 0.62 + K * 0.70 + N * 0.42).normalized()); var q3 := Quaternion(d2, (F * 0.10 + K * 0.98 + N * 0.10).normalized())
		_doigts[c] = {"l": l, "ref": ref, "a": _b["fingers_a_" + c], "b": _b["fingers_b_" + c], "p": [_b["thumb_01_" + c], _b["thumb_02_" + c], _b["thumb_03_" + c]], "q": [q1, q1.inverse() * q2, q2.inverse() * q3]}
func _mains() -> void:
	for c in _doigts:
		var D: Dictionary = _doigts[c]; var r: Vector3 = D["ref"]; var qa := sk.get_bone_pose_rotation(D["a"]); var qb := sk.get_bone_pose_rotation(D["b"]); var A := 2.0 * atan2(Vector3(qa.x, qa.y, qa.z).dot(r), qa.w); var B := 2.0 * atan2(Vector3(qb.x, qb.y, qb.z).dot(r), qb.w)
		var f := clampf(B / 1.396, 0.0, 1.0); var po := clampf((B - 1.396) / 1.08, 0.0, 1.0); var ouv := 1.0 - smoothstep(0.0, 0.7, f); var pip := minf(B, 1.396) + 0.16 * po
		for i in 4:
			var o: Array = D["l"][i]; var ax: Vector3 = o[3]; var k := 1.0 + (i - 1.3) * 0.16 * (1.0 - f); sk.set_bone_pose_rotation(o[0], Quaternion(o[4], (1.4 - i) * 0.075 * ouv * (1.0 if c == "r" else -1.0)) * Quaternion(ax, A * k)); sk.set_bone_pose_rotation(o[1], Quaternion(ax, pip * k)); sk.set_bone_pose_rotation(o[2], Quaternion(ax, pip * k * lerpf(0.58, 0.36, po)))
		var w := smoothstep(0.15, 1.0, f) * 0.62 + 0.38 * po; for i in 3: sk.set_bone_pose_rotation(D["p"][i], Quaternion.IDENTITY.slerp(D["q"][i], w))
## Les jambes suivent la direction réelle de la marche, le buste reste tourné vers la cible.
func _jambes(dt: float) -> void:
	var c := 0.0; if mode == "sol" and vit > 0.4 and allure != Vector3.ZERO: var l := global_basis.orthonormalized().inverse() * allure; c = atan2(-l.x, -l.z)
	_cap = lerp_angle(_cap, c, 1 - exp(-10 * dt)); var a := _cap; if absf(a) > 1.75: a = wrapf(a + PI, -PI, PI)
	if absf(a) > 0.02: var ip: int = _b["pelvis"]; var isp: int = _b["spine_01"]; var P := sk.get_bone_pose_rotation(ip); var N := Quaternion(Vector3.UP, a) * P; sk.set_bone_pose_rotation(ip, N); sk.set_bone_pose_rotation(isp, (N.inverse() * Quaternion(Vector3.UP, a * 0.12) * P * sk.get_bone_pose_rotation(isp)).normalized())
func _geste_corps(dt: float) -> void:
	if _an == "" and _aw <= 0.001: return
	var fin := false
	if _an != "":
		var A := _lib.get_animation(_an); _at += dt * _av
		if _tenu > 0: _tenu -= dt; fin = _tenu <= 0
		elif A.loop_mode == Animation.LOOP_NONE: fin = _at > A.length - 0.16
		else: fin = true
		if A.loop_mode != Animation.LOOP_NONE: _at = fmod(_at, A.length)
	_aw = move_toward(_aw, 0.0 if fin or _an == "" else 1.0, dt * (6.0 if fin else 11.0)); var im := vit < 0.6 and mode == "sol"; _aj = move_toward(_aj, 1.0 if _plein or im else 0.0, dt * 8.0); _apw = move_toward(_apw, 0.0, dt * 9.0)
	if _an != "": _poser(_an, _at, smoothstep(0, 1, _aw), _aj * smoothstep(0, 1, _aw))
	if fin and _aw <= 0.001: _an = ""; _aw = 0; _plein = false
func _poser(n: String, t: float, w: float, wj: float) -> void:
	var A := _lib.get_animation(n); var ap := _lib.get_animation(_ap) if _ap != "" and _apw > 0.01 else null; if _pistes.is_empty(): for i in A.get_track_count(): _pistes.append(str(A.track_get_path(i)).get_slice(":", 1))
	t = minf(t, A.length)
	for i in _pistes.size():
		var o: String = _pistes[i]; var ww := w if o in HAUT or o.begins_with("fing") or o.begins_with("thumb") else wj; if ww < 0.004: continue
		var b: int = _b[o]
		if i == 0: sk.set_bone_pose_position(b, sk.get_bone_pose_position(b).lerp(A.position_track_interpolate(0, t) * sk.motion_scale, ww)); continue
		var q := A.rotation_track_interpolate(i, t); if ap: q = q.slerp(ap.rotation_track_interpolate(i, minf(_apt, ap.length)), smoothstep(0, 1, _apw))
		sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(q, ww))

## Tourne un os dans le repère du squelette, quel que soit son parent.
func _pivote(b: String, q: Quaternion) -> void:
	var i: int = _b[b]; var P := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis.get_rotation_quaternion(); sk.set_bone_pose_rotation(i, (P.inverse() * q * P * sk.get_bone_pose_rotation(i)).normalized())
func _tour(b: String, q: Quaternion) -> void: var i: int = _b[b]; sk.set_bone_pose_rotation(i, (sk.get_bone_pose_rotation(i) * q).normalized())
## Oriente un os pour que son enfant parte dans la direction voulue (repère du squelette).
func _vise(b: String, enfant: String, dir: Vector3, w: float) -> void:
	if w < 0.01: return
	var i: int = _b[b]; var g := sk.get_bone_global_pose(i); var c := (sk.get_bone_global_pose(_b[enfant]).origin - g.origin).normalized(); var q := Quaternion.IDENTITY.slerp(Quaternion(c, dir.normalized()), clampf(w, 0, 1)); var pg := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis.orthonormalized()
	sk.set_bone_pose_rotation(i, (pg.inverse() * Basis(q) * g.basis.orthonormalized()).get_rotation_quaternion())
func _dessus(dt: float) -> void:
	_cl -= dt; var paup := 0.0
	if _cl < 0: paup = sin(clampf(-_cl / 0.15, 0, 1) * PI); if _cl < -0.15: _cl = randf_range(1.6, 5.0) if randf() > 0.15 else 0.12
	sk.set_bone_pose_rotation(_b["lids"], Quaternion(Vector3.RIGHT, -0.62 * paup)); parle = maxf(0, parle - dt)
	if parle > 0: sk.set_bone_pose_rotation(_b["jaw"], Quaternion(Vector3.RIGHT, -0.17 * absf(sin(_t * 11.0) * sin(_t * 4.3 + 1.0)) * minf(1, parle * 6))); _tour("head", Quaternion(Vector3.RIGHT, sin(_t * 3.1) * 0.03) * Quaternion(Vector3.UP, sin(_t * 1.9) * 0.04))
	var inv := sk.global_transform.basis.orthonormalized().inverse(); var ry := global_rotation.y; var om := angle_difference(_ry, ry) / maxf(dt, 0.004); _ry = ry; _om = lerpf(_om, clampf(om, -7, 7), 1 - exp(-7 * dt)); _acc = lerpf(_acc, clampf((vit - _vp) / maxf(dt, 0.004), -30, 30), 1 - exp(-8 * dt)); _vp = vit
	_vol = move_toward(_vol, 1.0 if mode == "vol" else 0.0, dt * 3.5); _px = lerpf(_px, pench, 1 - exp(-6 * dt)); _rx = lerpf(_rx, roulis, 1 - exp(-5 * dt)); var sv := 1.0 - _vol
	# Au sol : on se couche dans le virage, on se jette vers l'avant au départ, on freine en arrière. En vol : l'assiette suit la vitesse.
	_al = lerpf(_al, clampf(allonge if allonge >= 0 else pench, 0, 1), 1 - exp(-3.5 * dt)); var pl := lerpf(0.22, 0.30, _al); var ass := 0.0; if _vol > 0.5 and vv.length() > 6: ass = asin(clampf(vv.y / vv.length(), -0.95, 0.95)) * (0.75 * _al)
	_as = lerpf(_as, ass, 1 - exp(-4 * dt)); var rz_ := _rx * lerpf(0.42, 1.0, _al) * _vol
	racine.rotation = Vector3((-_px * pl + _as) * _vol - clampf(_acc * 0.012, -0.22, 0.20) * sv, 0, rz_ + clampf(_om * vit * 0.012, -0.30, 0.30) * sv)
	# En vol on pivote autour du bassin, pas des pieds ; le corps flotte doucement quand il est suspendu.
	var piv := Vector3(0, 1.0, 0); var dec := (piv - racine.basis * piv) * _vol; var flot := 0.07 * sin(_t * 1.25) * _vol * (1.0 - clampf(_al, 0, 1)); racine.position = Vector3(dec.x, _info[nom]["lift"] + dec.y + flot, dec.z)
	# Les jambes et le buste ont du poids : elles traînent quand il accélère, partent devant quand il freine.
	_vs = _vs.lerp(vv, 1 - exp(-2.4 * dt)); var ia := inv * (vv - _vs) if mode == "vol" else Vector3.ZERO; _in = _in.lerp(Vector2(clampf(ia.z * 0.030, -0.55, 0.70), clampf(-ia.x * 0.026, -0.45, 0.45)) * (1.0 - 0.8 * _al), 1 - exp(-7 * dt))
	if _in.length() > 0.01 and _vol > 0.3:
		for c in ["l", "r"]: _pivote("thigh_" + c, Quaternion(Vector3.RIGHT, _in.x * (1.0 if c == "l" else 0.75)) * Quaternion(Vector3.BACK, _in.y)); _tour("calf_" + c, Quaternion(Vector3.RIGHT, -absf(_in.x) * 0.35))
		_pivote("spine_02", Quaternion(Vector3.RIGHT, -_in.x * 0.30) * Quaternion(Vector3.BACK, -_in.y * 0.35)); _pivote("neck_01", Quaternion(Vector3.RIGHT, _in.x * 0.25))
	if clip == "idle_b": _vise("spine_01", "neck_01", Vector3(0, 1, -0.05), 0.85); _vise("neck_01", "head", Vector3(0, 1, -0.22), 0.8)
	_red = move_toward(_red, redresse, dt * 0.9); if _red > 0.01: var rw := smoothstep(0, 1, _red); _vise("spine_01", "neck_01", Vector3(0, 1, -0.10), rw * 0.9); _vise("neck_01", "head", Vector3(0, 1, -0.18), rw * 0.9); for c in ["l", "r"]: _vise("upperarm_" + c, "lowerarm_" + c, Vector3(-0.18 if c == "l" else 0.18, -1, -0.10), rw * 0.9); _vise("lowerarm_" + c, "hand_" + c, Vector3(0, -1, -0.55), rw * 0.9)
	for c in ["l", "r"]:
		bras[c][1] = maxf(0, bras[c][1] - dt); var actif: bool = bras[c][1] > 0; _w[c] = move_toward(_w[c], 1.0 if actif else 0.0, dt * (9.0 if actif else 4.0))
		if actif: _d[c] = _d[c].lerp(bras[c][0].normalized(), 1 - exp(-16 * dt)).normalized() if _d[c].dot(bras[c][0]) > -0.95 else bras[c][0].normalized()
		if _w[c] > 0.01 and not fusil:
			var d: Vector3 = inv * _d[c]; var w := smoothstep(0, 1, _w[c]); _vise("upperarm_" + c, "lowerarm_" + c, d + Vector3((-0.20 if c == "l" else 0.20), -0.24, 0), w * 0.92); _vise("lowerarm_" + c, "hand_" + c, d + Vector3(0, 0.05, 0), w * 0.96); if _an == "": _vise("hand_" + c, "fingers_a_" + c, d + Vector3(0, -0.55 if saisit else 0.75, 0), w * 0.9)
	if fusil and arme and arme.visible:
		if bras["r"][1] > 0: var a: Vector3 = inv * _d["r"]; _tour("spine_03", Quaternion(Vector3.RIGHT, clampf(asin(clampf(a.normalized().y, -0.9, 0.9)), -0.7, 0.9) * 0.8 * _w["r"]))
		var r := sk.get_bone_global_pose(_b["hand_r"]); var l := sk.get_bone_global_pose(_b["hand_l"]); var o := r.origin.lerp(l.origin, 0.12) + Vector3(0, 0.045, 0); var v := l.origin - r.origin
		if v.length() > 0.05: arme.transform = Transform3D(Basis.looking_at(v, Vector3.UP if absf(v.normalized().y) < 0.95 else Vector3.RIGHT), o)
	if regard != Vector3.INF and mode != "mort":
		var r2 := inv * (regard - global_position - Vector3.UP * 1.6 * scale.y); var y := clampf(atan2(-r2.x, -r2.z), -1.0, 1.0); _rg = _rg.lerp(Vector2(y, clampf(atan2(r2.y, Vector2(r2.x, r2.z).length()), -0.5, 0.5)), 1 - exp(-6 * dt)); _tour("head", Quaternion(Vector3.UP, _rg.x * 0.55) * Quaternion(Vector3.RIGHT, _rg.y * 0.6)); _tour("neck_01", Quaternion(Vector3.UP, _rg.x * 0.35))
	if nom == "iskar":
		_pu = lerpf(_pu, puiss, 1 - exp(-(9.0 if puiss > _pu else 1.6) * dt)); var fo := 0.55 + 4.2 * _pu * (0.88 + 0.12 * sin(_t * 17.0)); mat.set_shader_parameter("force", fo); if cape: cape._mt.set_shader_parameter("force", fo)
	if _choc > 0.01: _choc = maxf(0, _choc - dt * 4.0); if fusil: _tour("spine_02", Quaternion(Vector3.RIGHT, 0.5 * _choc)); _tour("head", Quaternion(Vector3.RIGHT, 0.4 * _choc))
	mat.set_shader_parameter("touche", _choc); if mat_h: mat_h.set_shader_parameter("touche", _choc)
## Pieds posés sur la pente : le bassin descend, chaque jambe se replie de ce qu'il faut.
func _pieds(dt: float) -> void:
	var m := Jeu.moi.monde; var T := sk.global_transform; var hr := m.h(global_position.x, global_position.z); if absf(global_position.y - hr) > 0.25: _pd = 0; return
	var e := {}; var bas := 0.0
	for c in ["l", "r"]: var f := T * sk.get_bone_global_pose(_b["foot_" + c]).origin; var k := clampf(m.h(f.x, f.z) - hr, -0.32, 0.32); e[c] = k; bas = minf(bas, k)
	_pd = lerpf(_pd, bas, 1 - exp(-12 * dt)); if absf(_pd) < 0.006 and maxf(absf(e["l"]), absf(e["r"])) < 0.012: return
	var s := T.basis.get_scale().y; var ip: int = _b["pelvis"]; sk.set_bone_pose_position(ip, sk.get_bone_pose_position(ip) + Vector3(0, _pd / s, 0))
	for c in ["l", "r"]:
		var h := sk.get_bone_global_pose(_b["thigh_" + c]).origin; var g := sk.get_bone_global_pose(_b["calf_" + c]).origin; var fp := sk.get_bone_global_pose(_b["foot_" + c]); var but := fp.origin + Vector3(0, (e[c] - _pd) / s, 0); var l1 := h.distance_to(g); var l2 := g.distance_to(fp.origin); var v := but - h; var d := clampf(v.length(), 0.2, (l1 + l2) * 0.998); v = v.normalized(); var a := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)); var pl := g - h; pl = (pl - v * pl.dot(v)); pl = pl.normalized() if pl.length() > 0.01 else Vector3.FORWARD
		_vise("thigh_" + c, "calf_" + c, v * cos(a) + pl * sin(a), 1.0); _vise("calf_" + c, "foot_" + c, but - sk.get_bone_global_pose(_b["calf_" + c]).origin, 1.0); var pg := sk.get_bone_global_pose(_b["calf_" + c]).basis.orthonormalized(); sk.set_bone_pose_rotation(_b["foot_" + c], (pg.inverse() * fp.basis.orthonormalized()).get_rotation_quaternion())
var saisit := false   # la main se referme sur quelqu'un au lieu de repousser
func centre_() -> Vector3: return global_position + Vector3.UP * 1.3
func main_(c: String) -> Vector3: return (sk.global_transform * sk.get_bone_global_pose(_b["hand_" + c])).origin
func os_(n: String) -> Vector3: return (sk.global_transform * sk.get_bone_global_pose(_b[n])).origin
