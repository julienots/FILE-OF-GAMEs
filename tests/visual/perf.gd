extends SceneTree
## Sonde de performance (lot 2, Claude Inter). Mesure indicative, sans assertion :
## parcours fixe du carrefour au repaire, en soirée (lampes allumées), dans la chasse libre (jeu livré).
## En CI : une fois en --headless (logique seule), une fois sous Xvfb/Mesa (rendu logiciel).
## Les chiffres ne représentent PAS un téléphone ; ils servent à repérer les régressions.
const GAME = preload("res://hunt/hunt.gd")
const WORLD = preload("res://world.gd")
const FRAMES := 600

func _initialize() -> void:
	run.call_deferred()

func pct(a: Array, p: float) -> float:
	var s := a.duplicate()
	s.sort()
	return s[clampi(int(p * (s.size() - 1)), 0, s.size() - 1)]

func run() -> void:
	var g = GAME.new()
	root.add_child(g)
	g.lore.seen = true  # le prologue animé prendrait la caméra
	g.ui.dispatch("play")
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	g.air.clock = 10.
	g.village.update_routine(true)
	for i in 30:
		await process_frame
	var path := [Vector3(0, .2, 30), Vector3(0, .2, 0), Vector3(-17, .2, 16), WORLD.LAIR + Vector3(0, .2, 0)]
	var frames := []
	var process := []
	var last := Time.get_ticks_usec()
	for i in FRAMES:
		var t := float(i) / (FRAMES - 1) * (path.size() - 1)
		var k := mini(int(t), path.size() - 2)
		var a: Vector3 = path[k]
		var b: Vector3 = path[k + 1]
		g.player.position = a.lerp(b, t - k)
		var d := b - a
		g.player.yaw = atan2(-d.x, -d.z)
		g.player._look_yaw = g.player.yaw
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		process.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		last = now
	var mode := "headless" if DisplayServer.get_name() == "headless" else DisplayServer.get_name() + "/" + RenderingServer.get_video_adapter_name()
	print("perf %s · trame p50 %.2f ms p95 %.2f ms max %.2f ms · traitement p50 %.2f ms p95 %.2f ms · objets %d · mémoire statique %.1f Mo · appels de dessin %d" % [
		mode, pct(frames, .5), pct(frames, .95), pct(frames, 1.), pct(process, .5), pct(process, .95),
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	g.ready_to_save = false
	quit(0)
