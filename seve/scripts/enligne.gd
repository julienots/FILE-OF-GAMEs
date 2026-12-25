class_name EnLigne extends Ecrans
## Jouer avec de vraies personnes : les portes, la recherche, le salon.

const CHERCHE := ["On tend l'oreille", "On suit les traces", "On demande aux lucioles", "On écarte les fougères"]
var _rech: Recherche
var _tri := "" ## partie rapide : mode voulu, vide = tous
var _saisi := ""
var _refus := ""
var _voisins := {} ## salons entendus sur le Wi-Fi
var _oreille: PacketPeerUDP
var _t_oreille := 0.0
var _depuis := "" ## d'où l'on revient au salon
var _motif := ""

func va(nom: String, empile := true) -> void:
	# tant qu'un salon est ouvert, l'accueil, c'est lui
	if nom == "accueil" and ecran in ["heros", "fiche", "modes", "reunion", "boutique", "cosses"] and _en_salon(): nom = "reunion"
	if ecran == "reunion" and nom != "reunion" and nom != "accueil" and _en_salon():
		_depuis = nom
		Salon.actif.dit_pret(false)
	if nom != "enligne" and _oreille:
		_oreille.close()
		_oreille = null
	if nom == "reunion": pile.clear()
	if ecran == "cherche" and nom != "cherche":
		Son.arreter("cherche")
		if nom == "reunion": Son.jouer("trouve")
	if nom == "reunion": Son.musique("salon")
	elif Son.musique_en_cours() == "salon" and not _en_salon(): Son.liste(["menu", "menu_b", "menu_c"])
	super(nom, empile)

func retour() -> bool:
	if _bloque: return true
	match ecran:
		"cherche":
			Son.jouer("ui_retour")
			_stop()
			va("enligne", false)
			return true
		"reunion":
			Son.jouer("ui_retour")
			_stop()
			va("accueil", false)
			return true
	return super()

func _en_salon() -> bool: return is_instance_valid(Salon.actif) and Salon.actif.etat == "salon"

func _stop() -> void:
	if is_instance_valid(_rech): _rech.arrete()
	_rech = null
	Salon.quitter()

func _suis(s: Salon) -> void:
	s.refuse.connect(func(t: String):
		if is_instance_valid(_rech): _rech.arrete()
		_rech = null
		_refus = t
		if visible and ecran in ["cherche", "reunion", "heros", "fiche", "modes", "code"]:
			va("enligne", false)
			Son.jouer("ui_refus"))
	s.lance.connect(func(r: Dictionary): lance.emit(r))
	s.arrive.connect(func(_n): if visible: Son.jouer("joueur_arrive"))
	s.parti.connect(func(n):
		if visible:
			Son.jouer("joueur_part")
			if ecran == "reunion": _mot_bas("%s s'en va" % n))
	s.change.connect(func():
		if ecran == "cherche" and visible and s.etat == "salon": va("reunion", false)
		elif ecran == "reunion" and visible and s.etat == "cherche":
			_motif = "On retrouve le salon"
			va("cherche", false)
		elif ecran == "reunion": _maj_reunion())

# ------------------------------------------------------------ accueil

func _accueil() -> void:
	super()
	var ld := 420.0
	var re := Salon.peut_reprendre()
	var g := b("Revenir dans la partie" if re else "Jouer en ligne", "enligne", Color("ff7a3d") if re else Color("2f86d8"), Rect2(W - MD - ld, H - 368, ld, 84), func():
		if re: _reviens()
		else: _portes(), 27 if re else 31)
	g.sous = "Ta place est encore chaude" if re else "Amis ou nouvelles têtes"
	g.taille_ico = 58
	g.pulse = re

func _portes() -> void:
	if Sauve.p.nom == "Toi":
		# on ne rejoint personne sans nom
		va("enligne")
		va("nom")
	else: va("enligne")

func _reviens() -> void:
	var s := Salon.reprendre(get_parent())
	if s == null: return
	_suis(s)
	_motif = "On retrouve ta place"
	va("cherche", false)

