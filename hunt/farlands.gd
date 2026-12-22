extends RefCounted
## Terres lointaines (tournant réaliste, demande de Julien du 2026-12-21 : « que la map soit plus grande, qu'il y ait
## vraiment de tout »). Huit lieux entre 236 m et 372 m du bourg, ajoutés avant la fusion des maillages comme
## hunt/outskirts.gd. Chacun a son décor, son écho à lire (hunt/lore.gd, ECHOES) et sa hantise (hunt/haunts.gd).
const HAUNTS = preload("res://hunt/haunts.gd")
const PROPS = preload("res://kit/props/props.gd")
const WORLD = preload("res://world.gd")
const BRICK := "694c44"
const STONE := "6b6862"
const DRESSED := "7e786c"
const MOSS := "4d5a48"
const OLD := "4a3a30"
const BOARD := "5a4334"
const DARK := "2e2724"
const IRON := "2c2a2e"
const PLASTER := "998478"
const PALE := "a9a89c"
const CLOTH := "7a6a50"
const BLOOD := "4a0508"
const VOID := "0a0808"
const WATER := "1d3540"

const VEIN := "7a1a16"          # minerai rouge

static func build(w) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1889
	for k in ["Abbaye de Roc-Noir", "Sanatorium Sainte-Agathe", "Ferme des Aubrac", "Halte de Saint-Gral", "Foire Barnave",
			"Mine du Fer-Rouge", "Marais des Pendus", "Maison du Passeur"]:
		var z: Array = WORLD.ZONES[k]
		w.frame = Transform3D(Basis(Vector3.UP, z[3]), z[0])
		match k:
			"Abbaye de Roc-Noir": _abbey(w, rng)
			"Sanatorium Sainte-Agathe": _asylum(w, rng)
			"Ferme des Aubrac": _farm(w, rng)
			"Halte de Saint-Gral": _station(w, rng)
			"Foire Barnave": _fair(w, rng)
			"Mine du Fer-Rouge": _mine(w, rng)
			"Marais des Pendus": _marsh(w, rng)
			"Maison du Passeur": _ferry(w, rng)
	w.frame = Transform3D.IDENTITY

# --- Outils --------------------------------------------------------------------------------------------------

static func b(w, x: float, y: float, z: float, sx: float, sy: float, sz: float, col: String, solid := false, rot := Vector3.ZERO, kind := "box") -> void:
	w.p(kind, Vector3(x, y, z), Vector3(sx, sy, sz), col, rot, solid)

## Mur de (x0, z0) à (x1, z1), parallèle à un axe. holes : [début, fin, bas, haut] en mètres le long du mur.
static func wall(w, x0: float, z0: float, x1: float, z1: float, y0: float, y1: float, th: float, col: String, holes := [], kind := "box") -> void:
	var along_x := absf(x1 - x0) > absf(z1 - z0)
	var len := absf(x1 - x0) if along_x else absf(z1 - z0)
	var lo := minf(x0, x1) if along_x else minf(z0, z1)
	var fixed := z0 if along_x else x0
	var piece := func(a: float, c: float, u: float, v: float) -> void:
		if c - a < .02 or v - u < .02:
			return
		var m := lo + (a + c) * .5
		if along_x:
			w.p(kind, Vector3(m, (u + v) * .5, fixed), Vector3(c - a, v - u, th), col, Vector3.ZERO, true)
		else:
			w.p(kind, Vector3(fixed, (u + v) * .5, m), Vector3(th, v - u, c - a), col, Vector3.ZERO, true)
	var cur := 0.0
	var sorted := holes.duplicate()
	sorted.sort_custom(func(p, q): return p[0] < q[0])
	for h in sorted:
		piece.call(cur, h[0], y0, y1)
		piece.call(h[0], h[1], y0, h[2])
		piece.call(h[0], h[1], h[3], y1)
		cur = h[1]
	piece.call(cur, len, y0, y1)

static func gable(w, x: float, y: float, z: float, wd: float, dp: float, rise: float, wall_col: String, roof: String, along_z := true) -> void:
	## Toit à deux pans (faîtage le long de z si along_z), pignons fermés.
	var half := (wd if along_z else dp) * .5
	var length := dp if along_z else wd
	w.p("prism", Vector3(x, y, z), Vector3(half * 2.0, rise, length), wall_col, Vector3(0, 0.0 if along_z else PI * .5, 0))
	var slope := sqrt(half * half + rise * rise)
	var ang := atan2(rise, half)
	for s in [-1.0, 1.0]:
		if along_z:
			w.p("roof", Vector3(x + s * half * .5, y + rise * .5 + .1, z), Vector3(slope + .5, .16, length + .7), roof, Vector3(0, 0, -s * ang))
		else:
			w.p("roof", Vector3(x, y + rise * .5 + .1, z + s * half * .5), Vector3(length + .7, .16, slope + .5), roof, Vector3(s * ang, 0, 0))

static func item(w, nom: String, at: Vector3, yaw := 0.0, sc := Vector3.ONE, solid := true) -> void:
	## Objet scanné posé dans le repère du lieu.
	PROPS.place(w, nom, w.frame * Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(sc), at), solid)

static func board(w, text: String, at: Vector3, size: int, col: String, tilt := 0.0, yaw := 0.0) -> void:
	## Lettres peintes sur une enseigne (repère du lieu).
	var sign := Label3D.new()
	sign.text = text
	sign.font_size = size
	sign.pixel_size = .0053
	sign.modulate = Color(col)
	sign.outline_size = 0
	sign.shaded = true
	sign.double_sided = false
	sign.visibility_range_end = 45.0
	sign.transform = w.frame * Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt), at)
	w.add_child(sign)

static func dead_tree(w, x: float, z: float, rng: RandomNumberGenerator, h := 7.0) -> void:
	## Arbre mort scanné : noté ici, planté par hunt/real.gd avec le reste de la forêt (kit/flora/field.gd).
	var at: Vector3 = w.frame * Vector3(x, 0, z)
	w.wall(Transform3D(Basis.IDENTITY, at + Vector3.UP * h * .5), Vector3(.45, h, .45))
	var list: Array = w.get_meta("morts", [])
	list.append([["mort_a", "mort_c"][rng.randi() % 2], Vector3(at.x, 0, at.z), h * 1.55, rng.randf() * TAU])
	w.set_meta("morts", list)

static func rubble(w, x: float, z: float, r: float, n: int, rng: RandomNumberGenerator, col := STONE) -> void:
	for i in n:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var s := rng.randf_range(.18, .7)
		var size := Vector3(s, s * .7, s * rng.randf_range(.6, 1.1))
		var rot := Vector3(rng.randf() * .8, rng.randf() * TAU, rng.randf() * .6)
		# Deux tiers de moellons éclatés, un tiers de pierres encore taillées à demi enfouies.
		if i % 3:
			w.p("rock", Vector3(x + cos(a) * d, s * .16, z + sin(a) * d), size * 1.25, col, rot * Vector3(.4, 1, .4))
		else:
			w.p("masonry", Vector3(x + cos(a) * d, s * .16, z + sin(a) * d), size, col, rot)

