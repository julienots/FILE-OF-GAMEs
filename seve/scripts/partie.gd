class_name Partie extends Node
## Une partie complète : présentation, décompte, jeu, pause, final.

signal terminee(r: Dictionary)
signal quittee
var ligne := false ## partie en ligne : rien ne s'arrête, ni la pause ni l'appel qui arrive
var regle: Dictionary
var c: Combat
var hud: HUD
var couche: CanvasLayer
var ecran_pause: Control
var _t := 0.0
var _etape := ""
var _res: Dictionary
var _passe := false
var lecon: Lecon
var _banniere := {}

func demarrer(r: Dictionary) -> void:
	regle = r
	c = Combat.new()
	add_child(c)
	c.prepare(r)
	couche = CanvasLayer.new()
	couche.layer = 5
	add_child(couche)
	hud = HUD.new()
	couche.add_child(hud)
	hud.brancher(c)
	hud.pause.connect(pauser)
	c.fini.connect(_fini)
	c.evenement.connect(_vie)
	hud.montre_bulles = r.mode != "entrainement"
	c.fx.libre_cam = true
	_etape = "presente"
	ligne = r.get("en_ligne", false) and is_instance_valid(Salon.actif)
	if ligne:
		_etape = "attend"
		hud.compte = "…"
		Salon.actif.branche(c).message.connect(_nouvelle)
		Salon.actif.depart.connect(_depart, CONNECT_ONE_SHOT)
	if r.mode in ["nuit", "final"]: Son.musique("nuit" if r.mode == "nuit" else "boss")
	else: Son.liste(["combat_a", "combat_b", "combat_c", "combat_d", "combat_e", "combat_f"])
	Son.preparer(c.acteurs.map(func(a): return a.id))
	Son.tension(0.0)
	Son.ambiance(r.arene)
	if r.has("essai"):
		var es := Essai.new()
		add_child(es)
		es.commence(self)
	elif r.mode == "entrainement":
		lecon = Lecon.new()
		add_child(lecon)
		lecon.commence(self)
	elif Donnees.MODES.has(r.mode) and not ligne: _affiche()
	c.fx.cible_cam = c.arbre2(c.reel(1) if c.mode != "brume" else 1) if c.arene.arbres.size() > 1 else c.arbre2(0) + Vector2(6, 0)
	c.fx.suit(0.0)

func _input(e: InputEvent) -> void:
	if _etape == "presente" and not ligne and _t > 0.4 and (e is InputEventScreenTouch and e.pressed): _passe = true

func _process(dt: float) -> void:
	if c == null: return
	_t += dt
	if ligne and c.lien and not c.lien.hote and _etape in ["presente", "compte"] and c.lien.suite >= 20:
		# l'hôte est déjà parti : on le rattrape
		c.fx.recul_cam = 18.3
		c.fx.libre_cam = false
		_go()
	match _etape:
		"attend":
			if _t > 0.15 and not _dit_charge:
				_dit_charge = true
				if is_instance_valid(Salon.actif): Salon.actif.a_charge()
			hud.compte_t = 1.0
			c.fx.cible_cam = c.joueur.pos
		"presente":
			var d := 3.6 + _long if regle.mode != "entrainement" else 1.6
			var k := clampf(_t / d, 0.0, 1.0)
			k = k * k * (3 - 2 * k)
			var a: Vector2 = Vector2.ZERO if c.mode == "brume" else c.arbre2(c.reel(1)) if c.arene.arbres.size() > 1 else c.arbre2(0) + Vector2(7, -2)
			var b := c.joueur.pos
			c.fx.cible_cam = a.lerp(b, k)
			c.fx.recul_cam = lerpf(16.0, 18.3, k)
			if _t >= d or _passe:
				c.fx.cible_cam = b
				c.fx.recul_cam = 18.3
				c.fx.libre_cam = false
				_etape = "compte"
				_t = 0.0
				_n = 4
				for x in c.acteurs:
					if not x.fixe and x != c.boss: x.anim("apparition")
		"compte":
			if regle.mode == "entrainement": _go()
			else:
				var n := 3 - int(_t / 0.75)
				if n < _n and n > 0:
					_n = n
					hud.compte = str(n)
					hud.compte_t = 0.0
					Son.jouer("compte")
				if n <= 0: _go()
		"jeu":
			if hud.compte != "" and _t > 0.8: hud.compte = ""
			if c.regles: Son.tension(c.regles.tension())
			elif regle.mode == "floraison":
				var x := maxf(float(c.score[0]), float(c.score[1])) / c.objectif
				Son.tension(1.0 if c.crue or c.derniere else clampf((x - 0.55) * 2.5, 0.0, 0.8))
			elif regle.mode == "nuit": Son.tension(clampf(1.2 - c.chene_pv / c.chene_max, 0.0, 1.0))
		"final":
			var b: bool = _res.gagnant == 0
			_adieux()
			var but := c.regles.regarder_fin() if c.regles else c.arbre2(maxi(0, c.gagnant)) if c.mode == "floraison" else (c.boss.pos if c.mode == "final" else c.arbre2(0))
			c.fx.cible_cam = c.fx.cible_cam.lerp(but + Vector2(0, -1.5), 1.0 - exp(-3.0 * dt))
			c.fx.recul_cam = lerpf(c.fx.recul_cam, 14.5, 1.0 - exp(-1.6 * dt))
			if _t > 0.9 and _banniere.is_empty():
				_banniere = {"t": 0.0}
				var v := Banniere.new()
				v.texte = "Victoire !" if b else ("%de place" % c.place if c.mode == "brume" and c.place > 1 else "Défaite")
				v.sous = _raison()
				v.col = Style.OR if b else Color("9fb4c4")
				couche.add_child(v)
				Son.musique(("final" if c.mode == "final" else "victoire") if b else "defaite", 0.25)
				Sauve.vibre(60 if b else 25)
			if _t > (5.2 if c.mode != "final" else 7.0):
				_etape = "fini"
				terminee.emit(_res)

