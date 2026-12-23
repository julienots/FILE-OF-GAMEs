class_name FX extends Node3D
## Effets : étincelles, fumée, feu, débris, anneaux, rubans lumineux, éclairs, secousses.
static var moi: FX
var secousse := 0.0
var _p := {}
var _pi := {}
var _anneaux := []
var _lum := []
var _li := 0
var _tr := []            # {a, b, c, w, t, d, z}
var _im := ImmediateMesh.new()
var _bulles := []
var _failles := []
var _fi := 0

func _ready() -> void:
	moi = self
	var f := load("res://tex/fumee.png"); var hal := load("res://tex/halo.png")
	_fab("etincelles", 6, 26, 0.7, _mp(9.0, 180, -14.0, 0.5, 1.0, [Color(1, 0.9, 0.6), Color(1, 0.55, 0.15), Color(0.8, 0.15, 0.02, 0)]), _qm(hal, true, Vector2(0.10, 0.55), true))
	_fab("feu", 5, 20, 0.75, _mp(6.0, 180, 3.0, 2.0, 4.6, [Color(1.0, 0.86, 0.5), Color(1.0, 0.42, 0.10, 0.9), Color(0.25, 0.06, 0.02, 0)], true), _qm(f, true, Vector2.ONE))
	_fab("fumee", 7, 18, 2.6, _mp(3.4, 180, 1.6, 2.4, 5.4, [Color(0.16, 0.15, 0.145, 0.0), Color(0.13, 0.125, 0.12, 0.72), Color(0.24, 0.24, 0.25, 0)], true), _qm(f, false, Vector2.ONE))
	_fab("poussiere", 7, 16, 1.7, _mp(5.5, 85, -1.2, 1.6, 4.0, [Color(0.46, 0.42, 0.37, 0.55), Color(0.44, 0.40, 0.36, 0.4), Color(0.44, 0.40, 0.36, 0)], true), _qm(f, false, Vector2.ONE))
	_fab("neige", 2, 16, 1.6, _mp(5.0, 85, -2.5, 1.2, 3.2, [Color(0.88, 0.91, 0.96, 0.6), Color(0.88, 0.91, 0.96, 0.4), Color(0.88, 0.91, 0.96, 0)], true), _qm(f, false, Vector2.ONE))
	_fab("lumiere", 4, 22, 0.9, _mp(8.0, 180, -1.0, 0.5, 1.3, [Color(1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)]), _qm(hal, true, Vector2(0.3, 0.3)))
	var dm := _caillou(); var dmat := StandardMaterial3D.new(); dmat.albedo_color = Color(0.42, 0.38, 0.34); dmat.roughness = 0.95; dmat.albedo_texture = load("res://tex/rock_detail.png"); dmat.uv1_triplanar = true; dmat.uv1_scale = Vector3.ONE * 1.7; dm.surface_set_material(0, dmat)
	var mp := _mp(12.0, 75, -20.0, 0.12, 0.75, [Color(1, 1, 1), Color(1, 1, 1)]); mp.angular_velocity_min = -500; mp.angular_velocity_max = 500; mp.particle_flag_rotate_y = true
	_fab("debris", 5, 30, 1.6, mp, dm)
	var am := PlaneMesh.new(); am.size = Vector2(2, 2)
	for i in 8:
		var a := MeshInstance3D.new(); a.mesh = am; var m := ShaderMaterial.new(); m.shader = load("res://shaders/anneau.gdshader"); a.material_override = m; a.visible = false; a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(a); _anneaux.append([a, 9.0, 1.0, 1.0])
	for i in 2: var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 40; s.rings = 20; var b := MeshInstance3D.new(); b.mesh = s; var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/distord.gdshader"); bm.render_priority = 10; b.material_override = bm; b.visible = false; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(b); _bulles.append([b, 9.0, 1.0, 1.0])
	for i in 5:
		var q := MeshInstance3D.new(); q.mesh = am; var m := ShaderMaterial.new(); m.shader = load("res://shaders/fissure.gdshader"); m.render_priority = -1; q.material_override = m; q.visible = false; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(q); _failles.append([q, 9.0, 1.0])
	for i in 3: var l := OmniLight3D.new(); l.light_energy = 0; l.visible = false; add_child(l); _lum.append(l)
	var t := MeshInstance3D.new(); t.mesh = _im; var tm := ShaderMaterial.new(); tm.shader = load("res://shaders/trait.gdshader"); t.material_override = tm; t.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000); t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(t)

