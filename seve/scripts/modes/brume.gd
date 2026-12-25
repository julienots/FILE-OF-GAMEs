class_name ModeBrume extends Regles
## La Brume : six héros, une vie, un cercle qui se referme.

var centre := Vector2.ZERO
var rayon := 30.0
var but := 30.0
var mordu := 0.0
var places := {} ## acteur -> place
var restants := 6
var etape := 0
var t_etape := 14.0
var voile: MeshInstance3D
var bord: MeshInstance3D
var _bruit := 0.0
var bonus: Array = []

func etat() -> Array: return super() + ["centre", "rayon", "but", "mordu", "places", "restants", "etape", "t_etape"]
func prepare() -> void:
	var o := c.libre(_centre() + Vector2(c.rng.randf_range(-5, 5), c.rng.randf_range(-3, 3)))
	centre = o
	rayon = c.arene.taille.length() / 2 + 2.0
	but = rayon
	restants = c.acteurs.size()
	for a in c.acteurs:
		a.pv_max = roundf(a.pv_max * 3.5)
		a.pv = a.pv_max
	# des cosses en plus, réparties
	var essais := 0
	while c.cosses.size() < 14 and essais < 400:
		essais += 1
		var p := c.libre(Vector2(c.rng.randf_range(-0.46, 0.46) * c.arene.taille.x, c.rng.randf_range(-0.44, 0.44) * c.arene.taille.y))
		if minf(c.arene.mur(p), c.arene.eau(p)) < 0.8: continue
		if c.cosses.any(func(x): return x.pos.distance_to(p) < 4.0): continue
		if c.acteurs.any(func(x): return x.pos.distance_to(p) < 2.5): continue
		c.ajoute_cosse(Vector3(p.x, 0, p.y))
	if c.visuel:
		voile = c.fx.brume()
		montre(0.0)

func avance(dt: float) -> void:
	t_etape -= dt
	if t_etape <= 0.0:
		etape += 1
		t_etape = 16.0
		but = [30.0, 17.0, 13.0, 9.5, 6.5, 4.0, 2.2, 0.0][mini(etape, 7)]
		c.annonce.emit("La brume avance", "", Color("b9c8ff"))
		c.son("brume_avance")
	rayon = move_toward(rayon, but, dt * (1.5 if etape < 2 else 0.75))
	c.temps = maxf(0.0, c.temps - dt)
	mordu -= dt
	if mordu <= 0.0:
		mordu = 0.5
		for a in c.acteurs.duplicate():
			if a.vivant and not a.fixe and a.pos.distance_to(centre) > rayon and a.invuln <= 0.0:
				var d: float = a.pv_max * (0.045 + 0.012 * etape)
				a.pv -= d
				a.calme = 0.0
				if c.visuel:
					c.fx.nombre(a, d, Color("c9b8ff"))
					if a.humain:
						c.son("brume_brule", a.p3(), -4.0)
						Sauve.vibre(20)
				if a.pv <= 0.0: c.tuer(a, a.dernier if is_instance_valid(a.dernier) and a.dernier and a.dernier.vivant else null)
				if c.phase != "jeu": return

func dehors(p: Vector2, marge := 0.0) -> bool: return p.distance_to(centre) > rayon - marge
func revient(_a: Acteur) -> bool: return false

func sur_ko(a: Acteur, de: Acteur) -> void:
	if a.fixe or places.has(a): return
	places[a] = restants
	restants -= 1
	for i in mini(4, a.puissance + 1): c.pose_fruit("fruit_force", a.pos + Vector2.from_angle(TAU * i / 4.0 + 0.4) * 0.9, true)
	c.son("elimine")
	if a == c.joueur: c.place = places[a]
	# plus aucun vrai joueur debout : la partie s'arrête ici
	if a.vrai and not c.acteurs.any(func(x: Acteur): return x.vrai and x.vivant): abrege(a)
	elif restants <= 1:
		for b in c.acteurs:
			if b.vivant and not b.fixe:
				places[b] = 1
				if c.joueur == b: c.place = 1
				c.son("dernier_debout")
				c.termine(b.equipe)
				return
		c.termine(1)
	elif c.visuel and restants <= 3: c.annonce.emit("Plus que %d" % restants, "", Style.OR)

## Classe les survivants sur la vie qui leur reste, et finit.
func abrege(a: Acteur) -> void:
	var l := c.acteurs.filter(func(x: Acteur): return x.vivant and not x.fixe and not places.has(x))
	l.sort_custom(func(x: Acteur, y: Acteur): return x.pv > y.pv)
	for i in l.size(): places[l[i]] = i + 1
	c.termine(l[0].equipe if l.size() else a.equipe)

func tension() -> float: return clampf((6.0 - restants) / 4.0, 0.0, 1.0)
func regarder_fin() -> Vector2:
	for a in c.acteurs:
		if a.vivant and not a.fixe: return a.pos
	return centre
