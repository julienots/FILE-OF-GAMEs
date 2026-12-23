class_name Film extends Node3D
## Films joués dans le moteur : l'enfance, la chute du Zénith, la fin.
var c: Camera3D
var _l := []          # acteurs et décors du plan
var _neige: GPUParticles3D
var _av := {}
func _ready() -> void: c = Camera3D.new(); c.far = 2400; c.near = 0.05; add_child(c)
func _j() -> Jeu: return Jeu.moi
func _hud() -> Hud: return Jeu.moi.hud
func _sol(x: float, z: float) -> Vector3: return _j().monde.sol(Vector3(x, 0, z))
func act(n: String, p: Vector3, rot: float, clip := "idle", fus := false, lueur := Color(1, 0.48, 0.16)) -> Perso: var a := Perso.creer(n, lueur, fus); a.position = p; a.rotation.y = rot; a.force_clip = clip; a.proche = 90; add_child(a); _l.append(a); return a
func obj(n: String, p: Vector3, rot := 0.0, k := 1.0, col := Color(0.5, 0.5, 0.5)) -> MeshInstance3D: var o := Objets.noeud(n, col); o.position = p; o.rotation.y = rot; o.scale = Vector3.ONE * k; add_child(o); _l.append(o); return o
func lum(p: Vector3, col: Color, e := 3.0, r := 9.0) -> OmniLight3D: var l := OmniLight3D.new(); l.position = p; l.light_color = col; l.light_energy = e; l.omni_range = r; add_child(l); _l.append(l); return l
func net() -> void:
	for o in _l: if is_instance_valid(o): o.queue_free()
	_l.clear()
func heure(h: float, orage := 0.0) -> void: var m := _j().monde; m.heure = h; m.orage = orage; m.fige = true; m.regler(0, true)
func neige(b: bool) -> void:
	if b and _neige == null:
		_neige = GPUParticles3D.new(); _neige.amount = 900; _neige.lifetime = 6; _neige.preprocess = 6; var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(12, 4, 12); m.direction = Vector3(0.2, -1, 0.1); m.spread = 14; m.initial_velocity_min = 1.4; m.initial_velocity_max = 2.4; m.gravity = Vector3(0.1, -0.1, 0); m.turbulence_enabled = true; m.turbulence_noise_strength = 0.4; m.scale_min = 0.5; m.scale_max = 1.3; _neige.process_material = m
		var q := QuadMesh.new(); q.size = Vector2(0.075, 0.075); var t := StandardMaterial3D.new(); t.albedo_texture = load("res://tex/halo.png"); t.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; t.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; t.albedo_color = Color(0.92, 0.95, 1, 0.9); t.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; q.material = t; _neige.draw_pass_1 = q; _neige.visibility_aabb = AABB(Vector3.ONE * -30, Vector3.ONE * 60); add_child(_neige)
	if _neige: _neige.visible = b; _neige.emitting = b
func _process(_dt: float) -> void:
	if c.current: _j().monde.suivre()
	if _neige and _neige.visible: _neige.global_position = c.global_position + Vector3(0, 5, 0)
## Éclairage de portrait : une source principale du côté cam, un liseré derrière.
func portrait(p: Vector3, cam_: Vector3, chaud := Color(1, 0.80, 0.62), froid := Color(0.55, 0.70, 1.0), e := 1.6) -> void:
	var d := (cam_ - p).normalized(); var l := d.cross(Vector3.UP).normalized(); lum(p + d * 1.3 + l * 1.2 + Vector3.UP * 0.7, chaud, e, 3.6); lum(p - d * 1.1 - l * 0.8 + Vector3.UP * 0.9, froid, e * 1.7, 3.0)
func metal_(p: Vector3, m: Mesh, lu := 0.0) -> MeshInstance3D: var o := MeshInstance3D.new(); o.mesh = m; var t := StandardMaterial3D.new(); t.albedo_color = Color(0.62, 0.58, 0.52); t.metallic = 0.9; t.roughness = 0.32; t.emission_enabled = true; t.emission = Color(1, 0.42, 0.12); t.emission_energy_multiplier = lu; o.material_override = t; o.position = p; add_child(o); _l.append(o); return o
func eboulis(o: Vector3, n: int, larg: float, haut: float) -> void:
	var g := RandomNumberGenerator.new(); g.seed = 12; var no := FastNoiseLite.new(); no.frequency = 0.9; var mt := _mat("rock_detail", 0.6, Color(0.50, 0.45, 0.42))
	for i in n:
		var s2 := SphereMesh.new(); s2.radial_segments = 14; s2.rings = 8; s2.radius = 1; s2.height = 2; var a := s2.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; for k in v.size(): v[k] = v[k] * (0.78 + 0.45 * no.get_noise_3dv(v[k] * 1.4 + Vector3(i * 7, 0, 0)) + 0.12 * no.get_noise_3dv(v[k] * 5.0)) * Vector3(1.15, 0.85, 1.0)
		var st := SurfaceTool.new(); a[Mesh.ARRAY_VERTEX] = v; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); st.create_from(am, 0); st.generate_normals(); var m := MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = mt; var y := g.randf(); m.position = o + Vector3(g.randf_range(-larg, larg) * (1 - y * 0.35), y * haut, g.randf_range(-0.7, 0.7) + y * -0.8); m.scale = Vector3.ONE * g.randf_range(0.35, 0.85) * (1.15 - y * 0.4); m.rotation = Vector3(g.randf(), g.randf(), g.randf()) * 6; add_child(m); _l.append(m)
func saut() -> bool: return _hud().passer
## Un plan : la caméra glisse de a à b en regardant de ra à rb. f(t) est appelée à chaque image.
func plan(a: Vector3, b: Vector3, ra: Vector3, rb: Vector3, D: float, fov := 45.0, f := Callable(), doux := true, tremble := 0.0) -> void:
	c.make_current(); var t := 0.0; var g := randf() * 50; c.fov = fov
	while t < D and not saut():
		var dt := get_process_delta_time(); t += dt; var k := clampf(t / D, 0, 1); if doux: k = lerpf(k, smoothstep(0, 1, k), 0.6)
		var p := a.lerp(b, k); var r := ra.lerp(rb, k); var s := Vector3(sin(t * 0.9 + g), sin(t * 1.3 + g * 2), sin(t * 0.7)) * 0.012; var tr := tremble + _j().fx.secousse * 0.12; s += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * tr * 0.35; p += s; if p.y > -50: p.y = maxf(p.y, j_h(p) + 0.45)
		c.global_position = p; c.look_at(r + s * 0.6, Vector3.UP); FX.flou(c, p.distance_to(r), clampf((50.0 - fov) / 14.0, 0, 1) if p.distance_to(r) < 4.0 else 0.0); if f.is_valid(): f.call(t, dt)
		await get_tree().process_frame
	FX.flou(c)
func dire(id: String, qui: Perso = null) -> float:
	if saut(): return 0.0
	Son.dire(id); var d := Son.duree(id); if qui: qui.parle = d
	return d
func noir(d := 0.5) -> void:
	if saut(): return
	_hud().fondu(1.0, d); await _j().attendre(d + 0.05)
func jour_(d := 0.6) -> void: _hud().fondu(0.0, d)
func debut() -> void: var j := _j(); j.en_jeu = false; j.joueur.actif = false; j.joueur.suivi = false; j.joueur.visible = false; _hud().afficher(false); _hud().bandes(true); _hud().passer = false; j.monde.set_process(false); _av = {"amb": j.monde.env.ambient_light_energy}
func finir() -> void: net(); neige(false); Son.taire(); _j().monde.set_process(true); _j().monde.exterieur(); _hud().passer = false; _j().joueur.visible = true

func intro() -> void:
	var j := _j(); debut(); Son.mus("perte"); _hud().fondu(1.0, 0.01); await _film(); await noir(0.6); _hud().fondu(1.0, 0.01); finir(); await j.attendre(0.4)
