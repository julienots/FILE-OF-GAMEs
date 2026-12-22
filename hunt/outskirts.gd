extends RefCounted
## Lieux hors du bourg (Claude Inter, demande de Julien du 2026-12-06 : « une plus grande map »).
## Décors ajoutés au monde avant la fusion des maillages (world.gd : `extra`), donc sans coût de dessin
## supplémentaire par objet. Positions dans WORLD.ZONES.
const WORLD = preload("res://world.gd")
const STONE := "6b6862"
const MOSS := "4d5a48"
const WOOD := "4a3a30"
const IRON := "2c2a2e"
const BONE := "d8cbb0"
const CLOTH := "7a6a50"
const BLOOD := "4a0508"
const WATER := "1d3540"

static func build(w) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1887
	w.frame = Transform3D.IDENTITY
	_paths(w, rng)
	_cemetery(w, rng, WORLD.ZONES["Cimetière"][0])
	_spillway(w, rng, WORLD.ZONES["Déversoir"][0])
	_camp(w, rng, WORLD.ZONES["Camp de l'Ordre"][0])
	_mill(w, rng, WORLD.ZONES["Moulin noyé"][0])
	_pit(w, rng, WORLD.ZONES["Fosse du Noyé"][0])
	_drowned(w, rng, WORLD.ZONES["Cendres-le-Bas"][0])
	w.frame = Transform3D.IDENTITY

static func at(w, c: Vector3, x: float, y: float, z: float, sx: float, sy: float, sz: float, col: String, yaw := 0.0, solid := false, tilt := Vector3.ZERO) -> void:
	w.p("box", c + Vector3(x, y, z), Vector3(sx, sy, sz), col, Vector3(tilt.x, yaw, tilt.z), solid)

static func _paths(w, rng: RandomNumberGenerator) -> void:
	## Sentiers de cailloux de l'allée jusqu'à chaque lieu.
	for k in WORLD.ZONES:
		var a: Vector3 = WORLD.ZONES[k][2]
		var b: Vector3 = WORLD.ZONES[k][0]
		var n := int(a.distance_to(b) / 0.9)
		for i in n:
			var t := float(i) / n
			var q := a.lerp(b, t) + Vector3(rng.randf_range(-1.1, 1.1), -0.02, rng.randf_range(-1.1, 1.1))
			w.p("box", q, Vector3(rng.randf_range(.15, .55), .05, .22), "766d62", Vector3(0, rng.randf() * TAU, 0))

static func _dead_tree(w, c: Vector3, rng: RandomNumberGenerator, h := 6.0) -> void:
	at(w, c, 0, h * .5, 0, .35, h, .35, "2e2724", 0, true)
	for j in 5:
		var y := h * (.45 + .1 * j)
		var a := rng.randf() * TAU
		var l := rng.randf_range(1.2, 2.6)
		w.p("box", c + Vector3(cos(a) * l * .45, y, sin(a) * l * .45), Vector3(.12, .12, l), "2e2724", Vector3(rng.randf_range(-.5, .3), -a + PI * .5, 0))

static func _cemetery(w, rng: RandomNumberGenerator, c: Vector3) -> void:
	# Mur bas autour de l'enclos, porte vers le sentier (côté est).
	for side in [-1, 1]:
		at(w, c, 0, .5, side * 8.5, 22, 1.0, .4, STONE, 0, true)
		at(w, c, -11, .5, side * 4.5, .4, 1.0, 8.0, STONE, 0, true)
		at(w, c, 11, .5, side * 5.5, .4, 1.0, 6.0, STONE, 0, true)
		at(w, c, 11, 1.4, side * 2.4, .5, 2.6, .5, STONE, 0, true)
	at(w, c, 11, 2.8, 0, .2, .2, 5.2, IRON)
	# Tombes penchées, croix, une tombe ouverte.
	for row in 4:
		for col in 6:
			var q := Vector3(-8.0 + col * 2.8 + rng.randf_range(-.3, .3), 0, -5.5 + row * 3.4)
			var lean := Vector3(rng.randf_range(-.25, .25), 0, rng.randf_range(-.2, .2))
			if (row + col) % 3 == 0:
				at(w, c + q, 0, .8, 0, .14, 1.6, .14, STONE, 0, false, lean)
				at(w, c + q, 0, 1.2, 0, .8, .14, .14, STONE, 0, false, lean)
			else:
				at(w, c + q, 0, .45, 0, .7, .9 + rng.randf() * .4, .16, MOSS if col % 2 else STONE, rng.randf_range(-.2, .2), true, lean)
			at(w, c + q, 0, .03, .9, .8, .06, 1.6, "3e3a30")
	at(w, c, 4, -.2, 3.2, 1.0, .5, 2.0, "120f0e")
	at(w, c, 5.4, .35, 3.2, 1.0, .7, 1.6, "4a3c2c")
	# Crypte des Verne.
	at(w, c, -6, 1.6, -4.5, 4.5, 3.2, 4.0, "57534e", 0, true)
	at(w, c, -6, 3.5, -4.5, 5.0, .4, 4.5, "3d3a36")
	at(w, c, -6, 1.2, -2.45, 1.3, 2.2, .1, "0d0b0c")
	at(w, c, -6, 4.2, -4.5, .2, 1.2, .2, STONE)
	_dead_tree(w, c + Vector3(7, 0, -6), rng, 7.0)

