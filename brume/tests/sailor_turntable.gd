extends SceneTree
## Debug render of the sailor model alone, neutral light (rest pose). Usage:
## godot --path . --rendering-method mobile -s tests/sailor_turntable.gd -- OUTDIR
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.6, 0.65)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.65, 0.7)
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.6, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var s := SailorReal.new()
	root.add_child(s)
	s.setup_static()
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var views := {"t_full": [Vector3(1.0, 1.2, 3.2), Vector3(0, 0.95, 0), 40.0],
		"t_hand": [Vector3(0.75, 1.05, 0.55), Vector3(0.52, 1.05, 0.2), 35.0],
		"t_face": [Vector3(0.25, 1.65, 0.7), Vector3(0, 1.6, 0), 35.0]}
	for k: String in views:
		cam.position = views[k][0]
		cam.look_at(views[k][1])
		cam.fov = views[k][2]
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		get_root().get_texture().get_image().save_png(out + "/" + k + ".png")
	quit()