static func fence(w, x0: float, z0: float, x1: float, z1: float, rng: RandomNumberGenerator, col := OLD) -> void:
	var a := Vector3(x0, 0, z0)
	var c := Vector3(x1, 0, z1)
	var n := maxi(1, int(a.distance_to(c) / 2.2))
	var yaw := atan2(c.x - a.x, c.z - a.z)
	for i in n + 1:
		var q := a.lerp(c, float(i) / n)
		w.p("box", q + Vector3.UP * .55, Vector3(.13, 1.1 + rng.randf() * .2, .13), col, Vector3(rng.randf_range(-.12, .12), yaw, rng.randf_range(-.12, .12)))
		if i < n and rng.randf() < .86:
			for y in [.45, .9]:
				w.p("box", a.lerp(c, (i + .5) / n) + Vector3.UP * (y + rng.randf_range(-.06, .06)), Vector3(.06, .1, a.distance_to(c) / n), col, Vector3(rng.randf_range(-.05, .05), yaw, 0))

static func crumble(w, x0: float, z0: float, x1: float, z1: float, y: float, th: float, col: String, rng: RandomNumberGenerator, high := 1.5) -> void:
	## Crête de mur en ruine : moellons restés debout, irréguliers, jamais une arête droite.
	var a := Vector3(x0, 0, z0)
	var c := Vector3(x1, 0, z1)
	var len := a.distance_to(c)
	var yaw := atan2(c.x - a.x, c.z - a.z)
	var wave := rng.randf() * 9.0
	var d := 0.0
	while d < len:
		var s := rng.randf_range(.5, 1.15)
		var h := maxf(.12, (sin(d * .55 + wave) * .5 + .5) * high + rng.randf_range(-.25, .35))
		w.p("masonry", a.lerp(c, minf(1.0, (d + s * .5) / len)) + Vector3.UP * (y + h * .5 - .1), Vector3(th * rng.randf_range(.75, 1.0), h + .2, s + .06), col, Vector3(rng.randf_range(-.05, .05), yaw, rng.randf_range(-.04, .04)))
		d += s

# --- Abbaye de Roc-Noir : nef éventrée, piliers, autel renversé, cloître, clocher fendu ----------------------------

static func _abbey(w, rng: RandomNumberGenerator) -> void:
	var win := [[3.0, 4.6, 2.2, 7.5], [8.0, 9.6, 2.2, 7.5], [13.0, 14.6, 2.2, 7.5], [18.0, 19.6, 2.2, 7.5]]
	b(w, 0, .03, 0, 12, .06, 24, "413536")
	wall(w, -6, -12, -6, 12, 0, 9.5, .9, STONE, win, "masonry")
	wall(w, 6, -12, 6, 5, 0, 9.5, .9, STONE, win.slice(0, 3), "masonry")
	wall(w, 6, 5, 6, 9, 0, 3.2, .9, STONE, [], "masonry")
	wall(w, -6, -12, 6, -12, 0, 11, .9, STONE, [[4.2, 7.8, 3.0, 9.6]], "masonry")
	wall(w, -6, 12, 6, 12, 0, 7, .9, STONE, [[4.6, 7.4, 0, 4.2]], "masonry")
	w.p("prism", Vector3(0, 11, -12), Vector3(12.6, 4.5, .9), STONE)
	for z in [-8.5, -3.5, 1.5, 6.5]:
		for s in [-1, 1]:
			var broken: bool = z > 0 and s > 0
			var h := 2.4 + rng.randf() if broken else 8.5
			b(w, s * 3.2, h * .5, z, .85, h, .85, DRESSED, true, Vector3.ZERO, "drum")
			b(w, s * 3.2, .25, z, 1.3, .5, 1.3, DRESSED, false, Vector3.ZERO, "masonry")
			if not broken:
				b(w, s * 3.2, h, z, 1.3, .5, 1.3, DRESSED, false, Vector3.ZERO, "masonry")
			b(w, s * 7.2, 3.4, z, 1.8, 6.8, .8, STONE, true, Vector3.ZERO, "masonry")
			b(w, s * 7.0, 7.0, z, 1.9, .5, .9, STONE, false, Vector3(0, 0, s * -.6), "masonry")
	# Arcs-doubleaux encore debout, au-dessus du vide.
	for z in [-8.5, -3.5]:
		for k in 9:
			var a := PI * (k + .5) / 9.0
			b(w, cos(a) * 3.2, 8.6 + sin(a) * 2.7, z, .55, 1.25, .6, DRESSED, false, Vector3(0, 0, a), "masonry")
	# Portail : trois voussures en retrait, tympan aveugle, colonnettes, deux saints décapités par le gel.
	for k in 3:
		w.p("arche", Vector3(0, 3.35 - k * .36, 12.75 - k * .14), Vector3(5.4 - k * .75, 6.7 - k * .72, .5), [DRESSED, "736762", DRESSED][k])
	w.p("ogive", Vector3(0, 4.72, 12.46), Vector3(2.8, 1.3, .2), "736762")
	b(w, 0, 4.12, 12.52, 3.0, .3, .3, DRESSED, false, Vector3.ZERO, "masonry")
	for s in [-1, 1]:
		b(w, s * 3.3, .55, 12.9, .9, 1.1, .9, DRESSED, true, Vector3.ZERO, "masonry")
		item(w, "statue_gothique", Vector3(s * 3.3, 1.1, 12.9), 0.0, Vector3.ONE * .85, false)
		b(w, s * 5.6, 3.2, 12.8, 1.1, 6.4, 1.1, DRESSED, true, Vector3.ZERO, "masonry")
	# Fenêtres hautes : l'arc brisé et son meneau tiennent encore dans le mur.
	for z in [-8.2, -3.2, 1.8, 6.8]:
		for s in [-1, 1]:
			if s > 0 and z > 3.0:
				continue
			w.p("arche", Vector3(s * 6.0, 5.0, z), Vector3(2.0, 5.9, 1.1), DRESSED, Vector3(0, PI * .5, 0))
			b(w, s * 6.0, 4.4, z, .14, 4.4, .14, DRESSED)
	w.p("arche", Vector3(0, 6.4, -12), Vector3(4.4, 7.4, 1.2), DRESSED)
	for x in [-.6, .6]:
		b(w, x, 5.8, -12, .16, 5.6, .16, DRESSED)
	crumble(w, -6, -12, -6, 12, 9.5, .9, STONE, rng, 2.0)
	crumble(w, 6, -12, 6, 5, 9.5, .9, STONE, rng, 1.6)
	crumble(w, 6, 5, 6, 9, 3.2, .9, STONE, rng, 3.4)
	crumble(w, -6, 12, 6, 12, 7, .9, STONE, rng, 2.6)
	crumble(w, -13, 6, -8, 6, 15, .9, STONE, rng, 2.4)
	crumble(w, -13, 11, -8, 11, 11, .9, STONE, rng, 3.0)
	crumble(w, -13, 6, -13, 11, 13, .9, STONE, rng, 2.8)
	crumble(w, -8, 6, -8, 11, 8, .9, STONE, rng, 3.4)
	for q in [[-6.6, 13.2, 3.2, 1.3], [7.4, 9.5, 4.2, 1.6], [-14.5, 9, 3.6, 1.8], [6.8, -13.5, 3.4, 1.1]]:
		b(w, q[0], -.1, q[1], q[2], q[3], q[2] * .8, "4d5a48", false, Vector3(0, rng.randf() * TAU, 0), "mound")
	# Autel, croix renversée, bougies, bancs de travers.
	b(w, 0, .6, -9.5, 2.6, 1.2, 1.1, DRESSED, true, Vector3.ZERO, "masonry")
	b(w, 0, 1.24, -9.5, 2.9, .12, 1.3, DRESSED)
	b(w, 0, 1.315, -9.4, 1.5, .02, .7, BLOOD)
	b(w, 0, 3.0, -11.3, .22, 3.6, .2, DARK)
	b(w, 0, 1.9, -11.3, 1.7, .22, .2, DARK)
	for k in 9:
		var x := -1.2 + k * .3
		b(w, x, 1.4, -9.1, .06, .22 + rng.randf() * .14, .06, "d8d0bc")
		if k % 2 == 0:
			w.p("light", Vector3(x, 1.62, -9.1), Vector3(.05, .1, .05), WORLD.LIGHT)
	for r in 4:
		for s in [-1, 1]:
			var yaw := rng.randf_range(-.35, .35)
			for q in [-.6, .6]:
				item(w, "banc", Vector3(s * 1.6, 0, -5.5 + r * 2.4) + Basis(Vector3.UP, yaw) * Vector3(q, 0, 0), yaw + PI, Vector3.ONE, q > 0)
	# Clocher fendu et cloître.
	wall(w, -13, 6, -8, 6, 0, 15, .9, STONE, [[1.7, 3.3, 0, 3]], "masonry")
	wall(w, -13, 11, -8, 11, 0, 11, .9, STONE, [], "masonry")
	wall(w, -13, 6, -13, 11, 0, 13, .9, STONE, [], "masonry")
	wall(w, -8, 6, -8, 11, 0, 8, .9, STONE, [], "masonry")
	for i in 7:
		b(w, 10.5 + (i % 7) * 1.9, 1.3, -6, .32, 2.6, .32, DRESSED, i % 2 == 0, Vector3.ZERO, "drum")
		b(w, 10.5 + (i % 7) * 1.9, 1.3, 5, .32, 2.6, .32, DRESSED, i % 2 == 0, Vector3.ZERO, "drum")
	b(w, 16.2, 2.8, -6, 12.6, .45, .7, STONE, false, Vector3.ZERO, "masonry")
	b(w, 13.0, 2.8, 5, 6.0, .45, .7, STONE, false, Vector3.ZERO, "masonry")
	b(w, 16.2, .5, -.5, 2.0, 1.0, 2.0, STONE, true, Vector3.ZERO, "drum")
	b(w, 16.2, 1.01, -.5, 1.5, .03, 1.5, VOID, false, Vector3.ZERO, "drum")
	for i in 11:
		var q := Vector3(-16 + rng.randf() * 34, 0, 15 + rng.randf() * 5)
		b(w, q.x, .42, q.z, .72, 1.15, .17, MOSS if i % 2 else STONE, true, Vector3(rng.randf_range(-.25, .25), rng.randf_range(-.3, .3), rng.randf_range(-.2, .2)), "stele")
		b(w, q.x, -.03, q.z + .95, .95, .3, 1.9, "3e3a30", false, Vector3.ZERO, "mound")
	rubble(w, 5, 8, 4.5, 34, rng)
	rubble(w, -9, 8, 4, 18, rng)
	dead_tree(w, 13, 12, rng, 9)
	dead_tree(w, -15, -7, rng, 8)

