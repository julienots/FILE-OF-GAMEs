class_name Monde extends Node3D
## L'île : relief, ville, régions, mer, ciel, circulation du soleil.
const N := 513
const PAS := 4.0
const DEMI := 1024.0
const REGIONS := {
	"puits": {"nom": "Puits 9", "pos": Vector2(-520, -560), "r": 105.0, "relais": Vector2(-545, -590)},
	"port": {"nom": "Port-Acier", "pos": Vector2(690, 90), "r": 135.0, "relais": Vector2(672, 20)},
	"usine": {"nom": "Les Forges", "pos": Vector2(-60, 660), "r": 140.0, "relais": Vector2(-20, 650)},
	"desert": {"nom": "Base du Sel", "pos": Vector2(-660, 380), "r": 110.0, "relais": Vector2(-690, 350)},
	"ville": {"nom": "Concorde", "pos": Vector2(0, 0), "r": 370.0, "relais": Vector2(0, 0)}}
const TOUR := Vector2(40, -120)
var rel := PackedFloat32Array()
var tex_relief: ImageTexture
var soleil: DirectionalLight3D
var env: Environment
var ciel: ShaderMaterial
var dome: MeshInstance3D
var herbe: MultiMeshInstance3D
var brins: MultiMeshInstance3D
var gazon: MultiMeshInstance3D
var vie: Vie
var heure := 9.5
var fige := false
var orage := 0.0
var batiments := []        # {pos, mm, i, xf, l, p, h, corps, pv, chute}
const DETAIL := 85.0
var _bforme := {}
var _bmesh := {}
var _maj := 0.0
var eau: MeshInstance3D
var _campagne: Campagne

func _ready() -> void:
	var f := FileAccess.open("res://data/relief.bin", FileAccess.READ); var brut := f.get_buffer(N * N * 4); rel = brut.to_float32_array()
	tex_relief = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, brut))
	_ciel(); _terrain(); _mer(); _ville(); _regions(); _campagne = Campagne.new(); add_child(_campagne); _campagne.peupler(self); _nature(); regler(0.0, true)

func h(x: float, z: float) -> float:
	var u := clampf((x + DEMI) / PAS, 0, N - 1.001); var v := clampf((z + DEMI) / PAS, 0, N - 1.001); var i := int(u); var j := int(v); var a := u - i; var b := v - j; var k := j * N + i
	return lerpf(lerpf(rel[k], rel[k + 1], a), lerpf(rel[k + N], rel[k + N + 1], a), b)
func sol(p: Vector3) -> Vector3: return Vector3(p.x, h(p.x, p.z), p.z)
func normale(x: float, z: float) -> Vector3: return Vector3(h(x - 2, z) - h(x + 2, z), 4.0, h(x, z - 2) - h(x, z + 2)).normalized()
func region_de(p: Vector3) -> String:
	for k in REGIONS: if Vector2(p.x, p.z).distance_to(REGIONS[k]["pos"]) < REGIONS[k]["r"]: return k
	return ""

func _ciel() -> void:
	env = Environment.new(); var s := Sky.new(); ciel = ShaderMaterial.new(); ciel.shader = load("res://shaders/ciel.gdshader"); _photos(ciel); s.sky_material = ciel; s.radiance_size = Sky.RADIANCE_SIZE_64; s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_COLOR; env.sky = s; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; exterieur()
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.12; env.tonemap_white = 6.0; env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_sky_affect = 0.0
	env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_bloom = 0.03; env.glow_hdr_threshold = 1.15; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE; env.adjustment_enabled = true; env.adjustment_contrast = 1.07; env.adjustment_saturation = 1.22
	# Étalonnage : ombres bleu-vert, lumières chaudes, noirs profonds
	var gr := Gradient.new(); gr.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 0.8, 1.0]); gr.colors = PackedColorArray([Color(0.004, 0.012, 0.020), Color(0.174, 0.198, 0.212), Color(0.505, 0.502, 0.492), Color(0.830, 0.802, 0.770), Color(1.0, 0.985, 0.955)]); var gt := GradientTexture1D.new(); gt.gradient = gr; env.adjustment_color_correction = gt
	var w := WorldEnvironment.new(); w.environment = env; add_child(w); vie = Vie.new(); add_child(vie)
	dome = MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 2100; sp.height = 4200; sp.radial_segments = 48; sp.rings = 24; dome.mesh = sp; var md := ShaderMaterial.new(); md.shader = load("res://shaders/dome.gdshader"); md.render_priority = -100; _photos(md); md.set_shader_parameter("nuages", load("res://tex/clouds.png")); dome.material_override = md; dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; dome.custom_aabb = AABB(Vector3.ONE * -9000, Vector3.ONE * 18000); add_child(dome)
	soleil = DirectionalLight3D.new(); soleil.shadow_enabled = true; soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; soleil.directional_shadow_max_distance = 130.0; soleil.directional_shadow_split_1 = 0.22; soleil.shadow_bias = 0.04; soleil.shadow_normal_bias = 1.4; soleil.directional_shadow_blend_splits = false; add_child(soleil)