static func _spillway(w, rng: RandomNumberGenerator, c: Vector3) -> void:
	# Le barrage : long mur de pierre, la vanne de fer au milieu, la roue de manœuvre, le chenal à sec.
	at(w, c, 0, 3, 6, 30, 6, 3.2, STONE, 0, true)
	at(w, c, 0, 6.3, 6, 31, .6, 3.6, "5a5650")
	at(w, c, 0, 3, 4.3, 3.2, 5.6, .5, IRON)
	at(w, c, 0, 7.2, 6, .3, 1.8, .3, IRON)
	for k in 8:
		var a := TAU * k / 8.0
		at(w, c, cos(a) * .8, 8.1 + sin(a) * .8, 6, .15, .15, .9, "6a4a2a", 0, false, Vector3(0, 0, a))
	at(w, c, 0, -.05, -6, 4, .1, 22, "2a2420")
	at(w, c, 0, .02, -6, 2.4, .04, 22, WATER)
	for k in 12:
		at(w, c, rng.randf_range(-12, 12), .25, rng.randf_range(-12, 3), rng.randf_range(.5, 1.4), .5, rng.randf_range(.5, 1.2), STONE, rng.randf() * TAU, true)
	# Panneau et maison du garde-vanne en ruine.
	at(w, c, 9, 1.2, -2, .15, 2.4, .15, WOOD)
	at(w, c, 9, 2.2, -2, 1.4, .7, .08, "8a7a5a")
	at(w, c, -10, 1.5, -4, 4, 3, 3.5, "4c4844", 0, true)
	at(w, c, -10, 3.2, -4, 4.4, .3, 3.9, WOOD, 0, false, Vector3(.2, 0, .1))

static func _camp(w, rng: RandomNumberGenerator, c: Vector3) -> void:
	# Le camp de l'Ordre : tentes, feu, cages, gibet, bannière rouge.
	for k in 3:
		var a := TAU * k / 3.0 + .4
		var q := Vector3(cos(a) * 7, 0, sin(a) * 7)
		for side in [-1, 1]:
			at(w, c + q, side * .9, 1.0, 0, .08, 2.4, 3.2, CLOTH, -a, true, Vector3(0, 0, side * .6))
	for k in 8:
		var a := TAU * k / 8.0
		at(w, c, cos(a) * .9, .15, sin(a) * .9, .35, .3, .35, STONE, a)
	at(w, c, 0, .3, 0, .9, .25, .2, WOOD, .5)
	w.p("light", c + Vector3(0, .55, 0), Vector3(.5, .5, .5), WORLD.LIGHT)
	# Cages avec des os.
	for k in 2:
		var q := Vector3(-4 + k * 2.4, 0, -4.5)
		at(w, c + q, 0, .05, 0, 1.6, .1, 1.6, IRON)
		at(w, c + q, 0, 1.8, 0, 1.6, .1, 1.6, IRON)
		for b in 4:
			at(w, c + q, -.75 + b * .5, .9, -.78, .06, 1.8, .06, IRON, 0, true)
			at(w, c + q, -.75 + b * .5, .9, .78, .06, 1.8, .06, IRON, 0, true)
		at(w, c + q, 0, .2, 0, .5, .15, .25, BONE, rng.randf())
	# Gibet : une silhouette pendue enveloppée.
	at(w, c, 5, 2.5, -3, .25, 5, .25, WOOD, 0, true)
	at(w, c, 4, 4.9, -3, 2.2, .25, .25, WOOD)
	at(w, c, 3.2, 4.2, -3, .04, 1.2, .04, "6b5a3e")
	w.p("shroud", c + Vector3(3.2, 2.75, -3), Vector3(1.75, 1.8, 1.75), "5a5853", Vector3(0, .8, .03))
	# Bannière de l'Ordre.
	at(w, c, -6, 3, 3, .12, 6, .12, WOOD, 0, true)
	at(w, c, -6.6, 4.8, 3, 1.1, 1.8, .05, "7a0c10")
	at(w, c, -6.6, 4.9, 3.03, .12, 1.1, .02, "d8c39a")
	at(w, c, -6.6, 5.1, 3.03, .6, .12, .02, "d8c39a")
	# Charrette.
	at(w, c, 6, .9, 4, 1.6, .2, 3, WOOD, .3, true)
	for side in [-1, 1]:
		w.p("wheel", c + Vector3(6 + side * .85, .6, 4 - side * .26), Vector3(1.2, .09, 1.2), "4a3626", Vector3(0, .3, PI * 0.5))

