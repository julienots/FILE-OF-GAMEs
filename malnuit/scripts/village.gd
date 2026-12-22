class_name Village extends Node3D
## Sombreval : la rue, huit maisons, le puits, la chapelle, le bois autour. Ciel, brume, jour et nuit. Chemins de tout le bourg.
const S = preload("res://kit/surface.gd")
const Flora = preload("res://kit/flora/flora.gd")
const Props = preload("res://kit/props/props.gd")
const BORD := Vector2(54, 31)
var maisons: Array[Maison] = []
var repaire: Maison
var reverberes: Array[Objet] = []
var astar := AStar3D.new()
var ids := {}              # "maison:noeud" -> id
var rue: Array[int] = []
var flaneries: Array[Dictionary] = []
var soleil: DirectionalLight3D
var env: Environment
var ciel: ShaderMaterial
var clarte := 0.0          # 0 nuit, 1 jour
var crepuscule := 0.0
var angoisse := 0.0
var lueurs: Array[OmniLight3D] = []
var qualite := 1
var _t := 0.0

static func zr(x: float) -> float: return 2.6 * sin(x / 15.0)

func construire(etape := Callable()) -> void:
	_ciel()
	for d in Donnees.toutes():
		if etape.is_valid(): await etape.call()
		var m := Maison.new()
		add_child(m)
		m.construire(d)
		var c: int = d["cote"]
		m.position = Vector3(d["x"], 0, zr(d["x"]) - c * 9.6)
		m.rotation.y = deg_to_rad(d["yaw"]) + (0.0 if c > 0 else PI)
		maisons.append(m)
		if d["id"] == "elie": repaire = m
	if etape.is_valid(): await etape.call()
	_sol()
	_decor()
	if etape.is_valid(): await etape.call()
	_arbres()
	_chemins()
	lumiere(0.0, 0.0)

func maison(id: String) -> Maison:
	for m in maisons:
		if m.d["id"] == id: return m
	return null

func _ciel() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	we.environment = env
	env.set_meta("noeud", we)
	add_child(we)
	ciel = ShaderMaterial.new()
	ciel.shader = preload("res://kit/sky/sky.gdshader")
	for n in ["jour", "crepuscule", "nuit", "orage"]: ciel.set_shader_parameter(n, load("res://kit/sky/%s.jpg" % n))
	var sk := Sky.new()
	sk.sky_material = ciel
	sk.radiance_size = Sky.RADIANCE_SIZE_64
	sk.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sk
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15 * float(Etat.reglages["luminosite"])
	Etat.change.connect(func(): env.tonemap_exposure = 1.15 * float(Etat.reglages["luminosite"]))
	env.tonemap_white = 4.0
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.9
	soleil = DirectionalLight3D.new()
	soleil.light_cull_mask = 1
	soleil.shadow_enabled = true
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	soleil.directional_shadow_max_distance = 38.0
	soleil.shadow_blur = 1.3
	soleil.shadow_bias = 0.08
	add_child(soleil)

func lumiere(j: float, c: float) -> void:
	## j : jour, c : crépuscule ou aube.
	clarte = j; crepuscule = c
	var lune := Vector3(-0.45, 0.42, -0.79).normalized()
	ciel.set_shader_parameter("bright", j)
	ciel.set_shader_parameter("dusk", c)
	ciel.set_shader_parameter("overcast", 0.35)
	ciel.set_shader_parameter("drift", 0.0)
	ciel.set_shader_parameter("dread", angoisse)
	ciel.set_shader_parameter("moon_dir", lune)
	var br := Color("16213a").lerp(Color("8f9599"), j).lerp(Color("5e4338"), c * 0.6)
	ciel.set_shader_parameter("haze", Vector3(br.r, br.g, br.b) * Vector3(br.r, br.g, br.b) * 1.3)
	env.fog_light_color = br
	env.fog_light_energy = 1.0
	env.fog_density = lerpf(0.017, 0.011, j)
	env.ambient_light_color = Color("5f7fb4").lerp(Color("c3cad2"), j).lerp(Color("c08a70"), c * 0.4)
	env.ambient_light_energy = lerpf(0.62, 0.62, j)
	soleil.look_at_from_position(lune * 20, Vector3.ZERO) if j < 0.5 else soleil.look_at_from_position(Vector3(0.5, 0.75, 0.43) * 20, Vector3.ZERO)
	soleil.light_color = Color("8fb0ea").lerp(Color("fff0d8"), j).lerp(Color("ff9a62"), c * 0.6)
	soleil.light_energy = lerpf(1.0, 1.0, j) * (1.0 - 0.45 * c)
	RenderingServer.global_shader_parameter_set("ciel", Color("26395c").lerp(Color("aab6c0"), j).lerp(Color("a06a50"), c * 0.5))
	for m in maisons:
		for p in m.pieces:
			var l: SpotLight3D = p["lune"]
			l.light_color = Color("6f93d0").lerp(Color("ffe9c8"), j)
			l.light_energy = lerpf(1.3, 5.0, j)

