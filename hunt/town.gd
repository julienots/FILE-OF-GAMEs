extends Node3D
## Saint-Gral, la ville de l'évêché (Claude Inter, demande de Julien du 2026-12-07 : « même une ville, une grande map »).
## À l'est du bourg, au bout de la grand-route : rues en damier, maisons de ville à étages, cathédrale, place du
## marché avec fontaine et gibet, rempart et porte. Des citadins y marchent le jour ; la nuit, la plupart rentrent
## et il ne reste que les noctambules et la garde. Ils fuient et crient en voyant la créature ; les gardes tirent.
## Même forme de dictionnaire que les chasseurs (hunt/hunters.gd) : corps, traîne, carte et sauvegarde communs.

const Avatar = preload("res://models.gd")
const GORE = preload("res://hunt/gore.gd")
const R = preload("res://hunt/rigmesh.gd")
const WORLD = preload("res://world.gd")
const C: Vector3 = WORLD.TOWN_CENTER
const HALF: float = WORLD.TOWN_HALF
const H_STREETS := [-30.0, 0.0, 30.0]
const V_STREETS := [148.0, 178.0, 208.0]
const XS := [136.0, 148.0, 163.0, 178.0, 193.0, 208.0, 220.0]
const ZS := [-42.0, -30.0, -15.0, 0.0, 15.0, 30.0, 42.0]
const PLAZA := Rect2(163, -12, 30, 24)
const CATHEDRAL := Rect2(184, 13, 20, 14)
const FIRST_ID := 300
const GUARD_ID := 340
const CITIZENS := ["Adèle Rousseau", "Bastien Leroy", "Camille Faure", "Denis Marchal", "Élise Garnier", "Firmin Dupuis",
	"Gisèle Roche", "Honoré Blanc", "Irène Collet", "Jules Perrin", "Lucie Vidal", "Marius Fontaine", "Noémie Brun",
	"Octave Lemaire", "Pauline Chevalier", "Rémi Gautier", "Suzanne Moreau", "Théodore Robin"]
const GUARDS := ["Sergent Morel", "Garde Leclerc", "Garde Vasseur", "Garde Brun"]
const NIGHT_OWLS := 6
const WALK := 1.3
const RUN := 4.2
const EYE := 1.55
const STEP := 0.2
const SIGHT := 16.0
const GUARD_SIGHT := 24.0
const AIM := 1.2
const DAMAGE := 15.0
const ACTIVE := 135.0
const key := "t"

var village: Node3D
var hunt: Node
var list: Array = []
var nodes: Array = []
var links := {}
var lamps: Array[OmniLight3D] = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _awake := true

# --- Construction (appelée par world.gd avant la fusion des maillages) ---------------------------------------

static func build(w) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	# Réalisme (2026-12-08) : tuiles et maçonnerie ont leur propre matériau (hunt/real.gd).
	for k in ["roof", "masonry"]:
		if not w.primitives.has(k):
			w.primitives[k] = BoxMesh.new()
	_walls(w)
	var xa := [WORLD.TOWN_CENTER.x - HALF + 1.5, 151.0, 181.0, 211.0]
	var xb := [145.0, 175.0, 205.0, WORLD.TOWN_CENTER.x + HALF - 1.5]
	var za := [-HALF + 1.5, -27.0, 3.0, 33.0]
	var zb := [-33.0, -3.0, 27.0, HALF - 1.5]
	for i in 4:
		for j in 4:
			_block(w, rng, Rect2(xa[i], za[j], xb[i] - xa[i], zb[j] - za[j]))
	_plaza(w, rng)
	_cathedral(w)
	_lamps(w)

static func _walls(w) -> void:
	## Rempart de pierre avec des brèches au bout de chaque rue, porte à tours sur la grand-route.
	var lo := C.x - HALF
	var hi := C.x + HALF
	for side in [-1.0, 1.0]:
		var z: float = side * HALF
		var cuts := [lo]
		for x in V_STREETS:
			cuts.append(x - 3.5)
			cuts.append(x + 3.5)
		cuts.append(hi)
		for k in range(0, cuts.size(), 2):
			_wall_run(w, Vector3(cuts[k], 0, z), Vector3(cuts[k + 1], 0, z))
		var xw: float = lo if side < 0 else hi
		var zc := [-HALF]
		for zz in H_STREETS:
			zc.append(zz - 3.5)
			zc.append(zz + 3.5)
		zc.append(HALF)
		for k in range(0, zc.size(), 2):
			_wall_run(w, Vector3(xw, 0, zc[k]), Vector3(xw, 0, zc[k + 1]))
	# Porte de la ville : deux tours, un arc, la bannière rouge de l'évêché.
	for s in [-1.0, 1.0]:
		w.p("masonry", Vector3(lo, 4.5, s * 5.2), Vector3(4.2, 9.0, 4.2), "6e6a62", Vector3.ZERO, true)
		w.p("cone", Vector3(lo, 10.8, s * 5.2), Vector3(4.6, 3.6, 4.6), "3a3434")
		w.p("box", Vector3(lo - 2.15, 5.5, s * 5.2), Vector3(.1, 3.2, 1.2), "7a0c10")
	w.p("masonry", Vector3(lo, 7.6, 0), Vector3(3.6, 2.2, 7.0), "625e57")

