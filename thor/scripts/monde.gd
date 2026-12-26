class_name Monde extends Node3D
## Relief continu, eau, ciel, météo, cratères. Le sol est analytique : h(x, z) est la seule vérité, à l'écran comme en jeu.
static var i: Monde
const CR := 12
var nom := ""; var J := {}; var N := 0; var cell := 1.0; var demi := 0.0; var H: PackedFloat32Array; var C: PackedFloat32Array; var m := 0; var mi: PackedFloat32Array; var cmi: PackedFloat32Array; var props: PackedFloat32Array
var plaf := false; var dessous := false; var eau := -999.0; var crat: Array[Vector4] = []; var crat2: Array[Vector4] = []; var _cn := 0; var _cv := PackedFloat32Array()
var mt: ShaderMaterial; var mp: ShaderMaterial; var th: ImageTexture; var tc: ImageTexture; var tn: Texture2D; var ts: Texture2D; var bruit: Texture2D; var mats: TextureLayered; var rels: TextureLayered
var env: Environment; var we: WorldEnvironment; var lune: DirectionalLight3D; var ciel: ShaderMaterial; var decor: Decor
var _g: ArrayMesh; var _g2: ArrayMesh; var _pool: Array[RID] = []; var _nu := 0; var _pos := Vector3(1e9, 0, 0); var _feuille := 20.0; var _racine := 0.0; var _f: PackedFloat32Array = []
var mer: MeshInstance3D; var mm_eau: ShaderMaterial; var pluie: MultiMeshInstance3D; var m_pluie: ShaderMaterial; var brume: MeshInstance3D; var m_brume: ShaderMaterial; var herbe: MultiMeshInstance3D; var m_herbe: ShaderMaterial
var temps := 0.0; var flash := Vector3.ZERO; var _fd := Vector3(0.2, 0.9, 0.3); var orage := 1.0; var _pe := 4.0; var am := {}; var am_v := {}; var force_ciel := {}; var tempete := 0.0
signal tonnerre(p: Vector3, f: float)

func charger(n: String) -> void:
	i = self; nom = n; J = JSON.parse_string(FileAccess.get_file_as_string("res://data/cartes/%s.json" % n)); cell = J.cell; dessous = J.get("dessous", false); eau = float(J.eau) if J.eau != null else -999.0
	var f := FileAccess.open("res://data/cartes/%s.bin" % n, FileAccess.READ); N = f.get_32(); plaf = f.get_32() == 1; var np := f.get_32(); m = f.get_32(); demi = N * cell * 0.5
	var bh := f.get_buffer(N * N * 4); H = bh.to_float32_array(); mi = f.get_buffer(m * m * 8).to_float32_array(); var bc := PackedByteArray()
	if plaf: bc = f.get_buffer(N * N * 4); C = bc.to_float32_array(); cmi = f.get_buffer(m * m * 8).to_float32_array()
	props = f.get_buffer(np * 32).to_float32_array(); f.close()
	th = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, bh)); tc = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, bc)) if plaf else th
	tn = load("res://data/cartes/%s_n.png" % n); ts = load("res://data/cartes/%s_s.png" % n); bruit = load("res://tex/bruit.png"); mats = load("res://tex/mat_col.webp"); rels = load("res://tex/mat_nor.webp")
	for k in CR: crat.append(Vector4.ZERO); crat2.append(Vector4.ZERO); _cv.append(0.0)
	_racine = N * cell; _feuille = _racine; while _feuille * 0.5 >= 15.9: _feuille *= 0.5
	mt = _mat(false); _g = _grille(false)
	if plaf: mp = _mat(true); _g2 = _grille(true)
	_ciel(); _eau(); _meteo(); decor = Decor.new(); add_child(decor); decor.construire(self); qualite()
