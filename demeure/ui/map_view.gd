extends Node2D
## La carte vivante : relief peint depuis la graine, forêts et monts dessinés, territoires,
## routes et caravanes, villes qui grandissent, œuvres, noms des régions, nuages,
## lumière qui suit l'heure réelle du téléphone et saisons qui suivent le mois du monde.
## Doigt : glisser pour se déplacer, pincer pour zoomer, toucher pour choisir.

signal tapped(cell: Vector2i, town_id: int)

const Style = preload("res://demeure/ui/style.gd")
const T = preload("res://demeure/narrative/textes.gd")
const CS := 20.0                 # taille d'une case en unités monde
const SUB := 4                   # pixels de texture par case

var world                        # demeure/sim/world.gd
var cam := Camera2D.new()
var terrain := Sprite2D.new()
var tint := CanvasModulate.new()
var l_static := Node2D.new()     # rivières, forêts, monts
var l_life := Node2D.new()       # territoires, routes, villes, œuvres, noms
var l_move := Node2D.new()       # caravanes, nuages, sélection
var font: Font
var selected := -1
var placing := ""                # action en attente d'un toucher ("" = aucune)
var night := 0.0                 # 0 jour, 1 nuit
var time := 0.0
var _touches := {}
var _pinch_d := 0.0
var _drag_moved := 0.0
var _press_pos := Vector2.ZERO
var _mouse_down := false
var clouds: Array = []
var _hour_override := -1.0       # pour les tests et captures

func _ready() -> void:
	font = ThemeDB.fallback_font
	add_child(tint)
	terrain.centered = false
	terrain.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(terrain)
	for l in [l_static, l_life, l_move]:
		add_child(l)
	l_static.draw.connect(_draw_static)
	l_life.draw.connect(_draw_life)
	l_move.draw.connect(_draw_move)
	add_child(cam)
	cam.make_current()
	var r := RandomNumberGenerator.new()
	r.seed = 99
	for i in 7:
		clouds.append([Vector2(r.randf() * 1920.0, r.randf() * 1200.0), r.randf_range(60, 140), r.randf_range(6, 14)])

func set_world(w) -> void:
	world = w
	build_terrain()
	refresh_all()
	fit()

func map_size() -> Vector2:
	return Vector2(world.W, world.H) * CS

func fit() -> void:
	var view := get_viewport_rect().size
	var z := maxf(view.x / map_size().x, view.y / map_size().y) * 1.05
	cam.zoom = Vector2.ONE * clampf(z, 0.3, 3.0)
	cam.position = map_size() * 0.5
	_clamp_cam()

