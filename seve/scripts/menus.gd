class_name Menus extends Control
## Accueil, héros, chemin des saisons, quêtes, aventure, réglages, résultats.

signal lance(regle: Dictionary)
var vitrine: Vitrine
var ecran := ""
var pile: Array[String] = []
var W := 1600.0
var H := 720.0
var MG := 0.0 ## marge gauche (encoche)
var MD := 0.0
var choisi := ""
var habit := 0
var resultat := {}
var gains := {}
var chapitre := 0
var _anims: Array = []
var _bloque := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_retaille)

## Refait l'écran si la taille a vraiment changé ; une récompense affichée d'abord se termine.
func _retaille() -> void:
	var v := get_viewport().get_visible_rect().size
	if ecran != "" and visible and not _bloque and v != Vector2(W, H): va.call_deferred(ecran, false)

func va(nom: String, empile := true) -> void:
	if empile and not ecran in ["", nom, "dialogue", "resultats"]: pile.append(ecran)
	ecran = nom
	if nom in ["accueil", "resultats"]: pile.clear()
	elif nom == "aventure": pile.assign(["accueil"])
	_bloque = false
	for e in get_children():
		e.hide()
		e.queue_free()
	_anims.clear()
	var v := get_viewport().get_visible_rect().size
	W = v.x
	H = v.y
	_marges(v)
	call("_" + nom)
	var k := 0
	for i in get_child_count():
		var n := get_child(i)
		if (n is Galet or n is Cadre) and not n.is_queued_for_deletion(): _entre(n, minf(0.2, k * 0.018)); k += 1

func _marges(v: Vector2) -> void:
	MG = 28.0
	MD = 28.0
	if OS.has_feature("mobile"):
		var e := DisplayServer.window_get_size()
		var s := DisplayServer.get_display_safe_area()
		if e.x > 0:
			MG = maxf(28.0, s.position.x * v.x / e.x + 8)
			MD = maxf(28.0, (e.x - s.end.x) * v.x / e.x + 8)

func _entre(n: Control, d: float) -> void:
	var y := n.position.y
	n.position.y = y + 26
	n.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(n, "position:y", y, 0.32).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(n, "modulate:a", 1.0, 0.16).set_delay(d)

func retour() -> bool:
	if _bloque: return true
	if ecran == "accueil" or ecran == "": return false
	if ecran in ["dialogue", "resultats"]: return true
	Son.jouer("ui_retour")
	var p: String = pile.pop_back() if pile.size() else "accueil"
	va(p, false)
	return true

func b(t: String, ic: String, col: Color, r: Rect2, f: Callable, tt := 30) -> Galet:
	var g := Galet.neuf(t, ic, col, r, f, tt)
	add_child(g)
	return g

func dessin(f: Callable, r := Rect2()) -> Dessin:
	var d := Dessin.new()
	d.f = f
	d.position = r.position
	d.size = r.size
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(d)
	return d

func _entete(t: String) -> void:
	dessin(func(d: Control):
		Style.ecrit(d, Vector2(MG + 104, 62), t, 46, Style.CREME, 12))
	var g := b("", "retour", Color("2c7f77"), Rect2(MG, 18, 82, 66), retour)
	g.son = "ui_retour"
	g.taille_ico = 40
	_bourse()

func _bourse() -> void:
	var p := Cadre.neuf(Rect2(W - MD - 190, 20, 190, 58), Color("1d4a43"))
	p.rayon = 28
	p.epais = 5
	add_child(p)
	var d := Dessin.new()
	d.f = func(x: Control):
		Style.image(x, "graine", Vector2(34, 26), 40)
		Style.ecrit(x, Vector2(64, 37), str(Sauve.p.graines), 30, Style.CREME, 7)
	p.add_child(d)

func fond(a := 0.55) -> void:
	var f := ColorRect.new()
	f.color = Color(0.03, 0.13, 0.12, a)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(f)

static var _portraits := {}
static func portrait(id: String, h := 0) -> Texture2D:
	# gardées en mémoire : un dessin ne retient pas ses textures
	var c := "res://ui/portraits/%s_%d.webp" % [id, h]
	if not _portraits.has(c): _portraits[c] = load(c) if ResourceLoader.exists(c) else null
	return _portraits[c]

# ------------------------------------------------------------ accueil