func _film() -> void:
	# 1. Morne, la nuit
	heure(18.35); neige(true); Son.boucle("b_vent", 0.35); var v := _sol(-250, -762); var feu := lum(v + Vector3(0, 1.0, 0), Color(1, 0.55, 0.22), 3.0, 12); _feu(v)
	var mere := act("mere", v + Vector3(-1.5, 0, -0.9), -2.2 + PI * 0.0, "warm"); var enf := act("enfant", v + Vector3(1.0, 0, -1.35), PI * 0.80, "idle"); var lena := act("lena", v + Vector3(1.62, 0, -0.95), PI * 0.72, "idle"); mere.rotation.y = atan2(-1.5, -0.9) ; act("civil_a", v + Vector3(-7, 0, -8), 0.4, "idle_b"); act("civil_c", v + Vector3(-6, 0, -8.6), 2.6, "idle"); act("civil_b", v + Vector3(5.5, 0, -7), 3.4, "idle_b"); act("civil_d", v + Vector3(6.6, 0, -7.6), -1.2, "idle")
	enf.geste("l", Vector3(0.52, -0.85, 0.35), 60); lena.geste("r", Vector3(-0.45, -0.75, -0.30), 60)
	mere.regard = lena.position + Vector3.UP * 1.0
	var brule := func(t: float, _d: float):
		if is_instance_valid(feu): feu.light_energy = 2.6 + sin(t * 13) * 0.3 + sin(t * 29) * 0.25
		if randf() < 0.05: FX.gerbe("etincelles", v + Vector3(0, 0.4, 0), 0.12)
	jour_(2.4); await plan(v + Vector3(16, 17, 46), v + Vector3(9, 8, 26), v + Vector3(0, 4, -8), v + Vector3(0, 2, -4), 1.0 + 0.2 + dire("f01"), 42, brule); if saut(): return
	await plan(v + Vector3(4.6, 1.6, 4.4), v + Vector3(3.0, 1.45, 3.4), v + Vector3(0, 0.95, -1), v + Vector3(0.2, 0.95, -1.1), 0.8 + dire("f02"), 38, brule); if saut(): return
	lena.regard = enf.position + Vector3(0, 1.35, 0); enf.regard = lena.position + Vector3(0, 1.05, 0); var ct := (enf.position + lena.position) / 2 + Vector3(0, 1.02, 0); portrait(ct + Vector3(0, 0.15, 0), ct + Vector3(0.3, 0.1, 1.6), Color(1, 0.72, 0.45), Color(0.5, 0.62, 1.0), 1.3); await plan(ct + Vector3(0.45, 0.02, 1.75), ct + Vector3(0.25, 0.02, 1.45), ct, ct + Vector3(0.1, 0, 0), 0.6 + dire("f03", lena), 34, brule); if saut(): return
	await plan(ct + Vector3(-0.1, 0.12, 1.25), ct + Vector3(-0.12, 0.12, 1.12), ct + Vector3(-0.24, 0.12, 0), ct + Vector3(-0.24, 0.12, 0), 0.9 + dire("f04", enf), 32, brule); if saut(): return
	# Le secret : une pièce tourne au-dessus de sa paume, rien que pour elle
	var pm := CylinderMesh.new(); pm.top_radius = 0.028; pm.bottom_radius = 0.028; pm.height = 0.005; pm.radial_segments = 28; var piece := metal_(ct, pm, 0.5); enf.geste("l", Vector3(0.62, -0.62, 0.50), 12); lena.geste("r", Vector3(-0.3, -1, 0.1), 0.1); lena.force_clip = "idle"; var lp := lum(ct, Color(1, 0.6, 0.3), 0.0, 1.6); var sec := func(t: float, d_: float):
		brule.call(t, d_); var mn := enf.main_("l") + Vector3(0, 0.10 + smoothstep(0.3, 1.6, t) * 0.13 + sin(t * 2.1) * 0.012, 0); piece.position = mn; piece.rotation = Vector3(PI / 2 + sin(t * 1.3) * 0.3, t * 5.0, 0); lp.position = mn + Vector3(0, 0.05, 0.1); lp.light_energy = smoothstep(0.2, 1.4, t) * 0.8; enf.regard = mn; lena.regard = mn
	Son.la("saisir", ct, -14, 1.8); await plan(ct + Vector3(0.05, 0.22, 1.75), ct + Vector3(0.10, 0.16, 1.45), ct + Vector3(0.0, 0.10, 0.1), ct + Vector3(0.02, 0.12, 0.15), 3.8, 36, sec); if saut(): return
	piece.visible = false; lp.light_energy = 0
	# 2. La rafle
	Son.mus("combat"); Son.boucle("b_moteur", 0.5); var bl := []; for i in 2: var o := obj("blinde", _sol(-250 + i * 5.0 - 2, -716 + i * 8), 0.0, 1, Color(0.62, 0.62, 0.6)); var t := obj("tourelle", Vector3.ZERO); _l.erase(t); t.reparent(o, false); t.position = Vector3(0, 1.72, 0.3); bl.append(o)
	var sol := []; for i in 6: sol.append(act("soldat", _sol(-256 + (i % 3) * 6.0, -722 + (i / 3) * 3), 0.0, "walk_rifle", true))
	var ph := lum(v + Vector3(2, 2.2, 40), Color(0.9, 0.95, 1), 2.6, 26); var av := func(t: float, dt: float):
		brule.call(t, dt); for o in bl: o.position.z -= 5.5 * dt; o.position.y = j_h(o.position); o.position.z = maxf(o.position.z, -748)
		for s in sol: s.position.z = maxf(s.position.z - 1.5 * dt, -751); s.position.y = j_h(s.position); if s.position.z <= -750.9: s.force_clip = "aim"
		ph.position.z = bl[0].position.z - 5
	Son.joue("sirene", -10); await plan(v + Vector3(-3.4, 0.55, 5.5), v + Vector3(-2.4, 0.7, 4.5), v + Vector3(1.5, 1.7, 40), v + Vector3(1, 1.5, 26), 0.5 + dire("f05"), 48, av, true, 0.02); if saut(): return
	mere.force_clip = "protege"; mere.regard = enf.position + Vector3(0, 1.2, 0); portrait(v + Vector3(0.5, 1.45, -2.0), v + Vector3(-0.7, 1.3, 0.3), Color(0.85, 0.92, 1.0), Color(1.0, 0.55, 0.3), 1.5); enf.geste("l", Vector3(0.52, -0.85, 0.35), 30); mere.position = v + Vector3(0.35, 0, -2.2); mere.rotation.y = atan2(-0.9, -1.0); lena.force_clip = "cry"; enf.regard = mere.position + Vector3(0, 1.5, 0); var m := v + Vector3(0.8, 1.2, -1.6); await plan(m + Vector3(-1.5, 0.1, 1.9), m + Vector3(-1.1, 0.12, 1.5), m, m + Vector3(-0.1, 0.1, 0), 0.7 + dire("f06", mere), 36, av); if saut(): return
	await noir(0.5); net(); Son.boucle("b_moteur", 0.0)
	# 3. Le train
	heure(9.0, 0.7); Son.mus("perte"); Son.boucle("train", 0.6); var tr := []; var z0 := -668.0; var yv := _viaduc(-330.0, -860.0, -672.0); var fx := func(i: int, t: float) -> Vector3: var z := z0 + i * 10.2 - t * 15.0; return Vector3(-330.0, yv, z)
	for i in 7: tr.append(obj("loco" if i == 0 else "wagon", Vector3.ZERO))
	var roule := func(t: float, _d: float):
		for i in 7: var a: Vector3 = fx.call(i, t); var b: Vector3 = fx.call(i, t + 0.4); tr[i].position = a + Vector3(0, sin(t * 9 + i * 2) * 0.03, 0); if a.distance_to(b) > 0.1: tr[i].look_at(b, Vector3.UP)
		if randf() < 0.25: FX.gerbe("fumee", tr[0].position + Vector3(0, 5, -3), 0.8)
		if randf() < 0.3: FX.gerbe("neige", tr[randi() % 7].position + Vector3(randf_range(-2, 2), 0.3, 0), 0.7)
	var d7 := 0.8 + dire("f07"); jour_(0.8); var q := Vector3(-330, yv, -712); await plan(q + Vector3(15, 1.2, -6), q + Vector3(19, 3.4, -14), q + Vector3(0, 1.8, 22), q + Vector3(0, 1.6, -4), d7, 50, roule, true, 0.01); if saut(): return
	net(); var ow := Vector3(0, -340, 0); j_monde().interieur(Color(0.42, 0.50, 0.66), 0.75); neige(false); _cellule(ow); var mw := act("mere", ow + Vector3(0.25, 0, -0.75), PI + 0.2, "genou"); var ew := act("enfant", ow + Vector3(-0.42, 0, -0.35), PI + 0.55, "cower"); var lw := act("lena", ow + Vector3(0.62, 0, -0.18), PI - 0.45, "cower"); act("civil_b", ow + Vector3(-1.45, 0, -1.2), PI * 0.9, "cower"); act("civil_d", ow + Vector3(1.45, 0, -1.35), PI * 1.1, "cower"); mw.regard = lw.position + Vector3.UP * 0.6; ew.regard = mw.position + Vector3.UP * 0.9; var ra := []; for i in 3: ra.append(lum(ow, Color(0.80, 0.90, 1.0), 2.2, 3.4))
	lum(ow + Vector3(0.9, 1.6, 1.5), Color(0.62, 0.74, 1.0), 1.3, 4.5); lum(ow + Vector3(1.5, 2.2, -0.9), Color(0.62, 0.74, 1.0), 1.4, 3.5); await plan(ow + Vector3(-1.1, 0.95, 1.75), ow + Vector3(-0.6, 0.85, 1.45), ow + Vector3(0.05, 0.62, -0.6), ow + Vector3(0.1, 0.66, -0.6), 3.8, 44, func(t, _d): for i in 3: ra[i].position = ow + Vector3(-1.7, 1.5, fposmod(t * 5.5 + i * 1.6, 4.8) - 2.4), true, 0.012); if saut(): return
	await noir(0.5); net(); j_monde().exterieur(); neige(true); Son.boucle("train", 0.0)
	# 4. Puits 9
	heure(8.0, 0.8); var file := []; for i in 14: file.append(act(["civil_a", "civil_b", "civil_c", "civil_d"][i % 4], _sol(-478 - i * 1.7, -548 - (i % 2) * 1.3 - i * 0.6), PI * 0.42, "walk_worry"))
	for i in 5: act("soldat", _sol(-482 - i * 6, -541 - i * 2.4), PI * 0.42 + PI / 2 * 0.0 - 1.4, "carry_rifle", true)
	for z in [Vector2(-575, -606), Vector2(-575, -512), Vector2(-466, -508), Vector2(-500, -535)]: obj("mirador", _sol(z.x, z.y))
	var marche := func(_t: float, dt: float): for a in file: a.position += Vector3(-0.92, 0, -0.34) * 0.85 * dt; a.position.y = j_h(a.position)
	jour_(0.8); var p9 := _sol(-500, -556); var d8 := 0.8 + dire("f08"); await plan(_sol(-446, -528) + Vector3(0, 11, 0), _sol(-456, -533) + Vector3(0, 6, 0), p9 + Vector3(0, 6, 0), p9 + Vector3(0, 3, 0), d8 * 0.5, 48, marche); if saut(): return
	var tete: Vector3 = file[2].position; await plan(tete + Vector3(-1.2, 0.5, 4.6), tete + Vector3(-3.4, 1.1, 4.0), tete + Vector3(-1.6, 1.25, 0), tete + Vector3(-4.6, 1.3, -1.2), d8 * 0.5, 40, marche); if saut(): return
	var va := _sol(-508, -552); var vael := act("vael", va, -0.5 + PI, "idle"); var e2 := act("enfant", va + Vector3(1.9, 0, 2.6), 0.3, "worry"); act("soldat", va + Vector3(-1.4, 0, -0.9), PI - 0.3, "carry_rifle", true); act("soldat", va + Vector3(1.3, 0, -1.1), PI - 0.6, "carry_rifle", true); vael.regard = e2.position + Vector3(0, 1.2, 0)
	var dv := vael.global_basis * Vector3.FORWARD; portrait(va + Vector3(0, 1.66, 0), va + dv * 1.7 + Vector3(0, 1.6, 0), Color(0.95, 0.96, 1.0), Color(0.8, 0.88, 1.0), 1.3); await plan(va + dv * 1.7 + Vector3(-0.35, 1.45, 0), va + dv * 1.25 + Vector3(-0.2, 1.62, 0), va + Vector3(0, 1.62, 0), va + Vector3(0, 1.68, 0), 0.7 + dire("f09", vael), 34); if saut(): return
	var me := va + Vector3(3.6, 0, 5.2); var m2 := act("mere", me, 0.3, "tend"); var s1 := act("soldat", me + Vector3(-0.62, 0, 0.45), 0.15, "aim"); var s2 := act("soldat", me + Vector3(0.62, 0, 0.45), 0.45, "aim"); for s in [s1, s2]: s.fusil = false; s.saisit = true; s.force_clip = "idle"
	m2.regard = e2.position + Vector3(0, 1.2, 0); e2.rotation.y = PI + 0.3; e2.force_clip = "retenu"; var s3 := act("soldat", e2.position + Vector3(0.05, 0, -0.42), PI + 0.3, "idle"); s3.fusil = false; s3.saisit = true; portrait(me + Vector3(0, 1.45, 0), me + Vector3(0, 1.4, -2.2), Color(0.95, 0.95, 1.0), Color(0.7, 0.8, 1.0), 1.4); await plan(me + Vector3(-0.2, 1.35, -2.5), me + Vector3(-0.1, 1.4, -1.9), me + Vector3(0, 1.3, 0), me + Vector3(0, 1.42, 0), 0.6 + dire("f10", m2), 40, func(t, _d): for q2 in [[s1, "r", 1.0], [s2, "l", -1.0]]: q2[0].geste(q2[1], me + Vector3(0, 1.25, 0) - q2[0].centre_(), 0.3); m2.parle = 0.2, true, 0.02); if saut(): return
	var pe := e2.position; e2.regard = me + Vector3(0, 1.4, 0); portrait(pe + Vector3(0, 1.2, 0), pe + Vector3(0.2, 1.2, 2.0), Color(0.95, 0.95, 1.0), Color(0.7, 0.8, 1.0), 1.4); await plan(pe + Vector3(0.25, 1.05, 2.1), pe + Vector3(0.45, 1.05, 3.1), pe + Vector3(0, 1.1, 0), pe + Vector3(0, 1.05, 0), 2.6, 38, func(_t, d_): s3.geste("l", Vector3(-0.12, -0.42, 0.42), 0.3); s3.geste("r", Vector3(0.0, -0.36, 0.44), 0.3); e2.position.z -= 0.35 * d_; s3.position.z -= 0.35 * d_, true, 0.015); if saut(): return
	await noir(0.6); net(); neige(false); Son.boucle("b_vent", 0.0)
	await _fin_intro()
