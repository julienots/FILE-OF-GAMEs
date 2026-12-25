class_name ModeEscargot extends Regles
## L'Escargot : il avance vers l'arbre adverse avec l'équipe la plus nombreuse près de lui.

const PRES := 3.4
const CORPS := 1.15
var route: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()] ## du centre vers l'arbre 0, puis vers l'arbre 1
var longueur := [1.0, 1.0]
var u := 0.0 ## avancée en mètres, positive vers l'arbre adverse (camp 1)
var v := 0.0
var camp := -1
var pos := Vector2.ZERO
var dir := Vector2.RIGHT
var elan := 0.0
var objet: Node3D
var _anim := ""
var _bruit := 0.0
var _palier := [0, 0]
var nb := [0, 0]

func etat() -> Array: return super() + ["u", "v", "camp", "pos", "dir", "elan", "_palier", "nb"]
func prepare() -> void:
	pos = _centre()
	for e in 2:
		var l := _trace(pos, c.arbre2(e))
		route[e] = l
		var t := 0.0
		for i in l.size() - 1: t += l[i].distance_to(l[i + 1])
		longueur[e] = maxf(1.0, t - 2.6)
	var m := minf(longueur[0], longueur[1])
	longueur = [m, m]
	if c.visuel:
		objet = _objet("escargot")
		montre(0.0)

## Chemin assez large pour la coquille, puis arrondi.
func _trace(a: Vector2, b: Vector2) -> PackedVector2Array:
	var l := PackedVector2Array()
	for large in [1.25, 1.0, 0.75]:
		var g := AStarGrid2D.new()
		g.region = c.astar.region
		g.cell_size = c.astar.cell_size
		g.offset = c.astar.offset
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.update()
		for y in g.region.size.y:
			for x in g.region.size.x:
				var i := Vector2i(x, y)
				var p := g.get_point_position(i)
				if p.distance_to(b) < 3.2 or p.distance_to(a) < 1.0: continue
				var m := minf(c.arene.mur(p), c.arene.eau(p))
				if m < large: g.set_point_solid(i, true)
				elif m < large + 0.6: g.set_point_weight_scale(i, 1.6)
		l = g.get_point_path(c.case(a), c.case(b), true)
		if l.size() > 2 and l[l.size() - 1].distance_to(b) < 4.0: break
	if l.size() < 2: l = PackedVector2Array([a, b])
	l[0] = a
	for k in 3:
		var m := PackedVector2Array([l[0]])
		for i in l.size() - 1:
			m.append(l[i].lerp(l[i + 1], 0.25))
			m.append(l[i].lerp(l[i + 1], 0.75))
		m.append(l[l.size() - 1])
		l = m
	return l

func point(x: float) -> Vector2:
	var l := route[1 if x >= 0.0 else 0]
	var r := absf(x)
	for i in l.size() - 1:
		var d := l[i].distance_to(l[i + 1])
		if r <= d: return l[i].lerp(l[i + 1], r / maxf(d, 0.001))
		r -= d
	return l[l.size() - 1]

func avance(dt: float) -> void:
	nb = [0, 0]
	for a in c.acteurs:
		if a.vivant and not a.fixe and not a.sec and a.pos.distance_to(pos) < PRES and a.hauteur < 1.5 and not a.actes.get("sous_terre", false):
			nb[a.equipe] += 1
			if c.phase == "jeu": a.stats.tenu += dt
	var d: int = nb[0] - nb[1]
	elan = maxf(0.0, elan - dt)
	var but := 0.0
	if d != 0: but = signf(d) * [0.0, 0.62, 0.84, 1.0][mini(3, absi(d))] * (1.6 if elan > 0.0 else 1.0) * (1.25 if prolonge else 1.0)
	camp = -1 if d == 0 else (0 if d > 0 else 1)
	v = move_toward(v, but, dt * 1.6)
	u += v * dt
	var q := point(u)
	if q.distance_to(pos) > 0.001: dir = dir.slerp((q - pos).normalized(), minf(1.0, dt * 3.0)) if dir.dot(q - pos) > -0.99 * q.distance_to(pos) else (q - pos).normalized()
	pos = q
	c.score = [roundi(maxf(0.0, u) / longueur[1] * 100.0), roundi(maxf(0.0, -u) / longueur[0] * 100.0)]
	for a in c.acteurs:
		if not a.vivant or a.hauteur > 1.4 or a.actes.get("sous_terre", false): continue
		var s := a.pos - pos
		var m := CORPS + a.rayon * 0.8
		if s.length() < m: a.pos = c.glisse(a.pos, (s.normalized() if s.length() > 0.01 else Vector2.UP) * (m - s.length()), a.rayon * 0.9)
	for f in c.fruits:
		if f.pos.distance_to(pos) < 1.6 and f.t > 0.5:
			c.mange_fruit(f, null)
			elan = 4.0
			c.son("escargot_mange", Vector3(pos.x, 0, pos.y))
			if objet: objet.jouer("mange")
			if c.visuel: c.fx.seve(Vector3(pos.x, 1.5, pos.y))
			break
	for e in 2:
		var k := int(maxf(0.0, u if e == 0 else -u) / longueur[1 - e] * 4.0)
		if k > _palier[e] and k < 4:
			_palier[e] = k
			if k == 3: c.annonce.emit("Il a l'eau à la bouche" if c.ami(e) else "Il arrive sur ton arbre", "Encore un effort" if c.ami(e) else "Repoussez-le", c.teinte(e))
	if u >= longueur[1]: c.termine(0)
	elif u <= -longueur[0]: c.termine(1)
	elif prolonge:
		c.temps -= dt
		if absf(u) > 3.0 or c.temps < -45.0: c.termine(0 if u >= 0.0 else 1)
	if c.phase == "jeu": _horloge(dt)