func _accueil() -> void:
	var id: String = Sauve.p.choix
	vitrine.cote_but = 0.0
	vitrine.zoom_but = 1.0
	vitrine.montre(id, Sauve.porte(id))
	Sauve.verifier_jour()
	# voile bas pour asseoir les boutons
	dessin(func(d: Control):
		d.draw_texture_rect(FX.tex("doux"), Rect2(-W * 0.35, H * 0.55, W * 0.95, H * 0.9), false, Color(0.02, 0.1, 0.1, 0.5))
		d.draw_texture_rect(FX.tex("doux"), Rect2(W * 0.5, H * 0.5, W * 0.95, H), false, Color(0.02, 0.1, 0.1, 0.5))
		var x := W / 2
		var n: String = Donnees.HEROS[id].nom
		Style.ecrit(d, Vector2(x, H - 92), n, 54, Color.WHITE, 14, null, 1)
		var s := "%d" % Sauve.petales(id)
		var l := Style.largeur(s, 28)
		Style.image(d, "petale", Vector2(x - l / 2 - 80, H - 58), 34)
		Style.ecrit(d, Vector2(x - l / 2 - 56, H - 48), s, 28, Color("ffb3c8"), 7)
		Style.ecrit(d, Vector2(x + l / 2 - 26, H - 48), "Niveau %d" % Sauve.niveau(id), 26, Style.CREME, 7))
	# chemin des saisons
	var prets := Sauve.paliers_prets()
	var ch := b("", "", Color("2a6f66"), Rect2(MG, 18, 380, 76), func(): va("chemin"))
	ch.pastille = prets
	var suiv: int = Donnees.CHEMIN[mini(Sauve.p.chemin, Donnees.CHEMIN.size() - 1)][0]
	var av: int = Donnees.CHEMIN[Sauve.p.chemin - 1][0] if Sauve.p.chemin > 0 else 0
	var d2 := Dessin.new()
	d2.mouse_filter = MOUSE_FILTER_IGNORE
	d2.f = func(d: Control):
		Style.image(d, "petale", Vector2(42, 34), 52)
		var tot := Sauve.total()
		Style.ecrit(d, Vector2(78, 33), "%d" % tot, 28, Color.WHITE, 7)
		var tx := "Récompense à prendre" if prets > 0 else ("Prochain palier : %d" % suiv if Sauve.p.chemin < Donnees.CHEMIN.size() else "Chemin terminé")
		Style.ecrit(d, Vector2(356, 31), tx, 17, Style.CREME if prets == 0 else Style.OR, 4, Style.gras(), 2)
		Style.barre(d, Rect2(80, 43, 276, 14), clampf(float(Sauve.p.record_petales - av) / maxf(1.0, suiv - av), 0, 1), Color("ff86a8"))
	ch.add_child(d2)
	_bourse()
	var rg := b("", "reglages", Color("2c7f77"), Rect2(W - MD - 282, 18, 78, 64), func(): va("reglages"))
	rg.taille_ico = 42
	# colonne gauche
	var y := H - 366.0
	var hh := 82.0
	b("Héros", "heros", Color("ff8f3d"), Rect2(MG, y, 268, hh), func(): choisi = Sauve.p.choix; va("heros"), 32)
	var av2 := b("Aventure", "livre", Color("8a6bf0"), Rect2(MG, y + 92, 268, hh), func(): va("aventure"), 32)
	av2.sous = "Terminée" if Sauve.p.chapitre >= Donnees.CHAPITRES.size() else "Chapitre %d" % (Sauve.p.chapitre + 1)
	var q := b("Quêtes", "quetes", Color("2f9bd8"), Rect2(MG, y + 184, 268, hh), func(): va("quetes"), 32)
	q.pastille = Sauve.quetes_pretes()
	# jouer
	var m: String = Sauve.p.mode
	var ar := _arene_du_moment()
	var nuit := m == "nuit"
	var md := b("Nuit blanche" if nuit else "Floraison", "lune" if nuit else "arbre", Color("4a56c9") if nuit else Color("3a9f5a"), Rect2(W - MD - 420, H - 272, 420, 92), func(): va("modes"), 32)
	md.sous = ("Record : vague %d" % Sauve.p.nuit_record if Sauve.p.nuit_record > 0 else "À trois contre la nuit") if nuit else Donnees.ARENES[ar].nom
	md.taille_ico = 62
	var j := b("JOUER", "", Style.OR, Rect2(W - MD - 420, H - 168, 420, 134), jouer, 64)
	j.pulse = true
	j.rayon = 48
	if Sauve.p.serie >= 2:
		dessin(func(d: Control): Style.ecrit(d, Vector2(W - MD - 210, H - 288), "%d victoires de suite" % Sauve.p.serie, 24, Style.OR, 7, Style.gras(), 1))

func _arene_du_moment() -> String:
	return Donnees.ROTATION[int(Sauve.p.parties) % Donnees.ROTATION.size()]

func _modes() -> void:
	fond(0.6)
	_entete("Choisis ta partie")
	var l := minf(560.0, (W - 160) / 2)
	var y := H / 2 - 210
	var infos := [["floraison", "Floraison", "arbre", Color("3a9f5a"), "3 contre 3", "Ramasse la sève au centre, verse-la au pied de ton arbre. Premier arbre en fleur : gagné.", Donnees.ARENES[_arene_du_moment()].nom],
		["nuit", "Nuit blanche", "lune", Color("4a56c9"), "3 contre la nuit", "Les Secs veulent boire le vieux chêne. Tiens le plus de vagues possible.", "Record : vague %d" % Sauve.p.nuit_record]]
	for i in 2:
		var o: Array = infos[i]
		var g := b("", "", o[3], Rect2(W / 2 + (i * 2 - 1) * (l / 2 + 18) - l / 2, y, l, 430), func():
			Sauve.p.mode = o[0]
			Sauve.sauver()
			va("accueil"))
		g.rayon = 46
		var d := Dessin.new()
		d.mouse_filter = MOUSE_FILTER_IGNORE
		d.f = func(x: Control):
			Style.image(x, o[2], Vector2(l / 2, 96), 130)
			Style.ecrit(x, Vector2(l / 2, 212), o[1], 48, Color.WHITE, 12, null, 1)
			Style.ecrit(x, Vector2(l / 2, 246), o[4], 24, Color(1, 1, 1, 0.9), 6, Style.gras(), 1)
			Style.ecrit(x, Vector2(l / 2, 392), o[6], 24, Style.OR, 7, Style.gras(), 1)
			if Sauve.p.mode == o[0]: Style.image(x, "coche", Vector2(l - 48, 46), 60)
		g.add_child(d)
		var t := Style.etiquette(o[5], 24, Color.WHITE, Style.gras(), HORIZONTAL_ALIGNMENT_CENTER, 6)
		t.position = Vector2(40, 262)
		t.size = Vector2(l - 80, 100)
		g.add_child(t)

func jouer() -> void:
	if _bloque: return
	Son.jouer("ui_deblocage")
	var id: String = Sauve.p.choix
	lance.emit(regle_rapide(id, Sauve.p.mode, _arene_du_moment()))

static func regle_rapide(id: String, mode: String, arene: String) -> Dictionary:
	var pet := Sauve.petales(id)
	var dif := clampf(0.1 + pet / 230.0, 0.1, 0.92)
	if Sauve.p.parties < 2: dif = 0.05
	var niv := Sauve.niveau(id)
	var noms := Donnees.NOMS_BOTS.duplicate()
	noms.shuffle()
	var tous := Donnees.ORDRE.duplicate()
	tous.shuffle()
	var autres := tous.filter(func(x): return x != id)
	var a := [{"id": id, "habillage": Sauve.porte(id), "niveau": niv, "nom": Sauve.p.nom, "humain": true}]
	for i in 2: a.append({"id": autres[i], "habillage": randi() % 3 if randf() < 0.4 else 0, "niveau": niv, "nom": noms.pop_back(), "adresse": clampf(dif + 0.15, 0.2, 0.85)})
	if mode == "nuit": return {"mode": "nuit", "arene": "chene", "equipes": [a], "difficulte": 0.35, "rapide": true}
	tous.shuffle()
	var e := []
	for i in 3: e.append({"id": tous[i], "habillage": randi() % 3 if randf() < 0.4 else 0, "niveau": clampi(niv + randi_range(-1, 1), 1, 9), "nom": noms.pop_back(), "adresse": clampf(dif + randf_range(-0.12, 0.12), 0.0, 1.0)})
	return {"mode": "floraison", "arene": arene, "equipes": [a, e], "difficulte": dif, "rapide": true}

# ------------------------------------------------------------ héros

func _heros() -> void:
	if choisi == "": choisi = Sauve.p.choix
	habit = Sauve.porte(choisi)
	_fiche()

