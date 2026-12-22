extends RefCounted
## Lieux hors du bourg (Claude Inter, demande de Julien du 2026-12-06 : « une plus grande map »).
## Décors ajoutés au monde avant la fusion des maillages (world.gd : `extra`), donc sans coût de dessin
## supplémentaire par objet. Positions dans WORLD.ZONES.
const WORLD = preload("res://world.gd")
const FAR = preload("res://hunt/farlands.gd")
const DRESSED := "7e786c"
const DARK := "2e2724"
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
			w.p("rock", q, Vector3(rng.randf_range(.15, .55), .09, .26), "766d62", Vector3(0, rng.randf() * TAU, 0))

static func _dead_tree(w, c: Vector3, rng: RandomNumberGenerator, h := 6.0) -> void:
	FAR.dead_tree(w, c.x, c.z, rng, h)

static func _wall(w, t: Transform3D, size: Vector3) -> void:
	## Obstacle invisible posé dans le repère du lieu.
	w.wall(w.frame * t, size)

static func _put(w, nom: String, at: Vector3, yaw := 0.0, sc := Vector3.ONE, solid := true) -> void:
	FAR.item(w, nom, at, yaw, sc, solid)

static func _fire(w, at: Vector3, wide: float, high: float) -> void:
	## Feu de camp : trois langues de flamme, braises, et une vraie lumière qui ne porte que tout près.
	var hot := ShaderMaterial.new()
	hot.shader = preload("res://kit/fire.gdshader")
	for k in 3:
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		q.center_offset = Vector3(0, .5, 0)
		var mi := MeshInstance3D.new()
		mi.name = "Feu"
		mi.mesh = q
		mi.material_override = hot
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 60.0
		var a := TAU * k / 3.0
		mi.transform = w.frame * Transform3D(Basis.from_scale(Vector3(wide, high * (1.0 - .2 * k), wide)), at + Vector3(cos(a), 0, sin(a)) * wide * .16)
		w.add_child(mi)

static func _bones(w, c: Vector3, rng: RandomNumberGenerator, n: int, r: float) -> void:
	## Os épars : côtes brisées couchées et éclats, jamais des cubes.
	for k in n:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var l := rng.randf_range(.3, .7)
		w.p("cote", c + Vector3(cos(a) * d, .05, sin(a) * d), Vector3(l * .7, l, l), BONE, Vector3(PI * .5, rng.randf() * TAU, rng.randf_range(-.2, .2)))

