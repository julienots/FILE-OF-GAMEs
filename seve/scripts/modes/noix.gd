class_name ModeNoix extends Regles
## La Noix d'or : on la porte, on la passe, on la lance dans l'arbre d'en face.

const R := 0.42
const BUT := 2.3
var pos := Vector2.ZERO
var h := 0.4
var vit := Vector2.ZERO
var vh := 0.0
var porteur: Acteur
var lanceur: Acteur
var t_lanceur := 0.0
var touche := -1 ## dernier camp à l'avoir eue
var seule := 0.0
var fete := 0.0
var remis := false
var marqueur: Acteur
var objet: Node3D
var enfle := [0.0, 0.0]

func etat() -> Array: return super() + ["pos", "h", "vit", "vh", "porteur", "lanceur", "t_lanceur", "touche", "seule", "fete", "remis", "marqueur", "enfle"]
func prepare() -> void:
	pos = _centre()
	if c.visuel:
		objet = _objet("noix")
		montre(0.0)

func _entre_dans(p: Vector2) -> int:
	for e in 2:
		if p.distance_to(c.arbre2(e)) < BUT: return e
	return -1

func avance(dt: float) -> void:
	for e in 2: enfle[e] = maxf(0.0, enfle[e] - dt)
	if fete > 0.0:
		fete -= dt
		if fete < 0.9 and not remis: _remise()
		return
	_horloge(dt)
	if c.phase != "jeu": return
	if prolonge:
		c.temps -= dt
		if c.temps < -60.0:
			c.termine(0 if pos.x > _centre().x else 1)
			return
	t_lanceur -= dt
	if porteur:
		if not porteur.vivant or porteur.etourdi > 0.0: lache(porteur.vit * 0.4)
		else:
			pos = porteur.pos + Vector2(sin(porteur.regard), cos(porteur.regard)) * 0.55
			h = 0.95 + porteur.hauteur
			seule = 0.0
			if _entre_dans(porteur.pos) == 1 - porteur.equipe: _marque(porteur.equipe)
			return
	seule += dt
	if h > R or vh > 0.0:
		vh -= 17.0 * dt
		h += vh * dt
		if h <= R:
			h = R
			if vh < -2.0:
				vh = -vh * 0.45
				c.son("noix_rebond", Vector3(pos.x, 0, pos.y), -8.0)
			else: vh = 0.0
	if vit.length() > 0.05:
		var n := maxi(1, ceili(vit.length() * dt / 0.2))
		for i in n:
			var q := pos + vit * dt / n
			var e := _entre_dans(q)
			if e >= 0 and e != touche and h < 3.0: # personne ne marque dans son propre arbre
				_marque(1 - e)
				return
			if c.arene.mur(q) < R:
				var m := c._pente(c.arene.mur, q)
				if vit.dot(m) < 0.0:
					vit = vit.bounce(m) * 0.62
					c.son("noix_rebond", Vector3(pos.x, 0, pos.y), -4.0)
				q = pos + vit * dt / n
				if c.arene.mur(q) < R * 0.5: q = pos
			pos = q
		if h <= R + 0.05: vit = vit.move_toward(Vector2.ZERO, dt * 7.0)
	elif c.arene.eau(pos) < 0.3: pos = c.libre(pos)
	if seule > 11.0 and pos.distance_to(_centre()) > 3.0:
		pos = _centre()
		h = 4.0
		vh = 0.0
		vit = Vector2.ZERO
		seule = 0.0
	# on la ramasse en passant dessus
	if h > 1.6: return
	var mieux: Acteur
	var dm := 1.15
	for a in c.acteurs:
		if not a.vivant or a.fixe or a.sec or a.etourdi > 0.0 or a.hauteur > 0.8 or a.actes.get("sous_terre", false): continue
		if a == lanceur and t_lanceur > 0.0: continue
		var d := a.pos.distance_to(pos)
		if d < dm: dm = d; mieux = a
	if mieux:
		porteur = mieux
		if touche >= 0 and touche != mieux.equipe and lanceur: mieux.stats.vols += 1
		touche = mieux.equipe
		lanceur = mieux
		vit = Vector2.ZERO
		c.son("noix_prise", mieux.p3(), 0.0 if mieux.humain else -6.0)
		if mieux.humain: Sauve.vibre(18)

