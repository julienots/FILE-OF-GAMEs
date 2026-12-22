extends Node3D
## Un rêve : étouffer les lueurs qui le tiennent, éviter la Veilleuse, puis se pencher sur le rêveur.
const Props = preload("res://kit/props/props.gd")
const Flora = preload("res://kit/flora/flora.gd")
const S = preload("res://kit/surface.gd")
const RAYON := 27.0
var monde: Node
var dormeur: Habitant
var vie := 1.0
var entree := Vector2.ZERO
var theme := ""
var lueurs: Array[Node3D] = []
var total := 5
var prises := 0
var joueur: Node3D
var corps: Ombre
var cam: Camera3D
var reveur: Node3D
var veilleuse: Node3D
var _vh: Node3D
var _vmat: ShaderMaterial
var _vl: OmniLight3D
var v := Vector3.ZERO
var lacet := 0.0
var tangage := -0.1
var env: Environment
var oeil: MeshInstance3D
var voute: MeshInstance3D
var _t := 0.0
var _but := Vector3.ZERO
var _chasse := false
var _fini := false
var _final := -1.0
var _flotte := []
var _dans := []              # silhouettes
var _rng := RandomNumberGenerator.new()
var _brule := 0.0
var _r: Dictionary
var _brume0: Color
var _dist := 3.6

func titre() -> String: return _r["nom"]
func compte() -> String:
	if lueurs.is_empty(): return "Rose t'attend." if theme == "rose" else "Le rêveur est seul. Penche-toi sur lui."
	return "%d lueur%s tien%s encore" % [lueurs.size(), "s" if lueurs.size() > 1 else "", "nent" if lueurs.size() > 1 else "t"]
func portee() -> float: return 4.4 if Etat.a("poids") else 2.9

func sol(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var b := 0.0
	match theme:
		"braise": b = 1.6 * sin(x * 0.17 + 1.0) * cos(z * 0.21) + 0.012 * r * r * 0.35
		"champ": b = 0.5 * sin(x * 0.2) * sin(z * 0.16)
		"eau": b = -0.25 + 0.3 * sin(x * 0.3) * sin(z * 0.27)
		"noces", "encre", "pain", "rose", "fil": b = 0.0
	return b * smoothstep(1.5, 7.0, r)

func _ready() -> void:
	theme = dormeur.d["reve"]
	_r = Donnees.REVES[theme]
	_rng.seed = hash(theme) + Etat.jour
	total = 7 if theme == "rose" else 5
	_atmosphere()
	_terrain()
	_decor()
	_personnages()
	for i in total:
		var a := TAU * i / total + _rng.randf_range(-0.3, 0.3)
		var r := _rng.randf_range(9.0, 20.0)
		_lueur(Vector3(cos(a) * r, 0, sin(a) * r))
	Son.ambiance({"m_reve": 0.9, "drone": 0.25})
	monde.hud.mot(_r["nom"], "Le rêve de %s" % dormeur.d["nom"])
	if not Etat.vu.has("lueurs"): monde.hud.conseil("Étouffe les lueurs qui tiennent le rêve.\nLa Veilleuse te brûle : ne la laisse pas t'approcher.")
	else: monde.hud.conseil("")
	_camera(1.0)

func _atmosphere() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(_r["ciel"])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(_r["brume"]).lightened(0.35)
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	_brume0 = Color(_r["brume"]).darkened(0.35)
	env.fog_light_color = _brume0
	env.fog_density = 0.038 if theme != "noces" else 0.028
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.25 * lerpf(1.0, float(Etat.reglages["luminosite"]), 0.6); env.tonemap_white = 4.0
	env.glow_enabled = int(Etat.reglages["qualite"]) > 0
	env.glow_intensity = 0.7; env.glow_bloom = 0.06; env.glow_hdr_threshold = 0.85
	env.adjustment_enabled = true; env.adjustment_contrast = 1.12
	monde.village.env.get_meta("noeud").environment = env
	monde.sans_coupe()
	var l := DirectionalLight3D.new()
	l.rotation = Vector3(-0.9, 2.4, 0)
	l.light_color = Color(_r["brume"]).lightened(0.45); l.light_energy = 0.7
	add_child(l)
	voute = MeshInstance3D.new()
	var sp := SphereMesh.new(); sp.radius = 110; sp.height = 220; sp.radial_segments = 32; sp.rings = 16
	var mv := ShaderMaterial.new(); mv.shader = preload("res://shaders/voute.gdshader")
	sp.material = mv
	voute.mesh = sp; voute.extra_cull_margin = 200
	add_child(voute)
	oeil = MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(62, 62)
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/oeil.gdshader")
	m.set_shader_parameter("iris", {"eau": Color("5fd0d8"), "rose": Color("9db4e8"), "encre": Color("8a9ad0"), "noces": Color("c08ad8"), "fil": Color("d8c070"), "champ": Color("e0b830")}.get(theme, Color("ff7a2a")))
	q.material = m
	oeil.mesh = q
	oeil.extra_cull_margin = 100
	add_child(oeil)

func _terrain() -> void:
	var n := 60
	var pas := 1.6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n + 1:
		for i in n + 1:
			var x := (i - n / 2.0) * pas
			var z := (j - n / 2.0) * pas
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(x, z) * 0.4)
			st.add_vertex(Vector3(x, sol(x, z), z))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for k in [a, a + 1, a + n + 2, a, a + n + 2, a + n + 1]: st.add_index(k)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = S.drape(int(_r["sol"]), {"pain": "8a5a36", "noces": "5a4a66", "braise": "4a3630", "eau": "3f5a5c", "fil": "8a8060", "encre": "5a6070", "champ": "8a7a3a", "rose": "c8c4d8"}[theme], 0.4)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if theme == "eau":
		var e := MeshInstance3D.new()
		var p := PlaneMesh.new(); p.size = Vector2(120, 120); p.subdivide_width = 40; p.subdivide_depth = 40
		e.mesh = p
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.01, 0.06, 0.07, 0.72); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness = 0.08; m.metallic = 0.2
		m.normal_enabled = true
		var nt := NoiseTexture2D.new(); var fn := FastNoiseLite.new(); fn.frequency = 0.02; nt.noise = fn; nt.as_normal_map = true; nt.seamless = true; nt.width = 256; nt.height = 256
		m.normal_texture = nt; m.uv1_scale = Vector3(14, 14, 14)
		e.material_override = m; e.position.y = 0.12
		add_child(e)
		e.create_tween().set_loops().tween_property(m, "uv1_offset", Vector3(1, 1, 0), 30.0).from(Vector3.ZERO)

