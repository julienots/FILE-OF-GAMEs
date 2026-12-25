class_name ModeCouronnes extends Regles
## Les Couronnes : un KO fait tomber celles de la victime, il faut encore les ramasser.

const TETE := 5
var enfle := [0.0, 0.0]
var _meneur := -1

func etat() -> Array: return super() + ["enfle", "_meneur"]
func prepare() -> void:
	for a in c.acteurs: a.couronnes = 1

func avance(dt: float) -> void:
	for e in 2: enfle[e] = maxf(0.0, enfle[e] - dt * 2.0)
	for i in range(c.gouttes.size() - 1, -1, -1):
		var g := c.gouttes[i]
		if g.genre == "couronne" and g.vers == null and g.age > 14.0: c.gouttes.remove_at(i)
	_horloge(dt)
	if prolonge and c.phase == "jeu":
		c.temps -= dt
		if c.temps < -45.0: c.termine(_departage())

func sur_ko(a: Acteur, _de: Acteur) -> void:
	if a.fixe: return
	var n := maxi(1, a.couronnes)
	a.couronnes = 1
	var avant := c.gouttes.size()
	c.lache(a.pos, n, Vector2.ZERO, 1.0, 6.0, a)
	for i in range(avant, c.gouttes.size()):
		c.gouttes[i].genre = "couronne"
		c.gouttes[i].camp = a.equipe
	c.son("couronne_perdue", a.p3(), -4.0)

func ramasse(a: Acteur, g: Combat.Goutte) -> void:
	if c.phase != "jeu": return
	c.son("couronne_prise", a.p3(), 0.0 if a.humain else -9.0, 1.0 + 0.06 * a.couronnes)
	if a.humain: Sauve.vibre(14)
	a.couronnes = mini(TETE, a.couronnes + 1)
	if g.camp == a.equipe: return
	a.stats.couronnes += 1
	c.score[a.equipe] += 1
	enfle[a.equipe] = 1.0
	var m := -1 if c.score[0] == c.score[1] else (0 if c.score[0] > c.score[1] else 1)
	if m >= 0 and m != _meneur and c.ecoule > 12.0:
		c.annonce.emit("Vous menez" if c.ami(m) else "Ils passent devant", "", c.teinte(m))
	_meneur = m
	if prolonge: c.termine(a.equipe)

func gagnant_au_temps() -> int: return -1 if c.score[0] == c.score[1] else (0 if c.score[0] > c.score[1] else 1)
func annonce_prolongation() -> Array: return ["Égalité", "La prochaine couronne gagne"]
func tension() -> float: return 1.0 if prolonge or c.temps < 30.0 else 0.35
func regarder_fin() -> Vector2:
	for a in c.acteurs:
		if a.vivant and a.equipe == maxi(0, c.gagnant): return a.pos
	return _centre()
func raison(_g: bool) -> String: return "%d couronnes à %d" % [c.score[c.reel(0)], c.score[c.reel(1)]]

func haut(h: HUD) -> void:
	_temps(h, "prolongation" if prolonge else "")
	for e in 2: _pastille(h, e, "couronne", str(c.score[c.reel(e)]), enfle[c.reel(e)])

func bot(ia: IA) -> bool:
	var a := ia.a
	var g: Combat.Goutte
	var dm := 9.0
	for x in c.gouttes:
		if x.genre != "couronne" or x.vers: continue
		var d := x.pos.distance_to(a.pos) + (2.0 if x.camp == a.equipe else 0.0)
		if ia.cible and ia.cible.pos.distance_to(x.pos) < 3.5: d += 3.0 * (1.4 - a.pv / a.pv_max)
		if d < dm: dm = d; g = x
	if g:
		ia.va(g.pos, "ramasser")
		return true
	# tête chère en fin de partie : on ne la risque plus
	if a.couronnes >= 4 and c.score[a.equipe] > c.score[1 - a.equipe] and c.temps < 40.0 and ia.proches > 0 and ia.car.prudence > 0.35:
		ia.va(c.arbre2(a.equipe), "fuir")
		return true
	return false
