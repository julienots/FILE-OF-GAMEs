extends RefCounted
## Carte de la chasse (Claude Inter, demande de Julien du 2026-12-06 : « une vraie map »).
## Val-des-Cendres à l'échelle : allées, lac, forêt, chaque maison (allumée, éteinte, vide, en alerte,
## habitants restants), le manoir, l'église, le repaire, les lieux étranges, les corps, les veilleurs et
## leur lanterne, les habitants que la créature sent à moins de 25 m, et la créature avec sa direction.
## Le nord (z négatif, côté église) est en haut.

const WORLD = preload("res://world.gd")
const SPAN := 236.0
const SENSE := 25.0

const BG := Color(0.035, 0.05, 0.05, 0.94)
const INK := Color("e9dcc0")
const COPPER := Color("c08a55")
const LANE := Color("6b5a48")
const WOOD := Color("1d2b22")
const WATER := Color("27465a")
const LIT := Color("e0a050")
const DARK := Color("5b4a3e")
const EMPTY := Color("2a2626")
const ALARM := Color("d0302a")
const BLOOD := Color("b0141c")

static func draw(c: Control, size: float, hunt) -> void:
	var k := size / SPAN
	var half := size * 0.5
	var font: Font = ThemeDB.fallback_font
	var at := func(p: Vector3) -> Vector2: return Vector2(p.x, p.z) * k
	c.draw_rect(Rect2(-half, -half, size, size), BG)
	# Forêt : semis déterministe hors du bourg et des allées.
	var rng := RandomNumberGenerator.new()
	rng.seed = 51
	for i in 1500:
		var p := Vector3(rng.randf_range(-114, 114), 0, rng.randf_range(-114, 114))
		if absf(p.x) < 14 and absf(p.z) < 50 or absf(p.z) < 14 and absf(p.x) < 50 or minf(absf(p.x), absf(p.z)) < 4.0:
			continue
		if WORLD.wild_clearing(p):
			continue
		if p.distance_to(WORLD.LAKE) < WORLD.LAKE_RADIUS + 1.0:
			continue
		c.draw_circle(at.call(p), maxf(1.2, k * rng.randf_range(0.7, 1.4)), WOOD)
	# Allées et lac.
	c.draw_line(at.call(Vector3(0, 0, -114)), at.call(Vector3(0, 0, 114)), LANE, maxf(2.0, 3.6 * k))
	c.draw_line(at.call(Vector3(-114, 0, 0)), at.call(Vector3(114, 0, 0)), LANE, maxf(2.0, 3.6 * k))
	# Lieux hors du bourg et leurs sentiers.
	for name in WORLD.ZONES:
		var z: Array = WORLD.ZONES[name]
		c.draw_line(at.call(z[2]), at.call(z[0]), Color(LANE, 0.8), maxf(1.0, 1.6 * k))
		c.draw_arc(at.call(z[0]), z[1] * k * 0.8, 0, TAU, 24, Color("8a6f9a"), 1.5)
		_label(c, font, at.call(z[0]), name, Color("c9b2d6"), 11)
	c.draw_circle(at.call(WORLD.LAKE), WORLD.LAKE_RADIUS * k, WATER)
	_label(c, font, at.call(WORLD.LAKE), "Lac", COPPER, 11)
	var village = hunt.village
	# Maisons : couleur selon la lampe et les vivants, liseré rouge si la maison est en alerte.
	for h in village.frames.size():
		var f: Transform3D = village.frames[h]
		var manor: bool = village.is_manor(h)
		var lo := Vector3(-8, 0, -8) if manor else Vector3(-4, 0, -4)
		var hi := Vector3(8, 0, 4) if manor else Vector3(4, 0, 4)
		var poly := PackedVector2Array([at.call(f * lo), at.call(f * Vector3(hi.x, 0, lo.z)), at.call(f * hi), at.call(f * Vector3(lo.x, 0, hi.z))])
		var left: int = village.house_alive(h)
		var col := EMPTY if left == 0 else (LIT if village.lamps[h].visible else DARK)
		c.draw_colored_polygon(poly, col)
		var edge := ALARM if village._house_alerted(h) else Color(INK, 0.55)
		poly.append(poly[0])
		c.draw_polyline(poly, edge, 2.0 if edge == ALARM else 1.0)
		var door: Vector2 = at.call(f * Vector3(0, 0, hi.z + 0.6))
		var door_col := ALARM if village.doors[h]["broken"] else (COPPER if village.doors[h]["open"] else INK)
		c.draw_circle(door, maxf(1.6, 0.7 * k), door_col)
		var mid: Vector2 = at.call(f * Vector3(0, 0, (lo.z + hi.z) * 0.5))
		_label(c, font, mid, str(left), Color("1a1410") if col == LIT else INK, 9)
		if manor:
			_label(c, font, mid + Vector2(0, 7.5 * k), "Manoir", INK, 11)
	# Église, repaire, lieux étranges.
	var church := Vector3(0, 0, -45)
	c.draw_rect(Rect2(at.call(church) - Vector2(4, 4) * k, Vector2(8, 8) * k), Color("4a4650"))
	c.draw_line(at.call(church) + Vector2(0, -2.4) * k, at.call(church) + Vector2(0, 2.4) * k, INK, 2.0)
	c.draw_line(at.call(church) + Vector2(-1.4, -0.9) * k, at.call(church) + Vector2(1.4, -0.9) * k, INK, 2.0)
	_label(c, font, at.call(church) + Vector2(0, -5.6 * k), "Église", INK, 11)
	var den: Vector2 = at.call(WORLD.LAIR)
	c.draw_colored_polygon(PackedVector2Array([den + Vector2(0, -7), den + Vector2(6, 0), den + Vector2(0, 7), den + Vector2(-6, 0)]), Color("9fb3a8"))
	_label(c, font, den + Vector2(0, 13), "Repaire", Color("9fb3a8"), 11)
	for name in WORLD.PLACES:
		var q: Vector2 = at.call(WORLD.PLACES[name][0])
		c.draw_arc(q, 4.0, 0, TAU, 14, Color("8fa6b8"), 1.5)
		_label(c, font, q + Vector2(0, 11), name, Color("8fa6b8"), 10)
	# Habitants que la créature sent (hors des corps).
	var player: Node3D = hunt.player
	for r in village.residents:
		if r["state"] == "dead":
			continue
		if (r["pos"] as Vector3).distance_to(player.global_position) < SENSE:
			c.draw_circle(at.call(r["pos"]), 2.2, Color("f1e6cf"))
	# Corps : croix rouge ; entourée si le corps a été découvert.
	for b in village.bodies():
		var q: Vector2 = at.call(b["pos"])
		c.draw_line(q + Vector2(-3, -3), q + Vector2(3, 3), BLOOD, 2.0)
		c.draw_line(q + Vector2(-3, 3), q + Vector2(3, -3), BLOOD, 2.0)
		if b["found"]:
			c.draw_arc(q, 5.5, 0, TAU, 14, BLOOD, 1.0)
	# Veilleurs : point ambré et faisceau de la lanterne.
	if village.watch:
		for w in village.watch.list:
			if w["state"] == "dead":
				continue
			var q: Vector2 = at.call(w["pos"])
			var dir := Vector2(-sin(w["yaw"]), -cos(w["yaw"]))
			var reach: float = village.watch.sight(w) * k
			var cone := PackedVector2Array([q, q + dir.rotated(-0.6) * reach, q + dir.rotated(0.6) * reach])
			c.draw_colored_polygon(cone, Color(1.0, 0.75, 0.35, 0.16))
			c.draw_circle(q, 3.2, Color("ffc070"))
	# Chasseurs (torches) et Grand Noyé : seulement quand ils sont assez proches pour qu'on les sente.
	var here: Vector3 = player.global_position
	if hunt.get("hunters"):
		for w in hunt.hunters.list:
			if w["state"] != "dead" and (w["pos"] as Vector3).distance_to(here) < 45.0:
				c.draw_circle(at.call(w["pos"]), 3.4, Color("ff7a2a"))
	if hunt.get("giant") and hunt.giant.distance_to_player() < 60.0:
		var gq: Vector2 = at.call(hunt.giant.pos)
		c.draw_circle(gq, 7.0, Color(0.45, 0.05, 0.06, 0.85))
		c.draw_arc(gq, 9.5, 0, TAU, 20, Color("a8ffcf"), 1.5)
		_label(c, font, gq + Vector2(0, -15), "Grand Noyé", Color("a8ffcf"), 10)
	if hunt.get("lore"):
		for pg in hunt.lore.PAGES:
			if not hunt.lore.found.has(pg[0]):
				var q: Vector2 = at.call(pg[2])
				c.draw_rect(Rect2(q - Vector2(2.5, 3), Vector2(5, 6)), Color("efe6cf"))
	# La créature : flèche dans le sens du regard.
	var me: Vector2 = at.call(player.global_position)
	var yaw: float = player.yaw
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(fwd.y, -fwd.x)
	c.draw_colored_polygon(PackedVector2Array([me + fwd * 9.0, me - fwd * 5.0 + side * 5.5, me - fwd * 2.5, me - fwd * 5.0 - side * 5.5]), Color("f4ecd8"))
	c.draw_circle(me, 2.0, BLOOD)
	# Nord et cadre.
	_label(c, font, Vector2(0, -half + 12), "N", COPPER, 14)
	c.draw_rect(Rect2(-half, -half, size, size), COPPER, false, 1.5)

static func _label(c: Control, font: Font, pos: Vector2, text: String, col: Color, fsize: int) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	c.draw_string(font, pos + Vector2(-w * 0.5, fsize * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)

static func legend() -> String:
	return "Maison ambrée : lampe allumée, brune : on dort, grise : vide ; chiffre : habitants en vie. Liseré rouge : alerte. Porte : blanc fermée, cuivre ouverte, rouge enfoncée.\nCroix rouge : un corps (cerclée : découvert). Points pâles : ceux que tu sens. Points ambrés : veilleurs et lanterne.\nPoints orange : chasseurs de l'Ordre proches. Disque rouge cerclé de vert : le Grand Noyé.\nRectangles pâles : pages à lire. Flèche : toi."
