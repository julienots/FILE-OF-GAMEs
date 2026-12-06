extends SceneTree
## Captures des animations (Claude) : séquence de mue dans les deux sens, course humaine et course de la créature.
## Rendu réel (pas en --headless) :
## xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --resolution 960x540 -s tests/visual/anim_capture.gd
## Les PNG vont dans $CAPTURE_DIR (défaut : user://captures). Aucune assertion : inspection visuelle.
## Les instants suivent l'horloge de la mue (model.morph), pas l'horloge réelle : le rendu logiciel est lent.
var dir := ""
var g
var cam: Camera3D

func _initialize() -> void:
	run.call_deferred()

func shot(name: String, frames := 0) -> void:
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

func side_view(dist := 3.6) -> void:
	var w: Vector3 = g.player.model.global_position
	cam.look_at_from_position(w + Vector3(dist, 1.55, 1.2), w + Vector3(0, 1.0, 0))

func morph_sequence(prefix: String, moments: Array) -> void:
	var m = g.player.model
	g.player.monster = not g.player.monster
	while m.morph < 0.0:
		await process_frame
	for k in moments:
		while m.morph >= 0.0 and m.morph < k[0]:
			side_view()
			await process_frame
		await shot("%s_%s" % [prefix, k[1]])
	while m.morph >= 0.0:
		await process_frame

func run_past(name: String, frames: int, step: float) -> void:
	var base: Vector3 = g.player.position
	g.player.model.rotation.y = 0.0
	for i in frames:
		g.player.position = base + Vector3(0, 0, -step * i)
		side_view(4.4)
		await process_frame
	await shot(name)

func run() -> void:
	dir = OS.get_environment("CAPTURE_DIR")
	if dir == "":
		dir = ProjectSettings.globalize_path("user://captures")
	DirAccess.make_dir_recursive_absolute(dir)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 30:
		await process_frame
	g.ui.dispatch("play")
	g.ui.until = 0.
	g.air.clock = 150.
	g.player.position = Vector3(0, .2, 8)
	g.player.velocity = Vector3.ZERO
	g.player.monster = false
	for i in 40:
		await process_frame
	cam = Camera3D.new()
	root.add_child(cam)
	cam.fov = 55.0
	cam.make_current()
	side_view()
	await shot("20_mue_avant", 10)
	# Humain → créature, de jour.
	await morph_sequence("21_mue", [[0.12, "a_ramasse"], [0.32, "b_eclat"], [0.48, "c_dissolution"], [0.66, "d_apparition"], [0.88, "e_deploiement"]])
	await shot("21_mue_f_fin", 20)
	# Course de la créature (6 m/s) : allure, inclinaison, poussière.
	await run_past("22_course_creature", 40, 0.1)
	# Créature → humain, de nuit : bords ambrés.
	g.air.clock = 60.
	for i in 30:
		await process_frame
	await morph_sequence("23_retour", [[0.3, "a_eclat"], [0.5, "b_dissolution"], [0.75, "c_apparition"]])
	g.air.clock = 150.
	for i in 30:
		await process_frame
	# Course humaine (4,5 m/s).
	await run_past("24_course_humain", 40, 0.075)
	# Vue du jeu pendant une mue : secousse et champ de vision.
	g.player.camera.make_current()
	g.player.monster = true
	var m = g.player.model
	while m.morph < 0.0 or m.morph < 0.4:
		await process_frame
	await shot("25_mue_vue_jeu")
	g.ready_to_save = false
	quit(0)