static func _cemetery(w, rng: RandomNumberGenerator, c: Vector3) -> void:
	# Mur bas de moellons, crête écroulée par endroits, grille forgée entrouverte vers le sentier (côté est).
	w.frame = Transform3D(Basis.IDENTITY, c)
	for side: float in [-1.0, 1.0]:
		w.p("masonry", Vector3(0, .5, side * 8.5), Vector3(22, 1.0, .5), STONE, Vector3.ZERO, true)
		w.p("masonry", Vector3(-11, .5, side * 4.5), Vector3(.5, 1.0, 8.0), STONE, Vector3.ZERO, true)
		w.p("masonry", Vector3(11, .5, side * 5.5), Vector3(.5, 1.0, 6.0), STONE, Vector3.ZERO, true)
		FAR.crumble(w, -11, side * 8.5, 11, side * 8.5, 1.0, .55, STONE, rng, .45)
		FAR.crumble(w, 11, side * 2.8, 11, side * 8.5, 1.0, .55, STONE, rng, .4)
		w.p("masonry", Vector3(11, 1.5, side * 2.45), Vector3(.7, 3.0, .7), DRESSED, Vector3.ZERO, true)
		w.p("masonry", Vector3(11, 3.06, side * 2.45), Vector3(.9, .16, .9), DRESSED)
		w.p("cone", Vector3(11, 3.5, side * 2.45), Vector3(.62, .8, .62), DRESSED)
		_put(w, "grille_gauche" if side < 0 else "grille_droite", Vector3(11 - .62, 0.02, side * 1.85), PI * .5 + side * 1.1, Vector3(1, .82, 1), false)
	# Tombes : stèles penchées sur leur tertre, croix de pierre, une tombe éventrée.
	for row in 4:
		for col in 6:
			var q := Vector3(-8.0 + col * 2.8 + rng.randf_range(-.3, .3), 0, -5.5 + row * 3.4)
			var lean := Vector3(rng.randf_range(-.25, .25), rng.randf_range(-.15, .15), rng.randf_range(-.2, .2))
			if q.distance_to(Vector3(-6, 0, -4.5)) < 3.4 or q.distance_to(Vector3(4, 0, 3.2)) < 1.7:
				continue
			if (row + col) % 3 == 0:
				var up := Basis.from_euler(lean)
				w.p("masonry", q + Vector3(0, .1, 0), Vector3(.8, .26, .5), DRESSED)
				w.p("masonry", q + up * Vector3(0, .85, 0), Vector3(.17, 1.5, .15), STONE, lean)
				w.p("masonry", q + up * Vector3(0, 1.18, 0), Vector3(.78, .17, .15), STONE, lean)
				w.p("wheel", q + up * Vector3(0, 1.18, 0), Vector3(.52, .09, .52), "736762", Vector3(PI * .5 + lean.x, lean.y, lean.z))
			else:
				var tall := .95 + rng.randf() * .4
				w.p("stele", q + Vector3(0, tall * .5 - .12, 0), Vector3(.72, tall, .17), MOSS if col % 2 else STONE, lean, true)
			w.p("mound", q + Vector3(0, -.03, .95), Vector3(.95, .3 + rng.randf() * .12, 1.9), "3e3a30")
			if rng.randf() < .3:
				_put(w, ["bougeoir", "vase", "lanterne"][rng.randi() % 3], q + Vector3(.3, .02, .32), rng.randf() * TAU, Vector3.ONE, false)
	# La tombe ouverte : trou noir, terre rejetée, cercueil crevé de l'intérieur, la pelle encore plantée.
	at(w, Vector3.ZERO, 4, .025, 3.2, 1.05, .03, 2.05, "0a0808")
	for k in 9:
		var a := TAU * k / 9.0
		w.p("rock", Vector3(4 + cos(a) * .75, .02, 3.2 + sin(a) * 1.25), Vector3(.5, .26, .45), "4a3c2c", Vector3(0, a, 0))
	w.p("mound", Vector3(5.6, -.05, 3.2), Vector3(1.7, .95, 2.3), "3a3020", Vector3.ZERO)
	_put(w, "caisse_longue", Vector3(3.1, .02, 4.9), 1.9, Vector3(1.1, .9, 1.2))
	_put(w, "pelle", Vector3(5.3, .55, 2.5), .7, Vector3.ONE, false)
	# Crypte des Verne : pierre taillée, fronton, piliers d'angle, porte ferrée sous l'ogive, deux gardiens.
	w.p("masonry", Vector3(-6, 1.6, -4.5), Vector3(4.5, 3.2, 4.0), "736762", Vector3.ZERO, true)
	FAR.gable(w, -6, 3.2, -4.5, 4.7, 4.2, 1.5, "8b8378", "383942")
	w.p("masonry", Vector3(-6, 3.2, -4.5), Vector3(4.9, .22, 4.4), DRESSED)
	for sx: float in [-1.0, 1.0]:
		w.p("masonry", Vector3(-6 + sx * 2.1, 1.6, -2.42), Vector3(.5, 3.2, .4), DRESSED)
		w.p("masonry", Vector3(-6 + sx * 1.55, .3, -1.9), Vector3(.7, .6, .7), DRESSED, Vector3.ZERO, true)
		_put(w, "statue_gothique", Vector3(-6 + sx * 1.55, .6, -1.9), 0.0, Vector3.ONE * .62, false)
	w.p("ogive", Vector3(-6, 1.35, -2.5), Vector3(1.5, 2.7, .12), "0a0808")
	w.p("arche", Vector3(-6, 1.42, -2.42), Vector3(1.95, 2.9, .3), DRESSED)
	_put(w, "porte_chateau", Vector3(-6, .02, -2.44), .0, Vector3(.62, .72, 1), false)
	w.p("masonry", Vector3(-6, .07, -2.0), Vector3(1.9, .14, .8), DRESSED)
	at(w, Vector3.ZERO, -6, 5.2, -2.5, .12, 1.0, .12, IRON)
	at(w, Vector3.ZERO, -6, 5.35, -2.5, .6, .12, .12, IRON)
	_dead_tree(w, Vector3(7, 0, -6), rng, 7.0)
	FAR.rubble(w, 9, 6, 2.0, 7, rng)
	w.frame = Transform3D.IDENTITY