# --- Sanatorium : couloir, douze chambres, salle de soins, façade condamnée ----------------------------------------

static func _asylum(w, rng: RandomNumberGenerator) -> void:
	# Bâtiment de 34 x 12 m, porte au milieu de la façade (z = +6), couloir central le long de x.
	const H := 3.6
	b(w, 0, .04, 0, 34, .08, 12, PALE)
	b(w, 0, H + .1, 0, 34.4, .2, 12.4, BOARD)
	var front := [[15.9, 18.1, 0, 2.7]]
	var back := []
	for k in 6:
		var x := 1.7 + k * 5.2 + (1.6 if k >= 3 else 0.0)
		front.append([x, x + 1.3, 1.1, 2.6])
		back.append([x, x + 1.3, 1.1, 2.6])
	wall(w, -17, 6, 17, 6, 0, H, .4, BRICK, front, "masonry")
	wall(w, -17, -6, 17, -6, 0, H, .4, BRICK, back, "masonry")
	for s in [-1, 1]:
		wall(w, s * 17, -6, s * 17, 6, 0, H, .4, BRICK, [], "masonry")
	# Étage condamné et toit : volume plein percé de fausses fenêtres noires.
	b(w, 0, H + 1.9, 0, 34, 3.4, 12, BRICK, false, Vector3.ZERO, "masonry")
	for k in 9:
		for s in [-1, 1]:
			b(w, -14.4 + k * 3.6, H + 2.0, s * 6.03, 1.2, 1.7, .06, VOID)
			b(w, -14.4 + k * 3.6, H + 2.0, s * 6.08, .06, 1.7, .05, PALE)
			if (k + s) % 3 == 0:
				for y in [-.45, .1, .6]:
					b(w, -14.4 + k * 3.6, H + 2.0 + y, s * 6.12, 1.6, .2, .05, OLD, false, Vector3(0, 0, rng.randf_range(-.18, .18)))
	gable(w, 0, H + 3.6, 0, 34, 12, 3.4, BRICK, "384351", false)
	# Façade habillée : chaînes d'angle, bandeau, corniche, encadrements de pierre, barreaux au rez-de-chaussée.
	for s in [-1, 1]:
		b(w, 0, H + .15, s * 6.12, 34.5, .32, .3, DRESSED, false, Vector3.ZERO, "masonry")
		b(w, 0, H + 3.5, s * 6.16, 34.8, .3, .45, DRESSED, false, Vector3.ZERO, "masonry")
		b(w, 0, .28, s * 6.1, 34.4 if s < 0 else .01, .56, .3, DRESSED, false, Vector3.ZERO, "masonry")
		for sx in [-1, 1]:
			for k in 12:
				b(w, sx * 16.9, .3 + k * .58, s * 6.05, .9 if k % 2 else .6, .5, .5, DRESSED, false, Vector3.ZERO, "masonry")
		for k in 9:
			var x := -14.4 + k * 3.6
			b(w, x, H + 2.95, s * 6.1, 1.6, .22, .24, DRESSED, false, Vector3.ZERO, "masonry")
			b(w, x, H + 1.08, s * 6.16, 1.5, .14, .36, DRESSED, false, Vector3.ZERO, "masonry")
		for hole in (front.slice(1) if s > 0 else back):
			var x: float = -17.0 + (hole[0] + hole[1]) * .5
			b(w, x, 2.74, s * 6.1, 1.8, .28, .5, DRESSED, false, Vector3.ZERO, "masonry")
			b(w, x, 1.02, s * 6.16, 1.7, .16, .55, DRESSED, false, Vector3.ZERO, "masonry")
			for i in 4:
				if (i + int(x)) % 5 != 0:
					b(w, x - .48 + i * .32, 1.85, s * 6.12, .04, 1.55, .04, IRON, false, Vector3(0, 0, rng.randf_range(-.03, .03)), "drum")
			b(w, x, 1.85, s * 6.12, 1.3, .05, .05, IRON)
		for x in [-9.0, 9.0]:
			b(w, x + .2, 3.6, s * 6.2, .11, 7.2, .11, IRON, false, Vector3.ZERO, "drum")
	for x in [-11.0, 11.0]:
		b(w, x, H + 7.0, -1, 1.1, 3.4, 1.1, BRICK, false, Vector3.ZERO, "masonry")
	# Cloisons des chambres : 6 au nord, 5 et le hall au sud, couloir de 2,4 m.
	var doors := []
	for k in 6:
		doors.append([1.9 + k * 5.7, 3.0 + k * 5.7, 0, 2.3])
	wall(w, -17, -1.2, 17, -1.2, 0, H, .16, PALE, doors)
	var doors2 := [[14.6, 19.4, 0, 2.9]]
	for k in [0, 1, 4, 5]:
		doors2.append([1.9 + k * 5.7, 3.0 + k * 5.7, 0, 2.3])
	wall(w, -17, 1.2, 17, 1.2, 0, H, .16, PALE, doors2)
	for k in range(1, 6):
		wall(w, -17 + k * 5.7, -6, -17 + k * 5.7, -1.2, 0, H, .16, PALE)
	for k in [1, 2, 4, 5]:
		wall(w, -17 + k * 5.7, 1.2, -17 + k * 5.7, 6, 0, H, .16, PALE)
	# Lits de fer, sangles, potences, un fauteuil au milieu du couloir.
	for k in 6:
		var x := -17.0 + k * 5.7 + 4.2
		_bed(w, x, -4.4, rng, k)
		if k not in [2, 3]:
			_bed(w, x, 4.4, rng, k + 7)
	b(w, 6.4, .55, 0, .6, .1, .6, CLOTH, false, Vector3(0, .5, 0))
	b(w, 6.55, .95, .1, .1, .8, .6, CLOTH, false, Vector3(0, .5, .1))
	for s in [-1, 1]:
		b(w, 6.4, .35, s * .36, .7, .7, .04, IRON, false, Vector3(0, .5, 0), "drum" if false else "box")
	# Salle de soins (chambre du fond, côté nord-est) : table, lampe, bassin, traces.
	b(w, 14.2, .85, -3.4, .8, .1, 2.0, PALE, true)
	b(w, 14.2, .42, -3.4, .3, .8, .3, IRON)
	b(w, 14.2, .91, -3.4, .5, .02, 1.5, BLOOD)
	for t in 5:
		b(w, 13.9 + t * .15, 1.0, -2.6, .02, .02, .2, "9aa0a0", false, Vector3(0, rng.randf(), 0))
	b(w, 16.3, .5, -5.0, .8, 1.0, 1.6, PALE, true)
	for k in 14:
		b(w, rng.randf_range(-15, 15), .09, rng.randf_range(-.9, .9), rng.randf_range(.2, .5), .012, rng.randf_range(.2, .5), "d8d0bc", false, Vector3(0, rng.randf() * TAU, 0))
	for k in 5:
		b(w, 8.0 + k * 1.1, .095, rng.randf_range(-.4, .4), 1.2, .012, .35, BLOOD, false, Vector3(0, rng.randf_range(-.2, .2), 0))
	# Perron, grille, statue.
	for k in 3:
		b(w, 0, .1 - k * .0 + .0, 6.8 + k * .45, 4.4 - k * .1, .2 - k * .06, .5, STONE)
	for s in [-1, 1]:
		b(w, s * 2.0, 1.6, 7.0, .4, 3.2, .4, STONE, true, Vector3.ZERO, "masonry")
	b(w, 0, 3.35, 7.1, 5.4, .3, 2.2, DRESSED, false, Vector3.ZERO, "masonry")
	for x in [-1.75, 1.75]:
		b(w, x, 1.7, 7.95, .36, 3.0, .36, DRESSED, true, Vector3.ZERO, "drum")
		b(w, x, 3.12, 7.95, .56, .16, .56, DRESSED, false, Vector3.ZERO, "masonry")
	w.p("prism", Vector3(0, 3.5, 7.1), Vector3(5.6, 1.15, 2.2), "8b8378")
	b(w, 0, 3.36, 8.24, 3.6, .24, .05, "34282b")
	board(w, "SANATORIUM SAINTE-AGATHE", Vector3(0, 3.36, 8.28), 40, "cfc6ae")
	for s in [-1, 1]:
		fence(w, s * 4, 15, s * 19, 15, rng, IRON)
	dead_tree(w, -9, 11, rng, 8)
	dead_tree(w, 12, 12, rng, 7)
	b(w, 7.5, .5, 11, 1.4, 1.0, 1.4, STONE, true, Vector3.ZERO, "masonry")
	b(w, 7.5, 1.9, 11, .5, 1.8, .4, PALE)
	rubble(w, -13, 8, 3, 14, rng, BRICK)