func _fiche() -> void:
	if choisi == "": choisi = Sauve.p.choix
	var id := choisi
	var s: Dictionary = Donnees.HEROS[id]
	var a := Sauve.possede(id)
	vitrine.cote_but = 1.35
	vitrine.zoom_but = 1.12
	vitrine.montre(id, habit)
	_entete(s.nom)
	var x := W * 0.44
	var l := W - MD - x
	var h := H - 100 - 150
	var p := Cadre.neuf(Rect2(x, 96, l, h), Color("1d4a43"))
	p.rayon = 40
	add_child(p)
	var d := Dessin.new()
	var niv := Sauve.niveau(id)
	var f := 1.0 + 0.05 * (niv - 1)
	d.f = func(c: Control):
		Style.ecrit(c, Vector2(34, 46), s.titre, 27, Color(s.couleur).lightened(0.35), 7)
		var r: String = s.role
		var lr := Style.largeur(r, 21, Style.gras()) + 34
		Style.barre(c, Rect2(l - lr - 28, 20, lr, 32), 1.0, Color(s.couleur), Color(0, 0, 0, 0.25), 3)
		Style.ecrit(c, Vector2(l - lr / 2 - 28, 44), r, 21, Color.WHITE, 5, Style.gras(), 1)
		var y := 176.0
		var pr := float(s.degats) * int(s.n)
		for i in 3:
			var q: Array = [["coeur", "Vie", int(s.pv * f), s.pv / 6300.0, Color("6fe04a")], ["cible", "Coup", int(pr * f) if s.genre != "nuage" else "%d ×6" % int(pr * f), pr / 2300.0, Color("ff7a5a")], ["vitesse", "Course", "%.1f" % s.vitesse, (s.vitesse - 3.4) / 1.3, Color("6fc4ff")]][i]
			var xx := 34 + i * (l - 60) / 3
			Style.image(c, q[0], Vector2(xx + 18, y), 36)
			Style.ecrit(c, Vector2(xx + 44, y - 2), str(q[2]), 26, Color.WHITE, 6)
			Style.ecrit(c, Vector2(xx + (l - 60) / 3 - 34, y - 3), q[1], 18, Color(1, 1, 1, 0.7), 0, Style.gras(), 2)
			Style.barre(c, Rect2(xx + 44, y + 8, (l - 60) / 3 - 78, 9), q[3], q[4], Color(0, 0, 0, 0.35), 2)
		Style.image(c, "cible", Vector2(52, 236), 34)
		Style.image(c, "eclair", Vector2(52, 292), 38)
	p.add_child(d)
	_texte(p, s.histoire, Rect2(34, 60, l - 68, 84), 21, Color(1, 1, 1, 0.82))
	_texte(p, s.tir_txt, Rect2(82, 214, l - 116, 50), 21)
	_texte(p, "%s. %s" % [s.super_nom, s.super_txt], Rect2(82, 270, l - 116, 50), 21, Style.OR.lightened(0.35))
	# habillages
	var y2 := h - 128.0
	var lb := (l - 340) / 3
	for i in 3:
		var g := Galet.neuf("", "", Color(s.couleur).darkened(0.1) if habit == i else Color("2c665d"), Rect2(28 + i * (lb + 8), y2, lb, 104), func():
			habit = i
			if a and Sauve.p.habillages[id].has(i):
				Sauve.p.porte[id] = i
				Sauve.sauver()
			va("fiche", false))
		p.add_child(g)
		var t := portrait(id, i)
		var e := Dessin.new()
		e.mouse_filter = MOUSE_FILTER_IGNORE
		var pos: bool = a and Sauve.p.habillages[id].has(i)
		e.f = func(c: Control):
			if t: c.draw_texture_rect(t, Rect2(lb / 2 - 38, 2, 76, 76), false, Color.WHITE if pos else Color(0.75, 0.8, 0.8))
			var n: String = Donnees.HABILLAGES[id][i]
			var tt := 16
			while Style.largeur(n, tt, Style.gras()) > lb - 12 and tt > 10: tt -= 1
			Style.ecrit(c, Vector2(lb / 2, 90), n, tt, Color.WHITE, 5, Style.gras(), 1)
			if not pos: Style.image(c, "cadenas", Vector2(lb - 22, 22), 30)
			elif Sauve.porte(id) == i: Style.image(c, "coche", Vector2(lb - 20, 20), 32)
		g.add_child(e)
	# action
	var r := Rect2(l - 292, y2, 264, 104)
	if not a:
		var g := Galet.neuf("Pas encore là", "cadenas", Color("5d7672"), r, Callable(), 26)
		g.sous = "Chemin ou Aventure"
		g.actif = false
		p.add_child(g)
	elif not Sauve.p.habillages[id].has(habit):
		var pr: int = Donnees.PRIX_HABILLAGE[habit]
		var g := Galet.neuf("", "", Style.LILAS if Sauve.p.graines >= pr else Color("6b6f86"), r, func():
			if Sauve.acheter_habillage(id, habit):
				Son.jouer("ui_achat")
				vitrine.fete()
			else: Son.jouer("ui_refus")
			va("fiche", false))
		g.prix = pr
		p.add_child(g)
		_titre_sur(g, "Habiller", r.size)
	elif niv < Donnees.NIVEAU_MAX:
		var pr: int = Donnees.PRIX_NIVEAU[niv + 1]
		var g := Galet.neuf("", "", Style.VERT if Sauve.p.graines >= pr else Color("6b8076"), r, func():
			if Sauve.acheter_niveau(id):
				Son.jouer("ui_achat")
				Son.jouer(id + "_voix_joie")
				vitrine.fete()
			else: Son.jouer("ui_refus")
			va("fiche", false))
		g.prix = pr
		p.add_child(g)
		_titre_sur(g, "Niveau %d" % (niv + 1), r.size)
	else:
		var g := Galet.neuf("Niveau max", "trophee", Style.OR, r, Callable(), 26)
		p.add_child(g)
	# bande des portraits
	var n := Donnees.ORDRE.size()
	var lp := minf(118.0, (W - MG - MD - 250) / n - 10)
	for i in n:
		var o: String = Donnees.ORDRE[i]
		var g := b("", "", Color(Donnees.HEROS[o].couleur) if o == id else Color("2a6058"), Rect2(MG + i * (lp + 10), H - 138, lp, 112), func():
			choisi = o
			habit = Sauve.porte(o)
			if Sauve.possede(o): Son.jouer(o + "_voix_choix")
			va("fiche", false))
		var t := portrait(o, Sauve.porte(o))
		var e := Dessin.new()
		e.mouse_filter = MOUSE_FILTER_IGNORE
		e.f = func(c: Control):
			if t: c.draw_texture_rect(t, Rect2(lp / 2 - 46, 2, 92, 92), false, Color.WHITE if Sauve.possede(o) else Color(0.12, 0.2, 0.2))
			else: Style.ecrit(c, Vector2(lp / 2, 60), o, 18, Color.WHITE, 4, null, 1)
			if not Sauve.possede(o): Style.image(c, "cadenas", Vector2(lp / 2, 52), 44)
			else: Style.ecrit(c, Vector2(lp - 8, 98), str(Sauve.niveau(o)), 22, Style.CREME, 6, null, 2)
			if o == Sauve.p.choix: Style.image(c, "coche", Vector2(16, 18), 30)
		g.add_child(e)
	if a:
		var pris: bool = Sauve.p.choix == id
		var g := b("Choisi" if pris else "Choisir", "coche" if pris else "", Color("3b7f77") if pris else Style.OR, Rect2(W - MD - 230, H - 138, 230, 112), func():
			Sauve.p.choix = id
			Sauve.sauver()
			Son.jouer(id + "_voix_joie")
			vitrine.fete()
			va("accueil"), 34)
		g.son = "ui_clic"