func _mat(p: bool) -> ShaderMaterial:
	var s := ShaderMaterial.new(); s.shader = load("res://shaders/terrain.gdshader"); s.set_shader_parameter("haut", tc if p else th); s.set_shader_parameter("autre", th if p else tc); s.set_shader_parameter("carte_n", tn); s.set_shader_parameter("carte_s", ts); s.set_shader_parameter("mats", mats); s.set_shader_parameter("rels", rels); s.set_shader_parameter("bruit", bruit)
	s.set_shader_parameter("cell", cell); s.set_shader_parameter("N", float(N)); s.set_shader_parameter("portee", 40.0 * cell); s.set_shader_parameter("plafond", 1.0 if p else 0.0); s.set_shader_parameter("dessous", 1.0 if dessous else 0.0); s.set_shader_parameter("eau_y", eau); s.set_shader_parameter("grotte", 1.0 if plaf and not dessous else 0.0)
	var c := PackedInt32Array(); for k in 6: c.append(int(J.plafond_mat) if p else int(J.mat[k])); 
	s.set_shader_parameter("couches", c); return s
func _grille(inv: bool) -> ArrayMesh:
	var v := PackedVector3Array(); var ix := PackedInt32Array()
	for z in 33: for x in 33: v.append(Vector3(x / 32.0, 0, z / 32.0))
	for z in 32: for x in 32:
		var a := z * 33 + x; var q := [a, a + 1, a + 34, a, a + 34, a + 33] if (x + z) % 2 == 0 else [a, a + 1, a + 33, a + 1, a + 34, a + 33]
		if inv: q.reverse()
		ix.append_array(q)
	var r := []; r.resize(Mesh.ARRAY_MAX); r[Mesh.ARRAY_VERTEX] = v; r[Mesh.ARRAY_INDEX] = ix; var g := ArrayMesh.new(); g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r); return g
func _exit_tree() -> void:
	for r in _pool: RenderingServer.free_rid(r)
	if i == self: i = null

# --- hauteur ---
func _b(A: PackedFloat32Array, x: float, z: float) -> float:
	var p := clampf(x / cell + N * 0.5, 0.0, N - 1.001); var q := clampf(z / cell + N * 0.5, 0.0, N - 1.001); var a := int(p); var b := int(q); var u := p - a; var v := q - b; var k := b * N + a
	return lerpf(lerpf(A[k], A[k + 1], u), lerpf(A[k + N], A[k + N + 1], u), v)
func h(x: float, z: float) -> float:
	var y := _b(H, x, z)
	if dessous and y < _b(C, x, z): return -1000.0
	if _cn > 0: for k in CR: var c := crat[k]; if c.z > 0.0: var u := sqrt((x - c.x) * (x - c.x) + (z - c.y) * (z - c.y)) / c.z; if u < 1.6: var b := maxf(0.0, 1.0 - u * u); var w := maxf(0.0, 1.0 - absf(u - 1.12) * 2.6); y += (-b * b + 0.22 * w * w) * c.w
	return y
func hp(p: Vector3) -> float: return h(p.x, p.z)
## Plafond des grottes ; infini ailleurs.
func haut(p: Vector3) -> float: return _b(C, p.x, p.z) if plaf and not dessous else 1e6
func normale(p: Vector3, e := 0.7) -> Vector3: return Vector3(h(p.x - e, p.z) - h(p.x + e, p.z), 2.0 * e, h(p.x, p.z - e) - h(p.x, p.z + e)).normalized()
func dans(p: Vector3) -> bool: return absf(p.x) < demi - 12.0 and absf(p.z) < demi - 12.0
## Un point est-il sous le relief ? (caméra, projectiles)
func plein(p: Vector3) -> bool:
	if dessous: var a := _b(H, p.x, p.z); var b := _b(C, p.x, p.z); return a > b and p.y < a and p.y > b
	return p.y < h(p.x, p.z) or p.y > haut(p)
func rayon(a: Vector3, d: Vector3, L: float, pas := 1.0) -> float: # distance au relief le long d'un rayon, ou L
	var t := 0.0
	while t < L:
		t = minf(t + pas, L)
		if plein(a + d * t):
			var u := t - pas
			for k in 5:
				var x := (u + t) * 0.5
				if plein(a + d * x): t = x
				else: u = x
			return t
	return L
func mouille(p: Vector3) -> float: return clampf(eau - h(p.x, p.z), 0.0, 50.0) if eau > -900.0 and p.y < eau + 0.6 else 0.0
func zone(p: Vector3) -> String:
	var b := ""; var bd := 1e9
	for z in J.zones: var q: Array = J.zones[z]; var d := Vector2(p.x - q[0], p.z - q[1]).length() / float(q[2]); if d < bd: bd = d; b = z
	return b
