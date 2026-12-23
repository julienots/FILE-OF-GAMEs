extends Node3D
## icone <sortie png> : la tête de la poule, oeil allumé, dans un oeuf de lumière. Rendu 1024, transparent ou plein.
func _ready():
	var a := OS.get_cmdline_user_args(); var v := SubViewport.new(); v.size = Vector2i(1024, 1024); v.transparent_bg = true; v.msaa_3d = Viewport.MSAA_4X; v.own_world_3d = true; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(v)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0, 0, 0, 0); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.55, .5, .7); e.environment.ambient_light_energy = .55; e.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC; v.add_child(e)
	for l in [[Vector3(-35, 60, 0), Color(1, .86, .66), 1.9], [Vector3(-10, 205, 0), Color(1, .22, .12), 2.4], [Vector3(20, -60, 0), Color(.6, .2, .2), .6]]: var s := DirectionalLight3D.new(); s.rotation_degrees = l[0]; s.light_color = l[1]; s.light_energy = l[2]; v.add_child(s)
	var p = load("res://scripts/poule_corps.gd").new(); p.robe = "rousse"; p.propre = true; p.fixe = true; v.add_child(p); p.etat = "alerte"; for k in 60: p._sacc = Vector2(-.25, .1); p._sac_t = 1.0; p._pro = 2.0; p.anime(.02)
	p.mats[1].set_shader_parameter("iris", Color(.004, .002, .003)); p.mats[1].set_shader_parameter("lueur", Color(1, .05, .02)); p.mats[1].set_shader_parameter("lueur_force", 2.6)
	var t: Vector3 = p.tete_monde(); var c := Camera3D.new(); c.fov = 20; c.near = .01; v.add_child(c); c.position = t + Vector3(.52, .04, -.42); c.look_at(t + Vector3(.0, -.030, .006)); c.current = true
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw; v.get_texture().get_image().save_png(a[1]); get_tree().quit()
