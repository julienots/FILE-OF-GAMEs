extends Node
## Répartit triangles et appels : retire un groupe à la fois.
func _m() -> String:
	for i in 3: await RenderingServer.frame_post_draw
	return "%d tris  %d appels" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
func _ready() -> void:
	Sauve.jetable = true
	var a := OS.get_cmdline_user_args()
	seed(3)
	Sauve.p.choix = "braise"
	var p := Partie.new()
	add_child(p)
	var r := Menus.regle_rapide("braise", "floraison", a[0])
	r["avance"] = [36, 36]
	p.demarrer(r)
	p._passe = true
	for i in 3: await get_tree().process_frame
	p._go()
	p.c.phase = "jeu"
	for q in p.c.acteurs: q.pos = p.c.libre(Vector2(randf_range(-6, 6), randf_range(-3, 3)))
	p.c.fx.libre_cam = true
	p.c.fx.cible_cam = Vector2(float(a[1]) if a.size() > 1 else 0.0, 0)
	p.set_process(false)
	for i in 6: await get_tree().process_frame
	get_tree().paused = true
	print("tout       ", await _m())
	p.hud.visible = false
	print("sans hud   ", await _m())
	p.c.fx.visible = false
	print("sans fx    ", await _m())
	for q in p.c.acteurs: q.visible = false
	print("sans persos", await _m())
	p.c.arene._lumiere.shadow_enabled = false
	print("sans ombre ", await _m())
	p.c.arene.visible = false
	print("sans arene ", await _m())
	get_tree().quit()