static func _spillway(w, rng: RandomNumberGenerator, c: Vector3) -> void:
	# Le barrage : long mur à contreforts, vanne de fer rivetée au milieu, volant de manœuvre, filet d'eau noire.
	w.frame = Transform3D(Basis.IDENTITY, c)
	w.p("masonry", Vector3(0, 3, 6), Vector3(30, 6, 3.2), "736762", Vector3.ZERO, true)
	w.p("masonry", Vector3(0, 6.2, 6), Vector3(31, .4, 3.7), DRESSED)
	for side: float in [-1.0, 1.0]:
		w.p("masonry", Vector3(0, 6.75, 6 + side * 1.65), Vector3(31, .8, .35), STONE, Vector3.ZERO, true)
		for k in 4:
			var x := side * (3.2 + k * 3.6)
			w.p("masonry", Vector3(x, 2.3, 4.0), Vector3(1.0, 4.8, 1.5), DRESSED, Vector3(.16, 0, 0), true)
			w.p("masonry", Vector3(x, 5.6, 4.35), Vector3(1.15, .3, .7), DRESSED)
	# Face au chemin : contreforts, trois bouches de vidange sous leur voûte, échelle de fer, coulures.
	for k in 5:
		var x := -12.0 + k * 6.0
		w.p("masonry", Vector3(x, 2.5, 8.0), Vector3(1.2, 5.2, 1.6), DRESSED, Vector3(-.17, 0, 0), true)
		w.p("masonry", Vector3(x, 5.75, 7.75), Vector3(1.4, .3, .9), DRESSED)
	for k in 3:
		var x := -9.0 + k * 9.0 - (3.0 if k == 1 else 0.0)
		w.p("ogive", Vector3(x, 1.3, 7.56), Vector3(2.2, 2.8, .16), "0a0808")
		w.p("arche", Vector3(x, 1.4, 7.64), Vector3(3.0, 3.4, .4), DRESSED)
		for b in 5:
			w.p("drum", Vector3(x - .8 + b * .4, 1.15, 7.7), Vector3(.07, 2.5, .07), IRON)
		at(w, Vector3.ZERO, x, .04, 8.9, 2.2, .04, 2.6, WATER)
		for j in 7:
			var s := rng.randf_range(.4, 1.0)
			w.p("rock", Vector3(x + rng.randf_range(-1.7, 1.7), .04, 8.2 + rng.randf() * 2.6), Vector3(s, s * .6, s), STONE, Vector3(0, rng.randf() * TAU, 0))
	for side: float in [-1.0, 1.0]:
		w.p("drum", Vector3(3.0 + side * .24, 3.4, 7.85), Vector3(.05, 6.8, .05), IRON)
	for k in 17:
		at(w, Vector3.ZERO, 3.0, .4 + k * .39, 7.85, .48, .035, .035, IRON)
	at(w, Vector3.ZERO, 0, 3, 4.3, 3.2, 5.6, .3, IRON, 0, true)
	for k in 5:
		at(w, Vector3.ZERO, 0, .7 + k * 1.15, 4.1, 3.3, .2, .16, "4a4a50")
	for side: float in [-1.0, 1.0]:
		at(w, Vector3.ZERO, side * 1.5, 3, 4.1, .18, 5.6, .2, "4a4a50")
		at(w, Vector3.ZERO, side * .5, 3, 4.13, .12, 5.6, .12, "4a4a50")
	w.p("drum", Vector3(0, 7.2, 5.4), Vector3(.22, 2.2, .22), IRON)
	w.p("wheel", Vector3(0, 8.0, 4.95), Vector3(1.9, .12, 1.9), "4a4a50", Vector3(PI * .5, 0, .2))
	at(w, Vector3.ZERO, 0, -.05, -6, 4.6, .1, 22, "2a2420")
	at(w, Vector3.ZERO, 0, .04, -6, 3.0, .04, 22, WATER)
	for k in 26:
		var side := 1.0 if k % 2 else -1.0
		var s := rng.randf_range(.5, 1.5)
		w.p("rock", Vector3(side * (1.7 + rng.randf() * .8), .05, 3.0 - k * .82), Vector3(s, s * .75, s * .9), STONE, Vector3(0, rng.randf() * TAU, 0), s > 1.0)
	for k in 12:
		var s := rng.randf_range(.6, 1.7)
		w.p("rock", Vector3(rng.randf_range(4, 13) * (1 if k % 2 else -1), .1, rng.randf_range(-12, 2)), Vector3(s, s * .7, s * .9), STONE, Vector3(0, rng.randf() * TAU, 0), true)
	# Écriteau, puis la maison du garde-vanne : murs crevés, toit tombé d'un côté, sa vie encore dedans.
	at(w, Vector3.ZERO, 9, 1.2, -2, .15, 2.4, .15, WOOD)
	at(w, Vector3.ZERO, 9, 2.1, -1.9, 1.5, .62, .06, "5a4334", 0, false, Vector3(0, 0, .09))
	FAR.wall(w, -12, -5.7, -8, -5.7, 0, 2.7, .4, STONE, [], "masonry")
	FAR.wall(w, -12, -5.7, -12, -2.3, 0, 2.7, .4, STONE, [[1.2, 2.2, 1.0, 2.0]], "masonry")
	FAR.wall(w, -8, -5.7, -8, -2.3, 0, 1.6, .4, STONE, [], "masonry")
	FAR.wall(w, -12, -2.3, -8, -2.3, 0, 1.9, .4, STONE, [[1.4, 2.6, 0.0, 1.9]], "masonry")
	FAR.crumble(w, -12, -5.7, -8, -5.7, 2.7, .42, STONE, rng, 1.0)
	FAR.crumble(w, -8, -5.7, -8, -2.3, 1.6, .42, STONE, rng, .8)
	FAR.crumble(w, -12, -5.7, -12, -2.3, 2.7, .42, STONE, rng, .7)
	for k in 5:
		w.p("box", Vector3(-11.6 + k * .85, 2.1 - k * .12, -4.1), Vector3(.13, .16, 4.2), "3a2c26", Vector3(.42 + rng.randf_range(-.08, .08), rng.randf_range(-.1, .1), .1))
	w.p("roof", Vector3(-10.9, 2.75, -4.6), Vector3(2.4, .14, 2.6), "5a4440", Vector3(.38, 0, .12))
	_put(w, "lit_fer", Vector3(-10.9, .02, -5.0), PI * .5)
	_put(w, "tonneau_brise", Vector3(-8.7, .02, -3.0), .6)
	_put(w, "chaise", Vector3(-9.3, .02, -4.8), 2.4, Vector3.ONE, false)
	FAR.rubble(w, -8.4, -4, 1.6, 9, rng)
	w.frame = Transform3D.IDENTITY

