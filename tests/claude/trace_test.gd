extends SceneTree
## Tests du journal de démarrage (Claude, CRASH-001). Lancer :
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/claude/trace_test.gd
const Trace = preload("res://common/trace.gd")
const TraceWatch = preload("res://common/trace_watch.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("trace: " + msg)

func _initialize() -> void:
	run.call_deferred()

func lines() -> PackedStringArray:
	return FileAccess.get_file_as_string(Trace.PATH).strip_edges().split("\n", false)

func lift(pos: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = pos
		e.pressed = pressed
		root.push_input(e, true)   # coordonnées de l'interface (960×540), quelle que soit la fenêtre
		await process_frame
	await process_frame

func frames_n(n: int) -> void:
	for i in n:
		await process_frame

func plant(text: String) -> void:
	var f := FileAccess.open(Trace.PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func run() -> void:
	# --- Détection
	check(not Trace.crashed(""), "empty journal is not a crash")
	check(not Trace.crashed("1 ms · image 1 · démarrage\n9 ms · image 600 · stable\n"), "journal ending on stable is clean")
	check(Trace.crashed("1 ms · image 1 · démarrage\n5 ms · image 9 · toucher pour jouer\n"), "journal stopping early is a crash")

	# --- Premier lancement : pas de rapport, journal neuf
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Trace.PATH))
	check(Trace.begin() == "", "first launch: no report")
	check(lines().size() == 1 and lines()[0].contains("démarrage"), "fresh journal starts with démarrage")
	Trace.mark("toucher pour jouer")
	Trace.once("son : step")
	Trace.once("son : step")
	check(lines().size() == 3, "once() writes a key a single time (%d lines)" % lines().size())

	# --- Lancement après un arrêt brutal : rapport avec les dernières étapes
	var report := Trace.begin()
	check(report.contains("Dernières étapes") and report.contains("toucher pour jouer") and report.contains("son : step"), "report names the last steps")
	check(FileAccess.get_file_as_string(Trace.REPORT_PATH) == report, "report saved to a file")
	check(lines().size() == 1, "journal restarted after the report")
	check(Trace.active(), "journal active after begin")

	# --- Après « stable » : plus rien n'est écrit, et le lancement suivant est propre
	Trace.mark(Trace.STABLE)
	Trace.mark("après")
	check(lines()[lines().size() - 1].ends_with(Trace.STABLE) and not Trace.active(), "nothing written after stable")
	check(Trace.begin() == "", "clean previous run: no report")

	# --- Rapport borné : 6 étapes maximum, lignes système coupées
	var long := ""
	for i in 20:
		long += "%d ms · image %d · étape %d\n" % [i, i, i]
	var r := Trace.build_report(long, PackedStringArray(["x".repeat(400)]))
	check(r.contains("étape 19") and not r.contains("étape 13"), "report keeps the 6 last steps")
	check(r.contains("Système") and not r.contains("x".repeat(141)), "system lines cut at 140 characters")

	# --- Journal système : lancement actuel écarté, niveaux I/D écartés, signaux gardés
	var sample := PackedStringArray([
		"I/godot   (  812): Godot Engine v4.5.1",
		"E/godot   (  812): ERROR: Shader compile failed",
		"F/libc    (  812): Fatal signal 11 (SIGSEGV), code 1 in tid 830 (GLThread 9)",
		"I/DEBUG   (  840):       #00 pc 0000 libGLES_mali.so",
		"F/DEBUG   (  840):       #00 pc 0001234  /vendor/lib64/egl/libGLES_mali.so",
		"E/godot   ( 1203): ERROR: current launch",
		"I/HostConnection( 812): noise",
	])
	var kept := Trace.filter_logcat(sample, 1203)
	check(kept.size() == 3, "logcat filter keeps 3 lines (%d)" % kept.size())
	check(not "\n".join(kept).contains("current launch") and "\n".join(kept).contains("SIGSEGV"), "current launch dropped, signal kept")
	check(Trace.exit_line(5, 11, "crash").contains("PLANTAGE NATIF"), "native crash reason named")
	check(Trace.exit_line(null, null, null).contains("inconnue"), "unknown reason tolerated")

	# --- Veilleur : images notées, puis stable après 10 s, puis retiré
	Trace.begin()
	var w := TraceWatch.new()
	root.add_child(w)
	for i in 32:
		await process_frame
	check(FileAccess.get_file_as_string(Trace.PATH).contains("jeu, image 30"), "watch notes early frames")
	for i in 620:
		await process_frame
	check(lines()[lines().size() - 1].ends_with(Trace.STABLE), "watch writes stable after 10 s")
	check(not is_instance_valid(w), "watch removes itself")

	# --- Écran de démarrage : rapport affiché après un arrêt brutal
	plant("1 ms · image 1 · démarrage\n2 ms · image 2 · toucher pour jouer\n")
	var boot = load("res://studio/boot.tscn").instantiate()
	root.add_child(boot)
	await process_frame
	var panel: Node = boot.screen.find_child("Rapport", true, false)
	check(panel != null, "boot shows the crash report")
	var text_ok := false
	if panel:
		for c in panel.get_children():
			if c is Label and c.text.contains("toucher pour jouer"):
				text_ok = true
	check(text_ok, "report text on screen")
	check(Trace.active() and lines()[0].contains("démarrage"), "boot opened a new journal")
	# Attendre la fin du chargement en arrière-plan avant de quitter.
	var t0 := Time.get_ticks_msec()
	while boot.state != "ready" and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	check(boot.state == "ready", "village built behind the report (%s)" % boot.state)

	# --- Doigt (CRASH-001 suite) : les Button ne reçoivent pas le tactile, boot.gd le traite
	await lift(Vector2(480, 100))
	check(is_instance_valid(panel) and boot.state == "ready", "touch outside the close button keeps the report")
	var close: Control = panel.get_node("Fermer")
	await lift(close.get_global_rect().get_center())
	check(not is_instance_valid(panel), "finger closes the report (bouton %s, fenêtre %s)" % [close.get_global_rect() if is_instance_valid(close) else "libéré", root.get_visible_rect().size])
	check(boot.state == "ready", "closing the report does not start the game")
	await lift(Vector2(480, 370))
	check(boot.state == "done", "finger on the loading screen starts the game (%s)" % boot.state)
	await frames_n(30)
	print("trace checks %d, failures %d" % [checks, failures])
	quit(0 if failures == 0 else 1)