# --- cratères ---
func cratere(p: Vector3, r: float, prof: float, col: Color, f := 1.0) -> void:
	if absf(p.y - h(p.x, p.z)) > 3.0: return
	var n := _cn; var vieux := 1e9
	for k in CR: if crat[k].z > 0.0 and Vector2(crat[k].x - p.x, crat[k].y - p.z).length() < crat[k].z * 0.5: n = k; r = maxf(r, crat[k].z); prof = minf(maxf(prof, crat[k].w * 1.12), r * 0.42); vieux = -1.0; break
	if vieux > 0.0:
		n = 0; for k in CR: if _cv[k] < vieux: vieux = _cv[k]; n = k
	crat[n] = Vector4(p.x, p.z, r, prof); crat2[n] = Vector4(col.r, col.g, col.b, f); _cv[n] = temps + 1.0; _cn = CR; _env_crat()
func reparer(p: Vector3, r: float) -> void: for k in CR: if crat[k].z > 0.0 and Vector2(crat[k].x - p.x, crat[k].y - p.z).length() < r: crat[k].z = 0.0; _cv[k] = 0.0; _env_crat()
func _env_crat() -> void: for s in [mt, m_herbe]: if s: s.set_shader_parameter("crat", crat); s.set_shader_parameter("crat2", crat2)

# --- quadtree ---
func _bornes(x: float, z: float, s: float, A: PackedFloat32Array) -> Vector2:
	var t := _racine / m; var a := clampi(int((x + demi) / t), 0, m - 1); var b := clampi(int((z + demi) / t), 0, m - 1); var n := maxi(1, int(s / t + 0.01)); var lo := 1e9; var hi := -1e9
	for q in range(b, mini(b + n, m)): for p in range(a, mini(a + n, m)): var k := (q * m + p) * 2; lo = minf(lo, A[k]); hi = maxf(hi, A[k + 1])
	return Vector2(lo, hi)
var _bo := {}
func _maj(c: Vector3) -> void:
	_nu = 0; var R := 40.0 / 32.0; var pile: Array[Vector3] = [Vector3(-demi, -demi, _racine)]
	while not pile.is_empty():
		var q: Vector3 = pile.pop_back(); var s := q.z; var dx := maxf(maxf(q.x - c.x, c.x - q.x - s), 0.0); var dz := maxf(maxf(q.y - c.z, c.z - q.y - s), 0.0)
		if s > _feuille + 0.1 and dx * dx + dz * dz < (R * s * 0.5) * (R * s * 0.5): var e := s * 0.5; pile.append(Vector3(q.x, q.y, e)); pile.append(Vector3(q.x + e, q.y, e)); pile.append(Vector3(q.x, q.y + e, e)); pile.append(Vector3(q.x + e, q.y + e, e))
		else:
			_poser(q, false); if plaf: _poser(q, true)
	for k in range(_nu, _pool.size()): RenderingServer.instance_set_visible(_pool[k], false)
func _poser(q: Vector3, p: bool) -> void:
	var cle := Vector4(q.x, q.y, q.z, 1.0 if p else 0.0)
	if not _bo.has(cle): _bo[cle] = _bornes(q.x, q.y, q.z, cmi if p else mi)
	var b: Vector2 = _bo[cle]; if b.y < -190.0: return
	if _nu >= _pool.size(): var n := RenderingServer.instance_create(); RenderingServer.instance_set_scenario(n, get_world_3d().scenario); RenderingServer.instance_geometry_set_cast_shadows_setting(n, RenderingServer.SHADOW_CASTING_SETTING_OFF); _pool.append(n)
	var r := _pool[_nu]; _nu += 1; RenderingServer.instance_set_base(r, _g2.get_rid() if p else _g.get_rid()); RenderingServer.instance_geometry_set_material_override(r, (mp if p else mt).get_rid()); RenderingServer.instance_set_transform(r, Transform3D(Basis.from_scale(Vector3(q.z, 1, q.z)), Vector3(q.x, 0, q.y))); RenderingServer.instance_set_custom_aabb(r, AABB(Vector3(-0.02, b.x - 8.0, -0.02), Vector3(1.04, b.y - b.x + 12.0, 1.04))); RenderingServer.instance_set_visible(r, true)