func focus(cell: Vector2i, zoom := 1.3) -> void:
	var target := (Vector2(cell) + Vector2(0.5, 0.5)) * CS
	if Style.reduced_motion:
		cam.position = target
		cam.zoom = Vector2.ONE * zoom
		_clamp_cam()
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(cam, "position", target, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(cam, "zoom", Vector2.ONE * zoom, 0.6).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(_clamp_cam)

# ------------------------------------------------------------------ relief

func biome_color(b: int) -> Color:
	return [Color("2b4f6e"), Color("3f7896"), Color("e3d3a2"), Color("9cbf6b"), Color("6f9a55"),
		Color("7f9a6e"), Color("b7a873"), Color("9b8f84"), Color("f2f2ee"), Color("d6c58a")][b]

func build_terrain() -> void:
	var wpx: int = world.W * SUB
	var hpx: int = world.H * SUB
	var img := Image.create(wpx, hpx, false, Image.FORMAT_RGB8)
	var e := PackedFloat32Array()
	e.resize(wpx * hpx)
	for py in hpx:
		for px in wpx:
			e[py * wpx + px] = world.elevation_at((px + 0.5) / SUB, (py + 0.5) / SUB)
	for py in hpx:
		for px in wpx:
			var fx := (px + 0.5) / SUB
			var fy := (py + 0.5) / SUB
			var h := e[py * wpx + px]
			var b: int = world.biome_for(h, world.moisture_at(fx, fy), fy)
			var col := biome_color(b)
			if b <= 1:
				var depth := clampf((world.sea_level - h) / 0.35, 0.0, 1.0)
				col = Color("5d9fb0").lerp(Color("22425f"), depth)
				# écume près des côtes
				if h > world.sea_level - 0.012:
					col = col.lerp(Color("cfe6e0"), 0.55)
			else:
				var hx := e[py * wpx + mini(px + 1, wpx - 1)] - e[py * wpx + maxi(px - 1, 0)]
				var hy := e[mini(py + 1, hpx - 1) * wpx + px] - e[maxi(py - 1, 0) * wpx + px]
				var shade := clampf(0.5 - (hx + hy) * 9.0, 0.0, 1.0)
				col = col.darkened(0.18 * (1.0 - shade)).lightened(0.12 * shade)
				col = col.lerp(Color("4a5a48"), clampf((h - world.sea_level) * 0.25, 0.0, 0.12))
			img.set_pixel(px, py, col)
	terrain.texture = ImageTexture.create_from_image(img)
	terrain.scale = Vector2.ONE * (CS / SUB)

func refresh_all() -> void:
	l_static.queue_redraw()
	l_life.queue_redraw()

func _hash(i: int, k: int) -> float:
	var h := (i * 73856093) ^ (k * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return float(h & 0xffff) / 65535.0

func _season() -> int:
	# 0 hiver, 1 printemps, 2 été, 3 automne
	var m: int = world.month % 12
	if m in [11, 0, 1]:
		return 0
	if m in [2, 3, 4]:
		return 1
	if m in [5, 6, 7]:
		return 2
	return 3

func _poly_circle(c: Vector2, r: float, n := 9) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p

func _draw_static() -> void:
	if world == null:
		return
	var ci := l_static
	# rivières
	var rc := Color("5aa6c4")
	for y in world.H:
		for x in world.W:
			var i: int = world.idx(x, y)
			if world.river[i] != 1:
				continue
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * CS
			for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if world.inside(nx, ny) and (world.river[world.idx(nx, ny)] == 1 or world.is_water(world.idx(nx, ny))):
					ci.draw_line(p, (Vector2(nx, ny) + Vector2(0.5, 0.5)) * CS, rc, 4.0, true)
	var season := _season()
	var leaf: Color = [Color("5b7f62"), Color("5f9a4e"), Color("4d8443"), Color("c0793a")][season]
	var leaf2: Color = [Color("e8ecea"), Color("8cc067"), Color("6aa553"), Color("dca04a")][season]
	var ink := Color("2c3b2e")
	for y in world.H:
		for x in world.W:
			var i: int = world.idx(x, y)
			var b: int = world.land_biome(i)
			var base := Vector2(x, y) * CS
			if b == 4 or (b == 5 and _hash(i, 3) < 0.4):
				for k in 2:
					var c := base + Vector2(_hash(i, k) * 0.7 + 0.15, _hash(i, k + 7) * 0.7 + 0.15) * CS
					var r := CS * (0.26 + _hash(i, k + 3) * 0.1)
					ci.draw_colored_polygon(_poly_circle(c + Vector2(1.5, 2.5), r), Color(0, 0, 0, 0.18))
					ci.draw_colored_polygon(_poly_circle(c, r + 1.5), ink)
					ci.draw_colored_polygon(_poly_circle(c, r), leaf)
					ci.draw_colored_polygon(_poly_circle(c - Vector2(r, r) * 0.3, r * 0.45, 7), leaf2)
			elif b == 7 or b == 8:
				if b == 8 and world.elev[i] < world.hill_level:
					continue
				if (x + 2 * y) % 3 == 0:
					var c := base + Vector2(0.5, 0.75) * CS
					var hgt := CS * (0.8 + _hash(i, 1) * 0.5)
					var tri := PackedVector2Array([c + Vector2(-CS * 0.6, 0), c + Vector2(0, -hgt), c + Vector2(CS * 0.6, 0)])
					ci.draw_colored_polygon(tri, Color("8a7f76"))
					ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -hgt), c + Vector2(CS * 0.6, 0), c + Vector2(CS * 0.1, 0)]), Color("6d645d"))
					ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-CS * 0.22, -hgt * 0.63), c + Vector2(0, -hgt), c + Vector2(CS * 0.22, -hgt * 0.63)]), Color("f4f3ee"))
					tri.append(tri[0])
					ci.draw_polyline(tri, Color("3a332e"), 1.6, true)
	# givre d'hiver
	if season == 0:
		for y in range(0, world.H, 2):
			for x in range(0, world.W, 2):
				var i: int = world.idx(x, y)
				if not world.is_water(i) and y < world.H * 0.55:
					ci.draw_rect(Rect2(Vector2(x, y) * CS, Vector2(CS * 2, CS * 2)), Color(1, 1, 1, 0.12 * (1.0 - float(y) / (world.H * 0.55))))

