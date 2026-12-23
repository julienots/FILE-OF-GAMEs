class_name Champ extends Node3D
## Le magnétisme rendu visible : lignes de champ en limaille rougie et gravats qui se décollent du sol. f : effort de 0 à 1.
var f := 0.0
var _k := 0.0
var _l: MeshInstance3D
var _c: MultiMeshInstance3D
func _ready() -> void:
	top_level = true; var r := RandomNumberGenerator.new(); r.seed = 8; var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array(); var N := 26
	for i in 18: # dipôle : rayon = sin² de la latitude
		var a := i * 2.39996; var k := Color(r.randf(), r.randf(), r.randf()); var o := v.size(); var d := Vector3(cos(a), 0, sin(a))
		for j in N + 1:
			var t := float(j) / N; var P := func(q: float) -> Vector3: var th := lerpf(0.16, PI - 0.16, clampf(q, 0, 1)); var s := sin(th) * sin(th); return d * s * sin(th) + Vector3.UP * s * cos(th)
			var p: Vector3 = P.call(t); var q: Vector3 = (P.call(t + 0.02) - P.call(t - 0.02)).normalized(); for s in 2: v.append(p); n.append(q); u.append(Vector2(s, t)); c.append(k)
		for j in N: var b := o + j * 2; ix.append_array([b, b + 1, b + 2, b + 2, b + 1, b + 3])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = n; ar[Mesh.ARRAY_TEX_UV] = u; ar[Mesh.ARRAY_COLOR] = c; ar[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	_l = MeshInstance3D.new(); _l.mesh = m; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/lignes.gdshader"); _l.material_override = sm; _l.custom_aabb = AABB(Vector3.ONE * -12, Vector3.ONE * 24); _l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_l)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true; mm.mesh = Jeu.moi.fx._caillou(); mm.instance_count = 110
	for i in 110: mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * lerpf(0.10, 0.62, pow(r.randf(), 3))), Vector3(r.randf() * 15, 0, r.randf() * 15))); mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf())); mm.set_instance_color(i, Color.WHITE)
	_c = MultiMeshInstance3D.new(); _c.multimesh = mm; var cm := ShaderMaterial.new(); cm.shader = load("res://shaders/cailloux.gdshader"); _c.material_override = cm; _c.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000); add_child(_c)
func suivre(p: Vector3, dt: float) -> void:
	_k = lerpf(_k, f, 1 - exp(-(5.0 if f > _k else 1.6) * dt)); visible = _k > 0.03; if not visible: return
	_l.global_position = p; _l.material_override.set_shader_parameter("k", _k); _l.material_override.set_shader_parameter("R", 2.4 + 2.6 * _k)
	var h := Jeu.moi.monde.h(p.x, p.z); var ha := p.y - 1.15 - h; _c.visible = h > 0.4 and ha < 9; if _c.visible: _c.material_override.set_shader_parameter("centre", Vector3(p.x, h, p.z)); _c.material_override.set_shader_parameter("k", _k * (1.0 - smoothstep(3.0, 9.0, ha)))
