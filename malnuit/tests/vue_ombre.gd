extends Node
func _ready():
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("2a3444")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color("8fa4c8"); env.environment.ambient_light_energy = 0.4
	add_child(env)
	var l := OmniLight3D.new(); l.position = Vector3(1.0, 2.0, -2.2); l.light_color = Color("ffb066"); l.light_energy = 1.5; add_child(l)
	var o := Ombre.new(); add_child(o)
	var cam := Camera3D.new(); cam.fov = 45; add_child(cam)
	var vues := [["a", 180, 3.6, 1.2, 0.0, Vector3.ZERO, ""], ["b", 215, 3.6, 1.3, 0.0, Vector3(0, 0, -4), ""], ["c", 20, 3.8, 1.6, 0.0, Vector3(0, 0, -5), ""], ["d", 180, 1.0, 1.85, 0.0, Vector3.ZERO, ""], ["e", 170, 3.4, 1.4, 1.0, Vector3.ZERO, ""], ["f", 190, 1.15, 2.05, 1.0, Vector3.ZERO, ""], ["g", 120, 3.4, 1.4, 0.0, Vector3.ZERO, "tendre"], ["h", 150, 3.4, 1.4, 0.0, Vector3.ZERO, "griffer"]]
	for v in vues:
		o.colere = v[4]; o.vitesse = v[5]
		var a := deg_to_rad(v[1])
		cam.position = Vector3(sin(a) * v[2], v[3] + 0.1 * v[2], cos(a) * v[2]); cam.look_at(Vector3(0, v[3] if v[2] < 2 else 1.15, 0))
		for i in 26:
			await get_tree().process_frame
			if i == 14 and v[6] != "": o.agir(v[6])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/415583858575/scratchpad/o_%s.png" % v[0])
	get_tree().quit()