func _sol() -> void:
	var nx := 150
	var nz := 104
	var pas := 1.0
	var bruit := FastNoiseLite.new(); bruit.seed = 3; bruit.frequency = 0.035
	var v := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array(); var n := PackedVector3Array()
	for j in nz + 1:
		for i in nx + 1:
			var x := (i - nx / 2.0) * pas
			var z := (j - nz / 2.0) * pas
			var d := absf(z - zr(x))
			var pav := 1.0 - smoothstep(2.3, 3.6, d + 0.6 * bruit.get_noise_2d(x * 4, z * 4))
			pav = maxf(pav, 1.0 - smoothstep(5.4, 7.0, Vector2(x + 2.0, z - zr(-2.0)).length()))
			pav *= 1.0 - smoothstep(50.0, 56.0, absf(x))
			var ter := (1.0 - smoothstep(3.2, 5.2, d)) * 0.9
			var omb := 0.0
			for m in maisons:
				var q := m.to_local(Vector3(x, 0, z))
				var e := Vector2(maxf(absf(q.x) - m.L / 2, 0), maxf(absf(q.z) - m.P / 2, 0)).length()
				omb = maxf(omb, 1.0 - smoothstep(0.0, 2.2, e))
				var al := absf(q.x - m.X(m._xporte()))
				if q.z > 0 and q.z < 9: ter = maxf(ter, 1.0 - smoothstep(0.7, 1.6, al))
				ter = maxf(ter, 0.55 * (1.0 - smoothstep(0.4, 1.8, e)))
			v.append(Vector3(x, haut(x, z), z)); c.append(Color(pav, ter, omb)); n.append(Vector3.UP)
	for j in nz + 1:
		for i in nx + 1:
			var a := v[j * (nx + 1) + mini(i + 1, nx)] - v[j * (nx + 1) + maxi(i - 1, 0)]
			var b := v[mini(j + 1, nz) * (nx + 1) + i] - v[maxi(j - 1, 0) * (nx + 1) + i]
			n[j * (nx + 1) + i] = b.cross(a).normalized()
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			ix.append_array([a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1])
	var ar := []; ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = n; ar[Mesh.ARRAY_COLOR] = c; ar[Mesh.ARRAY_INDEX] = ix
	var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var mat := ShaderMaterial.new(); mat.shader = preload("res://shaders/sol.gdshader")
	mat.set_shader_parameter("couleur", S.COULEUR); mat.set_shader_parameter("relief", S.RELIEF)
	var mi := MeshInstance3D.new(); mi.name = "Sol"; mi.mesh = me; mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

static func haut(x: float, z: float) -> float:
	var d := Vector2(maxf(absf(x) - 50.0, 0.0), maxf(absf(z) - 23.0, 0.0)).length()
	return -0.13 + smoothstep(0.0, 28.0, d) * 9.0 + 0.5 * sin(x * 0.21) * sin(z * 0.17) * smoothstep(0.0, 8.0, d)