func _fin_intro() -> void:
	# 5. La mine
	var o := Vector3(0, -300, 0); _mine(o); var mo := j_monde(); mo.interieur(Color(0.42, 0.44, 0.56), 1.15)
	var l1 := lum(o + Vector3(-1.4, 2.4, 2), Color(1, 0.66, 0.36), 5.0, 13); var l2 := lum(o + Vector3(1.3, 2.4, -9), Color(1, 0.66, 0.36), 5.0, 13); var l3 := lum(o + Vector3(-1.2, 2.4, -20), Color(1, 0.66, 0.36), 5.0, 12)
	var en := act("enfant", o + Vector3(0.1, 0, 0.3), 0.0, "walk_worry"); var le := act("lena", o + Vector3(-0.7, 0, -13), PI, "worry"); var ma := act("mere", o + Vector3(0.6, 0, -13.8), PI, "worry"); var ou := []; for i in 5: ou.append(act(["civil_a", "civil_b", "civil_d", "civil_c", "civil_a"][i], o + Vector3([-1.3, 1.2, -1.1, 1.3, 0.8][i], 0, -2.5 - i * 1.7), [1.2, -1.2, 0.6, -0.9, 0.2][i], ["sweep", "idle", "sweep", "worry", "sweep"][i]))
	jour_(1.0); await plan(o + Vector3(0.9, 1.5, 6.5), o + Vector3(0.5, 1.4, 4.0), o + Vector3(0, 1.3, -6), o + Vector3(0, 1.3, -8), 0.6 + dire("f11"), 52, func(_t, dt): en.position.z -= 0.55 * dt); if saut(): return
	Son.joue("lourd", 6, 0.4); Son.joue("tonnerre", 2, 0.6); FX.secouer(1.0); en.force_clip = "startle"; for i in 5: FX.gerbe("poussiere", o + Vector3(randf_range(-1.5, 1.5), 2.9, -i * 4), 1.0); FX.gerbe("debris", o + Vector3(randf_range(-1, 1), 3.0, -i * 4), 0.16)
	for w in ou: w.force_clip = "cower"
	le.force_clip = "scream"; le.regard = en.position; await plan(o + Vector3(-0.35, 1.15, -10.4), o + Vector3(-0.45, 1.1, -11.4), o + Vector3(-0.68, 1.0, -13), o + Vector3(-0.7, 0.98, -13), 0.5 + dire("f12", le), 38, func(_t, _d): FX.secouer(0.35); if randf() < 0.12: FX.gerbe("poussiere", o + Vector3(randf_range(-1.6, 1.6), 3, randf_range(-14, -6)), 0.6), true, 0.02); if saut(): return
	en.position = o + Vector3(0, 0, -3); en.rotation.y = 0; en.force_clip = "idle"; for w in ou: w.position = o + Vector3(w.position.x * 0.8, 0, w.position.z + 2.2); w.force_clip = "run"; w.rotation.y = PI
	var ar := func(a: float) -> Vector3: return en.position + Vector3(sin(a) * 2.6, 0.95 + 0.25 * sin(a), cos(a) * 2.2)
	var D := 1.0 + dire("f13", en); Son.boucle("b_magnetisme", 0.8); Son.mus("zenith"); var tient := func(t: float, dt: float):
		en.force_clip = "leve_tient"; FX.secouer(0.28); l1.light_color = Color(1, 0.5, 0.2); l1.light_energy = 5.5 + sin(t * 20) * 0.5; l1.position = en.position + Vector3(0, 2.0, 0.6)
		for m3 in _etais: m3.set_shader_parameter("emprise", minf(1.6, 0.5 + t * 0.5) + 0.3 * sin(t * 15))
		for h in ["l", "r"]: if randf() < 0.75: var z := -3.0 - randi_range(-1, 2) * 3.0; FX.trait_(en.main_(h), o + Vector3((-1.75 if h == "l" else 1.75), randf_range(2.0, 3.2), z), Color(1, 0.45, 0.14), 0.045, 0.08, 0.0, 0.5)
		if randf() < 0.1: FX.gerbe("poussiere", o + Vector3(randf_range(-1.6, 1.6), 3, randf_range(-8, 1)), 0.6)
		for w in ou: w.position.z += 3.4 * dt; w.vit = 3
	await plan(ar.call(0.9), ar.call(0.35), en.position + Vector3(0, 1.35, 0), en.position + Vector3(0, 1.4, 0), D, 50, tient, true, 0.03); if saut(): return
	await plan(en.position + Vector3(-1.5, 0.6, -2.6), en.position + Vector3(-0.8, 0.9, -2.0), en.position + Vector3(0, 1.45, 0), en.position + Vector3(0, 1.3, 0), 0.4 + dire("f14"), 46, tient, true, 0.02); if saut(): return
	Son.mus("perte"); Son.boucle("b_magnetisme", 0.2); var f15 := dire("f15"); await plan(o + Vector3(0.25, 1.25, -5.5), o + Vector3(0.1, 1.2, -7.5), o + Vector3(-0.1, 1.05, -13.5), o + Vector3(-0.1, 1.05, -13.5), f15 * 0.75, 40, func(t, d_): tient.call(t, d_); le.force_clip = "idle"; ma.force_clip = "idle"; ma.position = o + Vector3(-0.15, 0, -13.5); le.geste("r", en.position - le.position, 0.3); l3.light_energy = 2.2 + sin(t * 30) * 0.8); if saut(): return
	l3.light_energy = 0; Son.joue("explosion", 6, 0.5); FX.secouer(1.0); for i in 6: FX.gerbe("poussiere", o + Vector3(randf_range(-1.5, 1.5), 1.5, -9.5 + randf() * 2), 1.8); FX.gerbe("debris", o + Vector3(0, 3, -9), 0.4)
	await plan(o + Vector3(0.1, 1.2, -7.0), o + Vector3(0.1, 1.15, -6.4), o + Vector3(-0.1, 1.05, -13.5), o + Vector3(-0.1, 1.0, -13.5), 0.9, 40, Callable(), true, 0.05); if saut(): return
	await noir(0.25); Son.boucle("b_magnetisme", 0.0); eboulis(o + Vector3(0, 0.1, -9.6), 34, 1.9, 2.9); eboulis(o + Vector3(0, 0, -8.6), 9, 1.7, 0.5); for w in ou: w.visible = false
	le.visible = false; ma.visible = false; _wag.visible = false; en.position = o + Vector3(0.05, 0, -7.0); en.rotation.y = 0.0; en.force_clip = "genou"; l1.position = o + Vector3(1.2, 2.2, -4.4); l1.light_color = Color(0.70, 0.80, 1.0); l1.light_energy = 2.2; l2.position = o + Vector3(-1.3, 0.8, -7.6); l2.light_color = Color(1, 0.55, 0.28); l2.light_energy = 0.8; for m3 in _etais: m3.set_shader_parameter("emprise", 0.0)
	var bx := BoxMesh.new(); bx.size = Vector3(0.018, 0.018, 0.26); var cl := CylinderMesh.new(); cl.top_radius = 0.012; cl.bottom_radius = 0.004; cl.height = 0.15; var fers := []; for i in 34: var an := i * 2.4; var rr := 0.7 + (i % 7) * 0.22; fers.append([metal_(o + Vector3(cos(an) * rr, 0.06, -6.9 + sin(an) * rr), bx if i % 3 == 0 else cl), Vector3(randf(), randf(), randf()) * 6, 0.5 + 1.7 * fmod(i * 0.37, 1.0)])
	Son.mus("perte"); await _j().attendre(0.6); jour_(1.2); await plan(o + Vector3(-1.2, 0.75, -4.4), o + Vector3(-0.75, 0.70, -5.2), o + Vector3(0, 0.75, -7.2), o + Vector3(0, 0.80, -7.2), 3.6, 40, func(_t, _d): if randf() < 0.06: FX.gerbe("poussiere", o + Vector3(randf_range(-1, 1), 2.8, -8), 0.5)); if saut(): return
	en.force_clip = "genou_cri"; en.rotation.y = PI * 0.88; portrait(en.position + Vector3(0, 0.9, 0), en.position + Vector3(-0.3, 1.0, 1.6), Color(0.80, 0.86, 1.0), Color(1.0, 0.5, 0.22), 1.3); Son.boucle("b_magnetisme", 0.9); Son.joue("onde", 2, 0.55); Son.joue("lourd", 2, 0.5); await plan(o + Vector3(-0.25, 0.60, -5.35), o + Vector3(-0.85, 1.05, -3.7), o + Vector3(0.02, 0.92, -7.0), o + Vector3(0.05, 1.15, -7.2), 3.8, 46, func(t, d_):
		var k := smoothstep(0.1, 2.6, t); FX.secouer(0.2 + 0.4 * k); l2.light_energy = 0.8 + 5.0 * k + sin(t * 24) * 0.5; l2.position = en.position + Vector3(0, 1.2, 0.2)
		for q in fers: q[0].position.y = o.y + 0.06 + q[2] * k + sin(t * 9 + q[2] * 20) * 0.02 * k; q[0].rotation += q[1] * d_ * k * 0.5; q[0].material_override.emission_energy_multiplier = 2.2 * k
		for m3 in _etais: m3.set_shader_parameter("emprise", 1.6 * k + 0.4 * sin(t * 18) * k)
		if randf() < 0.5: FX.trait_(en.centre_() - Vector3(0, 0.4, 0), fers[randi() % fers.size()][0].position, Color(1, 0.45, 0.14), 0.03, 0.08, 0.0, 0.6)
		if randf() < 0.2: FX.gerbe("poussiere", o + Vector3(randf_range(-1.6, 1.6), 3, randf_range(-9, -4)), 0.7), true, 0.03); if saut(): return
	Son.joue("explosion", 4, 0.45); _hud().flash(1.0); Son.boucle("b_magnetisme", 0.0); await noir(0.12); net(); _etais.clear(); mo.exterieur(); await _j().attendre(1.3)
	# 6. Vael
	heure(17.6, 0.7); neige(true); Son.boucle("b_vent", 0.4); var n := _sol(-506, -560); var ge := act("enfant", n, 0.0, "genou"); var v2 := act("vael", n + Vector3(0.5, 0, -2.1), PI + 0.15, "idle_b"); v2.regard = n + Vector3.UP * 0.7; act("soldat", n + Vector3(-1.4, 0, -1.4), PI - 0.8, "aim", true); act("soldat", n + Vector3(2.0, 0, -0.9), PI + 1.1, "aim", true); ge.rotation.y = 0.1
	portrait(n + Vector3(0.5, 1.6, -2.1), n + Vector3(-0.8, 1.4, 1.2), Color(0.95, 0.90, 0.88), Color(1.0, 0.6, 0.4), 1.6); jour_(0.7); await plan(n + Vector3(-1.5, 0.75, 2.9), n + Vector3(-1.15, 0.85, 2.4), n + Vector3(0.2, 0.85, -1.2), n + Vector3(0.3, 1.0, -1.6), 0.7 + dire("f16", v2), 40); if saut(): return
	await noir(0.7); net(); neige(false)
	# 7. La cellule en bois
	mo.interieur(Color(0.36, 0.42, 0.58), 0.8); Son.boucle("b_vent", 0.16); _cellule(o); lum(o + Vector3(-1.2, 2.3, -0.4), Color(0.62, 0.76, 1.0), 5.0, 8.0); var is_ := act("evade", o + Vector3(0.2, 0, -0.5), PI + 0.4, "genou"); lum(o + Vector3(1.4, 1.3, 1.2), Color(0.55, 0.62, 0.85), 0.7, 3.5); is_.regard = o + Vector3(1.75, 1.35, 0.6)
	jour_(1.2); await plan(o + Vector3(-1.6, 1.8, 1.9), o + Vector3(-1.1, 1.55, 1.7), o + Vector3(0.2, 0.75, -0.5), o + Vector3(0.25, 0.85, -0.4), 0.6 + dire("f17"), 44); if saut(): return
	is_.force_clip = "idle"; is_.position = o + Vector3(0.1, 0, -0.2); is_.rotation.y = -PI * 0.72; var clou := Node3D.new(); var cm := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.0062; cy.bottom_radius = 0.0022; cy.height = 0.13; cy.radial_segments = 10; cm.mesh = cy; var te := MeshInstance3D.new(); var tc := CylinderMesh.new(); tc.top_radius = 0.0135; tc.bottom_radius = 0.0145; tc.height = 0.005; te.mesh = tc; te.position.y = 0.066; var ma2 := StandardMaterial3D.new(); ma2.albedo_color = Color(0.3, 0.25, 0.22); ma2.metallic = 0.8; ma2.roughness = 0.45; ma2.emission_enabled = true; ma2.emission = Color(1, 0.4, 0.1); ma2.emission_energy_multiplier = 0.2; cm.material_override = ma2; te.material_override = ma2; clou.add_child(cm); clou.add_child(te); add_child(clou); _l.append(clou)
	var mur := o + Vector3(1.93, 1.42, 0.55); clou.position = mur; clou.rotation = Vector3(0, 0, -PI / 2); Son.boucle("b_magnetisme", 0.5); var but := is_.position + Vector3(0.62, 1.38, 0.42); await plan(mur + Vector3(-0.55, 0.05, 0.42), mur + Vector3(-0.72, 0.04, 0.36), mur, mur + Vector3(-0.25, 0, 0), 2.6, 30, func(t, _d):
		clou.position = mur + Vector3(-smoothstep(0.7, 2.6, t) * 0.32 + (sin(t * 60) * 0.004 if t < 1.2 else 0.0), 0, 0); ma2.emission_energy_multiplier = 0.03 + smoothstep(0.5, 2.6, t) * 0.35; if t < 1.2 and randf() < 0.3: Son.la("eclat", mur, -18, 1.6)); if saut(): return
	is_.force_clip = "tient_boucle"; var tetq := is_.position + Vector3(0, 1.66, 0); but = tetq + Vector3(0.40, -0.10, 0.26); is_.regard = but; portrait(tetq, tetq + Vector3(0.8, 0.1, 1.1), Color(0.75, 0.84, 1.0), Color(0.5, 0.65, 1.0), 1.2); var lc := lum(but, Color(1, 0.5, 0.2), 0.9, 1.5); lc.position = but + Vector3(0, 0.05, 0.05); var dep := clou.position; await plan(tetq + Vector3(0.95, -0.02, 1.25), tetq + Vector3(0.62, 0.0, 0.86), tetq + Vector3(0.12, -0.10, 0.08), tetq + Vector3(0.10, -0.06, 0.05), 1.4 + dire("f18", is_), 36, func(t, d2): clou.position = dep.lerp(but, smoothstep(0, 1.1, t)); clou.rotation += Vector3(1.2, 3.4, 0.6) * d2; ma2.emission_energy_multiplier = 0.5 + sin(t * 9) * 0.12); if saut(): return
	var cible_ := o + Vector3(-1.95, 1.3, 0.4); var p0 := clou.position; Son.joue("lancer", 4, 1.4); await plan(tetq + Vector3(0.5, 0.25, 0.9), tetq + Vector3(0.1, 0.1, 0.9), p0, cible_, 0.42, 58, func(t, _d): var kk := clampf(t / 0.36, 0, 1); clou.position = p0.lerp(cible_, kk * kk); clou.look_at(cible_ + Vector3(0.001, 0, 0)); clou.rotate_object_local(Vector3.RIGHT, -PI / 2); FX.trait_(p0, clou.position, Color(1, 0.5, 0.18), 0.05, 0.12), false, 0.05)
	Son.boucle("b_magnetisme", 0.0); Son.joue("explosion", 4, 0.8); _hud().flash(0.9); await noir(0.08); _hud().bandeau("ISKAR", "LE RÈGNE DU FER"); await _j().attendre(3.4)
