extends SceneTree
## Joueur au hasard : toute la carte, toutes les créatures, toutes les heures, menus, sauvegarde et relecture.
## Ne vérifie pas une règle précise : rien ne doit planter, sortir du monde, devenir infini ni fuir en mémoire.
## GRAINE=7 TOURS=60 XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/claude/monkey_test.gd
const HUNT = preload("res://hunt/hunt.gd")
const WORLD = preload("res://world.gd")
const KEYS := [KEY_W, KEY_A, KEY_S, KEY_D]
var failures := 0
var checks := 0
var g
var r := RandomNumberGenerator.new()
var held := -1
var trail := ""

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("monkey: %s · %s" % [msg, trail])

func _initialize() -> void:
	run.call_deferred()

func hold(key: int) -> void:
	for k in [held, key]:
		if k >= 0:
			var e := InputEventKey.new()
			e.keycode = k
			e.physical_keycode = k
			e.pressed = k == key
			Input.parse_input_event(e)
	held = key

func boot() -> void:
	g = HUNT.new()
	root.add_child(g)
	g.lore.seen = true
	g.ui.dispatch("play")
	for i in 3:
		await physics_frame

func spots() -> Array:
	var out := [Vector3(0, .3, 26), Vector3(178, .3, 20), Vector3(178, .3, -30), WORLD.LAIR + Vector3(0, .3, 3), Vector3(-150, .3, 0)]
	for k in WORLD.ZONES:
		out.append(WORLD.ZONES[k][2] + Vector3(0, .3, 0))
	for f: Transform3D in g.village.frames:
		out.append(f * Vector3(0, .3, 1.5))
	for l in [Vector3(0, .3, 2), Vector3(-5, .3, -5), Vector3(5, 3.6, 0), Vector3(0, -2.6, -5), Vector3(0, 6.6, 0)]:
		out.append(g.manor.FRAME * l)
	for i in 8:
		out.append(Vector3(r.randf_range(-360, 360), .3, r.randf_range(-360, 360)))
	return out

func sane() -> void:
	var p: Vector3 = g.player.global_position
	check(p.is_finite() and g.player.velocity.is_finite(), "position finie")
	check(maxf(absf(p.x), absf(p.z)) < WORLD.WIDE_EDGE + 3.0 and p.y > -4.2 and p.y < 22.0, "dans le monde %s" % p)
	check(g.hp >= 0.0 and g.hp <= g.MAX_HP and g.hunger >= 0.0 and g.hunger <= 100.0 and g.alert >= 0.0 and g.alert <= 100.0, "jauges bornées")

func run() -> void:
	r.seed = int(OS.get_environment("GRAINE")) if OS.get_environment("GRAINE") != "" else 7
	var tours := int(OS.get_environment("TOURS")) if OS.get_environment("TOURS") != "" else 27
	for s in 2:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(HUNT.FILE + str(s)))
	await boot()
	var early := 0.0
	var biggest := 0
	for t in tours:
		var all := spots()
		var spot: Vector3 = all[r.randi() % all.size()]
		# Une fois sur deux, au contact de quelqu'un : habitant, citadin ou bête.
		var folk: Array = ([g.village.residents, g.town.list, g.fauna.list][t % 3] as Array).filter(func(w): return w["state"] != "dead")
		if r.randf() < .5 and not folk.is_empty():
			spot = folk[r.randi() % folk.size()]["pos"] + Vector3(0, .3, .8)
			g.player.monster = true
			g.hp = g.MAX_HP
		g.player.global_position = spot
		g.player.velocity = Vector3.ZERO
		g.air.clock = r.randf() * 240.0 + 240.0 * (t % 5)
		trail = "tour %d lieu %s espèce %d %s" % [t, spot.round(), g.species, g.village.phase()]
		for burst in 6:
			hold(KEYS[r.randi() % 4] if r.randf() < .85 else -1)
			g.player.yaw = r.randf() * TAU
			var id: String = ["attack", "attack", "interact", "interact", "power", "transform", "jump", "cycle"][r.randi() % 8]
			trail = trail.get_slice(" >", 0) + " > " + id
			g.ui.dispatch(id)
			if r.randf() < .12:
				for menu in ["pause", ["map", "journal", "options", "creature", "save"][r.randi() % 5]]:
					g.ui.dispatch(menu)
					await process_frame
			for i in 32:
				await physics_frame
			if g.ui.page != "play":
				g.ui.dispatch("play")
			sane()
		if t % 9 == 8:
			# Sauver, tout jeter, relire : la partie revient à l'identique.
			hold(-1)
			var before := [g.kills, g.nights, g.player.monster, g.species, g.village.alive(), g.lore.found.size(), g.lore.echoes.size()]
			check(g.save_game(), "sauvegarde écrite")
			biggest = maxi(biggest, FileAccess.get_file_as_bytes(HUNT.FILE + str(g.generation % 2)).size())
			g.ready_to_save = false
			g.queue_free()
			await process_frame
			await process_frame
			await boot()
			var after := [g.kills, g.nights, g.player.monster, g.species, g.village.alive(), g.lore.found.size(), g.lore.echoes.size()]
			check(before == after, "relecture fidèle %s -> %s" % [before, after])
			var weight := Performance.get_monitor(Performance.OBJECT_COUNT)
			if early == 0.0:
				early = weight
			else:
				check(weight < early * 1.15, "pas de fuite d'objets (%d puis %d)" % [early, weight])
	check(biggest < HUNT.MAX_SAVE / 2, "sauvegarde loin de sa limite (%d octets)" % biggest)
	hold(-1)
	g.ready_to_save = false
	print("monkey checks %d, failures %d · %d octets · %d tués" % [checks, failures, biggest, g.kills])
	quit(1 if failures else 0)