static func _bed(w, x: float, z: float, rng: RandomNumberGenerator, k: int) -> void:
	var yaw := rng.randf_range(-.25, .25)
	item(w, "lit_fer", Vector3(x, 0.06, z), yaw)
	if k % 4 != 3:
		b(w, x, .56, z + .05, .82, .13, 1.75, "a9a89c" if k % 3 else CLOTH, false, Vector3(0, yaw, rng.randf_range(-.03, .03)))
	if k % 3 == 1:
		b(w, x, .71, z + .3, .6, .02, .8, BLOOD, false, Vector3(0, yaw + .3, 0))
	if k % 4 == 2:
		for y in [-.3, .35]:
			b(w, x, .72, z + y, 1.05, .03, .1, "3a2a20", false, Vector3(0, yaw, 0))

# --- Ferme des Aubrac : maison brûlée, grange, champ aux épouvantails ----------------------------------------------

static func _farm(w, rng: RandomNumberGenerator) -> void:
	# Maison calcinée : murs noircis, toit effondré, cheminée debout.
	b(w, -11, .03, -8, 9, .06, 7, "141214")
	wall(w, -15.5, -11.5, -6.5, -11.5, 0, 2.6, .4, "57534e", [[2, 3.2, 1, 2.2]], "masonry")
	wall(w, -15.5, -4.5, -6.5, -4.5, 0, 3.0, .4, "57534e", [[1.5, 2.7, 1, 2.2], [4.0, 5.3, 0, 2.3]], "masonry")
	wall(w, -15.5, -11.5, -15.5, -4.5, 0, 3.4, .4, "57534e", [], "masonry")
	wall(w, -6.5, -11.5, -6.5, -8.0, 0, 1.6, .4, "57534e", [], "masonry")
	b(w, -11, 3.4, -11.2, 1.4, 6.8, .9, BRICK, true, Vector3.ZERO, "masonry")
	for k in 9:
		b(w, -14.6 + k * .95, 1.6 + rng.randf(), -8 + rng.randf_range(-2, 2), .16, .16, rng.randf_range(3, 6), "141214", false, Vector3(rng.randf_range(-.6, .6), rng.randf_range(-.4, .4), 0))
	rubble(w, -10, -8, 3.4, 26, rng, "57534e")
	b(w, -13.8, .45, -9.5, 1.0, .06, 2.0, IRON, false, Vector3(0, .2, .1))
	# Grange ouverte, foin, charrette, crochets.
	wall(w, 5, -13, 5, -3, 0, 4.2, .2, BOARD, [])
	wall(w, 13, -13, 13, -3, 0, 4.2, .2, BOARD, [])
	wall(w, 5, -13, 13, -13, 0, 4.2, .2, BOARD, [])
	wall(w, 5, -3, 13, -3, 0, 4.2, .2, BOARD, [[2.3, 5.7, 0, 3.4]])
	gable(w, 9, 4.2, -8, 8, 10, 3.6, BOARD, "5a4440", true)
	for z in [-11.0, -8.0, -5.0]:
		b(w, 9, 4.1, z, 8, .24, .24, DARK)
	for k in 6:
		b(w, 6.2 + (k % 2) * 1.3, .4 + (k / 2) * .8 * (1 if k < 4 else 0), -11.6 + (k % 3) * .3, 1.25, .78, .9, "b09a58", k < 2, Vector3(0, rng.randf_range(-.2, .2), 0))
	for k in 4:
		b(w, 7.0 + k * 1.3, 3.1, -8, .03, 1.8, .03, IRON)
		b(w, 7.0 + k * 1.3, 2.1, -8, .14, .2, .04, IRON)
	b(w, 9.6, .02, -8, 2.4, .03, 2.0, BLOOD)
	# Champ : sillons, clôture, puits.
	fence(w, -16, 1, 16, 1, rng)
	fence(w, -16, 22, 16, 22, rng)
	fence(w, -16, 1, -16, 22, rng)
	fence(w, 16, 1, 16, 22, rng)
	for r in 9:
		b(w, 0, .06, 3 + r * 2.1, 30, .16, .55, "3e3022", false, Vector3(0, 0, 0))
	for k in 170:
		var x := rng.randf_range(-15, 15)
		var z := 3 + (rng.randi() % 9) * 2.1 + rng.randf_range(-.2, .2)
		var h := rng.randf_range(.5, 1.5)
		b(w, x, h * .5, z, .035, h, .035, "6b5a34", false, Vector3(rng.randf_range(-.3, .3), 0, rng.randf_range(-.3, .3)))
	b(w, 0, .5, -5, 1.7, 1.0, 1.7, STONE, true, Vector3.ZERO, "drum")
	b(w, 0, 1.01, -5, 1.25, .03, 1.25, VOID, false, Vector3.ZERO, "drum")
	for s in [-1, 1]:
		b(w, s * .8, 1.5, -5, .12, 2.0, .12, OLD)
	b(w, 0, 2.5, -5, 1.9, .12, .12, OLD)
	dead_tree(w, -3.5, -14, rng, 9)