func _meuble(nom: String, p: Vector3, b := Basis.IDENTITY, vole := 0.0) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = p; n.basis = b
	var mi := MeshInstance3D.new()
	var c: Dictionary = Props.catalog()[nom]
	mi.mesh = c["mesh"]; mi.material_override = Objet.matiere(c["planche"], false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	if vole > 0.0: _flotte.append([n, p, _rng.randf() * TAU, vole, Vector3(_rng.randf() - 0.5, _rng.randf() - 0.5, _rng.randf() - 0.5).normalized()])
	return n

func _decor() -> void:
	var o: Array = _r["objets"]
	var haut := func(p: Vector3) -> Vector3: return Vector3(p.x, sol(p.x, p.z) + p.y, p.z)
	# Au loin, les mêmes choses, démesurées.
	var geant: String = {"pain": "tonneau_b", "noces": "chaise_haute", "braise": "poele", "eau": "armoire_gothique", "fil": "rouet", "encre": "bibliotheque", "champ": "echelle", "rose": "horloge"}[theme]
	for i in 11:
		var a := TAU * i / 11.0 + 0.2
		var r := 33.0 + 5.0 * sin(i * 2.3)
		var e := (9.0 + 4.0 * sin(i * 1.7)) / Props.size(geant).y
		_meuble(geant, Vector3(cos(a) * r, -0.6 if theme != "eau" else -2.5, sin(a) * r), Basis(Vector3.UP, -a - PI / 2) * Basis(Vector3.BACK, 0.12 * sin(i * 3.1)) * Basis(Vector3.RIGHT, 0.14 * cos(i * 2.0)) * Basis.from_scale(Vector3.ONE * e))
	match theme:
		"pain":
			# Une table qui s'enroule sans finir, et des fours qui respirent.
			for i in 26:
				var a := i * 0.52
				var r := 5.0 + i * 0.75
				_meuble("table_longue" if Props.has("table_longue") else "table_manger", Vector3(cos(a) * r, 0.0 + i * 0.03, sin(a) * r), Basis(Vector3.UP, -a + PI / 2) * Basis(Vector3.BACK, sin(i) * 0.05))
				if i % 4 == 0: _meuble("tonneau_a", Vector3(cos(a) * (r + 2), 0, sin(a) * (r + 2)))
			for i in 6: _feu(Vector3(cos(i * 1.05) * 24, 0, sin(i * 1.05) * 24), 5.0)
		"noces":
			for c in 3:
				for i in 10 + c * 5:
					var a := TAU * i / (10 + c * 5)
					var r := 8.0 + c * 6.5
					_meuble(["chaise", "chaise_haute"][i % 2] if Props.has("chaise_haute") else "chaise", Vector3(cos(a) * r, 0, sin(a) * r), Basis(Vector3.UP, -a - PI / 2))
			for i in 9: _meuble("lustre" if Props.has("lustre") else "lustre_lanternes", Vector3(cos(i * 0.7) * (4 + i * 2), 5.0 + sin(i) * 1.5, sin(i * 0.7) * (4 + i * 2)), Basis.from_scale(Vector3.ONE * 1.6), 0.5)
			for i in 7: _silhouette(Vector3(cos(i * 0.9) * (6 + i * 1.6), 0, sin(i * 0.9) * (6 + i * 1.6)), ["bourgeois", "bourgeoise"][i % 2], "idle", true)
		"braise":
			for i in 30:
				var a := _rng.randf() * TAU
				var r := _rng.randf_range(5, 28)
				_meuble(o[i % 2], haut.call(Vector3(cos(a) * r, -0.15, sin(a) * r)), Basis.from_euler(Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf() * TAU, _rng.randf_range(-0.5, 0.5))) * Basis.from_scale(Vector3.ONE * _rng.randf_range(0.9, 2.2)))
			for i in 9: _feu(haut.call(Vector3(cos(i * 0.7) * (8 + i * 2), 0, sin(i * 0.7) * (8 + i * 2))), 2.6)
			_particules(Color(1.0, 0.45, 0.12, 0.9), 0.05, Vector3(0, 0.7, 0), true)
		"eau":
			for i in 24:
				var a := i * 2.4
				var r := 5.0 + i * 0.95
				_meuble(o[i % 3], Vector3(cos(a) * r, -0.2 + 0.4 * _rng.randf(), sin(a) * r), Basis.from_euler(Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf() * TAU, _rng.randf_range(-0.35, 0.35))), 0.22)
			for i in 10: _meuble("chaise", Vector3(cos(i * 1.9) * (6 + i * 1.5), 3.5 + i * 0.3, sin(i * 1.9) * (6 + i * 1.5)), Basis.from_euler(Vector3(i, i * 2.0, i * 0.7)), 0.8)
			_particules(Color(0.5, 0.8, 0.85, 0.35), 0.04, Vector3(0, 0.25, 0), false)
		"fil":
			for i in 14:
				var a := i * 2.4
				var r := 6.0 + i * 1.4
				_meuble("rouet", Vector3(cos(a) * r, 0, sin(a) * r), Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * (1.0 + 0.35 * i)))
			_fils()
		"encre":
			for c in 3:
				for i in 11 + c * 6:
					var a := TAU * i / (11 + c * 6) + c * 0.3
					if i % 5 == c: continue
					var r := 7.5 + c * 6.5
					_meuble("bibliotheque", Vector3(cos(a) * r, 0, sin(a) * r), Basis(Vector3.UP, -a - PI / 2) * Basis(Vector3.RIGHT, _rng.randf_range(-0.05, 0.14)) * Basis.from_scale(Vector3(1, 1.0 + c * 0.45, 1)))
			for i in 14: _meuble("livre", Vector3(cos(i * 1.3) * (3 + i), 2.0 + _rng.randf() * 3, sin(i * 1.3) * (3 + i)), Basis.from_scale(Vector3.ONE * 3.0), 0.7)
			_particules(Color(0.02, 0.02, 0.04, 0.9), 0.06, Vector3(0, -2.2, 0), false)
		"champ":
			_ble()
			for i in 12:
				var a := i * 2.4
				_silhouette(haut.call(Vector3(cos(a) * (6 + i * 1.6), 0, sin(a) * (6 + i * 1.6))), ["fermier", "paysan"][i % 2], "", false)
		"rose":
			for i in 12:
				for s in [-1.0, 1.0]:
					var a := TAU * i / 12.0
					var r: float = 10.0 + 6.0 * s
					_meuble("lit_gothique" if s < 0 else "horloge", Vector3(cos(a) * r, 0, sin(a) * r), Basis(Vector3.UP, -a - PI / 2) * Basis.from_scale(Vector3.ONE * (1.0 if s < 0 else 1.7)))
			_particules(Color(0.95, 0.9, 0.95, 0.8), 0.05, Vector3(0, -0.5, 0), false)