func _draw_life() -> void:
	if world == null:
		return
	var ci := l_life
	# territoires
	for t in world.towns:
		if not t["alive"]:
			continue
		var c: Dictionary = world.culture(int(t["c"]))
		var col := Color(String(c.get("col", "777777")))
		var p := _tp(t)
		ci.draw_colored_polygon(_poly_circle(p, CS * 3.0, 20), Color(col, 0.13))
	# bénédictions
	for b in world.blessings:
		var p := (Vector2(int(b["x"]), int(b["y"])) + Vector2(0.5, 0.5)) * CS
		ci.draw_arc(p, float(b["r"]) * CS, 0, TAU, 48, Color("b8e07a", 0.6), 3.0, true)
		ci.draw_colored_polygon(_poly_circle(p, float(b["r"]) * CS, 24), Color("b8e07a", 0.12))
	# routes
	for r in world.routes:
		var a: Dictionary = world.town(int(r[0]))
		var b: Dictionary = world.town(int(r[1]))
		if a.is_empty() or b.is_empty():
			continue
		var pa := _tp(a)
		var pb := _tp(b)
		if r[2]:
			ci.draw_dashed_line(pa, pb, Color("eaf4f0", 0.75), 2.0, 8.0)
		else:
			ci.draw_line(pa, pb, Color("5b4a36", 0.55), 4.0, true)
			ci.draw_line(pa, pb, Color("e9d9b0", 0.8), 2.0, true)
	# œuvres
	for w in world.works:
		_draw_work(ci, w)
	# villes
	for t in world.towns:
		if t["alive"]:
			_draw_town(ci, t)
	# noms des régions
	for r in world.regions:
		var key := str(int(r["id"]))
		if not world.region_names.has(key):
			continue
		var name: String = world.region_names[key]
		var size := 15 if int(r["n"]) < 60 else 19
		var p := (Vector2(int(r["x"]), int(r["y"])) + Vector2(0.5, 0.5)) * CS
		var wdt := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var col := Color("eaf4f0", 0.85) if r["k"] == "mer" else Color("2c2a24", 0.7)
		ci.draw_string(font, p - Vector2(wdt * 0.5, 0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	# noms des villes
	for t in world.towns:
		if not t["alive"]:
			continue
		var big := float(t["p"]) > 140.0
		if cam.zoom.x < 0.75 and not big:
			continue
		var size := 15 if not big else 17
		var name: String = t["n"]
		var wdt := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var p := _tp(t) + Vector2(-wdt * 0.5, CS * 1.15)
		ci.draw_string_outline(font, p, name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color("23314a", 0.85))
		ci.draw_string(font, p, name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("fbf3df"))

func _tp(t: Dictionary) -> Vector2:
	return (Vector2(int(t["x"]), int(t["y"])) + Vector2(0.5, 0.5)) * CS

func _draw_town(ci: CanvasItem, t: Dictionary) -> void:
	var c: Dictionary = world.culture(int(t["c"]))
	var roof := Color(String(c.get("col", "777777")))
	var p := _tp(t)
	var n := clampi(1 + int(float(t["p"]) / 40.0), 1, 9)
	var id := int(t["id"])
	for k in n:
		var a := TAU * _hash(id, k) + k * 2.1
		var d := 0.0 if k == 0 else CS * (0.35 + 0.42 * float(k) / n)
		var hp := p + Vector2(cos(a), sin(a) * 0.7) * d
		var s := CS * (0.34 if k == 0 else 0.26)
		var body := Rect2(hp + Vector2(-s, -s * 0.5), Vector2(s * 2, s * 1.4))
		ci.draw_rect(Rect2(body.position + Vector2(2, 3), body.size), Color(0, 0, 0, 0.22))
		ci.draw_rect(body, Color("f3e7cc"))
		ci.draw_rect(body, Color("2a2622"), false, 1.6)
		var rp := PackedVector2Array([hp + Vector2(-s * 1.25, -s * 0.45), hp + Vector2(0, -s * 1.5), hp + Vector2(s * 1.25, -s * 0.45)])
		ci.draw_colored_polygon(rp, roof)
		rp.append(rp[0])
		ci.draw_polyline(rp, Color("2a2622"), 1.6, true)
		if night > 0.35:
			ci.draw_rect(Rect2(hp + Vector2(-s * 0.35, -s * 0.15), Vector2(s * 0.7, s * 0.5)), Color("ffd27a", night))
		else:
			ci.draw_rect(Rect2(hp + Vector2(-s * 0.3, -s * 0.1), Vector2(s * 0.6, s * 0.45)), Color("5a4a3a"))
	if t.has("hurt") and world.month - int(t["hurt"]) < 12:
		ci.draw_line(p + Vector2(CS * 0.4, -CS * 0.9), p + Vector2(CS * 0.6, -CS * 1.6), Color(0.3, 0.3, 0.3, 0.6), 4.0)

func _draw_work(ci: CanvasItem, w: Dictionary) -> void:
	var p := (Vector2(int(w["x"]), int(w["y"])) + Vector2(0.5, 0.2)) * CS
	var ink := Color("2a2622")
	var stone := Color("cfc3a8")
	match String(w["k"]):
		"ruines":
			for k in 3:
				ci.draw_rect(Rect2(p + Vector2(-8 + k * 6, -4 - (k % 2) * 4), Vector2(5, 6 + (k % 2) * 4)), Color("9a948a"))
		"pierre":
			var g := 0.5 + 0.5 * sin(time * 2.0)
			ci.draw_colored_polygon(_poly_circle(p, CS * (0.9 + g * 0.15), 18), Color("ffe3a0", 0.18 + night * 0.2))
			var st := PackedVector2Array([p + Vector2(-5, 6), p + Vector2(-6, -8), p + Vector2(0, -15), p + Vector2(6, -7), p + Vector2(5, 6)])
			ci.draw_colored_polygon(st, Color("7f7a70"))
			st.append(st[0])
			ci.draw_polyline(st, ink, 1.8, true)
			ci.draw_circle(p + Vector2(0, -5), 2.0, Color("ffd27a"))
		"phare":
			var body := PackedVector2Array([p + Vector2(-4, 8), p + Vector2(-2.5, -14), p + Vector2(2.5, -14), p + Vector2(4, 8)])
			ci.draw_colored_polygon(body, Color("f2ede2"))
			ci.draw_rect(Rect2(p + Vector2(-3.5, -4), Vector2(7, 4)), Color("b5523b"))
			body.append(body[0])
			ci.draw_polyline(body, ink, 1.5, true)
			var glow := 0.4 + 0.6 * night
			ci.draw_circle(p + Vector2(0, -16), 3.5, Color("ffd27a", glow))
			if night > 0.3:
				var a := time * 1.5
				ci.draw_line(p + Vector2(0, -16), p + Vector2(0, -16) + Vector2(cos(a), sin(a) * 0.5) * 50.0, Color("ffe7a8", 0.35 * night), 6.0)
		"tour", "observatoire", "horloge":
			ci.draw_rect(Rect2(p + Vector2(-4, -14), Vector2(8, 22)), stone)
			ci.draw_rect(Rect2(p + Vector2(-4, -14), Vector2(8, 22)), ink, false, 1.5)
			if w["k"] == "observatoire":
				ci.draw_arc(p + Vector2(0, -14), 6, PI, TAU, 10, ink, 2.0)
			elif w["k"] == "horloge":
				ci.draw_circle(p + Vector2(0, -8), 3, Color("f3e7cc"))
				ci.draw_line(p + Vector2(0, -8), p + Vector2(0, -8) + Vector2(cos(time), sin(time)) * 2.5, ink, 1.0)
			else:
				for k in 3:
					ci.draw_rect(Rect2(p + Vector2(-5 + k * 4, -17), Vector2(2.5, 3)), stone)
		"pont":
			ci.draw_arc(p + Vector2(0, 4), 9, PI, TAU, 12, Color("8a7a62"), 4.0)
			ci.draw_line(p + Vector2(-11, -5), p + Vector2(11, -5), ink, 1.5)
		"moulin":
			ci.draw_rect(Rect2(p + Vector2(-4, -6), Vector2(8, 13)), stone)
			for k in 4:
				var a := time * 1.2 + k * PI * 0.5
				ci.draw_line(p + Vector2(0, -6), p + Vector2(0, -6) + Vector2(cos(a), sin(a)) * 11.0, ink, 2.0)
		"jardin":
			for k in 4:
				ci.draw_circle(p + Vector2(-6 + k * 4, (k % 2) * 3), 3.0, Color("d77a9a") if k % 2 == 0 else Color("f1c94a"))
		_:
			var roofc := Color("9c5a2a")
			ci.draw_rect(Rect2(p + Vector2(-8, -6), Vector2(16, 12)), stone)
			ci.draw_rect(Rect2(p + Vector2(-8, -6), Vector2(16, 12)), ink, false, 1.5)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-10, -6), p + Vector2(0, -14), p + Vector2(10, -6)]), roofc)
			for k in 3:
				ci.draw_line(p + Vector2(-5 + k * 5, -4), p + Vector2(-5 + k * 5, 6), ink, 1.2)