# --- ciel, eau, météo ---
## Ambiances. zen, hor, nua : ciel ; fog : couleur, densité ; lune : couleur, force ; amb : force ; pl : 0 pluie 1 neige 2 cendre ; pd densité ; mo mouillé
const AMB := {
	"asgard": {"zen": Vector3(0.018, 0.025, 0.043), "hor": Vector3(0.115, 0.145, 0.19), "nua": Vector3(0.15, 0.18, 0.235), "fog": Vector3(0.082, 0.102, 0.135), "fd": 0.0042, "lune": Vector3(0.60, 0.72, 1.0), "lf": 0.62, "amb": 0.62, "pl": 0.0, "pd": 1.0, "mo": 0.85, "br": 0.40, "or": 1.0, "ve": 1.0, "co": 0.86, "au": 0.0},
	"foret": {"zen": Vector3(0.012, 0.018, 0.020), "hor": Vector3(0.080, 0.098, 0.088), "nua": Vector3(0.10, 0.12, 0.115), "fog": Vector3(0.062, 0.078, 0.070), "fd": 0.0145, "lune": Vector3(0.66, 0.82, 0.78), "lf": 0.50, "amb": 0.58, "pl": 0.0, "pd": 0.35, "mo": 0.65, "br": 0.85, "or": 0.55, "ve": 0.55, "co": 0.94, "au": 0.0},
	"montagnes": {"zen": Vector3(0.030, 0.040, 0.060), "hor": Vector3(0.19, 0.225, 0.27), "nua": Vector3(0.22, 0.26, 0.31), "fog": Vector3(0.155, 0.185, 0.225), "fd": 0.0052, "lune": Vector3(0.74, 0.84, 1.0), "lf": 0.80, "amb": 0.72, "pl": 1.0, "pd": 1.0, "mo": 0.25, "br": 0.45, "or": 0.55, "ve": 1.8, "co": 0.84, "au": 0.4},
	"helheim": {"zen": Vector3(0.010, 0.020, 0.030), "hor": Vector3(0.060, 0.105, 0.115), "nua": Vector3(0.075, 0.11, 0.125), "fog": Vector3(0.045, 0.078, 0.086), "fd": 0.0070, "lune": Vector3(0.50, 0.88, 0.95), "lf": 0.55, "amb": 0.55, "pl": 0.0, "pd": 0.6, "mo": 0.9, "br": 0.75, "or": 0.8, "ve": 1.2, "co": 0.80, "au": 0.9},
	"lande": {"zen": Vector3(0.018, 0.024, 0.038), "hor": Vector3(0.125, 0.14, 0.165), "nua": Vector3(0.14, 0.16, 0.20), "fog": Vector3(0.088, 0.10, 0.122), "fd": 0.0050, "lune": Vector3(0.64, 0.74, 0.96), "lf": 0.62, "amb": 0.62, "pl": 0.0, "pd": 0.7, "mo": 0.7, "br": 0.5, "or": 0.8, "ve": 1.2, "co": 0.84, "au": 0.0},
	"yggdrasil": {"zen": Vector3(0.022, 0.022, 0.032), "hor": Vector3(0.135, 0.125, 0.125), "nua": Vector3(0.15, 0.145, 0.16), "fog": Vector3(0.095, 0.090, 0.092), "fd": 0.0062, "lune": Vector3(0.90, 0.80, 0.70), "lf": 0.62, "amb": 0.62, "pl": 2.0, "pd": 0.8, "mo": 0.4, "br": 0.6, "or": 0.6, "ve": 0.5, "co": 0.72, "au": 0.7},
	"racines": {"zen": Vector3(0.002, 0.003, 0.004), "hor": Vector3(0.022, 0.046, 0.044), "nua": Vector3.ZERO, "fog": Vector3(0.026, 0.050, 0.048), "fd": 0.022, "lune": Vector3(0.45, 0.75, 0.70), "lf": 0.42, "amb": 1.75, "pl": 2.0, "pd": 0.45, "mo": 0.75, "br": 0.45, "or": 0.0, "ve": 0.12, "co": 0.5, "au": 0.0},
	"vide": {"zen": Vector3(0.006, 0.004, 0.018), "hor": Vector3(0.05, 0.02, 0.07), "nua": Vector3(0.02, 0.01, 0.04), "fog": Vector3(0.045, 0.018, 0.055), "fd": 0.0032, "lune": Vector3(1.0, 0.62, 0.52), "lf": 0.85, "amb": 0.55, "pl": 2.0, "pd": 0.6, "mo": 0.15, "br": 0.0, "or": 0.25, "ve": 0.2, "co": 0.0, "au": 0.0},
	"sanctuaire": {"zen": Vector3(0.030, 0.034, 0.062), "hor": Vector3(0.17, 0.125, 0.10), "nua": Vector3(0.12, 0.09, 0.06), "fog": Vector3(0.13, 0.092, 0.070), "fd": 0.0042, "lune": Vector3(1.0, 0.76, 0.46), "lf": 1.45, "amb": 0.46, "pl": 2.0, "pd": 1.0, "mo": 0.35, "br": 0.0, "or": 0.0, "ve": 0.15, "co": 0.0, "au": 0.0}}