func _feu(p: Vector3, t: float) -> void:
	var f := MeshInstance3D.new()
	var q := QuadMesh.new(); q.center_offset = Vector3(0, 0.5, 0)
	var m := ShaderMaterial.new(); m.shader = preload("res://kit/fire.gdshader")
	q.material = m
	f.mesh = q; f.scale = Vector3.ONE * t; f.position = p
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(f)
	Fx.halo(self, p + Vector3.UP * t * 0.4, t * 2.0, Color(1.0, 0.42, 0.12, 0.4))

func _particules(c: Color, t: float, g: Vector3, eclat: bool) -> void:
	var p := CPUParticles3D.new()
	p.amount = 90; p.lifetime = 7.0; p.preprocess = 7.0
	var m := Fx.mat_halo(Color.WHITE) if eclat else Fx.mat_fumee()
	p.mesh = Fx.carte(1.0, m)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(16, 3.5, 16)
	p.gravity = Vector3.ZERO; p.direction = g.normalized(); p.spread = 25.0
	p.initial_velocity_min = g.length() * 0.6; p.initial_velocity_max = g.length() * 1.3
	p.scale_amount_min = t; p.scale_amount_max = t * 2.6
	p.color = c
	p.position.y = 3.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.set_meta("suit", true)
	add_child(p)
	_flotte.append([p, Vector3.INF, 0, 0, Vector3.UP])