func gagnant_au_temps() -> int: return -1 if absf(u) < 1.0 else (0 if u > 0.0 else 1)
func annonce_prolongation() -> Array: return ["Il hésite", "Les trois premiers mètres gagnent"]
## La coquille arrête les tirs droits : c'est un abri qui marche.
func arrete(t: Combat.Tir) -> bool: return t.duree <= 0.0 and t.pos.distance_to(pos) < 0.95 and t.genre != "vague"
## La coquille arrête les tirs : on ne vise pas au travers.
func tire_sur(ia: IA, b: Acteur) -> bool:
	return ia.a.s.genre in Combat.LOBES or Geometry2D.get_closest_point_to_segment(pos, ia.a.pos, b.pos).distance_to(pos) > 1.05
func tension() -> float: return 1.0 if prolonge or c.temps < 25.0 else clampf(absf(u) / longueur[0] * 1.4 - 0.4, 0.0, 0.9)
func regarder_fin() -> Vector2: return pos
func raison(g: bool) -> String:
	if absf(u) >= longueur[0] - 0.1: return "L'escargot a mangé leur arbre" if g else "L'escargot a mangé ton arbre"
	return "L'escargot allait vers leur arbre" if g else "L'escargot allait vers ton arbre"

func montre(dt: float) -> void:
	if objet == null: return
	var im := pos - dir * v * c.recule
	objet.position = Vector3(im.x, 0, im.y)
	objet.rotation.y = lerp_angle(objet.rotation.y, atan2(dir.x, dir.y) , 1.0 - exp(-5.0 * dt))
	var a := "marche" if absf(v) > 0.05 else ("peur" if nb[0] > 0 and nb[1] > 0 and c.phase == "jeu" else "attente")
	if c.phase == "fin": a = "mange"
	if a in ["mange", "peur"]:
		if a != _anim: objet.jouer(a)
	else: objet.allure(absf(v))
	_anim = a
	# il suit des yeux le plus proche
	var pr: Acteur
	for x in c.acteurs:
		if x.vivant and not x.fixe and (pr == null or x.pos.distance_to(pos) < pr.pos.distance_to(pos)): pr = x
	objet.regarder(pr.p3(1.0) if pr and pr.pos.distance_to(pos) < 6.0 else Vector3.INF)
	_bruit -= dt
	if a == "marche" and _bruit <= 0.0:
		_bruit = 1.1
		c.son("escargot_marche", objet.position, -6.0)

func haut(h: HUD) -> void:
	_temps(h, "prolongation" if prolonge else "")
	var x := h.size.x / 2
	var l := minf(620.0, h.size.x * 0.42)
	var r := Rect2(x - l / 2, 88, l, 14)
	Style.barre(h, r, 0.0, Color.WHITE, Color(0.05, 0.13, 0.13, 0.85), 5)
	var k := clampf(u / longueur[0], -1.0, 1.0) * (1.0 if c.camp == 0 else -1.0)
	var w := absf(k) * l / 2
	if w > 4.0: Style.barre(h, Rect2(x if k > 0 else x - w, 88, maxf(14.0, w), 14), 1.0, Donnees.ALLIE if k > 0 else Donnees.ADVERSE, Color.TRANSPARENT, 0)
	Style.image(h, "arbre", Vector2(r.position.x - 26, 94), 44)
	Style.image(h, "arbre", Vector2(r.end.x + 26, 94), 44, Color(1.0, 0.72, 0.75))
	var q := Vector2(x + k * l / 2, 93)
	h.draw_circle(q, 25, Color(Style.ENCRE, 0.9))
	Style.image(h, "escargot", q, 42)
	for i in nb[c.reel(0)]: h.draw_circle(q + Vector2(-34 - i * 13, 28), 5, Donnees.ALLIE)
	for i in nb[c.reel(1)]: h.draw_circle(q + Vector2(34 + i * 13, 28), 5, Donnees.ADVERSE)

func reperes(h: HUD) -> void: h.fleche(Vector3(pos.x, 1, pos.y), "escargot", Color("8a6bd0") if camp < 0 else c.teinte(camp), 1.0)

func bot(ia: IA) -> bool:
	var a := ia.a
	var d := a.pos.distance_to(pos)
	if ia.cible and ia.cible.pos.distance_to(a.pos) < float(a.s.portee) * 0.9 and d < PRES + 1.5 and not ia.role == "objectif": return false
	# derrière la coquille, côté abrité
	var abri := Vector2.ZERO
	if ia.cible: abri = (pos - ia.cible.pos).normalized() * 2.0
	else: abri = ia.ecart * 2.2
	if ia.role == "garde" and nb[a.equipe] >= 2 and ia.cible == null:
		ia.va(pos + (c.arbre2(1 - a.equipe) - pos).normalized() * 5.0 + ia.ecart * 2.0, "appui")
		return true
	ia.va(pos + abri, "escorte")
	return true
