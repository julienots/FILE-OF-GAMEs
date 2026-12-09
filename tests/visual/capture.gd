extends SceneTree
## Captures d'écran pour inspection visuelle (Claude Inter). Rendu réel : pas en --headless.
## xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --resolution 960x540 -s tests/visual/capture.gd
## Les PNG vont dans $CAPTURE_DIR (défaut : user://captures). Ne fait aucune assertion.
const BOOT = preload("res://studio/boot.tscn")
const WORLD = preload("res://world.gd")
var dir := ""
var g
var started := 0

func _initialize() -> void:
	run.call_deferred()

func shot(name: String, frames := 20) -> void:
	for i in frames:
		await process_frame
	var img := root.get_texture().get_image()
	if img == null or img.is_empty():
		print("capture %s: aucune image (rendu indisponible)" % name)
		return
	img.save_png(dir.path_join(name + ".png"))
	var small := img.duplicate()
	small.resize(800, int(800.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)
	small.save_jpg(dir.path_join(name + ".jpg"), 0.82)
	print("capture %s %s" % [name, img.get_size()])

func look_from(pos: Vector3, target: Vector3) -> void:
	g.player.position = pos
	g.player.velocity = Vector3.ZERO
	var d := target - pos
	var yaw := atan2(-d.x, -d.z)
	g.player.yaw = yaw
	g.player._look_yaw = yaw

func run() -> void:
	dir = OS.get_environment("CAPTURE_DIR")
	if dir == "":
		dir = ProjectSettings.globalize_path("user://captures")
	DirAccess.make_dir_recursive_absolute(dir)
	var boot = BOOT.instantiate()
	root.add_child(boot)
	started = Time.get_ticks_msec()
	# Intro studio : instants mesurés en temps réel (le rendu logiciel est lent).
	var splash = boot.get_node_or_null("Splash")
	for moment in [[0.45, "00a_intro_mot"], [1.0, "00b_intro_point"], [1.25, "00c_intro_reflet"], [1.9, "00d_intro_studio"]]:
		while is_instance_valid(splash) and splash.elapsed < moment[0]:
			await process_frame
		await shot(moment[1], 0)
	while is_instance_valid(splash):
		await process_frame
	await shot("00e_chargement", 2)
	while boot.state != "ready":
		await process_frame
	await shot("00f_pret", 4)
	g = boot.game
	boot.start()
	await shot("01a_entree", 30)
	# Le menu titre n'apparaît plus au lancement (l'écran de chargement le remplace) ; vérifié ici pour le style.
	g.ui.show_page("title")
	await shot("01_titre", 10)
	g.ui.dispatch("play")
	g.air.clock = 150.
	await shot("02_hud_depart")
	var entrance: Vector3 = (g.lair.to_global(Vector3(0, 0, 1)) - g.lair.global_position).normalized()
	look_from(WORLD.LAIR + entrance * 11 + Vector3.UP * .2, WORLD.LAIR)
	await shot("03_repaire_entree")
	look_from(WORLD.LAIR + entrance * 28 + Vector3.UP * .2, WORLD.LAIR)
	await shot("03b_sentier_depuis_village")
	look_from(g.lair.to_global(Vector3(0, 0, 1.5)) + Vector3.UP * .2, g.lair.to_global(Vector3(0, 0, -3)))
	g.refresh()
	await shot("04_repaire_interieur")
	g.ui.toast("Nouvelle quête · Un nid pour l'hiver — Le repaire est froid. Une créature a le droit d'avoir ses habitudes.")
	await shot("05_message_long")
	for site in WORLD.PLACES:
		var c: Vector3 = WORLD.PLACES[site][0]
		look_from(c + Vector3(0, .2, 7), c)
		await shot("06_lieu_" + site.to_lower())
	look_from(WORLD.LAKE + Vector3(-10, .2, 4), WORLD.LAKE)
	await shot("07_lac_rive")
	g.air.clock = 60.
	g.ui.until = 0.
	look_from(WORLD.LAIR + entrance * 10 + Vector3.UP * .2, WORLD.LAIR)
	await shot("08_repaire_nuit", 30)
	g.lair.visits = 1
	g.refresh()
	g.ui.dispatch("pause")
	g.ui.dispatch("map")
	await shot("09_plan")
	g.ui.dispatch("back")
	g.ui.dispatch("journal")
	await shot("10_registre")
	g.ui.dispatch("back")
	g.ui.dispatch("options")
	await shot("10b_reglages")
	g.ui.dispatch("back")
	g.ui.dispatch("play")
	root.size = Vector2i(640, 360)
	await creature_shots()
	await hunt_shots()
	DisplayServer.window_set_size(Vector2i(640, 360))
	g.air.clock = 150.
	look_from(Vector3(0, .2, 6), Vector3(0, 0, -20))
	g.refresh()
	await shot("11_hud_640x360", 30)
	g.ready_to_save = false
	quit(0)

func creature_shots() -> void:
	## Forme créature (l'Écho du déversoir) : de dos (caméra du jeu), de profil en marche, de face, de nuit.
	g.air.clock = 150.
	g.ui.until = 0.
	look_from(Vector3(0, .2, 6), Vector3(0, 0, -20))
	g.player.monster = true
	await shot("12_creature_dos", 90)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var base: Vector3 = g.player.position
	for i in 24:
		g.player.position = base + Vector3(0, 0, -.11 * i)
		var w: Vector3 = g.player.model.global_position
		cam.look_at_from_position(w + Vector3(4.2, 1.5, -.6), w + Vector3(0, 1.0, -.3))
		await process_frame
	await shot("13_creature_profil_marche", 0)
	var m: Vector3 = g.player.model.global_position
	cam.look_at_from_position(m + Vector3(.9, 1.25, -4.2), m + Vector3(0, 1.1, -1.0))
	await shot("14_creature_face", 20)
	g.air.clock = 60.
	cam.look_at_from_position(m + Vector3(2.6, 1.3, -3.2), m + Vector3(0, 1.1, -.6))
	await shot("15_creature_nuit", 40)
	cam.queue_free()
	g.player.camera.make_current()
	g.player.monster = false

func hunt_shots() -> void:
	## Chasse libre : maisons éclairées le soir, habitants vus par la fenêtre, chambre de nuit, mise à mort, HUD, plan.
	var v = g.village
	g.air.clock = 12.
	v.update_routine(true)
	g.was_phase = v.phase()
	g.ui.until = 0.
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var f: Transform3D = v.frames[1]
	g.player.position = f * Vector3(0, .2, 9)
	cam.look_at_from_position(f * Vector3(-5, 2.2, 13), f * Vector3(0, 1.6, 2))
	await shot("16_maisons_soir", 40)
	cam.look_at_from_position(f * Vector3(2.4, 1.75, 5.6), f * Vector3(2.4, 1.2, -1.5))
	await shot("17_par_la_fenetre", 20)
	# Nuit : la créature est entrée, les habitants dorment.
	g.air.clock = 70.
	v.update_routine(true)
	g.was_phase = v.phase()
	v.doors[1]["open"] = true
	g.player.monster = true
	g.player.position = f * Vector3(0.6, .2, 1.0)
	cam.look_at_from_position(f * Vector3(1.6, 2.6, 2.6), f * Vector3(-2.4, 0.9, -1.0))
	await shot("18_chambre_nuit", 40)
	# Mise à mort au soir, lampe allumée, par-derrière.
	g.air.clock = 12.
	v.update_routine(true)
	g.was_phase = v.phase()
	var r: Dictionary = v.residents[2]
	var face := Vector3(-sin(r["yaw"]), 0, -cos(r["yaw"]))
	g.player.position = r["pos"] - face * 1.0 + Vector3(0, .2, 0)
	g.action("attack")
	for i in 30:
		await process_frame
	cam.look_at_from_position(r["pos"] + Vector3(1.8, 2.2, 1.8), r["pos"] + Vector3(0, .3, 0))
	await shot("19_mise_a_mort", 60)
	cam.queue_free()
	g.player.camera.make_current()
	g.player.position = v.frames[2] * Vector3(0, .2, 5.3)
	look_from(g.player.position, v.frames[2] * Vector3(0, .2, 0))
	g.refresh()
	await shot("20_hud_chasse", 20)
	g.ui.dispatch("pause")
	g.ui.dispatch("map")
	await shot("21_plan_chasse", 10)
	g.ui.dispatch("back")
	g.ui.dispatch("play")
