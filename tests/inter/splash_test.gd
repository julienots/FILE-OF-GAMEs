extends SceneTree
## Intro Super Essence (Claude Inter). XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/inter/splash_test.gd
const Splash = preload("res://studio/splash.gd")
var failures := 0
var checks := 0
var ended := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("splash: " + msg)

func _initialize() -> void:
	run.call_deferred()

func touch() -> void:
	var e := InputEventScreenTouch.new()
	e.pressed = true
	e.position = Vector2(100, 100)
	root.push_input(e)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func run() -> void:
	check(Splash.available(), "official logo files present in studio/")
	var mot: Texture2D = load(Splash.WORD)
	var point: Texture2D = load(Splash.DOT)
	check(mot.get_width() == 720 and mot.get_height() == 152, "word image 720x152 (not resized)")
	check(point.get_width() == 720 and point.get_height() == 152, "dot image 720x152, same framing")
	var used := point.get_image().get_used_rect()
	check(used.position.x > 600 and used.size.x < 60, "dot sits right of the word")

	# Premier lancement : intro complète, toucher sans effet
	var s = Splash.new()
	s.finished.connect(func(): ended += 1)
	root.add_child(s)
	await frames(2)
	check(s.playing and not s.skippable, "first run plays and cannot be skipped")
	touch()
	await frames(2)
	check(ended == 0, "touch ignored on first run")
	await frames(60)
	check(s.word.modulate.a > .9 and s.word.scale.x > .6, "word visible after 1 s")
	await frames(110)
	check(ended == 1, "finished after about 2.7 s")
	var cfg := ConfigFile.new()
	check(cfg.load(Splash.SEEN) == OK and cfg.get_value("intro", "seen", false) == true, "first full viewing recorded")

	# Lancements suivants : un toucher passe l'intro
	var s2 = Splash.new()
	s2.finished.connect(func(): ended += 1)
	root.add_child(s2)
	await frames(2)
	check(s2.skippable, "skippable after a full viewing")
	touch()
	await frames(2)
	check(ended == 2, "touch skips the intro")

	# UI-005 : le réglage « Mouvement réduit » du jeu passe l'intro en simple fondu
	var opts := ConfigFile.new()
	opts.set_value("options", "calm", true)
	opts.save(Splash.FIELD)
	var s3 = Splash.new()
	s3.finished.connect(func(): ended += 1)
	root.add_child(s3)
	await frames(2)
	check(s3.reduced and is_equal_approx(s3.word.scale.x, 1.0), "reduced motion setting: fade only, no bounce")
	touch()
	await frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Splash.FIELD))

	# Démarrage complet : intro → chargement réel → bouton → partie
	var boot = load("res://studio/boot.tscn").instantiate()
	root.add_child(boot)
	await frames(2)
	check(boot.get_node_or_null("Splash") != null, "boot plays the studio intro first")
	# --fixed-fps fait défiler les images sans attendre : le chargement en tâche de fond se mesure en temps réel.
	var t0 := Time.get_ticks_msec()
	while boot.state != "ready" and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	check(boot.state == "ready", "loading reaches the ready state (state %s, %.0f %%, %d ms)" % [boot.state, boot.progress, Time.get_ticks_msec() - t0])
	check(is_equal_approx(boot.progress, 100.0), "progress bar at 100 %")
	check(boot.game != null and boot.game.ready_to_save, "game built behind the loading screen")
	check(boot.go.visible and boot.go.size.y >= 48, "play button visible and at least 48 px high")
	check(boot.lore.text in boot.LORE, "a lore line is shown")
	# BOOT-002 : un vrai toucher (pas pressed.emit) doit atteindre le bouton malgré l'interface du jeu dessous.
	await frames(10)
	var c: Vector2 = root.get_final_transform() * boot.go.get_global_rect().get_center()   # coordonnées fenêtre
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = c
		e.pressed = down
		Input.parse_input_event(e)
		await frames(3)
	await frames(30)
	check(boot.state == "done" and boot.game.ui.page == "play", "a real touch on the play button starts the game (state %s, page %s)" % [boot.state, boot.game.ui.page])
	check(boot.game.ui.is_processing_input(), "game input restored once playing")
	check(not paused, "tree unpaused once playing")
	if boot.game: boot.game.ready_to_save = false
	print("splash checks %d, failures %d" % [checks, failures])
	quit(1 if failures else 0)