# --- Halte : gare, quai, train déraillé, wagons éventrés ------------------------------------------------------------

static func _station(w, rng: RandomNumberGenerator) -> void:
	# Voie ferrée : traverses et rails sur 90 m, le long de z.
	for k in 90:
		b(w, 0, .06, -45 + k, 2.5, .12, .24, "3a2c22", false, Vector3(0, rng.randf_range(-.03, .03), 0))
	for s in [-1, 1]:
		b(w, s * .72, .17, 0, .07, .13, 90, "4a3a34")
	b(w, 0, .02, 0, 4.0, .05, 90, "6b6862")
	# Quai et bâtiment.
	b(w, -5.2, .4, 0, 5.0, .8, 26, DRESSED, true, Vector3.ZERO, "masonry")
	b(w, -5.2, .83, 0, 5.2, .08, 26.2, "7e786c")
	for s in [-1, 1]:
		for k in 3:
			b(w, -5.2, .65 - k * .22, s * (13.3 + k * .4), 3.0, .22, .42, DRESSED, false)
		w.wall(w.frame * Transform3D(Basis(Vector3.RIGHT, s * .56), Vector3(-5.2, .28, s * 13.75)), Vector3(3.0, .2, 1.9))
	wall(w, -12.5, -7, -7.9, -7, 0, 4.6, .3, BRICK, [], "masonry")
	wall(w, -12.5, 7, -7.9, 7, 0, 4.6, .3, BRICK, [], "masonry")
	wall(w, -12.5, -7, -12.5, 7, 0, 4.6, .3, BRICK, [[2, 3.3, 1.2, 3.0], [6.2, 7.8, 0, 2.6], [10.6, 11.9, 1.2, 3.0]], "masonry")
	wall(w, -7.9, -7, -7.9, 7, 0, 4.6, .3, BRICK, [[2, 3.3, 1.8, 3.6], [6.0, 8.0, .84, 3.4], [10.6, 11.9, 1.8, 3.6]], "masonry")
	b(w, -10.2, .4, 0, 4.4, .8, 13.8, BOARD, true)
	for k in 3:
		b(w, -13.0 - k * .35, .65 - k * .22, 0, .36, .22, 2.0, DRESSED)
	w.wall(w.frame * Transform3D(Basis(Vector3.BACK, .56), Vector3(-13.3, .28, 0)), Vector3(1.9, .2, 2.0))
	gable(w, -10.2, 4.6, 0, 5.2, 14.6, 2.6, BRICK, "384351", true)
	for k in 6:
		b(w, -3.4, 2.6, -11 + k * 4.4, .16, 3.6, .16, IRON, true)
	b(w, -5.0, 4.45, 0, 4.4, .12, 25, "3a3436", false, Vector3(0, 0, -.1))
	for k in 3:
		b(w, -6.9, 1.25, -9 + k * 9, .5, .08, 1.9, BOARD, true)
		b(w, -7.1, 1.6, -9 + k * 9, .08, .6, 1.9, BOARD)
	b(w, -3.45, 3.9, 0, .1, .9, .9, "e8e0c8", false, Vector3.ZERO)
	b(w, -3.38, 3.98, .1, .04, .3, .05, "141214", false, Vector3(.6, 0, 0))
	b(w, -3.38, 3.9, -.1, .04, .05, .34, "141214", false, Vector3(.2, 0, 0))
	# L'épave : le même convoi que celui de 23 h 40 (haunts.gd), locomotive sur le flanc, voitures en travers.
	var made: Dictionary = HAUNTS.train_meshes()
	var rusty: StandardMaterial3D = HAUNTS._baked("train", .92)
	rusty.albedo_color = Color(.86, .70, .60)
	var keep: Transform3D = w.frame
	w.frame = keep * Transform3D(Basis(Vector3.BACK, -1.22), Vector3(2.9, .82, 13.4))
	_wreck(w, made["loco"], rusty)
	for k in 3:
		_wreck(w, made["essieu"], rusty, Transform3D(Basis(Vector3.RIGHT, k * .7), Vector3(0, .835, -2.2 - k * 1.35)))
	_wreck(w, made["bielle"], rusty, Transform3D(Basis(Vector3.RIGHT, .12), Vector3(-.94, .62, -2.35)))
	for box in [[Vector3(0, 1.75, -3.3), Vector3(2.5, 1.5, 6.4)], [Vector3(0, 2.6, -5.5), Vector3(2.5, 1.4, 2.2)], [Vector3(0, .7, -3.3), Vector3(1.7, .9, 6.3)], [Vector3(0, 3.0, -.92), Vector3(.5, 1.3, .5)]]:
		w.wall(w.frame * Transform3D(Basis(), box[0]), box[1])
	w.frame = keep
	_wagon(w, made["voiture"], rusty, Vector3(1.0, -.12, -4), .22, .06)
	_wagon(w, made["voiture"], rusty, Vector3(3.0, -.15, -16), .75, -.13)
	_wagon(w, made["voiture"], rusty, Vector3(0, 0, -30), 0.0, 0.0)
	# Bagages éventrés autour des voitures : personne n'est venu les reprendre.
	for k in 18:
		var at := Vector3(rng.randf_range(1.8, 8.5), .02, rng.randf_range(-13, 5))
		var kind: String = ["valise_a", "valise_b", "malle", "valise_b", "panier", "valise_a"][k % 6]
		var flat := Basis(Vector3.UP, rng.randf() * TAU)
		if kind.begins_with("valise") and k % 3:
			flat = flat * Basis(Vector3.RIGHT, PI * .5)      # couchée sur le côté
			at.y = .14
		PROPS.place(w, kind, w.frame * Transform3D(flat, at))
	rubble(w, 5, 8, 6, 30, rng, "141214")

