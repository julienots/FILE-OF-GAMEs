extends Node3D
## Captures : godot --path . tests/vue.tscn -- sortie x,y,z tx,ty,tz heure [...]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var t0 := Time.get_ticks_msec(); var m := Monde.new(); m.fige = true; add_child(m); print("monde ", Time.get_ticks_msec() - t0, " ms"); var c := Camera3D.new(); c.far = 2600; c.fov = 62; add_child(c); c.make_current()
	if OS.has_environment("MOYEN"): # réglage par défaut du jeu
		m.soleil.directional_shadow_max_distance = 100; get_viewport().mesh_lod_threshold = 3.0; m.brins.multimesh.visible_instance_count = int(m.brins.multimesh.instance_count * 0.60); m.gazon.multimesh.visible_instance_count = int(m.gazon.multimesh.instance_count * 0.65)
		for o in get_tree().get_nodes_in_group("ornements"): o.visibility_range_end = 86.0
	for k in range(1, a.size(), 3):
		var p := Array(a[k].split(",")).map(func(x): return float(x)); var q := Array(a[k + 1].split(",")).map(func(x): return float(x)); m.heure = float(a[k + 2]); m.regler(0, true); c.position = Vector3(p[0], p[1] + m.h(p[0], p[2]), p[2]); c.look_at(Vector3(q[0], q[1] + m.h(q[0], q[2]), q[2]))
		for i in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a[0], k / 3]); print("tri ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " appels ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		if OS.has_environment("BILAN"): await _bilan(m)
	get_tree().quit()
## Coût de chaque famille d'objets dans la vue : on la cache, on mesure la différence.
func _bilan(m: Node) -> void:
	var g := {}; var inv := {}; for k in Objets._m: inv[Objets._m[k]] = k
	for k in Arbres._m: inv[Arbres._m[k]] = "arbre%d" % k
	for n in m.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree(): continue
		var me: Mesh = n.multimesh.mesh if n is MultiMeshInstance3D else (n.mesh if n is MeshInstance3D else null); var nom: String = inv.get(me, ""); if nom == "": nom = n.material_override.shader.resource_path.get_file() if n.material_override is ShaderMaterial else "divers"
		g.get_or_add(nom, []).append(n)
	var lire := func() -> Array: return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
	var b: Array = lire.call(); var r := []
	for k in g:
		for n in g[k]: n.visible = false
		for i in 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw; var c: Array = lire.call(); r.append([b[0] - c[0], b[1] - c[1], k])
		for n in g[k]: n.visible = true
	r.sort(); r.reverse(); for q in r.slice(0, 16): print("bilan %7d tri %4d appels  %s" % q)

