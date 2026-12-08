extends SceneTree
## Captures d'écran de « Ce qui demeure » (rendu réel : lancer avec un affichage, pas en --headless).
## Usage : xvfb-run godot --rendering-driver opengl3 --resolution 1280x720 -s tests/claude/demeure_shots.gd -- <dossier>
const App = preload("res://demeure/app.gd")
const Main = preload("res://demeure/main.gd")
const World = preload("res://demeure/sim/world.gd")
var out := "user://shots"
var app

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func shot(name: String) -> void:
	await frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("capture ", name)

func _run() -> void:
	# écran de chargement (intro passée)
	var main = Main.new()
	root.add_child(main)
	var t0 := Time.get_ticks_msec()
	while not main.ready_to_play and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
	await frames(30)
	await shot("01_chargement")
	main.queue_free()
	await frames(3)
	# un monde de 45 ans
	app = App.new()
	app.store.dir = "user://demeure_shots"
	app.store.wipe()
	root.add_child(app)
	for s in app.build_steps():
		while not s[1].call():
			await process_frame
	app.begin()
	await frames(10)
	await shot("02_titre")
	app._show_setup()
	await shot("03_fondation")
	app._close_modal()
	var w = app.world
	for y in range(15, 45):
		for x in range(25, 70):
			if not w.planted and w.land_biome(w.idx(x, y)) == 3 and w.site_score(x, y, 10) > 24:
				w.plant(x, y)
	for i in 540:
		w.tick()
	app.state = "live"
	app._set_hud_visible(true)
	app.clock.last_real = 0
	app.clock.due(Time.get_unix_time_from_system())
	app.map.refresh_all()
	app.map.fit()
	app._refresh_hud()
	app.map._hour_override = 14.0
	await shot("04_carte_jour")
	var t: Dictionary = w.alive_towns()[0]
	for o in w.alive_towns():
		if float(o["p"]) > float(t["p"]):
			t = o
	app.map.focus(Vector2i(int(t["x"]), int(t["y"])), 1.8)
	await frames(50)
	app._select(int(t["id"]))
	await shot("05_ville")
	app.map._hour_override = 23.0
	await frames(5)
	await shot("06_nuit")
	app.map._hour_override = 14.0
	app._hide_card()
	app.map.fit()
	for tab in ["chronique", "peuples", "agents", "agir", "boutures", "options"]:
		app._open_panel(tab)
		await shot("07_" + tab)
	app._close_panel()
	app.months_away = 37
	app.seen_ev = w.ev_total - 12
	app.saved_pop = w.population() - 400
	app._show_recap()
	await shot("08_absence")
	app.store.wipe()
	quit(0)