func _decor() -> void:
	var g := Geo.new(77)
	var c := Vector3(-2.0, 0, zr(-2.0))
	# Le puits.
	g.tour(c + Vector3(0, -0.2, 0), [[1.0, 0.0], [0.98, 0.9], [1.06, 0.94], [1.06, 1.06], [0.78, 1.08], [0.76, 0.6], [0.74, 0.2]], S.MOELLON, Color("7a7164"), 24, 0.012)
	g.tour(c + Vector3(0, -0.05, 0), [[0.76, 0.35], [0.01, 0.35]], S.CENDRE, Color("020304"), 16)
	for s in [-1.0, 1.0]: g.poutre(c + Vector3(s * 0.92, -0.1, 0), c + Vector3(s * 0.88, 2.35, 0), 0.15, 0.15, S.MADRIER, Color("4a3828"), 0.03, Vector3.BACK)
	g.poutre(c + Vector3(-1.05, 1.75, 0), c + Vector3(1.05, 1.75, 0), 0.13, 0.13, S.MADRIER, Color("4a3828"), 0.02)
	g.poutre(c + Vector3(-1.15, 2.95, 0), c + Vector3(1.15, 2.95, 0), 0.12, 0.12, S.MADRIER, Color("4a3828"), 0.02)
	for s in [-1.0, 1.0]:
		var w := Vector3(0, 0.75, -s * 0.95).normalized()
		g.pan(c + Vector3(-1.25 * s, 2.2, s * 0.95), Vector3.RIGHT * s, w, 2.5, 1.22, S.ARDOISE, Color("4a505c"), [], [0, 0, 0, 0], 0.4)
		g.pan(c + Vector3(1.25 * s, 2.15, s * 0.95), Vector3.LEFT * s, w, 2.5, 1.2, S.PLANCHE, Color("3a2d22"), [], [0, 0, 0, 0], 0.9)
	g.poutre(c + Vector3(0.1, 1.7, 0), c + Vector3(0.12, 0.95, 0.02), 0.02, 0.02, S.TOILE, Color("8a7a5c"), 0.0, Vector3.BACK)
	# Murets entre les maisons.
	for b in [[-22.6, 1], [-4.2, 1], [15.5, 1], [-12.8, -1], [7.0, -1], [26.2, -1], [-37.0, 1], [-30.0, -1], [34.5, 1], [42.0, -1]]:
		var z0: float = zr(b[0]) - b[1] * 6.4
		var l := 0.0
		while l < 9.0:
			var w := g.rng.randf_range(0.45, 0.95)
			for k in 3:
				g.bloc(Vector3(b[0] + g.rng.randf_range(-0.03, 0.03) + 0.2 * sin(l * 0.4), 0.08 + k * 0.29, z0 - b[1] * (l + w / 2 + 0.2 * (k % 2))), Vector3(0.44 - k * 0.04, 0.3, w - 0.02), S.MOELLON if (k + int(l)) % 3 else S.ROCHE, Color("6b6459").darkened(g.rng.randf() * 0.2))
			l += w
	_chapelle(g)
	# Bancs, tonneaux, charrettes de bois.
	for q in [["banc", 1.4, 0.5, 3.5], ["banc", -6.0, 2.0, 1.2], ["tonneau_a", -25.2, -4.3, 0], ["tonneau_b", -24.5, -4.5, 1], ["caisse", -35.2, -5.2, 0.4], ["caisse_longue", -16.0, 6.0, 1.3], ["tonneau_brise", 12.0, -5.4, 0.5], ["seau", -3.4, 1.0, 0.2], ["statue_gothique", 43.5, 6.0, -1.9], ["echelle", 30.8, -6.1, 0.2], ["foyer", 21.0, -14.0, 0.0]]:
		var p := Vector3(q[1], -0.1, zr(q[1]) + q[2])
		Props.place(self, q[0], Transform3D(Basis(Vector3.UP, q[3]), p))
	var mi := g.pose(self, true, 1, "Decor")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Réverbères : le métier d'Élie.
	var k := 0
	for x in [-38.0, -21.0, -7.5, 1.8, 13.5, 24.0, 38.5]:
		var s := 1.0 if k % 2 else -1.0
		_reverbere(Vector3(x, -0.1, zr(x) + s * 3.7), k)
		k += 1

