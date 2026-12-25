class_name Acteur extends Node3D
## Un combattant : héros, Sec ou tourelle. La logique est en 2D (x, z), le corps 3D suit.

var c: Combat
var id := ""
var nom := ""
var equipe := 0
var humain := false ## le joueur de ce téléphone
var vrai := false ## quelqu'un tient ce héros, ici ou ailleurs
var fixe := false
var sec := false
var s: Dictionary
var niveau := 1
var habillage := 0
var corps
var ia: RefCounted

var pos := Vector2.ZERO
var vit := Vector2.ZERO
var veut := Vector2.ZERO ## déplacement demandé, longueur 0..1
var regard := 0.0
var rayon := 0.5
var depart := Vector2.ZERO

var pv := 1.0
var pv_max := 1.0
var bouclier := 0.0
var bouclier_t := 0.0
var munitions := 3.0
var delai := 0.0
var charge := 0.0
var gouttes := 0
var vivant := true
var t_retour := 0.0
var invuln := 0.0
var etourdi := 0.0
var lent := 0.0
var lent_f := 1.0
var revele := 0.0
var calme := 0.0 ## temps depuis le dernier coup donné ou reçu
var pousse := Vector2.ZERO
var file: Array = [] ## coups en attente : [dans, Callable]
var actes := {} ## super en cours
var depot_t := 0.0
var hauteur := 0.0
var cache := false
var voile := 1.0
var degats_f := 1.0
var stats := {"degats": 0, "soins": 0, "ko": 0, "morts": 0, "depots": 0, "vols": 0, "supers": 0, "cosses": 0, "buts": 0, "couronnes": 0, "fruits": 0, "tenu": 0.0, "bulles": 0}
var enracine := 0.0
var brule := {} ## t, tic, d, de
var furtif := 0.0
var coup_double := false
var vif := 0.0 ## fruits : temps restant
var fort := 0.0
var passage := 0.0 ## délai avant de reprendre un ressort ou un terrier
var puissance := 0 ## La Brume : graines de force mangées
var couronnes := 0
var bulle := {} ## émote ou réplique au-dessus de la tête : genre, txt, t
var danse := 0.0
var t_bulle := 0.0
var num := 0 ## rang d'arrivée dans la partie, le même sur tous les téléphones
var plus := {} ## état propre à un héros (piles, enchaînement, œuf)
var avant := Vector2.ZERO ## position au pas précédent, pour l'image entre deux pas
var decal := Vector2.ZERO ## écart entre l'image et la simulation (en ligne seulement)
var habitue := "" ## identifiant de l'habitué qui joue ce héros
var serie_ko := 0
var pique := 0.0 ## vient de prendre un coup
var vie_duree := -1.0
var dernier: Acteur
var pas_t := 0.0

func prepare(combat: Combat, ident: String, eq: int, fiche: Dictionary, p: Vector2) -> void:
	c = combat
	id = ident
	equipe = eq
	pos = p
	depart = p
	avant = p
	niveau = fiche.get("niveau", 1)
	habillage = fiche.get("habillage", 0)
	nom = fiche.get("nom", Donnees.nom(id))
	humain = fiche.get("humain", false)
	vrai = humain or fiche.get("vrai", false)
	habitue = fiche.get("habitue", "")
	sec = Donnees.SECS.has(id)
	fixe = id == "rejeton"
	if fixe: s = {"pv": 2200, "vitesse": 0.0, "portee": 6.5, "degats": 420, "cadence": 0.85}
	else: s = Donnees.SECS[id] if sec else Donnees.HEROS[id]
	var f := 1.0 + 0.05 * (niveau - 1)
	degats_f = f * fiche.get("force", 1.0)
	pv_max = roundf(s.pv * f * fiche.get("vie", 1.0))
	pv = pv_max
	rayon = s.get("rayon", 0.5)
	regard = PI / 2 if eq == 0 else -PI / 2
	if c.visuel:
		if fixe:
			corps = Arene.modele("rejeton")
			c.fx.rebond(corps, 0.1, 1.0)
		else:
			corps = Corps.creer(id, habillage)
			corps.contour(couleur())
		add_child(corps)
		position = Vector3(pos.x, 0, pos.y)
		corps.rotation.y = regard if fixe else 0.0

func couleur() -> Color:
	if humain: return Donnees.JOUEUR
	return c.teinte(equipe)

func p3(h := 0.0) -> Vector3: return Vector3(pos.x + decal.x, h + hauteur, pos.y + decal.y)
func ciblable() -> bool: return vivant and invuln <= 0.0 and not actes.get("intouchable", false)
func vitesse_max() -> float:
	var v: float = s.vitesse
	if not sec: v *= 1.0 - 0.022 * gouttes
	if c.mode == "floraison" and c.stades[equipe] >= 2: v *= 1.08
	if lent > 0.0: v *= lent_f
	if vif > 0.0: v *= 1.22
	if plus.has("lune"): v *= 1.2
	if furtif > 0.0: v *= 1.22
	if c.regles: v *= c.regles.vitesse(self)
	if enracine > 0.0: v = 0.0
	return v

## Fait monter une bulle : "emote" (icône) ou "mot" (réplique).
func dit(genre: String, txt: String, d := 2.4) -> void:
	if c.lien: c.lien.bulle(self, genre, txt)
	montre_bulle(genre, txt, d)

func montre_bulle(genre: String, txt: String, d := 2.4) -> void:
	bulle = {"genre": genre, "txt": txt, "t": 0.0, "d": d}
	t_bulle = d
	stats.bulles += 1
	if c.visuel and not cache: Son.jouer("emote" if genre == "emote" else "bulle", p3(), -4.0 if humain else -9.0)
	c.evenement.emit("bulle", {"qui": self, "genre": genre, "txt": txt})