func raison(g: bool) -> String: return "Dernier debout" if g else "%de sur six" % c.place

func montre(_dt: float) -> void:
	if voile == null: return
	(voile.material_override as ShaderMaterial).set_shader_parameter("centre", centre)
	(voile.material_override as ShaderMaterial).set_shader_parameter("rayon", rayon)

## Tant qu'il reste du monde, on évite de se découvrir pour rien.
func tire_sur(ia: IA, b: Acteur) -> bool:
	var d := b.pos.distance_to(ia.a.pos)
	if etape >= 4 or restants <= 2: return true
	if etape < 2: return d < 3.4 or (d < 5.5 and b.pv < b.pv_max * 0.35) or (ia.a.pique > 0.0 and d < 5.0)
	return ia.a.pique > 0.0 or d < 5.0 or b.pv < b.pv_max * 0.5 or ia.car.audace > 0.8

func haut(h: HUD) -> void:
	var x := h.size.x / 2
	Style.bloc(h, Rect2(x - 96, 12, 192, 62), Color("21564e"), 26, 6, 5, false)
	Style.image(h, "heros", Vector2(x - 56, 41), 42)
	Style.ecrit(h, Vector2(x + 18, 54), "%d debout" % restants, 28, Color.WHITE, 8, null, 1)
	if c.joueur and c.joueur.puissance > 0:
		Style.image(h, "force", Vector2(x + 126, 42), 42)
		Style.ecrit(h, Vector2(x + 150, 54), str(c.joueur.puissance), 32, Color("ffb36a"), 8)
	if c.joueur and c.joueur.vivant and dehors(c.joueur.pos): Style.ecrit(h, Vector2(x, 112), "Sors de la brume !", 32, Color("ff9ab0"), 9, null, 1)

func reperes(h: HUD) -> void:
	if c.joueur and dehors(c.joueur.pos, 1.0): h.fleche(Vector3(centre.x, 0.5, centre.y), "brume", Color("8a7bd8"), 2.0)

func bot(ia: IA) -> bool:
	var a := ia.a
	if dehors(a.pos, 1.4):
		ia.va(c.libre(centre + (a.pos - centre).normalized() * maxf(0.0, minf(rayon, but) * 0.55)), "abri")
		return true
	for f in c.fruits:
		if f.pos.distance_to(a.pos) < 6.0 and not dehors(f.pos, 0.5) and (ia.cible == null or f.pos.distance_to(a.pos) < ia.cible.pos.distance_to(f.pos)):
			ia.va(f.pos, "ramasser")
			return true
	# un duel qui tourne mal tôt dans la partie ne vaut pas la peine : on file
	if etape < 4 and restants > 2 and ia.cible and ia.cible.pos.distance_to(a.pos) < 7.5 and a.pv < a.pv_max * (0.72 - 0.3 * float(ia.car.audace)) and a.pv < ia.cible.pv * 1.15:
		var q := c.libre(a.pos + (a.pos - ia.cible.pos).normalized() * 6.0)
		if not dehors(q, 0.8):
			ia.va(q, "fuir")
			return true
	var fort: bool = ia.cible != null and a.pv * (1.0 + 0.1 * a.puissance) > ia.cible.pv * (0.95 + 0.1 * ia.cible.puissance) * (1.25 - 0.5 * ia.car.audace)
	# au début on s'équipe, on ne se jette pas sur le premier venu
	var pres: float = [1.0, 2.0, 4.5, 6.5, 14.0][mini(etape, 4)] + 3.0 * (float(ia.car.audace) - 0.5) + (3.0 if ia.cible and ia.cible.pv < ia.cible.pv_max * 0.45 else 0.0)
	if ia.cible and fort and ia.cible.pos.distance_to(a.pos) < pres and not dehors(ia.cible.pos, 0.3):
		ia.va(ia.cible.pos, "chasser")
		return true
	var o_m = null
	var dm := 14.0
	for o in c.cosses:
		if o.t <= 0.0 and not dehors(o.pos, 1.5):
			var d: float = o.pos.distance_to(a.pos)
			if ia.cible: d += maxf(0.0, 8.0 - ia.cible.pos.distance_to(o.pos))
			if d < dm: dm = d; o_m = o
	if o_m:
		ia.va(o_m.pos, "cosse")
		return true
	if ia.cible and ia.cible.pos.distance_to(a.pos) < 7.0 and not fort:
		ia.va(c.libre(a.pos + (a.pos - ia.cible.pos).normalized() * 5.0), "fuir")
		return true
	var cache := ia.buisson(centre, maxf(2.0, rayon * 0.8))
	ia.va(cache if cache != Vector2.INF else centre + ia.ecart * minf(4.0, rayon * 0.5), "attendre")
	return true
