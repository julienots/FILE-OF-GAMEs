class_name Fx extends RefCounted
## Petits effets partagés : fumée, éclats, poussière, halos.
static var _c := {}

static func courbe(pts: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 4.0
	for p in pts: c.add_point(Vector2(p[0], p[1]))
	return c

static func degrade(pts: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(pts.map(func(p): return p[0]))
	g.colors = PackedColorArray(pts.map(func(p): return p[1]))
	return g

static func carte(taille: float, m: Material) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * taille
	q.material = m
	return q

static func tex_fumee() -> Texture2D:
	if not _c.has("fumee"):
		var n := FastNoiseLite.new()
		n.seed = 5; n.frequency = 0.035; n.fractal_octaves = 4
		var im := Image.create_empty(128, 128, true, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var u := (Vector2(x, y) - Vector2(63.5, 63.5)) / 64.0
				var a := smoothstep(1.0, 0.15, u.length() + 0.45 * n.get_noise_2d(x, y))
				a *= 0.6 + 0.6 * (n.get_noise_2d(x * 2.0 + 90, y * 2.0) + 0.4)
				im.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0, 1) * smoothstep(1.0, 0.8, u.length())))
		im.generate_mipmaps()
		_c["fumee"] = ImageTexture.create_from_image(im)
	return _c["fumee"]

static func tex_halo() -> Texture2D:
	if not _c.has("halo"):
		var im := Image.create_empty(64, 64, true, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var r := (Vector2(x, y) - Vector2(31.5, 31.5)).length() / 32.0
				im.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - r, 0, 1), 2.4)))
		im.generate_mipmaps()
		_c["halo"] = ImageTexture.create_from_image(im)
	return _c["halo"]

static func mat_fumee(noire := false) -> StandardMaterial3D:
	var k := "mf%s" % noire
	if not _c.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex_fumee()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.disable_receive_shadows = true
		m.disable_fog = noire
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_c[k] = m
	return _c[k]

static func mat_halo(couleur: Color, travers := false) -> StandardMaterial3D:
	var k := "mh%s%s" % [couleur.to_html(), travers]
	if not _c.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex_halo()
		m.albedo_color = couleur
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.disable_fog = true
		m.no_depth_test = travers
		if travers: m.render_priority = 5
		_c[k] = m
	return _c[k]

static func halo(parent: Node3D, pos: Vector3, taille: float, couleur: Color, travers := false) -> MeshInstance3D:
	var h := MeshInstance3D.new()
	h.mesh = carte(1.0, mat_halo(couleur, travers))
	h.scale = Vector3.ONE * taille
	h.position = pos
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(h)
	return h

static func _eclat(couleur: Color) -> ArrayMesh:
	var k := "ec" + couleur.to_html()
	if not _c.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var p := [Vector3(-.5, 0, -.3), Vector3(.45, .06, -.2), Vector3(.05, -.04, .5), Vector3(0, .12, 0)]
		for f in [[0, 1, 2], [0, 3, 1], [1, 3, 2], [2, 3, 0]]:
			for i in f: st.add_vertex(p[i])
		st.generate_normals()
		var m := StandardMaterial3D.new()
		m.albedo_color = couleur; m.roughness = 0.35; m.cull_mode = BaseMaterial3D.CULL_DISABLED
		st.set_material(m)
		_c[k] = st.commit()
	return _c[k]

static func eclats(parent: Node, pos: Vector3, couleur: Color, n := 18, taille := 0.07, elan := 2.4, couche := 1) -> void:
	var p := CPUParticles3D.new()
	p.mesh = _eclat(couleur)
	p.amount = n; p.lifetime = 1.6; p.one_shot = true; p.explosiveness = 0.97
	p.direction = Vector3.UP; p.spread = 80.0
	p.initial_velocity_min = elan * 0.4; p.initial_velocity_max = elan * 1.3
	p.gravity = Vector3(0, -9.8, 0)
	p.angular_velocity_min = -500; p.angular_velocity_max = 500
	p.angle_min = -180; p.angle_max = 180
	p.scale_amount_min = taille * 0.4; p.scale_amount_max = taille * 1.4
	p.scale_amount_curve = courbe([[0, 1], [0.8, 1], [1, 0]])
	p.layers = couche
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)

static func bouffee(parent: Node, pos: Vector3, couleur: Color, n := 16, taille := 0.9, vie := 1.4, elan := 1.0, noire := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = carte(1.0, mat_fumee(noire))
	p.amount = n; p.lifetime = vie; p.one_shot = true; p.explosiveness = 0.9
	p.direction = Vector3.UP; p.spread = 180.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = taille * 0.3
	p.initial_velocity_min = elan * 0.3; p.initial_velocity_max = elan
	p.gravity = Vector3(0, 0.25, 0); p.damping_min = 0.6; p.damping_max = 1.2
	p.angle_min = -180; p.angle_max = 180
	p.scale_amount_min = taille * 0.5; p.scale_amount_max = taille
	p.scale_amount_curve = courbe([[0, 0.4], [1, 1.7]])
	var c0 := couleur; c0.a = 0.0
	p.color_ramp = degrade([[0.0, c0], [0.12, couleur], [1.0, c0]])
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p
