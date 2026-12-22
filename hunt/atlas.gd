extends RefCounted
## Carte de la chasse (Claude Inter, demande de Julien du 2026-12-06 : « une vraie map »).
## Val-des-Cendres à l'échelle : allées, lac, forêt, chaque maison (allumée, éteinte, vide, en alerte,
## habitants restants), le manoir, l'église, le repaire, les lieux étranges, les corps, les veilleurs et
## leur lanterne, les habitants que la créature sent à moins de 25 m, et la créature avec sa direction.
## Le nord (z négatif, côté église) est en haut.

const WORLD = preload("res://world.gd")
const SPAN := 300.0
const TOWN = preload("res://hunt/town.gd")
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
	## v9 : le monde fait 472 m de côté ; la carte montre une fenêtre de SPAN mètres centrée sur la créature.
	var k := size / SPAN
	var half := size * 0.5
	var font: Font = ThemeDB.fallback_font
	var lim: float = WORLD.WIDE_EDGE + 4.0 - SPAN * 0.5
	var here3: Vector3 = hunt.player.global_position
	var ctr := Vector2(clampf(here3.x, -lim, lim), clampf(here3.z, -lim, lim))
	var at := func(p: Vector3) -> Vector2: return (Vector2(p.x, p.z) - ctr) * k
	var vis := func(q: Vector2) -> bool: return absf(q.x) < half - 3.0 and absf(q.y) < half - 3.0
	c.draw_rect(Rect2(-half, -half, size, size), BG)
	# Biomes : prairies au nord, bois profonds au sud, ville à l'est.
	var mz: float = clampf((WORLD.MEADOW_Z - ctr.y) * k, -half, half)
	if mz > -half:
		c.draw_rect(Rect2(-half, -half, size, mz + half), Color(0.16, 0.17, 0.08, 0.6))
	var dz: float = clampf((WORLD.DEEP_Z - ctr.y) * k, -half, half)
	if dz < half:
		c.draw_rect(Rect2(-half, dz, size, half - dz), Color(0.02, 0.06, 0.03, 0.6))
	# Forêt : semis déterministe par cases de 7 m dans la fenêtre.
	var cell := 7.0
	var x0 := floorf((ctr.x - SPAN * 0.5) / cell)
	var z0 := floorf((ctr.y - SPAN * 0.5) / cell)
	var cells := int(SPAN / cell) + 1
	for i in cells:
		for j in cells:
			var cx := (x0 + i) * cell
			var cz := (z0 + j) * cell
			var hsh := absi(hash(Vector2i(int(cx), int(cz)))) % 1000
			var meadow := cz < WORLD.MEADOW_Z
			if hsh > (150 if meadow else 640):
				continue
			var p := Vector3(cx + (hsh % 7) - 3.0, 0, cz + (hsh / 7 % 7) - 3.0)
			if maxf(absf(p.x), absf(p.z)) > WORLD.WIDE_EDGE or (absf(p.x) < 14 and absf(p.z) < 50) or (absf(p.z) < 14 and absf(p.x) < 50) or minf(absf(p.x), absf(p.z)) < 4.0:
				continue
			if WORLD.wild_clearing(p) or p.distance_to(WORLD.LAKE) < WORLD.LAKE_RADIUS + 1.0:
				continue
			var q: Vector2 = at.call(p)
			if vis.call(q):
				c.draw_circle(q, maxf(1.2, k * 1.1), WOOD)
	# Rivière la Vive et son pont.
	var river := PackedVector2Array()
	var rz := -WORLD.WIDE_EDGE
	while rz <= WORLD.WIDE_EDGE:
		var q: Vector2 = at.call(Vector3(WORLD.river_x(rz), 0, rz))
		if vis.call(q):
			river.append(q)
		elif river.size() > 1:
			c.draw_polyline(river, WATER, maxf(3.0, 10.0 * k))
			river = PackedVector2Array()
		else:
			river = PackedVector2Array()
		rz += 4.0
	if river.size() > 1:
		c.draw_polyline(river, WATER, maxf(3.0, 10.0 * k))
	# Allées (bornées à la fenêtre) et grand-route vers la ville.
	var e: float = WORLD.WIDE_EDGE - 2.0
	_seg(c, at.call(Vector3(0, 0, -e)), at.call(Vector3(0, 0, e)), half, LANE, maxf(2.0, 3.6 * k))
	_seg(c, at.call(Vector3(-e, 0, 0)), at.call(Vector3(e, 0, 0)), half, LANE, maxf(2.0, 3.6 * k))
	# Saint-Gral : rempart, rues, place, cathédrale.
	var tc: Vector3 = WORLD.TOWN_CENTER
	var th: float = WORLD.TOWN_HALF
	var tq: Vector2 = at.call(tc)
	if absf(tq.x) < half + th * k and absf(tq.y) < half + th * k:
		var r0: Vector2 = at.call(tc - Vector3(th, 0, th))
		var town_rect := Rect2(r0, Vector2(th * 2.0, th * 2.0) * k).intersection(Rect2(-half, -half, size, size))
		c.draw_rect(town_rect, Color("3a3634"))
		for z in TOWN.H_STREETS:
			_seg(c, at.call(Vector3(tc.x - th, 0, z)), at.call(Vector3(tc.x + th, 0, z)), half, LANE, maxf(2.0, 5.0 * k))
		for x in TOWN.V_STREETS:
			_seg(c, at.call(Vector3(x, 0, -th)), at.call(Vector3(x, 0, th)), half, LANE, maxf(2.0, 5.0 * k))
		var pl: Rect2 = TOWN.PLAZA
		var pq: Vector2 = at.call(Vector3(pl.position.x, 0, pl.position.y))
		c.draw_rect(Rect2(pq, pl.size * k).intersection(Rect2(-half, -half, size, size)), Color("6b5a48"))
		var ca: Rect2 = TOWN.CATHEDRAL
		var cq: Vector2 = at.call(Vector3(ca.position.x, 0, ca.position.y))
		c.draw_rect(Rect2(cq, ca.size * k).intersection(Rect2(-half, -half, size, size)), Color("5a5260"))
		c.draw_rect(town_rect, COPPER, false, 1.5)
		if vis.call(tq):
			_label(c, font, tq + Vector2(0, -th * k * 0.55), "Saint-Gral", INK, 12)
	if vis.call(at.call(Vector3(ctr.x, 0, WORLD.MEADOW_Z - 30))):
		_label(c, font, at.call(Vector3(ctr.x, 0, WORLD.MEADOW_Z - 30)), "Les Hautes Herbes", Color("c8c08a"), 11)
	if vis.call(at.call(Vector3(ctr.x, 0, WORLD.DEEP_Z + 30))):
		_label(c, font, at.call(Vector3(ctr.x, 0, WORLD.DEEP_Z + 30)), "Bois profonds", Color("8aa890"), 11)
	var rl: Vector2 = at.call(Vector3(WORLD.river_x(-60.0) + 9.0, 0, -60))
	if vis.call(rl):
		_label(c, font, rl, "La Vive", Color("8fb0c8"), 10)
	# Lieux hors du bourg et leurs sentiers.
	for name in WORLD.ZONES:
		var z: Array = WORLD.ZONES[name]
		var zq: Vector2 = at.call(z[0])
		if not vis.call(zq):
			continue
		_seg(c, at.call(z[2]), zq, half, Color(LANE, 0.8), maxf(1.0, 1.6 * k))
		c.draw_arc(zq, z[1] * k * 0.8, 0, TAU, 24, Color("8a6f9a"), 1.5)
		_label(c, font, zq, name, Color("c9b2d6"), 11)
	if vis.call(at.call(WORLD.LAKE)):
		c.draw_circle(at.call(WORLD.LAKE), WORLD.LAKE_RADIUS * k, WATER)
		_label(c, font, at.call(WORLD.LAKE), "Lac", COPPER, 11)
	var village = hunt.village
	# Maisons : couleur selon la lampe et les vivants, liseré rouge si la maison est en alerte.
	for h in village.frames.size():
		var f: Transform3D = village.frames[h]
		var manor: bool = village.is_manor(h)
		var lo := Vector3(-8, 0, -8) if manor else Vector3(-4, 0, -4)
		var hi := Vector3(8, 0, 4) if manor else Vector3(4, 0, 4)
		if not vis.call(at.call(f.origin)):
			continue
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
	if vis.call(at.call(church)):
		_church(c, font, at.call(church), k)
	var den: Vector2 = at.call(WORLD.LAIR)
	if vis.call(den):
		c.draw_colored_polygon(PackedVector2Array([den + Vector2(0, -7), den + Vector2(6, 0), den + Vector2(0, 7), den + Vector2(-6, 0)]), Color("9fb3a8"))
		_label(c, font, den + Vector2(0, 13), "Repaire", Color("9fb3a8"), 11)
	for name in WORLD.PLACES:
		var q: Vector2 = at.call(WORLD.PLACES[name][0])
		if vis.call(q):
			c.draw_arc(q, 4.0, 0, TAU, 14, Color("8fa6b8"), 1.5)
			_label(c, font, q + Vector2(0, 11), name, Color("8fa6b8"), 10)
	# Habitants que la créature sent (hors des corps).
	var player: Node3D = hunt.player
	for r in village.residents:
		if r["state"] == "dead":
			continue
		if (r["pos"] as Vector3).distance_to(player.global_position) < SENSE:
			c.draw_circle(at.call(r["pos"]), 2.2, Color("f1e6cf"))
	# Citadins et gardes de Saint-Gral que la créature sent ; bêtes proches (brun), loups (gris), corbeaux non.
	if hunt.get("town"):
		for w in hunt.town.list:
			if not w["state"] in ["dead", "home"] and (w["pos"] as Vector3).distance_to(player.global_position) < SENSE:
				c.draw_circle(at.call(w["pos"]), 2.4, Color("7aa0ff") if w["guard"] else Color("f1e6cf"))
	if hunt.get("fauna"):
		for a in hunt.fauna.list:
			if a["kind"] == "corbeau" or (a["pos"] as Vector3).distance_to(player.global_position) > SENSE * 1.6:
				continue
			var aq: Vector2 = at.call(a["pos"])
			if a["state"] == "dead":
				c.draw_circle(aq, 2.0, BLOOD)
			else:
				c.draw_circle(aq, 2.6, Color("9a9aa0") if a["kind"] == "loup" else Color("b08a5a"))
	# Corps : croix rouge ; entourée si le corps a été découvert.
	for b in village.bodies():
		var q: Vector2 = at.call(b["pos"])
		if not vis.call(q):
			continue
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
		gq = gq.clamp(Vector2(-half + 10, -half + 16), Vector2(half - 10, half - 10))
		c.draw_circle(gq, 7.0, Color(0.45, 0.05, 0.06, 0.85))
		c.draw_arc(gq, 9.5, 0, TAU, 20, Color("a8ffcf"), 1.5)
		_label(c, font, gq + Vector2(0, -15), "Grand Noyé", Color("a8ffcf"), 10)
	if hunt.get("lore"):
		for pg in hunt.lore.PAGES:
			if not hunt.lore.found.has(pg[0]):
				var q: Vector2 = at.call(pg[2])
				if vis.call(q):
					c.draw_rect(Rect2(q - Vector2(2.5, 3), Vector2(5, 6)), Color("efe6cf"))
		for echo in hunt.lore.ECHOES:
			if not hunt.lore.echoes.has(echo[0]):
				var q: Vector2 = at.call(hunt.lore._echo_at[echo[0]])
				if vis.call(q):
					c.draw_rect(Rect2(q - Vector2(2.5, 3), Vector2(5, 6)), Color("8fe0c0"))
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

