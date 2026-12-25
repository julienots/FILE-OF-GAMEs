class_name HUD extends Control
## Commandes à deux pouces, barres de vie, score. Tout est dessiné ici en un seul passage.

signal pause
var c: Combat
var actif := false
var manche_g := {"i": -1, "o": Vector2.ZERO, "p": Vector2.ZERO}
var manche_d := {"i": -1, "o": Vector2.ZERO, "p": Vector2.ZERO, "vise": false}
var manche_s := {"i": -1, "o": Vector2.ZERO, "p": Vector2.ZERO, "vise": false}
const RAY := 92.0
var annonces: Array = []
var journal: Array = []
var compte := ""
var compte_t := 0.0
var temps := 0.0
var alerte := 0.0
var super_t := 0.0
var saut := [0.0, 0.0]
var vu := [0.0, 0.0]
var marge := Vector2.ZERO
var aide := "" ## consigne d'entraînement
var aide_t := 0.0
var alpha := 0.0
var clavier := false
var gaucher := false
var montre_tir := true
var montre_super := true
var roue := 0.0 ## ouverture de la roue des bulles, 0..1
var roue_ouverte := false
var repos_bulle := 0.0
var montre_bulles := true

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	gaucher = Sauve.p.reglages.gaucher
	get_viewport().size_changed.connect(_marges)
	_marges()

func _marges() -> void:
	var e := DisplayServer.window_get_size()
	var s := DisplayServer.get_display_safe_area()
	var v := get_viewport_rect().size
	marge = Vector2.ZERO
	if OS.has_feature("mobile") and e.x > 0:
		marge.x = maxf(0.0, s.position.x) * v.x / e.x
		marge.y = maxf(0.0, e.x - s.end.x) * v.x / e.x

func brancher(combat: Combat) -> void:
	c = combat
	c.annonce.connect(func(t: String, s: String, col: Color): annonces.append({"t": 0.0, "txt": t, "sous": s, "c": col}))
	c.evenement.connect(_evt)

var _avis: Array = [] ## nouvelles du réseau : [texte, temps, grave]
func avis(t: String, grave := false) -> void:
	_avis.append([t, 0.0, grave])
	if _avis.size() > 3: _avis.pop_front()

func _reseau() -> void:
	var y := 132.0
	for n: Array in _avis:
		var a := clampf(n[1] * 6.0, 0.0, 1.0) * clampf((4.2 - n[1]) * 3.0, 0.0, 1.0)
		var l := Style.largeur(n[0], 22, Style.gras()) + 56
		var r := Rect2(size.x / 2 - l / 2, y - 12 * (1.0 - a), l, 42)
		Style.bloc(self, r, Color(Color("7a3d34") if n[2] else Color("1d4a43"), 0.92 * a), 21, 0, 6, false)
		Style.ecrit(self, Vector2(size.x / 2, r.position.y + 29), n[0], 22, Color(Style.CREME, a), 0, Style.gras(), 1)
		y += 48
	if c.lien and c.lien.attend:
		var o := Vector2(size.x / 2, size.y * 0.4)
		for i in 3: draw_circle(o + Vector2((i - 1) * 30, 0), 9.0 + 4.0 * sin(temps * 7.0 - i), Color(Style.OR, 0.95))
		Style.ecrit(self, o + Vector2(0, 56), "On rattrape le fil", 28, Color.WHITE, 8, Style.gras(), 1)

func _evt(n: String, i: Dictionary) -> void:
	match n:
		"ko":
			var a: Acteur = i.qui
			var b: Acteur = i.par
			if not a.sec and not a.fixe:
				journal.append({"t": 0.0, "a": b.nom if b else "", "ca": _coul(b) if b else Color.WHITE, "b": a.nom, "cb": _coul(a)})
				if journal.size() > 4: journal.pop_front()
			if a == c.joueur: _lacher()
		"arbre_touche": alerte = 1.0
		"super_pret": super_t = 1.0
		"stade": saut[c.cote(i.equipe)] = 1.0

func _coul(a: Acteur) -> Color:
	return a.couleur()

func _lacher() -> void:
	manche_d.i = -1
	manche_s.i = -1
	if c and c.fx: c.fx.cache_visee()

func relache_tout() -> void:
	_lacher()
	manche_g.i = -1
	if c: c.pousse(Vector2.ZERO)

const ARRETE := ["tunnel", "nuee", "toupie"] ## supers qu'un deuxième appui finit plus tôt

func _m(x: float) -> float: return size.x - x if gaucher else x
func centre_tir() -> Vector2: return Vector2(_m(size.x - 185 - marge.y), size.y - 175)
func centre_super() -> Vector2: return Vector2(_m(size.x - 365 - marge.y), size.y - 105)
func centre_dep() -> Vector2: return Vector2(_m(210 + marge.x), size.y - 185)
func rect_pause() -> Rect2: return Rect2(size.x - 84 - marge.y, 18, 64, 60)