func _ciel() -> void:
	we = WorldEnvironment.new(); env = Environment.new(); we.environment = env; add_child(we); var s := Sky.new(); ciel = ShaderMaterial.new(); ciel.shader = load("res://shaders/ciel.gdshader"); ciel.set_shader_parameter("bruit", bruit); ciel.set_shader_parameter("vide", 1.0 if J.ciel == "vide" else 0.0); ciel.set_shader_parameter("creation", 1.0 if J.ciel == "creation" else 0.0); ciel.set_shader_parameter("noir", 1.0 if J.ciel == "noir" else 0.0)
	s.sky_material = ciel; s.process_mode = Sky.PROCESS_MODE_QUALITY; s.radiance_size = Sky.RADIANCE_SIZE_64; env.background_mode = Environment.BG_SKY; env.sky = s; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 3.2; env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_sky_affect = 0.0; env.fog_aerial_perspective = 0.0
	env.adjustment_enabled = true; env.adjustment_contrast = 1.06; env.adjustment_saturation = 1.06
	lune = DirectionalLight3D.new(); lune.rotation_degrees = Vector3(-38, 28, 0); lune.shadow_enabled = true; lune.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; lune.directional_shadow_max_distance = 70.0; lune.shadow_bias = 0.06; lune.shadow_normal_bias = 1.6; lune.light_specular = 1.2; add_child(lune)
	am = AMB["asgard"].duplicate()
func _eau() -> void:
	if eau < -900.0: return
	mer = MeshInstance3D.new(); var v := PackedVector3Array(); var ix := PackedInt32Array(); var R := [0.0]; var r := 2.5; while r < 2600.0: R.append(r); r *= 1.095
	var S := 72; for a in R: for k in S: v.append(Vector3(cos(k * TAU / S) * a, 0, sin(k * TAU / S) * a))
	for a in R.size() - 1: for k in S: var p := a * S + k; var q := a * S + (k + 1) % S; ix.append_array([p, q, q + S, p, q + S, p + S])
	var t := []; t.resize(Mesh.ARRAY_MAX); t[Mesh.ARRAY_VERTEX] = v; t[Mesh.ARRAY_INDEX] = ix; var g := ArrayMesh.new(); g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t); mer.mesh = g; mm_eau = ShaderMaterial.new(); mm_eau.shader = load("res://shaders/eau.gdshader"); mm_eau.set_shader_parameter("haut", th); mm_eau.set_shader_parameter("bruit", bruit); mm_eau.set_shader_parameter("cell", cell); mm_eau.set_shader_parameter("N", float(N)); mer.material_override = mm_eau; mer.custom_aabb = AABB(Vector3(-2600, -6, -2600), Vector3(5200, 12, 5200)); mer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mer.position.y = eau; add_child(mer)