var _etais := []
var _wag: MeshInstance3D
## Viaduc d'acier droit : pose la voie au-dessus du relief et rend sa hauteur.
func _viaduc(x: float, z1: float, z2: float) -> float:
	var y := -99.0; var z := z1
	while z <= z2 - 8: y = maxf(y, maxf(j_h(Vector3(x - 3, 0, z)), j_h(Vector3(x + 3, 0, z)))); z += 4
	y += 1.6; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bo := func(a: Vector3, b: Vector3, w: float, h2: float): var m := BoxMesh.new(); m.size = Vector3(w, h2, a.distance_to(b)); st.append_from(m, 0, Transform3D(Basis.looking_at(b - a, Vector3.UP if absf((b - a).normalized().y) < 0.9 else Vector3.BACK), (a + b) / 2))
	for q in [-1.9, 1.9]: bo.call(Vector3(x + q, y - 0.75, z1), Vector3(x + q, y - 0.75, z2), 0.28, 0.9)
	for q in [-0.72, 0.72]: bo.call(Vector3(x + q, y - 0.06, z1), Vector3(x + q, y - 0.06, z2), 0.09, 0.12)
	z = z1
	while z < z2: bo.call(Vector3(x - 2.1, y - 0.2, z), Vector3(x + 2.1, y - 0.2, z), 0.26, 0.16); z += 0.9
	z = z1
	while z <= z2:
		for d in [-1.2, 1.2]:
			var hg := y - 1.1 - j_h(Vector3(x, 0, z + d)); if hg < 1.0: continue
			var e := 1.8 + hg * 0.14
			for q in [-1.0, 1.0]: bo.call(Vector3(x + q * 1.8, y - 1.1, z + d), Vector3(x + q * e, y - 2.6 - hg, z + d), 0.3, 0.3)
			var n := int(hg / 4.5) + 1
			for i in n: var a := float(i) / n; var b := float(i + 1) / n; bo.call(Vector3(x - lerpf(1.8, e, a), y - 1.1 - hg * a, z + d), Vector3(x + lerpf(1.8, e, b), y - 1.1 - hg * b, z + d), 0.13, 0.13); bo.call(Vector3(x + lerpf(1.8, e, a), y - 1.1 - hg * a, z + d), Vector3(x - lerpf(1.8, e, b), y - 1.1 - hg * b, z + d), 0.13, 0.13)
		z += 14
	var o := MeshInstance3D.new(); o.mesh = st.commit(); var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.16, 0.13, 0.12); mt.metallic = 0.4; mt.roughness = 0.75; o.material_override = mt; add_child(o); _l.append(o); return y