func _suites_en_ligne(g: Galet) -> void:
	if _en_salon():
		g.texte = "Rejouer ensemble"
		g.taille_txt = 32
		g.position.x -= 90
		g.size.x += 90
		g.presse.disconnect(_apres_resultats)
		g.presse.connect(func(): va("reunion", false))
		b("Quitter le salon", "", Color("5d7672"), Rect2(g.position.x - 250, g.position.y, 236, 94), func():
			_stop()
			_apres_resultats(), 26)
	else:
		b("Autre partie", "enligne", Color("2f86d8"), Rect2(g.position.x - 262, g.position.y, 248, 94), func(): va("enligne", false), 27)

# ------------------------------------------------------------ les portes

func _enligne() -> void:
	fond(0.62)
	_entete("Jouer en ligne")
	var y := 108.0
	var hh := minf(H - y - 26, 640.0)
	y += (H - y - 26 - hh) * 0.4
	var lg := minf(700.0, (W - MG - MD) * 0.5)
	var x := W / 2 - (lg * 2 + 18) / 2 if W - MG - MD > lg * 2 + 18 else MG
	var ld := minf(lg, W - MD - x - lg - 18)
	# partie rapide
	var p := Cadre.neuf(Rect2(x, y, lg, hh), Color("1f5f8f"))
	p.rayon = 46
	add_child(p)
	_d(p, func(d: Control):
		Style.image(d, "eclair2", Vector2(74, 72), 92)
		Style.ecrit(d, Vector2(132, 68), "Partie rapide", 44, Color.WHITE, 11)
		Style.ecrit(d, Vector2(132, 102), "On te trouve des joueurs, où qu'ils soient", 22, Color("cfe8ff"), 5, Style.gras())
		Style.ecrit(d, Vector2(34, 158), "Quel jeu ?", 24, Style.CREME, 6))
	var modes: Array = [""] + Salon.MODES
	var tc := (lg - 60 - 3 * 12) / 4
	var hc := minf(126.0, (hh - 176 - 128 - 12) / 2)
	for i in modes.size():
		var m: String = modes[i]
		var on := _tri == m
		var g := Galet.neuf("", "", (Color(Donnees.MODES[m].couleur) if m != "" else Color("7a5bd0")) if on else Color("2b4d68"), Rect2(30 + (i % 4) * (tc + 12), 172 + (i / 4) * (hc + 12), tc, hc), func():
			_tri = m
			va("enligne", false))
		p.add_child(g)
		_d(g, func(d: Control):
			Style.image(d, "de" if m == "" else Donnees.MODES[m].icone, Vector2(tc / 2, hc * 0.36), hc * 0.56)
			var n: String = "Tous" if m == "" else Donnees.MODES[m].nom
			var tt := 19
			while Style.largeur(n, tt, Style.gras()) > tc - 14: tt -= 1
			Style.ecrit(d, Vector2(tc / 2, hc - 20), n, tt, Color.WHITE, 5, Style.gras(), 1)
			if on: Style.image(d, "coche", Vector2(tc - 18, 18), 30))
	var go := Galet.neuf("Trouver une partie", "", Style.OR, Rect2(30, hh - 124, lg - 60, 94), func(): _cherche_partie(), 38)
	go.pulse = true
	p.add_child(go)
	# avec des amis
	var xd := x + lg + 18
	var hb := minf(124.0, hh * 0.22)
	var c := b("Ouvrir un salon", "amis", Color("4f9a3f"), Rect2(xd, y, ld, hb), func():
		var s := Salon.creer(get_parent(), "", Sauve.p.mode)
		_suis(s)
		Son.jouer("ui_deblocage")
		va("reunion"), 34)
	c.sous = "Tu reçois un code à donner à tes amis"
	c.align = 0
	c.taille_ico = 72
	var r := b("Rejoindre un ami", "cle", Color("c98a2a"), Rect2(xd, y + hb + 14, ld, hb), func():
		_saisi = ""
		va("code"), 34)
	r.sous = "Entre le code qu'il t'a donné"
	r.align = 0
	r.taille_ico = 68
	# autour de soi
	var yv := y + 2 * hb + 28
	var v := Cadre.neuf(Rect2(xd, yv, ld, y + hh - yv), Color("1d4a43"))
	v.rayon = 42
	add_child(v)
	var e := _d(v, func(d: Control):
		Style.image(d, "wifi", Vector2(52, 44), 56)
		Style.ecrit(d, Vector2(92, 42), "Sur ton Wi-Fi", 29, Style.CREME, 8)
		Style.ecrit(d, Vector2(92, 68), "Marche même sans internet", 18, Color("a8d8cc"), 4, Style.gras())
		if _voisins.is_empty():
			var o := Vector2(ld / 2, 84 + (v.size.y - 84) * 0.42)
			for i in 3:
				var k := fposmod(float(d.get("t")) * 0.45 + i / 3.0, 1.0)
				d.draw_arc(o, 10 + 54 * k, 0, TAU, 40, Color(0.56, 0.88, 1.0, 0.5 * (1.0 - k)), 4.0, true)
			d.draw_circle(o, 7, Color("8fe0ff"))
			Style.ecrit(d, Vector2(ld / 2, v.size.y - 26), "Personne n'a ouvert de salon ici pour l'instant", 19, Color("a8d8cc"), 4, Style.gras(), 1), true)
	e.name = "vide"
	_cadre_v = v
	_liste_voisins()
	_oreille = PacketPeerUDP.new()
	_oreille.bind(0)
	_oreille.set_broadcast_enabled(true)
	_t_oreille = 0.0
	if _refus != "":
		_long_mot(_refus)
		_refus = ""

