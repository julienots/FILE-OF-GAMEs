extends SceneTree
## IA des habitants, veilleurs, corps à cacher, gore et carte (Claude Inter, 2026-12-06).
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/inter/ai_test.gd
const HUNT = preload("res://hunt/hunt.gd")
const VILLAGE = preload("res://hunt/village.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("ai: " + msg)

func _initialize() -> void:
	run.call_deferred()

func wipe() -> void:
	for s in 2:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(HUNT.FILE + str(s)))

func sim(v, seconds: float) -> void:
	for i in int(seconds / 0.1):
		v._process(0.1)

func cottage(v, h: int) -> Array:
	var out := []
	for r in v.residents:
		if r["house"] == h:
			out.append(r)
	return out

func run() -> void:
	wipe()
	var g = HUNT.new()
	root.add_child(g)
	paused = false
	g.ui.show_page("play")
	for i in 3:
		await physics_frame
	var v = g.village
	var w = g.watch
	g.player.position = Vector3(-45, 0.2, -45)
	g.air.clock = 30.0
	v.update_routine(true)
	await physics_frame

	# --- Les chaumières vivent (HUNT-001)
	var r0: Dictionary = cottage(v, 1)[0]
	var start: Vector3 = r0["pos"]
	var moved := 0
	var acts := {}
	for t in 40:
		sim(v, 1.0)
		for r in v.residents:
			if not r.has("manor") and r["act"] != "":
				acts[r["act"]] = true
	for r in v.residents:
		if not r.has("manor") and r["state"] == "home" and r["pos"].distance_to(v.frames[r["house"]] * VILLAGE.SPOTS[r["slot"]][0]) > 0.5:
			moved += 1
	check(moved >= 8, "cottage residents walk around their house (%d away from their first spot)" % moved)
	check(acts.size() >= 4, "varied cottage activities (%s)" % str(acts.keys()))
	check(v.inside(r0["pos"]) == 1, "they stay inside their own house")
	# Enquête : un bruit dehors, on va guetter à la fenêtre.
	var r1: Dictionary = cottage(v, 2)[0]
	r1["path"] = []
	r1["wait"] = 50.0
	r1["sus"] = 0.0
	v.noise(v.frames[2] * Vector3(2.6, 0, 7.5), 7.0)
	check(r1["act"] == "guette par la fenêtre" and not r1["path"].is_empty(), "a loud noise outside: goes to the window (%s)" % r1["act"])
	sim(v, 6.0)
	check(r1["pos"].distance_to(v.frames[2] * Vector3(2.6, 0, 3.35)) < 0.3, "reached the window")

	# --- Veilleurs
	check(w.list.size() == 2 and w.alive() == 2, "two lantern watchmen")
	var hector: Dictionary = w.list[0]
	check(hector["state"] == "patrol" and hector["light"].visible, "evening: on patrol with a lit lantern")
	var walked := 0.0
	for i in 100:
		var p0: Vector3 = hector["pos"]
		v._process(0.1)
		walked += hector["pos"].distance_to(p0)
	check(walked > 7.0, "the watchman walks his round (%.1f m in 10 s)" % walked)
	# Un cri : le veilleur le plus proche accourt et fouille.
	var victim: Dictionary = cottage(v, 3)[0]
	v.scream(victim)
	var searching := 0
	for x in w.list:
		if x["state"] == "search":
			searching += 1
	check(searching == 1, "a scream sends the nearest watchman to search (%d)" % searching)
	# Il voit la créature en face : il la suit et sonne le tocsin.
	var bells := [0]
	w.tocsin.connect(func(_id, _p): bells[0] += 1)
	w._bell_wait = 0.0
	v.reset()
	g.alert = 0.0
	hector = w.list[0]
	hector["path"] = []
	hector["wait"] = 99.0
	w._put(hector, Vector3(0, 0, -20), 0.0)
	g.player.position = Vector3(0, 0.2, -26)
	g.player.monster = true
	for i in 6:
		await physics_frame
	for i in 12:
		w._perceive(0.15)
	check(hector["state"] == "track" and bells[0] == 1, "the watchman spots the creature, follows it and rings the bell (%s, %d)" % [hector["state"], bells[0]])
	check(g.alert >= 25.0, "the bell raises the alert (%.0f)" % g.alert)
	var locked := 0
	for d in v.doors:
		if d["locked"]:
			locked += 1
	check(locked >= 15, "every door locked after the bell (%d)" % locked)
	# Tuer le veilleur.
	var hit: Dictionary = v.attack(hector["pos"] + Vector3(0, 0, -0.6))
	check(not hit.is_empty() and hit["name"] == "Hector" and hector["state"] == "dead", "the watchman can be killed")
	check(not hector["lantern"].visible and hector["model"].gore > 0.9, "lantern out, body bloodied")

	# --- Fuite vers l'église : la créature entre dans la maison.
	g.player.position = Vector3(-45, 0.2, -45)
	v.reset()
	g.alert = 0.0
	g.air.clock = 30.0
	v.update_routine(true)
	var fam: Array = cottage(v, 4)
	g.player.position = v.frames[4] * Vector3(0, 0.2, 1.0)
	await physics_frame
	v.scream(fam[0])
	check(fam[0]["fled"] and (fam[0]["path"].back() as Vector3).distance_to(Vector3(0, 0, -45)) < 3.0, "creature in the house: they run to the church")
	check(v.doors[4]["open"], "they leave the door open behind them")
	g.player.position = Vector3(-45, 0.2, -45)
	sim(v, 40.0)
	check(fam[0]["pos"].distance_to(Vector3(0, 0, -45)) < 3.0, "safe in the church after running (%.1f m away)" % fam[0]["pos"].distance_to(Vector3(0, 0, -45)))

	# --- Gore et corps à cacher
	v.reset()
	g.alert = 0.0
	g.air.clock = 60.0
	v.update_routine(true)
	var sleeper: Dictionary = cottage(v, 5)[0]
	g.player.position = sleeper["pos"] + Vector3(0.5, 0, 0)
	g.player.position.y = 0.2
	await physics_frame
	var gore_before: float = g.player.model.gore
	g.action("attack")
	check(sleeper["state"] == "dead", "sleeper killed")
	check(Engine.time_scale < 1.0, "slow motion on the kill")
	check(g.player.model.gore > gore_before + 0.3 and g.dread.splat > 0.5, "the creature is bloodied, blood on the screen")
	var bits: int = sleeper["blood"].get_child_count()
	for i in 40:
		await process_frame
	check(sleeper["blood"].get_child_count() > bits, "blood splattered on nearby walls (%d -> %d)" % [bits, sleeper["blood"].get_child_count()])
	await process_frame
	var mdl = g.player.model
	check(mdl._mist != null and mdl._mist.emitting, "black mist seeps from the creature")
	check(mdl._drip.emitting, "blood drips from the creature's mouth after a kill")
	g.player.monster = false
	for i in 90:
		await process_frame
	check(not mdl._mist.emitting and not mdl._drip.emitting, "no mist in human form")
	g.player.monster = true
	for i in 90:
		await process_frame
	await create_timer(0.7, true, false, true).timeout
	check(is_equal_approx(Engine.time_scale, 1.0), "normal speed restored")
	check(v.bloody_steps > 0.0, "bloody paw prints after a kill")
	# Traîner le corps dans les bois derrière la maison.
	g.player.position = sleeper["pos"] + Vector3(0.6, 0.2, 0)
	await physics_frame
	check(v.prompt_at(g.player.global_position, true).begins_with("Corps de"), "prompt to drag the body (%s)" % v.prompt_at(g.player.global_position, true))
	g.action("interact")
	check(not v.carried.is_empty() and g.player.burden < 1.0, "the creature drags the body (slower)")
	var marks: int = v._marks.size()
	var woods := Vector3(29, 0, -27)
	g.player.position = woods + Vector3(0, 1.0, 0)
	for i in 30:
		await physics_frame
	v._process(0.1)
	check(v._marks.size() > marks, "blood drips along the way")
	g.action("interact")
	check(v.carried.is_empty() and g.player.burden == 1.0, "body dropped")
	check(sleeper["pos"].distance_to(woods) < 2.5 and VILLAGE.hidden_spot(sleeper["pos"]), "body hidden in the woods (%s)" % str(sleeper["pos"]))
	g.air.clock = 125.0
	var found: Array = v.dawn()
	check(not sleeper["id"] in found and not sleeper["found"], "a hidden body is not found at dawn")
	check(not VILLAGE.hidden_spot(Vector3(0, 0, 10)), "a body in the lane is not hidden")

	# --- Sauvegarde des veilleurs
	g.air.clock = 60.0
	var mel: Dictionary = w.list[1]
	v.attack(mel["pos"] + Vector3(0.4, 0, 0))
	check(mel["state"] == "dead", "Mélanie killed")
	check(g.save_game(), "save")
	g.ready_to_save = false
	root.remove_child(g)
	g.free()
	g = HUNT.new()
	root.add_child(g)
	for i in 3:
		await physics_frame
	check(g.watch.list[1]["state"] == "dead" and g.watch.list[0]["state"] != "dead", "watchman death restored")
	check(not g.village.residents[sleeper["id"]]["found"], "hidden body still hidden after loading")

	# --- Carte
	g.ui.show_page("map")
	for i in 3:
		await process_frame
	check(g.ui.atlas.is_valid() and g.ui.texts.has("legend"), "detailed map wired to the Plan page")
	g.ui.show_page("play")
	g.ready_to_save = false
	wipe()
	print("ai checks %d, failures %d" % [checks, failures])
	quit(1 if failures else 0)