func _draw_move() -> void:
	if world == null:
		return
	var ci := l_move
	# caravanes et navires
	for r in world.routes:
		var a: Dictionary = world.town(int(r[0]))
		var b: Dictionary = world.town(int(r[1]))
		if a.is_empty() or b.is_empty():
			continue
		var pa := _tp(a)
		var pb := _tp(b)
		var len := pa.distance_to(pb)
		var u := fmod(time * 22.0 / maxf(len, 1.0) + _hash(int(r[0]), int(r[1])), 2.0)
		if u > 1.0:
			u = 2.0 - u
		var q := pa.lerp(pb, u)
		if r[2]:
			ci.draw_colored_polygon(PackedVector2Array([q + Vector2(-6, 0), q + Vector2(6, 0), q + Vector2(4, 4), q + Vector2(-4, 4)]), Color("6b4a2e"))
			ci.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -1), q + Vector2(0, -10), q + Vector2(5, -2)]), Color("f3ead6"))
		else:
			ci.draw_circle(q, 3.2, Color("2a2622"))
			ci.draw_circle(q, 2.2, Color("e9b26b"))
	# nuages (ombre et corps)
	for cl in clouds:
		var pos: Vector2 = cl[0] + Vector2(time * cl[2], 0)
		pos.x = fposmod(pos.x + 200.0, map_size().x + 400.0) - 200.0
		var r: float = cl[1]
		for k in 4:
			var o := Vector2((k - 1.5) * r * 0.45, sin(k * 1.7) * r * 0.15)
			ci.draw_colored_polygon(_poly_circle(pos + o + Vector2(30, 40), r * 0.5, 16), Color(0.1, 0.15, 0.2, 0.05))
		for k in 4:
			var o := Vector2((k - 1.5) * r * 0.45, sin(k * 1.7) * r * 0.15)
			ci.draw_colored_polygon(_poly_circle(pos + o, r * 0.5, 16), Color(1, 1, 1, 0.05 + 0.03 * (1.0 - night)))
	# sélection
	if selected >= 0:
		var t: Dictionary = world.town(selected)
		if not t.is_empty():
			var p := _tp(t)
			var k := 0.5 + 0.5 * sin(time * 4.0)
			ci.draw_arc(p, CS * (1.4 + 0.15 * k), 0, TAU, 40, Color("5fa8a0"), 4.0, true)
			ci.draw_arc(p, CS * (1.4 + 0.15 * k), 0, TAU, 40, Color("23314a", 0.6), 1.5, true)