func _caillou() -> ArrayMesh:
	var g := RandomNumberGenerator.new(); g.seed = 7; var s := SphereMesh.new(); s.radius = 0.2; s.height = 0.4; s.radial_segments = 9; s.rings = 5; var a := s.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var dep := {}
	for i in v.size(): var k := v[i].snapped(Vector3.ONE * 0.01); if not dep.has(k): dep[k] = k * g.randf_range(0.80, 1.18) * Vector3(1.0, 0.7, 1.4)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1); for i in a[Mesh.ARRAY_INDEX]: st.add_vertex(dep[v[i].snapped(Vector3.ONE * 0.01)])
	st.generate_normals(); return st.commit()
func _mp(v: float, ecart: float, g: float, s0: float, s1: float, cols: Array, tourne := false) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new(); m.direction = Vector3.UP; m.spread = ecart; m.initial_velocity_min = v * 0.35; m.initial_velocity_max = v; m.gravity = Vector3(0, g, 0); m.scale_min = s0; m.scale_max = s1; m.damping_min = v * 0.25; m.damping_max = v * 0.5; m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = 0.5
	var g2 := Gradient.new(); var o := PackedFloat32Array(); for i in cols.size(): o.append(float(i) / (cols.size() - 1))
	g2.offsets = o; g2.colors = PackedColorArray(cols); var gt := GradientTexture1D.new(); gt.gradient = g2; gt.width = 64; m.color_ramp = gt
	if tourne:
		m.angle_min = -180; m.angle_max = 180; m.angular_velocity_min = -40; m.angular_velocity_max = 40
		var c := Curve.new(); c.add_point(Vector2(0, 0.35)); c.add_point(Vector2(0.4, 0.85)); c.add_point(Vector2(1, 1)); var ct := CurveTexture.new(); ct.curve = c; m.scale_curve = ct
	return m
func _qm(t: Texture2D, add: bool, s: Vector2, etire := false) -> QuadMesh:
	var q := QuadMesh.new(); q.size = s; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_texture = t; m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = Color(1.6, 1.6, 1.6)
	if etire: m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	else: m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
	q.material = m; return q
func _fab(n: String, k: int, nb: int, vie: float, mp: ParticleProcessMaterial, mesh: Mesh) -> void:
	_p[n] = []; _pi[n] = 0
	for i in k:
		var g := GPUParticles3D.new(); g.amount = nb; g.lifetime = vie; g.one_shot = true; g.explosiveness = 0.92; g.process_material = mp.duplicate() if n == "lumiere" else mp; g.draw_pass_1 = mesh; g.emitting = false; g.local_coords = true; g.visibility_aabb = AABB(Vector3.ONE * -30, Vector3.ONE * 60); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.fixed_fps = 30; g.interpolate = true; add_child(g); _p[n].append(g)
		if n == "etincelles": g.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
static func gerbe(n: String, pos: Vector3, k := 1.0, col := Color.WHITE) -> void:
	if moi == null: return
	var l: Array = moi._p[n]; var g: GPUParticles3D = l[moi._pi[n]]; moi._pi[n] = (moi._pi[n] + 1) % l.size(); g.global_position = pos; g.scale = Vector3.ONE * (k if k < 1 else pow(k, 0.8))
	if n == "lumiere": g.process_material.color = col
	g.restart(); g.emitting = true
static func anneau(pos: Vector3, r: float, col := Color(1, 0.6, 0.3), d := 0.6, axe := Vector3.UP) -> void:
	if moi == null: return
	var b: Array = moi._anneaux[0]; for q in moi._anneaux: if q[1] >= q[2]: b = q; break
	b[1] = 0.0; b[2] = d; b[3] = r; var a: MeshInstance3D = b[0]; a.global_position = pos; a.basis = Basis(Quaternion(Vector3.UP, axe.normalized())) if axe.dot(Vector3.UP) > -0.99 else Basis(); a.material_override.set_shader_parameter("col", col); a.visible = true
## Le sol se fend. r : rayon en mètres.
static func fissure(pos: Vector3, r: float, chaud := 1.0, d := 9.0) -> void:
	if moi == null or Jeu.moi == null: return
	var m := Jeu.moi.monde; var h0 := m.h(pos.x, pos.z); if h0 < 0.3: return
	var b: Array = moi._failles[moi._fi]; moi._fi = (moi._fi + 1) % 5; var q: MeshInstance3D = b[0]; var y := maxf(h0, pos.y - 0.3) + 0.07; var N := Vector3.UP; if pos.y - h0 < 0.8: var e := r * 0.5; N = Vector3(m.h(pos.x - e, pos.z) - m.h(pos.x + e, pos.z), 2 * e, m.h(pos.x, pos.z - e) - m.h(pos.x, pos.z + e)).normalized()
	b[1] = 0.0; b[2] = d; q.global_position = Vector3(pos.x, y, pos.z) + N * 0.02 * r; q.basis = Basis(Quaternion(Vector3.UP, N)) * Basis.from_scale(Vector3.ONE * r); q.material_override.set_shader_parameter("graine", randf() * 40.0); q.material_override.set_shader_parameter("chaud", chaud); q.material_override.set_shader_parameter("t", 0.0); q.visible = true
