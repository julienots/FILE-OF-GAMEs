extends Node3D
## Essai de passage : une capsule marche de point en point comme la poule du jeu. godot --headless -s tests/lance.gd -- ../monde/tests/marche
## Chaque trajet dit s'il doit réussir ; ce qui bloque sans raison est signalé avec l'endroit.
var m: Node3D
var ko := 0
const POULE := [.125, .40]
const POUSSIN := [.046, .148]
func _ready() -> void:
	Engine.time_scale = 4.0; Engine.physics_ticks_per_second = 240; Engine.max_physics_steps_per_frame = 64
	m = preload("res://monde/monde.gd").new(); add_child(m)
	while not m.pret: await get_tree().process_frame
	for i in 3: await get_tree().physics_frame
	var L: Dictionary = m.LIEUX
	for g: Array in [["poule", POULE], ["poussin", POUSSIN]]:
		await _va(g, "rampe et trappe", [Vector3(-1.19, 0, 4.4), Vector3(-1.19, 0, 3.3), Vector3(-1.19, .7, 1.2)], true)
		await _va(g, "nid", [Vector3(-1.19, .8, 1.5), Vector3(-1.5, .8, -.6), Vector3(-1.94, .95, -1.05)], true)
		await _va(g, "sortie", [Vector3(-1.19, .8, 1.0), Vector3(-1.19, 0, 4.6)], true)
		await _va(g, "sous le poulailler, sud-nord", [Vector3(-.4, 0, 4.2), L["sous_poulailler"], L["graine"], Vector3(.4, 0, -4)], true)
		await _va(g, "sous le poulailler, ouest-est", [Vector3(-4.5, 0, .7), L["sous_poulailler"], Vector3(4.5, 0, .7)], true)
		await _va(g, "grillage bloque nord", [Vector3(-6, 0, -8.5), Vector3(-6, 0, -11.5)], false)
		await _va(g, "grillage bloque ouest", [Vector3(-11.5, 0, 0), Vector3(-15, 0, 0)], false)
		await _va(g, "grillage bloque sud", [Vector3(3, 0, 8.6), Vector3(3, 0, 12)], false)
		m.ouvre("portail", false, 0.0); m.trou_ouvert(false); await get_tree().physics_frame
		await _va(g, "portail fermé", [Vector3(11, 0, 3), Vector3(16, 0, 3)], false)
		await _va(g, "trou bouché", [Vector3(-11.2, 0, -8.2), Vector3(-11.41, 0, -9.3), Vector3(-11.41, 0, -12)], false)
		m.ouvre("portail", true, 0.0); m.trou_ouvert(true); await get_tree().physics_frame
		await _va(g, "portail ouvert", [Vector3(11, 0, 3), Vector3(16, 0, 3)], true)
		await _va(g, "trou ouvert", [Vector3(-11.2, 0, -8.2), Vector3(-11.41, 0, -9.3), Vector3(-11.41, 0, -12)], true)
		await _va(g, "tour de cour", [Vector3(-11.5, 0, 3.4), Vector3(-6, 0, 3.6), Vector3(0, 0, 4.4), Vector3(5.5, 0, 3.6), Vector3(11.6, 0, 3.4), Vector3(11.6, 0, 9.2), Vector3(5, 0, 8.6), Vector3(-1, 0, 9), Vector3(-6, 0, 8.6), Vector3(-11.6, 0, 9.2)], true)
	await _va(["poule", POULE], "porte des hommes ouverte", [Vector3(1.88, 0, 4.2), Vector3(1.88, .7, .9)], true, true)
	await _va(["poule", POULE], "ferme", [Vector3(16, 0, 3), Vector3(21.5, 0, -6), Vector3(28.6, 0, -8), Vector3(21.5, 0, -20), Vector3(20, 0, -31), Vector3(20, 0, -36)], true)
	await _va(["poule", POULE], "champ", [Vector3(-20, 0, -9), Vector3(-46, 0, -10), Vector3(-60, 0, -20)], true)
	await _va(["poule", POULE], "maison pleine", [Vector3(27, 0, -5), Vector3(34, 0, -5)], false)
	# Rien ne traverse le sol : une pluie de poussins
	var n := 0
	for i in 90:
		var x := -12.0 + (i % 15) * 1.7; var z := -9.0 + (i / 15) * 3.6; var c := _corps(POUSSIN); c.position = Vector3(x, 3.4 if absf(x) > 3.4 or absf(z) > 2.6 else 1.6, z); c.set_meta("p", c.position)
		for k in 260:
			c.velocity.y -= 9.8 / 60.0; c.move_and_slide()
			if c.is_on_floor(): break
			await get_tree().physics_frame
		if c.position.y < m.hauteur(c.position.x, c.position.z) - .03: n += 1; print("  traverse le sol en ", c.get_meta("p"), " -> ", c.position)
		c.queue_free()
	print("pluie de poussins : %d perdus" % n); ko += n
	print("LIEUX hors sol : ", L.keys().filter(func(k): return not (L[k] is Array) and L[k].y > .3))
	print("RÉUSSI" if ko == 0 else "%d ANOMALIES" % ko); get_tree().quit(0 if ko == 0 else 1)
func _corps(g: Array) -> CharacterBody3D:
	var c := CharacterBody3D.new(); c.collision_layer = 2; c.collision_mask = 1; c.floor_max_angle = deg_to_rad(56); c.floor_snap_length = .14 * g[1] / .4 + .01; c.safe_margin = .004
	var s := CollisionShape3D.new(); var f := CapsuleShape3D.new(); f.radius = g[0]; f.height = g[1]; s.shape = f; s.position.y = g[1] * .5 + .01; c.add_child(s); add_child(c); return c
func _va(g: Array, nom: String, pts: Array, doit: bool, porte := false) -> void:
	if porte: m.ouvre("porte", true, 0.0); await get_tree().physics_frame
	var ech: float = g[1][1] / .40; var c := _corps(g[1]); var p: Vector3 = pts[0]; c.position = Vector3(p.x, (p.y if p.y > .3 else m.hauteur(p.x, p.z)) + .06, p.z); var arrive := true; var saute := 0; var bas := 1e9; var v := 2.2 if ech > .6 else 1.0
	for i in range(1, pts.size()):
		var q: Vector3 = pts[i]; var t := 0.0; var coince := 0.0; var ici := false; var lim := Vector2(q.x - c.position.x, q.z - c.position.z).length() / v * 2.0 + 3.0
		while t < lim:
			var d := Vector3(q.x - c.position.x, 0, q.z - c.position.z)
			if d.length() < .12: ici = q.y < .3 or c.position.y > .5; break
			var h := d.normalized() * v; c.velocity.x = h.x; c.velocity.z = h.z
			if not c.is_on_floor(): c.velocity.y -= 9.8 / 60.0
			var av := c.position; c.move_and_slide(); bas = minf(bas, c.position.y - m.hauteur(c.position.x, c.position.z))
			coince = coince + 1 / 60.0 if c.position.distance_to(av) * 60.0 < v * .25 else 0.0
			if coince > .16 and c.is_on_floor() and doit: c.velocity.y = 2.5 * sqrt(maxf(ech, .45)); coince = 0.0; saute += 1
			t += 1 / 60.0; await get_tree().physics_frame
		if not ici: arrive = false; break
	var ok := arrive == doit and bas > -.05
	if not ok: ko += 1
	print("%s %s, %s : %s en %s, %d bonds, creux %.3f" % ["ok " if ok else "NON", g[0], nom, "passe" if arrive else "bloqué", c.position.snapped(Vector3.ONE * .01), saute, bas]); c.queue_free()
