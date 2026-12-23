extends Node3D
## vue_modele <glb> <sortie> <distance> <hauteur visée> : planche de vues d'un modèle au repos.
func _ready():
	var a := OS.get_cmdline_user_args(); var g: String = a[1]; var d := float(a[3]); var h := float(a[4]); var o := {}
	for x in a:
		if '=' in x: o[x.get_slice('=', 0)] = float(x.get_slice('=', 1))
	var z := float(o.get('z', 0.0))
	get_window().size = Vector2i(1280, 720); get_viewport().msaa_3d = Viewport.MSAA_4X
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.42, .47, .5); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.62, .7, .82); e.environment.ambient_light_energy = .75; e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-42, 35, 0); s.light_energy = 1.9; s.light_color = Color(1, .93, .82); s.shadow_enabled = true; s.directional_shadow_max_distance = 6; add_child(s)
	var sol := MeshInstance3D.new(); sol.mesh = PlaneMesh.new(); sol.mesh.size = Vector2(20, 20); var ms := StandardMaterial3D.new(); ms.albedo_color = Color(.3, .27, .22); sol.material_override = ms; add_child(sol)
	var c := Camera3D.new(); c.fov = 30; c.near = .01; add_child(c)
	var M = load("res://scripts/matieres.gd"); var n: Node3D = load("res://modeles/%s.glb" % g).instantiate(); add_child(n); M.habille(n, a[5] if a.size() > 5 else "rousse"); n.position.y = float(o.get('y', 0.0))
	for k in n.find_children("loin", "MeshInstance3D", true, false): k.visible = o.has('loin')
	for k in n.find_children("pres", "MeshInstance3D", true, false): k.visible = not o.has('loin')
	for k in n.find_children("*", "Skeleton3D", true, false):
		for x in ["d", "g"]:
			for b in ["bras_"]: if k.find_bone(b + x) >= 0: k.set_bone_pose_scale(k.find_bone(b + x), Vector3.ONE * (1.0 if o.has('vol') else .001))
	if o.has('ouvre'):
		for k in n.find_children("*", "Skeleton3D", true, false):
			for b in [["haut", 1.0], ["bas", -1.0], ["bec", -1.0]]:
				if k.find_bone(b[0]) >= 0: k.set_bone_pose_rotation(k.find_bone(b[0]), Quaternion(Vector3.RIGHT, b[1] * o.ouvre))
	var im := Image.create(1280, 720, false, Image.FORMAT_RGB8); var i := 0
	for v in [Vector3(1, .12, 0), Vector3(-.75, .25, -.75), Vector3(0, .1, -1), Vector3(.7, .5, .7)]:
		c.position = v.normalized() * d + Vector3(0, h, z); c.look_at(Vector3(0, h, z))
		await get_tree().process_frame; await RenderingServer.frame_post_draw
		var g2 := get_viewport().get_texture().get_image(); g2.convert(Image.FORMAT_RGB8); g2.resize(1280, 720); var r := Rect2i(320, 0, 640, 720) if false else Rect2i(0, 0, 1280, 720); g2.resize(640, 360, Image.INTERPOLATE_LANCZOS); im.blit_rect(g2, Rect2i(0, 0, 640, 360), Vector2i(i % 2 * 640, i / 2 * 360)); i += 1
	im.save_png(a[2]); get_tree().quit()
