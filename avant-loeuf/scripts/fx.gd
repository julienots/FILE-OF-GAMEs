extends Node3D
## Effets : poussière, terre, plumes, grains au sol, graine noire, éclats. Particules sur processeur, réutilisées.
var _lots := {}
var _grains: MultiMeshInstance3D
var grains: Array[Vector3] = []
const MAXG := 160

func _ready() -> void:
	_lots.bouffee = _lot(6, 10, .9, Color(.55, .45, .33, .30), .10, "rond", Vector3(0, .25, 0), .5)
	_lots.terre = _lot(4, 14, .7, Color(.22, .15, .09), .012, "motte", Vector3(0, -6, 0), 1.6)
	_lots.plumes = _lot(3, 26, 3.2, Color(.95, .9, .82), .05, "plume", Vector3(0, -.45, 0), 1.3)
	_lots.sang = _lot(2, 40, .8, Color(.20, .004, .006), .014, "motte", Vector3(0, -7, 0), 2.6)
	_lots.braise = _lot(3, 26, 1.8, Color(1.0, .16, .05), .016, "lueur", Vector3(0, .5, 0), .5)
	_grains = MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var g := SphereMesh.new(); g.radius = .0042; g.height = .012; g.radial_segments = 6; g.rings = 3; var m := StandardMaterial3D.new(); m.albedo_color = Color(.72, .50, .20); m.roughness = .55; g.material = m; mm.mesh = g; mm.instance_count = MAXG; mm.visible_instance_count = 0; _grains.multimesh = mm; _grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _grains.custom_aabb = AABB(Vector3(-400, -50, -400), Vector3(800, 100, 800)); add_child(_grains)

static func tache(genre: String) -> Texture2D:
	var im := Image.create(64, 64, false, Image.FORMAT_RGBA8); var n := FastNoiseLite.new(); n.frequency = .07
	for y in 64:
		for x in 64:
			var u := Vector2(x - 31.5, y - 31.5) / 32.0; var r := u.length(); var a := clampf(1.0 - r, 0, 1)
			if genre == "rond": a = clampf(smoothstep(0, .8, a) * (.65 + .7 * n.get_noise_2d(x, y)), 0, 1)
			elif genre == "motte": a = 1.0 if r + .35 * n.get_noise_2d(x * 2, y * 2) < .75 else 0.0
			elif genre == "lueur": a = pow(a, 2.4)
			else: var k := absf(u.x + .18 * u.y * u.y) / maxf(.34 * sqrt(clampf(1.0 - u.y * u.y, 0, 1)), .01); a = 1.0 if k < 1.0 and absf(u.y) < .95 else 0.0
			im.set_pixel(x, y, Color(1, 1, 1, a))
	im.generate_mipmaps(); return ImageTexture.create_from_image(im)

func _lot(n: int, q: int, vie: float, c: Color, t: float, genre: String, g: Vector3, v: float) -> Array:
	var l := []
	for i in n:
		var p := CPUParticles3D.new(); p.emitting = false; p.one_shot = true; p.amount = q; p.lifetime = vie; p.explosiveness = .92; p.gravity = g; p.direction = Vector3.UP; p.spread = 65; p.initial_velocity_min = v * .4; p.initial_velocity_max = v; p.damping_min = 1.0 if genre != "motte" else 0.0; p.damping_max = 2.5 if genre != "motte" else 0.0; p.scale_amount_min = .5; p.scale_amount_max = 1.4; p.angle_max = 360; p.angular_velocity_min = -160; p.angular_velocity_max = 160
		var m := QuadMesh.new(); m.size = Vector2(t, t); var s := StandardMaterial3D.new(); s.albedo_texture = tache(genre); s.albedo_color = c; s.vertex_color_use_as_albedo = true; s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; s.cull_mode = BaseMaterial3D.CULL_DISABLED
		if genre in ["motte", "plume"]: s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		else: s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if genre == "lueur": s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.material = s; p.mesh = m; var gr := Gradient.new(); gr.colors = [Color(1, 1, 1, 1), Color(1, 1, 1, .8), Color(1, 1, 1, 0)]; gr.offsets = [0, .6, 1]; if genre in ["rond", "lueur"]: p.color_ramp = gr
		if genre == "rond": var cu := Curve.new(); cu.add_point(Vector2(0, .4)); cu.add_point(Vector2(1, 1.0)); p.scale_amount_curve = cu
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = .03; add_child(p); l.append(p)
	return l
func _joue(n: String, p: Vector3, d := Vector3.UP, e := 1.0, spr := 65.0, teinte = null) -> void:
	var q: CPUParticles3D = _lots[n].pop_front(); _lots[n].append(q); q.global_position = p; q.direction = d; q.spread = spr; q.scale = Vector3.ONE * e; if teinte != null: q.color = teinte
	q.restart(); q.emitting = true
func bouffee(p: Vector3, e := 1.0) -> void: _joue("bouffee", p + Vector3.UP * .02, Vector3.UP, e)
func terre(p: Vector3, d: Vector3, e := 1.0) -> void: _joue("terre", p + Vector3.UP * .02, (d + Vector3.UP * .8).normalized(), maxf(e, .4), 24.0); _joue("bouffee", p, d, .5 * e)
func plumes(p: Vector3, c := Color(.95, .9, .82), e := 1.0) -> void: _joue("plumes", p, Vector3.UP, e, 90.0, c)
func sang(p: Vector3, d := Vector3.UP) -> void: _joue("sang", p, d, 1.0, 50.0)
func braise(p: Vector3, e := 1.0) -> void: _joue("braise", p, Vector3.UP, e, 80.0)

# --- Grains
func seme(p: Vector3, n: int, r: float, sol: Callable) -> void:
	for i in n:
		if grains.size() >= MAXG: break
		var a := randf() * TAU; var d := r * sqrt(randf()); var q := p + Vector3(cos(a) * d, 0, sin(a) * d); q.y = sol.call(q) + .004; grains.append(q)
	_montre()
func _montre() -> void:
	for i in grains.size(): _grains.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3(sin(i * 1.7), .2, cos(i * 2.3)).normalized(), i * 1.3), grains[i]))
	_grains.multimesh.visible_instance_count = grains.size()
func proche(p: Vector3, r: float) -> int:
	var k := -1; for i in grains.size():
		var d := Vector2(grains[i].x - p.x, grains[i].z - p.z).length(); if d < r and absf(grains[i].y - p.y) < .5: r = d; k = i
	return k
func mange(i: int) -> void: grains.remove_at(i); _montre()
func vide() -> void: grains.clear(); _montre()