func rect_bulle() -> Rect2: return Rect2(size.x - 84 - marge.y, 92, 64, 60)
func _place_roue(i: int) -> Vector2:
	return rect_bulle().get_center() + Vector2(-104.0 - 92.0 * (i % 3), -4.0 + 96.0 * (i / 3))

func _touche_roue(p: Vector2) -> bool:
	if roue_ouverte:
		roue_ouverte = false
		for i in Sauve.p.roue.size():
			if _place_roue(i).distance_to(p) < 46.0:
				envoie(Sauve.p.roue[i])
				return true
		return rect_bulle().grow(12).has_point(p)
	if rect_bulle().grow(12).has_point(p):
		roue_ouverte = true
		Son.jouer("ui_onglet", null, -6.0)
		return true
	return false

func envoie(id: String) -> void:
	var j := c.joueur
	if j == null or repos_bulle > 0.0: return
	repos_bulle = 1.6
	j.dit("emote", id)
	Sauve.vibre(10)
	if id == "danse" and j.vivant and j.actes.is_empty(): j.danser()
	for a in c.acteurs:
		if a.ia is IA: a.ia.entend(j, id)

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or c == null: return
	if e is InputEventScreenTouch:
		var p := _local(e.position)
		if e.pressed:
			if rect_pause().grow(14).has_point(p) and c.phase != "fin":
				get_viewport().set_input_as_handled()
				pause.emit()
				return
			if montre_bulles and c.phase != "intro" and _touche_roue(p):
				get_viewport().set_input_as_handled()
				return
			if not actif:
				# le pouce posé pendant le décompte servira au départ
				if c.phase != "fin": _pouce(e.index, p)
				return
			if c.fx.suivi and not c.joueur.vivant:
				c.fx.change_suivi()
				return
			if montre_super and manche_s.i < 0 and p.distance_to(centre_super()) < 80.0:
				if c.joueur.actes.get("n", "") in ARRETE and float(c.joueur.actes.t) > 0.4: c.sort_du_super(c.joueur)
				elif c.joueur.charge >= 1.0: manche_s = {"i": e.index, "o": centre_super(), "p": p, "vise": false}
				return
			var droite := (p.x > size.x * 0.52) != gaucher
			if droite and montre_tir and manche_d.i < 0: manche_d = {"i": e.index, "o": p if p.distance_to(centre_tir()) > 130.0 else centre_tir(), "p": p, "vise": false}
			else: _pouce(e.index, p)
		else: _leve(e.index)
	elif e is InputEventScreenDrag:
		var p := _local(e.position)
		if manche_g.i < 0 and e.index != manche_d.i and e.index != manche_s.i and c.phase != "fin": _pouce(e.index, p)
		if e.index == manche_g.i:
			manche_g.p = p
			var d: Vector2 = p - manche_g.o
			if d.length() > RAY * 1.25: manche_g.o = p - d.normalized() * RAY * 1.25
		for m: Dictionary in [manche_d, manche_s]:
			if e.index == m.i:
				m.p = p
				if (p - m.o).length() > RAY * 0.3: m.vise = true

func _pouce(i: int, p: Vector2) -> void:
	if manche_g.i < 0 and (p.x > size.x * 0.52) == gaucher: manche_g = {"i": i, "o": p, "p": p}