func _feu(p: Vector3) -> void:
	var mb := StandardMaterial3D.new(); mb.albedo_color = Color(0.13, 0.075, 0.045); mb.roughness = 0.95
	for i in 6: var o := MeshInstance3D.new(); var c2 := CylinderMesh.new(); c2.top_radius = 0.045; c2.bottom_radius = 0.065; c2.height = 0.85; c2.radial_segments = 9; o.mesh = c2; o.material_override = mb; var a := TAU * i / 6; o.position = p + Vector3(cos(a) * 0.22, 0.24, sin(a) * 0.22); o.rotation = Vector3(0, -a, 0); o.rotate_object_local(Vector3.BACK, 0.75); add_child(o); _l.append(o)
	var g := GPUParticles3D.new(); g.amount = 22; g.lifetime = 0.8; g.preprocess = 1; g.local_coords = false; var m: ParticleProcessMaterial = _j().fx._p["feu"][0].process_material.duplicate(); m.initial_velocity_min = 0.6; m.initial_velocity_max = 1.3; m.spread = 14; m.gravity = Vector3(0, 0.8, 0); m.scale_min = 0.35; m.scale_max = 0.7; m.emission_sphere_radius = 0.16; m.damping_min = 0; m.damping_max = 0.2; m.scale_curve = null
	var gr := Gradient.new(); gr.offsets = PackedFloat32Array([0, 0.25, 0.7, 1]); gr.colors = PackedColorArray([Color(1, 0.7, 0.3, 0), Color(1, 0.55, 0.16, 0.5), Color(0.9, 0.22, 0.04, 0.3), Color(0.3, 0.05, 0, 0)]); var gt := GradientTexture1D.new(); gt.gradient = gr; m.color_ramp = gt; g.process_material = m; g.draw_pass_1 = _j().fx._p["feu"][0].draw_pass_1; g.position = p + Vector3(0, 0.35, 0); add_child(g); _l.append(g)
