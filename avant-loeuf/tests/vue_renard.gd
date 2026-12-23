extends Node
## Planches de contrôle du renard : godot -s tests/lance.gd -- vue_renard [jour|nuit|allures|etats|gueule|loin|glisse] ... ; sans argument, tout.
## Sortie : dossier de la variable VUES, sinon user://.
const T := Vector2i(640, 400)
var sv: SubViewport
var cam: Camera3D
var soleil: DirectionalLight3D
var lune: DirectionalLight3D
var lant: OmniLight3D
var env: Environment
var r: RenardCorps
var dos := "user://"

func _ready() -> void:
	if OS.has_environment("VUES"): dos = OS.get_environment("VUES") + "/"
	sv = SubViewport.new(); sv.size = T; sv.own_world_3d = true; sv.msaa_3d = Viewport.MSAA_4X; sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(sv)
	cam = Camera3D.new(); cam.near = 0.03; cam.fov = 30; sv.add_child(cam)
	env = Environment.new(); env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); var ps := ProceduralSkyMaterial.new(); env.sky.sky_material = ps; ps.ground_bottom_color = Color(0.20, 0.17, 0.12); ps.ground_horizon_color = Color(0.45, 0.42, 0.36); ps.sky_horizon_color = Color(0.62, 0.68, 0.74)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; var we := WorldEnvironment.new(); we.environment = env; sv.add_child(we)
	soleil = DirectionalLight3D.new(); soleil.rotation_degrees = Vector3(-42, 40, 0); soleil.light_energy = 1.5; soleil.light_color = Color(1, 0.95, 0.87); soleil.shadow_enabled = true; soleil.directional_shadow_max_distance = 12; sv.add_child(soleil)
	lune = DirectionalLight3D.new(); lune.rotation_degrees = Vector3(-38, 150, 0); lune.light_energy = 0.55; lune.light_color = Color(0.62, 0.74, 1.0); lune.shadow_enabled = true; lune.directional_shadow_max_distance = 12; sv.add_child(lune)
	lant = OmniLight3D.new(); lant.position = Vector3(1.9, 1.2, -1.9); lant.light_color = Color(1, 0.66, 0.32); lant.light_energy = 0.6; lant.omni_range = 6; sv.add_child(lant)
	var s := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 200); s.mesh = pm; var sm := ShaderMaterial.new(); sm.shader = Shader.new()
	sm.shader.code = "shader_type spatial; varying vec3 w; float h(vec2 p){return fract(sin(dot(p,vec2(12.9,78.2)))*43758.5);} float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);} void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;} void fragment(){float b=n(w.xz*9.)*.5+n(w.xz*41.)*.3+n(w.xz*130.)*.2;vec2 g=abs(fract(w.xz*5.)-.5);float l=smoothstep(.485,.5,max(g.x,g.y));ALBEDO=mix(vec3(.10,.10,.045),vec3(.22,.20,.10),b)*(1.-.25*l);ROUGHNESS=1.;SPECULAR=0.;}"
	s.material_override = sm; sv.add_child(s)
	var a := OS.get_cmdline_user_args().slice(1); if a.is_empty(): a = PackedStringArray(["jour", "nuit", "allures", "etats", "gueule", "loin", "glisse"])
	await get_tree().process_frame
	for k in a: await call(k)
	get_tree().quit()

func _neuf() -> void:
	if r: r.free()
	r = RenardCorps.new(); r.set_process(false); r.vie = false; sv.add_child(r)
	r.sol = func(_x, _z): return 0.0