func _reverbere(p: Vector3, k: int) -> void:
	var g := Geo.new(k + 5)
	var fer := Color("2c2e33")
	g.tour(Vector3.ZERO, [[0.2, 0], [0.19, 0.18], [0.13, 0.24], [0.1, 0.5], [0.06, 0.6], [0.05, 1.6], [0.065, 1.64], [0.045, 1.7], [0.035, 2.75], [0.07, 2.8], [0.12, 2.86]], S.ROUILLE, fer, 10)
	for a in 4:
		var d := Vector3(cos(a * PI / 2 + PI / 4), 0, sin(a * PI / 2 + PI / 4))
		g.poutre(d * 0.13 + Vector3(0, 2.86, 0), d * 0.2 + Vector3(0, 3.28, 0), 0.02, 0.02, S.ROUILLE, fer, 0.0, Vector3.BACK if a % 2 else Vector3.RIGHT)
	g.tour(Vector3(0, 3.28, 0), [[0.24, 0.0], [0.17, 0.12], [0.06, 0.22], [0.05, 0.28], [0.03, 0.36], [0.0, 0.42]], S.ROUILLE, fer, 8)
	var o := Objet.new()
	o.name = "Reverbere"; o.genre = "lampe"
	o.position = p
	o.rotation = Vector3(0.015 * sin(k * 3.0), k * 0.7, 0.02 * cos(k * 5.0))
	add_child(o)
	g.pose(o, true, 1)
	o.pret()
	o.flamme(Vector3(0, 2.92, 0), 1, 3.0, 9.0)
	o.lumiere.position.y = 3.05
	o._feu.scale = Vector3(0.12, 0.22, 0.12)
	o._halo.scale = Vector3.ONE * 1.5
	reverberes.append(o)

func _chapelle(g: Geo) -> void:
	var o := Vector3(54.0, 0, zr(54.0) - 2.0)
	var pierre := Color("827a6d")
	# Nef (axe x), façade tournée vers la rue (-x).
	var l := 13.0
	var w := 7.6
	var h := 5.6
	g.pan(o + Vector3(0, -0.4, -w / 2), Vector3.BACK, Vector3.UP, w, h + 0.4, S.MURET, pierre, [Rect2(w / 2 - 0.9, 0.3, 1.8, 2.9)], [0, 0, 0, 0], 0.7)
	g.pan(o + Vector3(0.45, -0.2, -0.9), Vector3.BACK, Vector3.UP, 1.8, 3.1, S.PLANCHE, Color("3d2a1c"), [], [0.3, 0.3, 0.3, 0.3], 0.5, true)
	g.pan(o + Vector3(0, -0.4, w / 2), Vector3.RIGHT, Vector3.UP, l, h + 0.4, S.MURET, pierre, [], [0, 0.5, 0, 0], 0.8)
	g.pan(o + Vector3(l, -0.4, -w / 2), Vector3.LEFT, Vector3.UP, l, h + 0.4, S.MURET, pierre, [], [0, 0.5, 0, 0], 0.8)
	g.tri(o + Vector3(0, h, -w / 2), o + Vector3(0, h, w / 2), o + Vector3(0, h + 4.6, 0), Vector3.LEFT, Vector3.BACK, S.MURET, pierre)
	for s in [-1.0, 1.0]:
		var ww := Vector3(0, 4.6, -s * w / 2).normalized()
		g.pan(o + Vector3(-0.3 if s > 0 else l, h, s * w / 2) - ww * 0.5, Vector3.RIGHT * s, ww, l + 0.3, 6.5, S.ARDOISE, Color("434a56"), [], [0, 0, 0, 0], 0.8)
		for k in 4: g.poutre(o + Vector3(1.6 + k * 3.2, -0.3, s * (w / 2 + 0.35)), o + Vector3(1.6 + k * 3.2, 4.3, s * (w / 2 + 0.12)), 0.55, 0.7, S.DALLE, pierre, 0.0, Vector3(0, 0, s))
	# Clocher.
	var t := o + Vector3(2.2, 0, -w / 2 - 1.4)
	g.poutre(t + Vector3(0, -0.4, 0), t + Vector3(0, 11.5, 0), 3.0, 3.0, S.MURET, pierre, 0.03, Vector3.RIGHT)
	for y in [4.2, 8.0, 11.5]: g.bloc(t + Vector3(0, y, 0), Vector3(3.3, 0.24, 3.3), S.DALLE, pierre.lightened(0.05))
	for a in 4:
		var b := Basis(Vector3.UP, a * PI / 2)
		for x in [-0.55, 0.55]: g.pan(t + b * Vector3(x - 0.3, 8.6, 1.515), b * Vector3.RIGHT, Vector3.UP, 0.6, 2.1, S.CENDRE, Color("060708"), [], [0, 0, 0, 0], 1.0)
		var p0 := t + b * Vector3(-1.75, 11.6, 1.75)
		var p1 := t + b * Vector3(1.75, 11.6, 1.75)
		var so := t + Vector3(0.12, 19.0, 0.05)
		g.tri(p0, p1, so, (p1 - p0).cross(so - p0).normalized(), (p1 - p0).normalized(), S.ARDOISE, Color("434a56"))
	g.poutre(t + Vector3(0.12, 18.8, 0.05), t + Vector3(0.18, 20.2, 0.05), 0.06, 0.06, S.ROUILLE, Color("2c2e33"), 0.0, Vector3.RIGHT)
	g.poutre(t + Vector3(0.16, 19.8, -0.3), t + Vector3(0.16, 19.8, 0.4), 0.06, 0.06, S.ROUILLE, Color("2c2e33"), 0.0)
	# Rosace éclairée.
	var r := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(2.4, 2.4)
	r.mesh = q
	r.material_override = S.stained(0)
	r.position = o + Vector3(-0.04, 6.3, 0)
	r.rotation.y = -PI / 2
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(r)
	# Tombes.
	for k in 16:
		var x := 45.5 + (k % 4) * 1.7 + g.rng.randf() * 0.5
		var z := zr(50.0) + 6.5 + (k / 4) * 2.3 + g.rng.randf() * 0.6
		var st := MeshInstance3D.new()
		st.mesh = _tombe()
		st.material_override = S.drape(S.ENDUIT_MOUSSU, "7d7a70", 0.6)
		st.position = Vector3(x, 0.42, z)
		st.rotation = Vector3(g.rng.randf_range(-0.12, 0.12), -PI / 2 + g.rng.randf_range(-0.2, 0.2), g.rng.randf_range(-0.14, 0.14))
		st.scale = Vector3(0.75, g.rng.randf_range(0.95, 1.25), 0.16)
		st.visibility_range_end = 60.0
		add_child(st)