static func _camp(w, rng: RandomNumberGenerator, c: Vector3) -> void:
	# Le camp de l'Ordre : trois tentes de toile, feu qui brûle encore, cages, gibet, bannière rouge.
	w.frame = Transform3D(Basis.IDENTITY, c)
	for k in 3:
		var q: Vector3 = [Vector3(2.0, 0, 7.4), Vector3(-7.6, 0, -.4), Vector3(7.8, 0, .2)][k]   # le chemin arrive par le nord
		var yaw := atan2(-q.x, -q.z)
		var turn := Basis(Vector3.UP, yaw)
		w.p("tente", q, Vector3(3.0, 2.3, 3.6), CLOTH, Vector3(0, yaw, 0))
		for side: float in [-1.0, 1.0]:
			_wall(w, Transform3D(turn * Basis(Vector3.BACK, side * .57), q + turn * Vector3(side * .8, 1.05, 0)), Vector3(.12, 2.5, 3.4))
			w.p("drum", q + turn * Vector3(0, 1.2, side * 1.72), Vector3(.09, 2.5, .09), WOOD)
			for z: float in [-1.6, 0.0, 1.6]:
				w.p("box", q + turn * Vector3(side * 1.82, .35, z), Vector3(.02, .02, .95), "6b5a3e", (turn * Basis(Vector3.UP, side * PI * .5) * Basis(Vector3.RIGHT, .75)).get_euler())
				w.p("cone", q + turn * Vector3(side * 2.15, .1, z), Vector3(.07, .3, .07), DARK)
		_put(w, ["lit_fer", "malle", "caisse_longue"][k], q + turn * Vector3(-.45, .02, -.5), yaw + (0.0 if k == 0 else 1.2), Vector3.ONE * .9, false)
		_put(w, ["caisse", "lanterne", "seau"][k], q + turn * Vector3(.6, .02, .9), yaw + .5, Vector3.ONE, false)
	# Foyer : pierres noircies, bûches en étoile, marmite, tabourets renversés.
	for k in 11:
		var a := TAU * k / 11.0
		w.p("rock", Vector3(cos(a) * .85, .08, sin(a) * .85), Vector3(.42, .34, .36), "3c3a38", Vector3(0, a, 0))
	for k in 5:
		var a := TAU * k / 5.0
		w.p("drum", Vector3(cos(a) * .26, .2, sin(a) * .26), Vector3(.13, .85, .13), "2b1f18", Vector3(.0, -a, 1.15))
	_fire(w, Vector3(0, .12, 0), .9, 1.25)
	_put(w, "marmite", Vector3(1.15, .02, .5), .4, Vector3.ONE, false)
	_put(w, "tabouret", Vector3(-1.7, .02, .9), .3, Vector3.ONE, false)
	_put(w, "tabouret", Vector3(1.2, .02, -1.6), 1.9, Vector3.ONE, false)
	_put(w, "hache", Vector3(-1.4, .02, -1.3), .9, Vector3.ONE, false)
	# Cages de fer rivetées : ce qui reste d'un prisonnier dans chacune.
	for k in 2:
		var q := Vector3(-4 + k * 2.4, 0, -4.5)
		at(w, q, 0, .06, 0, 1.7, .1, 1.7, "3a2c26")
		for y: float in [.14, .95, 1.8]:
			for s: float in [-1.0, 1.0]:
				at(w, q, 0, y, s * .8, 1.66, .07, .05, IRON)
				at(w, q, s * .8, y, 0, .05, .07, 1.66, IRON)
		for b in 7:
			for s: float in [-1.0, 1.0]:
				w.p("drum", q + Vector3(-.78 + b * .26, .95, s * .8), Vector3(.035, 1.75, .035), IRON)
				w.p("drum", q + Vector3(s * .8, .95, -.78 + b * .26), Vector3(.035, 1.75, .035), IRON)
		for b in 4:
			at(w, q, 0, 1.84, -.6 + b * .4, 1.62, .05, .05, IRON)
		_wall(w, Transform3D(Basis.IDENTITY, q + Vector3(0, .95, 0)), Vector3(1.66, 1.9, 1.66))
		_bones(w, q + Vector3(0, .1, 0), rng, 7, .5)
		at(w, q, .1, .125, .1, 1.1, .012, .9, BLOOD, k * 1.3)
	# Gibet : un corps cousu dans sa toile.
	w.p("drum", Vector3(5, 2.5, -3), Vector3(.26, 5, .26), DARK, Vector3.ZERO, true)
	at(w, Vector3.ZERO, 4, 4.9, -3, 2.3, .2, .2, WOOD)
	at(w, Vector3.ZERO, 4.5, 4.4, -3, .12, 1.3, .12, WOOD, 0, false, Vector3(0, 0, .75))
	w.p("drum", Vector3(3.2, 4.25, -3), Vector3(.035, 1.2, .035), "6b5a3e")
	w.p("shroud", Vector3(3.2, 2.75, -3), Vector3(1.75, 1.8, 1.75), "5a5853", Vector3(0, .8, .03))
	at(w, Vector3.ZERO, 3.2, .02, -3, 1.0, .02, .8, BLOOD, .4)
	# Bannière de l'Ordre : drap qui bouge, deux lés, galon clair.
	w.p("drum", Vector3(-6, 3, 3), Vector3(.12, 6, .12), DARK, Vector3.ZERO, true)
	w.p("drum", Vector3(-6.6, 5.75, 3), Vector3(.07, 1.5, .07), DARK, Vector3(0, 0, PI * .5))
	var flag := MeshInstance3D.new()
	flag.name = "Banniere"
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(1.15, 2.1)
	sheet.subdivide_width = 5
	sheet.subdivide_depth = 9
	sheet.orientation = PlaneMesh.FACE_Z
	flag.mesh = sheet
	var red := ShaderMaterial.new()
	red.shader = preload("res://kit/cloth.gdshader")
	red.set_shader_parameter("teinte", Color("6a0c10"))
	red.set_shader_parameter("souffle", .05)
	flag.material_override = red
	flag.visibility_range_end = 90.0
	flag.transform = w.frame * Transform3D(Basis.IDENTITY, Vector3(-6.65, 4.7, 3))
	w.add_child(flag)
	# Charrette et son chargement.
	at(w, Vector3.ZERO, 6, .9, 4, 1.6, .14, 3, "5a4334", .3, true)
	for side: float in [-1.0, 1.0]:
		w.p("wheel", Vector3(6 + side * .85, .6, 4 - side * .26), Vector3(1.2, .09, 1.2), "4a3626", Vector3(0, .3, PI * 0.5))
		w.p("box", Vector3(6, 0, 4) + Basis(Vector3.UP, .3) * Vector3(side * .76, 1.15, 0), Vector3(.06, .4, 3), "4a3626", Vector3(0, .3, 0))
		w.p("drum", Vector3(6, 0, 4) + Basis(Vector3.UP, .3) * Vector3(side * .5, .62, 2.3), Vector3(.08, 2.0, .08), WOOD, Vector3(PI * .5 + .32, .3, 0))
	_put(w, "caisse", Vector3(6.1, .97, 3.4), .5, Vector3.ONE, false)
	_put(w, "tonneau_b", Vector3(5.8, .97, 4.6), 1.2, Vector3.ONE * .8, false)
	w.frame = Transform3D.IDENTITY

