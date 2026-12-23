class_name Accessoires extends RefCounted
## Petits objets fabriqués par le code : oeuf, coquille brisée, graine noire, ver, traînée du ciel, brindilles du nid.

static func _oeuf_r(t: float) -> Vector2: # t 0 en bas, 1 en haut -> rayon, hauteur (oeuf de poule de 57 mm)
	var a := PI * t; return Vector2(sin(a) * .0215 * (1.0 + .13 * cos(a)), -.0285 * cos(a))
static func _mat(c: Color, r := .5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = r; return m
static func matiere_coquille(double := false) -> StandardMaterial3D:
	var m := _mat(Color(.70, .47, .32), .42); var n := NoiseTexture2D.new(); n.width = 256; n.height = 256; n.seamless = true; n.noise = FastNoiseLite.new(); n.noise.frequency = .05; var g := Gradient.new(); g.colors = [Color(.80, .72, .66), Color(1, 1, 1), Color(1.0, .97, .93)]; g.offsets = [0, .5, 1]; n.color_ramp = g
	m.albedo_texture = n; m.uv1_scale = Vector3(3, 3, 3); m.rim_enabled = true; m.rim = .25; m.rim_tint = .6
	if double: m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## haut : 0 oeuf entier, 1 moitié du bas brisée, 2 moitié du haut brisée
static func oeuf(genre := 0) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var N := 28; var K := 20
	var dent := func(i: int) -> float: return .56 + .055 * sin(i * 2.7) + .05 * sin(i * 5.3 + 1.0) + (.03 if i % 2 == 0 else -.02)
	for couche: float in ([1.0] if genre == 0 else [1.0, .955]):
		for i in N:
			for k in K:
				var q := []
				for z: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
					var a: int = z[0] % N; var t := float(z[1]) / K
					if genre == 1: t *= dent.call(a)
					elif genre == 2: t = lerpf(dent.call(a), 1.0, t)
					var r := _oeuf_r(t) * couche; var an: float = TAU * z[0] / N; q.append([Vector3(cos(an) * r.x, r.y, sin(an) * r.x), Vector2(float(z[0]) / N, t)])
				for o in ([0, 1, 2, 0, 2, 3] if couche == 1.0 else [0, 2, 1, 0, 3, 2]): st.set_uv(q[o][1]); st.add_vertex(q[o][0])
	st.index(); st.generate_normals(); st.generate_tangents(); var m := MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = matiere_coquille(genre != 0); return m

static func graine() -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var N := 20; var K := 16
	for i in N:
		for k in K:
			var q := []
			for z: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var t := float(z[1]) / K; var an: float = TAU * (z[0] % N) / N; var r := .0135 * pow(sin(PI * pow(t, .72)), .85) * (1.0 + .07 * cos(an * 3.0)); var tors := t * .9; q.append(Vector3(cos(an + tors) * r, (t - .42) * .046, sin(an + tors) * r))
			for o in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[o])
	st.index(); st.generate_normals(); var m := MeshInstance3D.new(); m.mesh = st.commit(); var s := ShaderMaterial.new(); s.shader = load("res://shaders/graine.gdshader"); m.material_override = s
	var l := OmniLight3D.new(); l.light_color = Color(1, .10, .05); l.omni_range = .9; l.light_energy = .5; l.position.y = .05; l.name = "lueur"; m.add_child(l); return m

static func ver() -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var N := 7; var K := 18
	var c := func(t: float) -> Vector3: return Vector3((t - .5) * .055, .003 + .004 * maxf(0.0, sin(t * 9.0)), .007 * sin(t * 11.0))
	for k in K:
		for i in N:
			var q := []
			for z: Array in [[k, i], [k + 1, i], [k + 1, i + 1], [k, i + 1]]:
				var t := float(z[0]) / K; var r := .0027 * sqrt(clampf(sin(PI * clampf(t, .012, .988)) * 2.4, 0, 1)) * (1.0 + .08 * sin(t * 130.0)) * (1.22 if t > .28 and t < .38 else 1.0); var an: float = TAU * z[1] / N; q.append((c.call(t) as Vector3) + Vector3(0, sin(an) * r, cos(an) * r))
			for o in [0, 2, 1, 0, 3, 2]: st.add_vertex(q[o])
	st.index(); st.generate_normals(); var m := MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = _mat(Color(.46, .17, .13), .28); m.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED; return m

## Ce qui tombe du ciel : un point noir dans une gaine de feu, traînée vers +Y.
static func trainee(l := 26.0) -> Node3D:
	var n := Node3D.new()
	for k in 3:
		var m := MeshInstance3D.new(); var c := CylinderMesh.new(); c.bottom_radius = [.10, .30, .9][k]; c.top_radius = 0.0; c.height = l * [1.0, .75, .4][k]; c.radial_segments = 10; c.rings = 1; m.mesh = c; m.position.y = c.height * .5
		var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.disable_fog = true; s.cull_mode = BaseMaterial3D.CULL_DISABLED
		var g := GradientTexture2D.new(); g.gradient = Gradient.new(); g.gradient.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, 1)]; g.fill_from = Vector2(0, 0); g.fill_to = Vector2(0, .5); s.albedo_texture = g; s.albedo_color = [Color(1, .92, .8, .95), Color(1, .34, .10, .40), Color(.9, .06, .03, .16)][k]; m.material_override = s; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(m)
	var o := OmniLight3D.new(); o.light_color = Color(1, .45, .2); o.light_energy = 5.0; o.omni_range = 28.0; n.add_child(o); return n
