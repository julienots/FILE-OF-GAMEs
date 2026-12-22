extends Node3D
## Rend le visage de la Malnuit sur fond transparent ; tools/icone.py compose ensuite les icônes.
func _ready():
	get_viewport().transparent_bg = true
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.ambient_light_source = 2; env.environment.ambient_light_color = Color("8fa4d8"); env.environment.ambient_light_energy = 0.7; env.environment.background_mode = Environment.BG_CLEAR_COLOR; add_child(env)
	var o := Ombre.new(); add_child(o); o.voile = 0.0; o.fumee.emitting = false
	var l := OmniLight3D.new(); l.position = Vector3(0.9, 2.6, -1.5); l.light_energy = 3.0; l.light_color = Color("a9c0ff"); add_child(l)
	var l2 := OmniLight3D.new(); l2.position = Vector3(-1.0, 1.6, 0.5); l2.light_energy = 1.6; l2.light_color = Color("ff5a30"); add_child(l2)
	var c := Camera3D.new(); add_child(c); c.fov = 30; c.position = Vector3(0.10, 2.02, -1.75); c.look_at(Vector3(0, 2.10, -0.05)); c.current = true
	for i in 40: o.colere = 0.8; await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/415583858575/scratchpad/ico.png")
	get_tree().quit()
