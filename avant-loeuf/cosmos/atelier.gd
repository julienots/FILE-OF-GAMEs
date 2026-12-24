extends RefCounted
## Outils communs aux trois scènes du cosmos : ciel, étoiles, matières, essaims, lumières de contour, petites pièces mécaniques.
const D := "res://cosmos/nuanceurs/"
const M := "res://matieres_cosmos/"
const LOIN := AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)

static func matiere(nom: String, u := {}, rang := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load(D + nom + ".gdshader"); m.render_priority = rang
	for k in u: m.set_shader_parameter(k, u[k])
	return m
static func tex(n: String) -> Texture: return load(M + n)
static func cube(n: String) -> Cubemap: return load(M + n + ".webp")
static func pose(p: Node3D, maille: Mesh, m: Material, nom := "") -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = maille; i.material_override = m; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; if nom: i.name = nom
	p.add_child(i); return i
static func sphere(r: float, n := 64, h := 32) -> SphereMesh: var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = n; s.rings = h; return s
static func essaim(p: Node3D, maille: Mesh, m: Material, n: int) -> MultiMesh:
	## n copies en un seul appel de dessin, pilotées par INSTANCE_CUSTOM ; elles naissent invisibles (naissance à l'infini).
	var k := MultiMesh.new(); k.transform_format = MultiMesh.TRANSFORM_3D; k.use_custom_data = true; k.mesh = maille; k.instance_count = n
	for i in n: k.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, 1, 0))); k.set_instance_custom_data(i, Color(1e9, 1, 0, 0))
	var i := MultiMeshInstance3D.new(); i.multimesh = k; i.material_override = m; i.custom_aabb = LOIN; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.add_child(i); return k

static func ciel(p: Node3D, force := .55, teinte := Vector3(.86, .93, 1.12)) -> Dictionary:
	## Voie lactée, étoiles et environnement. Rend {env, mat, etoiles, noeud}.
	var e := WorldEnvironment.new(); var v := Environment.new(); e.environment = v; var s := Sky.new(); s.sky_material = matiere("ciel", {"voie": cube("voie"), "force": force, "teinte": teinte}); s.radiance_size = Sky.RADIANCE_SIZE_32; v.sky = s; v.background_mode = Environment.BG_SKY
	v.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; v.ambient_light_color = Color(.30, .38, .60); v.ambient_light_energy = .35; v.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED; v.tonemap_mode = Environment.TONE_MAPPER_ACES; v.tonemap_exposure = 1.0; v.tonemap_white = 5.0; p.add_child(e)
	var et := matiere("etoiles", {"force": 1.0}, -9); var n := pose(p, load(M + "etoiles.res"), et, "etoiles"); n.custom_aabb = LOIN
	return {"env": v, "mat": s.sky_material, "etoiles": et, "noeud": n}

class Lumieres extends Node3D:
	## Le Soleil, plus un éclairage de sujet refait à chaque image depuis la caméra : un contre-jour froid derrière et au-dessus, une clé douce de côté.
	## Toutes sont directionnelles : elles ne dépendent ni de la taille de la bête ni de sa distance. Les astres, sans éclairage Godot, ne les voient pas.
	var soleil := DirectionalLight3D.new(); var contour := DirectionalLight3D.new(); var cle := DirectionalLight3D.new(); var braise := OmniLight3D.new(); var sujet: Node3D; var force := 1.6; var douce := .9
	func _init() -> void:
		soleil.light_energy = 2.4; soleil.light_color = Color(1, .96, .90); contour.light_color = Color(.66, .80, 1.0); contour.light_specular = 1.6; cle.light_color = Color(.95, .90, 1.0); cle.light_specular = .7; braise.light_color = Color(1, .48, .13); braise.light_energy = 0.0; braise.omni_range = 120.0; braise.omni_attenuation = .8
		for l in [soleil, contour, cle, braise]: l.shadow_enabled = false; add_child(l)
	func vers(d: Vector3) -> void: _pointe(soleil, d)
	func _pointe(l: DirectionalLight3D, d: Vector3) -> void: if d.length() > .001 and l.is_inside_tree(): d = d.normalized(); l.global_basis = Basis.looking_at(-d, Vector3.UP if absf(d.y) < .98 else Vector3.RIGHT)
	func suit() -> void:
		var c := get_viewport().get_camera_3d(); contour.light_energy = force; cle.light_energy = douce; if c == null: return
		var p: Vector3 = sujet.global_position if is_instance_valid(sujet) and sujet.is_inside_tree() else c.global_position - c.global_basis.z * 60.0; var d := p - c.global_position; if d.length() < .01: return
		d = d.normalized(); var h := c.global_basis.y; var x := c.global_basis.x; _pointe(contour, d * .80 + h * .62 + x * .42); _pointe(cle, -d * .30 + h * .30 - x * .95)