var _cadre_v: Cadre
func _liste_voisins() -> void:
	if not is_instance_valid(_cadre_v): return
	for n in _cadre_v.get_children():
		if n is Galet: n.queue_free()
	var i := 0
	var ld := _cadre_v.size.x
	var place := int((_cadre_v.size.y - 92) / 78)
	for k: String in _voisins:
		if i >= place: break
		var v: Dictionary = _voisins[k]
		var g := Galet.neuf("", "", Color("2f8f82"), Rect2(20, 86 + i * 78, ld - 40, 70), func():
			_motif = "On entre chez %s" % v.nom
			_suis(Salon.rejoindre(get_parent(), v.code, v))
			va("cherche", false))
		_cadre_v.add_child(g)
		_d(g, func(d: Control):
			Style.image(d, Donnees.MODES[v.mode].icone, Vector2(40, 32), 50)
			Style.ecrit(d, Vector2(76, 31), "Chez %s" % v.nom, 25, Color.WHITE, 7)
			Style.ecrit(d, Vector2(76, 54), Donnees.MODES[v.mode].nom, 17, Color("cff5ea"), 4, Style.gras())
			Style.ecrit(d, Vector2(ld - 66, 43), "%d/%d" % [v.n, 3 if v.mode == "nuit" else 6], 27, Style.OR, 7, null, 2))
		i += 1

func _long_mot(t: String) -> void:
	var l := minf(W - 120, Style.largeur(t, 26, Style.gras()) + 70)
	var d := dessin(func(x: Control):
		var tt: float = x.get("t")
		var a := clampf(tt * 6.0, 0.0, 1.0) * clampf((4.6 - tt) * 3.0, 0.0, 1.0)
		if a <= 0.0: return
		x.modulate.a = a
		Style.bloc(x, Rect2(W / 2 - l / 2, 26 - 10 * (1.0 - a), l, 66), Color("7a3d34"), 30, 5, 2, false)
		Style.ecrit(x, Vector2(W / 2, 67 - 10 * (1.0 - a)), t, 26, Style.CREME, 0, Style.gras(), 1))
	d.anime = true

