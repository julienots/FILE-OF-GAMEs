extends Control
func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("1d4a43"))
	await get_tree().process_frame
	queue_redraw()
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
func _draw() -> void:
	var i := 0
	for f in DirAccess.get_files_at("res://ui/ico"):
		if f.ends_with(".svg"):
			var p := Vector2(70 + (i % 13) * 120, 70 + (i / 13) * 130)
			Style.image(self, f.trim_suffix(".svg"), p, 96)
			Style.ecrit(self, p + Vector2(0, 62), f.trim_suffix(".svg"), 14, Color.WHITE, 0, null, 1)
			i += 1
