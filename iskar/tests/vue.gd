extends Node3D
## Captures : godot --path . tests/vue.tscn -- sortie x,y,z tx,ty,tz heure [...]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var t0 := Time.get_ticks_msec(); var m := Monde.new(); m.fige = true; add_child(m); print("monde ", Time.get_ticks_msec() - t0, " ms"); var c := Camera3D.new(); c.far = 2600; c.fov = 62; add_child(c); c.make_current()
	for k in range(1, a.size(), 3):
		var p := Array(a[k].split(",")).map(func(x): return float(x)); var q := Array(a[k + 1].split(",")).map(func(x): return float(x)); m.heure = float(a[k + 2]); m.regler(0, true); c.position = Vector3(p[0], p[1] + m.h(p[0], p[2]), p[2]); c.look_at(Vector3(q[0], q[1] + m.h(q[0], q[2]), q[2]))
		for i in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a[0], k / 3]); print("tri ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " appels ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