func lache(v := Vector2.ZERO) -> void:
	if porteur == null: return
	lanceur = porteur
	t_lanceur = 0.6
	porteur = null
	if c.arene.mur(pos) < R * 0.5: pos = c.libre(pos)
	vit = v + Vector2.from_angle(c.rng.randf() * TAU) * 1.2
	vh = 3.5
	h = 0.9

func peut_tirer(a: Acteur) -> bool: return a != porteur
func vitesse(a: Acteur) -> float: return 0.8 if a == porteur else 1.0
func secoue(a: Acteur) -> void:
	if a == porteur: lache()

func geste(a: Acteur, dir: Vector2, dist: float) -> bool:
	if a != porteur or a.delai > 0.0: return a == porteur
	if dir.length() < 0.01: dir = Vector2(sin(a.regard), cos(a.regard))
	dir = dir.normalized()
	porteur = null
	lanceur = a
	t_lanceur = 0.45
	var k := clampf(dist / 9.0, 0.35, 1.0)
	pos = a.pos + dir * 0.6
	if c.arene.mur(pos) < R: pos = a.pos
	vit = dir * lerpf(7.0, 14.0, k)
	vh = lerpf(2.4, 5.0, k)
	h = 1.0
	a.regard = atan2(dir.x, dir.y)
	a.delai = 0.35
	a.revele = 1.0
	a.anim("tir")
	c.son("noix_lance", a.p3(), 0.0 if a.humain else -5.0)
	return true

func sur_ko(a: Acteur, _de: Acteur) -> void:
	if a == porteur: lache(a.pousse * 0.3)

func _marque(e: int) -> void:
	c.score[e] += 1
	enfle[e] = 1.0
	marqueur = porteur if porteur else lanceur
	if marqueur:
		if marqueur.equipe == e: marqueur.stats.buts += 1
		else: marqueur = null
	porteur = null
	vit = Vector2.ZERO
	vh = 0.0
	pos = c.arbre2(1 - e)
	h = 2.4
	if c.visuel:
		c.arene.pousse(e, mini(3, 1 + c.score[e]), 0.5)
		c.fx.stade(c.arene.arbres[1 - e], c.teinte(e))
		c.fx.secoue(0.5)
		Sauve.vibre(50)
	c.son("but" if c.ami(e) else "but_contre")
	c.evenement.emit("but", {"equipe": e, "par": marqueur})
	if c.score[e] >= 3 or prolonge:
		c.termine(e)
		return
	c.annonce.emit("But !" if c.ami(e) else "But pour eux", ("Marqué par " + marqueur.nom) if marqueur else "", c.teinte(e))
	fete = 2.6
	remis = false
	c.tirs.clear()
	for a in c.acteurs:
		a.invuln = maxf(a.invuln, 2.8)
		if a.vivant and a.equipe == e: a.anim("victoire")

func _remise() -> void:
	remis = true
	pos = _centre()
	h = 5.0
	seule = 0.0
	touche = -1
	lanceur = null
	for a in c.acteurs:
		if a.fixe: continue
		a.pos = a.depart
		a.vit = Vector2.ZERO
		if a.actes.get("n", "") != "oeuf": a.actes = {}
		a.hauteur = 0.0
		if a.vivant: a.pv = maxf(a.pv, a.pv_max * 0.7)
		if c.visuel and a.vivant: c.fx.retour(a); a.anim("apparition")

func gagnant_au_temps() -> int: return -1 if c.score[0] == c.score[1] else (0 if c.score[0] > c.score[1] else 1)
func annonce_prolongation() -> Array: return ["But en or", "Le prochain but gagne"]
func tension() -> float: return 1.0 if prolonge or c.temps < 30.0 else (0.6 if maxi(c.score[0], c.score[1]) > 0 else 0.0)
func regarder_fin() -> Vector2: return c.arbre2(1 - maxi(0, c.gagnant))
func raison(g: bool) -> String: return "%d à %d" % [c.score[c.reel(0)], c.score[c.reel(1)]] if g else "%d à %d pour eux" % [c.score[c.reel(1)], c.score[c.reel(0)]]

func montre(dt: float) -> void:
	if objet == null: return
	var p := Vector3(pos.x, h, pos.y)
	if porteur: p += Vector3(porteur.decal.x, 0, porteur.decal.y)
	elif c.recule > 0.0: p -= Vector3(vit.x, 0, vit.y) * c.recule
	objet.position = p if dt == 0.0 or objet.position.distance_to(p) > 4.0 else objet.position.lerp(p, 1.0 - exp(-30.0 * dt))
	var v := vit if porteur == null else porteur.vit * 0.0
	if v.length() > 0.1: objet.rotate(Vector3(v.y, 0, -v.x).normalized(), v.length() * dt / R)
	else: objet.rotation = Vector3(0, objet.rotation.y + dt * 0.6, 0) if porteur == null else Vector3(0, porteur.regard, 0)