func _photos(m: ShaderMaterial) -> void: for k in ["jour", "soir", "voile"]: m.set_shader_parameter("photo_" + k, load("res://tex/ciel_%s.webp" % k))
## Lumière du ciel (dehors) ou lumière plate d'une pièce fermée (dedans).
func exterieur() -> void:
	env.background_mode = Environment.BG_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_sky_contribution = 1.0; env.fog_enabled = true; if dome: dome.visible = true
	if soleil: soleil.visible = true; regler(0, true)
func interieur(c: Color, e: float, fond := Color(0.004, 0.004, 0.006)) -> void: env.background_mode = Environment.BG_COLOR; env.background_color = fond; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = c; env.ambient_light_energy = e; env.fog_enabled = false; dome.visible = false; soleil.visible = false

func regler(dt: float, force := false) -> void:
	if not fige: heure = fposmod(heure + dt * 24.0 / 1100.0, 24.0)
	var a := (heure - 6.0) / 12.0 * PI; var d := Vector3(cos(a) * 0.75, sin(a), 0.42).normalized(); RenderingServer.global_shader_parameter_set("soleil", d)
	_maj -= dt
	if _maj > 0 and not force: return
	_maj = 0.5; var y := d.y; var jr := smoothstep(0.12, 0.38, y); var so := smoothstep(-0.16, -0.02, y) * (1.0 - smoothstep(0.08, 0.24, y)); if d.x > 0: so *= 0.5
	var vo := clampf(1.0 - jr - so, 0, 1) * smoothstep(-0.17, 0.02, y); var nu := 1.0 - minf(1.0, jr + so + vo); var cl := 1.0 - 0.72 * orage
	var ho := (Color(0.66, 0.78, 0.87) * jr + Color(0.98, 0.60, 0.40) * so * 0.9 + Color(0.60, 0.62, 0.62) * vo + Color(0.058, 0.080, 0.140) * nu); ho = ho.lerp(Color(0.20, 0.22, 0.25) * (1.0 - nu * 0.8), orage * 0.9); ho.a = 1
	RenderingServer.global_shader_parameter_set("ciel_mix", Vector4(jr, so, vo, orage)); RenderingServer.global_shader_parameter_set("ciel_ho", ho.linear_to_srgb())
	var l := d if y > 0.03 else Vector3(-0.45, 0.62, -0.45).normalized(); soleil.look_at_from_position(l * 10, Vector3.ZERO, Vector3.UP)
	soleil.light_color = Color(1.0, 0.955, 0.88).lerp(Color(1.0, 0.58, 0.30), 1.0 - smoothstep(0.05, 0.42, y)) if y > 0.03 else Color(0.62, 0.74, 1.0); soleil.light_energy = (2.05 * smoothstep(0.03, 0.34, y) + 0.30 if y > 0.03 else 0.60) * (1.0 - 0.72 * orage)
	env.ambient_light_energy = (1.62 * jr + 1.15 * so + 1.1 * vo + 2.5 * nu) * lerpf(1.0, 0.85, orage); env.fog_light_color = ho.linear_to_srgb(); env.fog_density = 0.00042 * jr + 0.0010 * so + 0.0010 * vo + 0.0010 * nu + orage * 0.0016; env.fog_light_energy = 0.92; env.fog_sun_scatter = 0.12 * (1.0 - nu)
	RenderingServer.global_shader_parameter_set("nuit", 1.0 - smoothstep(-0.02, 0.2, y) * (1.0 - orage * 0.4)); RenderingServer.global_shader_parameter_set("teinte_ciel", (ho * cl * (1.0 if soleil.visible else 0.08)).linear_to_srgb())

func _grille(q: int, t: float, jupe: float) -> ArrayMesh:
	var v := PackedVector3Array(); var ix := PackedInt32Array(); var k := q + 3
	for j in k:
		for i in k:
			var b := i == 0 or j == 0 or i == k - 1 or j == k - 1
			v.append(Vector3(clampi(i - 1, 0, q) * t / q, -jupe if b else 0.0, clampi(j - 1, 0, q) * t / q))
	for j in k - 1:
		for i in k - 1: var a := j * k + i; ix.append_array([a, a + 1, a + k + 1, a, a + k + 1, a + k])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return m