static func _mill(w, rng: RandomNumberGenerator, c: Vector3) -> void:
	# Moulin à demi noyé : tour de moellons ronde sous un toit pointu affaissé, roue brisée, bief d'eau noire.
	w.frame = Transform3D(Basis.IDENTITY, c)
	w.p("drum", Vector3(0, 4, 0), Vector3(5.4, 8, 5.4), "5f5852", Vector3.ZERO, true)
	w.p("drum", Vector3(0, .5, 0), Vector3(5.9, 1.0, 5.9), "736762")
	w.p("drum", Vector3(0, 8.0, 0), Vector3(5.9, .3, 5.9), "3a2c26", Vector3(.03, 0, -.03))
	w.p("cone", Vector3(.15, 9.8, 0), Vector3(6.3, 3.6, 6.3), "383942", Vector3(.07, 0, -.06))
	w.p("arche", Vector3(0, 1.35, 2.6), Vector3(1.7, 2.8, .5), DRESSED)
	w.p("ogive", Vector3(0, 1.25, 2.62), Vector3(1.35, 2.5, .2), "0a0808")
	at(w, Vector3.ZERO, .35, .95, 2.95, .9, 1.9, .07, "3a2c26", .5, false, Vector3(-.12, 0, .1))
	for k in 3:
		var a := .9 + k * 1.7
		w.p("ogive", Vector3(sin(a) * 2.68, 4.6 + (k % 2) * 1.2, cos(a) * 2.68), Vector3(.7, 1.2, .1), "0a0808", Vector3(0, a, 0))
	# Roue à aubes : deux cercles, un arbre, des pales dont trois manquent.
	for s: float in [2.75, 3.65]:
		w.p("wheel", Vector3(s, 2.7, 0), Vector3(5.4, .1, 5.4), "3a2c26", Vector3(0, 0, PI * .5))
	w.p("drum", Vector3(3.0, 2.7, 0), Vector3(.35, 2.4, .35), DARK, Vector3(0, 0, PI * .5))
	for k in 14:
		if k in [3, 4, 9]:
			continue
		var a := TAU * k / 14.0
		at(w, Vector3.ZERO, 3.2, 2.7 + sin(a) * 2.45, cos(a) * 2.45, 1.0, .06, .75, WOOD, 0, false, Vector3(-a, 0, 0))
	_wall(w, Transform3D(Basis.IDENTITY, Vector3(3.2, 1.4, 0)), Vector3(1.1, 2.8, 4.6))
	at(w, Vector3.ZERO, 6, .03, 0, 4.4, .05, 14, WATER)
	for k in 22:
		var s := rng.randf_range(.5, 1.3)
		w.p("rock", Vector3(6 + (2.4 if k % 2 else -2.4) + rng.randf_range(-.3, .3), .05, -7 + k * .65), Vector3(s, s * .6, s), STONE, Vector3(0, rng.randf() * TAU, 0), s > 1.0)
	_put(w, "ponton_planches", Vector3(5.2, .12, 5.6), .2)
	# Meules descellées, sacs crevés, tonneau.
	w.p("drum", Vector3(-1.6, .75, 3.5), Vector3(1.5, .28, 1.5), DRESSED, Vector3(1.15, .3, 0), true)
	w.p("drum", Vector3(-3.4, .16, 2.6), Vector3(1.5, .3, 1.5), DRESSED, Vector3.ZERO, true)
	_put(w, "tonneau_brise", Vector3(1.9, .02, 3.6), 1.1)
	_put(w, "panier", Vector3(2.4, .02, 2.9), .3, Vector3.ONE, false)
	_dead_tree(w, Vector3(-5, 0, 5), rng, 6.0)
	FAR.rubble(w, -3, -3, 2.0, 8, rng)
	w.frame = Transform3D.IDENTITY