func _process(delta: float) -> void:
	time += delta
	var hour := _hour_override
	if hour < 0.0:
		var d := Time.get_datetime_dict_from_system()
		hour = float(d["hour"]) + float(d["minute"]) / 60.0
	# lumière : nuit 21h→6h, aube et crépuscule chauds
	var day := Color(1, 1, 1)
	var dusk := Color(1.0, 0.82, 0.68)
	var nightc := Color(0.42, 0.48, 0.72)
	var col := day
	var n := 0.0
	if hour < 5.0 or hour >= 22.0:
		col = nightc
		n = 1.0
	elif hour < 7.0:
		var k := (hour - 5.0) / 2.0
		col = nightc.lerp(dusk, k) if k < 0.5 else dusk.lerp(day, (k - 0.5) * 2.0)
		n = 1.0 - k
	elif hour >= 19.0:
		var k := (hour - 19.0) / 3.0
		col = day.lerp(dusk, k * 2.0) if k < 0.5 else dusk.lerp(nightc, (k - 0.5) * 2.0)
		n = k
	if absf(n - night) > 0.05:
		night = n
		l_life.queue_redraw()
	tint.color = col
	l_move.queue_redraw()
	if int(time * 4.0) != int((time - delta) * 4.0):
		# phares, moulins et pierres animés quatre fois par seconde : peu coûteux
		l_life.queue_redraw()

