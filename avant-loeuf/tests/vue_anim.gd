extends Node3D
## vue_anim <sortie> <modele> <robe> <etat:vitesse:t0:pas ...> : planche d'images d'animation, une ligne par état.
func _ready():
	var a := OS.get_cmdline_user_args(); get_window().size = Vector2i(1280, 720); get_viewport().msaa_3d = Viewport.MSAA_4X
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.42, .47, .5); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.62, .7, .82); e.environment.ambient_light_energy = .7; e.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC; add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-42, 35, 0); s.light_energy = 1.4; s.light_color = Color(1, .93, .82); s.shadow_enabled = true; s.directional_shadow_max_distance = 6; add_child(s)
	var sol := MeshInstance3D.new(); sol.mesh = PlaneMesh.new(); sol.mesh.size = Vector2(20, 20); var ms := StandardMaterial3D.new(); ms.albedo_color = Color(.3, .27, .22); sol.material_override = ms; add_child(sol)
	var lignes := a.slice(4); var N := 6; var W := 1920 / N; var H := W; var im := Image.create(W * N, H * lignes.size(), false, Image.FORMAT_RGB8)
	var v := SubViewport.new(); v.size = Vector2i(W, H); v.msaa_3d = Viewport.MSAA_4X; v.world_3d = get_world_3d(); v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(v)
	var c := Camera3D.new(); c.fov = 26; c.near = .01; v.add_child(c)
	for j in lignes.size():
		var o: PackedStringArray = lignes[j].split(":"); var p = load("res://scripts/poule_corps.gd").new(); p.modele = a[2]; p.robe = a[3]; p.propre = true; p.fixe = true; add_child(p); p.vitesse = float(o[1]); p.etat = o[0]
		if o.size() > 4: p.gueule = float(o[4])
		for k in int(float(o[2]) / .0166): p.anime(.0166)
		var E: float = p.ech; var z := 1.7 if o.size() < 5 else 2.6
		for i in N:
			for k in int(float(o[3]) / .0166 + .5): p.anime(.0166); p.position.z -= .0166 * p.vitesse
			c.position = p.position + Vector3(z, .32, -.35) * E; c.look_at(p.position + Vector3(0, .2, -.04) * E)
			await get_tree().process_frame; await RenderingServer.frame_post_draw
			var g := v.get_texture().get_image(); g.convert(Image.FORMAT_RGB8); im.blit_rect(g, Rect2i(0, 0, W, H), Vector2i(i * W, j * H))
		p.queue_free(); await get_tree().process_frame
	im.save_png(a[1]); get_tree().quit()
