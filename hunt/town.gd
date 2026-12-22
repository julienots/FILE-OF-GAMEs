extends Node3D
## Saint-Gral, la ville de l'évêché (Claude Inter, demande de Julien du 2026-12-07 : « même une ville, une grande map »).
## À l'est du bourg, au bout de la grand-route : rues en damier, maisons de ville à étages, cathédrale, place du
## marché avec fontaine et gibet, rempart et porte. Des citadins y marchent le jour ; la nuit, la plupart rentrent
## et il ne reste que les noctambules et la garde. Ils fuient et crient en voyant la créature ; les gardes tirent.
## Même forme de dictionnaire que les chasseurs (hunt/hunters.gd) : corps, traîne, carte et sauvegarde communs.

const PROPS = preload("res://kit/props/props.gd")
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
	# Formes propres à la ville (2026-12-08) : tuiles, maçonnerie, pignons (prisme), tours rondes (tambour).
	for k in ["roof", "masonry"]:
		if not w.primitives.has(k):
			w.primitives[k] = BoxMesh.new()
	if not w.primitives.has("prism"):
		w.primitives["prism"] = _prism()
	if not w.primitives.has("drum"):
		var cyl := CylinderMesh.new()
		cyl.radial_segments = 14
		cyl.rings = 1
		cyl.height = 1.0
		cyl.top_radius = 0.5
		cyl.bottom_radius = 0.5
		w.primitives["drum"] = cyl
		w.primitives["glowdrum"] = cyl.duplicate()
		w.primitives["barrel"] = cyl.duplicate()
	_walls(w)
	_fields(w)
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

static func _prism() -> ArrayMesh:
	## Prisme triangulaire (pignon) : triangle (-0.5,0) (0.5,0) (0,1) dans le plan xy, épaisseur z de -0.5 à 0.5.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-.5, 0, 0)
	var b := Vector3(.5, 0, 0)
	var c := Vector3(0, 1, 0)
	var f := Vector3(0, 0, .5)
	for s in [1.0, -1.0]:
		var o: Vector3 = f * s
		st.set_normal(Vector3(0, 0, s))
		if s > 0:
			for v in [a, c, b]: st.add_vertex(v + o)   # faces horaires vues de dehors
		else:
			for v in [a, b, c]: st.add_vertex(v + o)
	var quads := [[a, c], [c, b], [b, a]]
	for q in quads:
		var p0: Vector3 = q[0]
		var p1: Vector3 = q[1]
		var n := (p1 - p0).cross(Vector3(0, 0, 1)).normalized() * -1.0
		st.set_normal(n)
		for v in [p0 + f, p1 - f, p1 + f, p0 + f, p0 - f, p1 - f]:
			st.add_vertex(v)
	return st.commit()

static func _gable(w, c: Vector3, wd: float, dp: float, hgt: float, rise: float, plaster: String, roof: String, along_z: bool) -> void:
	## Toit à deux pans sur un pignon : `along_z` vrai = faîtage perpendiculaire à la rue (pignon sur rue).
	var half := wd * 0.5 if along_z else dp * 0.5
	var length := dp if along_z else wd
	var yaw := 0.0 if along_z else PI * 0.5
	w.p("prism", c + Vector3.UP * hgt, Vector3(wd if along_z else dp, rise, length), plaster, Vector3(0, yaw, 0))
	var slope := sqrt(half * half + rise * rise)
	var ang := atan2(rise, half)
	for s in [-1.0, 1.0]:
		var off := Vector3(s * half * 0.5, hgt + rise * 0.5 + 0.1, 0) if along_z else Vector3(0, hgt + rise * 0.5 + 0.1, s * half * 0.5)
		var size := Vector3(slope + 0.45, .16, length + 0.5) if along_z else Vector3(length + 0.5, .16, slope + 0.45)
		var rot := Vector3(0, 0, -s * ang) if along_z else Vector3(s * ang, 0, 0)
		w.p("roof", c + off, size, roof, rot)