func _local(p: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * p

func _leve(i: int) -> void:
	if i == manche_g.i: manche_g.i = -1
	if i == manche_d.i:
		var d: Vector2 = manche_d.p - manche_d.o
		manche_d.i = -1
		c.fx.cache_visee()
		if not actif: return
		if manche_d.vise:
			if d.length() > RAY * 0.3: _tire(d.normalized(), _dist(d, false))
		else: auto(false)
	if i == manche_s.i:
		var d: Vector2 = manche_s.p - manche_s.o
		manche_s.i = -1
		c.fx.cache_visee()
		if not actif: return
		if manche_s.vise:
			if d.length() > RAY * 0.3: c.lance_super(c.joueur, d.normalized(), _dist(d, true))
		else: auto(true)

func _dist(d: Vector2, sup: bool) -> float:
	var portee: float = (Donnees.HEROS[Bestiaire.modele(c, c.joueur)] if c.joueur.s.super == "copie" else c.joueur.s).super_portee if sup else c.joueur.s.portee
	if not sup and c.regles and not c.regles.peut_tirer(c.joueur): portee = 9.0
	return portee * clampf((d.length() / RAY - 0.2) / 0.8, 0.12, 1.0)

func _munitions() -> float: return c.lien.munitions(c.joueur) if c.lien else c.joueur.munitions

func _tire(dir: Vector2, dist: float) -> void:
	if c.joueur.vivant and _munitions() < 1.0 and (c.regles == null or c.regles.peut_tirer(c.joueur)):
		Son.jouer("sans_munition")
		return
	c.attaque(c.joueur, dir, dist)

## Tir automatique : le plus proche, puis l'arbre adverse, puis une cosse.
func auto(sup: bool) -> void:
	var j := c.joueur
	if j == null or not j.vivant: return
	var portee: float = j.s.super_portee if sup else j.s.portee
	if not sup and c.regles and not c.regles.peut_tirer(j):
		_lance_objet(j)
		return
	var sj: Dictionary = Donnees.HEROS[Bestiaire.modele(c, j)] if sup and j.s.super == "copie" else j.s
	if sup: portee = sj.super_portee
	var cloche: bool = j.s.genre in Combat.LOBES or j.s.genre in Bestiaire.PASSE_MURS if not sup else sj.super in Combat.SUPERS_LOBES
	var b: Acteur = null
	var dm := portee + 0.8
	if sup and sj.super in ["tunnel", "boule", "ruee", "ombre", "toupie", "nuee", "lune", "express"]: dm = 9.0
	for a in c.ennemis(j.equipe):
		if not c.visible_pour(a, j.equipe) or not a.ciblable(): continue
		var d := a.pos.distance_to(j.pos) - a.rayon
		if d < dm and (cloche or c.vue(j.pos, a.pos, 0.05)):
			dm = d
			b = a
	var but := Vector2.INF
	if j.id == "luce" and not sup and b == null:
		for a in c.acteurs:
			if a.equipe == j.equipe and a != j and a.vivant and not a.fixe and a.pv < a.pv_max * 0.9 and a.pos.distance_to(j.pos) < portee: but = a.pos
	if b:
		var t := b.pos.distance_to(j.pos) / maxf(8.0, j.s.v) + float(j.s.delai) + (0.25 if cloche else 0.0)
		if c.lien: t += minf(0.3, c.lien.aller_retour() + 0.05) # le coup part un peu plus tard chez l'hôte
		but = b.pos + b.vit * t * 0.75
	elif but == Vector2.INF and c.mode == "floraison" and c.arbre2(1 - j.equipe).distance_to(j.pos) < portee + 1.4: but = c.arbre2(1 - j.equipe)
	elif but == Vector2.INF:
		var dc := portee
		for o in c.cosses:
			if o.t <= 0.0 and o.pos.distance_to(j.pos) < dc:
				dc = o.pos.distance_to(j.pos)
				but = o.pos
	var dir := (but - j.pos) if but != Vector2.INF else Vector2(sin(j.regard), cos(j.regard))
	var dist := dir.length() if but != Vector2.INF else portee
	if sup: c.lance_super(j, dir, dist)
	else: _tire(dir.normalized(), dist)

## Appui bref en portant la noix : vers l'arbre s'il est à portée, sinon au copain le mieux placé, sinon devant.
func _lance_objet(j: Acteur) -> void:
	var leur := c.arbre2(1 - j.equipe)
	var but := Vector2.INF
	if leur.distance_to(j.pos) < 9.5: but = leur
	else:
		for a in c.acteurs:
			if a != j and a.equipe == j.equipe and a.vivant and a.pos.distance_to(j.pos) < 9.0 and a.pos.distance_to(leur) < j.pos.distance_to(leur) and c.vue(j.pos, a.pos, 0.3): but = a.pos + a.vit * 0.4
	var dir := (but - j.pos) if but != Vector2.INF else Vector2(sin(j.regard), cos(j.regard)) * 6.0
	c.attaque(j, dir, dir.length())

func _process(dt: float) -> void:
	temps += dt
	alpha = move_toward(alpha, 1.0 if actif else 0.0, dt * 4.0)
	alerte = maxf(0.0, alerte - dt * 0.8)
	super_t = maxf(0.0, super_t - dt * 1.5)
	aide_t += dt
	repos_bulle = maxf(0.0, repos_bulle - dt)
	roue = move_toward(roue, 1.0 if roue_ouverte else 0.0, dt * 7.0)
	for e in 2:
		saut[e] = maxf(0.0, saut[e] - dt * 1.4)
		if c and c.regles == null: vu[e] = lerpf(vu[e], float(c.score[c.reel(e)]) / c.objectif, 1.0 - exp(-7.0 * dt))
	if annonces.size():
		annonces[0].t += dt * (1.0 if annonces.size() == 1 else 1.7)
		if annonces[0].t > 2.3: annonces.pop_front()
	for i in range(journal.size() - 1, -1, -1):
		journal[i].t += dt
		if journal[i].t > 4.5: journal.remove_at(i)
	compte_t += dt
	for i in range(_avis.size() - 1, -1, -1):
		_avis[i][1] += dt
		if _avis[i][1] > 4.2: _avis.remove_at(i)
	if c and c.joueur and actif:
		var j := c.joueur
		var v := Vector2.ZERO
		if manche_g.i >= 0:
			v = (manche_g.p - manche_g.o) / RAY
			v = Vector2.ZERO if v.length() < 0.14 else v.normalized() * clampf(v.length() * 1.15, 0.35, 1.0)
		if OS.has_feature("pc"): v = _clavier(v)
		c.pousse(v if j.vivant else Vector2.ZERO)
		if manche_s.i >= 0 and manche_s.vise: _montre(manche_s, true)
		elif manche_d.i >= 0 and manche_d.vise: _montre(manche_d, false)
		else: c.fx.cache_visee()
	queue_redraw()

func _clavier(v: Vector2) -> Vector2:
	var k := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	return k.normalized() if k != Vector2.ZERO else v

func _unhandled_key_input(e: InputEvent) -> void:
	if not actif or not e.is_pressed() or e.is_echo(): return
	if e.keycode == KEY_SPACE: auto(false)
	elif e.keycode == KEY_E: auto(true)

func _montre(m: Dictionary, sup: bool) -> void:
	var d: Vector2 = m.p - m.o
	if d.length() < RAY * 0.3 or not c.joueur.vivant: c.fx.cache_visee()
	else: c.fx.montre_visee(c.joueur, d.normalized(), _dist(d, sup), sup)

# ------------------------------------------------------------ dessin

func ecran(p: Vector3) -> Vector2:
	return c.fx.cam.unproject_position(p)

func _draw() -> void:
	if c == null or c.fx == null: return
	if c.phase != "intro" or actif: _acteurs()
	_nombres()
	_bulles()
	if alpha > 0.01:
		_reperes()
		_commandes()
	_haut()
	_journal()
	_annonces()
	_reseau()
	if compte != "":
		var k := minf(1.0, compte_t / 0.18)
		Style.anime(self, Vector2(size.x / 2, size.y * 0.5), lerpf(1.64, 1.0, k), compte, 140, Style.OR if compte.length() > 1 else Color.WHITE, 26, null, 1)
	if aide != "": _aide()

func _acteurs() -> void:
	for a in c.acteurs:
		if not a.vivant or a.actes.get("sous_terre", false) and not c.ami(a.equipe) or a.voile < 0.3 and not c.ami(a.equipe): continue
		if c.phase == "fin": continue
		var h: float = (a.corps.hauteur if a.corps is Corps else 1.0) + 0.45
		var p := ecran(a.p3(h))
		if p.x < -80 or p.x > size.x + 80 or p.y < -40 or p.y > size.y + 60: continue
		var l := 84.0 if not a.sec else (56.0 if a.rayon < 0.8 else 120.0)
		var e := 10.0 if a.humain else 8.0
		if a == c.boss and c.mode == "final": continue
		var col := Color("6fe04a") if a.humain else c.teinte(a.equipe)
		var r := Rect2(p.x - l / 2, p.y - e, l, e)
		Style.barre(self, r, a.pv / a.pv_max, col)
		if a.bouclier > 0.0: Style.barre(self, Rect2(r.position + Vector2(0, -7), Vector2(l * minf(1.0, a.bouclier / (a.pv_max * 0.42)), 4)), 1.0, Color("d8ff8a"), Color.TRANSPARENT, 0.0)
		if not a.sec and not a.fixe:
			Style.ecrit(self, p + Vector2(0, -e - 8), a.nom, 17, Color.WHITE if not a.humain else Donnees.JOUEUR, 5, Style.gras(), 1)
			if a.vrai and not a.humain and c.lien: Style.image(self, "enligne", p + Vector2(Style.largeur(a.nom, 17, Style.gras()) / 2 + 14, -e - 14), 18)
			if a.humain:
				for i in 3:
					var k := clampf(_munitions() - i, 0.0, 1.0)
					Style.barre(self, Rect2(p.x - l / 2 + i * (l + 4) / 3.0, p.y + 5, (l - 8) / 3.0, 6), k, Color("ffb02e") if k >= 1.0 else Color("a8743a"), Color(0.05, 0.12, 0.12, 0.85), 2.0)
			if a.gouttes > 0:
				var q := p + Vector2(l / 2 + 20, -4)
				Style.image(self, "goutte", q, 30)
				Style.ecrit(self, q + Vector2(9, 15), str(a.gouttes), 21, Color.WHITE if a.gouttes < Donnees.PORTAGE else Style.OR, 6)
			if a.charge >= 1.0 and not a.humain: Style.image(self, "eclair", p + Vector2(-l / 2 - 14, -4), 20)
		if a.etourdi > 0.0:
			for i in 3:
				var an := temps * 5.0 + i * TAU / 3
				draw_texture_rect(FX.tex("etoile"), Rect2(p + Vector2(cos(an) * 30 - 11, sin(an) * 9 - 8), Vector2(22, 22)), false, Color("ffe45a"))

func _bulles() -> void:
	for a in c.acteurs:
		if a.bulle.is_empty() or a.voile < 0.3 and not c.ami(a.equipe): continue
		var h: float = (a.corps.hauteur if a.corps is Corps else 1.0) + 0.45
		var p := ecran(a.p3(h)) + Vector2(0, -46 if c.phase != "fin" else -10)
		if p.x < -60 or p.x > size.x + 60 or p.y < 0 or p.y > size.y + 40: continue
		var t: float = a.bulle.t
		var k := (1.0 + 0.45 * exp(-9.0 * t) * cos(20.0 * t)) * minf(1.0, t / 0.07) * clampf((a.bulle.d - t) / 0.16, 0.0, 1.0)
		if k < 0.03: continue
		draw_set_transform(p, 0.05 * sin(temps * 5.0 + a.pos.x) if a.bulle.genre == "emote" else 0.0, Vector2.ONE * k)
		var mot: bool = a.bulle.genre == "mot"
		var l := Style.largeur(a.bulle.txt, 21, Style.gras()) + 34 if mot else 84.0
		var ht := 44.0 if mot else 80.0
		var fond := Color("fffaf0") if c.ami(a.equipe) or c.mode == "brume" else Color("ffe9e4")
		draw_colored_polygon(PackedVector2Array([Vector2(-11, -13), Vector2(12, -13), Vector2(1, 5)]), Style.ENCRE)
		Style.bloc(self, Rect2(-l / 2 - 3, -ht - 13, l + 6, ht + 6), Style.ENCRE, 24, 0, 3, false)
		Style.bloc(self, Rect2(-l / 2, -ht - 10, l, ht), fond, 22, 0, 3, false)
		draw_colored_polygon(PackedVector2Array([Vector2(-7, -13), Vector2(8, -13), Vector2(1, -2)]), fond)
		if mot: Style.ecrit(self, Vector2(0, -ht / 2 - 3), a.bulle.txt, 21, Style.ENCRE, 0, Style.gras(), 1)
		else: Style.image(self, "e_" + a.bulle.txt, Vector2(0, -ht / 2 - 10), 64)
	draw_set_transform(Vector2.ZERO)

func _roue() -> void:
	var r := rect_bulle()
	Style.bloc(self, r, Color("21564e") if repos_bulle <= 0.0 else Color("47615d"), 22, 6, 4, false)
	Style.image(self, "bulle", r.get_center() + Vector2(0, -3), 38)
	if roue < 0.02: return
	for i in Sauve.p.roue.size():
		var q := r.get_center().lerp(_place_roue(i), 1.0 - pow(1.0 - roue, 3.0))
		draw_circle(q + Vector2(0, 4), 41 * roue, Color(0, 0.05, 0.05, 0.35))
		draw_circle(q, 40 * roue, Color(Style.ENCRE, 0.9))
		draw_circle(q, 35 * roue, Color("fffaf0"))
		Style.image(self, "e_" + Sauve.p.roue[i], q, 54 * roue)

func _nombres() -> void:
	for n in c.fx.nombres:
		var k: float = n.t / 0.85
		var p := ecran(n.p) + Vector2(n.dx * 46, -62.0 * (1.0 - pow(1.0 - k, 2.5)))
		var t := (24 + minf(12.0, n.v / 130.0)) * (1.35 - 0.35 * minf(1.0, n.t / 0.1)) / 30.0
		var col: Color = n.c
		col.a = 1.0 - maxf(0.0, (k - 0.6) / 0.4)
		Style.anime(self, p, t, str(int(n.v)), 30, col, 7, null, 1, Color(Style.ENCRE, col.a))

func fleche(p: Vector3, ic: String, col: Color, fort: float) -> void:
	var cam := c.fx.cam
	var q := ecran(p)
	if cam.is_position_behind(p): q = size - q
	var r := Rect2(Vector2(90 + marge.x, 120), size - Vector2(180 + marge.x + marge.y, 210))
	if r.has_point(q): return
	var o := size / 2
	var d := q - o
	var k := minf((r.size.x / 2) / maxf(1.0, absf(d.x)), (r.size.y / 2) / maxf(1.0, absf(d.y)))
	var f := o + d * k
	var n := d.normalized()
	var t := 26.0 + 3.0 * sin(temps * 6.0) * fort
	draw_circle(f, t + 4, Color(Style.ENCRE, 0.75))
	draw_circle(f, t, Color(col, 0.95))
	var l := PackedVector2Array([f + n * (t + 20), f + n * (t + 1) + n.orthogonal() * 13, f + n * (t + 1) - n.orthogonal() * 13])
	draw_colored_polygon(l, col)
	Style.image(self, ic, f, 34)

func _reperes() -> void:
	var j := c.joueur
	if j == null or not j.vivant: return
	if c.mode == "floraison":
		if j.gouttes > 0: fleche(c.arene.arbres[c.camp] + Vector3(0, 1, 0), "arbre", Donnees.ALLIE, 1.0)
		elif alerte > 0.0: fleche(c.arene.arbres[c.camp] + Vector3(0, 1, 0), "arbre", Donnees.ADVERSE, 2.0)
	elif c.mode == "entrainement":
		if j.gouttes > 0: fleche(c.arene.arbres[0] + Vector3(0, 1, 0), "arbre", Donnees.ALLIE, 1.0)
	elif c.regles: c.regles.reperes(self)
	elif c.mode == "nuit": fleche(c.arene.arbres[0] + Vector3(0, 1, 0), "arbre", Donnees.ADVERSE if alerte > 0.0 else Donnees.ALLIE, 1.0)
	elif c.mode == "final" and c.boss: fleche(c.boss.p3(1.5), "arbre", Donnees.SEVE, 1.0)

func _commandes() -> void:
	var j := c.joueur
	var A := alpha
	# déplacement
	var o: Vector2 = manche_g.o if manche_g.i >= 0 else centre_dep()
	var d: Vector2 = manche_g.p - manche_g.o if manche_g.i >= 0 else Vector2.ZERO
	_socle(o, RAY, Color(1, 1, 1, (0.16 if manche_g.i >= 0 else 0.1) * A))
	_bille(o + d.limit_length(RAY * 0.8), 42, Color("4aa8ff"), A * (0.95 if manche_g.i >= 0 else 0.55), "")
	if montre_tir:
		o = manche_d.o if manche_d.i >= 0 else centre_tir()
		d = manche_d.p - manche_d.o if manche_d.i >= 0 else Vector2.ZERO
		_socle(o, RAY, Color(1.0, 0.45, 0.35, (0.24 if manche_d.i >= 0 else 0.13) * A))
		_bille(o + d.limit_length(RAY * 0.8), 54, Color("ff5a4a"), A * (1.0 if _munitions() >= 1.0 else 0.5), "cible")
		for i in 3:
			var k := clampf(_munitions() - i, 0.0, 1.0)
			var a0 := -PI / 2 - 0.75 + i * 0.52
			draw_arc(o, RAY + 12, a0, a0 + 0.44, 12, Color(Style.ENCRE, 0.6 * A), 13, true)
			if k > 0.02: draw_arc(o, RAY + 12, a0 + 0.03, a0 + 0.03 + 0.38 * k, 12, Color("ffb02e", A) if k >= 1.0 else Color("b98a4a", A), 8, true)
		if j.id == "fenrir":
			# trois coups : le dernier est le grand
			var n := int(j.plus.get("croc", 0))
			for i in 3:
				var q := o + Vector2.from_angle(PI + 0.42 * (i - 1)) * (RAY + 34) * Vector2(1.0 if not gaucher else -1.0, 1.0)
				var r := 9.0 if i < 2 else 13.0
				draw_circle(q, r + 4, Color(Style.ENCRE, 0.6 * A))
				draw_circle(q, r * (1.0 + (0.18 * sin(temps * 9.0) if i == n else 0.0)), Color(Color("7ad8ff") if i == n else Color("e9e4ff") if i < n else Color("5d6a86"), A))
		elif j.id == "ignis" and j.vivant:
			var q := o + Vector2(-(RAY + 40) * (1.0 if not gaucher else -1.0), 0)
			draw_circle(q, 24, Color(Style.ENCRE, 0.6 * A))
			Style.image(self, "e_feu", q, 34, Color(1, 1, 1, A) if not j.plus.has("oeuf") else Color(0.35, 0.35, 0.4, 0.6 * A))
	if montre_super:
		o = centre_super()
		d = manche_s.p - manche_s.o if manche_s.i >= 0 else Vector2.ZERO
		var plein := j.charge >= 1.0
		if manche_s.i >= 0 and manche_s.vise: _socle(o, RAY, Color(1.0, 0.8, 0.2, 0.25 * A))
		if plein:
			var q := 74.0 + 6.0 * sin(temps * 5.0) + 40.0 * super_t
			draw_texture_rect(FX.tex("doux"), Rect2(o - Vector2(q, q) * 1.4, Vector2(q, q) * 2.8), false, Color(1.0, 0.78, 0.2, 0.6 * A))
		_bille(o + d.limit_length(RAY * 0.8), 50 if plein else 42, Color("ffb71e") if plein else Color("5b6f6c"), A * (1.0 if plein else 0.8), "eclair" if j.s.super != "copie" else "")
		if j.s.super == "copie":
			# le visage de celui qu'on s'apprête à imiter
			var ps: Texture2D = Menus.portrait(Bestiaire.modele(c, j), 0)
			if ps: draw_texture_rect(ps, Rect2(o + d.limit_length(RAY * 0.8) - Vector2(40, 46), Vector2(80, 80)), false, Color(1, 1, 1, A * (1.0 if plein else 0.45)))
		if j.actes.get("n", "") in ARRETE and float(j.actes.t) > 0.4:
			_bille(o, 50, Color("ff7a5a"), A, "")
			draw_rect(Rect2(o - Vector2(14, 17), Vector2(28, 28)), Color(1, 1, 1, A))
		draw_arc(o, 58, -PI / 2, -PI / 2 + TAU, 48, Color(Style.ENCRE, 0.55 * A), 11, true)
		if j.charge > 0.01: draw_arc(o, 58, -PI / 2, -PI / 2 + TAU * j.charge, 48, Color(Style.OR, A), 7, true)
	var xf := size.x / 2 - 60
	for q in [[j.vif, "vitesse", 6.0], [j.fort, "force", 7.0], [j.furtif, "chut", 4.2], [j.plus.get("lune", 0.0), "lune", 6.0]]:
		if float(q[0]) <= 0.0: continue
		var o2 := Vector2(xf, size.y - 52)
		draw_circle(o2, 30, Color(Style.ENCRE, 0.7 * A))
		draw_arc(o2, 27, -PI / 2, -PI / 2 + TAU * float(q[0]) / float(q[2]), 32, Color(Style.OR, A), 6, true)
		Style.image(self, q[1] if q[1] != "chut" else "e_chut", o2, 36, Color(1, 1, 1, A))
		xf += 70
	if not j.vivant and c.regles and not c.regles.revient(j) and c.fx.suivi and is_instance_valid(c.fx.suivi):
		Style.ecrit(self, Vector2(size.x / 2, size.y - 92), "Tu regardes %s" % c.fx.suivi.nom, 34, Color.WHITE, 10, null, 1)
		Style.ecrit(self, Vector2(size.x / 2, size.y - 58), "Touche l'écran pour changer", 21, Color(1, 1, 1, 0.8), 6, Style.gras(), 1)
	if not j.vivant and (c.regles == null or c.regles.revient(j)):
		Style.ecrit(self, Vector2(size.x / 2, size.y * 0.66), "De retour dans %d" % ceili(maxf(0.0, j.t_retour)), 44, Color.WHITE, 12, null, 1)

func _socle(p: Vector2, r: float, col: Color) -> void:
	draw_circle(p, r, col)
	draw_arc(p, r, 0, TAU, 56, Color(1, 1, 1, col.a * 1.8), 4, true)

func _bille(p: Vector2, r: float, col: Color, a: float, ic: String) -> void:
	draw_circle(p + Vector2(0, 6), r, Color(0, 0.05, 0.05, 0.3 * a))
	draw_circle(p, r, Color(col.darkened(0.4), a))
	draw_circle(p + Vector2(0, -3), r - 4, Color(col, a))
	draw_circle(p + Vector2(0, -r * 0.38), r * 0.55, Color(1, 1, 1, 0.16 * a))
	if ic != "": Style.image(self, ic, p + Vector2(0, -2), r * 1.15, Color(1, 1, 1, a))

func _haut() -> void:
	var x := size.x / 2
	if c.phase == "intro" or c.phase == "fin": return
	if c.regles: c.regles.haut(self)
	if c.mode == "floraison":
		for e in 2:
			var s := -1.0 if e == 0 else 1.0
			var l := minf(330.0, size.x * 0.22)
			var col := Donnees.ALLIE if e == 0 else Donnees.ADVERSE
			var r := Rect2(x + s * 86 - (l if e == 0 else 0.0), 30, l, 24)
			Style.barre(self, r, 0.0, col, Color(0.05, 0.13, 0.13, 0.85), 5)
			var k := clampf(vu[e], 0.0, 1.0)
			if k > 0.005:
				var lk := maxf(24.0, l * k)
				Style.barre(self, Rect2(r.end.x - lk if e == 0 else r.position.x, r.position.y, lk, 24), 1.0, col.lerp(Color.WHITE, saut[e] * 0.6), Color.TRANSPARENT, 0)
			for i in range(1, 4):
				var m: float = roundf(Donnees.SEUILS[i] * c.objectif / 55.0) / c.objectif
				var px := r.end.x - l * m if e == 0 else r.position.x + l * m
				draw_circle(Vector2(px, 42), 6, Style.ENCRE)
				draw_circle(Vector2(px, 42), 4, Color.WHITE if c.score[c.reel(e)] >= m * c.objectif - 0.01 else Color(1, 1, 1, 0.35))
			var q := Vector2(x + s * (86 + l + 20), 40)
			var t: float = 58.0 + 26.0 * saut[e] + (6.0 * sin(temps * 26.0) * alerte if e == 0 else 0.0)
			draw_circle(q, t * 0.56, Color(Style.ENCRE, 0.85))
			Style.image(self, "arbre", q, t, Color.WHITE if e == 0 else Color(1.0, 0.72, 0.75))
			Style.ecrit(self, Vector2(r.get_center().x, 52), str(c.score[c.reel(e)]), 28, Color.WHITE, 8, null, 1)
		var t := ceili(maxf(0.0, c.temps))
		var urg := c.temps < 10.0 and not c.derniere
		Style.bloc(self, Rect2(x - 66, 12, 132, 62), Color("c2412f") if urg else (Color("c07a14") if c.crue else Color("21564e")), 26, 6, 5, false)
		Style.ecrit(self, Vector2(x, 53), "fin !" if c.derniere else "%d:%02d" % [t / 60, t % 60], 34, Color.WHITE, 8, null, 1)
		Style.ecrit(self, Vector2(x, 98), "premier à %d" % c.objectif, 18, Color(1, 1, 1, 0.9), 5, Style.gras(), 1)
	elif c.mode == "nuit":
		var l := 420.0
		Style.image(self, "arbre", Vector2(x - l / 2 - 34, 40), 60)
		Style.barre(self, Rect2(x - l / 2, 28, l, 24), c.chene_pv / c.chene_max, Color("6fe04a").lerp(Donnees.ADVERSE, clampf(1.2 - c.chene_pv / c.chene_max * 1.5, 0, 1)).lerp(Color.WHITE, alerte * 0.4), Color(0.05, 0.13, 0.13, 0.85), 5)
		Style.ecrit(self, Vector2(x, 82), "Vague %d%s" % [maxi(1, c.vague), " / %d" % c.vagues_max if c.vagues_max > 0 else ""], 28, Color.WHITE, 8, null, 1)
		Style.image(self, "crane", Vector2(x + l / 2 + 34, 40), 42)
		Style.ecrit(self, Vector2(x + l / 2 + 60, 51), str(c.points), 30, Style.OR, 8)
		_barre_boss(112)
	elif c.mode == "final":
		var l := 460.0
		Style.image(self, "goutte", Vector2(x - l / 2 - 34, 40), 56)
		Style.barre(self, Rect2(x - l / 2, 28, l, 26), float(c.verse) / c.objectif, Style.OR, Color(0.05, 0.13, 0.13, 0.85), 5)
		Style.ecrit(self, Vector2(x, 51), "%d / %d" % [c.verse, c.objectif], 28, Color.WHITE, 8, null, 1)
		var t := ceili(maxf(0.0, c.temps))
		Style.ecrit(self, Vector2(x, 90), "%d:%02d" % [t / 60, t % 60], 26, Color.WHITE, 7, null, 1)
	if c.mode != "entrainement" or true:
		var r := rect_pause()
		Style.bloc(self, r, Color("21564e"), 22, 6, 2, false)
		Style.image(self, "pause", r.get_center() + Vector2(0, -3), 34)
	if montre_bulles: _roue()

func _barre_boss(y: float) -> void:
	if c.boss == null or not is_instance_valid(c.boss) or not c.boss.vivant: return
	var x := size.x / 2
	Style.barre(self, Rect2(x - 260, y, 520, 18), c.boss.pv / c.boss.pv_max, Color("ff8a2e"), Color(0.05, 0.13, 0.13, 0.85), 4)
	Style.ecrit(self, Vector2(x, y + 16), "Grand Sec", 20, Color.WHITE, 6, null, 1)

func _journal() -> void:
	var y := 186.0
	if roue_ouverte: return
	for n in journal:
		var a := clampf(4.5 - n.t, 0.0, 1.0) * clampf(n.t * 6.0, 0.0, 1.0)
		var f := Style.gras()
		var lb := Style.largeur(n.b, 20, f)
		var x := size.x - 26 - marge.y - lb
		Style.ecrit(self, Vector2(x, y + 7), n.b, 20, Color(n.cb, a), 5, f, 0, Color(Style.ENCRE, a))
		Style.image(self, "crane", Vector2(x - 20, y), 26, Color(1, 1, 1, a))
		Style.ecrit(self, Vector2(x - 38, y + 7), n.a, 20, Color(n.ca, a), 5, f, 2, Color(Style.ENCRE, a))
		y += 30

func _annonces() -> void:
	if annonces.is_empty() or c.phase == "fin": return
	var n: Dictionary = annonces[0]
	var e := clampf(n.t / 0.22, 0.0, 1.0)
	var k := 1.0 + 0.5 * pow(1.0 - e, 2.0)
	var a := clampf((2.3 - n.t) / 0.35, 0.0, 1.0) * e
	var y := size.y * 0.27
	Style.anime(self, Vector2(size.x / 2, y), k, n.txt, 58, Color((n.c as Color).lightened(0.25), a), 14, null, 1, Color(Style.ENCRE, a))
	if n.sous != "": Style.ecrit(self, Vector2(size.x / 2, y + 38), n.sous, 26, Color(1, 1, 1, a), 7, Style.gras(), 1, Color(Style.ENCRE, a))

func _aide() -> void:
	var e := clampf(aide_t / 0.25, 0.0, 1.0)
	var f := Style.gras()
	var lignes := aide.split("\n")
	var l := 0.0
	for x in lignes: l = maxf(l, Style.largeur(x, 28, f))
	var h := 34.0 * lignes.size() + 34
	var r := Rect2(size.x / 2 - l / 2 - 40, 120 - 20 * (1.0 - e), l + 80, h)
	Style.bloc(self, r, Color("1d4a43"), 30, 7, 4, false)
	for i in lignes.size(): Style.ecrit(self, Vector2(size.x / 2, r.position.y + 42 + i * 34), lignes[i], 28, Style.CREME, 0, f, 1)