func _fils() -> void:
	# Des fils rouges tendus du sol au noir.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 90:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(3, 26)
		var p := Vector3(cos(a) * r, _rng.randf_range(0, 1.2), sin(a) * r)
		var q := p + Vector3(_rng.randf_range(-9, 9), _rng.randf_range(4, 13), _rng.randf_range(-9, 9))
		for w in [Vector3.RIGHT, Vector3.BACK]:
			var e: Vector3 = w * 0.012
			for x in [p - e, p + e, q + e, p - e, q + e, q - e]: st.add_vertex(x)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color("8a1a14"); m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _ble() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
	mm.mesh = Flora.mesh("herbe_seche")
	var l := []
	for i in 1100:
		var p := Vector3(_rng.randf_range(-27, 27), 0, _rng.randf_range(-27, 27))
		p.z = roundf(p.z / 1.5) * 1.5 + _rng.randf_range(-0.15, 0.15)
		if p.length() < 3.5 or p.length() > 28: continue
		p.y = sol(p.x, p.z) - 0.05
		l.append(p)
	mm.instance_count = l.size()
	for i in l.size():
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.1, 1.9, 1.1) * _rng.randf_range(0.8, 1.2)), l[i]))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(1.0, 0.95, 0.05, 0))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _silhouette(p: Vector3, c: String, act: String, danse: bool) -> void:
	var h := Habitant.Human.new()
	h.body = c; h.variant = _dans.size() + 2
	add_child(h)
	h.position = p
	h.act = act
	h.rotation.y = _rng.randf() * TAU
	# Des gens sans visage : la matière est remplacée par une étoffe noire.
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("0c0a10"); m.roughness = 0.9; m.rim_enabled = true; m.rim = 0.6; m.rim_tint = 0.2
	for g in h.find_children("*", "GeometryInstance3D", true, false): g.material_override = m
	_dans.append([h, p, danse, _rng.randf() * TAU])

