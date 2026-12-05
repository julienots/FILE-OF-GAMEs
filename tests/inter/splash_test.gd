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

	# Le jeu lance l'intro par-dessus le titre
	var g = preload("res://game.gd").new()
	root.add_child(g)
	check(g.get_node_or_null("Splash") != null, "game adds the studio intro")
	g.ready_to_save = false
	print("splash checks %d, failures %d" % [checks, failures])
	quit(1 if failures else 0)