static func _wall_run(w, a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	if len < 0.5:
		return
	var mid := (a + b) * 0.5
	var along_x := absf(b.x - a.x) > absf(b.z - a.z)
	var size := Vector3(len, 3.6, 1.2) if along_x else Vector3(1.2, 3.6, len)
	w.p("masonry", mid + Vector3.UP * 1.8, size, "6a665e", Vector3.ZERO, true)
	var crenels := int(len / 2.4)
	for k in crenels:
		var t := (k + 0.5) / crenels
		w.p("masonry", a.lerp(b, t) + Vector3.UP * 3.85, Vector3(.9, .5, 1.25) if along_x else Vector3(1.25, .5, .9), "625e57")

static func _hits(rect: Rect2) -> bool:
	return rect.grow(1.0).intersects(PLAZA) or rect.grow(1.0).intersects(CATHEDRAL)

static func _block(w, rng: RandomNumberGenerator, b: Rect2) -> void:
	## Un pâté de maisons : une rangée sur chaque rue si le pâté est profond, sinon une seule rangée.
	var rows: Array = []
	var depth: float = minf(8.5, b.size.y * 0.5 - 0.5) if b.size.y > 15.0 else b.size.y
	# Une seule rangée (pâtés du bord, contre le rempart) : façade tournée vers la rue, pas vers le mur.
	rows.append([b.position.y, -1.0 if b.size.y > 15.0 else (1.0 if b.position.y < 0.0 else -1.0)])
	if b.size.y > 15.0:
		rows.append([b.end.y - depth, 1.0])
	for row in rows:
		var x: float = b.position.x
		while x < b.end.x - 4.0:
			var wd: float = minf(rng.randf_range(6.0, 9.5), b.end.x - x)
			var floors := rng.randi_range(2, 4)
			var gap := 1.2 if rng.randf() < 0.18 else 0.0
			var lot := Rect2(x, row[0], wd - gap, depth)
			if not _hits(lot):
				_house(w, rng, lot, floors, row[1])
			x += wd

static func _house(w, rng: RandomNumberGenerator, lot: Rect2, floors: int, face: float) -> void:
	## Maison de ville : façade enduite, soubassement, corniche, toit à deux pans, fenêtres (un tiers allumées),
	## porte et vitrine au rez-de-chaussée, cheminée. `face` : -1 façade au nord (-z), 1 au sud (+z).
	var plaster: String = ["b09a82", "9c8f80", "a7836b", "8a8f88", "b5a58a", "7f7468", "9a7a66"][rng.randi() % 7]
	var roof: String = ["3d3132", "463a36", "2f3236", "4c3d33"][rng.randi() % 4]
	var hgt := floors * 3.2
	var c := Vector3(lot.get_center().x, 0, lot.get_center().y)
	var wd := lot.size.x
	var dp := lot.size.y
	w.p("box", c + Vector3.UP * hgt * 0.5, Vector3(wd, hgt, dp), plaster, Vector3.ZERO, true)
	# Décor sans toucher au tirage du plan : maison à colombages ou en pierre, volets, poutres.
	var d := RandomNumberGenerator.new()
	d.seed = int(lot.position.x * 131.0 + lot.position.y * 17.0) + 7
	var timbered := d.randf() < 0.55
	var stone_floor := 3.2 if timbered or d.randf() < 0.5 else 1.0
	w.p("masonry", c + Vector3.UP * stone_floor * 0.5, Vector3(wd + .08, stone_floor, dp + .08), ["6a6258", "5e5850", "726a5e"][d.randi() % 3])
	w.p("box", c + Vector3.UP * (hgt + .1), Vector3(wd + .3, .25, dp + .3), "4a423c")
	for s in [-1.0, 1.0]:
		w.p("roof", c + Vector3(0, hgt + dp * .2, s * dp * .25), Vector3(wd + .5, .2, dp * .6), roof, Vector3(s * -0.62, 0, 0))
	w.p("roof", c + Vector3.UP * (hgt + dp * .14), Vector3(wd - .2, dp * .26, dp * .5), roof)
	if rng.randf() < 0.6:
		w.p("box", c + Vector3(wd * .3, hgt + dp * .38, 0), Vector3(.7, 1.6, .7), "6a5a50")
	var fz := c.z + face * (dp * 0.5 + 0.04)
	var n := maxi(1, int(wd / 2.3))
	if timbered:
		# Colombages : sablières à chaque étage, poteaux entre les fenêtres, écharpes en biais aux angles.
		var beam: String = ["2b1f18", "3a2a1e", "241a14"][d.randi() % 3]
		for f in range(1, floors + 1):
			w.p("box", Vector3(c.x, f * 3.2 - .05, fz + face * .03), Vector3(wd + .04, .22, .1), beam)
		for f in range(1, floors):
			for k in n + 1:
				var px := lot.position.x + k * wd / n
				w.p("box", Vector3(clampf(px, lot.position.x + .1, lot.end.x - .1), f * 3.2 + 1.6, fz + face * .03), Vector3(.2, 3.2, .1), beam)
			for k in [0, n - 1]:
				var x0: float = lot.position.x + k * wd / n
				var cx: float = x0 + wd / n * 0.5
				var lean: float = 0.62 if k == 0 else -0.62
				if n > 1 or k == 0:
					w.p("box", Vector3(cx + (-.42 if k == 0 else .42), f * 3.2 + .5, fz + face * .035), Vector3(.14, 1.1, .08), beam, Vector3(0, 0, lean))
	for f in range(1, floors):
		for k in n:
			var x := lot.position.x + (k + 0.5) * wd / n
			var lit := rng.randf() < 0.32
			w.p("light" if lit else "box", Vector3(x, f * 3.2 + 1.6, fz), Vector3(.95, 1.35, .08), "ffc06a" if lit else "232a31")
			if not lit and d.randf() < 0.55:
				# Volets de bois ouverts de part et d'autre de la fenêtre.
				var sh: String = ["3a4a3a", "4a3226", "3a3e4e", "5a4630"][d.randi() % 4]
				for sx in [-1.0, 1.0]:
					w.p("box", Vector3(x + sx * .74, f * 3.2 + 1.6, fz + face * .05), Vector3(.5, 1.35, .05), sh)
			w.p("box", Vector3(x, f * 3.2 + .86, fz + face * .08), Vector3(1.15, .12, .2), "4a423c")
			if rng.randf() < 0.12:
				w.p("box", Vector3(x, f * 3.2 + .7, fz + face * .45), Vector3(1.6, .1, .8), "3a3230")
	# Rez-de-chaussée : porte et vitrine (parfois une enseigne).
	var dx := lot.position.x + wd * 0.25
	w.p("box", Vector3(dx, 1.25, fz), Vector3(1.2, 2.5, .1), "3a2a22")
	var shop := rng.randf() < 0.5
	w.p("light" if shop else "box", Vector3(lot.position.x + wd * 0.65, 1.5, fz), Vector3(wd * 0.4, 1.6, .08), "f2b860" if shop else "232a31")
	if shop:
		w.p("box", Vector3(lot.position.x + wd * 0.65, 2.75, fz + face * .5), Vector3(wd * .45, .1, 1.0), ["7a0c10", "2f4a3a", "3a3a5a", "6a4a20"][rng.randi() % 4], Vector3(face * 0.25, 0, 0))

static func _plaza(w, rng: RandomNumberGenerator) -> void:
	## Place du marché : pavés clairs, fontaine, gibet avec son pendu, étals, tonneaux, charrette.
	w.p("masonry", Vector3(PLAZA.get_center().x, .02, PLAZA.get_center().y), Vector3(PLAZA.size.x, .03, PLAZA.size.y), "6a655e")
	var f := Vector3(178, 0, 0)
	for i in 12:
		var a := TAU * i / 12.0
		w.p("box", f + Vector3(cos(a) * 2.6, .35, sin(a) * 2.6), Vector3(1.45, .7, .5), "807a70", Vector3(0, -a, 0), true)
	w.p("box", f + Vector3(0, .5, 0), Vector3(4.2, .08, 4.2), "3c6a72")
	w.p("cone", f + Vector3(0, 1.5, 0), Vector3(.6, 3.0, .6), "8a847a")
	w.p("stone", f + Vector3(0, 3.2, 0), Vector3(1.0, .7, 1.0), "8a847a")
	# Gibet : deux montants, une traverse, un pendu qui tourne au vent.
	var g := Vector3(169, 0, -7)
	w.p("box", g + Vector3(-1.4, 2.2, 0), Vector3(.25, 4.4, .25), "3a2a20", Vector3.ZERO, true)
	w.p("box", g + Vector3(1.4, 2.2, 0), Vector3(.25, 4.4, .25), "3a2a20", Vector3.ZERO, true)
	w.p("box", g + Vector3(0, 4.35, 0), Vector3(3.2, .25, .25), "3a2a20")
	w.p("box", g + Vector3(0, 3.95, 0), Vector3(.03, .8, .03), "8a7a5a")
	w.p("box", g + Vector3(0, 2.75, 0), Vector3(.42, 1.0, .26), "2c2a30", Vector3(0, .5, .08))
	w.p("stone", g + Vector3(0, 3.42, 0), Vector3(.26, .3, .26), "8f7a6e")
	w.p("box", g + Vector3(.1, 1.85, 0), Vector3(.14, .9, .14), "2c2a30", Vector3(0, 0, .1))
	w.p("box", g + Vector3(-.1, 1.85, 0), Vector3(.14, .9, .14), "2c2a30", Vector3(0, 0, -.06))
	w.p("box", g + Vector3(0, .6, 0), Vector3(2.2, 1.2, 2.2), "4a3a2c", Vector3.ZERO, true)
	# Étals du marché aux auvents de couleur.
	var stalls := [Vector3(186, 0, -8), Vector3(190, 0, -2), Vector3(188, 0, 6), Vector3(167, 0, 6), Vector3(172, 0, 9)]
	for i in stalls.size():
		var s: Vector3 = stalls[i]
		w.p("box", s + Vector3(0, .5, 0), Vector3(2.4, 1.0, 1.1), "5a4334", Vector3.ZERO, true)
		w.p("box", s + Vector3(0, 2.2, 0), Vector3(2.8, .08, 1.8), ["8a2a20", "c8b070", "2f5a4a", "6a4a7a", "a06a2a"][i], Vector3(.2, 0, 0))
		for k in 4:
			w.p("stone", s + Vector3(-0.8 + k * 0.5, 1.12, 0), Vector3(.28, .22, .28), ["c84a2a", "d8b040", "6a8a3a", "8a3a2a"][(i + k) % 4])
		for k in 2:
			w.p("box", s + Vector3(-1.3 + k * 2.6, 1.1, .5), Vector3(.08, 2.2, .08), "3a2a20")
	for i in 7:
		w.p("stone", Vector3(rng.randf_range(164, 192), .26, rng.randf_range(-11, 11)), Vector3(.62, .6, .5), "8a7556")
	w.p("box", Vector3(184, .7, 9), Vector3(1.8, .5, 3.2), "5a4334", Vector3(0, .3, 0), true)

static func _cathedral(w) -> void:
	## Cathédrale de Saint-Gral : nef, contreforts, rosace allumée, portail, clocher et flèche.
	var r := CATHEDRAL
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	w.p("masonry", c + Vector3(0, 7, 0), Vector3(r.size.x, 14, r.size.y), "7c776c", Vector3.ZERO, true)
	for s in [-1.0, 1.0]:
		w.p("roof", c + Vector3(0, 16.5, s * r.size.y * .25), Vector3(r.size.x + .6, .3, r.size.y * .62), "3a3a40", Vector3(s * -0.7, 0, 0))
	for k in 5:
		var x := r.position.x + 2.0 + k * 4.0
		for s in [-1.0, 1.0]:
			w.p("masonry", Vector3(x, 4.5, c.z + s * (r.size.y * .5 + .6)), Vector3(1.0, 9.0, 1.2), "6e695f")
			w.p("light", Vector3(x + 2.0, 7.5, c.z + s * (r.size.y * .5 + .05)), Vector3(1.0, 4.0, .06), "c86a3a")
	var front := r.position.y - 0.05
	w.p("light", Vector3(c.x, 10.0, front), Vector3(3.2, 3.2, .08), "ff9a50", Vector3(0, 0, PI * .25))
	w.p("light", Vector3(c.x, 10.0, front), Vector3(3.2, 3.2, .08), "ff9a50")
	w.p("box", Vector3(c.x, 2.4, front), Vector3(3.0, 4.8, .2), "2a1e18")
	w.p("box", Vector3(c.x, 5.2, front - .2), Vector3(4.0, .6, .5), "6e695f")
	var t := Vector3(r.position.x + 3.0, 0, r.position.y + 3.0)
	w.p("masonry", t + Vector3(0, 13, 0), Vector3(6, 26, 6), "746f64", Vector3.ZERO, true)
	w.p("light", t + Vector3(0, 21, -3.05), Vector3(1.2, 2.6, .06), "ffb060")
	w.p("cone", t + Vector3(0, 33, 0), Vector3(6.5, 14, 6.5), "2e2c30")
	w.p("box", t + Vector3(0, 41, 0), Vector3(.2, 2.4, .2), "c29358")
	w.p("box", t + Vector3(0, 41.4, 0), Vector3(1.2, .2, .2), "c29358")

static func _lamps(w) -> void:
	## Réverbères le long des rues (lumière peinte ; les vraies lumières sont sur la place, voir _ready).
	for z in H_STREETS:
		var x := C.x - HALF + 6.0
		while x < C.x + HALF - 4.0:
			for s in [-1.0, 1.0]:
				_lamp(w, Vector3(x, 0, z + s * 3.4))
			x += 14.0
	for x in V_STREETS:
		var z := -HALF + 7.0
		while z < HALF - 4.0:
			if absf(z) > 4.0 and absf(absf(z) - 30.0) > 4.0:
				_lamp(w, Vector3(x + 3.4, 0, z))
			z += 14.0

static func _lamp(w, at: Vector3) -> void:
	if PLAZA.grow(0.5).has_point(Vector2(at.x, at.z)):
		return
	w.p("box", at + Vector3.UP * 1.9, Vector3(.12, 3.8, .12), "2a2a2e", Vector3.ZERO, true)
	w.p("box", at + Vector3.UP * 3.75, Vector3(.38, .5, .38), "2a2a2e")
	w.p("light", at + Vector3.UP * 3.75, Vector3(.28, .38, .28), "ffc06a")

# --- Habitants de la ville -------------------------------------------------------------------------------------

func _ready() -> void:
	_rng.seed = 7731
	_graph()
	for i in CITIZENS.size():
		var m = Avatar.new()
		m.variant = 90 + i * 5
		add_child(m)
		list.append(_entry(FIRST_ID + i, CITIZENS[i], m, false))
	for i in GUARDS.size():
		var m = Avatar.new()
		m.variant = 81 + i * 2
		add_child(m)
		_dress_guard(m)
		var light := OmniLight3D.new()
		light.position = Vector3(-0.35, 1.3, -0.3)
		light.light_color = Color("ffc070")
		light.light_energy = 1.3
		light.omni_range = 8.0
		m.add_child(light)
		var flash := OmniLight3D.new()
		flash.position = Vector3(0.3, 1.35, -1.0)
		flash.light_color = Color("fff0c0")
		flash.light_energy = 0.0
		flash.omni_range = 10.0
		m.add_child(flash)
		var e := _entry(GUARD_ID + i, GUARDS[i], m, true)
		e["lantern"] = light
		e["light"] = light
		e["flash"] = flash
		list.append(e)
	for at in [Vector3(170, 4.5, -5), Vector3(186, 4.5, 5), Vector3(178, 6.0, 12)]:
		var l := OmniLight3D.new()
		l.position = at
		l.light_color = Color("ffb868")
		l.light_energy = 1.6
		l.omni_range = 14.0
		add_child(l)
		lamps.append(l)
	reset()

func _entry(id: int, title: String, m: Node3D, guard: bool) -> Dictionary:
	var dummy := Node3D.new()
	m.add_child(dummy)
	return {"id": id, "name": title, "model": m, "lantern": dummy, "light": null, "flash": null, "guard": guard,
		"state": "walk", "pos": C, "yaw": 0.0, "path": [], "node": 0, "prev": -1, "speed": WALK, "wait": 0.0,
		"sus": 0.0, "found": false, "blood": null, "carried": false, "aim": 0.0, "reload": 0.0, "flee": 0.0, "eaten": false}

func _dress_guard(m: Node3D) -> void:
	## Garde de la ville : tricorne, baudrier blanc, mousquet, manteau bleu sombre.
	var st := R.begin()
	R.rod(st, Vector3(0, 1.8, 0), Vector3(0, 1.98, 0), 0.26, 0.2, Color("1a1a24"), 3)
	R.rod(st, Vector3(-0.22, 1.42, -0.12), Vector3(0.2, 0.95, 0.13), 0.04, 0.04, Color("e0dccc"), 4, 0.4)
	R.rod(st, Vector3(0, 1.2, 0), Vector3(0, 0.35, 0), 0.25, 0.34, Color("1e2a40"), 10)
	R.rod(st, Vector3(0.28, 1.25, 0.25), Vector3(0.28, 1.3, -0.85), 0.025, 0.02, Color("1c1c20"), 6)
	R.rod(st, Vector3(0.28, 1.2, 0.45), Vector3(0.28, 1.25, 0.15), 0.06, 0.045, Color("4a3020"), 6, 0.6)
	R.part(m, st)

func _graph() -> void:
	## Carrefours et rues : un nœud par point de la grille situé sur une rue ; liens entre voisins d'une même rue.
	var index := {}
	for x in XS:
		for z in ZS:
			if x in V_STREETS or z in H_STREETS:
				index[Vector2(x, z)] = nodes.size()
				# Le carrefour du centre est occupé par la fontaine : on la contourne.
				nodes.append(Vector3(174.0, 0, 4.5) if x == 178.0 and z == 0.0 else Vector3(x, 0, z))
	for i in nodes.size():
		links[i] = []
	for i in nodes.size():
		var p: Vector3 = nodes[i]
		if p.x == 174.0:
			p = Vector3(178, 0, 0)
		var xi := XS.find(p.x)
		var zi := ZS.find(p.z)
		if p.z in H_STREETS and xi + 1 < XS.size() and index.has(Vector2(XS[xi + 1], p.z)):
			_link(i, index[Vector2(XS[xi + 1], p.z)])
		if p.x in V_STREETS and zi + 1 < ZS.size() and index.has(Vector2(p.x, ZS[zi + 1])):
			_link(i, index[Vector2(p.x, ZS[zi + 1])])

func _link(a: int, b: int) -> void:
	links[a].append(b)
	links[b].append(a)

func nearest(at: Vector3) -> int:
	var best := 0
	var bd := INF
	for i in nodes.size():
		var d: float = (nodes[i] as Vector3).distance_squared_to(at)
		if d < bd:
			bd = d
			best = i
	return best

func reset() -> void:
	for w in list:
		if w["blood"] != null and is_instance_valid(w["blood"]):
			w["blood"].queue_free()
		w["blood"] = null
		w["found"] = false
		w["carried"] = false
		w["eaten"] = false
		w["sus"] = 0.0
		w["aim"] = 0.0
		w["flee"] = 0.0
		w["model"].set_process(true)
		w["model"].bloody(0.0)
		w["state"] = "walk"
		w["path"] = []
		var k: int = (w["id"] * 7) % nodes.size()
		w["node"] = k
		w["prev"] = -1
		_put(w, nodes[k] + Vector3(_rng.randf_range(-1.2, 1.2), 0, _rng.randf_range(-1.2, 1.2)), _rng.randf() * TAU)

func _put(w: Dictionary, pos: Vector3, yaw: float) -> void:
	w["pos"] = pos
	w["yaw"] = yaw
	w["model"].transform = Transform3D(Basis(Vector3.UP, yaw), pos)

func alive() -> int:
	var n := 0
	for w in list:
		if w["state"] != "dead":
			n += 1
	return n

func role(w: Dictionary) -> String:
	return "garde de Saint-Gral" if w["guard"] else "citadin de Saint-Gral"

func _night() -> bool:
	return village != null and village.phase() == "night"

func tick(dt: float) -> void:
	if village == null or village.player == null:
		return
	var here: Vector3 = village.player.global_position
	var near := here.distance_to(C) < ACTIVE
	if near != _awake:
		_awake = near
		for w in list:
			w["model"].visible = near and w["state"] != "home"
			if w["state"] != "dead":
				w["model"].set_process(near)
	var night := _night()
	var dark: bool = village.phase() != "day"
	for l in lamps:
		l.visible = near and dark
	if not near:
		return
	for i in list.size():
		var w: Dictionary = list[i]
		if w["state"] == "dead" or w["carried"]:
			continue
		if w["guard"]:
			w["light"].visible = dark
			w["flash"].light_energy = move_toward(w["flash"].light_energy, 0.0, dt * 30.0)
			w["reload"] = maxf(0.0, w["reload"] - dt)
		elif night and i >= NIGHT_OWLS and w["state"] == "walk":
			w["state"] = "home"
			w["model"].visible = false
			w["model"].set_process(false)
		elif not night and w["state"] == "home":
			w["state"] = "walk"
			w["model"].visible = true
			w["model"].set_process(true)
		if w["state"] == "home":
			continue
		_move(w, dt)
	_t += dt
	while _t >= STEP:
		_t -= STEP
		_perceive(STEP)

func _move(w: Dictionary, dt: float) -> void:
	if w["aim"] > 0.0:
		return
	var path: Array = w["path"]
	if path.is_empty():
		w["wait"] -= dt
		if w["wait"] > 0.0:
			return
		_next(w)
		return
	var target: Vector3 = path[0]
	var d: Vector3 = target - w["pos"]
	d.y = 0.0
	var step: float = w["speed"] * dt
	if d.length() <= step:
		_put(w, Vector3(target.x, 0, target.z), w["yaw"])
		path.pop_front()
	else:
		_put(w, w["pos"] + d / d.length() * step, lerp_angle(w["yaw"], atan2(-d.x, -d.z), 1.0 - exp(-9.0 * dt)))

func _next(w: Dictionary) -> void:
	## Prochain carrefour : au hasard en flânant ; en fuyant, celui qui éloigne le plus de la créature.
	# Déplacé hors de son chemin (repoussé, téléporté par un test) : repartir du carrefour le plus proche.
	if (w["pos"] as Vector3).distance_to(nodes[w["node"]]) > 4.0:
		w["node"] = nearest(w["pos"])
	var here: int = w["node"]
	var opts: Array = links[here]
	if opts.is_empty():
		return
	var pick: int = opts[_rng.randi() % opts.size()]
	if w["state"] == "flee":
		var from: Vector3 = village.player.global_position
		var bd := -1.0
		for o in opts:
			var d: float = (nodes[o] as Vector3).distance_to(from)
			if d > bd:
				bd = d
				pick = o
		w["flee"] -= 1.0
		if w["flee"] <= 0.0:
			w["state"] = "walk"
	elif opts.size() > 1 and pick == w["prev"]:
		pick = opts[(opts.find(pick) + 1) % opts.size()]
	w["prev"] = here
	w["node"] = pick
	var side := Vector3(_rng.randf_range(-1.5, 1.5), 0, _rng.randf_range(-1.5, 1.5))
	w["path"] = [nodes[pick] + side]
	w["speed"] = RUN if w["state"] in ["flee", "hunt"] else WALK * _rng.randf_range(0.85, 1.15)
	if w["state"] == "walk" and _rng.randf() < 0.25:
		w["wait"] = _rng.randf_range(2.0, 6.0)

func alarm(at: Vector3) -> void:
	## Un cri dans la ville : les gardes accourent, les citadins proches fuient.
	if not WORLD.in_town(at, 20.0):
		return
	for w in list:
		if w["state"] in ["dead", "home"]:
			continue
		if w["guard"]:
			w["state"] = "hunt"
			w["path"] = [nodes[nearest(at)], Vector3(at.x, 0, at.z)]
			w["speed"] = RUN
		elif (w["pos"] as Vector3).distance_to(at) < 25.0:
			w["state"] = "flee"
			w["flee"] = 4.0
			w["path"] = []

func _perceive(step: float) -> void:
	var player: Node3D = village.player
	for w in list:
		if w["state"] in ["dead", "home"] or w["carried"]:
			continue
		var head: Vector3 = w["pos"] + Vector3.UP * EYE
		var target: Vector3 = player.global_position + Vector3.UP
		var d := head.distance_to(target)
		var reach := GUARD_SIGHT if w["guard"] else SIGHT
		if _night() and not w["guard"]:
			reach *= 0.6
		var seen := false
		if player.monster and d < reach:
			var face := Vector3(-sin(w["yaw"]), 0, -cos(w["yaw"]))
			var flat := Vector3(target.x - head.x, 0, target.z - head.z).normalized()
			if (d < 2.5 or face.dot(flat) > cos(deg_to_rad(75))) and village.line_of_sight(head, target):
				seen = true
		if not seen:
			w["aim"] = 0.0
			w["sus"] = maxf(0.0, w["sus"] - step * 0.3)
			var o: Dictionary = village.seen_body(w, head, reach * 0.8)
			if not o.is_empty() and not w["guard"] and w["state"] == "walk":
				o["found"] = true
				village.discovered.emit(w["id"], o["id"])
				_scream(w)
			continue
		w["sus"] = minf(1.0, w["sus"] + step * 1.5)
		if w["guard"]:
			w["state"] = "hunt"
			w["path"] = [] if d < 14.0 else [Vector3(target.x, 0, target.z)]
			var to := target - head
			_put(w, w["pos"], lerp_angle(w["yaw"], atan2(-to.x, -to.z), 0.6))
			if w["reload"] <= 0.0:
				w["aim"] += step
				if w["aim"] >= AIM:
					fire(w, d)
		elif w["state"] != "flee":
			_scream(w)

func _scream(w: Dictionary) -> void:
	w["state"] = "flee"
	w["flee"] = 5.0
	w["path"] = []
	w["wait"] = 0.0
	if village.air:
		village.air.effect("scream", w["pos"])
	if hunt:
		hunt.alert = minf(100.0, hunt.alert + 6.0)
		hunt.ui.toast("%s hurle dans les rues de Saint-Gral." % w["name"])
	alarm(w["pos"])

func fire(w: Dictionary, d: float, point_blank := false) -> void:
	w["aim"] = 0.0
	w["reload"] = 2.8
	w["flash"].light_energy = 6.0
	var chance := 1.0 if point_blank else clampf(1.0 - d / GUARD_SIGHT * 0.6, 0.25, 0.9)
	var hit := _rng.randf() < chance
	if hunt:
		hunt.gunshot(w["pos"] + Vector3.UP * 1.4)
		if hit:
			hunt.hurt(DAMAGE * (1.6 if point_blank else 1.0), "%s fait feu sur toi." % w["name"])

func watched() -> float:
	var m := 0.0
	if not _awake:
		return 0.0
	for w in list:
		if w["state"] != "dead":
			m = maxf(m, w["sus"])
	return minf(m, 1.0)

func doing(w: Dictionary) -> String:
	if w["aim"] > 0.0:
		return "te met en joue"
	if w["guard"]:
		return {"walk": "fait sa ronde", "hunt": "te cherche"}.get(w["state"], "")
	return {"walk": "flâne dans la rue" if w["wait"] <= 0.0 else "regarde une vitrine", "flee": "s'enfuit en hurlant"}.get(w["state"], "")

func victim(pos: Vector3) -> Dictionary:
	for w in list:
		if w["state"] in ["dead", "home"]:
			continue
		var p: Vector3 = w["pos"]
		if Vector2(p.x - pos.x, p.z - pos.z).length() < village.reach and absf(p.y - pos.y) < 1.6:
			return w
	return {}

func attack(pos: Vector3) -> Dictionary:
	var w := victim(pos)
	if w.is_empty():
		return {}
	var to: Vector3 = pos - w["pos"]
	var face := Vector3(-sin(w["yaw"]), 0, -cos(w["yaw"]))
	var facing: bool = face.dot(Vector3(to.x, 0, to.z).normalized()) > 0.2
	if facing:
		if w["guard"] and w["reload"] <= 0.0:
			fire(w, 1.0, true)
		elif not w["guard"]:
			_scream(w)
	w["state"] = "dead"
	w["path"] = []
	w["sus"] = 0.0
	w["aim"] = 0.0
	w["yaw"] = atan2(-to.x, -to.z) + PI + _rng.randf_range(-0.5, 0.5)
	w["pos"] = Vector3(w["pos"].x, 0.0, w["pos"].z)
	if w["guard"]:
		w["flash"].light_energy = 0.0
		w["light"].visible = false
	village._lay_dead(w)
	village._bleed(w, true)
	GORE.burst(village, w["pos"] + Vector3.UP * 0.9, w["pos"] - pos)
	village.bloody_steps = 25.0
	if village.air:
		village.air.effect("strike", w["pos"])
	village.killed.emit(w["id"])
	village.changed.emit()
	return {"id": w["id"], "name": w["name"], "screamed": facing}

func serialize() -> Array:
	var out := []
	for w in list:
		var dead: bool = w["state"] == "dead"
		var at: Vector3 = w["pos"] if dead else Vector3.ZERO
		out.append([1 if dead else 0, 1 if w["found"] else 0, snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01), snappedf(w["yaw"], 0.01) if dead else 0.0])
	return out

func restore(data) -> bool:
	if not data is Array or data.size() != list.size():
		return false
	for e in data:
		if not e is Array or e.size() != 6:
			return false
		for x in e:
			if not (x is float or x is int) or not is_finite(float(x)):
				return false
		if absf(e[2]) > WORLD.WIDE_EDGE or e[3] < -3.2 or e[3] > 8.0 or absf(e[4]) > WORLD.WIDE_EDGE:
			return false
	for i in list.size():
		var e: Array = data[i]
		if int(e[0]) == 1:
			var w: Dictionary = list[i]
			w["state"] = "dead"
			w["found"] = int(e[1]) == 1
			w["pos"] = Vector3(e[2], e[3], e[4])
			w["yaw"] = float(e[5])
			if w["guard"]:
				w["light"].visible = false
			village._lay_dead(w)
			village._bleed(w, false)
	return true
