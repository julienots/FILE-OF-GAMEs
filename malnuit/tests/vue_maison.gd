extends Node
## Rendus de contrôle d'une maison. args : id
func _ready():
	var id := OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "boulanger"
	var w := Node3D.new(); add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("20283a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("8fa4c8"); env.environment.ambient_light_energy = 0.35
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 0.6, 0); sun.light_color = Color("b8c8ea"); sun.light_energy = 0.7; sun.shadow_enabled = true; sun.light_cull_mask = 1
	w.add_child(sun)
	var m := Maison.new()
	w.add_child(m)
	var t0 := Time.get_ticks_msec()
	for d in Donnees.toutes():
		if d["id"] == id: m.construire(d)
	print("construction ms ", Time.get_ticks_msec() - t0)
	m.vitres()
	var cam := Camera3D.new(); cam.fov = 65; cam.near = 0.05; w.add_child(cam); cam.current = true
	var a := m.pieces
	var vues := {"f": [Vector3(5, 3.2, 12), Vector3(0, 3, 0)], "c": [Vector3(-10, 4, 9), Vector3(0, 3, 0)], "r": [Vector3(9, 6, -10), Vector3(0, 3, 0)],
		"salle": [Vector3(m.X(m.px - 0.5), 1.9, 2.9), Vector3(m.X(-3.5), 0.8, -1.5)], "salle2": [Vector3(m.X(-4.2), 1.8, -1.6), Vector3(m.X(0.4), 0.9, 1.8)], "atelier": [Vector3(m.X(m.px + 0.4), 1.8, 2.7), Vector3(m.X(4), 0.8, -2.0)],
		"chambre": [Vector3(m.X(m.pu - 0.4), 4.8, -1.6), Vector3(m.X(-3.5), 3.7, 1.8)], "petite": [Vector3(m.X(m.pu + 0.4), 4.8, -2.4), Vector3(m.X(4.2), 3.7, 1.6)]}
	for k in vues:
		cam.position = vues[k][0]; cam.look_at(vues[k][1])
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/415583858575/scratchpad/m_%s.png" % k)
	print("appels ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