func _matiere(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % n); m.set_shader_parameter("matieres", load("res://tex/matieres.webp")); m.set_shader_parameter("reliefs", load("res://tex/reliefs.webp")); m.set_shader_parameter("bruit", load("res://tex/clouds.png")); return m
func _terrain() -> void:
	var mat := _matiere("terrain"); mat.set_shader_parameter("relief", tex_relief); mat.set_shader_parameter("biomes", load("res://tex/biomes.png")); Arbres.champs(mat)
	var fin := _grille(32, 128.0, 3.0); var loin := _grille(8, 128.0, 9.0)
	for j in 16:
		for i in 16:
			var o := Vector3(i * 128.0 - DEMI, 0, j * 128.0 - DEMI); var lo := 1e9; var hi := -1e9
			for b in range(0, 33, 4): for a in range(0, 33, 4): var y := rel[(j * 32 + b) * N + i * 32 + a]; lo = minf(lo, y); hi = maxf(hi, y)
			if hi < -20: continue
			for k in 2:
				var m := MeshInstance3D.new(); m.mesh = fin if k == 0 else loin; m.material_override = mat; m.position = o; m.custom_aabb = AABB(Vector3(0, lo - 10, 0), Vector3(128, hi - lo + 16, 128)); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if k == 0: m.visibility_range_end = 330.0
				else: m.visibility_range_begin = 330.0
				add_child(m)
	var s := StaticBody3D.new(); var c := CollisionShape3D.new(); var hm := HeightMapShape3D.new(); hm.map_width = N; hm.map_depth = N; hm.map_data = rel; c.shape = hm; s.scale = Vector3.ONE; c.scale = Vector3(PAS, 1, PAS)
	# Jolt n'aime pas l'échelle non uniforme sur une carte de hauteurs : elle est portée par la forme seule.
	s.add_child(c); s.collision_layer = 1; add_child(s)
func _mer() -> void:
	eau = MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(5200, 5200); p.subdivide_depth = 90; p.subdivide_width = 90; eau.mesh = p; var m := ShaderMaterial.new(); m.shader = load("res://shaders/eau.gdshader"); var demi := Image.create_from_data(N, N, false, Image.FORMAT_RF, rel.to_byte_array()); demi.convert(Image.FORMAT_RH); m.set_shader_parameter("relief", ImageTexture.create_from_image(demi)); m.set_shader_parameter("bruit", load("res://tex/clouds.png")); eau.material_override = m; eau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(eau)

func _bat(g: int, x: float, z: float, rot: float, sy := 1.0, style := -1) -> void:
	if not _bmesh.has(g): var fa: ArrayMesh = load("res://models/bat/f%d.res" % g); var di: Array = fa.get_meta("dim"); _bmesh[g] = [fa, di[0], di[1], di[2], di[3], load("res://models/bat/d%d.res" % g)]
	var b: Array = _bmesh[g]; var r := RandomNumberGenerator.new(); r.seed = int(x * 31 + z * 77) + 5; var st: int = style if style >= 0 else b[4]; sy = snappedf(clampf(sy, 0.88, 1.12), 0.12)
	batiments.append({"g": g, "pos": Vector3(x, h(x, z) - 0.3, z), "rot": rot, "sy": sy, "cd": Color(st / 5.0, r.randf(), 0, 0), "l": b[1], "p": b[2], "h": b[3] * sy, "pv": 220.0 + b[3] * sy * 9.0, "chute": -1.0})
## Volume solide d'un immeuble : sa vraie silhouette, retraits et toitures compris.
func _corps(b: Dictionary) -> void:
	var k := "%d_%.2f" % [b["g"], b["sy"]]
	if not _bforme.has(k): var f2: PackedVector3Array = _bmesh[b["g"]][0].get_faces(); var u := PackedVector3Array(); u.resize(f2.size()); _remplir(f2, u, b["sy"]); var cs := ConcavePolygonShape3D.new(); cs.backface_collision = true; cs.set_faces(u); _bforme[k] = cs
	var s := StaticBody3D.new(); var c := CollisionShape3D.new(); c.shape = _bforme[k]; s.add_child(c); s.position = b["pos"]; s.rotation.y = b["rot"]; s.collision_layer = 1; add_child(s); s.set_meta("bat", b); b["corps"] = s
	# Lucarnes, corniches et balcons : solides pour le vol et la caméra seulement (couche 32), jamais pour la marche.
	if not _bforme.has("d" + k): var fd: PackedVector3Array = (_bmesh[b["g"]][5] as Mesh).get_faces(); var ud := PackedVector3Array(); ud.resize(fd.size()); _remplir(fd, ud, b["sy"]); var cd := ConcavePolygonShape3D.new(); cd.backface_collision = true; cd.set_faces(ud); _bforme["d" + k] = cd if ud.size() > 0 else null
	if _bforme["d" + k]: var sd := StaticBody3D.new(); var fo := CollisionShape3D.new(); fo.shape = _bforme["d" + k]; sd.add_child(fo); sd.collision_layer = 32; sd.collision_mask = 0; s.add_child(sd)
func _remplir(a: PackedVector3Array, u: PackedVector3Array, sy: float) -> void:
	for i in a.size(): u[i] = Vector3(a[i].x, a[i].y * sy, a[i].z)