static func nuee(n: int, graine := 7) -> ArrayMesh: # nuage de quads : COLOR = quatre tirages, UV2 = deux autres
	var g := RandomNumberGenerator.new(); g.seed = graine; var v := PackedVector3Array(); var u := PackedVector2Array(); var u2 := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	for k in n:
		var q := Color(g.randf(), g.randf(), g.randf(), g.randf()); var w := Vector2(float(k) / n, g.randf()); for z in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: v.append(Vector3(z.x, z.y, 0)); u.append(z); u2.append(w); c.append(q)
		var a := k * 4; ix.append_array([a, a + 1, a + 2, a, a + 2, a + 3])
	var t := []; t.resize(Mesh.ARRAY_MAX); t[Mesh.ARRAY_VERTEX] = v; t[Mesh.ARRAY_TEX_UV] = u; t[Mesh.ARRAY_TEX_UV2] = u2; t[Mesh.ARRAY_COLOR] = c; t[Mesh.ARRAY_INDEX] = ix; var m_ := ArrayMesh.new(); m_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t); return m_
var pl: MeshInstance3D
func _meteo() -> void:
	pl = MeshInstance3D.new(); pl.mesh = nuee(900, 3); m_pluie = ShaderMaterial.new(); m_pluie.shader = load("res://shaders/pluie.gdshader"); pl.material_override = m_pluie; pl.extra_cull_margin = 16384.0; pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(pl)
	if not dessous:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = false; mm.mesh = nuee(1, 5); mm.instance_count = 0; brume = MeshInstance3D.new(); m_brume = ShaderMaterial.new(); m_brume.shader = load("res://shaders/brume.gdshader"); m_brume.set_shader_parameter("haut", th); m_brume.set_shader_parameter("bruit", bruit); m_brume.set_shader_parameter("cell", cell); m_brume.set_shader_parameter("N", float(N)); brume.mesh = nuee(34, 11); brume.material_override = m_brume; brume.extra_cull_margin = 16384.0; brume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(brume)
	if nom == "monde": _herbe()
func _herbe() -> void:
	herbe = MultiMeshInstance3D.new(); m_herbe = ShaderMaterial.new(); m_herbe.shader = load("res://shaders/herbe.gdshader"); m_herbe.set_shader_parameter("haut", th); m_herbe.set_shader_parameter("carte_n", tn); m_herbe.set_shader_parameter("cell", cell); m_herbe.set_shader_parameter("N", float(N)); herbe.material_override = m_herbe; herbe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; herbe.extra_cull_margin = 16384.0; add_child(herbe)
	var g := RandomNumberGenerator.new(); g.seed = 5; var v := PackedVector3Array(); var ix := PackedInt32Array() # touffe : brins courbes à trois segments
	for b in 6:
		var a := g.randf() * TAU; var o := Vector3(g.randf_range(-0.22, 0.22), 0, g.randf_range(-0.22, 0.22)); var d := Vector3(cos(a), 0, sin(a)); var l := g.randf_range(0.35, 0.85); var w := Vector3(-d.z, 0, d.x) * g.randf_range(0.015, 0.027); var k := v.size(); var co := g.randf_range(0.15, 0.55)
		for s in 2: var t := s / 2.0; var p := o + d * co * t * t * l + Vector3(0, l * t, 0); v.append(p - w * (1.0 - t * 0.6)); v.append(p + w * (1.0 - t * 0.6))
		v.append(o + d * co * l + Vector3(0, l * 0.92, 0)); ix.append_array([k, k + 1, k + 3, k, k + 3, k + 2, k + 2, k + 3, k + 4])
	var t_ := []; t_.resize(Mesh.ARRAY_MAX); t_[Mesh.ARRAY_VERTEX] = v; t_[Mesh.ARRAY_INDEX] = ix; var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t_); herbe.set_meta("m", me)
