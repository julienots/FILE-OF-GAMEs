extends SceneTree
## Captures ciblées du décor : VUES="village,manoir" (vide = toutes). Rendu réel sous xvfb. Aucune assertion.
const WORLD = preload("res://world.gd")
var g
var dir := ""
## nom : [caméra, cible, heure du jeu (0 = 18 h, 60 = nuit, 150 = jour)]
const VIEWS := {
	"rue_jour": [Vector3(2.5, 1.7, 30), Vector3(-1, 2, 0), 150.0], "maison_pres": [Vector3(-4.2, 1.7, 1.5), Vector3(-7, 2.0, -10), 150.0],
	"maison_soir": [Vector3(3.5, 1.7, 18), Vector3(8, 2.0, 9), 12.0], "sol_foret": [Vector3(-52, 1.6, -52), Vector3(-60, 0.3, -60), 150.0],
	"chemin": [Vector3(0.5, 1.6, 62), Vector3(1, 0.6, 80), 150.0], "chemin_nuit": [Vector3(0.5, 1.6, 62), Vector3(1, 1.2, 80), 60.0],
	"ville": [Vector3(150, 1.8, 1.5), Vector3(178, 4, 0), 150.0], "ville_maisons": [Vector3(166, 1.8, 8), Vector3(150, 4, 16), 150.0],
	"cathedrale": [Vector3(176, 1.8, 6), Vector3(194, 9, 20), 150.0], "porte_ville": [Vector3(116, 1.8, 3), Vector3(132, 5, 0), 150.0],
	"manoir_facade": [Vector3(5, 2.2, 27), Vector3(0, 3.5, 40), 150.0], "manoir_soir": [Vector3(-7, 1.8, 26), Vector3(0, 3.5, 40), 14.0],
	"cimetiere": [Vector3(-17, 1.8, -80), Vector3(-34, 1, -82), 150.0], "deversoir": [Vector3(78, 2.2, -45), Vector3(78, 2, -66), 150.0],
	"camp": [Vector3(80, 1.8, 30), Vector3(80, 1, 45), 14.0], "moulin": [Vector3(-82, 1.8, -9), Vector3(-82, 3, -26), 150.0],
	"fosse": [Vector3(-74, 2.4, 64), Vector3(-74, 0, 84), 150.0], "noye": [Vector3(12, 1.8, 90), Vector3(30, 1, 91), 150.0],
	"repaire": [Vector3(-26, 1.7, 30), Vector3(-38, 1.5, 36), 150.0], "lac": [Vector3(20, 1.7, -24), Vector3(34, 0, -28), 150.0],
	"fleurs": [Vector3(3, .9, -160), Vector3(12, .2, -172), 40.0], "prairie": [Vector3(3, 1.7, -160), Vector3(20, 1, -190), 150.0], "bois_profonds": [Vector3(20, 1.7, 160), Vector3(35, 1, 180), 150.0],
	"abbaye": [Vector3(-256, 1.8, -266), Vector3(-263, 4, -290), 150.0], "abbaye_nuit": [Vector3(-264, 1.8, -279), Vector3(-260, 3, -298), 60.0],
	"sanatorium": [Vector3(30, 2.0, -306), Vector3(52, 4, -312), 150.0], "sana_dedans": [Vector3(53, 1.7, -311), Vector3(43, 1.2, -320), 150.0],
	"ferme": [Vector3(292, 2.4, -206), Vector3(290, 1, -236), 150.0], "grange": [Vector3(301, 1.7, -238), Vector3(301, 1.4, -247), 150.0],
	"halte": [Vector3(330, 2.6, 36), Vector3(312, 1.5, 56), 150.0], "wagon": [Vector3(317.4, 2.3, 51.5), Vector3(316.6, 1.8, 44), 150.0],
	"foire": [Vector3(262, 2.2, 250), Vector3(262, 5, 276), 150.0], "foire_nuit": [Vector3(262, 2.2, 250), Vector3(262, 5, 276), 60.0],
	"mine": [Vector3(-26, 1.8, 318), Vector3(-50, 2, 316), 150.0], "mine_dedans": [Vector3(-66, 1.6, 318), Vector3(-78, 1.5, 318), 60.0],
	"marais": [Vector3(-273, 1.8, 229), Vector3(-272, 1.5, 252), 150.0], "passeur": [Vector3(-186, 1.8, -48), Vector3(-189, 1.5, -62), 150.0],
	"crypte": [Vector3(-34, 1.8, -77.5), Vector3(-36.5, 1.4, -85), 150.0], "vanne": [Vector3(84, 2.2, -72), Vector3(77, 3, -57), 150.0], "camp2": [Vector3(76, 2.4, 37), Vector3(81, 1, 45), 14.0], "moulin2": [Vector3(-73, 2.4, -14), Vector3(-81, 3.2, -24), 150.0], "noyes": [Vector3(26, 3.0, 75), Vector3(26, 3, 90), 150.0],
	"place": [Vector3(172, 1.8, 2.5), Vector3(180, 1.4, 6), 150.0], "rosace": [Vector3(178, 7, 14), Vector3(190, 11, 20), 150.0], "gibet": [Vector3(173, 1.8, -3), Vector3(168, 3.0, -7), 150.0],
	"riviere": [Vector3(-140, 1.8, 4), Vector3(-160, 0, -3), 150.0],
}
## Intérieurs, en repère du manoir ou d'une maison.
const ROOMS := {"salon": [Vector3(3.2, 1.7, 3.2), Vector3(6.4, 0.9, -1.5)], "salle": [Vector3(-3.0, 1.7, 3.2), Vector3(-6, 0.8, -1)],
	"cuisine": [Vector3(-3.1, 1.7, -3.6), Vector3(-6.4, 0.8, -7)], "biblio": [Vector3(3.1, 1.7, -3.6), Vector3(6.4, 0.9, -7)],
	"hall": [Vector3(-1.4, 1.7, 3.2), Vector3(1.0, 1.4, -4)], "chambre": [Vector3(3.2, 5.1, 3.0), Vector3(6.4, 4.0, -2.8)],
	"billot": [Vector3(3.2, -1.0, -4.0), Vector3(1.4, -2.2, -5.8)], "cave": [Vector3(3.4, -1.2, -3.6), Vector3(-2, -2.0, -5)], "grenier": [Vector3(3.6, 8.2, -3), Vector3(-4, 7.0, -1)]}

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	dir = OS.get_environment("CAPTURE_DIR")
	DirAccess.make_dir_recursive_absolute(dir)
	g = load("res://hunt/hunt.tscn").instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.ready_to_save = false
	g.lore.seen = true
	g.ui.dispatch("play")
	g.ui.visible = false
	var cam := Camera3D.new()
	cam.fov = 68
	cam.far = 160
	root.add_child(cam)
	cam.make_current()
	var want := OS.get_environment("VUES")
	var names := want.split(",") if want != "" else PackedStringArray(VIEWS.keys() + ROOMS.keys() + ["maison_dedans"])
	for n in names:
		var from: Vector3
		var to: Vector3
		if VIEWS.has(n):
			from = VIEWS[n][0]
			to = VIEWS[n][1]
			g.air.clock = VIEWS[n][2]
		elif ROOMS.has(n):
			from = g.manor.FRAME * ROOMS[n][0]
			to = g.manor.FRAME * ROOMS[n][1]
			g.air.clock = 14.0
		else:
			from = g.village.frames[1] * Vector3(3.2, 1.8, 3.2)
			to = g.village.frames[1] * Vector3(-2, 0.7, -2)
			g.air.clock = 14.0
		g.village.update_routine(true)
		g.air._illuminate()
		g.player.position = from + Vector3(0, -100, 0) if OS.get_environment("JOUEUR") == "" else from
		g.player.velocity = Vector3.ZERO
		g.player.set_physics_process(false)
		cam.look_at_from_position(from, to)
		RenderingServer.render_loop_enabled = false
		for i in 26: await process_frame
		RenderingServer.render_loop_enabled = true
		await process_frame
		cam.make_current()
		await process_frame
		var img := root.get_texture().get_image()
		img.save_jpg(dir.path_join(n + ".jpg"), 0.88)
		print("vue %s · appels %d · triangles %d" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		if OS.get_environment("DETAIL") != "":
			await detail()
	quit(0)

func detail() -> void:
	## Où passent les triangles : chaque maillage est caché à tour de rôle (les dix plus lourds sont imprimés).
	var rows := []
	var tri := func() -> int: return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var groups := {}
	for m in root.find_children("*", "GeometryInstance3D", true, false):
		if m.is_visible_in_tree():
			var key: String = m.name if m is MultiMeshInstance3D and m.get_parent().name == "Flore" and not String(m.name).begins_with("Loin") else ("Flore lointaine" if m.get_parent().name == "Flore" else String(m.get_parent().get_path()).get_slice("/", 3) + "/" + String(m.name).rstrip("0123456789"))
			if not groups.has(key): groups[key] = []
			groups[key].append(m)
	await process_frame
	var all: int = tri.call()
	for k in groups:
		for m in groups[k]: m.visible = false
		await process_frame
		await process_frame
		rows.append([all - int(tri.call()), k, groups[k].size()])
		for m in groups[k]: m.visible = true
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for r in rows.slice(0, 10): print("   ", r)