func _titre_sur(g: Galet, t: String, s: Vector2) -> void:
	var d := Dessin.new()
	d.mouse_filter = MOUSE_FILTER_IGNORE
	d.f = func(c: Control): Style.ecrit(c, Vector2(s.x / 2, 42), t, 29, Color.WHITE, 7, null, 1)
	g.add_child(d)

func _texte(p: Control, t: String, r: Rect2, taille: int, col := Style.CREME, al := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Style.etiquette(t, taille, col, Style.texte(), al)
	l.position = r.position
	l.size = r.size
	p.add_child(l)
	return l

# ------------------------------------------------------------ chemin des saisons

func _chemin() -> void:
	fond(0.62)
	_entete("Chemin des saisons")
	var s := ScrollContainer.new()
	s.position = Vector2(0, 96)
	s.size = Vector2(W, H - 96)
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.scroll_deadzone = 14
	add_child(s)
	var n := Donnees.CHEMIN.size()
	var pas := 190.0
	var c := Control.new()
	c.custom_minimum_size = Vector2(pas * n + 320, H - 96)
	c.mouse_filter = MOUSE_FILTER_PASS
	s.add_child(c)
	var hh := H - 96
	var pt := func(i: float) -> Vector2: return Vector2(180 + i * pas, hh * 0.5 + sin(i * 1.05) * hh * 0.15)
	var d := Dessin.new()
	d.mouse_filter = MOUSE_FILTER_IGNORE
	var rec: int = Sauve.p.record_petales
	d.f = func(x: Control):
		var l := PackedVector2Array()
		var fait := PackedVector2Array()
		var k := 0.0
		for i in n:
			var a: int = Donnees.CHEMIN[i - 1][0] if i > 0 else 0
			k = i - 1 + clampf(float(rec - a) / (Donnees.CHEMIN[i][0] - a), 0.0, 1.0)
			if rec < Donnees.CHEMIN[i][0]: break
		var t := -0.8
		while t <= n - 1:
			l.append(pt.call(t))
			if t <= k: fait.append(pt.call(t))
			t += 0.06
		Style.ruban(x, l, Style.ENCRE, 34)
		Style.ruban(x, l, Color("7a5a3c"), 22)
		if fait.size() > 1: Style.ruban(x, fait, Color("ff86a8"), 14)
	d.size = c.custom_minimum_size
	c.add_child(d)
	for i in n:
		var r: Array = Donnees.CHEMIN[i]
		var p: Vector2 = pt.call(float(i))
		var pris: bool = i < Sauve.p.chemin
		var dispo: bool = i == Sauve.p.chemin and rec >= r[0]
		var atteint: bool = rec >= r[0]
		var col := Style.OR if dispo else (Color("2f7a5a") if pris else (Color("8a6bf0") if atteint else Color("2a5a54")))
		var haut := i % 2 == 0
		var g := Galet.neuf("", "", col, Rect2(p.x - 74, p.y - 66, 148, 132), func(): if dispo: _prend(), 24)
		g.pulse = dispo
		g.rayon = 44
		if not dispo: g.son = ""
		c.add_child(g)
		var e := Dessin.new()
		e.mouse_filter = MOUSE_FILTER_IGNORE
		e.f = func(x: Control): _recompense(x, r, Vector2(74, 56), pris)
		g.add_child(e)
		var f := Dessin.new()
		f.mouse_filter = MOUSE_FILTER_IGNORE
		f.position = Vector2(p.x, p.y + (104 if haut else -84))
		f.f = func(x: Control):
			var t := str(r[0])
			Style.image(x, "petale", Vector2(-Style.largeur(t, 24) / 2 - 14, -8), 28)
			Style.ecrit(x, Vector2(8, 0), t, 24, Color.WHITE if atteint else Color(1, 1, 1, 0.65), 6, null, 1)
		c.add_child(f)
	s.set_deferred("scroll_horizontal", int(maxf(0.0, 180 + Sauve.p.chemin * pas - W / 2)))

func _recompense(x: Control, r: Array, c: Vector2, pris: bool) -> void:
	var m := Color(1, 1, 1, 0.45) if pris else Color.WHITE
	match r[1]:
		"graines":
			Style.image(x, "graine", c + Vector2(0, -12), 66, m)
			Style.ecrit(x, c + Vector2(0, 52), str(r[2]), 28, m, 7, null, 1)
		"heros":
			var t := portrait(r[2])
			if t: x.draw_texture_rect(t, Rect2(c.x - 54, c.y - 54, 108, 108), false, m)
			Style.ecrit(x, c + Vector2(0, 58), Donnees.nom(r[2]), 24, m, 7, null, 1)
		"habillage":
			var a := str(r[2]).split(":")
			var t := portrait(a[0], int(a[1]))
			if t: x.draw_texture_rect(t, Rect2(c.x - 50, c.y - 54, 100, 100), false, m)
			var n: String = Donnees.HABILLAGES[a[0]][int(a[1])]
			var tt := 18
			while Style.largeur(n, tt) > 132 and tt > 11: tt -= 1
			Style.ecrit(x, c + Vector2(0, 56), n, tt, m, 6, null, 1)
	if pris: Style.image(x, "coche", c + Vector2(48, -42), 40)

func _prend() -> void:
	var r := Sauve.prendre_palier()
	if r.is_empty(): return
	_offre([r], func(): va("chemin", false))

## Plein écran : on découvre ce qu'on gagne.
func _offre(l: Array, suite: Callable) -> void:
	_bloque = true
	var r: Array = l.pop_front()
	Son.jouer("ui_deblocage")
	Sauve.vibre(40)
	var v := Control.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = MOUSE_FILTER_STOP
	add_child(v)
	var gros := r[1] in ["heros", "habillage"] as bool
	var d := Dessin.new()
	d.anime = true
	d.mouse_filter = MOUSE_FILTER_IGNORE
	d.f = func(x: Control):
		var t: float = x.get("t")
		x.draw_rect(Rect2(-50, -50, W + 100, H + 100), Color(0.02, 0.1, 0.1, minf(0.9, t * 4)))
		var c := Vector2(W / 2, H * 0.44)
		var col := Style.OR if not gros else Donnees.couleur(str(r[2]).split(":")[0])
		for i in 16:
			var an := i * TAU / 16 + t * 0.25
			x.draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(an - 0.09) * 900, c + Vector2.from_angle(an + 0.09) * 900]), Color(col, 0.13))
		x.draw_texture_rect(FX.tex("doux"), Rect2(c - Vector2(330, 330), Vector2(660, 660)), false, Color(col, 0.6))
		var e := 1.0 + 0.8 * exp(-6.0 * t) * cos(13.0 * t)
		x.draw_set_transform(c, 0, Vector2.ONE * maxf(0.05, e))
		var ti := ""
		var so := ""
		if r[1] == "graines":
			Style.image(x, "graine", Vector2.ZERO, 230)
			ti = "+%d graines" % r[2]
			if r.size() > 3: so = "Tu l'avais déjà, voilà de quoi compenser"
		else:
			var a := str(r[2]).split(":")
			var h := int(a[1]) if a.size() > 1 else 0
			var tx := portrait(a[0], h)
			if tx: x.draw_texture_rect(tx, Rect2(-215, -225, 430, 430), false)
			ti = Donnees.nom(a[0]) if r[1] == "heros" else Donnees.HABILLAGES[a[0]][h]
			so = Donnees.HEROS[a[0]].titre if r[1] == "heros" else "Nouvel habillage pour " + Donnees.nom(a[0])
		x.draw_set_transform(Vector2.ZERO)
		Style.ecrit(x, Vector2(W / 2, H * 0.83), ti, 66, Color.WHITE, 16, null, 1)
		if so != "": Style.ecrit(x, Vector2(W / 2, H * 0.83 + 42), so, 27, Style.CREME, 7, Style.gras(), 1)
		if t > 1.0: Style.ecrit(x, Vector2(W / 2, H - 24), "Touche pour continuer", 20, Color(1, 1, 1, 0.5 + 0.3 * sin(t * 4)), 4, Style.gras(), 1)
	v.add_child(d)
	if r[1] == "heros": Son.jouer(str(r[2]) + "_voix_joie")
	v.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and float(d.t) > 0.5:
			v.queue_free()
			_bloque = false
			if l.size(): _offre(l, suite)
			else: suite.call())