func haut(hu: HUD) -> void:
	_temps(hu, "but en or" if prolonge else "premier à 3")
	for e in 2: _pastille(hu, e, "noix", str(c.score[c.reel(e)]), enfle[c.reel(e)])

func reperes(hu: HUD) -> void:
	if porteur == c.joueur: hu.fleche(c.arene.arbres[c.reel(1)] + Vector3(0, 1, 0), "arbre", Donnees.ADVERSE, 1.5)
	else: hu.fleche(Vector3(pos.x, 1, pos.y), "noix", Style.OR if porteur == null else c.teinte(porteur.equipe), 1.0)

## Le bot vivant le plus près de son arbre, noix exclue. Avec un humain dans l'équipe aussi.
func _gardien(e: int) -> Acteur:
	var g: Acteur
	for b in c.acteurs:
		if b.equipe != e or not b.vivant or b.fixe or b.ia == null or b == porteur: continue
		if g == null or b.pos.distance_to(c.arbre2(e)) < g.pos.distance_to(c.arbre2(e)) - 0.01: g = b
	return g

func bot(ia: IA) -> bool:
	var a := ia.a
	var leur := c.arbre2(1 - a.equipe)
	var notre := c.arbre2(a.equipe)
	if fete > 0.0:
		ia.va(a.pos + Vector2.from_angle(ia.humeur * TAU + c.ecoule * 2.0), "fete")
		return true
	if porteur == a:
		var d := a.pos.distance_to(leur)
		if d < 6.4 and c.vue(a.pos, leur, 0.35) and ia.ose(0.8):
			ia.geste_vers(leur, 9.0)
			return true
		# menacé : une passe à un copain mieux placé
		if ia.proches > 0 and (a.pv < a.pv_max * 0.45 or ia.proches >= 2):
			for b in c.acteurs:
				if b != a and b.equipe == a.equipe and b.vivant and b.pos.distance_to(a.pos) < 9.0 and b.pos.distance_to(leur) < d + 1.0 and c.vue(a.pos, b.pos, 0.35):
					ia.geste_vers(b.pos + b.vit * 0.4, b.pos.distance_to(a.pos) * 1.05)
					return true
			if d < 13.0 or a.pv < a.pv_max * 0.25:
				ia.geste_vers(leur, 9.0)
				return true
		ia.va(leur, "porter")
		return true
	# un gardien reste devant l'arbre : il ne sort que si la noix approche
	if _gardien(a.equipe) == a and (porteur == null or porteur.equipe != a.equipe or ia.adresse > 0.45):
		var loin := pos.distance_to(notre)
		if porteur and porteur.equipe == a.equipe: loin = 99.0
		if loin > 7.5:
			if ia.cible and ia.cible.pos.distance_to(a.pos) < a.s.portee and a.pos.distance_to(notre) < 9.0: return false
			ia.va(notre.lerp(pos, clampf(4.2 / maxf(1.0, pos.distance_to(notre)), 0.0, 0.5)) + ia.ecart, "garde")
			return true
	if porteur == null:
		var mieux := true
		for b in c.acteurs:
			if b != a and b.equipe == a.equipe and b.vivant and b.pos.distance_to(pos) < a.pos.distance_to(pos) - 0.5: mieux = false
		if mieux or a.pos.distance_to(pos) < 4.0:
			ia.va(pos + vit * 0.35, "ramasser")
			return true
		ia.va(pos + (leur - pos).normalized() * 4.0 + ia.ecart * 2.5, "appui")
		return true
	if porteur.equipe == a.equipe:
		# ouvrir la route au porteur
		if ia.cible and ia.cible.pos.distance_to(porteur.pos) < 9.0: return false
		ia.va(porteur.pos.lerp(leur, 0.3) + ia.ecart * 2.6, "appui")
		return true
	ia.cible = porteur
	ia.va(porteur.pos if porteur.pos.distance_to(a.pos) < porteur.pos.distance_to(notre) else porteur.pos.lerp(notre, 0.5), "defendre")
	return true