static var _st: ArrayMesh
static func _tombe() -> ArrayMesh:
	if _st == null: _st = S.stele()
	return _st

func _arbres() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 21
	var esp: Array = Flora.trees().keys()
	var par := {}
	# Ceinture du bois : images tournées vers l'œil.
	var loin := []
	var k := 0
	while loin.size() < 210:
		k += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(1.0, 1.42)
		var p := Vector3(cos(a) * 62.0 * r, 0, sin(a) * 38.0 * r)
		if absf(p.x) < 59 and absf(p.z) < 28 or absf(p.x) > 88: continue
		if p.x > 48 and absf(p.z) < 13: continue
		p.y = haut(clampf(p.x, -74, 74), clampf(p.z, -51, 51)) - 0.3
		loin.append([["sapin_a", "sapin_b", "pin", "mort_a", "chene", "sapin_a", "bouleau"][k % 7], p])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = Flora.quad(); mm.instance_count = loin.size()
	for i in loin.size():
		var e: Dictionary = Flora.trees()[loin[i][0]]
		var h: float = e["h"] * rng.randf_range(0.75, 1.15)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * h), loin[i][1]))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(float(e["row"]), e["span"], rng.randf(), rng.randf() * TAU))
	mm.custom_aabb = AABB(Vector3(-95, -5, -60), Vector3(190, 40, 120))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat: ShaderMaterial = Flora.far().duplicate()
	mat.set_shader_parameter("range", Vector2(6.0, 9.0))
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# Arbres du bourg.
	for q in [["chene", -9.5, 3.9, 9.5], ["mort_c", 8.2, 4.4, 8.0], ["mort_a", -40.0, -5.0, 9.0], ["bouleau", 16.0, -13.5, 9.5], ["mort_a", 41.5, -7.5, 8.5], ["chene", -22.0, -14.5, 11.0], ["bouleau", 7.3, 14.5, 10.0], ["mort_c", 27.5, 12.5, 7.5], ["mort_b", 48.0, 8.0, 6.5], ["chene", -36.5, 9.0, 11.5], ["bouleau", -13.0, 14.0, 8.5]]:
		var t := Flora.tree(q[0])
		for niv in [["mesh", 0.0, 15.0], ["mid_mesh", 12.0, 48.0]]:
			var a := MultiMeshInstance3D.new()
			var m1 := MultiMesh.new()
			m1.transform_format = MultiMesh.TRANSFORM_3D; m1.use_colors = true; m1.use_custom_data = true; m1.mesh = t[niv[0]]; m1.instance_count = 1
			m1.set_instance_transform(0, Transform3D(Basis(Vector3.UP, q[1]).scaled(Vector3.ONE * q[3]), Vector3.ZERO))
			m1.set_instance_color(0, Color.WHITE)
			m1.set_instance_custom_data(0, Color(0.5, 0.3, Flora.LEAN[q[0]], 0))
			a.multimesh = m1
			a.position = Vector3(q[1], -0.15, zr(q[1]) + q[2])
			a.visibility_range_begin = niv[1]; a.visibility_range_end = niv[2]
			add_child(a)
	# Herbes hautes au pied des murs et dans les jardins.
	var lots := {}
	for i in 1500:
		var p := Vector3(rng.randf_range(-52, 52), 0, rng.randf_range(-27, 27))
		var d := absf(p.z - zr(p.x))
		if d < 4.6: continue
		var libre := true
		var pres := false
		for m in maisons:
			var l := m.to_local(p)
			var e := Vector2(maxf(absf(l.x) - m.L / 2, 0), maxf(absf(l.z) - m.P / 2, 0)).length()
			if e < 0.35 or (l.z > 0 and l.z < 8 and absf(l.x - m.X(m._xporte())) < 1.1): libre = false
			if e < 2.2: pres = true
		if not libre or (not pres and rng.randf() < 0.45): continue
		p.y = haut(p.x, p.z) - 0.03
		var n: String = ["herbe_haute", "herbe_seche", "ortie", "herbe_haute", "herbe_seche", "fougere", "buisson"][rng.randi() % 7]
		if not Flora.has(n):
			for alt in Flora._mesh.keys():
				if alt.begins_with(n): n = alt; break
		if not Flora.has(n): continue
		var cle := "%s_%d_%d" % [n, floori(p.x / 18.0), floori(p.z / 18.0)]
		if not lots.has(cle): lots[cle] = [n, []]
		lots[cle][1].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.25)), p))
	for cle in lots:
		var m2 := MultiMesh.new()
		m2.transform_format = MultiMesh.TRANSFORM_3D; m2.use_colors = true; m2.use_custom_data = true; m2.mesh = Flora.mesh(lots[cle][0]); m2.instance_count = lots[cle][1].size()
		var o: Vector3 = lots[cle][1][0].origin
		for i in lots[cle][1].size():
			var x: Transform3D = lots[cle][1][i]
			x.origin -= o
			m2.set_instance_transform(i, x)
			m2.set_instance_color(i, Color.WHITE)
			m2.set_instance_custom_data(i, Color(rng.randf(), rng.randf_range(0.3, 0.9), 0.05, 0))
		var b := MultiMeshInstance3D.new()
		b.multimesh = m2; b.position = o
		b.visibility_range_end = 40.0
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_to_group("herbes")
		add_child(b)