# ------------------------------------------------------------ quêtes

func _quetes() -> void:
	fond(0.6)
	_entete("Quêtes du jour")
	var h := 126.0
	var l := minf(1000.0, W - 160)
	for i in Sauve.p.quetes.size():
		var q: Dictionary = Sauve.p.quetes[i]
		var y: float = H / 2 - 190 + i * (h + 16)
		var fini: bool = q.fait >= q.n
		var p := Cadre.neuf(Rect2(W / 2 - l / 2, y, l, h), Color("2f7a5a") if q.pris else Color("1d4a43"))
		add_child(p)
		var d := Dessin.new()
		d.f = func(x: Control):
			Style.image(x, "coche" if q.pris else {"depot": "goutte", "ko": "crane", "victoire": "trophee", "super": "eclair", "vol": "arbre", "vague": "lune", "soin": "arbre", "cosse": "petale"}.get(q.id, "quetes"), Vector2(68, 58), 72)
			Style.ecrit(x, Vector2(124, 52), Sauve.quete_txt(q), 30, Color.WHITE, 7)
			Style.barre(x, Rect2(126, 72, l - 460, 20), float(q.fait) / q.n, Style.OR if fini else Style.BLEU)
			Style.ecrit(x, Vector2(126 + (l - 460) / 2, 90), "%d / %d" % [q.fait, q.n], 20, Color.WHITE, 6, null, 1)
			if not fini and not q.pris:
				Style.image(x, "graine", Vector2(l - 180, 56), 50)
				Style.ecrit(x, Vector2(l - 146, 68), str(q.gain), 34, Style.CREME, 8)
		p.add_child(d)
		if fini and not q.pris:
			var g := Galet.neuf("+%d" % q.gain, "graine", Style.OR, Rect2(l - 268, 22, 236, 80), func():
				q.pris = true
				Sauve.p.graines += q.gain
				Sauve.sauver()
				_offre([[0, "graines", q.gain]], func(): va("quetes", false)), 34)
			g.pulse = true
			p.add_child(g)
	dessin(func(d: Control): Style.ecrit(d, Vector2(W / 2, H - 30), "Trois nouvelles quêtes chaque jour.", 22, Color(1, 1, 1, 0.75), 5, Style.gras(), 1))

# ------------------------------------------------------------ aventure

