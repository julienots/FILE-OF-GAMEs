extends SceneTree
## Peint matieres/arbres_loin.png : les six espèces de profil, sans lumière. xvfb-run godot --rendering-driver opengl3 -s outils/monde/imposteurs.gd
func _init() -> void: _peint.call_deferred()
func _peint() -> void:
	var A := load("res://monde/arbres.gd"); var sc: Node = load("res://matieres/arbres.glb").instantiate(); var im := Image.create(1020, 768, false, Image.FORMAT_RGBA8)
	var m := ShaderMaterial.new(); m.shader = load("res://monde/arbre.gdshader"); m.set_shader_parameter("plat", 1.0); m.set_shader_parameter("feuillage", load("res://matieres/feuillage.png")); m.set_shader_parameter("col", load("res://matieres/bati_col.jpg"))
	var i := 0
	for e in ["pommier", "chene", "hetre", "peuplier", "sapin", "buisson"]:
		var v := SubViewport.new(); v.size = Vector2i(1360, 1536); v.transparent_bg = true; v.own_world_3d = true; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(v)
		var n := MeshInstance3D.new(); n.mesh = (sc.find_child(e + "_pres") as MeshInstance3D).mesh; n.material_override = m; v.add_child(n); var t: Vector2 = A.cadre(n.mesh)
		var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = t.y; c.position = Vector3(0, t.y * .5, 40); c.far = 100; v.add_child(c); c.make_current()
		for k in 4: await process_frame
		await RenderingServer.frame_post_draw
		var g := v.get_texture().get_image(); g.convert(Image.FORMAT_RGBA8); g.fix_alpha_edges(); g.resize(340, 384, Image.INTERPOLATE_TRILINEAR); im.blit_rect(g, Rect2i(0, 0, 340, 384), Vector2i(i % 3 * 340, i / 3 * 384)); v.queue_free(); i += 1
	im.fix_alpha_edges(); im.save_png("res://matieres/arbres_loin.png"); print("peint"); quit()