static func caillou(g: int, n := 9, h := 6) -> ArrayMesh:
	## Un rocher cabossé, pas une boule.
	var b := FastNoiseLite.new(); b.seed = g; b.frequency = .6; b.fractal_octaves = 3; var s := sphere(1.0, n, h).get_mesh_arrays(); var v: PackedVector3Array = s[Mesh.ARRAY_VERTEX]; var ax := Vector3(1.0, .72 + .1 * (g % 3), .82)
	for i in v.size(): var d := v[i].normalized(); v[i] = d * (1.0 + .55 * b.get_noise_3dv(d * 1.2)) * ax
	s[Mesh.ARRAY_VERTEX] = v; var no: PackedVector3Array = s[Mesh.ARRAY_NORMAL]; no.fill(Vector3.ZERO); var ix: PackedInt32Array = s[Mesh.ARRAY_INDEX]
	for t in range(0, ix.size(), 3): var a := v[ix[t]]; var f := (v[ix[t + 2]] - a).cross(v[ix[t + 1]] - a); for k in 3: no[ix[t + k]] += f
	var fin := no.duplicate()
	for i in v.size():
		var so := Vector3.ZERO
		for j in v.size(): if v[j].distance_squared_to(v[i]) < 1e-6: so += no[j]
		fin[i] = so.normalized() if so.length() > 1e-9 else v[i].normalized()
	s[Mesh.ARRAY_NORMAL] = fin; s[Mesh.ARRAY_TANGENT] = null; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s); return m

class Piece:
	## Assemble boîtes et tubes en une seule maille colorée par sommet.
	var st := SurfaceTool.new()
	func _init() -> void: st.begin(Mesh.PRIMITIVE_TRIANGLES)
	func boite(c: Vector3, t: Vector3, k: Color, b := Basis.IDENTITY) -> void:
		for f in [[Vector3.RIGHT, Vector3.UP], [Vector3.LEFT, Vector3.UP], [Vector3.UP, Vector3.BACK], [Vector3.DOWN, Vector3.BACK], [Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.UP]]:
			var n: Vector3 = f[0]; var u: Vector3 = f[1]; var w := u.cross(n); var q := [n - u - w, n - u + w, n + u + w, n + u - w]; st.set_normal(b * n); st.set_color(k)
			for i in [0, 2, 1, 0, 3, 2]: st.add_vertex(c + b * (q[i] * t * .5))
	func tube(a: Vector3, b: Vector3, r: float, r2: float, k: Color, n := 10) -> void:
		var d := (b - a).normalized(); var u := d.cross(Vector3.UP if absf(d.y) < .9 else Vector3.RIGHT).normalized(); var w := d.cross(u); st.set_color(k)
		for i in n:
			var p: Array = []; for x: int in [i, i + 1]: var g := TAU * x / n; p.append(u * cos(g) + w * sin(g))
			for v in [[a, r, 0], [b, r2, 1], [b, r2, 0], [a, r, 0], [a, r, 1], [b, r2, 1]]: st.set_normal(p[v[2]]); st.add_vertex(v[0] + p[v[2]] * v[1])
			st.set_normal(-d); st.add_vertex(a); st.add_vertex(a + p[0] * r); st.add_vertex(a + p[1] * r); st.set_normal(d); st.add_vertex(b); st.add_vertex(b + p[1] * r2); st.add_vertex(b + p[0] * r2)
	func maille() -> ArrayMesh: return st.commit()
static func metal(rugueux := .45, met := .55) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = rugueux; m.metallic = met; m.metallic_specular = .6; m.cull_mode = BaseMaterial3D.CULL_DISABLED; return m