static func _wreck(w, mesh: Mesh, mat: Material, at := Transform3D.IDENTITY) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.transform = w.frame * at
	m.visibility_range_end = 150.0
	w.add_child(m)

static func _wagon(w, mesh: Mesh, mat: Material, c: Vector3, yaw: float, roll: float) -> void:
	## Voiture de voyageurs : les portes ont sauté, on la traverse de bout en bout.
	var keep: Transform3D = w.frame
	w.frame = keep * Transform3D(Basis.from_euler(Vector3(0, yaw, roll)), c)
	_wreck(w, mesh, mat)
	var solid := func(at: Vector3, size: Vector3) -> void: w.wall(w.frame * Transform3D(Basis(), at), size)
	solid.call(Vector3(0, .98, 0), Vector3(2.5, .24, 9.7))
	solid.call(Vector3(0, 3.2, 0), Vector3(2.8, .4, 9.9))
	for s in [-1, 1]:
		solid.call(Vector3(s * 1.26, 1.45, 0), Vector3(.1, .8, 8.5))      # bas de caisse ; les baies restent ouvertes au regard
		solid.call(Vector3(s * 1.26, 2.4, 0), Vector3(.1, 1.2, 8.5))
		solid.call(Vector3(s * .89, 2.0, -4.25), Vector3(.74, 2.0, .1))
		solid.call(Vector3(s * .89, 2.0, 4.25), Vector3(.74, 2.0, .1))
		# Marches de bois et rampe invisible, à chaque bout.
		for k in 2:
			b(w, 0, .72 - k * .34, s * (5.05 + k * .34), 1.0, .07, .34, BOARD)
		w.wall(w.frame * Transform3D(Basis(Vector3.RIGHT, s * .57), Vector3(0, .46, s * 5.754)), Vector3(1.4, .12, 2.2))      # le haut affleure le plancher : 5 cm plus bas, on bute
	w.frame = keep

# --- Foire Barnave : manège (bâti par haunts.gd), chapiteau, roue, baraques -----------------------------------------

static func _fair(w, rng: RandomNumberGenerator) -> void:
	# Chapiteau : mâts, toile rapiécée rouge et blanche, gradins, piste.
	const R := 8.0
	for k in 16:
		var a := TAU * k / 16.0
		var col := "7a0c10" if k % 2 else "d8d0bc"
		if k not in [3, 4, 9]:
			b(w, -9 + cos(a) * R, 1.6, -6 + sin(a) * R, .06, 3.2, 3.2, col, true, Vector3(0, -a, rng.randf_range(-.05, .05)))
		var m := Vector3(-9 + cos(a) * R * .5, 5.1, -6 + sin(a) * R * .5)
		if k != 6 and k != 7:
			w.p("box", m, Vector3(sqrt(R * R + 14.0) + .2, .05, 2.2), col, Vector3(0, -a, -.44))
		b(w, -9 + cos(a) * R, 1.6, -6 + sin(a) * R, .12, 3.3, .12, OLD)
	b(w, -9, 3.6, -6, .3, 7.4, .3, OLD, true)
	b(w, -9, .02, -6, 7.5, .04, 7.5, "6b5a34", false, Vector3.ZERO, "drum")
	for k in 3:
		b(w, -9, .3 + k * .4, -11.2 - k * .5, 7, .1, .5, BOARD, true)
	# Grande roue rouillée, nacelles.
	for s in [-1, 1]:
		b(w, 11 + s * 2.4, 4.6, -9, .28, 10.2, .28, IRON, true, Vector3(0, 0, s * .46))
		for k in 20:
			var a := TAU * k / 20.0
			b(w, 11 + cos(a) * 7.2, 9 + sin(a) * 7.2, -9 + s * .8, .14, 2.35, .14, IRON, false, Vector3(0, 0, a))
	for k in 10:
		var a := TAU * k / 10.0
		b(w, 11 + cos(a) * 3.6, 9 + sin(a) * 3.6, -9, 7.2, .1, .1, IRON, false, Vector3(0, 0, a))
		if k != 7:
			b(w, 11 + cos(a) * 7.2, 9 + sin(a) * 7.2 - .9, -9, 1.0, .9, 1.3, ["5a2a24", "3a4a48", "6a5a30"][k % 3], false, Vector3(0, 0, rng.randf_range(-.25, .25)))
	b(w, 11, 9, -9, .9, 2.2, .9, IRON, false, Vector3(PI * .5, 0, 0), "drum")
	# Baraques : tir, cartomancienne, galerie des glaces.
	var stalls := [[-14.0, 9.0, .3], [-6.0, 13.0, .1], [13.0, 6.0, -1.2], [9.0, 13.5, -.4]]
	for i in stalls.size():
		var keep: Transform3D = w.frame
		w.frame = keep * Transform3D(Basis(Vector3.UP, stalls[i][2] + PI), Vector3(stalls[i][0], 0, stalls[i][1]))
		b(w, 0, .5, 1.1, 3.6, 1.0, .5, BOARD, true)
		wall(w, -1.9, -1.3, 1.9, -1.3, 0, 2.6, .1, BOARD)
		for s in [-1, 1]:
			wall(w, s * 1.9, -1.3, s * 1.9, 1.1, 0, 2.6, .1, BOARD)
		for k in 4:
			w.p("auvent", Vector3(-1.44 + k * .96, 2.55, 1.7), Vector3(.98, .34, 1.8), "7a0c10" if k % 2 else "c8c2b4", Vector3(.35, 0, 0))
		for s in [-1, 1]:
			b(w, s * 1.85, 1.3, 1.25, .12, 2.6, .12, OLD)
		board(w, ["TIR AUX PIPES", "MADAME IRMA", "LES GLACES", "LA FEMME-POISSON"][i], Vector3(0, 3.1, .96), 44, "d8b878")
		for k in 3:
			item(w, [["buste", "masque", "caisse"], ["bougeoir", "vase", "livres"], ["miroir", "lanterne", "caisse"], ["seau", "cruche", "panier"]][i][k], Vector3(-1.2 + k * 1.2, 1.0 if k < 2 else .02, 1.05 if k < 2 else -.5), k * .8, Vector3.ONE, false)
		b(w, 0, 3.1, .9, 3.4, .6, .08, "3a2a20")
		for k in 5:
			b(w, -1.3 + k * .65, 1.2, 1.1, .2, .34, .2, ["8a3a2a", "6a5a30", "4a5a6a"][(k + i) % 3], false, Vector3(0, rng.randf(), 0), "barrel")
		w.frame = keep
	# Arche d'entrée.
	for s in [-1, 1]:
		b(w, s * 3.2, 2.4, 18, .4, 4.8, .4, BOARD, true)
	# Panneau chantourné : planches peintes, cadre, lettres passées.
	for k in 6:
		b(w, 0, 4.45 + k * .19, 18, 7.4 - absf(k - 2.0) * .3, .185, .12, ["5a2a24", "5e2c25", "54261f"][k % 3], false, Vector3(0, 0, .05))
	for y in [4.32, 5.58]:
		b(w, 0, y, 18.02, 7.6 if y < 5 else 6.5, .12, .2, "3a2a20", false, Vector3(0, 0, .05))
	board(w, "FOIRE BARNAVE", Vector3(0, 4.94, 18.09), 120, "d8b878", .05)
	board(w, "FOIRE BARNAVE", Vector3(0, 4.94, 17.91), 120, "d8b878", -.05, PI)
	for k in 12:
		w.p("light", Vector3(-3.3 + k * .6, 4.2 + .05 * (k % 2), 18.14), Vector3(.1, .12, .1), "c86a3a")
	fence(w, 4, 18, 17, 16, rng)
	fence(w, -4, 18, -17, 16, rng)