func poser(b: Dictionary, x: Transform3D) -> void: b["mm"].set_instance_transform(b["i"], x); if b["det"]: b["det"].transform = x
func noircir(b: Dictionary) -> void: b["mm"].set_instance_custom_data(b["i"], b["cd"]); if b["det"]: b["det"].multimesh.set_instance_custom_data(0, b["cd"])
func _ville() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 42; var lamp := []; var arb := []
	_bat(13, TOUR.x, TOUR.y, 0.0)
	for j in range(-5, 5):
		for i in range(-5, 5):
			var c := Vector2((i + 0.5) * 80, (j + 0.5) * 80); var d := c.length()
			if d > 325 or (i in [-1, 0] and j in [-1, 0]) or c == TOUR: continue
			if (i * 7 + j * 13) % 11 == 0 and d > 100:
				for k in 16: arb.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.75, 1.15)), sol(Vector3(c.x + r.randf_range(-26, 26), 0, c.y + r.randf_range(-26, 26)))), 3 + r.randi() % 2, _vert(r)])
				_bat(11, c.x, c.y, 0.0) if r.randf() < 0.3 else null; continue
			if d < 175:
				var g: int = [0, 1, 3, 12, 10, 9, 2, 17][(i * 3 + j * 5 + 40) % 8]
				_bat(g, c.x - 15, c.y - 14, PI / 2 * (r.randi() % 4), r.randf_range(0.85, 1.15))
				_bat([8, 2, 14, 5, 17][r.randi() % 5], c.x + 16, c.y - 15, PI / 2 * (r.randi() % 4), r.randf_range(0.8, 1.1)); _bat([4, 5, 6, 15, 14][r.randi() % 5], c.x - 15, c.y + 16, PI / 2 * (r.randi() % 4)); _bat([8, 0, 2, 6, 15][r.randi() % 5], c.x + 16, c.y + 16, PI / 2 * (r.randi() % 4), r.randf_range(0.6, 1.0))
			elif (i == -3 and j == 0) or (i == 2 and j == -3): _bat(16, c.x, c.y, PI / 2 * (r.randi() % 4))
			elif r.randf() < 0.14:
				_bat(7, c.x, c.y, PI / 2 * (r.randi() % 4), r.randf_range(0.6, 1.0)); _bat(11, c.x + 0.0, c.y + 0.0, 0.0, 0.7) if false else null
			else:
				for q in [Vector2(-15.5, -15.5), Vector2(15.5, -15.5), Vector2(-15.5, 15.5), Vector2(15.5, 15.5)]:
					if r.randf() < 0.93: _bat([5, 6, 15, 14, 4, 8 if d < 260 else 5, 6, 14][r.randi() % 8], c.x + q.x, c.y + q.y, PI / 2 * (r.randi() % 4), r.randf_range(0.85, 1.1))
	for i in range(-4, 5):
		for j in range(-9, 10):
			for s in [-1, 1]:
				for v in [Vector2(i * 80 + s * 8.2, j * 36 + 18), Vector2(j * 36 + 18, i * 80 + s * 8.2)]:
					if v.length() > 335 or v.length() < 82: continue
					var q := Vector2(absf(fposmod(v.x + 40, 80) - 40), absf(fposmod(v.y + 40, 80) - 40))
					if maxf(q.x, q.y) < 13 or minf(q.x, q.y) < 7.5: continue
					var vert: bool = q.x < q.y; lamp.append(Transform3D(Basis(Vector3.UP, (-PI / 2 if v.x > i * 80 else PI / 2) * -1.0 if vert else (0.0 if v.y > i * 80 else PI)), sol(Vector3(v.x, 0, v.y))))
	for k in 24: var a := TAU * k / 24; arb.append([Transform3D(Basis(Vector3.UP, a * 7).scaled(Vector3.ONE * 0.72), sol(Vector3(cos(a) * 66, 0, sin(a) * 66))), 3 + k % 2, _vert(r)])
	_mobilier(r, arb)
	var fl := Objets.foule("lampadaire", lamp, [], 260.0, true); add_child(fl); for k in lamp.size(): _metal("lampadaire", lamp[k], [], fl.multimesh, k)
	Arbres.planter(self, arb)
	# Un MultiMesh par genre et par quartier
	var par := {}; var fm := _matiere("facade"); _photos(fm); var dt := _matiere("detail"); _photos(dt); fm.set_shader_parameter("enseignes", load("res://tex/enseignes.png"))
	for b in batiments: var k := "%d_%d_%d" % [b["g"], floor(b["pos"].x / 175.0), floor(b["pos"].z / 175.0)]; par.get_or_add(k, []).append(b)
	for k in par:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true; mm.mesh = _bmesh[par[k][0]["g"]][0]; mm.instance_count = par[k].size(); var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = fm; add_child(o)
		for i in par[k].size():
			var b: Dictionary = par[k][i]; b["mm"] = mm; b["i"] = i; b["xf"] = Transform3D(Basis(Vector3.UP, b["rot"]) * Basis.from_scale(Vector3(1, b["sy"], 1)), b["pos"]); mm.set_instance_transform(i, b["xf"]); mm.set_instance_custom_data(i, b["cd"]); mm.set_instance_color(i, Color.WHITE)
			_corps(b); var de: Mesh = _bmesh[b["g"]][5]; b["det"] = null
			if de.get_surface_count() > 0: var dm := MultiMesh.new(); dm.transform_format = MultiMesh.TRANSFORM_3D; dm.use_custom_data = true; dm.use_colors = true; dm.mesh = de; dm.instance_count = 1; dm.set_instance_transform(0, Transform3D.IDENTITY); dm.set_instance_custom_data(0, b["cd"]); dm.set_instance_color(0, Color.WHITE); var dn := MultiMeshInstance3D.new(); dn.multimesh = dm; dn.material_override = dt; dn.transform = b["xf"]; dn.visibility_range_end = DETAIL + b["l"]; dn.visibility_range_end_margin = 4.0; dn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; dn.add_to_group("ornements"); add_child(dn); b["det"] = dn
