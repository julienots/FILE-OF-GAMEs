class_name Lecon extends Node
## Premier contact : bouger, ramasser, verser, tirer, viser, super.
var p: Partie
var c: Combat
var e := 0
var t := 0.0
var cible: Acteur
var repere: MeshInstance3D
var bravo := 0.0

func commence(partie: Partie) -> void:
	p = partie
	c = p.c
	c.t_source = 1e9
	p.hud.montre_tir = false
	p.hud.montre_super = false
	repere = c.fx._forme(6, Donnees.JOUEUR)
	c.fx._taille(repere, Vector2(1.5, 1.5))
	repere.visible = false

func _dit(s: String) -> void:
	if p.hud.aide != s:
		p.hud.aide = s
		p.hud.aide_t = 0.0

func _suite() -> void:
	e += 1
	t = 0.0
	bravo = 0.7
	Son.jouer("goutte_depot", null, 0.0, Son.gamme(e * 2))

func _process(dt: float) -> void:
	if c == null or c.phase != "jeu": return
	if bravo > 0.0:
		bravo -= dt
		_dit("Bien !")
		return
	t += dt
	var j := c.joueur
	c.fx._par(repere, "a", 0.5 + 0.5 * sin(t * 4.0))
	match e:
		0:
			_dit("Pose le pouce gauche et glisse pour courir.\nVa jusqu'au cercle.")
			var but := c.libre(j.depart + Vector2(5, 0))
			repere.visible = true
			repere.position = Vector3(but.x, 0.08, but.y)
			if j.pos.distance_to(but) < 1.6:
				repere.visible = false
				c.lache(c.libre(j.pos + Vector2(3, 0)), 5, Vector2.ZERO, 1.0, 6.0)
				_suite()
		1:
			_dit("C'est de la sève. Passe dessus pour la ramasser.")
			if j.gouttes >= 4: _suite()
			elif t > 4.0 and c.gouttes.is_empty(): c.lache(c.libre(j.pos + Vector2(2, 0)), 3, Vector2.ZERO, 1.0, 6.0)
		2:
			_dit("Ton arbre a soif. Reviens dans son cercle et verse.\nSi tu tombes en route, tu perds tout.")
			if c.score[0] >= 4:
				p.hud.montre_tir = true
				cible = c.ajoute("mousse", 1, {"nom": "Souche"}, c.libre(j.pos + Vector2(6, 0)))
				c.fx.retour(cible)
				_suite()
		3:
			_dit("Un appui bref sur le bouton rouge tire tout seul\nsur le plus proche. Essaie.")
			_tient(j)
			if cible.pv < cible.pv_max * 0.8: _suite()
		4:
			_dit("Maintenant, garde le doigt dessus, vise, relâche.")
			if t < 0.1: cible.pv = cible.pv_max
			_tient(j)
			if p.hud.manche_d.vise: set_meta("vise", true)
			if has_meta("vise") and cible.pv < cible.pv_max * 0.75 and p.hud.manche_d.i < 0:
				p.hud.montre_super = true
				j.charge = 1.0
				c.evenement.emit("super_pret", {})
				_suite()
		5:
			_dit("Tes coups chargent l'éclair. Il est plein : appuie.")
			_tient(j)
			if j.stats.supers > 0: _suite()
			elif j.charge < 1.0: j.charge = 1.0
		6:
			_dit("Voilà. Ramasse, verse, défends, vole leur arbre.\nPremier arbre en fleur : gagné.")
			if t > 3.6:
				_dit("")
				e = 7
				Sauve.p.entraine = true
				Sauve.sauver()
				p.quittee.emit()

## Le mannequin reste à portée et ne meurt pas.
func _tient(j: Acteur) -> void:
	if cible.vivant == false: return
	cible.pv = maxf(cible.pv, cible.pv_max * 0.35)
	cible.calme = 0.0
	if cible.pos.distance_to(j.pos) > 9.0 and t > 2.5:
		t = 0.0
		cible.pos = c.libre(j.pos + Vector2(4.5, 0))
		c.fx.retour(cible)