func qualite() -> void:
	var q := int(Etat.r.qualite); pl.mesh = nuee([350, 600, 900, 1300, 1800][q], 3); lune.shadow_enabled = q > 0; lune.directional_shadow_max_distance = [30, 30, 40, 80, 120][q]; lune.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q < 3 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; RenderingServer.directional_shadow_atlas_set_size([1024, 1536, 2048, 3072, 4096][q], true)
	if brume: brume.visible = q > 0
	env.glow_enabled = q >= 2; env.glow_intensity = 0.55; env.glow_strength = 1.0; env.glow_bloom = 0.02; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE; env.glow_hdr_threshold = 1.05
	if herbe:
		var n: int = [0, 2400, 5000, 9000, 15000][q]; var r: float = [20.0, 24.0, 32.0, 40.0, 50.0][q]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = herbe.get_meta("m"); mm.instance_count = n; var g := RandomNumberGenerator.new(); g.seed = 9
		for k in n: mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, g.randf() * TAU).scaled(Vector3.ONE * g.randf_range(0.8, 1.25)), Vector3(g.randf_range(-r, r), 0, g.randf_range(-r, r))))
		herbe.multimesh = mm; m_herbe.set_shader_parameter("rayon", r); herbe.visible = n > 0
	if decor: decor.qualite(q)
	_pos = Vector3(1e9, 0, 0)
## Éclair d'ambiance : toute la vallée s'éclaire depuis sa direction.
func eclairer(d: Vector3, col: Vector3, f := 1.0) -> void: _fd = d.normalized(); flash = flash.max(col * f * Etat.r.flash)
func ambiance(z: String, net := false) -> void:
	am_v = AMB.get(z, AMB["lande"]); if net: am = am_v.duplicate()
var _vcam := Vector3.ZERO
func suivre(cam: Camera3D, dt: float) -> void:
	var th_: Thor = Jeu.i.thor if Jeu.i else null; _vcam = _vcam.lerp(th_.velocity if th_ and th_.etat == Thor.VOL else Vector3.ZERO, 1.0 - exp(-dt * 6.0)); m_pluie.set_shader_parameter("vcam", _vcam)
	temps += dt; var c := cam.global_position
	if c.distance_squared_to(_pos) > 1.5: _pos = c; _maj(c)
	if mt: mt.set_shader_parameter("cam", c)
	if mp: mp.set_shader_parameter("cam", c)
	if herbe: m_herbe.set_shader_parameter("cam", c); herbe.global_position = Vector3.ZERO
	if mer: mer.global_position = Vector3(c.x, eau, c.z); mer.visible = c.distance_to(Vector3(-560, 0, -900)) < 1700.0 or c.y > 60.0
	decor.suivre(cam, dt)
	var k := 1.0 - exp(-dt * 0.5)
	for q in am_v:
		var ch := absf(float(am.pl) - float(am_v.pl)) > 0.1
		if q == "pl": pass
		elif q == "pd" and ch:
			am.pd = maxf(0.0, am.pd - dt * 0.8)
			if am.pd < 0.05: am.pl = am_v.pl
		else: am[q] = lerp(am[q], am_v[q], k)
	_foudroyer(c, dt); flash *= exp(-dt * 7.5); if flash.x < 0.004: flash = Vector3.ZERO
	var l: float = Etat.r.lumi; RenderingServer.global_shader_parameter_set("temps", fmod(temps, 3600.0)); RenderingServer.global_shader_parameter_set("flash_col", flash); RenderingServer.global_shader_parameter_set("flash_dir", _fd); RenderingServer.global_shader_parameter_set("mouille", am.mo); RenderingServer.global_shader_parameter_set("lum", l)
	var v: float = am.ve * (1.0 + tempete); var a := 0.6 + sin(temps * 0.05) * 0.5; RenderingServer.global_shader_parameter_set("vent", Vector4(cos(a), 0, sin(a), v * (0.8 + 0.25 * sin(temps * 0.31) + 0.15 * sin(temps * 0.83))))
	var t: float = 1.0 - tempete * 0.35; var f: Vector3 = am.fog * 0.72 * l * t + flash * 0.05; env.fog_light_color = Color(f.x, f.y, f.z).linear_to_srgb(); env.fog_density = am.fd * 0.7 * (1.0 + tempete * 0.6); env.fog_light_energy = 1.0; var am_: Vector3 = (am.hor * 0.75 + am.zen * 0.3 + Vector3(0.02, 0.022, 0.026)); var mx := maxf(am_.x, maxf(am_.y, am_.z)); am_ /= mx; env.ambient_light_color = Color(am_.x, am_.y, am_.z).linear_to_srgb(); env.ambient_light_energy = am.amb * l * (0.32 + mx) * 1.15
	lune.light_color = Color(am.lune.x, am.lune.y, am.lune.z); lune.light_energy = am.lf * l * t
	ciel.set_shader_parameter("zenith", am.zen); ciel.set_shader_parameter("horizon", am.hor.lerp(am.fog, 0.6) * 0.8); ciel.set_shader_parameter("nuage", am.nua * t); ciel.set_shader_parameter("couvert", minf(1.0, am.co + tempete * 0.15)); ciel.set_shader_parameter("aurore", am.au)
	m_pluie.set_shader_parameter("genre", roundf(am.pl)); m_pluie.set_shader_parameter("dens", clampf(am.pd * (1.0 if am.pl > 0.5 else 1.0) + tempete * 0.4, 0.0, 1.0)); m_pluie.set_shader_parameter("couleur", Vector3(0.42, 0.50, 0.62) if am.pl < 0.5 else (Vector3(0.62, 0.68, 0.78) if am.pl < 1.5 else Vector3(0.55, 0.42, 0.30) if nom != "vide" else Vector3(0.6, 0.3, 0.75)))
	if m_brume: m_brume.set_shader_parameter("dens", am.br * 0.75); m_brume.set_shader_parameter("couleur", am.fog * 1.35)
	if mm_eau: mm_eau.set_shader_parameter("ciel_h", am.hor * 0.9 * l); mm_eau.set_shader_parameter("ciel_z", am.nua * 0.7 * l); mm_eau.set_shader_parameter("houle", 0.8 + tempete)
