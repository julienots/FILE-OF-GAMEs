extends RefCounted
## Carte de la chasse (Claude Inter, demande de Julien du 2026-12-06 : « une vraie map »).
## Val-des-Cendres à l'échelle : allées, lac, forêt, chaque maison (allumée, éteinte, vide, en alerte,
## habitants restants), le manoir, l'église, le repaire, les lieux étranges, les corps, les veilleurs et
## leur lanterne, les habitants que la créature sent à moins de 25 m, et la créature avec sa direction.
## Le nord (z négatif, côté église) est en haut.

const WORLD = preload("res://world.gd")
const SPAN := 116.0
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
	for i in 520:
		var p := Vector3(rng.randf_range(-56, 56), 0, rng.randf_range(-56, 56))
		if absf(p.x) < 14 and absf(p.z) < 50 or absf(p.z) < 14 and absf(p.x) < 50:
			continue
		if p.distance_to(WORLD.LAKE) < WORLD.LAKE_RADIUS + 1.0:
			continue
		c.draw_circle(at.call(p), maxf(1.2, k * rng.randf_range(0.7, 1.4)), WOOD)
	# Allées et lac.
	c.draw_line(at.call(Vector3(0, 0, -50)), at.call(Vector3(0, 0, 50)), LANE, maxf(2.0, 3.6 * k))
	c.draw_line(at.call(Vector3(-50, 0, 0)), at.call(Vector3(50, 0, 0)), LANE, maxf(2.0, 3.6 * k))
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
		_label(c, font, mid, str(left), Color("1a1410") if col == LIT else INK, 11)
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
	return "Maison ambrée : lampe allumée. Brune : on dort. Grise : vide. Le chiffre : habitants encore en vie.\nLiseré rouge : maison en alerte. Point de porte : blanc fermée, cuivre ouverte, rouge enfoncée.\nCroix rouge : un corps (cerclée : découvert).\nPoints pâles : ceux que tu sens à moins de 25 m.\nPoints ambrés et faisceau : les veilleurs et leur lanterne.\nFlèche : toi, dans le sens du regard."