func _process(dt: float) -> void:
	if ecran == "enligne" and _oreille and visible:
		_t_oreille -= dt
		if _t_oreille <= 0.0:
			_t_oreille = 1.2
			Canal.crie(_oreille)
		var avant := str(_voisins)
		for k: String in _voisins.keys():
			_voisins[k].vu += dt
			if _voisins[k].vu > 4.5: _voisins.erase(k)
		var neuf := false
		while _oreille.get_available_packet_count() > 0:
			var o := _oreille.get_packet()
			var v := Canal.lit_voisin(o, _oreille.get_packet_ip())
			if v.is_empty() or not Donnees.MODES.has(v.get("mode", "")): continue
			var a: Dictionary = _voisins.get(v.code, {})
			neuf = neuf or a.is_empty() or a.n != v.n or a.mode != v.mode
			v["vu"] = 0.0
			_voisins[v.code] = v
		if neuf or avant.length() > 2 and _voisins.is_empty() or avant.count("code") != _voisins.size(): _liste_voisins()

func _cherche_partie() -> void:
	_motif = ""
	_stop()
	_rech = Recherche.neuf(get_parent(), _tri)
	_rech.trouve.connect(func(s: Salon):
		_suis(s)
		s.change.emit()
		if s.hote and ecran == "cherche": va("reunion", false)
		elif not s.hote and ecran == "reunion": va("cherche", false)) # deux salons se rejoignent : l'ancien n'existe plus
	_rech.rate.connect(func(t: String):
		_refus = t
		if ecran == "cherche":
			va("enligne", false)
			Son.jouer("ui_refus"))
	va("cherche", false)

# ------------------------------------------------------------ le code

func _code() -> void:
	fond(0.66)
	_entete("Le code de ton ami")
	var tc := 84.0
	dessin(func(d: Control):
		for i in Canal.LONG:
			var r := Rect2(W / 2 + (i - Canal.LONG / 2.0) * (tc + 14) + 7, 104, tc, 98)
			Style.bloc(d, r, Style.CREME if i < _saisi.length() else Color("1d4a43"), 26, 6, i, false)
			if i < _saisi.length(): Style.ecrit(d, r.get_center() + Vector2(0, 21), _saisi[i], 60, Color("1d4a43"), 0, null, 1)
			elif i == _saisi.length(): d.draw_line(r.get_center() + Vector2(-16, 26), r.get_center() + Vector2(16, 26), Style.OR, 6, true))
	var n := Canal.SIGNES.length()
	var cols := 11
	var l := minf(104.0, (W - MG - MD - (cols - 1) * 10) / cols)
	var h := minf(100.0, (H - 236 - 100) / 3.0 - 10)
	for i in n:
		var s := Canal.SIGNES[i]
		var g := b(s, "", Color("2c7f77") if not s in "23456789" else Color("2f6f9f"), Rect2(W / 2 - (cols * (l + 10) - 10) / 2 + (i % cols) * (l + 10), 230 + (i / cols) * (h + 10), l, h), func():
			if _saisi.length() < Canal.LONG:
				_saisi += s
				if _saisi.length() == Canal.LONG: _entre_code()
				else: _redessine(), 38)
		g.rayon = 26
	var e := b("", "efface", Color("a8574a"), Rect2(W / 2 - (cols * (l + 10) - 10) / 2 + 9 * (l + 10), 230 + 2 * (h + 10), l * 2 + 10, h), func():
		_saisi = _saisi.left(-1) if _saisi.length() else ""
		_redessine())
	e.taille_ico = 54
	var co := b("Coller le code", "copier", Color("4f7f9a"), Rect2(W / 2 - 170, H - 90, 340, 70), func():
		_saisi = Canal.propre(DisplayServer.clipboard_get())
		if _saisi.length() == Canal.LONG: _entre_code()
		else:
			_mot_bas("Pas de code dans ce que tu as copié")
			_saisi = ""
			_redessine(), 27)
	co.son = "ui_clic"

func _redessine() -> void:
	for x in get_children():
		if x is Dessin: x.queue_redraw()

func _entre_code() -> void:
	_motif = "On frappe à la porte"
	_suis(Salon.rejoindre(get_parent(), _saisi))
	va("cherche", false)

# ------------------------------------------------------------ la recherche