func _vert(r: RandomNumberGenerator) -> Color: return Color(0.5, 0.5, 0.5).lerp(Color(0.66, 0.55, 0.36), r.randf() * 0.5) * r.randf_range(0.85, 1.2)
## Rue vivante : voitures garées, feux, bancs, corbeilles, bornes, kiosques, alignements d'arbres ; tout métal se prend.
func _mobilier(r: RandomNumberGenerator, arb: Array) -> void:
	var lots := {"banc": [], "poubelle": [], "borne": [], "feu_rouge": [], "kiosque": []}; var pe := [Color(0.42, 0.44, 0.47), Color(0.07, 0.075, 0.085), Color(0.62, 0.62, 0.60), Color(0.30, 0.045, 0.04), Color(0.05, 0.10, 0.20), Color(0.12, 0.16, 0.13), Color(0.36, 0.30, 0.22), Color(0.20, 0.21, 0.23)]
	for i in range(-4, 5):
		for vert in [true, false]:
			for s: int in [-1, 1]:
				var u := -330.0
				while u < 330:
					u += 3.3; var f := absf(fposmod(u + 40, 80) - 40); var v := Vector2(i * 80 + s * 5.9, u) if vert else Vector2(u, i * 80 + s * 5.9); if v.length() > 335 or v.length() < 84 or f < 12: continue
					var q := posmod(int(roundf(u / 3.3)), 1000); var rot := (0.0 if s > 0 else PI) if vert else (PI / 2 if s > 0 else -PI / 2); var o := Vector2(s, 0) if vert else Vector2(0, s)
					if q % 2 == 0 and r.randf() < 0.25 and v.distance_to(TOUR) > 30: engin_fixe("voiture" if r.randf() < 0.93 else "camion", v.x, v.y, rot + r.randf_range(-0.03, 0.03), 1.0, pe[r.randi() % pe.size()], 125)
					var t := v + o * 3.7; if absf(fposmod(u, 36) - 18) < 3.0: continue # lampadaire
					if q % 4 == 0 and r.randf() < 0.55: arb.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(0.52, 0.66, 0.52) * r.randf_range(0.85, 1.1)), sol(Vector3(t.x, 0, t.y))), 3 + r.randi() % 2, _vert(r)]); continue
					var k := r.randf(); var n := "banc" if k < 0.05 else ("poubelle" if k < 0.10 else ("borne" if k < 0.125 else ("kiosque" if k < 0.135 else ""))); if n != "": var w := v + o * (3.2 if n != "kiosque" else 4.6); lots[n].append(Transform3D(Basis(Vector3.UP, rot - PI / 2), sol(Vector3(w.x, 0, w.y))))
		for j in range(-4, 5):
			var c := Vector2(i, j) * 80; if c.length() < 84 or c.length() > 335: continue
			lots["feu_rouge"].append(Transform3D(Basis(Vector3.UP, PI / 2), sol(Vector3(c.x + 8.0, 0, c.y + 8.0)))); lots["feu_rouge"].append(Transform3D(Basis(Vector3.UP, -PI / 2), sol(Vector3(c.x - 8.0, 0, c.y - 8.0))))
	for n in lots: var fl := Objets.foule(n, lots[n], [], 150.0, true); add_child(fl); for k in lots[n].size(): var t: Vector3 = Engin.T[n]["b"]; var x: Transform3D = lots[n][k]; _metal(n, x, [bloc(x.origin + Vector3(0, t.y / 2, 0), t if n != "feu_rouge" else Vector3(0.3, 5.4, 0.3), x.basis.get_euler().y)], fl.multimesh, k)
func bloc(c: Vector3, t: Vector3, rot := 0.0) -> StaticBody3D:
	var s := StaticBody3D.new(); var f := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = t; f.shape = x; s.add_child(f); s.position = c; s.rotation.y = rot; s.collision_layer = 1; add_child(s); return s