var _dit_charge := false
func _depart() -> void:
	if _etape != "attend": return
	hud.compte = ""
	_t = 0.0
	_etape = "presente"
	if regle.get("retour", false) or c.lien and c.lien.suite > 60:
		c.fx.recul_cam = 18.3
		c.fx.libre_cam = false
		c.phase = "jeu"
		_go()
	else: _affiche()

## Des nouvelles du réseau, dites au joueur sans l'interrompre.
func _nouvelle(qui: int, quoi: String) -> void:
	if qui < 0:
		hud.avis("La liaison est tombée : %s. La partie se finit avec des habitués." % quoi, true)
		Son.jouer("lien_perdu")
		if is_instance_valid(Salon.actif): Salon.actif.plus_d_hote()
		_depart() # tombée pendant qu'on attendait tout le monde : on joue quand même
		return
	var a := c.acteurs[qui] if qui < c.acteurs.size() else null
	if a == null or a == c.joueur: return
	hud.avis("%s a décroché, un habitué prend sa place" % a.nom if quoi == "parti" else "%s est de retour" % a.nom, quoi == "parti")
	Son.jouer("joueur_part" if quoi == "parti" else "joueur_arrive", null, -4.0)

var _n := 4

func _go() -> void:
	_etape = "jeu"
	_t = 0.0
	c.phase = "jeu"
	hud.actif = true
	if regle.mode != "entrainement":
		hud.compte = Donnees.MODES[regle.mode].debut if Donnees.MODES.has(regle.mode) else "À boire !"
		hud.compte_t = 0.0
		Son.jouer("partez")

## Nom du mode et règle du jeu pendant le survol. La règle reste plus longtemps les premières fois.
var _carte: Dessin
var _long := 0.0
func _affiche() -> void:
	var m: Dictionary = Donnees.MODES[regle.mode]
	var neuf: bool = Sauve.p.vus.count(regle.mode) < 2 and not regle.has("chapitre")
	if neuf:
		Sauve.p.vus.append(regle.mode)
		_long = 2.2
	_carte = Dessin.new()
	_carte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_carte.anime = true
	var x := {"sort": -1.0}
	_carte.f = func(d: Control):
		var t: float = d.get("t")
		if _etape != "presente" and x.sort < 0.0: x.sort = t
		var a := clampf(t / 0.3, 0.0, 1.0) * (1.0 if x.sort < 0.0 else clampf(1.0 - (t - x.sort) / 0.25, 0.0, 1.0))
		if a <= 0.0:
			if x.sort >= 0.0: d.queue_free()
			return
		d.modulate.a = a
		var s := d.size
		var y := s.y * (0.36 if neuf else 0.42) + 30.0 * (1.0 - a)
		for k in 2: d.draw_texture_rect(FX.tex("doux"), Rect2(s.x / 2 - 900, y - 300, 1800, 700), false, Color(0.02, 0.1, 0.09, 0.62))
		Style.image(d, m.icone, Vector2(s.x / 2, y - 76), 128.0 * (1.0 + 0.25 * exp(-6.0 * t) * cos(14.0 * t)))
		Style.ecrit(d, Vector2(s.x / 2, y + 50), m.nom, 66, Style.CREME, 18, null, 1)
		Style.ecrit(d, Vector2(s.x / 2, y + 88), Donnees.ARENES[regle.arene].nom, 27, Style.OR, 7, Style.gras(), 1)
		if neuf:
			var l := _coupe(m.txt, 30, 900.0)
			for i in l.size(): Style.ecrit(d, Vector2(s.x / 2, y + 146 + i * 38), l[i], 30, Color.WHITE, 8, Style.gras(), 1)
	couche.add_child(_carte)