static func _mill(w, rng: RandomNumberGenerator, c: Vector3) -> void:
	# Moulin à demi noyé : tour, roue brisée, bief d'eau noire.
	at(w, c, 0, 4, 0, 5, 8, 5, "5c5650", 0, true)
	at(w, c, 0, 8.3, 0, 5.6, .5, 5.6, WOOD, 0, false, Vector3(.15, 0, -.1))
	at(w, c, 0, 1.2, 2.55, 1.2, 2.4, .1, "0d0b0c")
	for k in 10:
		var a := TAU * k / 10.0
		if k == 3 or k == 7:
			continue
		at(w, c, 3.1, 3 + sin(a) * 2.6, cos(a) * 2.6, .2, .25, 1.5, WOOD, 0, false, Vector3(a, 0, 0))
	at(w, c, 3.1, 3, 0, .25, .5, .5, IRON)
	at(w, c, 6, .02, 0, 4, .05, 14, WATER)
	_dead_tree(w, c + Vector3(-5, 0, 5), rng, 6.0)

static func _pit(w, rng: RandomNumberGenerator, c: Vector3) -> void:
	# Fosse du Noyé : pierres levées, fosse noire, cage thoracique géante, crânes et chaînes.
	for k in 9:
		var a := TAU * k / 9.0
		at(w, c, cos(a) * 12, 2, sin(a) * 12, 1.4, 4 + rng.randf() * 1.5, 1.0, "3c3a38", -a, true, Vector3(rng.randf_range(-.15, .15), 0, 0))
	at(w, c, 0, -.04, 0, 9, .1, 9, "0a0808", PI * .25)
	for k in 7:
		var z := -4.0 + k * 1.3
		for side in [-1, 1]:
			at(w, c, side * 2.6, 2.4, z, .35, 5.2, .35, BONE, 0, true, Vector3(0, 0, side * -.45))
	at(w, c, 0, 4.6, 0, .6, .6, 10, BONE)
	for k in 30:
		var q := Vector3(rng.randf_range(-6, 6), .12, rng.randf_range(-6, 6))
		at(w, c + q, 0, 0, 0, rng.randf_range(.15, .35), .22, rng.randf_range(.15, .3), BONE if k % 3 else BLOOD, rng.randf() * TAU)
	for k in 4:
		var a := TAU * k / 4.0 + .3
		at(w, c, cos(a) * 6, 2.5, sin(a) * 6, .12, 5, .12, IRON, a, false, Vector3(.6 * cos(a), 0, .6 * sin(a)))

static func _drowned(w, rng: RandomNumberGenerator, c: Vector3) -> void:
	# Cendres-le-Bas, le vieux bourg noyé en 1887 : marais d'eau noire, maisons englouties de travers,
	# clocher qui dépasse, arbres morts.
	at(w, c, 0, .02, 0, 30, .04, 28, WATER)
	for k in 6:
		var a := TAU * k / 6.0 + .3
		var q := Vector3(cos(a) * 10, 0, sin(a) * 9)
		var tilt := Vector3(rng.randf_range(-.18, .18), 0, rng.randf_range(-.18, .18))
		at(w, c + q, 0, 1.0, 0, 5, 2.2, 4, "4a4640", -a, true, tilt)
		at(w, c + q, 0, 2.4, 0, 5.6, .3, 4.6, "2e2a28", -a, false, tilt)
		at(w, c + q, 0, 1.1, 2.05, .9, 1.2, .1, "0d0b0c", -a, false, tilt)
	# Le clocher de l'ancienne église, sans cloche.
	at(w, c, 0, 4, 0, 3, 8, 3, "58534c", 0, true, Vector3(.08, 0, -.05))
	at(w, c, 0, 8.6, 0, 3.4, .3, 3.4, "3d3a36", 0, false, Vector3(.08, 0, -.05))
	for side in [-1, 1]:
		at(w, c, side * 1.3, 9.4, 0, .25, 1.6, .25, WOOD, 0, false, Vector3(.08, 0, -.05))
	at(w, c, 0, 10.4, 0, 3.0, .25, .25, WOOD, 0, false, Vector3(.08, 0, -.05))
	for k in 5:
		_dead_tree(w, c + Vector3(rng.randf_range(-13, 13), 0, rng.randf_range(-12, 12)), rng, rng.randf_range(4, 7))
	for k in 40:
		at(w, c, rng.randf_range(-14, 14), .4, rng.randf_range(-13, 13), .05, .8, .05, "5a5a3a", rng.randf())