## Dégâts d'un immeuble ; s'écroule à zéro. Renvoie vrai s'il tombe.
func frapper(b: Dictionary, deg: float) -> bool:
	if b["chute"] >= 0: return false
	b["pv"] -= deg; var cd: Color = b["cd"]; cd.b = clampf(1.0 - b["pv"] / (220.0 + b["h"] * 9.0), 0, 1); b["cd"] = cd; noircir(b)
	if b["pv"] <= 0: b["chute"] = 0.0; b["corps"].queue_free(); return true
	return false
func restaurer(sans_tour: bool) -> void:
	for m in metaux: m.revenir()
	for b in batiments:
		if b["chute"] >= 0 or b["pv"] < 220.0 + b["h"] * 9.0:
			if b["chute"] >= 0: _corps(b)
			b["chute"] = -1.0; b["pv"] = 220.0 + b["h"] * 9.0; b["cd"].b = 0.0; noircir(b); poser(b, b["xf"])
		if sans_tour and b["g"] == 13: b["chute"] = 99.0; b["corps"].queue_free(); poser(b, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -80, 0)))
## Le ciel et l'herbe suivent la caméra, en jeu comme pendant les films.
func suivre() -> void:
	var c := get_viewport().get_camera_3d()
	if c:
		vie.suivre(c.global_position, self)
		var o := c.global_position; var av := -c.global_basis.z; var pl := Vector3(av.x, 0, av.z).normalized(); dome.global_position = Vector3(o.x, 0, o.z); var y := o.y - h(o.x, o.z); herbe.material_override.set_shader_parameter("centre", o + pl * 24.0); herbe.material_override.set_shader_parameter("oeil", o); var pre := _pre(o); herbe.visible = y < 45 and o.y > -50 and pre; gazon.material_override.set_shader_parameter("haute", 1.0 - smoothstep(6.0, 22.0, y)); gazon.visible = herbe.visible and y < 22; gazon.material_override.set_shader_parameter("centre", o + pl * 29.0); gazon.material_override.set_shader_parameter("oeil", o); brins.visible = y < 12 and herbe.visible; if not brins.visible: return
		var mb: ShaderMaterial = brins.material_override; mb.set_shader_parameter("centre", o + pl * 7.2); mb.set_shader_parameter("oeil", o); if Jeu.moi and Jeu.moi.joueur: mb.set_shader_parameter("pas", Jeu.moi.joueur.global_position)
## Y a-t-il de l'herbe autour ? (campagne, ou square à moins de 40 m)
func _pre(o: Vector3) -> bool:
	if Vector2(o.x, o.z).length() > 372 or Vector2(o.x, o.z).length() < 78: return true
	for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: var i := int(floor((o.x + q.x * 34) / 80)); var j := int(floor((o.z + q.y * 34) / 80)); var d := Vector2((i + 0.5) * 80, (j + 0.5) * 80).length(); if (i * 7 + j * 13) % 11 == 0 and d > 100 and d <= 325: return true
	return false
func _process(dt: float) -> void:
	regler(dt); _repousse(); suivre()
	for b in batiments:
		if b["chute"] >= 0 and b["chute"] < 6.0:
			b["chute"] += dt; var t: float = b["chute"]; var k := minf(1.0, t * t / 14.0); var x: Transform3D = b["xf"]; x.basis = Basis(Vector3(1, 0, 0.4).normalized(), k * 0.3) * x.basis; x.origin += Vector3(sin(t * 31) * 0.25, -(b["h"] + 2) * k, cos(t * 27) * 0.25)
			if t >= 6.0: x = x.scaled_local(Vector3.ONE * 0.001)
			poser(b, x)

func _metal(g: String, x: Transform3D, corps: Array, mm: MultiMesh = null, i := -1, noeud: Node3D = null, col := Color(0.5, 0.5, 0.5), k := 1.0) -> Metal:
	var m := Metal.creer(g, x, corps, col, k); m.mm = mm; m.i = i; m.noeud = noeud; metaux.append(m); return m
## Machine posée dans le décor, solide et arrachable.
func engin_fixe(g: String, x: float, z: float, rot := 0.0, k := 1.0, col := Color.WHITE, loin := 700.0, dy := 0.0) -> Metal:
	var o := pose(g, x, z, rot, k, dy, col, loin); var t: Vector3 = Engin.T[g]["b"] * k; return _metal(g, o.transform, [bloc(o.position + Vector3(0, t.y / 2 - (5.0 * k if g == "navire" else 0.0), 0), t, rot)], null, -1, o, col, k)
## Le décor arraché réapparaît loin des yeux.
func _repousse() -> void:
	if metaux.is_empty() or Jeu.moi == null or Jeu.moi.joueur == null: return
	for q in 12: _mr = (_mr + 1) % metaux.size(); var m := metaux[_mr]; if m.pris and m.xf.origin.distance_to(Jeu.moi.joueur.global_position) > 330: m.revenir()