## Mur du son : cônes de vapeur le long de la course.
static func bang(pos: Vector3, dir: Vector3) -> void:
	var u := dir.normalized(); for i in 3: anneau(pos - u * (1.0 + i * 1.6), 7.0 - i * 1.5, Color(0.95, 0.97, 1.0), 0.45 + 0.12 * i, u)
	distord(pos, 9.0, 0.26); gerbe("neige", pos - u * 2.0, 1.4); secouer(0.7); Son.joue("explosion", -5, 1.7); Son.joue("tonnerre", -3, 1.3); Etat.vibrer(180)
## Onde de choc qui déforme l'image.
static func distord(pos: Vector3, r: float, d := 0.5) -> void:
	if moi == null or Etat.opt["qualite"] == 0: return
	var b: Array = moi._bulles[0] if moi._bulles[0][1] >= moi._bulles[0][2] else moi._bulles[1]; b[1] = 0.0; b[2] = d; b[3] = r; b[0].global_position = pos; b[0].scale = Vector3.ONE * 0.1; b[0].visible = true
## Ralenti bref sur un coup majeur.
static func ralenti(d := 0.35, k := 0.35) -> void:
	if moi == null or Jeu.moi == null or not Jeu.moi.en_jeu or Engine.time_scale != 1.0: return
	Engine.time_scale = k; await moi.get_tree().create_timer(d, true, false, true).timeout; if Engine.time_scale == k: Engine.time_scale = 1.0
static func eclair_lum(pos: Vector3, col: Color, e := 6.0, r := 22.0) -> void:
	if moi == null: return
	var l: OmniLight3D = moi._lum[moi._li]; moi._li = (moi._li + 1) % 3; l.global_position = pos; l.light_color = col; l.light_energy = e; l.omni_range = r; l.visible = true
## Ruban lumineux. z : amplitude du zigzag (éclair) ; arc : hauteur de courbe (lignes de champ).
static func trait_(a: Vector3, b: Vector3, col: Color, w := 0.12, d := 0.10, z := 0.0, arc := 0.0) -> void:
	if moi and moi._tr.size() < 90: moi._tr.append({"a": a, "b": b, "c": col, "w": w, "t": 0.0, "d": d, "z": z, "arc": arc, "g": randi() % 1000})
static func secouer(f: float, pos := Vector3.INF) -> void:
	if moi == null: return
	if pos != Vector3.INF: var c := moi.get_viewport().get_camera_3d(); f *= clampf(1.4 - c.global_position.distance_to(pos) / 90.0, 0, 1) if c else 0.0
	moi.secousse = minf(1.0, maxf(moi.secousse, f))
## Traînée continue de feu et de fumée derrière un objet en chute. k : taille en mètres.
static func trainee(n: Node3D, k: float) -> void:
	if moi == null: return
	for q in [["fumee", 2.2, 34, 1.5], ["feu", 0.7, 30, 1.0]]:
		var src: GPUParticles3D = moi._p[q[0]][0]; var g := GPUParticles3D.new(); g.amount = q[2]; g.lifetime = q[1]; g.local_coords = false; g.top_level = false; var m: ParticleProcessMaterial = src.process_material.duplicate(); m.scale_min = k * 0.5 * q[3]; m.scale_max = k * q[3]; m.emission_sphere_radius = k * 0.22; m.initial_velocity_min = 0; m.initial_velocity_max = k * 0.5; m.gravity = Vector3.ZERO; g.process_material = m; g.draw_pass_1 = src.draw_pass_1; g.visibility_aabb = AABB(Vector3.ONE * -400, Vector3.ONE * 800); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.interpolate = true; n.add_child(g)
static func explosion(pos: Vector3, r := 6.0) -> void:
	var k := r / 6.0; gerbe("feu", pos + Vector3.UP * k, k); gerbe("fumee", pos + Vector3.UP * 1.6 * k, k); gerbe("etincelles", pos, k * 1.3); gerbe("debris", pos + Vector3.UP * 0.5, 0.8 + k * 0.3); anneau(pos + Vector3.UP * 0.6, r * 1.5, Color(1, 0.62, 0.3), 0.5); eclair_lum(pos + Vector3.UP * 2, Color(1, 0.6, 0.25), 7.0 * k, 20.0 * k)
	Son.la("explosion", pos, 4.0, clampf(1.25 - k * 0.2, 0.6, 1.2)); secouer(0.35 + 0.18 * k, pos)