static func _pit(w, rng: RandomNumberGenerator, c: Vector3) -> void:
	# Fosse du Noyé : pierres levées, eau sans fond, cage thoracique géante, ossements et chaînes.
	w.frame = Transform3D(Basis.IDENTITY, c)
	for k in 9:
		var a := TAU * k / 9.0
		var h := 4.4 + rng.randf() * 1.8
		w.p("rock", Vector3(cos(a) * 12, h * .36, sin(a) * 12), Vector3(1.7, h * 1.25, 1.2), "3c3a38", Vector3(rng.randf_range(-.15, .15), -a, rng.randf_range(-.1, .1)), true)
		at(w, Vector3.ZERO, cos(a) * 11.2, .02, sin(a) * 11.2, .8, .02, .8, BLOOD, a)
	w.p("drum", Vector3(0, .02, 0), Vector3(10.4, .05, 10.4), "141214")
	at(w, Vector3.ZERO, 0, .055, 0, 7.0, .04, 7.0, WATER, PI * .25)
	for k in 34:
		var a := TAU * k / 34.0
		var s := rng.randf_range(.5, 1.2)
		w.p("rock", Vector3(cos(a) * 5.1, .04, sin(a) * 5.1), Vector3(s, s * .6, s), "3c3a38", Vector3(0, rng.randf() * TAU, 0))
	# Côtes hautes comme des arbres, sternum rompu, échine à demi enfouie.
	for k in 7:
		var z := -4.0 + k * 1.3
		var tall := 5.6 - absf(k - 3) * .45
		for side: float in [-1.0, 1.0]:
			if k == 5 and side == 1:
				w.p("cote", Vector3(side * 2.0, -.2, z), Vector3(3.6, tall * .45, 4.2), BONE, Vector3(0, 0, -.2))
				continue
			w.p("cote", Vector3(side * 1.5, -.25, z), Vector3(4.6, tall, 5.0), BONE, Vector3(rng.randf_range(-.06, .06), (0.0 if side > 0 else PI) + rng.randf_range(-.08, .08), 0))
			_wall(w, Transform3D(Basis.IDENTITY, Vector3(side * 2.4, 1.4, z)), Vector3(.5, 2.8, .5))
	for k in 13:
		var z := -5.2 + k * .85
		w.p("rock", Vector3(sin(k * .5) * .12, .22, z), Vector3(.85, .75, .6), BONE, Vector3(0, .3 * sin(k * 1.7), 0))
		w.p("cone", Vector3(sin(k * .5) * .12, .75, z), Vector3(.22, .8, .3), BONE, Vector3(-.35, 0, 0))
	_bones(w, Vector3.ZERO, rng, 34, 8.0)
	# Chaînes tendues vers les pierres : maillons alternés.
	for k in 4:
		var a := TAU * k / 4.0 + .35
		var from := Vector3(cos(a) * 11.4, 3.6, sin(a) * 11.4)
		var to := Vector3(cos(a) * 3.0, .15, sin(a) * 3.0)
		var n := 44
		var hang := func(t: float) -> Vector3: return from.lerp(to, t) - Vector3.UP * sin(PI * t) * 1.1
		for i in n:
			var p: Vector3 = hang.call((i + .5) / n)
			var dir: Vector3 = (hang.call((i + 1.0) / n) - hang.call(float(i) / n))
			var turn := Basis.looking_at(dir.normalized(), Vector3.UP) * Basis(Vector3.BACK, (i % 2) * PI * .5)
			w.p("wheel", p, Vector3(.15, .045, dir.length() * 1.35), IRON, turn.get_euler())
	w.frame = Transform3D.IDENTITY