func _cherche() -> void:
	fond(0.7)
	var d := dessin(func(x: Control):
		var t: float = x.get("t")
		var o := Vector2(W / 2, H * 0.4)
		for i in 4:
			var k := fposmod(t * 0.28 + i / 4.0, 1.0)
			x.draw_arc(o, 70 + 190 * k, 0, TAU, 72, Color(Style.OR, 0.45 * (1.0 - k)), 5.0, true)
		for i in 9: # des lucioles tournent autour du héros
			var a := t * (0.5 + 0.07 * i) + i * 2.1
			var p := o + Vector2(cos(a), sin(a) * 0.55) * (120.0 + 26.0 * sin(t * 0.9 + i * 1.7) + 8 * i)
			x.draw_texture_rect(FX.tex("doux"), Rect2(p - Vector2(17, 17), Vector2(34, 34)), false, Color(1.0, 0.92, 0.5, 0.5 + 0.4 * sin(t * 3.0 + i)))
		x.draw_circle(o + Vector2(0, 6), 92, Color(0, 0.08, 0.08, 0.5))
		x.draw_circle(o, 90, Donnees.couleur(Sauve.p.choix).darkened(0.15))
		var im := portrait(Sauve.p.choix, Sauve.porte(Sauve.p.choix))
		if im: x.draw_texture_rect(im, Rect2(o - Vector2(92, 98), Vector2(184, 184)), false)
		var s: String = _motif if _motif != "" else CHERCHE[int(t / 2.4) % CHERCHE.size()]
		Style.ecrit(x, Vector2(W / 2, H * 0.4 + 200), s + ".".repeat(1 + int(t * 2.5) % 3), 36, Color.WHITE, 10, null, 1))
	d.anime = true
	Son.jouer("cherche")
	var g := b("Annuler", "", Color("5d7672"), Rect2(W / 2 - 110, H - 104, 220, 74), func(): retour(), 28)
	g.son = ""

# ------------------------------------------------------------ le salon

var _bas: Array = [] ## boutons qui changent d'état
func _reunion() -> void:
	var s := Salon.actif
	if not _en_salon():
		va.call_deferred("enligne", false)
		return
	if _depuis in ["heros", "fiche"]: s.change_heros()
	elif _depuis == "modes" and s.hote and s.mode != Sauve.p.mode: s.regle_mode(Sauve.p.mode)
	_depuis = ""
	fond(0.68)
	_bas.clear()
	var d := dessin(_dessine_salon)
	d.anime = true
	var q := b("", "retour", Color("2c7f77"), Rect2(MG, 18, 82, 66), retour)
	q.son = ""
	q.taille_ico = 40
	if not s.rapide:
		var cp := b("Copier", "copier", Color("4f7f9a"), Rect2(W / 2 + 26 * Canal.LONG + 12, 22, 172, 62), func():
			DisplayServer.clipboard_set(s.code)
			_mot_bas("Code copié"), 25)
		cp.taille_ico = 34
	# toucher une place : s'y mettre, ou l'hôte renvoie quelqu'un
	for i in 6:
		var z := Control.new()
		z.mouse_filter = MOUSE_FILTER_STOP
		z.set_meta("i", i)
		z.gui_input.connect(func(e: InputEvent):
			if not (e is InputEventMouseButton and e.pressed) or not is_instance_valid(s): return
			if s.places[i].is_empty():
				Son.jouer("ui_onglet")
				s.vers_place(i)
			elif s.hote and i != s.ma_place():
				if _vise == i:
					s.exclut(i)
					_vise = -1
				else:
					_vise = i
					_t_vise = 3.0
					Son.jouer("ui_clic"))
		add_child(z)
		_bas.append(z)
	_vise = -1
	var hb := 86.0
	var yb := H - hb - 18
	var h := b("Changer de héros", "heros", Color("ff8f3d"), Rect2(MG, yb, 286, hb), func():
		choisi = Sauve.p.choix
		habit = Sauve.porte(choisi)
		va("fiche"), 24)
	h.align = 0
	h.marge = 14
	# les bulles
	var ro: Array = Sauve.p.roue
	var le := 70.0
	var xe := MG + 302
	for i in ro.size():
		var g := b("", "e_" + ro[i], Color("1f5750"), Rect2(xe + (i % 3) * (le + 6), yb - 2 + (i / 3) * 45, le, 41), func(): s.envoie_bulle(ro[i]))
		g.rayon = 18
		g.taille_ico = 34
	var g := b("", "", Style.OR, Rect2(W - MD - 330, yb - 8, 330, hb + 8), func():
		if s.hote:
			if s.peut_lancer():
				Son.jouer("equipe_prete")
				s.lance_partie()
			else:
				Son.jouer("ui_refus")
				_mot_bas("Il manque encore quelqu'un de prêt")
		else:
			var p: Dictionary = s.places[s.ma_place()] if s.ma_place() >= 0 else {}
			if not p.is_empty():
				Son.jouer("pret" if not p.pret else "ui_retour")
				p.pret = not p.pret
				s.dit_pret(p.pret)
				_maj_reunion(), 40)
	g.rayon = 44
	g.son = ""
	_go = g
	var xm := xe + 3 * (le + 6) + 10
	var lm := W - MD - (346 if not s.rapide else 0) - xm
	var m := b("", "", Color.WHITE, Rect2(xm, yb, lm, hb), func():
		if s.hote and not s.rapide: va("modes")
		else: _mot_bas("C'est l'hôte qui choisit le jeu"), 27)
	m.align = 0
	m.marge = 12
	m.taille_ico = 58
	_bm = m
	if s.hote and not s.rapide and s.mode != "nuit":
		var a := b("", "suivant", Color("2c7f77"), Rect2(xm + lm - 74, yb + 12, 62, hb - 32), func():
			var l: Array = Donnees.ROTATION
			s.regle_mode(s.mode, l[(l.find(s.arene) + 1) % l.size()]))
		a.rayon = 20
		a.taille_ico = 32
	_maj_reunion()