func danser() -> void:
	if c.lien: c.lien.bulle(self, "danse", "")
	danse = 2.2
	anim("emote")

func anim(n: String) -> void:
	if c.visuel and not fixe: corps.jouer(n)

func avancer(dt: float) -> void:
	if not vivant:
		if not sec and not fixe and (c.regles == null or c.regles.revient(self)):
			t_retour -= dt
			if t_retour <= 0.0: c.retour(self)
		return
	if vie_duree > 0.0:
		vie_duree -= dt
		if vie_duree <= 0.0:
			c.tuer(self, null)
			return
	invuln = maxf(0.0, invuln - dt)
	revele = maxf(0.0, revele - dt)
	delai = maxf(0.0, delai - dt)
	lent = maxf(0.0, lent - dt)
	enracine = maxf(0.0, enracine - dt)
	if furtif > 0.0 and furtif <= dt and vivant: c.son("suie_reapparait", p3(), -3.0)
	furtif = maxf(0.0, furtif - dt)
	vif = maxf(0.0, vif - dt)
	fort = maxf(0.0, fort - dt)
	passage = maxf(0.0, passage - dt)
	pique = maxf(0.0, pique - dt)
	danse = maxf(0.0, danse - dt)
	calme += dt
	Bestiaire.passe(c, self, dt)
	if not brule.is_empty():
		brule.t -= dt
		brule.tic -= dt
		if brule.tic <= 0.0:
			brule.tic = 0.5
			var qui: Acteur = brule.de if is_instance_valid(brule.de) else null
			c.blesse(self, brule.d, qui)
			if not vivant: return
		if not brule.is_empty() and brule.t <= 0.0: brule = {}
	if bouclier > 0.0:
		bouclier_t -= dt
		if bouclier_t <= 0.0: bouclier = 0.0
	if not sec and not fixe:
		munitions = minf(3.0, munitions + dt / float(s.recharge))
		if calme > 3.0 and pv < pv_max: pv = minf(pv_max, pv + pv_max * 0.13 * dt)
	if etourdi > 0.0:
		etourdi -= dt
		file.clear()
		veut = Vector2.ZERO
	var i := 0
	while i < file.size():
		file[i][0] -= dt
		if file[i][0] <= 0.0:
			var f: Callable = file[i][1]
			file.remove_at(i)
			f.call()
			if not vivant: return
		else: i += 1
	if not actes.is_empty():
		c.super_avance(self, dt)
		if not vivant: return
	var cible := veut.limit_length(1.0) * vitesse_max()
	if actes.get("fige", false): cible = Vector2.ZERO
	if not actes.get("mene", false):
		vit = vit.move_toward(cible, dt * (34.0 if cible != Vector2.ZERO else 26.0))
		var d := (vit + pousse) * dt
		if d != Vector2.ZERO: pos = c.glisse(pos, d, rayon * 0.9)
	if c.barrages.size(): Bestiaire.repousse(c, self)
	pousse = pousse.move_toward(Vector2.ZERO, dt * 40.0)
	if delai <= 0.0 and vit.length() > 0.4 and actes.is_empty():
		regard = lerp_angle(regard, atan2(vit.x, vit.y), 1.0 - exp(-14.0 * dt))

func montre(dt: float) -> void:
	t_bulle -= dt
	if not bulle.is_empty():
		bulle.t += dt
		if bulle.t > bulle.d: bulle = {}
	position = p3()
	if fixe:
		if vivant: corps.rotation.y = lerp_angle(corps.rotation.y, regard, 1.0 - exp(-12.0 * dt))
		return
	if c.fx.plus: c.fx.plus.montre(self, dt)
	if vivant:
		var al: Array = c.lien.allure(self) if c.lien else [vit, regard]
		var v := Vector3(al[0].x, 0, al[0].y)
		if etourdi > 0.0: v = Vector3.ZERO
		corps.allure(v, al[1])
		if c.arene.herbe(pos) and vit.length() > 1.0:
			pas_t -= dt
			if pas_t <= 0.0:
				pas_t = 0.34
				if humain: Son.jouer("pas_herbe", p3(), -8.0)
	var but := 1.0
	if actes.get("sous_terre", false): but = 0.0
	elif vivant and c.arene.herbe(pos):
		if c.ami(equipe): but = 0.55
		elif cache: but = 0.0
	if furtif > 0.0 and vivant: but = 0.45 if c.ami(equipe) else (0.0 if cache else 0.6)
	voile = move_toward(voile, but, dt * 6.0)
	corps.opacite(voile)
	corps.visible = voile > 0.02 and not (vivant and actes.get("n", "") in FXPlus.PLANQUES)

## Retire des points de vie. Renvoie les dégâts réels.
func encaisse(n: float, de: Acteur) -> float:
	if not ciblable(): return 0.0
	n *= actes.get("resiste", 1.0)
	calme = 0.0
	revele = maxf(revele, 0.6)
	if de and not fixe: dernier = de
	var r := n
	if bouclier > 0.0:
		var a := minf(bouclier, r)
		bouclier -= a
		r -= a
	pv -= r
	pique = 1.6
	danse = 0.0
	if c.visuel:
		if not fixe:
			corps.flash(Color(1, 1, 1), 0.09)
			if n > pv_max * 0.07 and actes.is_empty() and delai <= 0.0: corps.jouer("touche")
		else: c.fx.rebond(corps, 0.86, 1.0)
	return n

func soigne(n: float) -> float:
	if not vivant: return 0.0
	var a := pv
	pv = minf(pv_max, pv + n)
	return pv - a