static func _walls(w) -> void:
	## Rempart de 7,5 m : courtines crénelées, tours rondes aux angles et le long des murs, trois portes
	## (grand-route à l'ouest, rue du milieu au nord et au sud). Plus de brèche au bout des autres rues.
	var lo := C.x - HALF
	var hi := C.x + HALF
	for side in [-1.0, 1.0]:
		var z: float = side * HALF
		_wall_run(w, Vector3(lo, 0, z), Vector3(178.0 - 4.0, 0, z))
		_wall_run(w, Vector3(178.0 + 4.0, 0, z), Vector3(hi, 0, z))
		_gate(w, Vector3(178.0, 0, z), false)
	_wall_run(w, Vector3(lo, 0, -HALF), Vector3(lo, 0, -4.0))
	_wall_run(w, Vector3(lo, 0, 4.0), Vector3(lo, 0, HALF))
	_wall_run(w, Vector3(hi, 0, -HALF), Vector3(hi, 0, HALF))
	_gate(w, Vector3(lo, 0, 0), true)
	for x in [lo, hi]:
		for z in [-HALF, HALF]:
			_tower(w, Vector3(x, 0, z), 3.2, 11.0)
	for t in [-23.0, 23.0]:
		for z in [-HALF, HALF]:
			_tower(w, Vector3(C.x + t, 0, z), 2.6, 9.5)
		_tower(w, Vector3(hi, 0, t), 2.6, 9.5)
		_tower(w, Vector3(lo, 0, t), 2.6, 9.5)

static func _tower(w, at: Vector3, r: float, h: float) -> void:
	w.p("drum", at + Vector3.UP * h * 0.5, Vector3(r * 2.0, h, r * 2.0), "6a655c", Vector3.ZERO, true)
	w.p("drum", at + Vector3.UP * (h + .25), Vector3(r * 2.2, .5, r * 2.2), "5e5950")
	w.p("cone", at + Vector3.UP * (h + 2.6), Vector3(r * 2.4, 4.4, r * 2.4), "3e3536")
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		w.p("box", at + Vector3(cos(a) * r * 1.01, h * 0.6, sin(a) * r * 1.01), Vector3(.25, .9, .25), "141214", Vector3(0, -a, 0))

static func _gate(w, at: Vector3, west: bool) -> void:
	## Porte fortifiée : deux tours rondes, passage voûté sous un corps de garde crénelé, herse levée, bannière.
	var across := Vector3(0, 0, 1) if west else Vector3(1, 0, 0)
	var out := Vector3(-1, 0, 0) if west else Vector3(0, 0, signf(at.z))
	for s in [-1.0, 1.0]:
		_tower(w, at + across * s * 6.2, 3.0, 12.0)
	var span := Vector3(2.4, 4.6, 8.4) if west else Vector3(8.4, 4.6, 2.4)
	w.p("masonry", at + Vector3.UP * 7.2, span, "6a655c", Vector3.ZERO, true)
	for k in 5:
		var q := at + across * (-3.2 + k * 1.6) + Vector3.UP * 9.85
		w.p("masonry", q, Vector3(.9, .7, 2.5) if west else Vector3(2.5, .7, .9), "625e57")
	# Arc brisé au-dessus du passage, herse de fer levée, bannière de l'évêché.
	w.p("prism", at + Vector3.UP * 4.9 + out * 1.25, Vector3(7.0, 1.4, .2), "1c1816", Vector3(0, PI * 0.5 if west else 0.0, 0))
	for k in 7:
		w.p("box", at + across * (-3.0 + k * 1.0) + Vector3.UP * 5.9 + out * 0.9, Vector3(.08, 1.6, .08), "1a1a1c")
	w.p("box", at + Vector3.UP * 7.6 + out * 1.26, Vector3(.08, 3.0, 1.4) if west else Vector3(1.4, 3.0, .08), "7a0c10")