# --- Mine : chevalement, galerie, wagonnets, baraque ----------------------------------------------------------------

static func _mine(w, rng: RandomNumberGenerator) -> void:
	# Colline de déblais percée d'une galerie de 22 m qu'on peut suivre jusqu'à la salle du fond (z négatif).
	for s in [-1, 1]:
		w.wall(w.frame * Transform3D(Basis.IDENTITY, Vector3(s * 6.0, 3.4, -12)), Vector3(8.4, 7.4, 22))
		b(w, s * 8.0, -.3, -11, 11.6, 8.2, 22, "57534e", false, Vector3(0, s * .4, 0), "mound")
		b(w, s * 5.2, -.3, -4.2, 5.6, 4.4, 6.0, "57534e", false, Vector3(0, s * 1.7, 0), "mound")
		b(w, s * 13.4, -.3, -27, 13, 8.0, 20, "4d5a48", false, Vector3(0, s * 2.2, 0), "mound")
		wall(w, s * 1.95, -1.4, s * 3.6, -1.4, 0, 3.6, .7, "57534e", [], "masonry")
		wall(w, s * 1.7, -23, s * 1.7, -1, 0, 2.7, .3, "4a4440")
	b(w, 0, 3.0, -12, 4.2, .5, 22, "57534e")
	b(w, 0, 3.0, -1.4, 7.2, .8, .8, DARK)
	b(w, 0, 2.9, -13, 13, 6.2, 25, "4d5a48", false, Vector3.ZERO, "mound")
	b(w, 0, .02, -13, 3.4, .04, 24, "2e2824")
	for k in 9:
		var z := -1.4 - k * 2.6
		for s in [-1, 1]:
			b(w, s * 1.45, 1.25, z, .24, 2.5, .24, DARK, false, Vector3(0, 0, s * rng.randf_range(0, .09)))
		b(w, 0, 2.5, z, 3.3, .26, .28, DARK, false, Vector3(0, 0, rng.randf_range(-.05, .05)))
	wall(w, -5, -33, 5, -33, 0, 4, .4, "4a4440")
	for s in [-1, 1]:
		wall(w, s * 5, -33, s * 5, -23, 0, 4, .4, "4a4440")
		wall(w, s * 5, -23, s * 1.7, -23, 0, 4, .4, "4a4440")
	b(w, 0, 4.2, -28, 11, .5, 11, "4a4440")
	b(w, 0, .02, -28, 10, .04, 10, "2e2824")
	b(w, 0, 4.2, -28, 19, 6.0, 18, "4d5a48", false, Vector3(0, 1.1, 0), "mound")
	# La salle du fond : le filon rouge, l'autel de pioches.
	# Une veine de minerai qui serpente sur trois parois : roche rouge prise dans le mur, hérissée de cristaux.
	for k in 46:
		var u := k / 45.0 * 26.0 - 13.0      # chemin déroulé : paroi ouest, fond, paroi est
		var spot := Vector3(-4.9, 0, -28 - (u + 13.0) + 5.0 - 1.0) if u < -4.9 else (Vector3(u, 0, -32.9) if u < 4.9 else Vector3(4.9, 0, -32.0 + (u - 4.9)))
		var inward := Vector3.RIGHT if u < -4.9 else (Vector3.BACK if u < 4.9 else Vector3.LEFT)
		spot.y = 1.9 + 1.0 * sin(u * .62) + .35 * sin(u * 1.9)
		spot.z = clampf(spot.z, -32.9, -23.4)
		var fat := .45 + .3 * absf(sin(u * 1.3))
		w.p("rock", spot, Vector3(fat * 1.3, fat, fat * 1.1), VEIN, Vector3(rng.randf() * 3.0, rng.randf() * 3.0, rng.randf() * 3.0))
		if k % 2 == 0:
			for c in 3:
				var dir := (inward + Vector3(rng.randf_range(-.7, .7), rng.randf_range(-.6, .8), rng.randf_range(-.7, .7))).normalized()
				var long := rng.randf_range(.22, .55)
				var turn := Basis(Quaternion(Vector3.UP, dir))
				w.p("cone", spot + inward * .12 + dir * long * .5, Vector3(.13, long, .13), VEIN, turn.get_euler())
	b(w, 0, .5, -31, 1.8, 1.0, 1.0, "57534e", true)
	b(w, 0, 1.02, -31, 1.2, .03, .7, BLOOD)
	for k in 7:
		b(w, -1.2 + k * .4, 1.5, -31.6, .06, 1.6, .06, OLD, false, Vector3(.2, 0, rng.randf_range(-.4, .4)))
		b(w, -1.2 + k * .4, 2.2, -31.5, .6, .07, .07, IRON, false, Vector3(.2, 0, rng.randf_range(-.4, .4)))
	w.p("light", Vector3(-1.45, 1.9, -8), Vector3(.14, .22, .14), "c86a3a")
	w.p("light", Vector3(1.45, 1.9, -18), Vector3(.14, .22, .14), "c86a3a")
	# Rails et wagonnets.
	for s in [-1, 1]:
		b(w, s * .35, .08, -6, .05, .08, 34, "4a3a34")
	for k in 34:
		b(w, 0, .05, -22.5 + k, 1.1, .05, .16, DARK)
	for z in [-15.0, 5.5]:
		b(w, 0, .7, z, .95, .75, 1.4, "3a3436", true, Vector3(0, .05, 0))
		b(w, 0, 1.06, z, .8, .1, 1.2, "2e2824")
	# Chevalement au-dessus du puits, treuil, baraque.
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			b(w, 9 + sx * 1.8, 5, 8 + sz * 1.8, .3, 10.4, .3, OLD, true, Vector3(sz * -.14, 0, sx * .14))
	for y in [3.0, 6.0]:
		for s in [-1, 1]:
			b(w, 9 + s * (2.0 - y * .14), y, 8, .16, .16, 4.2 - y * .28, OLD)
			b(w, 9, y, 8 + s * (2.0 - y * .14), 4.2 - y * .28, .16, .16, OLD)
	b(w, 9, 10.2, 8, 2.2, .22, 2.2, "3a3436", false, Vector3(0, 0, PI * .5), "drum")
	b(w, 9, 5, 8, .05, 10, .05, IRON)
	b(w, 9, .3, 8, 2.8, .6, 2.8, STONE, true, Vector3.ZERO, "masonry")
	b(w, 9, .61, 8, 2.0, .03, 2.0, VOID)
	wall(w, -13, 5, -8, 5, 0, 2.6, .16, BOARD)
	wall(w, -13, 9, -8, 9, 0, 2.6, .16, BOARD, [[1.9, 3.1, 0, 2.2]])
	wall(w, -13, 5, -13, 9, 0, 2.6, .16, BOARD)
	wall(w, -8, 5, -8, 9, 0, 2.6, .16, BOARD, [[1.4, 2.4, 1.1, 1.9]])
	gable(w, -10.5, 2.6, 7, 5, 4, 1.4, BOARD, "3a3436", false)
	rubble(w, -4, 6, 4, 22, rng, "57534e")
	rubble(w, 4, 11, 4, 18, rng, "57534e")
	dead_tree(w, -14, 14, rng, 7)

