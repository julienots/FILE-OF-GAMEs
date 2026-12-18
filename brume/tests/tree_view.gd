extends SceneTree
## Debug render of the spruce LODs (near / far model side by side). Usage:
## godot --path . --rendering-method mobile -s tests/tree_view.gd -- OUTDIR
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.7, 0.75, 0.8)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.6, 0.65)
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.9, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.3, 0.36, 0.22)
	ground.material_override = gm
	root.add_child(ground)
	var meshes := [Conifer.build(true, 1), Conifer.build(true, 2), Conifer.build(false, 1)]
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[i]
		mi.position = Vector3((i - 1) * 7.0, 0, 0)
		root.add_child(mi)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	await process_frame
	var views := {"tree_front": [Vector3(0, 5, 22), Vector3(0, 4.5, 0), 45.0],
		"tree_close": [Vector3(-3, 5.5, 6), Vector3(-7, 4.0, 0), 50.0],
		"tree_far": [Vector3(0, 8, 160), Vector3(0, 4.5, 0), 8.0]}
	for k: String in views:
		cam.look_at_from_position(views[k][0], views[k][1])
		cam.fov = views[k][2]
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		get_root().get_texture().get_image().save_png(out + "/" + k + ".png")
	quit()