var _go: Galet
var _bm: Galet
var _vise := -1
var _t_vise := 0.0
var _saut := {} ## arrivée d'un joueur : la carte rebondit
var _vus := {}

func _rect_place(i: int, s: Salon) -> Rect2:
	var ha := H - 262.0
	var lx := minf(300.0 if s.mode == "nuit" else 250.0, (W - MG - MD) / 3 - 20 if s.mode == "nuit" else (W - MG - MD - 90) / 6 - 10)
	var hv := minf(ha, lx * 1.62)
	var yv := 134.0 + (ha - hv) * 0.42
	ha = hv
	if s.mode == "nuit":
		var l := minf(300.0, (W - MG - MD) / 3 - 20)
		return Rect2(W / 2 + (i - 1.5) * (l + 20) + 10, yv, l, ha)
	var l := minf(250.0, (W - MG - MD - 90) / 6 - 10)
	var ec := 34.0 if s.mode != "brume" else 5.0
	return Rect2(W / 2 + (i - 3) * (l + 10) + 5 + (-ec if i < 3 else ec), yv, l, ha)

func _maj_reunion() -> void:
	var s := Salon.actif
	if not _en_salon() or not is_instance_valid(_go): return
	for z: Control in _bas:
		var i: int = z.get_meta("i")
		z.visible = i < s.nb()
		var r := _rect_place(i, s)
		z.position = r.position
		z.size = r.size
		var j: String = s.places[i].get("jeton", "")
		if _vus.get(i, "") != j:
			_vus[i] = j
			_saut[i] = 0.0
	var moi := s.ma_place()
	var pr: bool = moi >= 0 and s.places[moi].pret
	_go.visible = not s.rapide
	_go.texte = "LANCER" if s.hote else ("Prêt !" if pr else "JE SUIS PRÊT")
	_go.taille_txt = 48 if s.hote else (42 if pr else 36)
	_go.couleur = Style.OR if s.hote and s.tous_prets() or not s.hote and not pr else (Style.VERT if not s.hote else Color("7d8a6a"))
	_go.pulse = s.hote and s.tous_prets() or not s.hote and not pr
	_go.sous = ("" if s.tous_prets() else "On attend encore") if s.hote else ("L'hôte va lancer" if pr else "")
	_go.queue_redraw()
	_bm.texte = Donnees.MODES[s.mode].nom
	_bm.sous = Donnees.ARENES[s.arene].nom
	_bm.icone = Donnees.MODES[s.mode].icone
	_bm.couleur = Color(Donnees.MODES[s.mode].couleur)
	_bm.queue_redraw()