# --- Marais des Pendus : eau noire, arbres chargés, passerelles, cabane sur pilotis ----------------------------------

static func _marsh(w, rng: RandomNumberGenerator) -> void:
	b(w, 0, .015, 0, 40, .03, 38, WATER)
	for k in 9:
		var a0 := TAU * k / 9.0 + .3
		b(w, cos(a0) * 13, -.12, sin(a0) * 12, rng.randf_range(2.5, 4.5), .5, rng.randf_range(2, 4), "4d5a48", false, Vector3(0, a0, 0), "mound")
	for k in 13:
		var a := TAU * k / 13.0
		var d := 7.0 + (k % 3) * 4.0
		dead_tree(w, cos(a) * d, sin(a) * d, rng, rng.randf_range(6, 10))
	# Passerelle de planches jusqu'à la cabane.
	for k in 34:
		b(w, sin(k * .5) * .5, .22, 17 - k * .5, 1.5, .07, .4, OLD, false, Vector3(rng.randf_range(-.03, .03), rng.randf_range(-.12, .12), rng.randf_range(-.06, .06)))
		if k % 5 == 0:
			for s in [-1, 1]:
				b(w, sin(k * .5) * .5 + s * .75, .35, 17 - k * .5, .12, .9, .12, DARK)
	b(w, 0, .5, -3, 5.6, .16, 5.6, OLD, true)
	w.wall(w.frame * Transform3D(Basis(Vector3.RIGHT, .45), Vector3(0, .3, .5)), Vector3(1.6, .1, 1.5))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			b(w, sx * 2.5, .3, -3 + sz * 2.5, .24, 1.2, .24, DARK)
	wall(w, -2.5, -5.5, 2.5, -5.5, .55, 3.0, .12, OLD, [[1.9, 3.1, 1.5, 2.3]])
	wall(w, -2.5, -.5, 2.5, -.5, .55, 3.0, .12, OLD, [[1.8, 3.2, .55, 2.6]])
	for s in [-1, 1]:
		wall(w, s * 2.5, -5.5, s * 2.5, -.5, .55, 3.0, .12, OLD)
	gable(w, 0, 3.0, -3, 5.4, 5.6, 1.8, OLD, "5a4440", true)
	b(w, -1.6, 1.0, -4.6, 1.2, .08, .8, BOARD, true)
	for k in 6:
		b(w, -2.1 + k * .2, 1.18, -4.6, .12, .26, .12, ["4a6a3a", "6a1418", "8a7a3a"][k % 3], false, Vector3.ZERO, "barrel")
	for k in 7:
		b(w, -1.8 + k * .6, 2.5, -3.2 + (k % 3) * .5, .02, .7, .02, CLOTH)
		b(w, -1.8 + k * .6, 2.05, -3.2 + (k % 3) * .5, .14, .24, .08, ["d8cbb0", "3a2a20"][k % 2])
	w.p("light", Vector3(1.8, 2.2, -4.4), Vector3(.2, .28, .2), WORLD.LIGHT)
	for k in 70:
		var q := Vector2(rng.randf_range(-17, 17), rng.randf_range(-16, 16))
		var h := rng.randf_range(.6, 1.7)
		b(w, q.x, h * .5, q.y, .03, h, .03, "5a5a3a", false, Vector3(rng.randf_range(-.2, .2), 0, rng.randf_range(-.2, .2)))

# --- Maison du Passeur, au bord de la Vive : bac, embarcadère, maison basse -------------------------------------------

static func _ferry(w, rng: RandomNumberGenerator) -> void:
	b(w, 0, .05, 0, 7.4, .1, 6.0, "3f2f22")
	wall(w, -3.6, -2.9, 3.6, -2.9, 0, 2.7, .3, PLASTER, [[1.2, 2.2, 1.1, 2.0]])
	wall(w, -3.6, 2.9, 3.6, 2.9, 0, 2.7, .3, PLASTER, [[1.0, 2.0, 1.1, 2.0], [4.4, 5.6, 0, 2.3]])
	for s in [-1, 1]:
		wall(w, s * 3.6, -2.9, s * 3.6, 2.9, 0, 2.7, .3, PLASTER)
	gable(w, 0, 2.7, 0, 6.2, 7.6, 2.6, PLASTER, "5a4440", false)
	b(w, -3.0, 2.6, -1.2, .8, 5.4, .9, STONE, true, Vector3.ZERO, "masonry")
	b(w, 2.4, .5, -1.7, 1.8, .12, 1.0, BOARD, true)
	b(w, 2.4, .62, -1.7, 1.7, .14, .9, CLOTH)
	b(w, -.6, .75, -.4, 1.4, .07, .8, BOARD, true)
	for k in 4:
		b(w, -.6 + (k % 2 * 2 - 1) * .6, .37, -.4 + (k / 2 * 2 - 1) * .3, .08, .74, .08, BOARD)
	b(w, -.6, .8, -.35, .3, .02, .22, "e8e0c8", false, Vector3(0, .3, 0))
	# Quatre chaises pour ceux qu'il a sauvés, une cinquième renversée.
	for k in 5:
		var q := Vector3(-1.7 + (k % 3) * 1.1, 0, .5 + (k / 3) * .8)
		var r := Vector3(0, k * .9, 0) if k < 4 else Vector3(1.5, .7, 0)
		b(w, q.x, .45, q.z, .42, .05, .42, OLD, false, r)
		b(w, q.x, .8, q.z + .2, .42, .65, .05, OLD, false, r)
	# Embarcadère et bac.
	for k in 22:
		b(w, 9 + k * .42, .32, 1.5, .38, .07, 1.9, OLD, false, Vector3(rng.randf_range(-.04, .04), rng.randf_range(-.05, .05), 0))
	w.wall(w.frame * Transform3D(Basis.IDENTITY, Vector3(13.4, .2, 1.5)), Vector3(9.2, .3, 1.9))
	for k in 5:
		for s in [-1, 1]:
			b(w, 9.4 + k * 2, .5, 1.5 + s * 1.0, .16, 1.7, .16, DARK)
	b(w, 16.5, .22, 4.4, 5.0, .16, 2.4, BOARD, false, Vector3(.03, .12, .05))
	for s in [-1, 1]:
		b(w, 16.5, .5, 4.4 + s * 1.2, 5.0, .5, .1, BOARD, false, Vector3(.03, .12, .05))
	b(w, 8.2, 1.4, .2, .14, 2.8, .14, OLD, true)
	b(w, 8.2, 2.6, .2, .3, .34, .3, IRON)
	w.p("light", Vector3(8.2, 2.35, .2), Vector3(.18, .26, .18), "8fb0a0")
	fence(w, -8, 6, 4, 6, rng)
	dead_tree(w, -7, -4, rng, 7)
