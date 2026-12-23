extends Node3D
## Vues de contrôle : godot -s tests/lance.gd -- ../monde/tests/vue_monde [vues séparées par des virgules | tout] [dossier] [couv=0..1] [q=0..3]
## Vue : nom, heure, position de l'oeil (y au-dessus du sol), cible (idem), champ.
const VUES := {
	"cour_aube": [6.6, Vector3(-6.5, .95, 9.2), Vector3(-.4, .75, 0), 62],
	"cour_midi": [12.5, Vector3(6.4, 1.0, 8.6), Vector3(-1, .8, 0), 62],
	"cour_soir": [19.4, Vector3(9.5, .8, 7.6), Vector3(-1.5, .7, 1), 62],
	"cour_nuit": [23.0, Vector3(5.5, 1.0, 8.8), Vector3(-2, .7, -1), 62],
	"trou_nuit": [23.0, Vector3(-9.4, .75, -7.2), Vector3(-11.6, .35, -10.2), 62],
	"trou_midi": [12.5, Vector3(-9.4, .75, -7.2), Vector3(-11.6, .35, -10.2), 62],
	"dedans_aube": [6.7, Vector3(2.4, 1.75, 1.6), Vector3(-1.9, .95, -1.6), 72],
	"dedans_midi": [12.5, Vector3(-2.5, 1.5, 1.5), Vector3(2.0, 1.15, -1.5), 72],
	"dessous": [12.5, Vector3(2.6, .30, 1.4), Vector3(-.8, .12, -.9), 72],
	"trappe": [9.0, Vector3(-2.2, .8, 5.6), Vector3(-1.0, .75, 1.5), 60],
	"dedans_nuit": [23.0, Vector3(-2.5, 1.5, 1.5), Vector3(2.0, 1.15, -1.5), 72],
	"dessous_nuit": [1.5, Vector3(2.6, .30, 1.4), Vector3(-.8, .12, -.9), 72],
	"ble": [19.0, Vector3(-37, .75, -14), Vector3(-48, .75, -10), 65],
	"ble_bord": [16.5, Vector3(-24, 1.1, 10), Vector3(-40, .8, -8), 65],
	"maison": [18.8, Vector3(21, 1.0, -3), Vector3(34, 2.6, -9), 65],
	"maison_nuit": [22.5, Vector3(20, 1.0, -3), Vector3(34, 2.6, -9), 65],
	"grange": [16.5, Vector3(22.5, 1.0, -17), Vector3(19, 3.0, -38), 65],
	"foret": [9.0, Vector3(-4, 1.1, -62), Vector3(-12, 3.0, -95), 65],
	"etang": [19.2, Vector3(-52, 1.3, 104), Vector3(-76, .2, 84), 65],
	"route": [16.5, Vector3(21, 1.2, 16), Vector3(25, 1.5, 60), 65],
	"pre": [9.0, Vector3(50, .8, 10), Vector3(90, 1.0, -10), 65],
	"aerienne": [16.5, Vector3(-32, 34, 46), Vector3(14, 0, -12), 60],
	"sol_midi": [12.5, Vector3(4.5, .55, 5.2), Vector3(3.2, 0, 3.0), 60],
	"fleurs": [9.0, Vector3(6, .5, 14), Vector3(3, .2, 11), 60],
	"gros_plan": [9.0, Vector3(6, .28, 13), Vector3(5, .06, 12.2), 60],
	"buisson": [11.0, Vector3(-14.2, .55, -11.3), Vector3(-15.8, .75, -13), 60],
	"tronc": [11.0, Vector3(1.2, .5, -33.9), Vector3(4.6, .9, -36.6), 60],
	"sous_bois": [15.0, Vector3(-12, .8, -92), Vector3(-20, 1.1, -103), 62],
	"etang_midi": [12.0, Vector3(-53.5, .7, 93), Vector3(-68, -.4, 89), 62],
	"cloture": [12.5, Vector3(0, .8, 7), Vector3(13, .6, 2), 60],
	"puits": [16.5, Vector3(23, 1.0, -15), Vector3(27, .8, -19), 60],
}
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var noms := (a[1].split(",") if a.size() > 1 and a[1] != "tout" else PackedStringArray(VUES.keys()))
	var dos := a[2] if a.size() > 2 else "user://"
	var ciel := preload("res://monde/ciel.gd").new(); add_child(ciel)
	var t0 := Time.get_ticks_msec()
	var m := preload("res://monde/monde.gd").new(); add_child(m)
	while not m.pret: await get_tree().process_frame
	print("construit en %d ms" % (Time.get_ticks_msec() - t0))
	get_viewport().msaa_3d = Viewport.MSAA_2X
	var cam := Camera3D.new(); cam.near = 0.05; cam.far = 3000; add_child(cam); cam.make_current()
	for x in a:
		if x.begins_with("couv="): ciel.couverture = x.substr(5).to_float()
		if x.begins_with("rouge="): ciel.rouge = x.substr(6).to_float()
		if x.begins_with("seul="):
			for k in m.semis.couches:
				if k["mi"].name != x.substr(5): k["mi"].layers = 0
		if x.begins_with("q=") and m.has_method("qualite"): m.qualite(x.substr(2).to_int()); ciel.qualite(x.substr(2).to_int())
	for n in noms:
		var v: Array = VUES[n]
		ciel.heure = v[0]
		if m.has_method("fenetres"): m.fenetres(v[0] > 20.0 or v[0] < 6.0)
		if n.begins_with("trou"): m.trou_ouvert(true)
		var p: Vector3 = v[1]; var c: Vector3 = v[2]
		p.y += m.hauteur(p.x, p.z); c.y += m.hauteur(c.x, c.z)
		cam.position = p; cam.look_at(c); cam.fov = v[3]
		for i in 7: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dos, n], 0.93)
		print("%s : semis %d, arbres %d ; %d triangles toutes passes, %d appels" % [n, m.semis.triangles(), m.arbres.tris, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		if "detail" in a: print("# ", m.semis.detail())
	get_tree().quit()