func _aventure() -> void:
	fond(0.62)
	_entete("Aventure")
	var n := Donnees.CHAPITRES.size()
	var s := ScrollContainer.new()
	s.position = Vector2(0, 90)
	s.size = Vector2(W, H - 90)
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.scroll_deadzone = 14
	add_child(s)
	var pas := 214.0
	var hh := H - 90
	var c := Control.new()
	c.custom_minimum_size = Vector2(pas * n + 200, hh)
	c.mouse_filter = MOUSE_FILTER_PASS
	s.add_child(c)
	var pt := func(i: float) -> Vector2: return Vector2(170 + i * pas, hh * 0.45 + sin(i * 1.3 + 0.5) * hh * 0.17)
	var d := Dessin.new()
	d.mouse_filter = MOUSE_FILTER_IGNORE
	d.f = func(x: Control):
		var l := PackedVector2Array()
		var f := PackedVector2Array()
		var t := 0.0
		while t <= n - 1:
			l.append(pt.call(t))
			if t <= Sauve.p.chapitre: f.append(pt.call(t))
			t += 0.05
		Style.ruban(x, l, Style.ENCRE, 30)
		Style.ruban(x, l, Color("6b4f38"), 18)
		if f.size() > 1: Style.ruban(x, f, Style.VERT, 12)
	d.size = c.custom_minimum_size
	c.add_child(d)
	for i in n:
		var ch: Dictionary = Donnees.CHAPITRES[i]
		var p: Vector2 = pt.call(float(i))
		var fait: bool = i < Sauve.p.chapitre
		var dispo: bool = i <= Sauve.p.chapitre
		var col: Color = {"clairiere": Color("4fae4a"), "automne": Color("e0803a"), "marais": Color("7a5ad8"), "givre": Color("5aa8e0"), "chene": Color("3f56b8")}[ch.arene]
		var g := Galet.neuf("", "", col if dispo else Color("3a5551"), Rect2(p.x - 66, p.y - 66, 132, 128), func():
			chapitre = i
			va("chapitre"))
		g.rayon = 56
		g.actif = dispo
		g.pulse = i == Sauve.p.chapitre
		c.add_child(g)
		var e := Dessin.new()
		e.mouse_filter = MOUSE_FILTER_IGNORE
		e.f = func(x: Control):
			if not dispo: Style.image(x, "cadenas", Vector2(66, 58), 58)
			else:
				Style.image(x, {"floraison": "arbre", "nuit": "lune", "final": "goutte"}[ch.mode], Vector2(66, 48), 60)
				Style.ecrit(x, Vector2(66, 104), str(i + 1), 32, Color.WHITE, 8, null, 1)
			if fait: Style.image(x, "coche", Vector2(112, 16), 44)
		g.add_child(e)
		var t := Style.etiquette(ch.titre if dispo else "...", 21, Color.WHITE, Style.gras(), HORIZONTAL_ALIGNMENT_CENTER, 6)
		t.position = Vector2(p.x - 96, p.y + 68)
		t.size = Vector2(192, 60)
		c.add_child(t)
	s.set_deferred("scroll_horizontal", int(maxf(0.0, 170 + Sauve.p.chapitre * pas - W / 2)))

func _regle_chapitre() -> Dictionary:
	var ch: Dictionary = Donnees.CHAPITRES[chapitre]
	var id: String = Sauve.p.choix
	var niv := Sauve.niveau(id)
	var a := [{"id": id, "habillage": Sauve.porte(id), "niveau": niv, "nom": Sauve.p.nom, "humain": true}]
	for x: String in ch.allies:
		var k := x if x != id else ("braise" if id != "braise" else "pic")
		a.append({"id": k, "niveau": maxi(niv, 1 + chapitre / 3), "nom": Donnees.nom(k), "adresse": 0.55})
	var e := []
	var dif: float = ch.regle.difficulte
	for x: String in ch.get("adverses", []): e.append({"id": x, "niveau": 1 + chapitre / 3, "nom": Donnees.nom(x), "adresse": dif, "habillage": 1 if chapitre == 8 else (e.size() % 3 if e.any(func(q): return q.id == x) else 0)})
	var r := {"mode": ch.mode, "arene": ch.arene, "equipes": [a, e] if e.size() else [a], "chapitre": chapitre}
	r.merge(ch.regle)
	return r

func _chapitre() -> void:
	fond(0.6)
	_entete("Chapitre %d" % (chapitre + 1))
	var ch: Dictionary = Donnees.CHAPITRES[chapitre]
	var l := minf(1040.0, W - 140)
	var p := Cadre.neuf(Rect2(W / 2 - l / 2, 112, l, H - 270), Color("1d4a43"))
	p.rayon = 46
	add_child(p)
	var r: Dictionary = ch.regle
	var but := ""
	match ch.mode:
		"floraison": but = "Fais fleurir ton arbre : %d gouttes avant les autres." % r.objectif
		"nuit": but = "Protège le vieux chêne pendant %d vagues%s." % [r.vagues, ", et tiens face au Grand Sec" if r.get("boss", false) else ""]
		"final": but = "Verse %d gouttes au Grand Sec. Frappe-le seulement pour l'ébranler." % r.objectif
	if r.has("avance"): but += " Ils ont %d gouttes d'avance." % r.avance[1]
	if r.get("source", 1.0) > 1.0: but += " La source est folle."
	if r.get("source", 1.0) < 1.0: but += " La source coule à peine."
	var d := Dessin.new()
	var hp := H - 270
	d.f = func(x: Control):
		Style.ecrit(x, Vector2(l / 2, 66), ch.titre, 46, Style.CREME, 12, null, 1)
		Style.ecrit(x, Vector2(l / 2, 100), Donnees.ARENES[ch.arene].nom, 24, Style.OR, 6, Style.gras(), 1)
		var q := _regle_chapitre()
		var y := hp - 172
		for k in q.equipes.size():
			for i in 3:
				var o: Dictionary = q.equipes[k][i]
				var t := portrait(o.id, o.get("habillage", 0))
				var xx: float = (60 + i * 138) if k == 0 else (l - 190 - i * 138)
				Style.bloc(x, Rect2(xx, y, 128, 130), Donnees.ALLIE.darkened(0.15) if k == 0 else Donnees.ADVERSE.darkened(0.1), 40, 6, i, false)
				if t: x.draw_texture_rect(t, Rect2(xx + 4, y, 120, 120), false)
		if q.equipes.size() < 2:
			for i in 3:
				var xx := l - 190 - i * 138
				Style.bloc(x, Rect2(xx, y, 128, 130), Color("9a5a2e"), 40, 6, i, false)
				var t := portrait(["sec_rampant", "sec_cracheur", "grand_sec" if r.get("boss", false) or ch.mode == "final" else "sec_colosse"][i])
				if t: x.draw_texture_rect(t, Rect2(xx + 4, y, 120, 120), false)
		Style.ecrit(x, Vector2(l / 2, y + 80), "contre", 28, Color.WHITE, 8, null, 1)
	p.add_child(d)
	_texte(p, but, Rect2(80, 116, l - 160, 90), 27, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	var gain := 40 + 15 * chapitre
	b("Partir", "jouer", Style.OR, Rect2(W / 2 - 200, H - 140, 400, 108), func(): dialogue(ch.avant, func(): lance.emit(_regle_chapitre())), 46)
	if chapitre >= Sauve.p.chapitre:
		dessin(func(x: Control):
			Style.image(x, "graine", Vector2(W / 2 + 250, H - 90), 46)
			Style.ecrit(x, Vector2(W / 2 + 280, H - 78), "+%d" % gain, 32, Style.CREME, 8))

var _dial: Array = []
var _suite: Callable
var _dial_i := 0
func dialogue(l: Array, suite: Callable) -> void:
	_dial = l
	_suite = suite
	_dial_i = 0
	va("dialogue")

func _dialogue() -> void:
	fond(0.35)
	var v := Control.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = MOUSE_FILTER_STOP
	add_child(v)
	var e := {"i": _dial_i, "t": 0.0, "son": 0.0}
	var d := Dessin.new()
	d.anime = true
	d.mouse_filter = MOUSE_FILTER_IGNORE
	var l := minf(1180.0, W - 120)
	var hb := 190.0
	var r := Rect2(W / 2 - l / 2, H - hb - 36, l, hb)
	var suite := _suite
	d.f = func(x: Control):
		if e.i >= _dial.size(): return
		var q: Array = _dial[e.i]
		var t: float = x.get("t") - e.t
		var gauche: bool = _cote_dial(e.i)
		var col := Donnees.couleur(q[0]) if q[0] != "" else Color("3f7a70")
		if q[0] != "":
			var tx := portrait(q[0], Sauve.porte(q[0]) if q[0] == Sauve.p.choix else 0)
			var k := 1.0 - pow(1.0 - clampf(t / 0.22, 0, 1), 3.0)
			var tp := minf(470.0, H - hb - 30)
			if tx: x.draw_texture_rect(tx, Rect2(r.position.x + (10 if gauche else l - tp - 10) + (1.0 - k) * (-60 if gauche else 60), r.position.y - tp + 26 + 5 * sin(t * 7.0) * maxf(0.0, 1.0 - t * 0.7), tp, tp), false, Color(1, 1, 1, k))
		Style.bloc(x, r, Color("1d4a43"), 44, 9, 4, false)
		if q[0] != "":
			var n := Donnees.nom(q[0])
			var ln := Style.largeur(n, 32) + 56
			Style.bloc(x, Rect2(r.position.x + (50 if gauche else l - ln - 50), r.position.y - 32, ln, 60), col, 26, 6, 2, false)
			Style.ecrit(x, Vector2(r.position.x + (50 + ln / 2 if gauche else l - ln / 2 - 50), r.position.y + 8), n, 32, Color.WHITE, 8, null, 1)
		var txt: String = q[1]
		var nb := mini(txt.length(), int(t * 46.0))
		var f := Style.gras()
		var lig := _coupe(txt, f, 34, l - 130)
		var y := r.position.y + 84 - (lig.size() - 1) * 6 + (0 if lig.size() > 1 else 18)
		var reste := nb
		for s: String in lig:
			if reste <= 0: break
			Style.ecrit(x, Vector2(r.position.x + 64, y), s.substr(0, reste), 34, Style.CREME if q[0] != "" else Style.OR.lightened(0.4), 0, f)
			reste -= s.length()
			y += 42
		if nb < txt.length() and t - e.son > 0.07:
			e.son = t
			Son.jouer("texte", null, -12.0, {"mousse": 0.7, "glouk": 0.85, "aman": 0.75, "pic": 1.05, "luce": 1.5, "hulotte": 1.25, "motte": 1.15}.get(q[0], 1.0))
		if nb >= txt.length(): Style.image(x, "jouer", r.end - Vector2(56, 52 + 4 * sin(t * 5)), 38)
	v.add_child(d)
	v.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and e.i < _dial.size():
			if (d.t - e.t) * 46.0 < _dial[e.i][1].length(): e.t = d.t - 100.0
			else:
				e.i += 1
				_dial_i = e.i
				e.t = d.t
				e.son = 0.0
				Son.jouer("ui_clic", null, -8.0)
				if e.i >= _dial.size(): suite.call())
	var g := b("Passer", "", Color("2c7f77"), Rect2(W - MD - 170, 22, 170, 62), func():
		if e.i < _dial.size():
			e.i = _dial.size()
			suite.call(), 26)
	g.son = "ui_retour"