static func _wall_run(w, a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	if len < 0.5:
		return
	var mid := (a + b) * 0.5
	var along_x := absf(b.x - a.x) > absf(b.z - a.z)
	var size := Vector3(len, 7.5, 1.8) if along_x else Vector3(1.8, 7.5, len)
	w.p("masonry", mid + Vector3.UP * 3.75, size, "6a655c", Vector3.ZERO, true)
	w.p("masonry", mid + Vector3.UP * 7.65, Vector3(len, .3, 2.1) if along_x else Vector3(2.1, .3, len), "5e5950")
	var crenels := int(len / 1.6)
	for k in crenels:
		var t := (k + 0.5) / crenels
		w.p("masonry", a.lerp(b, t) + Vector3.UP * 8.2, Vector3(.8, .8, .5) if along_x else Vector3(.5, .8, .8), "625e57")

static func _fields(w) -> void:
	## Abords de la ville : la forêt est défrichée (voir world.wild_clearing), champs labourés (sol, hunt/real.gd),
	## meules de foin, clôtures, un moulin à vent au nord-ouest et un calvaire sur la grand-route.
	var r := RandomNumberGenerator.new()
	r.seed = 3907
	for i in 26:
		var a := r.randf() * TAU
		var d := r.randf_range(54.0, 64.0)
		var q := C + Vector3(cos(a) * d, 0, sin(a) * d)
		if absf(q.z) < 5.0 or absf(q.x - 178.0) < 6.0:
			continue
		w.p("stone", q + Vector3.UP * .6, Vector3(1.8, 1.5, 1.8), "b09858", Vector3(0, a, 0))
	for side in [-1.0, 1.0]:
		var x := C.x - HALF - 4.0
		while x > C.x - HALF - 20.0:
			w.p("box", Vector3(x, .55, side * 4.4), Vector3(.12, 1.1, .12), "4a3a2c")
			w.p("box", Vector3(x + 1.0, .8, side * 4.4), Vector3(2.0, .08, .06), "5a4836")
			x -= 2.0
	var mill := Vector3(C.x - 30.0, 0, -HALF - 14.0)
	w.p("drum", mill + Vector3.UP * 4.5, Vector3(4.2, 9.0, 4.2), "c8bca4", Vector3.ZERO, true)
	w.p("cone", mill + Vector3.UP * 10.4, Vector3(4.8, 3.0, 4.8), "4a3a30")
	for k in 4:
		var ang := PI * 0.5 * k + 0.35
		var tip := Vector3(cos(ang), sin(ang), 0) * 3.6
		w.p("box", mill + Vector3(0, 8.4, -2.4) + tip * 0.5, Vector3(.2, 7.2, .1), "5a4836", Vector3(0, 0, ang - PI * 0.5))
		w.p("box", mill + Vector3(0, 8.4, -2.45) + tip * 0.62, Vector3(1.1, 4.4, .04), "d8d0bc", Vector3(0, 0, ang - PI * 0.5))
	var cross := Vector3(C.x - HALF - 22.0, 0, 6.0)
	w.p("masonry", cross + Vector3.UP * .5, Vector3(1.4, 1.0, 1.4), "6a655c", Vector3.ZERO, true)
	w.p("box", cross + Vector3.UP * 2.6, Vector3(.22, 3.4, .22), "3a2a20")
	w.p("box", cross + Vector3.UP * 3.5, Vector3(1.3, .2, .2), "3a2a20")

static func _hits(rect: Rect2) -> bool:
	return rect.grow(1.0).intersects(PLAZA) or rect.grow(1.0).intersects(CATHEDRAL)

static func _block(w, rng: RandomNumberGenerator, b: Rect2) -> void:
	## Un pâté de maisons mitoyennes : une rangée sur chaque rue si le pâté est profond, sinon une seule rangée.
	var rows: Array = []
	var depth: float = minf(8.5, b.size.y * 0.5 - 0.5) if b.size.y > 15.0 else b.size.y
	# Une seule rangée (pâtés du bord, contre le rempart) : façade tournée vers la rue, pas vers le mur.
	rows.append([b.position.y, -1.0 if b.size.y > 15.0 else (1.0 if b.position.y < 0.0 else -1.0)])
	if b.size.y > 15.0:
		rows.append([b.end.y - depth, 1.0])
	for row in rows:
		var x: float = b.position.x
		while x < b.end.x - 4.0:
			var wd: float = minf(rng.randf_range(5.5, 8.5), b.end.x - x)
			var floors := rng.randi_range(2, 4)
			var gap := 1.4 if rng.randf() < 0.07 else 0.0
			var lot := Rect2(x, row[0], wd - gap, depth)
			if not _hits(lot):
				var ends := 0
				if x - b.position.x < 0.5:
					ends = -1
				elif b.end.x - (x + wd) < 4.5:
					ends = 1
				_house(w, rng, lot, floors, row[1], ends)
			x += wd

static func _house(w, rng: RandomNumberGenerator, lot: Rect2, floors: int, face: float, ends := 0) -> void:
	## Maison de ville médiévale : rez-de-chaussée de pierre, étages en encorbellement (à colombages ou enduits),
	## pignon sur rue ou toit long, fenêtres à meneaux (un tiers allumées), volets, porte, échoppe, enseigne.
	## `face` : -1 façade au nord (-z), 1 au sud (+z). `ends` : -1/1 si la maison fait l'angle d'une rue (côté x).
	var d := RandomNumberGenerator.new()
	d.seed = int(lot.position.x * 131.0 + lot.position.y * 17.0) + 7
	var plaster: String = ["d8c8a8", "cdb894", "e0d4bc", "c9a88a", "b8b0a0", "d4bc9c", "a9b4b0", "d9b9a0"][rng.randi() % 8]
	var roof: String = ["5a3a30", "6a4434", "3e3a3c", "714a38", "4a4040"][rng.randi() % 5]
	var timbered := d.randf() < 0.6
	var gable_front := d.randf() < 0.55
	var jetty := 0.45 if timbered else 0.0
	var hgt := floors * 3.0
	var c := Vector3(lot.get_center().x, 0, lot.get_center().y)
	var wd := lot.size.x
	var dp := lot.size.y
	var stone: String = ["8a8274", "7e776a", "938a7a"][d.randi() % 3]
	# Rez-de-chaussée en pierre, étages en saillie sur la rue.
	w.p("masonry", c + Vector3.UP * 1.55, Vector3(wd, 3.1, dp), stone, Vector3.ZERO, true)
	var up := c + Vector3(0, 0, face * jetty * 0.5)
	if floors > 1:
		w.p("box", up + Vector3.UP * (3.0 + (hgt - 3.0) * 0.5), Vector3(wd, hgt - 3.0, dp + jetty), plaster, Vector3.ZERO, true)
	var rise := (wd if gable_front else dp + jetty) * d.randf_range(0.5, 0.7)
	_gable(w, up, wd, dp + jetty, hgt, rise, plaster, roof, gable_front)
	if d.randf() < 0.7:
		var cx := c.x + (wd * 0.3 if d.randf() < 0.5 else -wd * 0.3)
		w.p("masonry", Vector3(cx, hgt + rise * 0.75, c.z - face * dp * 0.2), Vector3(.7, rise * 0.9 + 1.2, .7), "6a5a50")
	var fz := c.z + face * (dp * 0.5 + 0.04)
	var fu := fz + face * jetty
	var n := maxi(1, int(wd / 2.2))
	var beam: String = ["2b1f18", "3a2a1e", "241a14"][d.randi() % 3]
	if timbered:
		# Colombages : sablières à chaque étage, poteaux entre les fenêtres, écharpes en croix de Saint-André.
		for f in range(1, floors + 1):
			w.p("box", Vector3(c.x, f * 3.0, fu + face * .03), Vector3(wd + .04, .24, .1), beam)
		for f in range(1, floors):
			for k in n + 1:
				var px: float = clampf(lot.position.x + k * wd / n, lot.position.x + .1, lot.end.x - .1)
				w.p("box", Vector3(px, f * 3.0 + 1.5, fu + face * .03), Vector3(.2, 3.0, .1), beam)
			for k in [0, n - 1]:
				var cx: float = lot.position.x + (k + 0.5) * wd / n
				for sx in [-1.0, 1.0]:
					w.p("box", Vector3(cx, f * 3.0 + .45, fu + face * .035), Vector3(.12, 1.2, .08), beam, Vector3(0, 0, sx * 0.75))
		# Corbeaux sous l'encorbellement.
		for k in n + 1:
			var px2: float = clampf(lot.position.x + k * wd / n, lot.position.x + .15, lot.end.x - .15)
			w.p("box", Vector3(px2, 2.85, fz + face * jetty * 0.5), Vector3(.2, .3, jetty), beam)
		if gable_front:
			w.p("box", Vector3(c.x, hgt + rise * 0.42, fu + face * .03), Vector3(wd * 0.6, .2, .1), beam)
			w.p("box", Vector3(c.x, hgt + rise * 0.38, fu + face * .03), Vector3(.2, rise * 0.76, .1), beam)
	for f in range(1, floors):
		for k in n:
			var x := lot.position.x + (k + 0.5) * wd / n
			_window(w, d, Vector3(x, f * 3.0 + 1.55, fu), face, beam)
	if gable_front and rise > 2.2:
		_window(w, d, Vector3(c.x, hgt + rise * 0.3, fu), face, beam, 0.7)
	# Fenêtres sur le flanc des maisons d'angle.
	if ends != 0:
		var sx := lot.end.x + .04 if ends > 0 else lot.position.x - .04
		for f in range(1, floors):
			_window(w, d, Vector3(sx, f * 3.0 + 1.55, up.z), 0.0, beam, 1.0, ends)
	# Rez-de-chaussée : porte sous linteau, marche, échoppe ou fenêtre basse, parfois une enseigne.
	var dx := lot.position.x + wd * 0.25
	d.randi()   # tirage conservé : la suite du décor ne change pas
	PROPS.place(w, "porte_chateau", Transform3D(Basis(Vector3.UP, 0.0 if face > 0 else PI).scaled_local(Vector3(.56, .775, 1)), Vector3(dx, 0.02, fz + face * .02)))
	w.p("masonry", Vector3(dx, 2.42, fz + face * .05), Vector3(1.5, .3, .16), stone)
	w.p("masonry", Vector3(dx, .06, fz + face * .22), Vector3(1.3, .12, .4), stone)
	var shop := rng.randf() < 0.5
	var sxp := lot.position.x + wd * 0.68
	w.p("light" if shop else "box", Vector3(sxp, 1.45, fz), Vector3(minf(wd * 0.36, 2.4), 1.4, .08), "f2b860" if shop else "1e2228")
	w.p("masonry", Vector3(sxp, .45, fz + face * .08), Vector3(minf(wd * 0.36, 2.4) + .3, .9, .2), stone)
	if shop:
		w.p("auvent", Vector3(sxp, 2.6, fz + face * .55), Vector3(minf(wd * 0.4, 2.7), .34, 1.15), ["7a0c10", "2f4a3a", "3a3a5a", "6a4a20"][rng.randi() % 4], Vector3(0.3, 0.0 if face > 0 else PI, 0))
		if d.randf() < 0.6:
			var sg := Vector3(lot.position.x + .3 if d.randf() < 0.5 else lot.end.x - .3, 3.6, fu + face * .7)
			w.p("box", sg + Vector3(0, .3, -face * .35), Vector3(.06, .06, .8), "1a1a1c")
			w.p("box", sg, Vector3(.06, .55, .7), ["8a6a2a", "6a2a20", "2a4a5a", "5a5a2a"][d.randi() % 4])

static func _window(w, d: RandomNumberGenerator, at: Vector3, face: float, frame: String, scale := 1.0, side := 0) -> void:
	## Fenêtre à meneau et croisillon : vitre sombre ou éclairée, appui, volets ouverts.
	var lit := d.randf() < 0.32
	var normal := Vector3(0, 0, face) if side == 0 else Vector3(side, 0, 0)
	var flat := Vector3(.95, 1.35, .08) * Vector3(scale, scale, 1.0)
	var wide := flat if side == 0 else Vector3(flat.z, flat.y, flat.x)
	w.p("light" if lit else "box", at, wide, "ffc06a" if lit else "1e2228")
	var mull := Vector3(.07, 1.35 * scale, .06) if side == 0 else Vector3(.06, 1.35 * scale, .07)
	var trans := Vector3(.95 * scale, .07, .06) if side == 0 else Vector3(.06, .07, .95 * scale)
	w.p("box", at + normal * .05, mull, frame)
	w.p("box", at + normal * .05 + Vector3.UP * .15 * scale, trans, frame)
	w.p("box", at + normal * .1 + Vector3.DOWN * .74 * scale, Vector3(1.15, .1, .2) * Vector3(scale, 1, 1) if side == 0 else Vector3(.2, .1, 1.15 * scale), "6a6258")
	if not lit and d.randf() < 0.5 and side == 0:
		var sh: String = ["3a4a3a", "4a3226", "3a3e4e", "5a4630", "6a2e26"][d.randi() % 5]
		for sx in [-1.0, 1.0]:
			w.p("box", at + Vector3(sx * .74 * scale, 0, 0) + normal * .05, Vector3(.48 * scale, 1.35 * scale, .05), sh)

static func _plaza(w, rng: RandomNumberGenerator) -> void:
	## Place du marché : dalles, fontaine à statue, gibet sur son échafaud, halle aux grains, étals, tonneaux, charrette.
	w.p("masonry", Vector3(PLAZA.get_center().x, .02, PLAZA.get_center().y), Vector3(PLAZA.size.x, .03, PLAZA.size.y), "5c574e")
	var f := Vector3(178, 0, 0)
	w.p("basin", f + Vector3(0, .45, 0), Vector3(6.2, .9, 6.2), "8a8274")
	for i in 12:
		var a := TAU * i / 12.0
		w.wall(Transform3D(Basis(Vector3.UP, -a), f + Vector3(cos(a) * 2.8, .45, sin(a) * 2.8)), Vector3(.55, .9, 1.55))
	w.p("box", f + Vector3(0, .5, 0), Vector3(5.2, .06, 5.2), "1d3540")
	w.p("drum", f + Vector3(0, 1.3, 0), Vector3(.9, 2.6, .9), "9a9284")
	w.p("drum", f + Vector3(0, 2.7, 0), Vector3(1.8, .25, 1.8), "8a8478")
	PROPS.place(w, "statue_gothique", Transform3D(Basis(Vector3.UP, -PI * .5), f + Vector3(0, 2.8, 0)))
	# Gibet : échafaud de planches, deux montants, une traverse, un pendu.
	var g := Vector3(168, 0, -7)
	w.p("box", g + Vector3(0, .6, 0), Vector3(3.6, 1.2, 3.0), "4a3a2c", Vector3.ZERO, true)
	for k in 3:
		w.p("box", g + Vector3(2.1 + k * .35, .2 + k * .2, 0), Vector3(.35, .4 + k * .4, 1.2), "4a3a2c")
	w.p("box", g + Vector3(-1.2, 3.4, 0), Vector3(.25, 4.4, .25), "3a2a20", Vector3.ZERO, true)
	w.p("box", g + Vector3(1.2, 3.4, 0), Vector3(.25, 4.4, .25), "3a2a20", Vector3.ZERO, true)
	w.p("box", g + Vector3(0, 5.55, 0), Vector3(2.9, .25, .25), "3a2a20")
	w.p("box", g + Vector3(0, 5.15, 0), Vector3(.03, .8, .03), "8a7a5a")
	w.p("shroud", g + Vector3(0, 3.85, 0), Vector3(1.75, 1.8, 1.75), "5a5853", Vector3(0, .5, .03))
	# Halle aux grains : poteaux de chêne, grand toit de tuiles, sacs et tonneaux à l'abri.
	var h := Vector3(168, 0, 8.2)
	for px in [-4.5, -1.5, 1.5, 4.5]:
		for pz in [-1.9, 1.9]:
			w.p("box", h + Vector3(px, 1.6, pz), Vector3(.32, 3.2, .32), "3a2a1e", Vector3.ZERO, true)
	w.p("box", h + Vector3(0, 3.3, 0), Vector3(9.6, .3, 4.4), "3a2a1e")
	_gable(w, h, 9.8, 4.6, 3.45, 2.2, "8a7a62", "5a3a30", false)
	for k in 5:
		PROPS.place(w, ["tonneau_a", "tonneau_vin", "tonneau_b"][k % 3], Transform3D(Basis(Vector3.UP, k * 1.3), h + Vector3(-3.6 + k * 1.1, 0.02, .9)), true)
		if k % 2 == 0:
			PROPS.place(w, "caisse_longue", Transform3D(Basis(Vector3.UP, .2 + k), h + Vector3(-3.4 + k * 1.3, 0.02, -.8)), true)
		else:
			w.p("stone", h + Vector3(-3.4 + k * 1.3, .3, -.8), Vector3(.62, .58, .5), "b09a72")
	# Étals du marché aux auvents de couleur.
	var stalls := [Vector3(186, 0, -8), Vector3(190, 0, -1), Vector3(186, 0, 7), Vector3(175, 0, -9), Vector3(166, 0, -3)]
	for i in stalls.size():
		var s: Vector3 = stalls[i]
		w.p("box", s + Vector3(0, .5, 0), Vector3(2.4, 1.0, 1.1), "5a4334", Vector3.ZERO, true)
		w.p("auvent", s + Vector3(0, 2.3, 0), Vector3(2.9, .4, 1.9), ["8a2a20", "c8b070", "2f5a4a", "6a4a7a", "a06a2a"][i], Vector3(.2, 0, 0))
		var goods := [["panier", "bol", "panier", "marmite"], ["cruche", "vase", "cruche", "theiere"], ["bouteille_a", "bouteille_b", "caisse", "bouteille_c"], ["lanterne", "marmite", "lampe_huile", "seau"], ["livres", "pendule", "vase", "masque"]]
		for k in 4:
			PROPS.place(w, goods[i][k], Transform3D(Basis(Vector3.UP, k * 1.9 + i), s + Vector3(-0.9 + k * 0.58, 1.0, .1 * (k % 2))))
		for k in 2:
			w.p("box", s + Vector3(-1.3 + k * 2.6, 1.1, .5), Vector3(.08, 2.2, .08), "3a2a20")
		PROPS.place(w, ["tonneau_b", "caisse", "tonneau_vin", "malle", "caisse_longue"][i], Transform3D(Basis(Vector3.UP, i * .9), s + Vector3(1.75, 0.02, -.4)), true)
	for i in 7:
		w.p("stone", Vector3(rng.randf_range(164, 192), .26, rng.randf_range(-11, 11)), Vector3(.62, .6, .5), "8a7556")
	# Charrette à bras, deux roues.
	var cart := Vector3(184, 0, 9)
	w.p("box", cart + Vector3(0, .8, 0), Vector3(1.8, .4, 3.0), "5a4334", Vector3(0, .3, 0), true)
	for s in [-1.0, 1.0]:
		w.p("wheel", cart + Vector3(s * 1.0, .62, .2 - s * .3), Vector3(1.24, .09, 1.24), "4a3626", Vector3(0, .3, PI * 0.5))

static func _cathedral(w) -> void:
	## Cathédrale gothique de Saint-Gral : façade ouest à deux tours et flèches, portail en arc brisé, rosace,
	## nef haute sous un grand toit, bas-côtés, arcs-boutants, chevet rond, portail nord ouvert sur la place.
	var r := CATHEDRAL
	var stone := "8a8478"
	var x0 := r.position.x
	var x1 := r.end.x
	var zc := r.get_center().y
	var nave_x := (x0 + 4.0 + x1 - 3.0) * 0.5
	var nave_len := (x1 - 3.0) - (x0 + 4.0)
	# Nef (z 17..23, 15 m) et grand toit.
	w.p("masonry", Vector3(nave_x, 7.5, zc), Vector3(nave_len, 15.0, 6.0), stone, Vector3.ZERO, true)
	_gable(w, Vector3(nave_x, 0, zc), nave_len, 6.0, 15.0, 4.6, stone, "3e3c42", false)
	# Bas-côtés (8 m) et leurs toits en appentis.
	for s in [-1.0, 1.0]:
		var az: float = zc + s * 5.0
		w.p("masonry", Vector3(nave_x, 4.0, az), Vector3(nave_len, 8.0, 4.0), stone, Vector3.ZERO, true)
		w.p("roof", Vector3(nave_x, 9.25, zc + s * 4.9), Vector3(nave_len + .4, .2, 4.8), "3e3c42", Vector3(s * 0.48, 0, 0))
		for k in 4:
			var bx: float = x0 + 5.5 + k * 3.6
			var outer: float = zc + s * 7.4
			w.p("masonry", Vector3(bx, 5.0, outer), Vector3(.9, 10.0, 1.4), "7e786c", Vector3.ZERO, true)
			w.p("cone", Vector3(bx, 11.2, outer), Vector3(.8, 2.4, .8), "5e5950")
			w.p("masonry", Vector3(bx, 11.2, zc + s * 5.3), Vector3(.6, .5, 4.8), "7e786c", Vector3(s * 0.42, 0, 0))
			# Lancettes des bas-côtés (vitraux allumés) et fenêtres hautes de la nef.
			var turn := 0.0 if s > 0 else PI
			w.p("vitrail", Vector3(bx + 1.8, 4.7, zc + s * 7.0), Vector3(1.15, 4.6, .1), "ffffff", Vector3(0, turn, 0))
			w.p("arche", Vector3(bx + 1.8, 4.75, zc + s * 7.06), Vector3(1.5, 5.2, .25), "6e695f", Vector3(0, turn, 0))
			w.p("vitrail", Vector3(bx + 1.8, 12.4, zc + s * 3.0), Vector3(1.1, 3.4, .1), "ffffff", Vector3(0, turn, 0))
	# Chevet rond à l'est.
	w.p("drum", Vector3(x1 - 3.6, 6.5, zc), Vector3(7.0, 13.0, 7.0), stone, Vector3.ZERO, true)
	w.p("cone", Vector3(x1 - 3.6, 15.0, zc), Vector3(7.6, 4.2, 7.6), "3e3c42")
	# Façade ouest : mur-pignon entre deux tours, portail, rosace.
	w.p("masonry", Vector3(x0 + 2.0, 9.0, zc), Vector3(4.0, 18.0, 6.0), stone, Vector3.ZERO, true)
	w.p("prism", Vector3(x0 + 2.0, 18.0, zc), Vector3(6.0, 3.6, 4.0), stone, Vector3(0, PI * 0.5, 0))
	# Portail en arc brisé : trois voussures en retrait, vantaux ferrés sous un tympan de pierre.
	for k in 3:
		w.p("arche", Vector3(x0 - .5 + k * .2, 3.7 - k * .42, zc), Vector3(4.9 - k * .85, 7.4 - k * .84, .55), ["7e786c", "6e695f", "7e786c"][k], Vector3(0, -PI * .5, 0))
	w.p("ogive", Vector3(x0 - .06, 2.75, zc), Vector3(2.75, 5.5, .2), "7a746a", Vector3(0, -PI * .5, 0))
	PROPS.place(w, "porte_chateau", Transform3D(Basis(Vector3.UP, -PI * .5).scaled_local(Vector3(1.25, 1.3, 1)), Vector3(x0 - .22, 0.02, zc)))
	for s2 in [-1.0, 1.0]:
		w.p("masonry", Vector3(x0 - .45, 3.5, zc + s2 * 2.62), Vector3(.8, 7.0, .5), "7e786c", Vector3.ZERO, true)
		w.p("cone", Vector3(x0 - .45, 8.0, zc + s2 * 2.62), Vector3(.6, 2.2, .6), "7e786c")
	# Bandeaux de pierre qui courent sur la façade et les tours.
	for by in [8.6, 15.6, 21.0]:
		w.p("masonry", Vector3(x0 - .12, by, zc), Vector3(.3, .35, 14.3), "6e695f")
	w.p("drum", Vector3(x0 - .16, 11.0, zc), Vector3(4.3, .3, 4.3), "7e786c", Vector3(0, 0, PI * 0.5))
	var rose := MeshInstance3D.new()
	rose.name = "Rosace"
	var pane := QuadMesh.new()
	pane.size = Vector2(3.8, 3.8)
	rose.mesh = pane
	var stained := ShaderMaterial.new()
	stained.shader = preload("res://kit/rosace.gdshader")
	rose.material_override = stained
	rose.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x0 - .33, 11.0, zc))
	rose.visibility_range_end = 130.0
	w.add_child(rose)
	for s in [-1.0, 1.0]:
		var t := Vector3(x0 + 2.0, 0, zc + s * 5.0)
		w.p("masonry", t + Vector3.UP * 12.0, Vector3(4.0, 24.0, 4.0), "7e786c", Vector3.ZERO, true)
		w.p("ogive", t + Vector3(-1.98, 19.5, 0), Vector3(1.3, 3.8, .12), "141214", Vector3(0, -PI * .5, 0))
		w.p("arche", t + Vector3(-2.05, 19.55, 0), Vector3(1.75, 4.4, .3), "6e695f", Vector3(0, -PI * .5, 0))
		for ly in [5.0, 12.0]:
			w.p("vitrail", t + Vector3(-1.98, ly, 0), Vector3(.8, 3.1, .1), "ffffff", Vector3(0, -PI * .5, 0))
			w.p("arche", t + Vector3(-2.05, ly + .05, 0), Vector3(1.1, 3.6, .25), "6e695f", Vector3(0, -PI * .5, 0))
		w.p("ogive", t + Vector3(0, 19.5, s * 1.98), Vector3(1.3, 3.8, .12), "141214", Vector3(0, 0.0 if s > 0 else PI, 0))
		w.p("masonry", t + Vector3.UP * 24.3, Vector3(4.4, .6, 4.4), "6e695f")
		w.p("cone", t + Vector3.UP * 31.5, Vector3(3.6, 14.0, 3.6), "3a3a40")
		for px in [-1.8, 1.8]:
			for pz in [-1.8, 1.8]:
				w.p("cone", t + Vector3(px, 25.6, pz), Vector3(.5, 2.0, .5), "6e695f")
		w.p("box", t + Vector3(0, 39.0, 0), Vector3(.18, 2.0, .18), "c29358")
		w.p("box", t + Vector3(0, 39.3, 0), Vector3(1.0, .18, .18), "c29358")
	# Portail nord, ouvert sur la place.
	var nx := x0 + 9.0
	var nz := r.position.y - .04
	w.p("masonry", Vector3(nx, 4.0, nz - .25), Vector3(4.4, 8.0, .5), "7e786c")
	w.p("prism", Vector3(nx, 9.1, nz - .25), Vector3(4.4, 2.2, .5), "7e786c")
	w.p("ogive", Vector3(nx, 2.7, nz - .5), Vector3(2.5, 5.4, .1), "7a746a", Vector3(0, PI, 0))
	for k in 2:
		w.p("arche", Vector3(nx, 3.3 - k * .3, nz - .62 + k * .1), Vector3(3.7 - k * .7, 6.6 - k * .6, .3), "6e695f", Vector3(0, PI, 0))
	PROPS.place(w, "porte_chateau", Transform3D(Basis(Vector3.UP, PI).scaled_local(Vector3(1.1, 1.2, 1)), Vector3(nx, 0.02, nz - .6)))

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
	# Fonte tournée : socle, fût, bague, puis une cage à quatre montants autour de la flamme, chapeau pointu.
	w.p("drum", at + Vector3.UP * .22, Vector3(.3, .44, .3), "2a2a2e")
	w.p("drum", at + Vector3.UP * 1.8, Vector3(.1, 3.5, .1), "2a2a2e", Vector3.ZERO, true)
	w.p("drum", at + Vector3.UP * .5, Vector3(.2, .12, .2), "2a2a2e")
	w.p("drum", at + Vector3.UP * 3.1, Vector3(.17, .07, .17), "2a2a2e")
	w.p("drum", at + Vector3.UP * 3.55, Vector3(.3, .05, .3), "2a2a2e")
	for k in 4:
		var a := TAU * (k + .5) / 4.0
		w.p("box", at + Vector3(cos(a) * .15, 3.78, sin(a) * .15), Vector3(.025, .46, .025), "2a2a2e", Vector3(0, -a, 0))
	w.p("light", at + Vector3.UP * 3.77, Vector3(.17, .36, .17), "ffc06a")
	w.p("cone", at + Vector3.UP * 4.12, Vector3(.46, .26, .46), "2a2a2e")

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