func _process(dt: float) -> void:
	secousse = maxf(0, secousse - dt * 1.7)
	for b in _anneaux:
		if b[1] < b[2]: b[1] += dt; var t: float = clampf(b[1] / b[2], 0, 1); b[0].scale = Vector3.ONE * maxf(0.05, b[3] * (1 - pow(1 - t, 2.4))); b[0].material_override.set_shader_parameter("t", t); b[0].visible = t < 1
	for b in _bulles:
		if b[1] < b[2]: b[1] += dt; var t: float = clampf(b[1] / b[2], 0, 1); b[0].scale = Vector3.ONE * maxf(0.1, b[3] * (1 - pow(1 - t, 2.2))); b[0].material_override.set_shader_parameter("t", t); b[0].visible = t < 1
	for b in _failles:
		if b[1] < b[2]: b[1] += dt; b[0].material_override.set_shader_parameter("t", b[1] / b[2]); b[0].visible = b[1] < b[2]
	for l in _lum: if l.visible: l.light_energy = lerpf(l.light_energy, 0, 1 - exp(-7 * dt)); l.visible = l.light_energy > 0.05
	_im.clear_surfaces(); if _tr.is_empty(): return
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	var o := cam.global_position; _im.surface_begin(Mesh.PRIMITIVE_TRIANGLES); var garde := []
	for q in _tr:
		var al: float = clampf(1.0 - q["t"] / q["d"], 0, 1); q["t"] += dt; if q["t"] < q["d"]: garde.append(q)
		var a: Vector3 = q["a"]; var b: Vector3 = q["b"]; var v := b - a; var L := v.length(); if L < 0.05: continue
		var n := 1 if q["z"] == 0 and q["arc"] == 0 else clampi(int(L / 1.2), 4, 12); var c: Color = q["c"]; c.a = al; var u := v / L; var lat := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized(); var hau := lat.cross(u); var p0 := a; var s0 := Vector3.ZERO
		for i in range(1, n + 1):
			var t := float(i) / n; var p := a + v * t; var enr := sin(t * PI)
			if q["z"] > 0 and i < n: p += (lat * randf_range(-1, 1) + hau * randf_range(-1, 1)) * q["z"]
			if q["arc"] != 0: p += (hau * cos(q["g"]) + lat * sin(q["g"])) * enr * q["arc"]
			var s = (p - p0).cross(o - p0).normalized() * q["w"]; if i == 1: s0 = s
			for e in [[p0 - s0, 0, t - 1.0 / n], [p0 + s0, 1, t - 1.0 / n], [p + s, 1, t], [p0 - s0, 0, t - 1.0 / n], [p + s, 1, t], [p - s, 0, t]]: _im.surface_set_color(c); _im.surface_set_uv(Vector2(e[1], e[2])); _im.surface_add_vertex(e[0])
			p0 = p; s0 = s
	_im.surface_set_color(Color(0, 0, 0, 0)); for i in 3: _im.surface_add_vertex(Vector3.ZERO)
	_im.surface_end(); _tr = garde
## Mise au point d'un gros plan : deux voiles flous derrière le sujet. ouv = 0 : net partout, et plus rien à calculer.
static var _fl := []
static func flou(cam: Camera3D, mise := 1.5, ouv := 0.0) -> void:
	var on: bool = ouv > 0.01 and Etat.opt["qualite"] > 0
	if _fl.is_empty() or not is_instance_valid(_fl[0]):
		if not on: return
		_fl = []; for i in 2: var q := QuadMesh.new(); q.size = Vector2.ONE; var o := MeshInstance3D.new(); o.mesh = q; var m := ShaderMaterial.new(); m.shader = load("res://shaders/flou.gdshader"); m.render_priority = 126 + i; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; cam.add_child(o); _fl.append(o)
	for i in 2:
		var o: MeshInstance3D = _fl[i]; o.visible = on; if not on: continue
		if o.get_parent() != cam: o.reparent(cam, false)
		var d: float = mise * [1.35, 2.4][i] + 0.25; var h: float = 2.3 * d * tan(deg_to_rad(cam.fov) / 2); o.position = Vector3(0, 0, -d); o.rotation = Vector3.ZERO; o.scale = Vector3(h * 2.6, h, 1); o.material_override.set_shader_parameter("r", [0.006, 0.014][i] * ouv)