func _cote_dial(i: int) -> bool:
	var noms: Array = []
	for k in i + 1:
		if not noms.has(_dial[k][0]): noms.append(_dial[k][0])
	return noms.find(_dial[i][0]) % 2 == 0

func _coupe(t: String, f: Font, taille: int, l: float) -> Array:
	var r: Array = []
	var s := ""
	for m in t.split(" "):
		var q := m if s == "" else s + " " + m
		if f.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > l:
			r.append(s + " ")
			s = m
		else: s = q
	r.append(s)
	return r

# ------------------------------------------------------------ réglages

func _reglages() -> void:
	fond(0.6)
	_entete("Réglages")
	var l := minf(1180.0, W - 120)
	var p := Cadre.neuf(Rect2(W / 2 - l / 2, 108, l, H - 140), Color("1d4a43"))
	p.rayon = 44
	add_child(p)
	var r: Dictionary = Sauve.p.reglages
	var m := l / 2
	p.add_child(Curseur.neuf("Musique", Rect2(44, 34, m - 70, 56), r.musique, func(k): r.musique = k; Son.volumes(r.musique, r.effets)))
	p.add_child(Curseur.neuf("Effets", Rect2(44, 104, m - 70, 56), r.effets, func(k): r.effets = k; Son.volumes(r.musique, r.effets)))
	var y := 186.0
	for x in [["vibration", "Vibrations"], ["secousse", "Secousses d'écran"], ["gaucher", "Commandes inversées"]]:
		var g := Galet.neuf(x[1], "coche" if r[x[0]] else "croix", Color("2f8f5a") if r[x[0]] else Color("5a6f6b"), Rect2(40, y, m - 70, 70), func():
			r[x[0]] = not r[x[0]]
			Sauve.sauver()
			va("reglages", false), 26)
		g.align = 0
		p.add_child(g)
		y += 82
	var d := Dessin.new()
	d.f = func(c: Control): Style.ecrit(c, Vector2(m + 30, 62), "Image", 28, Style.CREME, 6)
	p.add_child(d)
	for i in 3:
		var g := Galet.neuf(["Légère", "Belle", "Superbe"][i], "", Style.OR if r.qualite == i else Color("2c665d"), Rect2(m + 30 + i * (m - 60) / 3, 80, (m - 60) / 3 - 10, 72), func():
			r.qualite = i
			r.auto_qualite = false
			Sauve.sauver()
			Main.qualite()
			va("reglages", false), 26)
		p.add_child(g)
	p.add_child(Galet.neuf("Refaire la leçon", "main", Color("2f9bd8"), Rect2(m + 30, 186, m - 70, 70), func(): lance.emit(regle_lecon()), 26))
	p.add_child(Galet.neuf("Changer de nom", "heros", Color("8a6bf0"), Rect2(m + 30, 268, m - 70, 70), func(): va("nom"), 26))
	_texte(p, "Sève 1.0, un jeu de Julien. Hors ligne, sans pub, sans achat.\nPolices Bagel Fat One et Baloo 2 (OFL). Instruments FluidR3 (MIT). Moteur Godot (MIT).", Rect2(m + 34, 352, m - 78, 110), 18, Color(1, 1, 1, 0.7))