func _dessine_salon(x: Control) -> void:
	var s := Salon.actif
	if not _en_salon(): return
	var t: float = x.get("t")
	var dt := get_process_delta_time()
	_t_vise -= dt
	if _t_vise <= 0.0: _vise = -1
	if s.rapide:
		var n := s.humains().size()
		Style.ecrit(x, Vector2(W / 2, 58), "Départ dans %d" % maxi(0, ceili(s.attente)), 44, Style.OR, 12, null, 1)
		Style.ecrit(x, Vector2(W / 2, 92), "On t'a trouvé %d joueur%s, les habitués compléteront" % [n - 1, "s" if n > 2 else ""] if n > 1 else "Les places vides iront aux habitués", 22, Style.CREME, 6, Style.gras(), 1)
	else:
		var l := Canal.LONG * 52.0
		Style.ecrit(x, Vector2(W / 2 - l / 2 - 24, 66), "Code du salon", 26, Style.CREME, 7, Style.gras(), 2)
		for i in s.code.length():
			var r := Rect2(W / 2 - l / 2 + i * 52, 20, 46, 60)
			Style.bloc(x, r, Style.CREME, 16, 4, i, false)
			Style.ecrit(x, r.get_center() + Vector2(0, 13), s.code[i], 38, Color("1d4a43"), 0, null, 1)
	var yt := _rect_place(0, s).position.y - 12
	if s.mode == "brume" and not s.rapide: Style.ecrit(x, Vector2(W / 2, yt), "Chacun pour soi", 24, Color("cfe0ea"), 6, null, 1)
	elif s.mode != "nuit" and s.mode != "brume":
		var a := _rect_place(1, s).get_center().x
		var z := _rect_place(4, s).get_center().x
		Style.ecrit(x, Vector2(a, yt), "Équipe bleue", 24, Color("9fd0ff"), 6, null, 1)
		Style.ecrit(x, Vector2(z, yt), "Équipe corail", 24, Color("ffb0a8"), 6, null, 1)
		Style.ecrit(x, Vector2(W / 2, _rect_place(0, s).get_center().y + 14), "VS", 46, Color.WHITE, 14, null, 1)
	for i in s.nb():
		if _saut.has(i): _saut[i] += dt
		_une_place(x, s, i, t)
	for bu: Dictionary in s.derniers:
		var r := _rect_place(bu.i, s)
		var k: float = (1.0 + 0.45 * exp(-9.0 * bu.t) * cos(20.0 * bu.t)) * minf(1.0, bu.t / 0.07) * clampf((2.6 - bu.t) / 0.16, 0.0, 1.0)
		var c := Vector2(r.get_center().x + r.size.x * 0.26, r.position.y + 40)
		x.draw_set_transform(c, 0.06 * sin(t * 6.0), Vector2.ONE * k)
		x.draw_circle(Vector2(0, 4), 44, Color(0, 0.05, 0.05, 0.35))
		x.draw_circle(Vector2.ZERO, 42, Color.WHITE)
		Style.image(x, "e_" + bu.e, Vector2.ZERO, 62)
		x.draw_set_transform(Vector2.ZERO)

