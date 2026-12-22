extends Node
func _ready():
	var v := Village.new(); add_child(v)
	var t := Time.get_ticks_msec()
	await v.construire()
	print("bourg ms ", Time.get_ticks_msec() - t)
	v.regler_qualite(2)
	for m in v.maisons: m.vitres()
	var cam := Camera3D.new(); cam.fov = 65; cam.near = 0.05; cam.far = 200; add_child(cam); cam.current = true
	var vues := [["1", Vector3(-46, 3.2, -1), Vector3(-20, 2.5, 0), 0, 0], ["2", Vector3(8, 2.0, 2.5), Vector3(-6, 2, -1), 0, 0], ["3", Vector3(28, 2.4, 1), Vector3(52, 5, -2), 0, 0], ["4", Vector3(-10, 16, 24), Vector3(2, 0, -2), 0, 0],
		["5", Vector3(-46, 3.2, -1), Vector3(-20, 2.5, 0), 1, 0], ["6", Vector3(2.5, 2.2, 3.5), Vector3(-2, 1.6, -.4), 1, 0], ["7", Vector3(28, 2.4, 1), Vector3(52, 5, -2), 0.35, 1], ["8", Vector3(-16, 1.8, 1.5), Vector3(-10, 2.4, -8), 0, 0]]
	for q in vues:
		v.lumiere(q[3], q[4])
		cam.position = q[1]; cam.look_at(q[2])
		for i in 4: v._t = 0; await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/415583858575/scratchpad/v_%s.png" % q[0])
		print(q[0], " appels ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tri ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