func _personnages() -> void:
	reveur = Habitant.Human.new()
	reveur.body = dormeur.d["corps"]; reveur.variant = 3
	add_child(reveur)
	reveur.material.set_shader_parameter("tint", Color.WHITE)
	reveur.fright = 0.2
	var l := OmniLight3D.new(); l.light_color = Color("ffe0b0"); l.light_energy = 1.2; l.omni_range = 5.0; l.position = Vector3(0, 2.6, 0); add_child(l)
	joueur = Node3D.new(); add_child(joueur)
	corps = Ombre.new(); joueur.add_child(corps)
	joueur.position = Vector3(0, 0, 25.0); joueur.position.y = sol(0, 25)
	var jl := OmniLight3D.new(); jl.light_color = Color("7f9fe0"); jl.light_energy = 0.9; jl.omni_range = 7.0; jl.position.y = 2.2; joueur.add_child(jl)
	Habitant.Human.focus = joueur
	cam = Camera3D.new(); cam.fov = 66; cam.near = 0.06; cam.far = 140; add_child(cam); cam.current = true
	veilleuse = Node3D.new(); add_child(veilleuse)
	_vh = Habitant.Human.new()
	_vh.body = "jeune" if theme == "rose" else "heritiere"; _vh.variant = 1
	veilleuse.add_child(_vh)
	_vmat = ShaderMaterial.new(); _vmat.shader = preload("res://shaders/lumineuse.gdshader")
	for g in _vh.find_children("*", "GeometryInstance3D", true, false): g.material_override = _vmat; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vh.scale = Vector3.ONE * (1.0 if theme == "rose" else 1.35)
	_vl = OmniLight3D.new(); _vl.light_color = Color("ffd696"); _vl.light_energy = 3.0; _vl.omni_range = 9.5; _vl.position.y = 1.9; veilleuse.add_child(_vl)
	Fx.halo(veilleuse, Vector3(0, 1.5, 0), 5.0, Color(1.0, 0.78, 0.42, 0.42))
	veilleuse.position = Vector3(0, 0, -14)
	_but = veilleuse.position

func _lueur(p: Vector3) -> void:
	var n := Node3D.new()
	p.y = sol(p.x, p.z) + 1.3
	add_child(n); n.position = p
	var tr := Etat.a("poids")
	Fx.halo(n, Vector3.ZERO, 0.45, Color(1.0, 0.93, 0.75, 1.0), tr)
	Fx.halo(n, Vector3.ZERO, 2.4, Color(1.0, 0.66, 0.26, 0.5), tr)
	var l := OmniLight3D.new(); l.light_color = Color("ffbf6a"); l.light_energy = 1.8; l.omni_range = 5.5; n.add_child(l)
	var c := CPUParticles3D.new()
	c.amount = 14; c.lifetime = 2.2; c.mesh = Fx.carte(1.0, Fx.mat_halo(Color(1.0, 0.75, 0.4, 0.9)))
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; c.emission_sphere_radius = 0.5
	c.gravity = Vector3(0, 0.35, 0); c.scale_amount_min = 0.03; c.scale_amount_max = 0.09
	n.add_child(c)
	lueurs.append(n)

func proche() -> Node3D:
	var b: Node3D = null
	var d := portee()
	for l in lueurs:
		var e := l.global_position.distance_to(joueur.global_position + Vector3.UP * 1.2)
		if e < d: d = e; b = l
	return b

func verbe() -> String:
	if _fini or _final >= 0.0: return ""
	if proche(): return "Étouffer la lueur"
	if lueurs.is_empty() and joueur.global_position.distance_to(reveur.global_position) < 3.4: return "Prendre ce rêve" if theme == "rose" else "Dévorer le rêve"
	return ""

func agir() -> void:
	if _fini or _final >= 0.0: return
	var l := proche()
	if l:
		lueurs.erase(l)
		prises += 1
		Etat.vu["lueurs"] = true
		monde.hud.conseil("")
		corps.agir("griffer")
		Son.joue("lueur", l.global_position, 3.0)
		Son.joue("effroi", null, -8.0, 0.8 + 0.06 * prises)
		Etat.vibrer(90)
		Fx.bouffee(self, l.global_position, Color(0.01, 0.01, 0.02, 0.8), 22, 1.4, 1.4, 1.6, true)
		Fx.bouffee(self, l.global_position, Color(1.0, 0.7, 0.3, 0.5), 10, 0.6, 0.7, 2.4)
		l.queue_free()
		reveur.fright = minf(1.0, 0.2 + 0.8 * prises / total) if theme != "rose" else 0.1
		if theme != "rose": reveur.scream() if prises % 2 == 0 else reveur.startle()
		vie = minf(1.0, vie + 0.12)
		_but = joueur.global_position      # elle vient voir
		_chasse = true
		return
	if verbe() != "":
		_final = 0.0
		Etat.vibrer(250)
		monde.hud.actif = false; monde.hud.lacher_tout()
		if theme == "rose": Son.joue("reve_entre", null, 0.0, 0.7)
		else:
			Son.joue("apparition", null, 5.0)
			Son.joue("scream_f" if dormeur.feminin() else "scream_m", null, 2.0)
			reveur.scream()

