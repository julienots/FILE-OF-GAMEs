extends SceneTree
## Captures de contrôle (rendu réel, sous Xvfb) : godot -s tests/claude/ciel_shots.gd -- <dossier>
const Game = preload("res://ciel/game.gd")
var game
var out := "user://shots"
const VIEWS := [
	["01_maison", Vector3(-27, 0.2, 45.2), 0.0, 0.0],
	["02_avenue", Vector3(-40, 0.2, 2), -90.0, 0.0],
	["03_hall", Vector3(14, 0.2, -1.5), 0.0, 0.0],
	["04_toit", Vector3(16, 12.2, -10), 180.0, 12.0],
	["05_place", Vector3(13, 0.2, 2), 0.0, 4.0],
	["06_venelle", Vector3(-3.5, 0.2, 8), 0.0, 0.0],
	["07_boulangerie", Vector3(-14, 0.2, 2.5), 0.0, 0.0],
	["08_dessus", Vector3(4, 30.3, 25), -90.0, -10.0],
	["09_fente", Vector3(12.2, 30.3, 12.5), 180.0, -55.0],
	["10_boucle", Vector3(66, 0.2, 0), -90.0, 0.0],
]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	game = Game.new()
	game.saves.dir = "user://ciel_test_shots"
	game.saves.wipe()
	root.add_child(game)
	for s in game.build_steps():
		s.call()
		await process_frame
	game.show_title()
	for i in 10: await process_frame
	root.get_texture().get_image().save_png(out + "/00_titre.png")
	game.new_game()
	for i in 90: await physics_frame
	root.get_texture().get_image().save_png(out + "/00b_intro.png")
	game.dialogue.stop()
	game.hud.show_dialogue({})
	game.state = "play"
	for v in VIEWS:
		game.player.place(v[1], deg_to_rad(v[2]))
		game.player.set_view(deg_to_rad(v[2]), deg_to_rad(v[3]))
		for i in 20: await physics_frame
		for i in 3: await process_frame
		root.get_texture().get_image().save_png(out + "/" + v[0] + ".png")
	# fin de chapitre : coulisses, fente, porte
	game.memory.set_flag("malik", "helps")
	game.memory.set_flag("elise", "waited")
	game.story.seq = "bache"
	game._apply_world_state()
	game.player.place(Vector3(-3.5, 0.2, 9.0), 0.0)
	game.player.set_view(PI, 2.0 * PI / 180.0)
	for i in 30: await physics_frame
	root.get_texture().get_image().save_png(out + "/11_venelle_drap.png")
	game.enter_ceiling()
	for i in 450: await physics_frame
	game.player.place(Vector3(13.6, 30.3, 12.25), 0.0)
	game.player.set_view(0.0, deg_to_rad(-80))
	for i in 30: await physics_frame
	root.get_texture().get_image().save_png(out + "/12_fente.png")
	game.player.place(Vector3(20.0, 30.3, 12.6), -PI * 0.5)
	for i in 30: await physics_frame
	root.get_texture().get_image().save_png(out + "/13_porte.png")
	print("SHOTS ", out)
	quit(0)