# ------------------------------------------------------------------ doigt et souris

func _clamp_cam() -> void:
	if world == null:
		return
	var view := get_viewport_rect().size / cam.zoom
	var ms := map_size()
	var minz := maxf(view.x / ms.x, view.y / ms.y)
	if minz > 1.0:
		cam.zoom *= minz
		view = get_viewport_rect().size / cam.zoom
	cam.position.x = clampf(cam.position.x, view.x * 0.5, ms.x - view.x * 0.5)
	cam.position.y = clampf(cam.position.y, view.y * 0.5, ms.y - view.y * 0.5)

func _zoom_at(screen: Vector2, factor: float) -> void:
	var before := screen_to_world(screen)
	var z := clampf(cam.zoom.x * factor, 0.3, 3.2)
	cam.zoom = Vector2(z, z)
	_clamp_cam()
	var after := screen_to_world(screen)
	cam.position += before - after
	_clamp_cam()
	l_life.queue_redraw()

func screen_to_world(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * p

func _unhandled_input(e: InputEvent) -> void:
	if world == null:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_touches[e.index] = e.position
			if _touches.size() == 1:
				_press_pos = e.position
				_drag_moved = 0.0
			elif _touches.size() == 2:
				var v: Array = _touches.values()
				_pinch_d = (v[0] as Vector2).distance_to(v[1])
		else:
			var was_single := _touches.size() == 1
			_touches.erase(e.index)
			if was_single and _drag_moved < 14.0 and not e.canceled:
				_tap(e.position)
			if _touches.size() < 2:
				_drag_moved = maxf(_drag_moved, 99.0) if _touches.size() == 1 else _drag_moved
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		_touches[e.index] = e.position
		if _touches.size() >= 2:
			var v: Array = _touches.values()
			var d := (v[0] as Vector2).distance_to(v[1])
			if _pinch_d > 0.0:
				_zoom_at(((v[0] as Vector2) + (v[1] as Vector2)) * 0.5, d / _pinch_d)
			_pinch_d = d
			_drag_moved = 99.0
		else:
			cam.position -= e.relative / cam.zoom
			_drag_moved += e.relative.length()
			_clamp_cam()
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom_at(e.position, 1.12)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom_at(e.position, 1.0 / 1.12)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_mouse_down = true
				_drag_moved = 0.0
			else:
				_mouse_down = false
				if _drag_moved < 8.0:
					_tap(e.position)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and _mouse_down:
		cam.position -= e.relative / cam.zoom
		_drag_moved += e.relative.length()
		_clamp_cam()
	elif e is InputEventMagnifyGesture:
		_zoom_at(e.position, e.factor)

func _tap(screen: Vector2) -> void:
	var wp := screen_to_world(screen)
	var cell := Vector2i(int(wp.x / CS), int(wp.y / CS))
	var best := -1
	var bd := CS * 1.4
	for t in world.towns:
		if not t["alive"]:
			continue
		var d := _tp(t).distance_to(wp)
		if d < bd:
			bd = d
			best = int(t["id"])
	tapped.emit(cell, best)