func pose(n: String, x: float, z: float, rot := 0.0, k := 1.0, dy := 0.0, col := Color(0.5, 0.5, 0.5), loin := 700.0) -> MeshInstance3D:
	var o := Objets.noeud(n, col, loin); o.position = Vector3(x, h(x, z) + dy, z); o.rotation.y = rot; o.scale = Vector3.ONE * k; add_child(o); return o
func _regions() -> void:
	# Port
	for i in 3: var o := pose("grue", 748, 20 + i * 60, PI / 2, 1.0, 0, Color.WHITE, 1400); _metal("grue", o.transform, [bloc(Vector3(748, 20, 20 + i * 60), Vector3(3, 40, 3))], null, -1, o, Color.WHITE)
	for q in [[800, 95, 0.0], [960, -210, 1.9]]: var na := pose("navire", q[0], q[1], q[2], 1.0, 0, Color.WHITE, 2000); na.position.y = 0; _metal("navire", na.transform, [bloc(Vector3(q[0], 4, q[1]), Vector3(22, 16, 118), q[2])], null, -1, na, Color.WHITE)
	var r := RandomNumberGenerator.new(); r.seed = 3; var ct := []; var cc := []
	for i in 7:
		for j in 6:
			var n := r.randi_range(0, 3)
			for k in n: ct.append(Transform3D(Basis(Vector3.UP, r.randf_range(-0.03, 0.03)), Vector3(618 + i * 9.5 + (6 if i > 2 else 0), h(630, 100) + k * 2.62, 118 + j * 9))); cc.append([Color(0.62, 0.16, 0.10), Color(0.10, 0.26, 0.42), Color(0.75, 0.52, 0.12), Color(0.22, 0.36, 0.20), Color(0.6, 0.6, 0.6)][r.randi() % 5])
	var fc := Objets.foule("container", ct, cc, 900.0); add_child(fc); for k in ct.size(): _metal("container", ct[k], [bloc(ct[k].origin + Vector3(0, 1.3, 0), Vector3(2.4, 2.6, 6))], fc.multimesh, k, null, cc[k])
	engin_fixe("halle", 622, 20, PI / 2)
	# Forges
	for q in [[-120, 640, 0.0], [-120, 700, 0.0], [10, 720, PI / 2], [-112, 552, PI / 2]]: engin_fixe("halle", q[0], q[1], q[2], 1.0, Color.WHITE, 1200)
	for q in [[-165, 650], [-165, 690], [-90, 745], [-142, 566]]: engin_fixe("cheminee", q[0], q[1], 0.0, 1.0, Color.WHITE, 2000)
	for q in [[40, 620], [58, 634], [40, 648], [-24, 752], [-4, 762]]: engin_fixe("cuve", q[0], q[1], r.randf() * 6, 1.0, Color.WHITE, 1200)
	for i in 3: engin_fixe("silo", -118 + i * 6.6, 768, i * 2.0, 1.0, Color.WHITE, 900)
	for i in 6: engin_fixe("loco" if i == 0 else "wagon", 84, 600 + i * 10.4, 0.0, 1.0, Color.WHITE, 900)
	for q in [[-60, 655, 0.3], [-52, 668, 1.4], [20, 690, 2.0], [66, 700, 0.1]]: engin_fixe("camion", q[0], q[1], q[2], 1.0, Color(0.6, 0.5, 0.2), 320)
	# Base du Sel
	for q in [[-630, 340, 0.4], [-640, 420, 1.2]]: engin_fixe("halle", q[0], q[1], q[2], 0.7)
	for q in [[-700, 400], [-712, 392]]: engin_fixe("cuve", q[0], q[1], 1.0, 0.7)
	# Puits 9 : baraquements et chevalement
	for i in 3: for j in 2: var x := -500.0 + i * 14; var z := -590.0 + j * 26; pose("baraque", x, z); bloc(Vector3(x, h(x, z) + 2.2, z), Vector3(6, 4.4, 16))
	engin_fixe("cheminee", -560, -530, 0.0, 0.5)
	_cloture(Vector2(-520, -560), 68, 58, 3, 1.35); _cloture(Vector2(-660, 380), 82, 74, 0, 2.6)
	# Morne, le village en ruine
	for q in VILLAGE: pose("maison", q[0], q[1], q[2]); bloc(Vector3(q[0], h(q[0], q[1]) + 3, q[1]), Vector3(6.4, 6, 8.4), q[2])