func _une_place(x: Control, s: Salon, i: int, t: float) -> void:
	var r := _rect_place(i, s)
	var p: Dictionary = s.places[i]
	var c := r.get_center()
	var q := Rect2(-r.size / 2, r.size)
	if p.is_empty():
		x.draw_set_transform(c)
		Style.bloc(x, q, Color("1b3f3a", 0.72), 40, 5, i, false)
		var a := 0.55 + 0.2 * sin(t * 2.2 + i)
		x.draw_arc(Vector2(0, -24), 40, 0, TAU, 40, Color(1, 1, 1, 0.22 * a + 0.1), 5, true)
		x.draw_line(Vector2(-15, -24), Vector2(15, -24), Color(1, 1, 1, a), 7, true)
		x.draw_line(Vector2(0, -39), Vector2(0, -9), Color(1, 1, 1, a), 7, true)
		Style.ecrit(x, Vector2(0, 56), "Place libre", 23, Style.CREME, 6, null, 1)
		Style.ecrit(x, Vector2(0, 82), "sinon un habitué", 17, Color("9fc4bb"), 4, Style.gras(), 1)
		x.draw_set_transform(Vector2.ZERO)
		return
	var ts: float = _saut.get(i, 9.0)
	var moi := i == s.ma_place()
	x.draw_set_transform(c, 0, Vector2.ONE * (1.0 + 0.16 * exp(-7.0 * ts) * cos(16.0 * ts)))
	var col := Color("4f8f1f") if moi else (Color("3f5f7a") if s.mode == "brume" else (Color("2467a8") if i < 3 else Color("a8374a")))
	Style.bloc(x, q, col, 40, 8, i, false)
	var ra: Dictionary = Donnees.RARETES[Donnees.HEROS[p.heros].rarete]
	var tp := minf(r.size.x + 14, r.size.y - 104)
	x.draw_texture_rect(FX.tex("doux"), Rect2(-tp * 0.62, -r.size.y / 2 - 10, tp * 1.24, tp * 1.24), false, Color(Color(ra.couleur), 0.8))
	var im := portrait(p.heros, p.hab)
	if im: x.draw_texture_rect(im, Rect2(-tp / 2, -r.size.y / 2 + 14 + 3 * sin(t * 2.0 + i), tp, tp), false)
	var y := r.size.y / 2
	var tt := 27
	while Style.largeur(p.nom, tt) > r.size.x - 24: tt -= 1
	Style.ecrit(x, Vector2(0, y - 82), p.nom, tt, Color.WHITE, 8, null, 1)
	Style.ecrit(x, Vector2(0, y - 57), Donnees.nom(p.heros), 18, Color(1, 1, 1, 0.8), 4, Style.gras(), 1)
	# en bas : prêt, ou qui tient le salon
	var h := s.est_hote(i)
	var tx := "Hôte" if h else ("Prêt" if p.pret else "Se prépare")
	var bl := Rect2(-r.size.x / 2 + 16, y - 46, r.size.x - 32, 32)
	Style.bloc(x, bl, Color("c98a2a") if h else (Color("3fa03a") if p.pret else Color("22383a")), 16, 0, i, false)
	Style.ecrit(x, Vector2(0, y - 23), tx, 19, Color.WHITE, 4, Style.gras(), 1)
	# la qualité de la liaison, en trois barres
	if not h:
		var ms: int = p.lien
		var n := 3 if ms < 110 else (2 if ms < 220 else 1)
		var cl := [Color("ff6a5a"), Color("ffbe2e"), Color("8fe06a")][n - 1] as Color
		for k in 3: x.draw_line(Vector2(-r.size.x / 2 + 24 + k * 10, -y + 42), Vector2(-r.size.x / 2 + 24 + k * 10, -y + 32 - k * 7), cl if k < n else Color(0, 0, 0, 0.35), 6, true)
	if _vise == i:
		Style.bloc(x, q, Color(0.45, 0.13, 0.12, 0.9), 40, 0, i, false)
		Style.image(x, "croix", Vector2(0, -24), 74)
		Style.ecrit(x, Vector2(0, 52), "Faire sortir ?", 24, Color.WHITE, 7, null, 1)
		Style.ecrit(x, Vector2(0, 78), "Touche encore", 18, Style.CREME, 5, Style.gras(), 1)
	x.draw_set_transform(Vector2.ZERO)
