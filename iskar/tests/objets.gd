extends Node3D
## Planche d'objets : une image par objet, cadrée sur sa taille. -- dossier/prefixe nom[@angle[@recul]] ...
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var s := DirectionalLight3D.new(); s.rotation = Vector3(-0.75, 0.7, 0); s.light_energy = 2.0; s.light_color = Color(1, 0.95, 0.87); s.shadow_enabled = true; s.directional_shadow_max_distance = 140; add_child(s)
	var e := WorldEnvironment.new(); var v := Environment.new(); v.background_mode = Environment.BG_COLOR; v.background_color = Color(0.55, 0.65, 0.75); v.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; v.ambient_light_color = Color(0.62, 0.72, 0.86); v.ambient_light_energy = 0.8; v.tonemap_mode = Environment.TONE_MAPPER_AGX; e.environment = v; add_child(e)
	var p := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(300, 300); p.mesh = pm; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.30, 0.32, 0.24); p.material_override = m; add_child(p); var c := Camera3D.new(); c.fov = 40; add_child(c); c.make_current()
	for i in range(1, a.size()):
		var q := a[i].split("@"); var multi := q[0].begins_with("+"); var n := q[0].trim_prefix("+"); var o: Node3D = Objets.foule(n, [Transform3D()], [Color(0.55, 0.12, 0.08)]) if multi else Objets.noeud(n, Color(0.5, 0.12, 0.08)); add_child(o)
		var b := Objets.mesh(Objets.auto(Color(0.5, 0.12, 0.08)) if n == "voiture" else n).get_aabb(); var an := deg_to_rad(float(q[1])) if q.size() > 1 else 0.6; var r := b.size.length() * 0.5; var ce := b.get_center(); var d := r / tan(deg_to_rad(20)) * (float(q[2]) if q.size() > 2 else 0.95)
		c.position = ce + Vector3(sin(an) * d, d * 0.22, cos(an) * d); c.position.y = maxf(c.position.y, 0.4); c.look_at(ce)
		for k in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [a[0], i]); o.queue_free()
	get_tree().quit()
