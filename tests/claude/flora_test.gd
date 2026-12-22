extends SceneTree
## Végétation scannée : catalogue complet, budgets, rien sur les allées ni dans les bâtiments, collisions inchangées.
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/claude/flora_test.gd
const HUNT = preload("res://hunt/hunt.gd")
const WORLD = preload("res://world.gd")
const Flora = preload("res://kit/flora/flora.gd")
const Field = preload("res://kit/flora/field.gd")
const Props = preload("res://kit/props/props.gd")
const TREES := ["sapin_a", "sapin_b", "sapin_c", "sapin_d", "pin", "mort_a", "mort_b", "mort_c", "chene", "bouleau"]
const UNDER := ["fougere", "ronce", "ortie", "buisson", "herbe_haute", "herbe_seche", "champignons", "roche_a", "roche_b", "roche_c", "roche_d", "roche_e", "roche_f",
	"souche_a", "souche_b", "racines", "racine_a", "tronc_a", "tronc_b", "branche_a", "branche_b", "branche_c"]
## Triangles de végétation permis par vue (objectif du chantier : 180 000 en tout, décor compris).
const VIEW_BUDGET := 120000
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("flore: " + msg)

func tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		n += (m as ArrayMesh).surface_get_array_index_len(s) / 3
	return n

func weight(dir: String) -> float:
	var n := 0
	for f in DirAccess.get_files_at(dir):
		n += FileAccess.get_file_as_bytes(dir + f).size()
	return n / 1048576.0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for k in TREES:
		check(Flora.trees().has(k) and Flora.has(k + "_near") and Flora.has(k + "_mid"), "arbre %s" % k)
		check(tris(Flora.mesh(k + "_near")) <= 1400, "%s de près : %d triangles" % [k, tris(Flora.mesh(k + "_near"))])
		check(tris(Flora.mesh(k + "_mid")) <= 350, "%s à mi-distance : %d triangles" % [k, tris(Flora.mesh(k + "_mid"))])
		var t := Flora.tree(k)
		check(t["near"] < t["mid"] and t["mid"] < t["far"] and t["material"] is ShaderMaterial, "fiche de %s" % k)
	for k in UNDER:
		check(Flora.has(k) and Flora.under().has(k), "sous-bois %s" % k)
		if Flora.has(k):
			check(tris(Flora.mesh(k)) <= 950, "%s : %d triangles" % [k, tris(Flora.mesh(k))])
			check(Flora.mesh(k).surface_get_material(0) is ShaderMaterial, "matière de %s" % k)
	check(weight(Flora.DIR) < 25.0, "poids de kit/flora : %.1f Mo" % weight(Flora.DIR))
	check(weight(Props.DIR) < 35.0, "poids de kit/props : %.1f Mo" % weight(Props.DIR))
	for n in Props.names():
		var a: AABB = Props.mesh(n).get_aabb()
		check(absf(a.position.y) < .05 and absf(a.get_center().x) < .08 and absf(a.get_center().z) < .08, "objet %s posé et centré" % n)

	var g = HUNT.new()
	root.add_child(g)
	g.ui.show_page("play")
	for i in 4:
		await physics_frame
	var field: Node3D = g.world.get_node("Flore")
	check(field.count > 2000, "%d arbres plantés" % field.count)
	check(field.find_children("*", "CollisionObject3D", true, false).is_empty(), "la végétation n'ajoute aucune collision")
	for id: String in g.world.parts:
		check(not id.begins_with("spruce"), "plus de sapin en cônes")
	# Tous les semis de la carte, comme si l'on en avait fait le tour.
	var before := {}
	for c: Vector2i in field.low:
		for k: String in field.low[c]:
			before[[c, k]] = (field.low[c][k] as PackedFloat32Array).size()
	var side := ceili(WORLD.WIDE_EDGE / Field.CELL)
	var t0 := Time.get_ticks_usec()
	for x in range(-side, side):
		for z in range(-side, side):
			field._grow(Vector2i(x, z))
	print("semis complet : %.0f ms pour %d cases" % [(Time.get_ticks_usec() - t0) / 1000.0, 4 * side * side])
	var kinds := {}
	var astray := 0
	var road := 0
	var indoors := 0
	for c: Vector2i in field.cells:
		for e: Array in field.cells[c]:
			var p := Vector3(e[1], 0, e[2])
			kinds[e[0]] = int(kinds.get(e[0], 0)) + 1
			road += int(minf(absf(p.x), absf(p.z)) < 4.5)
			indoors += int(WORLD.in_town(p) or WORLD.village_clearing(p))
	for c: Vector2i in field.low:
		for k: String in field.low[c]:
			var d: PackedFloat32Array = field.low[c][k]
			kinds[k] = int(kinds.get(k, 0)) + d.size() / Flora.STRIDE
			for i in range(0, d.size(), Flora.STRIDE):
				var p := Vector3(d[i + 3], 0, d[i + 11])
				# Rochers et troncs couchés de world.gd (berges jusqu'au pont, pierres des jardins) : ils étaient déjà là.
				if i < int(before.get([c, k], 0)) and (k.begins_with("roche") or k == "tronc_a"):
					continue
				road += int(minf(absf(p.x), absf(p.z)) < 4.5)
				indoors += int(WORLD.in_town(p) or WORLD.village_clearing(p))
				astray += int(i >= int(before.get([c, k], 0)) and Field.forbidden(p))
	# Deux sapins solides de world.gd se dressent sur les allées à 55 m : défaut d'origine, position et collision gardées.
	check(road <= 2, "%d plantes sur les allées" % road)
	check(indoors == 0, "%d plantes en ville ou dans une maison" % indoors)
	check(astray == 0, "%d semis hors des bois" % astray)
	for k in TREES:
		check(kinds.has(k), "%s présent dans le Val" % k)
	for k in ["fougere", "ronce", "ortie", "buisson", "herbe_haute", "herbe_seche", "champignons", "souche_a", "racine_a", "tronc_a", "branche_a", "roche_a"]:
		check(int(kinds.get(k, 0)) > 10, "%s semé (%d)" % [k, int(kinds.get(k, 0))])
	# Chaque tronc arrête toujours la créature, là où on le voit.
	var space: PhysicsDirectSpaceState3D = g.world.get_world_3d().direct_space_state
	var tried := 0
	var blocked := 0
	for c: Vector2i in field.cells:
		for e: Array in field.cells[c]:
			if Flora.trees().has(e[0]) and maxf(absf(e[1]), absf(e[2])) < WORLD.WIDE_EDGE - 8.0 and maxf(absf(e[1]), absf(e[2])) > 62.0 and tried < 60:
				tried += 1
				var q := PhysicsRayQueryParameters3D.create(Vector3(e[1] - 1.5, 1.0, e[2]), Vector3(e[1] + 1.5, 1.0, e[2]))
				if not space.intersect_ray(q).is_empty():
					blocked += 1
				break
	check(tried == 60 and blocked == tried, "troncs solides : %d sur %d" % [blocked, tried])
	# Triangles affichés, vue par vue.
	var cam := Camera3D.new()
	cam.fov = 65.0
	root.add_child(cam)
	cam.make_current()
	var worst := 0
	var worst_ms := 0.0
	var parts := {}
	var turn_ms := 0.0
	for at in [Vector3(-66, 1.7, -58), Vector3(1.5, 1.9, 74), Vector3(-61, 1.6, 30), Vector3(-20, 1.8, -140), Vector3(30, 1.8, 150), Vector3(90, 1.8, 90), Vector3(-120, 1.8, 170)]:
		for a in 4:
			cam.global_position = at
			cam.rotation = Vector3(0, a * PI * .5, 0)
			var t := Time.get_ticks_usec()
			field._process(0.0)
			worst_ms = maxf(worst_ms, (Time.get_ticks_usec() - t) / 1000.0)
			cam.rotation.y += 0.2
			t = Time.get_ticks_usec()
			field._process(0.0)
			turn_ms = maxf(turn_ms, (Time.get_ticks_usec() - t) / 1000.0)
			var n := 0
			var part := {}
			for k: String in field._sets:
				var b = field._sets[k]
				if b.n > 0 and b.node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
					part[k] = b.n * tris(b.mm.mesh)
					n += part[k]
			if n > worst:
				worst = n
				parts = part
	check(worst < VIEW_BUDGET, "végétation : %d triangles au pire" % worst)
	print(parts)
	print("végétation : %d triangles au pire, tri le plus long %.1f ms (%.1f ms en tournant), %d espèces" % [worst, worst_ms, turn_ms, kinds.size()])
	print("flora checks %d, failures %d" % [checks, failures])
	g.ready_to_save = false
	quit(1 if failures else 0)