static func _drowned(w, rng: RandomNumberGenerator, c: Vector3) -> void:
	# Cendres-le-Bas, le vieux bourg noyé en 1887 : marais d'eau noire, maisons englouties de travers jusqu'aux
	# fenêtres, clocher qui dépasse, meubles à la dérive, roseaux, arbres morts.
	at(w, c, 0, .03, 0, 30, .04, 28, WATER)
	for k in 6:
		var a := TAU * k / 6.0 + .3
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-.16, .16), 0, rng.randf_range(-.16, .16)))
		w.frame = Transform3D(Basis(Vector3.UP, -a) * tilt, c + Vector3(cos(a) * 10, -.35, sin(a) * 9))
		FAR.wall(w, -2.5, 2, 2.5, 2, 0, 2.2, .3, "8b8378", [[1.9, 2.9, .0, 1.75], [3.6, 4.4, .9, 1.7]])
		FAR.wall(w, -2.5, -2, 2.5, -2, 0, 2.2, .3, "8b8378", [[1.0, 1.9, .9, 1.7]])
		for sx: float in [-1.0, 1.0]:
			FAR.wall(w, sx * 2.5, -2, sx * 2.5, 2, 0, 2.2, .3, "8b8378", [])
			w.p("box", Vector3(sx * 2.5, 1.1, 2), Vector3(.22, 2.3, .22), "3a2c26")
			w.p("box", Vector3(sx * 2.5, 1.1, -2), Vector3(.22, 2.3, .22), "3a2c26")
		at(w, Vector3.ZERO, 0, 2.2, 2.05, 5.2, .2, .14, "3a2c26")
		w.p("prism", Vector3(0, 2.2, 0), Vector3(4.2, 1.7, .2), "8b8378", Vector3(0, PI * .5, 0))
		var slope := atan2(1.7, 2.1)
		w.p("roof", Vector3(0, 3.1, -1.05), Vector3(5.7, .14, 3.0), "5a4440", Vector3(-slope, 0, 0))
		if k % 2 == 0:
			w.p("roof", Vector3(0, 3.1, 1.05), Vector3(5.7, .14, 3.0), "5a4440", Vector3(slope, 0, 0))
		else:
			for i in 7:
				w.p("box", Vector3(-2.5 + i * .83, 3.05, 1.05), Vector3(.12, .14, 2.8), "3a2c26", Vector3(slope, 0, rng.randf_range(-.06, .06)))
			w.p("roof", Vector3(-1.6, 3.1, 1.05), Vector3(1.7, .12, 2.9), "5a4440", Vector3(slope, 0, 0))
		w.p("masonry", Vector3(1.6, 3.5, -.6), Vector3(.7, 2.6, .7), "694c44")
	# Le clocher de l'ancienne église, sans cloche : baies ouvertes, flèche tordue.
	w.frame = Transform3D(Basis.from_euler(Vector3(.08, .2, -.06)), c)
	w.p("masonry", Vector3(0, 3.6, 0), Vector3(3.2, 7.6, 3.2), "5f5852", Vector3.ZERO, true)
	for y: float in [2.4, 5.0, 7.4]:
		w.p("masonry", Vector3(0, y, 0), Vector3(3.5, .22, 3.5), DRESSED)
	for k in 4:
		var turn := Basis(Vector3.UP, PI * .5 * k)
		w.p("ogive", turn * Vector3(0, 3.7, 1.6), Vector3(.8, 1.9, .1), "0a0808", Vector3(0, PI * .5 * k, 0))
		w.p("arche", turn * Vector3(0, 3.75, 1.66), Vector3(1.15, 2.2, .24), DRESSED, Vector3(0, PI * .5 * k, 0))
		w.p("masonry", turn * Vector3(1.35, 8.6, 1.35), Vector3(.5, 2.3, .5), DRESSED)
		w.p("arche", turn * Vector3(0, 8.6, 1.4), Vector3(2.6, 2.3, .35), "736762", Vector3(0, PI * .5 * k, 0))
	w.p("masonry", Vector3(0, 9.8, 0), Vector3(3.5, .25, 3.5), DRESSED)
	w.p("cone", Vector3(.12, 12.0, 0), Vector3(3.7, 4.4, 3.7), "383942", Vector3(0, 0, -.05))
	at(w, Vector3.ZERO, .3, 14.6, 0, .1, 1.2, .1, IRON)
	at(w, Vector3.ZERO, .3, 14.75, 0, .7, .1, .1, IRON, 0, false, Vector3(0, 0, .3))
	w.frame = Transform3D(Basis.IDENTITY, c)
	for k in 8:
		var a := TAU * k / 8.0 + .7
		var n: String = ["chaise", "tonneau_a", "malle", "caisse", "seau", "table_ronde", "tonneau_brise", "rouet"][k]
		var yaw := rng.randf() * TAU
		w.frame = Transform3D(Basis.IDENTITY, c)
		preload("res://kit/props/props.gd").place(w, n, w.frame * Transform3D(Basis.from_euler(Vector3(rng.randf_range(-.6, .6), yaw, rng.randf_range(-.6, .6))), Vector3(cos(a) * 5.5, -.22, sin(a) * 5.0)), false)
	for k in 5:
		_dead_tree(w, Vector3(rng.randf_range(-13, 13), 0, rng.randf_range(-12, 12)), rng, rng.randf_range(4, 7))
	for k in 46:
		var q := Vector3(rng.randf_range(-14, 14), 0, rng.randf_range(-13, 13))
		for i in 4:
			var h := rng.randf_range(.8, 1.7)
			w.p("cone", q + Vector3(rng.randf_range(-.18, .18), h * .5, rng.randf_range(-.18, .18)), Vector3(.035, h, .035), "5a5a3a", Vector3(rng.randf_range(-.16, .16), 0, rng.randf_range(-.16, .16)))
	w.frame = Transform3D.IDENTITY