func _chemins() -> void:
	var id := 0
	var x := -44.0
	while x <= 46.0:
		for s in [-1.4, 1.4]:
			astar.add_point(id, Vector3(x, 0, zr(x) + s))
			rue.append(id)
			if s > 0: astar.connect_points(id, id - 1)
			if id > 1: astar.connect_points(id, id - 2)
			id += 1
		x += 3.0
	# Le puits bouche le milieu de la place : rien ne passe à moins d'un mètre cinquante.
	var puits := Vector3(-2.0, 0, zr(-2.0))
	for r in rue:
		var p := astar.get_point_position(r)
		if p.distance_to(puits) < 1.7: astar.set_point_position(r, puits + (p - puits).normalized() * 2.0)
	for m in maisons:
		for n in m.noeuds:
			ids["%s:%s" % [m.d["id"], n]] = id
			astar.add_point(id, m.to_global(m.noeuds[n]))
			id += 1
		for l in m.liens: astar.connect_points(ids["%s:%s" % [m.d["id"], l[0]]], ids["%s:%s" % [m.d["id"], l[1]]])
		var de: int = ids["%s:dehors" % m.d["id"]]
		var pd := astar.get_point_position(de)
		var tri := rue.duplicate()
		tri.sort_custom(func(a, b): return astar.get_point_position(a).distance_squared_to(pd) < astar.get_point_position(b).distance_squared_to(pd))
		astar.connect_points(de, tri[0])
		astar.connect_points(de, tri[1])

	for q in [[-2.0, 2.1], [-4.1, 0.2], [0.1, -0.6], [1.4, 1.9], [-6.0, 0.6], [-27.0, -2.4], [12.0, 2.5], [21.0, -2.4], [33.0, 2.4], [45.0, 4.6]]:
		var p := Vector3(q[0], 0, zr(q[0]) + q[1])
		var b := rue[0]
		for r in rue:
			if astar.get_point_position(r).distance_to(p) < astar.get_point_position(b).distance_to(p): b = r
		var v := puits - p
		flaneries.append({"id": b, "pos": p, "cap": atan2(-v.x, -v.z)})

