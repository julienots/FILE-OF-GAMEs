extends SceneTree
## Tests des lieux mystérieux (Claude). Lancer :
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/claude/places_test.gd
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("places: " + msg)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	run.call_deferred()

func near(m, site: String, local: Vector3) -> Vector3:
	return (m.get_node(site) as Node3D).to_global(local)

func run() -> void:
	var scene: PackedScene = load("res://places/mysteries.tscn")
	var m = scene.instantiate()
	root.add_child(m)
	await frames(3)
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	var solved_events: Array = []
	var changes := [0]
	m.solved.connect(func(site, _text): solved_events.append(site))
	m.changed.connect(func(): changes[0] += 1)

	# --- Sites présents, hors des voies et du village (règle de la carte d'Astra)
	for s in ["Puits", "Bornes", "Barque"]:
		var n: Node3D = m.get_node_or_null(s)
		check(n != null, "site " + s)
		var p := n.global_position
		check(absf(p.x) < 54 and absf(p.z) < 54, s + " inside the world walls")
		check(minf(absf(p.x), absf(p.z)) > 6 and not (absf(p.x) < 17 and absf(p.z) < 31), s + " off lanes and village")
	check(m.fragments() == 0, "no fragment at start")

	# --- Collisions : on ne traverse ni le puits ni les bornes, on peut s'en approcher
	var well_c := near(m, "Puits", Vector3(0, 0.5, 0))
	var q := PhysicsRayQueryParameters3D.create(near(m, "Puits", Vector3(4, 0.5, 0)), well_c, 1)
	check(not space.intersect_ray(q).is_empty(), "well is solid")
	var stand := near(m, "Puits", Vector3(1.6, 0.2, 0))
	check(m.prompt_at(stand) == "Écouter le puits", "well reachable from where the player stands")
	check(m.prompt_at(near(m, "Puits", Vector3(6, 0, 0))) == "", "nothing far from sites")

	# --- Puits : trois nuits distinctes
	check(m.interact(stand, {"night": false, "nid": 1}).contains("jour"), "well silent by day")
	m.interact(stand, {"night": true, "nid": 1})
	check(m.interact(stand, {"night": true, "nid": 1}).contains("autre nuit"), "same night does not count")
	m.interact(stand, {"night": true, "nid": 2})
	check(not m.is_solved("Puits"), "two nights not enough")
	var txt: String = m.interact(stand, {"night": true, "nid": 5})
	check(m.is_solved("Puits") and txt.contains("Cinq"), "well solved on third night")
	check(solved_events == ["Puits"], "solved signal for well")

	# --- Bornes : ordre I → V, erreur = remise à zéro
	var ring: Node3D = m.get_node("Bornes")
	var spot := func(i: int) -> Vector3:
		var p: Vector3 = m._stone_pos(i)
		return ring.to_global(p * 0.82 + Vector3.UP * 0.2)
	check(m.prompt_at(spot.call(0)) == "Toucher la borne I", "stone I prompt")
	m.interact(spot.call(0), {})
	m.interact(spot.call(1), {})
	check(m.stones_lit == 2, "two stones lit in order")
	check(m.interact(spot.call(3), {}).contains("éteignent"), "wrong stone resets")
	check(m.stones_lit == 0, "reset to zero")
	for i in 5:
		txt = m.interact(spot.call(i), {})
	check(m.is_solved("Bornes") and txt.contains("gratté"), "stones solved I to V")

	# --- Barque : créature + brume ou pluie
	var boat_spot := near(m, "Barque", Vector3(1.4, 0.2, 0))
	check(m.prompt_at(boat_spot) == "Pousser la barque", "boat prompt")
	check(m.interact(boat_spot, {"monster": false, "mist": 1.0}).contains("humains"), "human cannot push")
	check(m.interact(boat_spot, {"monster": true, "mist": 0.1, "rain": 0.0}).contains("brume"), "clear weather hint")
	m.interact(boat_spot, {"monster": true, "mist": 0.0, "rain": 0.8})
	check(m.is_solved("Barque") and m.fragments() == 3, "boat solved, three fragments")
	check(solved_events.size() == 3, "three solved signals")
	check(changes[0] >= 10, "changed emitted on progress")

	# --- Sauvegarde
	var fresh = scene.instantiate()
	var partial := {"v": 1, "well": [3, 7], "stones": 2, "boat": false, "solved": [false, false, false]}
	check(fresh.restore_state(partial), "restore before _ready")
	root.add_child(fresh)
	await frames(1)
	check(fresh.stones_lit == 2 and fresh.well_nights.size() == 2, "partial state kept after _ready")
	var text := JSON.stringify(m.serialize_state())
	check(fresh.restore_state(JSON.parse_string(text)), "restore full state from JSON")
	check(JSON.stringify(fresh.serialize_state()) == text, "round trip identical")
	check(fresh.fragments() == 3, "fragments restored")

	var before := JSON.stringify(fresh.serialize_state())
	var bad := [
		null, {}, [],
		{"v": 2, "well": [], "stones": 0, "boat": false, "solved": [false, false, false]},
		{"v": 1, "well": [1, 1], "stones": 0, "boat": false, "solved": [false, false, false]},
		{"v": 1, "well": [1, 2, 3, 4], "stones": 0, "boat": false, "solved": [true, false, false]},
		{"v": 1, "well": [], "stones": 6, "boat": false, "solved": [false, false, false]},
		{"v": 1, "well": [], "stones": 0, "boat": "non", "solved": [false, false, false]},
		{"v": 1, "well": [], "stones": 0, "boat": false, "solved": [true, false, false]},
		{"v": 1, "well": [], "stones": 5, "boat": false, "solved": [false, false, false]},
		{"v": 1, "well": [], "stones": 0, "boat": true, "solved": [false, false, false]},
		{"v": 1, "well": [-1], "stones": 0, "boat": false, "solved": [false, false, false]},
	]
	for i in bad.size():
		check(not fresh.restore_state(bad[i]), "corrupt case %d rejected" % i)
	check(JSON.stringify(fresh.serialize_state()) == before, "state untouched after rejected data")

	print("places checks %d, failures %d" % [checks, failures])
	quit(0 if failures == 0 else 1)
