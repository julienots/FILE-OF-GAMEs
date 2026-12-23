extends Node
## Photographie les arbres pour l'affichage lointain : xvfb-run godot --path . res://tools/imposteurs.tscn -> tex/imposteurs.png
func _ready() -> void:
	var o := Image.create_empty(2048, 1024, false, Image.FORMAT_RGBA8)
	for e in 5:
		var con := e < 3; var t := Vector2i(448, 1024) if con else Vector2i(512, 512); var s := SubViewport.new(); s.size = t * 3; s.transparent_bg = true; s.own_world_3d = true; s.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(s)
		var m := MeshInstance3D.new(); m.mesh = Arbres.mesh(e); var mt: ShaderMaterial = Arbres.matiere().duplicate(); mt.set_shader_parameter("cuisson", 1.0); m.material_override = mt; m.extra_cull_margin = 100; s.add_child(m)
		var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = 16.0 if con else 12.0; c.position = Vector3(0, c.size / 2, 30); c.far = 80; s.add_child(c); c.current = true
		for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw; var im := s.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); im.resize(t.x, t.y, Image.INTERPOLATE_LANCZOS); o.blit_rect(im, Rect2i(Vector2i.ZERO, t), Vector2i(e * 448, 0) if con else Vector2i(1344, (e - 3) * 512)); s.queue_free()
	o.save_png("res://tex/imposteurs_brut.png"); print("imposteurs ok"); get_tree().quit()