func _nom() -> void:
	fond(0.6)
	_entete("Ton nom")
	var e := LineEdit.new()
	e.text = Sauve.p.nom
	e.max_length = 12
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.add_theme_font_override("font", Style.titre())
	e.add_theme_font_size_override("font_size", 48)
	var s := StyleBoxFlat.new()
	s.bg_color = Color("0f2e2a")
	s.set_corner_radius_all(40)
	s.set_border_width_all(5)
	s.border_color = Style.OR
	s.content_margin_left = 30
	s.content_margin_right = 30
	e.add_theme_stylebox_override("normal", s)
	e.add_theme_stylebox_override("focus", s)
	e.position = Vector2(W / 2 - 280, 130)
	e.size = Vector2(560, 96)
	add_child(e)
	b("C'est moi", "coche", Style.VERT, Rect2(W / 2 - 160, 250, 320, 88), func():
		var t := e.text.strip_edges()
		if t != "": Sauve.p.nom = t
		Sauve.sauver()
		retour(), 34)
	e.grab_focus.call_deferred()

static func regle_lecon() -> Dictionary:
	return {"mode": "entrainement", "arene": "clairiere", "objectif": 99, "duree": 9999.0, "equipes": [[{"id": Sauve.p.choix, "habillage": Sauve.porte(Sauve.p.choix), "niveau": 1, "nom": Sauve.p.nom, "humain": true}], []]}

# ------------------------------------------------------------ résultats

func _resultats() -> void:
	fond(0.72)
	var r := resultat
	var g := gains
	var v: bool = r.gagnant == 0
	var titre := "Victoire" if v else "Défaite"
	if r.mode == "nuit" and not g.has("chapitre"): titre = "Vague %d" % r.vague
	dessin(func(d: Control):
		Style.ecrit(d, Vector2(W / 2, 74), titre, 62, Style.OR if v or titre != "Défaite" else Color("b9c9d4"), 16, null, 1)
		if r.mode == "floraison": Style.ecrit(d, Vector2(W / 2, 110), "%d à %d" % [r.score[0], r.score[1]], 28, Color.WHITE, 7, null, 1)
		elif g.get("record", false): Style.ecrit(d, Vector2(W / 2, 110), "Nouveau record", 28, Style.OR, 7, null, 1))
	# meilleurs
	var mvp := {}
	var best := -1.0
	for j: Dictionary in r.joueurs:
		var s: Dictionary = j.stats
		var n: float = s.depots * 130.0 + s.vols * 200.0 + s.ko * 350.0 + s.degats * 0.09 + s.soins * 0.09 - s.morts * 120.0
		j["note"] = n
		if n > best: best = n; mvp = j
	var e := [[], []]
	for j: Dictionary in r.joueurs: e[j.equipe].append(j)
	var cols := 2 if e[1].size() else 1
	var l := minf(620.0, (W - 90) / 2)
	for k in cols:
		var x0 := W / 2 - l - 12 if k == 0 and cols == 2 else (W / 2 + 12 if k == 1 else W / 2 - l / 2)
		for i in e[k].size():
			var j: Dictionary = e[k][i]
			var p := Cadre.neuf(Rect2(x0, 132 + i * 112, l, 102), (Color("2467a8") if k == 0 else Color("a8374a")) if not j.humain else Color("4f8f1f"))
			p.rayon = 36
			add_child(p)
			var d := Dessin.new()
			d.f = func(c: Control):
				var t := portrait(j.id, j.habillage)
				if t: c.draw_texture_rect(t, Rect2(10, -4, 100, 100), false)
				Style.ecrit(c, Vector2(118, 42), j.nom, 27, Color.WHITE, 7)
				if j == mvp:
					Style.image(c, "trophee", Vector2(136, 70), 32)
					Style.ecrit(c, Vector2(158, 78), "Pilier", 20, Style.OR, 5, Style.gras())
				else: Style.ecrit(c, Vector2(118, 76), Donnees.nom(j.id), 20, Color(1, 1, 1, 0.75), 4, Style.gras())
				var s: Dictionary = j.stats
				var xx := l - 330
				for q in [["goutte", s.depots], ["crane", s.ko], ["cible", s.degats]]:
					Style.image(c, q[0], Vector2(xx, 46), 36)
					var tx: String = str(q[1]) if q[1] < 10000 else "%.1fk" % (q[1] / 1000.0)
					Style.ecrit(c, Vector2(xx + 24, 57), tx, 26, Color.WHITE, 6)
					xx += 96 if q[0] != "crane" else 92
			p.add_child(d)
	# gains
	var d := Dessin.new()
	d.anime = true
	var y := 132.0 + 3 * 112 + 10
	d.f = func(c: Control):
		var k := clampf((float(c.get("t")) - 0.3) / 0.8, 0.0, 1.0)
		var items: Array = []
		if g.get("petales", 0) != 0: items.append(["petale", int(g.petales * k), Color("ffb3c8") if g.petales > 0 else Color("b9c9d4")])
		if g.get("graines", 0) != 0: items.append(["graine", int(g.graines * k), Color("d6ff9a")])
		var x := MG + 40.0
		for q in items:
			Style.image(c, q[0], Vector2(x + 24, H - 74), 62)
			Style.ecrit(c, Vector2(x + 62, H - 58), ("%+d" % q[1]), 44, q[2], 11)
			x += 190
		if g.get("serie", 0) >= 2: Style.ecrit(c, Vector2(x + 10, H - 62), "Série de %d" % g.serie, 26, Style.OR, 7, Style.gras())
	add_child(d)
	b("Continuer", "", Style.OR, Rect2(W - MD - 300, H - 122, 300, 94), _apres_resultats, 38)
	if not g.has("chapitre") or not v:
		b("Rejouer", "", Color("2f9bd8"), Rect2(W - MD - 560, H - 122, 244, 94), func(): lance.emit(_regle_chapitre() if g.has("chapitre") else regle_rapide(Sauve.p.choix, r.mode, _arene_du_moment())), 32)

func _apres_resultats() -> void:
	var g := gains
	var suite := func(): va("aventure" if g.has("chapitre") else "accueil", false)
	var fin := func():
		if g.has("offres") and g.offres.size(): _offre(g.offres, suite)
		else: suite.call()
	if g.has("chapitre") and resultat.gagnant == 0: dialogue(Donnees.CHAPITRES[g.chapitre].apres, fin)
	else: fin.call()
