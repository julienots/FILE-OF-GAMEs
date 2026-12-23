class_name Vie extends Node3D
## La vie autour : vols d'oiseaux, feuilles et papiers au vent, vapeur des égouts. Mouvement calculé par la carte graphique.
var ois: MultiMeshInstance3D
var feu: MultiMeshInstance3D
var vap: MultiMeshInstance3D
var _peur := 0.0
var _c := Vector3.ZERO
var _t := 0.0
func _mm(m: Mesh, n: int, sh: String, f: Callable) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true; mm.mesh = m; mm.instance_count = n; for i in n: f.call(mm, i)
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; var s := ShaderMaterial.new(); s.shader = load("res://shaders/%s.gdshader" % sh); o.material_override = s; o.custom_aabb = AABB(Vector3.ONE * -5000, Vector3.ONE * 10000); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); return o
func _oiseau() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var p := func(v: Vector3, e: float): st.set_color(Color(e, 0, 1)); st.set_normal(Vector3.UP); st.add_vertex(v)
	var tri := func(a, ea, b, eb, c, ec): p.call(a, ea); p.call(b, eb); p.call(c, ec)
	tri.call(Vector3(0, 0.03, -0.30), 0.0, Vector3(-0.055, 0, 0), 0.0, Vector3(0.055, 0, 0), 0.0); tri.call(Vector3(-0.055, 0, 0), 0.0, Vector3(0, 0.0, 0.22), 0.0, Vector3(0.055, 0, 0), 0.0); tri.call(Vector3(0, 0, 0.16), 0.0, Vector3(-0.08, 0, 0.36), 0.0, Vector3(0.08, 0, 0.36), 0.0)
	for s in [-1.0, 1.0]: tri.call(Vector3(0.03 * s, 0.01, -0.12), 0.0, Vector3(0.34 * s, 0.03, -0.16), 0.45, Vector3(0.03 * s, 0, 0.10), 0.0); tri.call(Vector3(0.34 * s, 0.03, -0.16), 0.45, Vector3(0.30 * s, 0.02, 0.06), 0.42, Vector3(0.03 * s, 0, 0.10), 0.0); tri.call(Vector3(0.34 * s, 0.03, -0.16), 0.45, Vector3(0.74 * s, 0.03, 0.06), 1.0, Vector3(0.30 * s, 0.02, 0.06), 0.42)
	return st.commit()
func _ready() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 21; var al := func(mm: MultiMesh, i: int): mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf())); mm.set_instance_color(i, Color.WHITE)
	ois = _mm(_oiseau(), 66, "oiseaux", func(mm: MultiMesh, i: int): al.call(mm, i); mm.set_instance_transform(i, Transform3D.IDENTITY); mm.set_instance_color(i, Color(1, 1, (i % 3) / 2.0)))
	var pq := PlaneMesh.new(); pq.size = Vector2(0.13, 0.17); pq.subdivide_width = 1; feu = _mm(pq, 90, "feuilles", func(mm: MultiMesh, i: int): al.call(mm, i); mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(r.randf() * 26, 0, r.randf() * 26))))
	var q := QuadMesh.new(); q.size = Vector2.ONE; vap = _mm(q, 36, "vapeur", func(mm: MultiMesh, i: int): al.call(mm, i); mm.set_instance_custom_data(i, Color((i % 9) / 9.0 + r.randf() * 0.05, r.randf(), r.randf())); mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, -500, 0)))); vap.material_override.set_shader_parameter("fumee", load("res://tex/fumee.png"))
func effrayer() -> void: _peur = 1.0
func suivre(o: Vector3, m: Monde) -> void:
	var dt := get_process_delta_time(); _peur = maxf(0, _peur - dt * 0.16); _t -= dt; var y := o.y - m.h(o.x, o.z); var de := m.env.fog_enabled and o.y > -40; ois.visible = de and m.heure > 5.5 and m.heure < 20.5; feu.visible = de and y < 14 and m.h(o.x, o.z) > 0.6; var v := Vector2(o.x, o.z).length() < 345.0
	if _c == Vector3.ZERO or _c.distance_to(Vector3(o.x, 0, o.z)) > 380: _c = Vector3(o.x, 0, o.z)
	_c = _c.lerp(Vector3(o.x, 0, o.z), 1 - exp(-0.10 * dt)); if ois.visible: ois.material_override.set_shader_parameter("centre", _c + Vector3.UP * maxf(0, m.h(_c.x, _c.z))); ois.material_override.set_shader_parameter("peur", smoothstep(0, 1, _peur))
	if feu.visible: var av := -get_viewport().get_camera_3d().global_basis.z; var p := o + Vector3(av.x, 0, av.z) * 7.0; feu.material_override.set_shader_parameter("centre", Vector3(p.x, m.h(p.x, p.z), p.z)); feu.material_override.set_shader_parameter("ville", 1.0 if v else 0.0); feu.material_override.set_shader_parameter("vent", 1.0 + m.orage)
	vap.visible = v and y < 70 and de
	if vap.visible and _t <= 0: # les quatre bouches les plus proches, une par carrefour
		_t = 1.0; var l := []; var i0 := roundi(o.x / 80); var j0 := roundi(o.z / 80)
		for i in range(i0 - 1, i0 + 2): for j in range(j0 - 1, j0 + 2): if (i != 0 or j != 0) and Vector2(i, j).length() < 4.2: l.append(m.sol(Vector3(i * 80 + (3.1 if (i + j) % 2 else -3.1), 0, j * 80 + (15.0 if j % 2 else -15.0))))
		l.sort_custom(func(a, b): return a.distance_squared_to(o) < b.distance_squared_to(o)); for k in 36: vap.multimesh.set_instance_transform(k, Transform3D(Basis.IDENTITY, l[k / 9] + Vector3.UP * 0.05 if k / 9 < l.size() else Vector3(0, -500, 0)))
		var jr := clampf(m.soleil.light_energy, 0.12, 1.0) if m.soleil.visible else 0.2; vap.material_override.set_shader_parameter("teinte", Color(0.80, 0.82, 0.86).lerp(m.env.fog_light_color, 0.5) * lerpf(0.35, 0.95, jr))
