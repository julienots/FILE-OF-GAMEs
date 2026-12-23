extends Node3D
## Images des arènes avec la caméra de jeu, plusieurs vues par lancement.
## -- sortie.png arene,x,z,stade_a,stade_b[,final|plan][,images] ...
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for k in range(1, a.size()):
		var p := a[k].split(",")
		var ar := Arene.creer(p[0])
		add_child(ar)
		var mode := p[5] if p.size() > 5 else ""
		var c := Camera3D.new()
		c.fov = 32
		c.rotation_degrees.x = -56
		c.position = Vector3(float(p[1]), 0, float(p[2])) + c.transform.basis.z * (46.0 if mode == "plan" else 18.8)
		add_child(c)
		c.current = true
		var z := PackedVector3Array()
		for q in [Vector3(1.6, 0, 1.6), Vector3(-2.6, 0, -1.8), Vector3(-16.4, 0, -2.6)]:
			var m := MeshInstance3D.new()
			m.mesh = CapsuleMesh.new()
			m.mesh.radius = 0.42
			m.mesh.height = 1.6
			var s := StandardMaterial3D.new()
			s.albedo_color = Color("ff8a2b")
			m.material_override = s
			m.position = q + Vector3(0, 0.8, 0)
			ar.add_child(m)
			z.append(q)
		await get_tree().process_frame
		ar.pietiner(z)
		ar.pousse(0, int(p[3]), fmod(float(p[3]), 1.0))
		ar.pousse(1, int(p[4]), fmod(float(p[4]), 1.0))
		if mode == "final": ar.fleurir(0)
		var n := int(p[6]) if p.size() > 6 else 28
		for i in n:
			if i == n - 5: ar.jet()
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a[0].replace(".png", "_%d.png" % k))
		print(":: %s triangles %d appels %d" % [a[k], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		ar.qualite(0)
		for i in 2: await RenderingServer.frame_post_draw
		print(":: sans ombres : triangles %d appels %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		ar.free()
		c.free()
	get_tree().quit()
