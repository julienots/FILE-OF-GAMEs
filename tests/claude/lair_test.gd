extends SceneTree
## Tests du repaire (Claude). Lancer :
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/claude/lair_test.gd
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("lair: " + msg)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	run.call_deferred()

func sphere_free(space: PhysicsDirectSpaceState3D, pos: Vector3, r: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = r
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, pos)
	q.collision_mask = 1
	return space.intersect_shape(q, 4).is_empty()

func ray_hits(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return not space.intersect_ray(q).is_empty()

func run() -> void:
	var scene: PackedScene = load("res://lair/lair.tscn")
	check(scene != null, "scene loads")
	var lair = scene.instantiate()
	# Origine non nulle et rotation : le contrat doit fonctionner en coordonnées monde.
	lair.position = Vector3(-38, 0, 36)
	lair.rotation.y = 0.7
	root.add_child(lair)
	await frames(3)
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state

	# --- Géométrie et collisions
	check(lair.get_node_or_null("Collision") != null, "static body present")
	check(lair.get_node_or_null("Emplacement0") != null and lair.get_node_or_null("Emplacement1") != null, "two decoration slots built")
	var center: Vector3 = lair.to_global(Vector3(0, 0.9, 0))
	var outside_door: Vector3 = lair.to_global(Vector3(0, 0.9, 9))
	var outside_side: Vector3 = lair.to_global(Vector3(9, 0.9, 0))
	var outside_back: Vector3 = lair.to_global(Vector3(-6, 0.9, -8))
	check(not ray_hits(space, outside_door, center), "entrance is open")
	check(ray_hits(space, outside_side, center), "side is walled")
	check(ray_hits(space, outside_back, center), "back is walled")
	# Le tronc couché est solide sur toute sa longueur, pas seulement à sa base.
	for x in [3.0, 6.0, 9.5]:
		var t: float = x / 11.0
		var z: float = lerpf(-5.8, -8.8, t)
		check(ray_hits(space, lair.to_global(Vector3(x, 0.9, z + 4.0)), lair.to_global(Vector3(x, 0.9, z - 4.0))), "fallen trunk solid at x=%.1f" % x)
	check(lair.TRUNK_XZ.size() == 2, "trunk endpoints exposed for world.gd")
	# Parcours de la capsule du joueur (rayon .32) de l'extérieur au centre par l'entrée.
	var path_clear := true
	for i in 41:
		var z := 9.0 - i * 0.2
		if not sphere_free(space, lair.to_global(Vector3(0, 0.9, z)), 0.34):
			path_clear = false
	check(path_clear, "player capsule reaches the centre without blocking")
	# Aucun trou dans l'anneau : un balayage de sphère sur le cercle doit toucher partout hors entrée.
	var gaps := 0
	for i in 72:
		var a := TAU * i / 72.0
		if absf(wrapf(a, -PI, PI)) < 0.6:
			continue
		var p: Vector3 = lair.to_global(Vector3(sin(a) * 5.4, 0.9, cos(a) * 5.4))
		if sphere_free(space, p, 0.34):
			gaps += 1
	check(gaps == 0, "no walkable gap in the wall ring (%d found)" % gaps)

	# --- Interactions
	var bed_spot: Vector3 = lair.to_global(Vector3(-2.3, 0.2, -0.4))
	var trophy_spot: Vector3 = lair.to_global(Vector3(2.3, 0.2, -0.5))
	var basin_spot: Vector3 = lair.to_global(Vector3(0, 0.2, -1.6))
	check(lair.interact(outside_door, true, true) == "", "nothing to do from outside")
	check(lair.prompt_at(bed_spot).begins_with("Changer"), "bed prompt")
	check(lair.prompt_at(basin_spot) == "Regarder le bassin", "basin prompt")
	var emitted := [0]
	lair.changed.connect(func(): emitted[0] += 1)
	var msg: String = lair.interact(bed_spot, false, false)
	check(lair.slots[0] == 1 and msg.contains("Nid"), "bed cycles to variant 1")
	lair.interact(bed_spot, false, false)
	lair.interact(bed_spot, false, false)
	check(lair.slots[0] == 0, "bed wraps around")
	lair.interact(trophy_spot, true, false)
	check(lair.slots[1] == 1, "trophy cycles")
	check(emitted[0] == 4, "changed emitted on each decoration change")
	await frames(2)
	check(lair.get_node_or_null("Emplacement1") != null, "slot rebuilt after change")

	# --- Secret du lac
	check(lair.interact(basin_spot, true, true).contains("immobile"), "basin silent before lake")
	check(lair.secret == 0, "secret hidden by default")
	check(lair.notify_lake_visit(), "lake visit hints secret")
	check(not lair.notify_lake_visit(), "lake visit only once")
	check(lair.interact(basin_spot, false, true).contains("Chose"), "human form gets a hint")
	check(lair.secret == 1, "human cannot reveal")
	lair.interact(basin_spot, true, false)
	check(lair.secret == 1, "daylight cannot reveal")
	check(lair.interact(basin_spot, true, true).contains("noms"), "monster at night reveals")
	check(lair.secret == 2, "secret revealed")

	# --- Visites
	var v0: int = lair.visits
	lair.is_inside(outside_door)
	check(lair.is_inside(center), "centre is inside")
	lair.is_inside(center)
	check(lair.visits == v0 + 1, "visit counted once per entry")

	# --- Sauvegarde : aller-retour JSON
	var saved: Dictionary = lair.serialize_state()
	var text := JSON.stringify(saved)
	var parsed = JSON.parse_string(text)
	var fresh = scene.instantiate()
	root.add_child(fresh)
	await frames(1)
	check(fresh.restore_state(parsed), "restore from JSON (floats)")
	check(fresh.slots[0] == lair.slots[0] and fresh.slots[1] == lair.slots[1], "slots restored")
	check(fresh.secret == 2 and fresh.visits == lair.visits, "secret and visits restored")
	check(fresh.serialize_state() == saved, "round trip identical")

	# --- Données corrompues : refusées, état inchangé
	var before: Dictionary = fresh.serialize_state()
	var bad := [
		null, 42, "texte", [], {},
		{"v": 2, "slots": [0, 0], "secret": 0, "visits": 0},
		{"v": 1, "slots": [0], "secret": 0, "visits": 0},
		{"v": 1, "slots": [0, 9], "secret": 0, "visits": 0},
		{"v": 1, "slots": [0, 0.5], "secret": 0, "visits": 0},
		{"v": 1, "slots": [0, 0], "secret": 3, "visits": 0},
		{"v": 1, "slots": [0, 0], "secret": 0, "visits": -1},
		{"v": 1, "slots": [0, 0], "secret": NAN, "visits": 0},
		{"v": 1, "slots": ["0", 0], "secret": 0, "visits": 0},
		{"v": 1, "slots": [0, 0], "secret": 0},
	]
	for i in bad.size():
		check(not fresh.restore_state(bad[i]), "corrupt case %d rejected" % i)
	check(fresh.serialize_state() == before, "state untouched after rejected data")

	# --- Restauration avant entrée dans l'arbre (ordre d'appel libre pour game.gd)
	var early = scene.instantiate()
	check(early.restore_state({"v": 1, "slots": [2, 2], "secret": 1, "visits": 3}), "restore before _ready")
	root.add_child(early)
	await frames(1)
	check(early.slots[0] == 2 and early.secret == 1, "early restore kept after _ready")

	print("lair checks %d, failures %d" % [checks, failures])
	quit(0 if failures == 0 else 1)