static func _church(c: Control, font: Font, q: Vector2, k: float) -> void:
	c.draw_rect(Rect2(q - Vector2(4, 4) * k, Vector2(8, 8) * k), Color("4a4650"))
	c.draw_line(q + Vector2(0, -2.4) * k, q + Vector2(0, 2.4) * k, INK, 2.0)
	c.draw_line(q + Vector2(-1.4, -0.9) * k, q + Vector2(1.4, -0.9) * k, INK, 2.0)
	_label(c, font, q + Vector2(0, -5.6 * k), "Église", INK, 11)

static func _seg(c: Control, a: Vector2, b: Vector2, half: float, col: Color, width: float) -> void:
	## Segment borné au cadre de la carte (droites horizontales, verticales ou quelconques).
	var lo := Vector2(-half + 1, -half + 1)
	var hi := Vector2(half - 1, half - 1)
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for axis in 2:
		if absf(d[axis]) < 1e-6:
			if a[axis] < lo[axis] or a[axis] > hi[axis]:
				return
			continue
		var ta := (lo[axis] - a[axis]) / d[axis]
		var tb := (hi[axis] - a[axis]) / d[axis]
		t0 = maxf(t0, minf(ta, tb))
		t1 = minf(t1, maxf(ta, tb))
	if t0 < t1:
		c.draw_line(a + d * t0, a + d * t1, col, width)

static func _label(c: Control, font: Font, pos: Vector2, text: String, col: Color, fsize: int) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	c.draw_string(font, pos + Vector2(-w * 0.5, fsize * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)

static func legend() -> String:
	return "Maison ambrée : lampe allumée, brune : on dort, grise : vide ; chiffre : habitants en vie. Liseré rouge : alerte. Porte : blanc fermée, cuivre ouverte, rouge enfoncée.\nCroix rouge : un corps (cerclée : découvert). Points pâles : ceux que tu sens. Points ambrés : veilleurs et lanterne.\nPoints orange : chasseurs de l'Ordre proches. Disque rouge cerclé de vert : le Grand Noyé.\nRectangles pâles : pages à lire. Points bruns : bêtes proches, gris : loups. Bleus : gardes de Saint-Gral.\nLa carte suit la créature : 300 m autour d'elle sur un monde de 472 m."
