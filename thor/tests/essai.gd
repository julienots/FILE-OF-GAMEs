extends Node
## Banc d'images : essai:<carte> x z cap [tan] [secondes] [actions…]  → build/vues/<nom>.png
var m: Node; var a: PackedStringArray
func _ready() -> void:
	a = OS.get_cmdline_user_args(); m = load("res://main.tscn").instantiate(); add_child(m); Etat.r.qualite = int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 3; Etat.r.dyn = false; Etat.r.fps = 60; Etat.place = -1; Etat.r.vib = 0.0
	Etat.s = Etat.S0.duplicate(true); Etat.s.libre = OS.get_environment("LIBRE") != "0"; Etat.s.formes = 6; Etat.s.etape = OS.get_environment("ETAPE") if OS.get_environment("ETAPE") != "" else "libre"; Etat.s.chap = 3; m.appliquer(); if a[0] == "essai:titre": Etat.s.fini = false; await m.titre(); await vue("titre", 2.0); fin(); return
	var j: Jeu = m.jeu; j.charge.disconnect(j.charge.get_connections()[0].callable); var t0 := Time.get_ticks_msec(); await j.charger(a[0].trim_prefix("essai:")); print("chargé en ", Time.get_ticks_msec() - t0, " ms"); var t := j.thor; var x := float(a[1]); var z := float(a[2]); t.global_position = Vector3(x, j.monde.h(x, z), z); t.lac = deg_to_rad(float(a[3])); j.cam.lac = t.lac; j.cam.tan_ = float(a[4]); j.cam.placer(); j.monde.ambiance(j.monde.zone(t.global_position), true); t.cape.replacer(); await get_tree().create_timer(1.2).timeout; var k := 5
	while k < a.size():
		var q := a[k].split("="); match q[0]:
			"att": await get_tree().create_timer(float(q[1])).timeout
			"vue": await vue(q[1], 0.0)
			"b": t.appui(q[1]); await get_tree().process_frame; t.relache(q[1])
			"tiens": t.appui(q[1])
			"lache": t.relache(q[1])
			"st": var v := q[1].split(","); t.stick = Vector2(float(v[0]), float(v[1]))
			"f": t.forme_net(int(q[1]))
			"tr": t.transformer(int(q[1]))
			"pv": t.foudre = 999.0; t.pv.rech.clear(); t.pv.lancer_id(q[1])
			"e": var v := q[1].split(","); var g := j.creer(v[0], t.global_position + j.cam.av() * float(v[1]) + j.cam.dt_() * float(v[2]), "", false); if g: g.lac = t.lac + PI
			"cam": var v := q[1].split(","); j.cam.lac = deg_to_rad(float(v[0])); j.cam.tan_ = float(v[1])
			"vie": t.vie = float(q[1])
			"boss": j.lancer_boss(q[1])
			"ferme": j.film._saut = true
			"menu": m.menu.pause(); m.menu.ouvrir(q[1]); await get_tree().create_timer(0.5, true).timeout
			"dt": j.dernier_tonnerre()
			"film": j.film.call(q[1])
			"roue": m.hud._rc = Vector2(800, 360); m.hud.montre["r"] = q[1]; m.hud._ro = 9; m.hud._ouvrir_roue(q[1]); m.hud._rs = 1
			"x": var ex := Expression.new(); if ex.parse(a[k].substr(2)) == OK: ex.execute([], j)
			"stop": j.set_process(false); j.set_physics_process(false); t.set_physics_process(false)
			"mes": await mesure(q[1])
		k += 1
	fin()
func mesure(n: String) -> void: var V := get_viewport().get_viewport_rid(); await get_tree().process_frame; print(n, "  dessins ", RenderingServer.viewport_get_render_info(V, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), " +ombres ", RenderingServer.viewport_get_render_info(V, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), "  ktri ", RenderingServer.viewport_get_render_info(V, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000, " +ombres ", RenderingServer.viewport_get_render_info(V, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000, "  img/s ", Engine.get_frames_per_second())
func vue(n: String, d: float) -> void:
	if d > 0.0: await get_tree().create_timer(d, true, false, true).timeout
	await RenderingServer.frame_post_draw; DirAccess.make_dir_recursive_absolute("res://build/vues"); get_viewport().get_texture().get_image().save_png("res://build/vues/%s.png" % n)
func fin() -> void: get_tree().quit()