func regarder(d: Vector2) -> void:
	var s: float = Etat.reglages["sensibilite"] * 0.0048
	lacet -= d.x * s
	tangage = clampf(tangage - d.y * s * (-1.0 if Etat.reglages["inverser"] else 1.0), -1.0, 0.5)

func _process(dt: float) -> void:
	if monde.fige: return
	dt = minf(dt, 0.05)
	_t += dt
	var k := float(prises) / total
	(oeil.mesh.material as ShaderMaterial).set_shader_parameter("ouverture", lerpf(0.04, 1.0, k * k * 0.6 + k * 0.4))
	oeil.global_position = Vector3(joueur.global_position.x * 0.6, 31, joueur.global_position.z * 0.6 - 62)
	oeil.look_at(oeil.global_position * 2.0 - joueur.global_position)
	env.fog_light_color = _brume0.lerp(Color("2a0604") if theme != "rose" else Color("8a92b8"), k * 0.7)
	env.background_color = Color(_r["ciel"]).lerp(Color("120203") if theme != "rose" else Color("4a5070"), k * 0.8)
	voute.global_position = joueur.global_position
	voute.mesh.material.set_shader_parameter("bas", env.fog_light_color)
	voute.mesh.material.set_shader_parameter("haut", env.background_color)
	for f in _flotte:
		if f[1] == Vector3.INF: f[0].global_position = Vector3(joueur.global_position.x, 3.0, joueur.global_position.z); continue
		f[0].position = f[1] + Vector3(0, sin(_t * 0.6 + f[2]) * f[3] * (1.0 + k * 2.0), 0)
		f[0].rotate(f[4], dt * 0.12 * (1.0 + 4.0 * k) * f[3])
	for s in _dans:
		var h: Node3D = s[0]
		if s[2]:
			var a: float = _t * 0.9 + s[3]
			h.position = s[1] + Vector3(cos(a), 0, sin(a)) * 1.4; h.rotation.y = -a * 2.0
		else:
			# Ils ne bougent que lorsqu'on ne les regarde pas.
			if not cam.is_position_in_frustum(h.global_position + Vector3.UP):
				var q := reveur.global_position - h.global_position
				if q.length() > 3.0 + s[3] * 0.4: h.global_position += q.normalized() * dt * (0.4 + k); h.global_position.y = sol(h.position.x, h.position.z)
				h.rotation.y = atan2(-q.x, -q.z)
	if _final >= 0.0: _fin_scene(dt); return
	if _fini: return
	var e := entree.limit_length()
	var dir := Basis(Vector3.UP, lacet) * Vector3(e.x, 0, e.y)
	v = v.lerp(dir * (6.2 if Etat.a("courant") else 5.0), 1.0 - exp(-5.0 * dt))
	var p := joueur.global_position + v * dt
	var r := Vector2(p.x, p.z).length()
	if r > RAYON: p.x *= RAYON / r; p.z *= RAYON / r
	p.y = lerpf(p.y, sol(p.x, p.z), 1.0 - exp(-8.0 * dt))
	joueur.global_position = p
	if e.length() > 0.08: joueur.rotation.y = lerp_angle(joueur.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-7.0 * dt))
	corps.vitesse = v
	Flora.step(p)
	_veiller(dt, k)
	# Le rêveur recule devant elle.
	var q := reveur.global_position - p
	if q.length() < 7.0 and not lueurs.is_empty():
		var w := reveur.global_position + Vector3(q.x, 0, q.z).normalized() * dt * 1.6
		if Vector2(w.x, w.z).length() < 6.0: reveur.global_position = Vector3(w.x, sol(w.x, w.z), w.z); reveur.speed = 1.6; reveur.rotation.y = atan2(-q.x, -q.z)
		else: reveur.speed = 0.0
	else:
		reveur.speed = 0.0
		if lueurs.is_empty() and theme != "rose": reveur.pose = "cower"
		elif lueurs.is_empty(): reveur.rotation.y = lerp_angle(reveur.rotation.y, atan2(q.x, q.z), dt * 2.0)
	_camera(dt)

