class_name Perso extends Node3D
## Modèle animé générique : charge le glb, pose la matière du jeu, annonce les impacts et les pas de chaque geste.
signal impact(n: int)
signal pas(n: int)
signal fini(a: String)
static var _sc := {}; static var _inf := {}
var nom := ""; var info := {}; var sk: Skeleton3D; var ap: AnimationPlayer; var mats: Array[ShaderMaterial] = []; var mailles := {}; var anim := ""; var _pt := 0.0; var vit := 1.0; var _os := {}; var _saut := 1; var _ac := 0.0; var fige := false; var _rac := Node3D.new(); var regle := {}
static var _pr := {}
static func pret(n: String) -> bool: # modèle livré avec ses gestes ; sinon le draugr prend sa place
	if _pr.has(n): return _pr[n]
	var ok := ResourceLoader.exists("res://modeles/persos/%s.glb" % n)
	if ok and n not in ["thor", "mjolnir"]: var J = JSON.parse_string(FileAccess.get_file_as_string("res://data/persos/%s.json" % n)); ok = J != null and J.get("anims", {}).has("attaque1")
	_pr[n] = ok; return ok
static func infos(n: String) -> Dictionary:
	if not pret(n): n = "draugr"
	if not _inf.has(n): var f := "res://data/persos/%s.json" % n; _inf[n] = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else {}
	return _inf[n]
static func scene(n: String) -> PackedScene:
	if not pret(n): n = "draugr" if n != "mjolnir" else "vide"
	if n == "vide": var pk := PackedScene.new(); pk.pack(Node3D.new()); return pk
	if not _sc.has(n): _sc[n] = load("res://modeles/persos/%s.glb" % n)
	return _sc[n]
func charger(n: String, bruit: Texture2D) -> Perso:
	nom = n; if not pret(n): n = "draugr"
	info = infos(n); add_child(_rac); var g: Node3D = scene(n).instantiate(); _rac.add_child(g); sk = g.find_children("*", "Skeleton3D", true, false)[0]; var aps := g.find_children("*", "AnimationPlayer", true, false); ap = aps[0]; ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for a in ap.get_animation_list(): if info.get("anims", {}).has(a): ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR if info.anims[a].get("boucle", false) else Animation.LOOP_NONE
	var T := {}
	for m in g.find_children("*", "MeshInstance3D", true, false):
		var poil: bool = str(m.name).to_lower().contains("poil"); var pre := n; if str(m.name).begins_with("f") and str(m.name).length() > 2 and str(m.name)[2] == "_" and ResourceLoader.exists("res://modeles/persos/%s_f_col.webp" % n): pre = n + "_f"
		if poil and ResourceLoader.exists("res://modeles/persos/%s_poils_col.webp" % n): pre = n + "_poils"
		var cle := pre + ("p" if poil else ""); if not T.has(cle):
			var s := ShaderMaterial.new(); s.shader = load("res://shaders/perso_poils.gdshader" if poil else "res://shaders/perso.gdshader"); for q in [["col", "col"], ["nor", "nor"], ["orm", "orm"], ["mas", "mas"]]: var f := "res://modeles/persos/%s_%s.webp" % [pre, q[1]]; if ResourceLoader.exists(f): s.set_shader_parameter(q[0], load(f))
			s.set_shader_parameter("bruit", bruit); T[cle] = s; mats.append(s)
		m.material_override = T[cle]; m.extra_cull_margin = 2.5; mailles[str(m.name)] = m
	param("ech", clampf(float(info.get("taille", 2.0)) / 2.0, 1.0, 5.0)); return self
func param(k: String, v: Variant) -> void:
	if regle.get(k) == v: return
	regle[k] = v; for s in mats: s.set_shader_parameter(k, v)
func a(n: String) -> bool: return ap.has_animation(n)
func duree(n: String) -> float: return ap.get_animation(n).length if ap.has_animation(n) else 0.6
func impacts(n: String) -> Array: return info.get("anims", {}).get(n, {}).get("impacts", [])
func jouer(n: String, fondu := 0.15, v := 1.0, encore := false) -> void:
	vit = v
	if n == anim and not encore: return
	if not ap.has_animation(n): return
	if encore and n == anim: ap.stop(true)
	ap.play(n, fondu); anim = n; _pt = 0.0
func t() -> float: return ap.current_animation_position if ap.is_playing() else duree(anim)
func avancer(dt: float) -> void:
	if fige or anim == "": return
	_ac += dt; _k += 1; if _k % _saut != 0: return
	var d := _ac * vit; _ac = 0.0; var p0 := _pt; ap.advance(d); if not ap.is_playing(): _fin(p0); return
	_pt = ap.current_animation_position; _evts(p0, _pt)
var _k := 0
func cadence(n: int) -> void: _saut = maxi(1, n)
func _fin(p0: float) -> void:
	if _pt > 1e5: return
	_evts(p0, 1e6); _pt = 1e6; fini.emit(anim)
func _evts(p0: float, p1: float) -> void:
	var i: Dictionary = info.get("anims", {}).get(anim, {}); for q in [["impacts", impact], ["pas", pas]]:
		var L: Array = i.get(q[0], []); for k in L.size(): var x := float(L[k]); if (p1 >= p0 and x > p0 and x <= p1) or (p1 < p0 and (x > p0 or x <= p1)): q[1].emit(k)
func os(n: String) -> int:
	if not _os.has(n): var v: String = info.get("os", {}).get(n, n) if info.get("os", {}).get(n, n) is String else n; _os[n] = sk.find_bone(v)
	return _os[n]
func pos_os(n: String) -> Vector3: var b := os(n); return sk.global_transform * sk.get_bone_global_pose(b).origin if b >= 0 else global_position + Vector3.UP
func attache(n: String) -> BoneAttachment3D: var b := BoneAttachment3D.new(); sk.add_child(b); b.bone_idx = os(n); return b
func montrer(n: String, v: bool) -> void: if mailles.has(n): mailles[n].visible = v