## Clôture barbelée ouverte d'un côté (cote : 0 est, 1 sud, 2 ouest, 3 nord).
func _cloture(c: Vector2, a: float, b: float, cote: int, ang: float) -> void:
	var po := []; var fil := SurfaceTool.new(); fil.begin(Mesh.PRIMITIVE_LINES); var coins := [Vector2(-a, -b), Vector2(a, -b), Vector2(a, b), Vector2(-a, b)]; var pm := CylinderMesh.new(); pm.top_radius = 0.06; pm.bottom_radius = 0.09; pm.height = 3.6; pm.radial_segments = 6
	for k in 4:
		var p: Vector2 = coins[k]; var q: Vector2 = coins[(k + 1) % 4]; var n := int(p.distance_to(q) / 5.0); var av := Vector3.INF
		for i in n + 1:
			var t := float(i) / n; var v := c + p.lerp(q, t).rotated(0.0)
			if absf(biome_route(v.x, v.y)) < 7.0: portails.append([k, v, p.angle_to_point(q)]); av = Vector3.INF; continue
			var o := Vector3(v.x, h(v.x, v.y), v.y); po.append(Transform3D(Basis(), o + Vector3(0, 1.7, 0)))
			if av != Vector3.INF:
				var mur := bloc((av + o) / 2 + Vector3(0, 2.6, 0), Vector3(av.distance_to(o) + 0.2, 6, 0.3), -Vector2(av.x, av.z).angle_to_point(Vector2(o.x, o.z))); mur.collision_layer = 16
				for y in [0.5, 1.1, 1.7, 2.3, 2.9, 3.4]: fil.add_vertex(av + Vector3(0, y, 0)); fil.add_vertex(o + Vector3(0, y - 0.0, 0))
				for e in 4: var w := (float(e) + 0.5) / 4.0; var m := av.lerp(o, w); fil.add_vertex(m + Vector3(-0.1, 3.3, 0)); fil.add_vertex(m + Vector3(0.1, 3.6, 0.1))
			av = o
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = pm; mm.instance_count = po.size()
	for i in po.size(): mm.set_instance_transform(i, po[i])
	var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.10, 0.10, 0.11); mt.metallic = 0.6; mt.roughness = 0.6
	var x := MultiMeshInstance3D.new(); x.multimesh = mm; x.material_override = mt; x.visibility_range_end = 300; add_child(x)
	var l := MeshInstance3D.new(); l.mesh = fil.commit(); l.material_override = mt; l.visibility_range_end = 220; l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(l)
var portails := []
var metaux: Array[Metal] = []      # tout ce qu'Iskar peut arracher au décor
var _mr := 0
var _bio: Image
## Distance à la route la plus proche (m), 32 au-delà.
func biome_route(x: float, z: float) -> float:
	if _bio == null: _bio = (load("res://tex/biomes.png") as Texture2D).get_image(); if _bio.is_compressed(): _bio.decompress()
	return _bio.get_pixel(clampi(int((x + DEMI) / PAS), 0, 512), clampi(int((z + DEMI) / PAS), 0, 512)).a * 32.0
const VILLAGE := [[-262, -780, 0.2], [-262, -764, -0.1], [-262, -746, 0.05], [-240, -782, PI], [-239, -765, PI + 0.15], [-240, -748, PI - 0.1], [-276, -772, 1.6], [-226, -774, 1.5]]
func _nature() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 9; var l := []; var img: Image = (load("res://tex/biomes.png") as Texture2D).get_image()
	if img.is_compressed(): img.decompress()
	var n := 0; var essais := 0
	while n < 2600 and essais < 14000:
		essais += 1; var x := r.randf_range(-960, 960); var z := r.randf_range(-960, 960); var y := h(x, z); if y < 5 or y > 125: continue
		var c := img.get_pixel(clampi(int((x + DEMI) / PAS), 0, 512), clampi(int((z + DEMI) / PAS), 0, 512))
		if c.b > 0.02 or c.g > 0.2 or c.a < 0.30 or normale(x, z).y < 0.80: continue
		if sin(x * 0.017) + sin(z * 0.021 + 1.3) + sin((x + z) * 0.011) < -0.1: continue
		if _campagne.occupe(x, z): continue
		if Vector2(x + 520, z + 560).length() < 100 or Vector2(x + 250, z + 762).length() < 50 : continue
		var s := r.randf_range(0.62, 1.12); var fe: bool = c.r < 0.1 and y < 60 and sin(x * 0.009 + 2.0) + sin(z * 0.012) > 0.35 and r.randf() < 0.8
		var te := (_vert(r) if fe else Color(0.5, 0.5, 0.5) * r.randf_range(0.75, 1.25)).lerp(Color(1.5, 1.7, 1.9), c.r * 0.35); l.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.9, 1.15), s)), Vector3(x, y - 0.2, z)), (3 + r.randi() % 2) if fe else r.randi() % 3, te]); n += 1
	Arbres.planter(self, l); herbe = Arbres.herbe(tex_relief); add_child(herbe); brins = Arbres.brins(tex_relief); add_child(brins); gazon = Arbres.gazon(tex_relief); add_child(gazon)