func maison_proche(p: Vector3) -> Maison:
	for m in maisons:
		if Vector2(p.x - m.position.x, p.z - m.position.z).length() < 9.0: return m
	return null

func chemin(de: Vector3, dans: Maison, vers: int) -> PackedVector3Array:
	## Chemin depuis une position : on ne part que d'un point de la même pièce, jamais à travers un mur.
	var meilleur := -1
	var dist := 1e9
	if dans:
		var i := dans.piece_de(de)
		for n in dans.noeuds:
			var p := dans.to_global(dans.noeuds[n])
			var ip := dans.piece_de(p)
			var d := p.distance_to(de) + absf(p.y - de.y) * 4.0 + (0.0 if ip == i else 6.0)
			if d < dist: dist = d; meilleur = ids["%s:%s" % [dans.d["id"], n]]
	else:
		for r in rue:
			var d := astar.get_point_position(r).distance_to(de)
			if d < dist: dist = d; meilleur = r
		for m in maisons:
			var q: int = ids["%s:dehors" % m.d["id"]]
			var d := astar.get_point_position(q).distance_to(de)
			if d < dist: dist = d; meilleur = q
	return astar.get_point_path(meilleur, vers)

func maison_de(p: Vector3) -> Maison:
	for m in maisons:
		if absf(p.x - m.position.x) < 8.0 and absf(p.z - m.position.z) < 7.0 and m.piece_de(p) >= 0: return m
	return null

## Rendu : pièces lointaines cachées, lumières proches seulement, ombres pour les deux plus proches.
func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.12
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var o := cam.global_position
	var l := []
	for m in maisons:
		var d := Vector2(o.x - m.position.x, o.z - m.position.z).length()
		m.dedans.visible = d < 24.0
		for i in 4:
			var p := m.pieces[i]
			p["lune"].visible = d < 11.0
			for k in ["lampe", "feu"]:
				var ob: Objet = p[k]
				if ob == null: continue
				ob.lumiere.visible = ob.allume and d < 22.0
				if ob.lumiere.visible: l.append([o.distance_to(ob.lumiere.global_position), ob.lumiere])
		if m.fumee: m.fumee.visible = d < 60.0
	for r in reverberes:
		var d := o.distance_to(r.global_position)
		r.lumiere.visible = r.allume and d < 34.0
		if r.lumiere.visible: l.append([d + 3.0, r.lumiere])
	l.sort_custom(func(a, b): return a[0] < b[0])
	var nb: int = [0, 0, 2][qualite]
	for i in l.size(): l[i][1].shadow_enabled = i < nb and l[i][0] < 12.0

func regler_qualite(q: int) -> void:
	qualite = q
	soleil.shadow_enabled = q > 0
	get_viewport().scaling_3d_scale = [0.62, 0.8, 1.0][q]
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if q == 0 else Viewport.MSAA_2X
	env.glow_enabled = q > 0
	env.glow_intensity = 0.55; env.glow_strength = 0.9; env.glow_bloom = 0.04; env.glow_hdr_threshold = 0.95
	for h in get_tree().get_nodes_in_group("herbes"): h.visible = q > 0

func retablir() -> void:
	## Au retour d'un rêve, le ciel et la brume du bourg reprennent leur place.
	var we: WorldEnvironment = env.get_meta("noeud")
	we.environment = env
