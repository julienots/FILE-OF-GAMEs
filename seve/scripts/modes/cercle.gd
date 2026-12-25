class_name ModeCercle extends Regles
## Le Cercle de lune : tenir la lumière, qui change de place toutes les trente secondes.

const R := 3.3
const RESTE := 30.0
var places: Array[Vector2] = []
var i := 0
var pos := Vector2.ZERO
var t := RESTE
var arrive := 0.0
var tenu := [0.0, 0.0]
var camp := -1
var conteste := false
var nb := [0, 0]
var forme: MeshInstance3D
var rai: MeshInstance3D
var _note := 0.0
var _cent := [0, 0]

func etat() -> Array: return super() + ["i", "pos", "t", "arrive", "tenu", "camp", "conteste", "nb", "_cent"]
func prepare() -> void:
	var o := _centre()
	places = [o]
	# seulement l'axe du milieu : aucun camp n'est plus près
	var l: Array[Vector2] = []
	var b := c.arene.taille.y / 2 - 3.4
	var y := -b
	while y <= b:
		var p := Vector2(o.x, y)
		if minf(c.arene.mur(p), c.arene.eau(p)) > 1.1: l.append(p)
		y += 0.5
	l.sort_custom(func(p: Vector2, q: Vector2): return p.distance_to(o) > q.distance_to(o))
	for p in l:
		if places.size() < 4 and places.all(func(q: Vector2): return q.distance_to(p) > 4.5): places.append(p)
	pos = places[0]
	if c.visuel:
		forme = c.fx.forme(8, Color("dfe9ff"))
		c.fx.taille(forme, Vector2(R, R))
		rai = c.fx.pilier(R, Color("cfe0ff"))
		montre(0.0)

func avance(dt: float) -> void:
	arrive = minf(1.0, arrive + dt * 1.2)
	if places.size() > 1:
		t -= dt
		if t <= 0.0:
			t = RESTE
			i = (i + 1) % places.size()
			pos = places[i]
			arrive = 0.0
			c.annonce.emit("Le cercle bouge", "", Color("cfe0ff"))
			c.son("cercle_bouge")
	nb = [0, 0]
	for a in c.acteurs:
		if a.vivant and not a.fixe and not a.sec and a.pos.distance_to(pos) < R + 0.2 and not a.actes.get("sous_terre", false): nb[a.equipe] += 1
	conteste = nb[0] > 0 and nb[1] > 0
	var avant := camp
	camp = -1 if conteste or nb[0] + nb[1] == 0 or arrive < 1.0 else (0 if nb[0] > 0 else 1)
	if camp >= 0:
		if camp != avant: c.son("cercle_pris", Vector3(pos.x, 0, pos.y), 0.0 if c.ami(camp) else -8.0)
		tenu[camp] = minf(100.0, tenu[camp] + dt * (1.75 + 0.45 * (nb[camp] - 1)))
		for a in c.acteurs:
			if a.vivant and a.equipe == camp and a.pos.distance_to(pos) < R + 0.2: a.stats.tenu += dt
		_note -= dt
		if c.ami(camp) and _note <= 0.0:
			_note = 1.0
			c.son("cercle_tient", Vector3(pos.x, 0, pos.y), -9.0, Son.gamme(int(tenu[camp] / 8.0)))
		var q := int(tenu[camp] / 25.0)
		if q > _cent[camp] and q < 4:
			_cent[camp] = q
			if q == 3: c.annonce.emit("Plus qu'un quartier" if c.ami(camp) else "Ils y sont presque", "", c.teinte(camp))
	c.score = [int(tenu[0]), int(tenu[1])]
	for e in 2:
		if tenu[e] >= 100.0 or (prolonge and camp == e):
			c.termine(e)
			return
	_horloge(dt)
	if prolonge and c.phase == "jeu":
		c.temps -= dt
		if c.temps < -45.0: c.termine(_departage())

func gagnant_au_temps() -> int: return -1 if absf(tenu[0] - tenu[1]) < 0.5 else (0 if tenu[0] > tenu[1] else 1)
func annonce_prolongation() -> Array: return ["Égalité", "Le premier seul dans le cercle gagne"]
func tension() -> float: return 1.0 if prolonge or c.temps < 25.0 else clampf(maxf(tenu[0], tenu[1]) / 60.0 - 0.6, 0.0, 1.0)
func regarder_fin() -> Vector2: return pos
func raison(g: bool) -> String: return "Cercle tenu à %d %%" % c.score[c.gagnant] if g else "Ils ont tenu le cercle à %d %%" % c.score[c.gagnant]

func montre(_dt: float) -> void:
	if forme == null: return
	forme.position = Vector3(pos.x, 0.07, pos.y)
	rai.position = Vector3(pos.x, 0, pos.y)
	var col := Color("dfe9ff") if camp < 0 else c.teinte(camp)
	if conteste: col = Color("ffd95a")
	c.fx.par(forme, "teinte", col)
	c.fx.par(forme, "t", c.fx.temps)
	c.fx.par(forme, "a", arrive)
	(rai.material_override as StandardMaterial3D).albedo_color = Color(col.lightened(0.3), 0.32 * arrive)
	rai.scale = Vector3(1, 0.6 + 0.4 * arrive, 1)

func haut(h: HUD) -> void:
	var g := c.reel(0)
	_barres(h, tenu[g] / 100.0, tenu[1 - g] / 100.0, "%d %%" % c.score[g], "%d %%" % c.score[1 - g], "cercle")
	_temps(h, "prolongation" if prolonge else ("le cercle bouge dans %d" % ceili(t) if t < 6.0 else ""))

func reperes(h: HUD) -> void: h.fleche(Vector3(pos.x, 0.5, pos.y), "cercle", Color("6f9be0") if camp < 0 else c.teinte(camp), 1.0)

func bot(ia: IA) -> bool:
	var a := ia.a
	var but := pos
	if t < 4.0 + 5.0 * ia.adresse and places.size() > 1 and ia.role == "garde": but = places[(i + 1) % places.size()]
	var d := a.pos.distance_to(but)
	if d < R - 0.4 and ia.cible: return false
	if ia.cible and nb[a.equipe] >= 2 and ia.cible.pos.distance_to(but) < 8.0 and ia.role != "objectif": return false
	ia.va(but + ia.ecart * (1.7 if ia.cible == null else 1.0), "tenir")
	return true