func j_monde() -> Monde: return _j().monde
func j_h(p: Vector3) -> float: return _j().monde.h(p.x, p.z)
func _mat(t: String, k: float, col: Color, ro := 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_texture = load("res://tex/" + t + ".png"); m.albedo_color = col; m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * k; m.roughness = ro; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if t == "rock_detail": m.normal_enabled = true; m.normal_texture = load("res://tex/rock_normal.png"); m.normal_scale = 1.4
	return m
func _mine(o: Vector3) -> void:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var no := FastNoiseLite.new(); no.frequency = 0.45; var A := 26; var L := 60; s.set_smooth_group(0)
	for k in L + 1:
		for a in A + 1:
			var th := TAU * (a % A) / A; var d := Vector3(cos(th) * 2.35, sin(th) * 1.95 + 1.55, 0); var z := 9.0 - k * 0.55; var b := no.get_noise_3d(d.x, d.y, z) * 0.55 + no.get_noise_3d(d.x * 3, d.y * 3, z * 3) * 0.22; var p := d + Vector3(cos(th), sin(th), 0) * b; p.y = maxf(p.y, 0.0 + no.get_noise_2d(d.x * 4, z * 4) * 0.05); s.add_vertex(o + Vector3(p.x, p.y, z))
	for k in L: for a in A: var i := k * (A + 1) + a; for q in [i, i + 1, i + A + 2, i, i + A + 2, i + A + 1]: s.add_index(q)
	s.generate_normals(true); var m := MeshInstance3D.new(); m.mesh = s.commit(); m.material_override = _mat("rock_detail", 0.35, Color(0.55, 0.49, 0.45)); add_child(m); _l.append(m); _etais.clear()
	for zc in [8.9, -23.8]: var cap := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(7, 7); cap.mesh = qm; cap.position = o + Vector3(0, 1.5, zc); cap.material_override = _mat("rock_detail", 0.35, Color(0.2, 0.18, 0.17)); add_child(cap); _l.append(cap)
	for i in 9: var e := obj("etai", o + Vector3(0, 0, 4.5 - i * 3.0)); e.scale = Vector3(0.9, 1.0, 1.0); e.material_override = e.material_override.duplicate(); _etais.append(e.material_override)
	_wag = obj("wagonnet", o + Vector3(1.0, 0.05, -5.5), 0.1, 0.85); for x in [-0.42, 0.42]: var r := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.06, 0.08, 32); r.mesh = b; var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.2, 0.17, 0.15); mt.metallic = 0.7; mt.roughness = 0.5; r.material_override = mt; r.position = o + Vector3(1.0 + x, 0.05, -7); add_child(r); _l.append(r)
func _cellule(o: Vector3) -> void:
	var g := RandomNumberGenerator.new(); g.seed = 5
	var pl := func(p: Vector3, t: Vector3, c2: float): var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = t; m.mesh = b; var mt := _mat("rock_detail", 0.9, Color(0.30, 0.20, 0.13) * c2, 0.9); mt.uv1_scale = Vector3(6, 0.35, 6) if t.y > 1 else Vector3(0.35, 6, 6); m.material_override = mt; m.position = o + p; add_child(m); _l.append(m)
	for i in 16: var x := -2.0 + i * 0.26; pl.call(Vector3(x, 1.35, -1.9 + g.randf() * 0.03), Vector3(0.25, 2.8, 0.06), g.randf_range(0.7, 1.15)); pl.call(Vector3(x, 0.0 - 0.03, 0), Vector3(0.25, 0.05, 4.2), g.randf_range(0.6, 0.95)); pl.call(Vector3(x, 2.75, 0), Vector3(0.25, 0.05, 4.2), g.randf_range(0.5, 0.8)); pl.call(Vector3(2.0 + g.randf() * 0.03, 1.35, -1.9 + i * 0.26), Vector3(0.06, 2.8, 0.25), g.randf_range(0.7, 1.15)); if i not in [6, 7]: pl.call(Vector3(-2.0 + g.randf() * 0.03, 1.35, -1.9 + i * 0.26), Vector3(0.06, 2.8, 0.25), g.randf_range(0.7, 1.15))
	pl.call(Vector3(-1.3, 0.42, -1.45), Vector3(1.3, 0.08, 0.8), 1.0)