static func _coupe(t: String, taille: int, l: float) -> Array:
	var r: Array = [""]
	for m in t.split(" "):
		var q: String = m if r[-1] == "" else r[-1] + " " + m
		if Style.largeur(q, taille, Style.gras()) > l: r.append(m)
		else: r[-1] = q
	return r

var _saluts: Array = []
## Après le coup de sifflet, chacun dit son mot.
func _adieux() -> void:
	for i in range(_saluts.size() - 1, -1, -1):
		if _t > float(_saluts[i][0]):
			var a: Acteur = _saluts[i][1]
			_saluts.remove_at(i)
			if is_instance_valid(a) and a.vivant and a.ia is IA: a.ia._dit("gagne" if a.equipe == c.gagnant else "perdu")

## Les bots réagissent aux grands moments.
func _vie(n: String, i: Dictionary) -> void:
	if n == "but":
		for a in c.acteurs:
			if a.ia is IA and a.vivant: a.ia.reagit("but" if a.equipe == i.equipe else "mort", 0.45 if a.equipe == i.equipe else 0.2)
	elif n == "stade" and c.ami(i.equipe):
		for a in c.acteurs:
			if a.ia is IA and a.vivant and c.ami(a.equipe): a.ia.reagit("bravo", 0.25)

func _raison() -> String:
	if c.regles: return c.regles.raison(_res.gagnant == 0)
	match c.mode:
		"floraison":
			if _res.gagnant == 0: return "Ton arbre est en fleur" if c.score[c.camp] >= c.objectif else "Ton arbre est le plus grand"
			return "Leur arbre a fleuri le premier" if c.score[1 - c.camp] >= c.objectif else "Leur arbre est le plus grand"
		"nuit": return "Le chêne a tenu" if _res.gagnant == 0 else "Le chêne est tombé à la vague %d" % c.vague
		"final": return "Il a bu" if _res.gagnant == 0 else "Il a encore soif"
	return ""

func _fini(r: Dictionary) -> void:
	if ecran_pause: reprendre()
	_res = r
	_etape = "final"
	_t = 0.0
	hud.relache_tout()
	hud.actif = false
	hud.compte = ""
	hud.annonces.clear()
	for a in c.acteurs:
		if a.ia is IA and randf() < 0.6: _saluts.append([randf_range(0.7, 3.2), a])
	c.fx.cache_visee()
	c.fx.libre_cam = true
	c.lent_visuel = 0.35
	Son.tension(0.0)

func pauser() -> void:
	if ecran_pause or _etape in ["final", "fini", ""] or _etape == "attend" and _t < 4.0: return
	Son.jouer("ui_onglet")
	hud.relache_tout()
	if not ligne:
		get_tree().paused = true
		Son.etouffer(true)
	ecran_pause = Control.new()
	ecran_pause.process_mode = Node.PROCESS_MODE_ALWAYS
	ecran_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	couche.add_child(ecran_pause)
	var v := get_viewport().get_visible_rect().size
	var f := ColorRect.new()
	f.color = Color(0.02, 0.09, 0.09, 0.62)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ecran_pause.add_child(f)
	var p := Cadre.neuf(Rect2(v.x / 2 - 290, v.y / 2 - 240, 580, 470), Color("1d4a43"), "Pause" if not ligne else "La partie continue")
	ecran_pause.add_child(p)
	var y := 90.0
	for x in [["musique", "Musique"], ["effets", "Effets"]]:
		p.add_child(Curseur.neuf(x[1], Rect2(50, y, 480, 60), Sauve.p.reglages[x[0]], func(k: float):
			Sauve.p.reglages[x[0]] = k
			Son.volumes(Sauve.p.reglages.musique, Sauve.p.reglages.effets)))
		y += 70
	p.add_child(Galet.neuf("Reprendre", "jouer", Style.VERT, Rect2(70, 250, 440, 84), reprendre, 34))
	p.add_child(Galet.neuf({"entrainement": "Finir l'essai" if regle.has("essai") else "Passer la leçon", "nuit": "Abandonner" if regle.has("chapitre") or ligne else "Terminer"}.get(regle.mode, "Abandonner"), "", Color("b8574a"), Rect2(130, 352, 320, 66), func():
		reprendre()
		quittee.emit(), 26))

## Plus rien ne répond : la partie va être rangée.
func fermer() -> void:
	_etape = "fini"
	c.phase = "fin"
	hud.relache_tout()
	hud.actif = false

func reprendre() -> void:
	get_tree().paused = false
	Son.etouffer(false)
	Sauve.sauver()
	if ecran_pause:
		ecran_pause.queue_free()
		ecran_pause = null

func _notification(n: int) -> void:
	if ligne: return
	if n == NOTIFICATION_APPLICATION_PAUSED or n == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if OS.has_feature("mobile") and is_inside_tree() and _etape in ["jeu", "compte", "presente"]: pauser()

func retour_android() -> void:
	if ecran_pause: reprendre()
	else: pauser()
