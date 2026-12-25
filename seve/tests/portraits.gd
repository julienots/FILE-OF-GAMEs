extends Node
## Fabrique ui/portraits/<id>_<h>.webp (512 px, fond transparent) et les images de l'icône.
func _ready() -> void:
	var v := SubViewport.new()
	v.size = Vector2i(1024, 1024)
	v.transparent_bg = true
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("cfe0ee")
	e.environment.ambient_light_energy = 0.6
	v.add_child(e)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-38, -35, 0)
	l.light_energy = 1.0
	l.light_color = Color("fff1da")
	v.add_child(l)
	var r := DirectionalLight3D.new()
	r.rotation_degrees = Vector3(-20, 150, 0)
	r.light_energy = 0.8
	r.light_color = Color("9fe0ff")
	v.add_child(r)
	var cam := Camera3D.new()
	cam.fov = 24
	v.add_child(cam)
	DirAccess.make_dir_recursive_absolute("res://ui/portraits")
	var a := OS.get_cmdline_user_args()
	var ids := Array(a[0].split(",")) if a.size() else Donnees.ORDRE + Array(Donnees.SECS.keys())
	if ids[0] == "coffres":
		ids = []
		for k in 3:
			var o := Objet.creer("coffre_%d" % k)
			v.add_child(o)
			o.rotation.y = 0.25
			var H: float = o.hauteur
			cam.look_at_from_position(Vector3(0, H * 0.95, H * [3.0, 3.6, 3.0][k]), Vector3(0, H * 0.47, 0))
			for i in 12: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := v.get_texture().get_image()
			im.resize(512, 512, Image.INTERPOLATE_LANCZOS)
			im.save_webp("res://ui/portraits/coffre_%d.webp" % k, true, 0.92)
			o.queue_free()
			await get_tree().process_frame
	for id: String in ids:
		for h in (3 if Donnees.HEROS.has(id) else 1):
			var c := Corps.creer(id, h)
			v.add_child(c)
			c.contour(Donnees.couleur(id))
			if c._halo: c._halo.queue_free(); c._halo = null # un halo additif salit la transparence
			c.allure(Vector3.ZERO, 0.42)
			c.orienter(0.42)
			var H: float = c.hauteur
			var grand := id.begins_with("sec") or id == "grand_sec"
			# cadrage : centre et champ, en part de la hauteur
			var q: Vector2 = {"braise": Vector2(0.71, 0.82), "pic": Vector2(0.72, 0.8), "mousse": Vector2(0.66, 0.84), "glouk": Vector2(0.7, 0.78), "motte": Vector2(0.68, 0.84),
				"hulotte": Vector2(0.72, 0.76), "luce": Vector2(0.74, 0.98), "aman": Vector2(0.7, 0.8),
				"noisette": Vector2(0.68, 1.0), "nacre": Vector2(0.72, 0.8), "suie": Vector2(0.72, 0.8), "tisse": Vector2(0.76, 0.84), "sylve": Vector2(0.76, 0.98), "orage": Vector2(0.73, 0.84), "brasero": Vector2(0.67, 0.95), "selene": Vector2(0.7, 0.98),
				"clapet": Vector2(0.69, 0.84), "zigzag": Vector2(0.72, 0.8), "musette": Vector2(0.68, 0.8), "melie": Vector2(0.68, 0.92), "bricole": Vector2(0.69, 0.82),
				"vesper": Vector2(0.72, 0.84), "nuance": Vector2(0.69, 0.82), "rocaille": Vector2(0.72, 0.84), "argus": Vector2(0.75, 0.7), "kabuto": Vector2(0.74, 0.98),
				"ignis": Vector2(0.7, 0.86), "abysse": Vector2(0.72, 0.82), "fenrir": Vector2(0.73, 0.84)}.get(id, Vector2(0.55, 1.2))
			var k := H * q.x
			var d := H * q.y / 2.0 / tan(deg_to_rad(12.0))
			var dx: float = H * {"noisette": -0.13, "selene": -0.05, "ignis": -0.06, "melie": -0.05, "clapet": -0.02, "abysse": 0.02, "kabuto": 0.06}.get(id, 0.0)
			cam.look_at_from_position(Vector3(dx, k + d * 0.1, d), Vector3(dx, k, 0))
			for i in (9 if id == "aman" else 22): await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := v.get_texture().get_image()
			im.resize(512, 512, Image.INTERPOLATE_LANCZOS)
			# ce qui dépasse du cadre s'efface au lieu d'être tranché
			for y in 512:
				for x in 512:
					var b := minf(1.0, minf(minf(x, 511 - x), y) / 26.0)
					if b < 1.0:
						var p := im.get_pixel(x, y)
						p.a *= smoothstep(0.0, 1.0, b)
						im.set_pixel(x, y, p)
			im.save_webp("res://ui/portraits/%s_%d.webp" % [id, h], true, 0.9)
			c.queue_free()
			await get_tree().process_frame
	print("portraits ", ids.size())
	get_tree().quit()