func zenith_vaincu(b: Array) -> void:
	var j := _j(); var jo := j.joueur; debut_leger(); var o := j.monde.sol(Vector3(0, 0, 0)); var P := [Vector3(0, 0, -2), Vector3(-3.6, 0, -3.4), Vector3(3.2, 0, -3.2), Vector3(5.8, 0, -1.2)]; for i in b.size(): if is_instance_valid(b[i]): b[i].global_position = j.monde.sol(o + P[i]); b[i].rotation.y = PI
	jo.global_position = o + Vector3(0, 2.6, 6.5); jo.vol = true; jo.p.mode = "vol"; jo.rotation.y = 0; jo.velocity = Vector3.ZERO; await get_tree().process_frame
	await plan(o + Vector3(-7, 1.2, 9), o + Vector3(-4, 1.6, 8.5), o + Vector3(0, 1.6, 0), o + Vector3(0, 1.8, 0), 0.6 + dire("z3", b[1].p), 50); var a: Vector3 = b[0].global_position; b[0].p.force_clip = "worry"; await plan(a + Vector3(0.7, 1.35, 2.0), a + Vector3(0.45, 1.5, 1.5), a + Vector3(0, 1.45, 0), a + Vector3(0, 1.55, 0), 0.8 + dire("z4", b[0].p), 36); jo.sans_eclats = true; var q := jo.global_position + Vector3(0, 1.6, 0); await plan(q + Vector3(-0.9, -0.5, -2.6), q + Vector3(-0.55, -0.25, -1.9), q, q, 1.0 + dire("z5", jo.p), 38); jo.sans_eclats = false; _hud().passer = false; j.monde.set_process(true); jo.visible = true
## Le masque se brise.
func lena(h: Heros) -> void:
	var j := _j(); var jo := j.joueur; debut_leger(); _hud().bandes(true); var o := j.monde.sol(h.global_position); if o.distance_to(j.monde.sol(Vector3(0, 0, 0))) > 70: o = j.monde.sol(Vector3(20, 0, 10))
	h.visible = false; var n := act("nox", o, PI, "genou", false, Color(1, 0.2, 0.1)); jo.global_position = o + Vector3(0, 0.1, 4.6); jo.vol = false; jo.p.mode = "sol"; jo.p.pench = 0; jo.p.roulis = 0; jo.velocity = Vector3.ZERO; jo.rotation.y = 0; jo.lacet = 0; jo.sans_eclats = true; jo.visible = true; jo.p.force_clip = ""; FX.fissure(o, 6.0, 1.0, 40.0); await get_tree().process_frame
	await plan(o + Vector3(3.6, 0.7, 5.4), o + Vector3(2.9, 0.9, 4.6), o + Vector3(0, 0.9, 1.6), o + Vector3(0, 0.9, 1.4), 2.4, 44)
	n.regard = o + Vector3(0, 4.4, 4); n.redresse = 1.0; Son.joue("verre", -2, 0.7); var bri := [false, null]; var te := o + Vector3(0, 1.02, 0.16)
	await plan(te + Vector3(0.95, -0.12, 1.75), te + Vector3(0.50, -0.10, 1.15), te + Vector3(0, -0.1, 0), te, 2.4, 34, func(t, _d):
		te = n.os_("head") + Vector3(0, 0.06, 0)
		if fmod(t, 0.4) < 0.03: FX.gerbe("etincelles", te + Vector3(0, 0, 0.12), 0.25)
		if t > 1.4 and not bri[0]:
			bri[0] = true; Son.joue("verre", 3, 0.8); Son.joue("impact", -4, 1.4); FX.gerbe("etincelles", te + Vector3(0, 0, 0.12), 0.8); FX.eclair_lum(te + Vector3(0, 0, 0.5), Color(1, 0.35, 0.15), 3, 5); var m := act("nox_nue", o, PI, "genou", false, Color(1, 0.3, 0.15)); m.regard = n.regard; m.redresse = 1.0; m._red = 1.0; m._rg = n._rg; bri[1] = m; n.visible = false)
	var l: Perso = bri[1] if bri[1] else act("nox_nue", o, PI, "genou"); l.redresse = 1.0; l._red = 1.0; l.regard = o + Vector3(0, 4.4, 4); n.visible = false; await get_tree().process_frame; te = l.os_("head") + Vector3(0, 0.06, 0); Son.mus("titre"); await plan(te + Vector3(0.42, -0.10, 1.05), te + Vector3(0.24, -0.06, 0.78), te, te + Vector3(0, 0.02, 0), 0.9 + dire("nx6", l), 32)
	var y := jo.global_position + Vector3(0, 1.72, 0); jo.p.regard = te; jo.p.force_clip = "tend"; await plan(y + Vector3(-0.75, -0.1, -1.7), y + Vector3(-0.5, -0.05, -1.25), y, y, 0.7 + dire("nx7", jo.p), 34)
	await plan(o + Vector3(-4.6, 0.5, 3.4), o + Vector3(-3.6, 0.7, 2.9), o + Vector3(0, 1.1, 1.8), o + Vector3(0, 1.1, 1.8), 1.6, 46)
	var T := Vector3(Monde.TOUR.x, 0, Monde.TOUR.y); T.y = j.monde.h(T.x, T.z); var dt_ := (T - o).normalized(); jo.p.regard = Vector3.INF; var D8 := dire("nx8"); await plan(o - dt_ * 7 + Vector3(2, 0.9, 2), o - dt_ * 4 + Vector3(1.4, 1.5, 1.4), T + Vector3(0, 90, 0), T + Vector3(0, 165, 0), D8 * 0.5, 50)
	await plan(o + dt_ * 13 + Vector3(0, 15, 0), o + dt_ * 9 + Vector3(0, 11, 0), o + Vector3(0, 0.8, 2.3), o + Vector3(0, 0.8, 2.3), D8 * 0.5 + 0.5, 42)
	jo.p.force_clip = ""; await plan(y + Vector3(0.6, -0.35, -1.6), y + Vector3(0.4, -0.25, -1.15), y, y + Vector3(0, 0.02, 0), 0.6 + dire("nx9", jo.p), 34); net(); jo.sans_eclats = false; _hud().passer = false; j.monde.set_process(true); jo.visible = true
	var la := Perso.creer("nox_nue", Color(1, 0.3, 0.15)); la.position = o; la.rotation.y = PI; la.force_clip = "genou"; la.redresse = 1.0; la.regard = o + Vector3(0, 4.4, 4); la.name = "Lena"; j.scene.add_child(la)