func _foudroyer(c: Vector3, dt: float) -> void:
	var o: float = am.get("or", 0.0) * orage + tempete * 2.0; if o < 0.05: return
	_pe -= dt * o
	if _pe < 0.0: _pe = randf_range(5.0, 15.0); var a := randf() * TAU; var d := randf_range(260.0, 900.0); eclair_loin(c + Vector3(cos(a) * d, 0, sin(a) * d), 1.0)
func eclair_loin(p: Vector3, f: float) -> void:
	var c := get_viewport().get_camera_3d().global_position; p.y = maxf(h(p.x, p.z), eau); if p.y < -900.0: p.y = c.y - 60.0
	var o := p + Vector3(randf_range(-60, 60), 330, randf_range(-60, 60)); var d := (o - c); d.y = absf(d.y) * 0.5 + 60.0; eclairer(d, Vector3(0.62, 0.76, 1.0), f * clampf(420.0 / maxf(d.length(), 60.0), 0.35, 1.6)); if Fx.i: Fx.i.eclair(o, p, Color(0.55, 0.75, 1.0), 1.5, 0.4, 4)
	tonnerre.emit(p, f)
## Carte dessinée d'après le relief : ombrage, eau, courbes.
func vignette(n: int) -> ImageTexture:
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8); var L := N * cell; var o := cell * 2.0
	for y in n: for x in n:
		var p := (x + 0.5) / n * L - demi; var q := (y + 0.5) / n * L - demi; var a := h(p, q); if a < -900.0: im.set_pixel(x, y, Color(0.02, 0.01, 0.04, 0.55)); continue
		var b := h(p + L / n, q); var d := h(p, q + L / n); var s := clampf(0.55 + ((a - b) + (a - d)) / (L / n) * 0.55, 0.12, 1.0); var c := Color(0.20, 0.24, 0.30).lerp(Color(0.72, 0.76, 0.82), clampf((a - 40.0) / 330.0, 0.0, 1.0)) * s * 1.25; if a < eau: c = Color(0.03, 0.10, 0.16).lerp(Color(0.01, 0.03, 0.06), clampf((eau - a) / 25.0, 0, 1))
		elif absf(fposmod(a, 40.0) - 20.0) > 18.6: c = c.darkened(0.28)
		c.a = clampf(minf(minf(x, n - x), minf(y, n - y)) / (n * 0.06), 0.0, 1.0); im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)