func _lum(nuit: bool) -> void:
	soleil.visible = not nuit; lune.visible = nuit; lant.visible = nuit; env.background_mode = Environment.BG_COLOR if nuit else Environment.BG_SKY; env.background_color = Color(0.012, 0.018, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if nuit else Environment.AMBIENT_SOURCE_SKY; env.ambient_light_color = Color(0.30, 0.40, 0.62); env.ambient_light_energy = 0.30 if nuit else 1.0
func _av(t: float, v := 0.0, lac := 0.0) -> void:  # avance de t secondes en marchant à v
	for i in ceili(t * 60.0): r.rotate_y(lac / 60.0); r.global_position += r.global_basis * Vector3(0, 0, -v / 60.0); r.vitesse = v; r.virage = lac; r.avance(1.0 / 60.0)
func _vise(de: Vector3, vers: Vector3, fov := 30.0) -> void:  # repère du renard
	cam.fov = fov; cam.global_position = r.global_transform * de; cam.look_at(r.global_transform * vers)
func _photo() -> Image:
	await get_tree().process_frame; await RenderingServer.frame_post_draw; await get_tree().process_frame; await RenderingServer.frame_post_draw
	var i := sv.get_texture().get_image(); i.convert(Image.FORMAT_RGB8); return i
func _planche(nom: String, l: Array, col: int) -> void:
	var w: int = l[0].get_width(); var h: int = l[0].get_height(); var p := Image.create(w * col, h * ceili(float(l.size()) / col), false, Image.FORMAT_RGB8)
	for i in l.size(): p.blit_rect(l[i], Rect2i(0, 0, w, h), Vector2i(i % col * w, i / col * h))
	p.save_png(dos + nom + ".png"); print("planche ", nom)
const VUES := [[Vector3(3.0, 0.35, 0.10), Vector3(0, 0.24, 0.10), 26.0], [Vector3(1.15, 0.55, -1.75), Vector3(0, 0.27, 0.0), 32.0], [Vector3(0.42, 0.52, -0.85), Vector3(0, 0.43, -0.33), 28.0], [Vector3(0.02, 0.42, -1.6), Vector3(0, 0.30, 0), 24.0], [Vector3(1.0, 0.75, 1.7), Vector3(0, 0.24, 0.1), 32.0], [Vector3(0.62, 0.42, -0.36), Vector3(0, 0.41, -0.32), 28.0]]
func jour() -> void: await _portrait("jour", false)
func nuit() -> void: await _portrait("nuit", true)
func _portrait(nom: String, n: bool) -> void:
	_neuf(); _lum(n); r.niveau_force = 0; r.luisance = 0.8 if n else 0.0; _av(1.5); var l := []
	for v in VUES: _vise(v[0], v[1], v[2]); l.append(await _photo())
	_planche(nom, l, 2)
func gros() -> void:  # deux vues en grand : tête, corps ; variable SANS=poils|corps pour isoler une couche
	sv.size = Vector2i(1000, 700); _neuf(); _lum(false); r.niveau_force = 0; _av(1.0); var l := []
	for k in r._m: if OS.has_environment("SANS") and k.ends_with(OS.get_environment("SANS")): r._m[k].material_override = null; r._m[k].transparency = 1.0; r._m[k].scale = Vector3.ONE * 0.0001; r._m[k].mesh = null
	for v in [[Vector3(0.60, 0.50, -0.62), Vector3(0, 0.43, -0.32), 24.0], [Vector3(1.5, 0.50, -0.55), Vector3(0, 0.27, 0.06), 34.0]]: _vise(v[0], v[1], v[2]); l.append(await _photo())
	_planche("gros", l, 1); sv.size = T
func oeil() -> void:
	sv.size = Vector2i(700, 500); var l := []
	for n in [false, true]:
		_neuf(); _lum(n); r.niveau_force = 0; r.luisance = 1.0 if n else 0.0; _av(1.0)
		for v in [Vector3(0.30, 0.45, -0.56), Vector3(0.10, 0.44, -0.75)]: _vise(v, Vector3(0.02, 0.435, -0.34), 24.0); l.append(await _photo())
	_planche("oeil", l, 2); sv.size = T
func allures() -> void:
	_lum(false); var l := []
	for v in [0.8, 2.0, 7.0]:
		_neuf(); r.niveau_force = 0; _av(2.0, v); var f0: float = r._ph; while r._ph >= f0 or f0 > 0.99: f0 = r._ph; _av(1.0 / 60.0, v)
		for k in 8:
			while fposmod(r._ph - k / 8.0, 1.0) > 0.5: _av(1.0 / 60.0, v)
			_vise(Vector3(2.9, 0.4, 0.1), Vector3(0, 0.26, 0.08), 27.0); l.append(await _photo())
	_planche("allures", l, 4)
func _poule() -> void:  # boule témoin à la place de la poule
	var m := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.09; s.height = 0.2; m.mesh = s; m.rotation.z = PI / 2; m.position.y = -0.07; r.prise.add_child(m)
func pente() -> void:  # talus de 20 degrés, montée, descente, travers
	_lum(false); var g: MeshInstance3D = sv.get_children().filter(func(n): return n is MeshInstance3D)[0]; g.rotation.x = deg_to_rad(-20); var l := []
	for a in [0.0, PI, PI / 2]:
		_neuf(); r.niveau_force = 0
		r.sol = func(_x, z): return tan(deg_to_rad(20)) * z
		r.rotation.y = a
		for i in 90: _av(1.0 / 60.0, 1.0); r.global_position.y = r.sol.call(r.global_position.x, r.global_position.z)
		_vise(Vector3(2.3, 0.5, -0.3), Vector3(0, 0.22, 0.05), 32.0); l.append(await _photo())
	g.rotation.x = 0; _planche("pente", l, 3)
func belles() -> void:  # trois grandes vues
	sv.size = Vector2i(1280, 720); _neuf(); _lum(false); r.niveau_force = 0; _av(1.0); _av(2.36, 1.9); _vise(Vector3(1.25, 0.42, -1.30), Vector3(0, 0.25, 0.02), 34.0); (await _photo()).save_png(dos + "renard_trot_jour.png")
	_neuf(); r.niveau_force = 0; _av(1.0); r.regard = Vector3(0.45, 0.42, -1.2); _av(0.6); _vise(Vector3(0.36, 0.46, -0.98), Vector3(0.0, 0.40, -0.26), 30.0); (await _photo()).save_png(dos + "renard_tete_jour.png")
	_neuf(); _lum(true); r.niveau_force = 0; r.luisance = 0.8; r.etat = "guet"; _av(2.37, 0.35); r.regard = r.global_transform * Vector3(0.8, 0.3, -1.6); _av(0.7, 0.35); _vise(Vector3(0.75, 0.30, -1.35), Vector3(0, 0.20, -0.05), 34.0); (await _photo()).save_png(dos + "renard_guet_nuit.png"); sv.size = T
func couche() -> void:
	_lum(false); var l := []
	for e in [["dort", 4.0], ["mort", 3.0]]:
		_neuf(); r.niveau_force = 0; _av(0.6); r.etat = e[0]; _av(e[1])
		for v in [Vector3(1.2, 0.7, -1.1), Vector3(-1.3, 0.6, -0.4), Vector3(0.1, 1.9, 0.1), Vector3(0.9, 0.5, 1.3)]: _vise(v, Vector3(0, 0.08, 0.05), 32.0); l.append(await _photo())
	_planche("couche", l, 4)
func etats() -> void:
	_lum(false); var l := []
	for e in [["guet", 1.5, 0.0], ["guet", 1.7, 0.4], ["bond", 0.17, 0.0], ["bond", 0.40, 0.0], ["bond", 0.58, 0.0], ["bond", 0.76, 0.0], ["mord", 0.13, 0.0], ["mord", 0.95, 0.0], ["porte", 1.5, 0.0], ["porte", 1.5, 1.8], ["peur", 1.3, 0.0], ["peur", 1.3, -0.5], ["cri", 0.8, 0.0], ["dort", 4.0, 0.0], ["mort", 0.35, 0.0], ["mort", 3.0, 0.0]]:
		_neuf(); r.niveau_force = 0; _av(0.6); r.etat = e[0]; _av(e[1], e[2]); if e[0] == "porte": _poule()
		_vise(Vector3(1.75, 0.65, -1.6), Vector3(0, 0.22, 0.03), 32.0); l.append(await _photo())
	for t in [0.2, 0.55, 0.7, 0.85]:
		_neuf(); r.niveau_force = 0; r.aspire = Vector3(0, 0.3, 0.75); _av(0.5)
		for i in 60: r.mange(t * i / 59.0); _av(1.0 / 60.0)
		_vise(Vector3(1.75, 0.65, -1.6), Vector3(0, 0.22, 0.03), 32.0); l.append(await _photo())
	_planche("etats", l, 4)
func gueule() -> void:
	var l := []
	for n in [false, true]:
		_neuf(); r.niveau_force = 0; _lum(n); r.luisance = 1.0 if n else 0.0; _av(0.5); r.etat = "cri"; _av(0.8)
		for v in [Vector3(0.55, 0.46, -0.75), Vector3(0.10, 0.47, -1.0), Vector3(0.62, 0.40, -0.40)]: _vise(v, Vector3(0, 0.42, -0.36), 26.0); l.append(await _photo())
	_planche("gueule", l, 3)
func loin() -> void:
	var l := []
	for n in [false, true]:
		for f in [0, 1]: _neuf(); r.niveau_force = f; _lum(n); r.luisance = 1.0 if n else 0.0; _av(2.3, 1.8); _vise(Vector3(5.0, 1.4, -4.5), Vector3(0, 0.22, 0.05), 12.0); l.append(await _photo())
	_planche("loin", l, 2)
func glisse() -> void:  # mesure : déplacement d'une patte posée, écart entre la cible et l'os, saut maximal d'un os
	for v in [0.4, 0.8, 1.4, 2.2, 3.0, 5.0, 9.0]:
		_neuf(); _av(1.5, v, 0.3); var g := 0.0; var e := 0.0; var av := []; var op := []
		for k in 180:
			_av(1.0 / 60.0, v, 0.3); var ps := []; var po := []
			for i in 4:
				var n: String = ("patte" if i < 2 else "pied") + RenardCorps.COTES[i % 2]; var j: int = r._bone(n); var p: Vector3 = r.global_transform * (r._gp[j] + r._gq[j] * Vector3(0, -0.024 if i < 2 else -0.026, -0.018)); ps.append(p); po.append(r.appui[i])
				if po[i]: e = maxf(e, p.distance_to(r._pw[i]))
				if k > 0 and po[i] and op[i]: g = maxf(g, p.distance_to(av[i]))
			av = ps; op = po
		print("v=%.1f %s glissement max %.1f mm/image, ecart pied-sol %.1f mm, cadence %.2f Hz" % [v, r.allure, g * 1000, e * 1000, r._c.f])
	# continuité : enchaînement d'états
	_neuf(); _av(1.0); var mx := {}; var a0 := []
	for e in ["guet", "bond", "mord", "porte", "auto", "peur", "cri", "auto", "dort", "auto", "mort", "auto"]:
		r.etat = e; var m := 0.0; var qui := ""
		for k in 90:
			_av(1.0 / 60.0, 0.6 if e in ["porte", "guet"] else 0.0); var b := range(r._n).map(func(i): return r._sk.get_bone_global_pose(i).origin)
			if a0.size(): for i in b.size(): if b[i].distance_to(a0[i]) > m: m = b[i].distance_to(a0[i]); qui = r._sk.get_bone_name(i)
			a0 = b
		mx["%d %s" % [mx.size(), e]] = "%.0f mm (%s)" % [m * 1000, qui]
	print("pas maximal d'un os par image : ", mx)
	var t0 := Time.get_ticks_usec(); for i in 300: r.avance(0.0166)
	print("calcul : %.2f ms par image" % ((Time.get_ticks_usec() - t0) / 300000.0))