func debut_leger() -> void: var j := _j(); j.joueur.actif = false; j.joueur.suivi = false; j.joueur.dep = Vector2.ZERO; j.joueur.tient_eclats = false; j.joueur.veut_bouclier = false; _hud().afficher(false); _hud().bandes(true); _hud().passer = false
func chute() -> void:
	var j := _j(); var jo := j.joueur; debut_leger(); var T := Vector3(Monde.TOUR.x, 0, Monde.TOUR.y); T.y = j.monde.h(T.x, T.z); jo.global_position = T + Vector3(-30, 60, 100); jo.vol = true; jo.p.mode = "vol"; jo.velocity = Vector3.ZERO; jo.p.pench = 0; var vd := T - jo.global_position; jo.rotation.y = atan2(-vd.x, -vd.z); jo.lacet = jo.rotation.y; await get_tree().process_frame; Son.mus("perte")
	var q := jo.global_position + Vector3(0, 1.55, 0); var f := Vector3(vd.x, 0, vd.z).normalized(); await plan(q + f * 2.6 + Vector3(0.4, -0.5, 0), q + f * 2.0 + Vector3(0.3, -0.35, 0), q, q + Vector3(0, 0.1, 0), 0.6 + dire("z7", jo.p), 40, func(_t, _d): jo.p.geste("r", Vector3.UP + f * 0.2, 0.4))
	var va := T + Vector3(-12, 97.3, 17.5); var ve := act("vael", va, atan2(12, -17.5) + PI * 0.0, "panic"); ve.rotation.y = atan2(12.0, -17.5); ve.regard = va + Vector3(-60, 160, 60); var dv := ve.global_basis * Vector3.FORWARD; Son.joue("meteore", 4); var s := obj("satellite", T + Vector3(-160, 480, 160), 0.4, 1.6, Color(0.7, 0.7, 0.7))
	await plan(va + dv * 2.5 + Vector3(0.5, 1.35, 0), va + dv * 1.8 + Vector3(0.35, 1.6, 0), va + Vector3(0, 1.74, 0), va + Vector3(0, 1.84, 0), 0.5 + dire("z8", ve), 40)
	var a := T + Vector3(480, 640, -300); var b := T + Vector3(0, 120, 0); Son.mus("zenith"); FX.trainee(s, 26.0); await plan(T + Vector3(-120, 12, 150), T + Vector3(-112, 10, 142), T + Vector3(90, 190, -40), T + Vector3(10, 118, 0), 2.6, 60, func(t, _d): var k := pow(clampf(t / 2.6, 0, 1), 1.6); s.position = a.lerp(b, k); s.rotation += Vector3(0.03, 0.02, 0.04); var v := (b - a).normalized(); FX.trait_(s.position - v * 90, s.position, Color(1, 0.45, 0.12), 9.0, 0.09); FX.trait_(s.position - v * 140, s.position, Color(1, 0.75, 0.4), 3.5, 0.1); pass; FX.secouer(0.2 + 0.5 * k))
	net(); j.impact_geant(b, 24, 100); _hud().flash(0.7); FX.explosion(b + Vector3(-17, 0, 21), 80); FX.explosion(b + Vector3(-19, -42, 23), 60); for x in j.monde.batiments: if x["g"] == 13: x["chute"] = 0.0; x["corps"].queue_free()
	j._ecroule(j.monde.batiments[0]); await plan(T + Vector3(-112, 10, 142), T + Vector3(-125, 16, 165), T + Vector3(0, 100, 0), T + Vector3(0, 30, 0), 5.6, 60, func(t, _d): FX.secouer(0.5); for i2 in 2: if randf() < 6.0 * _d: var an := randf() * TAU; FX.gerbe("poussiere" if randf() < 0.7 else "fumee", T + Vector3(cos(an) * randf_range(8, 24 + t * 9), randf_range(3, 12), sin(an) * randf_range(8, 24 + t * 9)), 30.0); if randf() < 2.2 * _d: FX.explosion(T + Vector3(randf_range(-12, 12), maxf(6, 125 - t * 24), randf_range(-12, 12)), 60)); _hud().passer = false
func fin() -> void:
	var j := _j(); var jo := j.joueur; await noir(1.2); _hud().fondu(1.0, 0.1); debut(); Son.mus("perte"); j.vider(); heure(18.0, 0.2); var r := _sol(10, -60); jo.visible = false; var a := act("iskar", r, PI, "walk"); for i in 10: obj("eclat", _sol(10 + randf_range(-16, 16), -80 + randf_range(-10, 16)), randf() * 6, randf_range(5, 14), Color(0.3, 0.3, 0.3))
	var _s := func(t: float, dt: float): a.position.z += 1.3 * dt; a.position.y = j_h(a.position); if fmod(t, 0.7) < 0.03: FX.gerbe("fumee", _sol(10 + randf_range(-20, 20), -88), 2.4)
	jour_(1.5); await plan(r + Vector3(-1.8, 0.8, 7.5), r + Vector3(-1.2, 1.0, 9.5), r + Vector3(0, 1.4, 0), r + Vector3(0, 1.4, 5), 1.2 + dire("n1"), 42, _s); await noir(0.6); net(); if not saut():
		var R: Vector2 = Monde.REGIONS["ville"]["relais"]; var m := _sol(R.x, R.y); var b := act("iskar", m + Vector3(-1.5, 4.2, 18), PI, "idle"); b.mode = "vol"; b.force_clip = ""; for i in 12: var th := TAU * i / 12; act("soldat", m + Vector3(cos(th) * (11 + i % 2 * 2), 0, 17 + sin(th) * 5), 0, "cower")
		heure(8.5); jour_(0.8); await plan(m + Vector3(-9, 1.0, 27), m + Vector3(-5, 1.8, 24), m + Vector3(-1.5, 5, 18), m + Vector3(-1.5, 5.6, 18), 1.2 + dire("n2"), 48); await noir(0.6); net()
	if not saut():
		heure(18.35); neige(true); Son.boucle("b_vent", 0.3); var v := _sol(-250, -762); var c2 := act("iskar", v, 0.25, "idle"); var le := act("nox_nue", v + Vector3(1.05, 0, 0.15), 0.05, "idle_b", false, Color(0.6, 0.3, 0.2)); le.regard = v + Vector3(0.2, 1.5, -3); lum(v + Vector3(0.9, 0.6, -0.9), Color(1, 0.6, 0.3), 2.6, 9); var gerb := []; for i in 40: gerb.append(obj("eclat", v + Vector3(randf_range(-7, 7), 0.2, randf_range(-9, 1)), randf() * 6, randf_range(0.25, 0.5)))
		for g in gerb: g.material_override = g.material_override.duplicate(); g.material_override.set_shader_parameter("emprise", 3.0)
		jour_(1.0); await plan(v + Vector3(1.6, 1.3, -3.2), v + Vector3(0.9, 1.55, -2.1), v + Vector3(0, 1.45, 0), v + Vector3(0, 1.65, 0), 2.4 + dire("n3", c2), 38, func(t, dt): for i in 40: gerb[i].position.y += (0.35 + (i % 5) * 0.08) * dt; gerb[i].rotation += Vector3(0.6, 1, 0.3) * dt); var tl := le.os_("head") + Vector3(0, 0.04, 0); await plan(tl + Vector3(0.55, 0.05, -1.35), tl + Vector3(0.35, 0.05, -1.0), tl, tl + Vector3(-0.1, 0.02, 0), 1.2 + dire("n5", le), 34, func(t, dt): for i in 40: gerb[i].position.y += (0.35 + (i % 5) * 0.08) * dt); await plan(v + Vector3(0.6, 1.2, 4.6), v + Vector3(0.6, 1.9, 7.5), v + Vector3(0.5, 1.5, 0), v + Vector3(0.5, 2.6, -4), 3.2, 44, func(t, dt): for i in 40: gerb[i].position.y += (0.5 + (i % 5) * 0.12) * dt); await noir(0.7); net(); neige(false)
	if not saut():
		heure(17.3); Son.mus("titre"); var h := Vector3(-40, 210, 260); var d := act("iskar", h, 0.4, ""); d.mode = "vol"; var de := []; for i in 26: de.append(obj(["voiture", "container", "eclat", "eclat", "drone"][i % 5], h, 0, [1.0, 1.0, 3.2, 2.4, 1.0][i % 5], [Color(0.55, 0.12, 0.10), Color(0.20, 0.34, 0.46), Color(0.6, 0.6, 0.62), Color(0.5, 0.5, 0.52), Color(0.4, 0.4, 0.42)][i % 5]))
		d.geste("l", Vector3(-1, 0.25, -0.2), 30); d.geste("r", Vector3(1, 0.25, -0.2), 30)
		var tps := [0.0]; var tourne := func(_t, dt):
			tps[0] += dt; var t: float = tps[0]
			for i in 26: var th = TAU * i / 26 + t * 0.28; var ra := 13.0 + (i % 4) * 2.6; de[i].position = h + Vector3(cos(th) * ra, sin(th * 2 + i) * 2.2, sin(th) * ra); de[i].visible = de[i].position.distance_to(c.global_position) > 7.5; de[i].rotation += Vector3(0.3, 0.5, 0.2) * dt
		jour_(1.0); await plan(h + Vector3(1.3, 1.2, 3.4), h + Vector3(9, 5.5, 25), h + Vector3(0, 1.4, 0), h + Vector3(0, 0.5, -4), 4.0 + dire("n4"), 48, tourne); _hud().bandeau("LE RÈGNE COMMENCE", "Merci d'avoir joué"); await plan(h + Vector3(9, 5.5, 25), h + Vector3(13, 8, 34), h + Vector3(0, 0.5, -4), h + Vector3(0, 1.5, -6), 4.4, 48, tourne)
	_hud().passer = false; await noir(1.0); finir()