func _veiller(dt: float, k: float) -> void:
	var p := joueur.global_position
	var o := veilleuse.global_position
	var d := o.distance_to(p)
	if d < 10.5: _chasse = true
	elif d > 17.0 and _chasse and o.distance_to(_but) < 1.5: _chasse = false
	if _chasse and d < 15.0: _but = p
	elif o.distance_to(_but) < 1.5:
		if lueurs.is_empty(): _but = Vector3(_rng.randf_range(-9, 9), 0, _rng.randf_range(-9, 9))
		else:
			var l: Node3D = lueurs[_rng.randi() % lueurs.size()]
			_but = l.global_position + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3))
	var vit := lerpf(2.1, 3.3, k) * (1.0 if _chasse else 0.7) * (0.75 if theme == "rose" else 1.0)
	var q := _but - o; q.y = 0
	if q.length() > 0.2:
		o += q.normalized() * vit * dt
		veilleuse.rotation.y = lerp_angle(veilleuse.rotation.y, atan2(-q.x, -q.z), 1.0 - exp(-4.0 * dt))
	o.y = sol(o.x, o.z) + 0.15 + 0.1 * sin(_t * 1.3)
	veilleuse.global_position = o
	_vh.speed = vit * 0.6
	_vl.light_energy = 3.0 + 0.5 * sin(_t * 9.0)
	var brule := smoothstep(5.6, 3.0, d)
	vie = clampf(vie - dt * brule * (0.36 if not Etat.a("voile") else 0.2) + dt * 0.03, 0.0, 1.0)
	monde.joueur.brule = brule
	_brule -= dt
	if brule > 0.1 and _brule <= 0.0:
		_brule = 0.8
		Son.joue("brule", p + Vector3.UP, -3.0); Etat.vibrer(35)
		Fx.bouffee(self, p + Vector3.UP * 1.3, Color(1.0, 0.7, 0.35, 0.35), 8, 0.6, 0.8, 1.5)
	if vie <= 0.0: finir(false)

func _camera(dt: float) -> void:
	var k := float(prises) / total
	var b := Basis(Vector3.UP, lacet) * Basis(Vector3.RIGHT, tangage) * Basis(Vector3.BACK, 0.07 * k * sin(_t * 0.5))
	var o := joueur.global_position + Vector3(0, 1.75, 0) + b * Vector3(0.5, 0.15, _dist)
	o.y = maxf(o.y, sol(o.x, o.z) + 0.4)
	cam.global_transform = Transform3D(b, o)
	cam.fov = 66.0 + 6.0 * k + 3.0 * k * sin(_t * 0.7)

func _fin_scene(dt: float) -> void:
	_final += dt
	var rose := theme == "rose"
	var a := reveur.global_position + Vector3(0, 1.5 if rose else 0.95, 0)
	if _final <= dt * 1.5:
		var d := joueur.global_position - reveur.global_position; d.y = 0
		joueur.global_position = reveur.global_position + d.normalized() * 1.9
		joueur.rotation.y = atan2(d.x, d.z)
		reveur.visible = rose
	corps.colere = move_toward(corps.colere, 0.0 if rose else 1.0, dt * 5.0)
	corps.vitesse = Vector3.ZERO
	var tete := joueur.global_position + Vector3(0, 1.95, 0)
	if rose:
		var m := (a + tete) * 0.5
		var c := (tete - a).cross(Vector3.UP).normalized() * 2.6
		cam.global_position = m + c.rotated(Vector3.UP, _final * 0.1)
		cam.look_at(m)
		if _final < dt * 1.5: corps.agir("tendre"); monde.hud.mot("« Prends celui-là aussi. »", "« C'est toi, dedans. Je ne veux pas qu'il reste seul. »")
	else:
		var u := a.lerp(tete, smoothstep(0.0, 1.5, _final) * 0.55)
		cam.global_position = u + Vector3(sin(_t * 61), cos(_t * 53), 0) * 0.012
		cam.look_at(tete)
		cam.fov = 62.0 - 16.0 * _final
	if _final > (5.0 if rose else 1.35): finir(true)

func finir(gagne: bool) -> void:
	if _fini: return
	_fini = true
	Habitant.Human.focus = monde.joueur
	monde.joueur.brule = 0.0
	if not gagne: Son.joue("coeur_noir", null, 0.0)
	monde.sortir_reve(gagne, prises)
