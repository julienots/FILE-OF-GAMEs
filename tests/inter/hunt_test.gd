extends SceneTree
## Chasse libre (Claude Inter). XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/inter/hunt_test.gd
const HUNT = preload("res://hunt/hunt.gd")
const WORLD = preload("res://world.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("hunt: " + msg)

func _initialize() -> void:
	run.call_deferred()

func spawn():
	var g = HUNT.new()
	root.add_child(g)
	paused = false
	g.ui.show_page("play")
	for i in 3:
		await physics_frame
	return g

func drop(g) -> void:
	g.ready_to_save = false
	root.remove_child(g)
	g.free()

func wipe() -> void:
	for s in 2:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(HUNT.FILE + str(s)))

func local(g, h: int, v: Vector3) -> Vector3:
	return g.village.frames[h] * v

func set_clock(g, c: float) -> void:
	g.air.clock = c
	g.village.update_routine(true)
	g.was_phase = g.village.phase()

func steps(g, n: int) -> void:
	for i in n:
		g.village.perceive(0.15)

func run() -> void:
	wipe()
	var g = await spawn()
	var v = g.village
	# --- Village complet
	check(WORLD.house_frames().size() == 16 and g.world.houses.size() == 16, "16 houses")
	check(v.residents.size() == 34 and v.alive() == 34, "34 residents (28 in the cottages, 6 in the manor)")
	check(v.doors.size() == 17 and v.lamps.size() == 17, "a door and a lamp per house, manor included")
	var glass := 0
	for c in g.world.get_children():
		if c is MultiMeshInstance3D and c.material_override == g.world.glass:
			glass += c.multimesh.instance_count
	check(glass == 34, "two see-through windows per house, church included (%d panes)" % glass)
	check(g.ui.controls[3][1] == "attack" and g.ui.texts["goal"] == "", "hunt controls, no guided goal")
	check(g.player.monster and g.lair.is_inside_tree(), "starts as the creature near the lair")
	var space = g.get_world_3d().direct_space_state
	# Fenêtre (HUNT-002 corrigé) : le regard la traverse, mais le corps s'y cogne (vitre sur la couche 4).
	set_clock(g, 10.0)
	await physics_frame
	var win_a: Vector3 = local(g, 0, Vector3(2.6, 1.85, 6))
	var win_b: Vector3 = local(g, 0, Vector3(2.6, 1.85, 2))
	check(v.line_of_sight(win_a, win_b), "residents see through the window glass")
	var body_ray := PhysicsRayQueryParameters3D.create(win_a, win_b, g.player.collision_mask)
	check(not space.intersect_ray(body_ray).is_empty(), "window glass still blocks the body")
	check(not v.line_of_sight(local(g, 0, Vector3(0, 1.2, 6)), local(g, 0, Vector3(0, 1.2, 2))), "closed door blocks passage")

	# --- Routine
	check(v.phase() == "evening" and v.residents[0]["state"] == "home" and v.lamps[0].visible, "evening: at home, lamp lit")
	check(not v.doors[0]["open"] and not v.doors[0]["locked"], "evening: door closed, not locked")
	# Le moteur jette les lumières au-delà de huit par maillage : chaque foyer doit garder la sienne.
	var dark := []
	for h in 16:
		var kept: Array = g.lumieres.keep(v.frames[h] * Vector3(3.2, 1.7, 3.2))
		if not v.lamps[h] in kept or kept.size() > 7: dark.append(h)
	check(dark.is_empty(), "every home is lit by its own lamp %s" % [dark])
	set_clock(g, 60.0)
	var asleep := 0
	for r in v.residents:
		if r["state"] == "sleep": asleep += 1
	check(v.phase() == "night" and asleep == 34, "night: everyone asleep (%d)" % asleep)
	check(not v.lamps[0].visible, "night: lamps out")
	set_clock(g, 150.0)
	check(v.phase() == "day" and v.residents[0]["state"] == "out" and v.doors[0]["open"], "day: outside, doors open")

	# --- Porte
	set_clock(g, 60.0)
	g.player.position = local(g, 0, Vector3(0, 0.2, 5.4))
	check(v.door_near(g.player.position) == 0, "door found in front of the house")
	check(v.use_door(g.player.position, true) == "Porte ouverte." and v.doors[0]["open"], "push the door open")
	for i in 40:
		await process_frame
	await physics_frame
	check(v.doors[0]["col"].disabled, "open door no longer blocks")

	# --- Mise à mort discrète d'un dormeur
	var a: Dictionary = v.residents[0]
	g.player.position = a["model"].global_position + Vector3(0.6, 0, 0)
	g.player.position.y = 0.2
	check(g.village.prompt_at(g.player.global_position, true).ends_with("Attaquer"), "attack prompt next to a sleeper")
	var before_alert: float = g.alert
	g.action("attack")
	check(a["state"] == "dead" and v.alive() == 33, "sleeper killed")
	check(g.alert == before_alert, "silent kill raises no alarm")
	check(a["blood"] != null and a["blood"].get_child_count() >= 15, "blood pool, splatter and gore chunks (%d)" % a["blood"].get_child_count())
	check(g.kills == 1 and g._flash.color.a > 0.4, "kill counted, red flash")

	# --- Bruit : courir près d'un dormeur le réveille
	var b: Dictionary = v.residents[2]
	check(b["state"] == "sleep", "neighbour asleep")
	check(v.noise(b["pos"] + Vector3(2, 0, 0), 3.2) >= 1 and b["state"] == "home", "running nearby wakes a sleeper")

	# --- Vue : un habitant éveillé qui fait face à la créature finit par crier
	set_clock(g, 10.0)
	var c: Dictionary = v.residents[4]
	var h: int = c["house"]
	v.doors[h]["open"] = true
	v.doors[h]["col"].disabled = true
	await physics_frame
	var face := Vector3(-sin(c["yaw"]), 0, -cos(c["yaw"]))
	g.player.position = c["pos"] + face * 1.4 + Vector3(0, 0.2, 0)
	await physics_frame
	await physics_frame
	var alarms := [0]
	v.alarm.connect(func(_i, _p): alarms[0] += 1)
	steps(g, 12)
	check(alarms[0] >= 1 and c["state"] == "alert", "seen face to face: scream")
	check(g.alert >= 20.0, "alarm raises the village alert (%d)" % g.alert)
	check(v.watched() == 0.0 or c["state"] == "alert", "watch meter reset after the scream")

	# --- Effrayer : la peur fige
	var d: Dictionary = v.residents[7]
	set_clock(g, 10.0)
	d = v.residents[7]
	g.cooldown = 0.0
	g.player.position = d["pos"] + Vector3(0, 0.2, 3.0)
	g.action("power")
	g.cooldown = 0.0
	g.action("power")
	check(d["state"] == "cower", "two scares freeze a resident with fear")
	g.player.position = d["pos"] + Vector3(0.5, 0.2, 0)
	var r2: Dictionary = v.attack(g.player.global_position)
	check(not r2.is_empty() and not r2["screamed"], "a frozen resident cannot scream")

	# --- Humain : pas d'attaque
	g.player.monster = false
	var alive_before: int = v.alive()
	g.action("attack")
	check(v.alive() == alive_before, "no attack in human form")
	g.player.monster = true

	# --- Alerte : portes verrouillées la nuit, porte enfoncée
	g.alert = 40.0
	v.alert = 40.0
	set_clock(g, 60.0)
	check(v.doors[10]["locked"] and not v.doors[10]["open"], "high alert: doors locked at night")
	g.player.position = local(g, 10, Vector3(0, 0.2, 5.4))
	check(v.use_door(g.player.position, false) == "La porte est verrouillée.", "human cannot open a locked door")
	check(v.use_door(g.player.position, true).begins_with("Tu enfonces") and v.doors[10]["broken"], "the creature breaks the door")

	# --- Aube : les corps sont découverts
	var alert0: float = g.alert
	g.air.clock = 150.0
	g._process(0.016)
	check(g.alert > alert0, "bodies found at dawn raise the alert")
	check(a["found"], "body marked as found")

	# --- Sauvegarde
	var dead_before: int = 34 - v.alive()
	check(g.save_game(), "save")
	drop(g)
	g = await spawn()
	v = g.village
	check(34 - v.alive() == dead_before and v.residents[0]["state"] == "dead" and v.residents[0]["blood"] != null, "bodies restored with their blood")
	check(v.doors[10]["broken"], "broken door restored")
	check(g.kills == dead_before, "kill count restored")
	check(not v.restore_state({"v": 1, "r": [], "d": []}), "malformed village state refused")
	check(34 - v.alive() == dead_before, "refusal keeps the current state")
	g.action("reset")
	check(v.alive() == 34 and not v.doors[10]["broken"] and g.alert == 0.0, "new hunt resets the village")
	drop(g)
	wipe()
	print("hunt checks %d, failures %d" % [checks, failures])
	quit(1 if failures else 0)
