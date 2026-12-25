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
	if nom in ["accueil", "resultats", "salon"]: pile.clear()
	elif nom == "aventure": pile.assign(["accueil"])
	_bloque = false
	if vitrine and nom != "accueil": vitrine.compagnie([])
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
	if ecran in ["dialogue", "resultats", "salon"]: return true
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
	var dec := 164.0 if ecran == "accueil" else 0.0
	var l := [["ambre", "ambre", 138.0], ["graine", "graines", 158.0]]
	var x := W - MD - dec
	for o: Array in l:
		x -= o[2]
		var p := Cadre.neuf(Rect2(x, 20, o[2] - 8, 58), Color("1d4a43"))
		p.rayon = 28
		p.epais = 5
		add_child(p)
		var d := Dessin.new()
		d.f = func(c: Control):
			Style.image(c, o[0], Vector2(32, 26), 40)
			var t := str(Sauve.p[o[1]]) if Sauve.p[o[1]] < 100000 else "%dk" % (Sauve.p[o[1]] / 1000)
			Style.ecrit(c, Vector2(58, 37), t, 28, Style.CREME, 7)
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

func _accueil() -> void: pass
func _arene_du_moment() -> String: return Rencontre.arene_du_moment(Sauve.p.mode)
static func regle_rapide(id: String, mode: String, arene: String) -> Dictionary: return Rencontre.regle(id, mode, arene)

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
		var ra: Dictionary = Donnees.RARETES[s.rarete]
		var lt := Style.largeur(ra.nom, 19, Style.gras()) + 28
		Style.barre(c, Rect2(52 + Style.largeur(s.titre, 27), 22, lt, 28), 1.0, Color(ra.couleur), Color(0, 0, 0, 0.25), 3)
		Style.ecrit(c, Vector2(52 + Style.largeur(s.titre, 27) + lt / 2, 43), ra.nom, 19, Color.WHITE, 5, Style.gras(), 1)
		var r: String = s.role
		var lr := Style.largeur(r, 21, Style.gras()) + 34
		Style.barre(c, Rect2(l - lr - 28, 20, lr, 32), 1.0, Color(s.couleur), Color(0, 0, 0, 0.25), 3)
		Style.ecrit(c, Vector2(l - lr / 2 - 28, 44), r, 21, Color.WHITE, 5, Style.gras(), 1)
		var ps: bool = s.has("passif")
		var y := 148.0 if ps else 176.0
		# ce que vaut une salve entière : les lunes touchent aussi au retour, le souffle brûle ensuite
		var pr := float(s.degats) * int(s.n) * (2.0 if s.genre == "lunes" else 1.0) + float(s.get("brulure", 0))
		if s.genre == "tentacule": pr = s.degats
		pr += float(s.get("boum", 0))
		if s.has("pointe"): pr *= 1.0 + float(s.pointe)
		var fois: int = {"nuage": 6, "arc": 3, "scie": 2}.get(s.genre, 1)
		for i in 3:
			var q: Array = [["coeur", "Vie", int(s.pv * f), s.pv / 6300.0, Color("6fe04a")], ["cible", "Coup", int(pr * f) if fois == 1 else "%d x%d" % [int(pr * f), fois], pr * (1.0 + 0.5 * (fois - 1)) / 2300.0, Color("ff7a5a")], ["vitesse", "Course", "%.1f" % s.vitesse, (s.vitesse - 3.4) / 1.3, Color("6fc4ff")]][i]
			var xx := 34 + i * (l - 60) / 3
			Style.image(c, q[0], Vector2(xx + 18, y), 36)
			Style.ecrit(c, Vector2(xx + 44, y - 2), str(q[2]), 26, Color.WHITE, 6)
			Style.ecrit(c, Vector2(xx + (l - 60) / 3 - 34, y - 3), q[1], 18, Color(1, 1, 1, 0.7), 0, Style.gras(), 2)
			Style.barre(c, Rect2(xx + 44, y + 8, (l - 60) / 3 - 78, 9), q[3], q[4], Color(0, 0, 0, 0.35), 2)
		Style.image(c, "cible", Vector2(52, 200 if ps else 236), 34)
		Style.image(c, "eclair", Vector2(52, 249 if ps else 292), 38)
		if ps: Style.image(c, "etoile", Vector2(52, 300), 36)
	p.add_child(d)
	if s.has("passif"):
		_texte(p, s.histoire, Rect2(34, 58, l - 68, 60), 19, Color(1, 1, 1, 0.82))
		_texte(p, s.tir_txt, Rect2(82, 180, l - 116, 46), 19)
		_texte(p, "%s. %s" % [s.super_nom, s.super_txt], Rect2(82, 230, l - 116, 46), 19, Style.OR.lightened(0.35))
		_texte(p, "%s. %s" % [s.passif, s.passif_txt], Rect2(82, 280, l - 116, 46), 19, Color(Donnees.RARETES.mythique.couleur).lightened(0.55))
	else:
		_texte(p, s.histoire, Rect2(34, 60, l - 68, 84), 21, Color(1, 1, 1, 0.82))
		_texte(p, s.tir_txt, Rect2(82, 214, l - 116, 60), 21)
		_texte(p, "%s. %s" % [s.super_nom, s.super_txt], Rect2(82, 288, l - 116, 60), 21, Style.OR.lightened(0.35))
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
		var pr: int = Donnees.RARETES[s.rarete].prix
		var g := Galet.neuf("", "", Color("f08a1f") if Sauve.p.ambre >= pr else Color("6f7a70"), r, func():
			if Sauve.paie("ambre", pr):
				var recu := Sauve.donne("heros", id)
				Sauve.sauver()
				_offre([[0] + recu], func(): va("fiche", false))
			else:
				Son.jouer("ui_refus")
				_mot_bas("Il te manque %d d'ambre. Les cosses et le chemin en donnent aussi." % (pr - Sauve.p.ambre)))
		g.prix = pr
		g.monnaie = "ambre"
		p.add_child(g)
		_titre_sur(g, "Accueillir", r.size)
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
	var lp := 112.0
	var sc := ScrollContainer.new()
	# les bouts de la bande se fondent au lieu d'être tranchés
	var voile := TextureRect.new()
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.03, 0.965, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	voile.texture = gt
	voile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	voile.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	voile.mouse_filter = MOUSE_FILTER_IGNORE
	voile.position = Vector2(MG - 26, H - 146)
	voile.size = Vector2(W - MG - MD - 224, 146)
	add_child(voile)
	sc.size = voile.size
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.scroll_deadzone = 14
	voile.add_child(sc)
	var bande := Control.new()
	bande.custom_minimum_size = Vector2(n * (lp + 8) + 56, 146)
	bande.mouse_filter = MOUSE_FILTER_PASS
	sc.add_child(bande)
	for i in n:
		var o: String = Donnees.ORDRE[i]
		var ra := Color(Donnees.RARETES[Donnees.HEROS[o].rarete].couleur)
		var g := Galet.neuf("", "", ra if o == id else ra.darkened(0.5).lerp(Color("2a6058"), 0.4), Rect2(28 + i * (lp + 8), 10, lp, 112), func():
			choisi = o
			habit = Sauve.porte(o)
			if Sauve.possede(o): Son.jouer(o + "_voix_choix")
			va("fiche", false))
		bande.add_child(g)
		var t := portrait(o, Sauve.porte(o))
		var e := Dessin.new()
		e.mouse_filter = MOUSE_FILTER_IGNORE
		e.f = func(c: Control):
			if t: c.draw_texture_rect(t, Rect2(lp / 2 - 46, 2, 92, 92), false, Color.WHITE if Sauve.possede(o) else Color(0.12, 0.2, 0.2))
			else: Style.ecrit(c, Vector2(lp / 2, 60), Donnees.nom(o), 18, Color.WHITE, 4, null, 1)
			if not Sauve.possede(o): Style.image(c, "cadenas", Vector2(lp / 2, 52), 44)
			else: Style.ecrit(c, Vector2(lp - 8, 98), str(Sauve.niveau(o)), 22, Style.CREME, 6, null, 2)
			if o == Sauve.p.choix: Style.image(c, "coche", Vector2(16, 18), 30)
		g.add_child(e)
	sc.set_deferred("scroll_horizontal", int(maxf(0.0, Donnees.ORDRE.find(id) * (lp + 8) - sc.size.x / 2 + lp / 2)))
	if a:
		var pris: bool = Sauve.p.choix == id
		var g := b("Choisi" if pris else "Choisir", "coche" if pris else "", Color("3b7f77") if pris else Style.OR, Rect2(W - MD - 230, H - 138, 230, 112), func():
			Sauve.p.choix = id
			Sauve.sauver()
			Son.jouer(id + "_voix_joie")
			vitrine.fete()
			va("accueil"), 34)
		g.son = "ui_clic"
	elif not (is_instance_valid(Salon.actif) and Salon.actif.etat == "salon"): b("Essayer", "main", Color("2f9bd8"), Rect2(W - MD - 230, H - 138, 230, 112), func(): lance.emit(regle_essai(id, habit)), 32)

func _mot_bas(_t: String) -> void: pass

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

func _recompense(x: Control, r: Array, c: Vector2, pris: bool, k := 1.0) -> void:
	x.draw_set_transform(c, 0, Vector2.ONE * k)
	c = Vector2.ZERO
	var m := Color(1, 1, 1, 0.45) if pris else Color.WHITE
	match r[1]:
		"graines":
			Style.image(x, "graine", c + Vector2(0, -12), 66, m)
			Style.ecrit(x, c + Vector2(0, 52), str(r[2]), 28, m, 7, null, 1)
		"ambre":
			Style.image(x, "ambre", c + Vector2(0, -12), 66, m)
			Style.ecrit(x, c + Vector2(0, 52), str(r[2]), 28, m, 7, null, 1)
		"cosse":
			Style.cosse(x, int(r[2]), c + Vector2(0, -12), 92, m)
			Style.ecrit(x, c + Vector2(0, 50), Saison.COSSES[int(r[2])].nom, 17, m, 5, null, 1)
		"emote":
			Style.image(x, "e_" + str(r[2]), c + Vector2(0, -12), 70, m)
			Style.ecrit(x, c + Vector2(0, 50), "Bulle", 18, m, 5, null, 1)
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
	if pris: Style.image(x, "coche", c + Vector2(44, -40), 40)
	x.draw_set_transform(Vector2.ZERO)

func _prend() -> void:
	var r := Sauve.prendre_palier()
	if r.is_empty(): return
	_offre([r], func(): va("chemin", false))

## Plein écran : on découvre ce qu'on gagne.
func _offre(l: Array, suite: Callable) -> void:
	_bloque = true
	l = l.duplicate()
	var r: Array = l.pop_front()
	# un doublon de héros garde sa carte : la rareté se fête, l'ambre vient ensuite
	var ho: String = r[2] if r[1] == "heros" else (r[3] if r.size() > 3 and Donnees.HEROS.has(r[3]) else "")
	var rare: String = Donnees.HEROS[ho].rarete if ho != "" else ""
	var retard: float = {"legendaire": 1.23, "mythique": 2.0}.get(rare, 0.0)
	var lueur := Color(Donnees.RARETES[rare].couleur) if retard > 0.0 else Color.WHITE
	if ho != "": Son.jouer("carte_" + Donnees.HEROS[ho].rarete)
	else: Son.jouer({"ambre": "ambre", "graines": "ui_petales", "titre": "succes"}.get(r[1], "ui_deblocage"))
	Sauve.vibre(40)
	var v := Control.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = MOUSE_FILTER_STOP
	add_child(v)
	var gros := r[1] in ["heros", "habillage"] as bool
	var ra: Dictionary = Donnees.RARETES[Donnees.HEROS[r[2]].rarete] if r[1] == "heros" else {}
	# le héros en personne : il débarque, puis il pose
	var sc: SubViewport = null
	var co: Corps = null
	if gros:
		var a0 := str(r[2]).split(":")
		sc = _scene_heros()
		v.add_child(sc)
		co = Corps.creer(a0[0], int(a0[1]) if a0.size() > 1 else 0)
		sc.add_child(co)
		co.contour(Donnees.couleur(a0[0]))
		co.allure(Vector3.ZERO, 0.3)
		co.orienter(0.3)
		var hc: float = co.hauteur
		(sc.get_node("cam") as Camera3D).look_at_from_position(Vector3(0, hc * 0.72, hc * 3.55), Vector3(0, hc * 0.53, 0))
		co.visible = false
		var ve := v.create_tween()
		ve.tween_interval(retard + 0.02)
		ve.tween_callback(func():
			co.visible = true
			co.jouer("apparition"))
		ve.tween_interval(co.duree("apparition") * 0.92)
		ve.tween_callback(func(): co.jouer("victoire"))
		ve.tween_interval(4.0)
		ve.tween_callback(func(): co.jouer("menu"))
	var d := Dessin.new()
	d.anime = true
	d.mouse_filter = MOUSE_FILTER_IGNORE
	d.f = func(x: Control):
		var t: float = x.get("t") - retard
		x.draw_rect(Rect2(-50, -50, W + 100, H + 100), Color(0.02, 0.1, 0.1, minf(0.93, (t + retard) * 4)))
		var c := Vector2(W / 2, H * 0.44)
		if t < 0.0:
			# la lumière se ramasse avant l'éclat
			var m := 1.0 + t / retard
			for i in (70 if rare == "mythique" else 40):
				var an := i * 2.399 + m * (2.0 if rare != "mythique" else 5.0)
				var q := c + Vector2.from_angle(an) * (120.0 + 520.0 * fposmod(i * 0.37 - m * 1.6, 1.0))
				x.draw_circle(q, 3.0 + 6.0 * m, Color(lueur, 0.75 * m) if i % 3 or rare != "mythique" else Color(1.0, 0.8, 0.3, m))
			var z := 90.0 + 260.0 * m
			x.draw_texture_rect(FX.tex("doux"), Rect2(c - Vector2(z, z), Vector2(z, z) * 2), false, Color(lueur.lightened(0.6), m))
			if rare == "mythique":
				# trois battements, puis tout s'ouvre
				for k in 3:
					var q := (m - 0.2 - k * 0.25) / 0.3
					if q > 0.0 and q < 1.0: x.draw_arc(c, 60.0 + 620.0 * q, 0, TAU, 72, Color(lueur, 1.0 - q), 16.0 * (1.0 - q) + 2.0, true)
			return
		var col: Color = Color(ra.couleur) if ra.size() else ({"graines": Style.VERT, "ambre": Color("ff9a1f"), "cosse": Style.OR, "emote": Style.OR, "titre": Style.LILAS}[r[1]] if not gros else Donnees.couleur(str(r[2]).split(":")[0]))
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
			if r.size() > 3: so = "Tu avais déjà cet habillage, voilà de quoi compenser"
		elif r[1] == "ambre":
			Style.image(x, "ambre", Vector2.ZERO, 230)
			ti = "+%d d'ambre" % r[2]
			if r.size() > 3: so = "%s est déjà avec toi" % Donnees.nom(r[3]) if Donnees.HEROS.has(r[3]) else "Tu avais déjà cette bulle"
		elif r[1] == "cosse":
			Style.cosse(x, int(r[2]), Vector2.ZERO, 330)
			ti = Saison.COSSES[int(r[2])].nom + (" x%d" % r[3] if r.size() > 3 and int(r[3]) > 1 else "")
			so = "Elle t'attend dans Cosses"
		elif r[1] == "emote":
			Style.image(x, "e_" + str(r[2]), Vector2.ZERO, 250)
			ti = Saison.EMOTES[r[2]]
			so = "Nouvelle bulle à envoyer en partie"
		elif r[1] == "titre":
			Style.image(x, "etoile", Vector2.ZERO, 230)
			ti = Saison.TITRES[r[2]]
			so = "Nouveau titre, à porter dans ton profil"
		else:
			var a := str(r[2]).split(":")
			var h := int(a[1]) if a.size() > 1 else 0
			var g := H * 0.86
			x.draw_set_transform(c)
			x.draw_texture_rect(FX.tex("doux"), Rect2(-230, H * 0.33 - 48, 460, 96), false, Color(0, 0.04, 0.05, 0.85))
			if rare == "mythique":
				for i in 26: # des braises montent tout autour
					var u := fposmod(t * (0.16 + 0.05 * (i % 4)) + i * 0.137, 1.0)
					var px := sin(i * 2.4) * (150.0 + 14.0 * (i % 9)) + 16.0 * sin(t * 2.0 + i)
					x.draw_circle(Vector2(px, H * 0.34 - u * H * 0.66), (1.0 - u) * (3.0 + i % 4), Color(col.lerp(Color("ffd36a"), float(i % 3) / 2.0), sin(u * PI)))
			x.draw_texture_rect(sc.get_texture(), Rect2(-g / 2, -H * 0.475, g, g), false)
			ti = Donnees.nom(a[0]) if r[1] == "heros" else Donnees.HABILLAGES[a[0]][h]
			so = "%s. %s" % [ra.nom, Donnees.HEROS[a[0]].titre] if r[1] == "heros" else "Nouvel habillage pour " + Donnees.nom(a[0])
		x.draw_set_transform(Vector2.ZERO)
		Style.ecrit(x, Vector2(W / 2, H * 0.83), ti, 66, Color.WHITE, 16, null, 1)
		if so != "": Style.ecrit(x, Vector2(W / 2, H * 0.83 + 42), so, 27, Style.CREME, 7, Style.gras(), 1)
		if retard > 0.0 and t < 0.35: x.draw_rect(Rect2(-50, -50, W + 100, H + 100), Color(1, 0.97, 0.85, 1.0 - t / 0.35))
		if t > 1.0: Style.ecrit(x, Vector2(W / 2, H - 24), "Touche pour continuer", 20, Color(1, 1, 1, 0.5 + 0.3 * sin(t * 4)), 4, Style.gras(), 1)
	v.add_child(d)
	if r[1] == "heros":
		var vt := v.create_tween()
		vt.tween_interval(retard + 0.45)
		vt.tween_callback(func(): Son.jouer(str(r[2]) + "_voix_joie"))
	v.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and float(d.t) > 0.5 + retard:
			v.queue_free()
			_bloque = false
			if l.size(): _offre(l, suite)
			else: suite.call())

## Petite scène transparente et bien éclairée pour montrer un héros par-dessus tout le reste.
func _scene_heros() -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i(900, 900) if Sauve.p.reglages.qualite > 0 else Vector2i(640, 640)
	v.transparent_bg = true
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_4X if Sauve.p.reglages.qualite > 0 else Viewport.MSAA_2X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("cfe0ee")
	e.environment.ambient_light_energy = 0.6
	v.add_child(e)
	for q: Array in [[Vector3(-38, -35, 0), 1.0, "fff1da"], [Vector3(-20, 150, 0), 0.8, "9fe0ff"]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_energy = q[1]
		l.light_color = Color(q[2])
		v.add_child(l)
	var cam := Camera3D.new()
	cam.name = "cam"
	cam.fov = 24
	v.add_child(cam)
	return v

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
			Style.image(x, "coche" if q.pris else {"depot": "goutte", "ko": "crane", "victoire": "trophee", "super": "eclair", "vol": "arbre", "vague": "lune", "soin": "arbre", "cosse": "cosse", "gagne": "trophee", "modes": "etoile", "fruit": "force", "but": "noix", "couronne": "couronne", "emote": "bulle"}.get(q.id, "quetes"), Vector2(68, 58), 72)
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
				Sauve.p.ambre += 4
				Sauve.p.points += 20
				Sauve.sauver()
				_offre([[0, "graines", q.gain], [0, "ambre", 4]], func(): va("quetes", false)), 34)
			g.pulse = true
			p.add_child(g)
	dessin(func(d: Control): Style.ecrit(d, Vector2(W / 2, H - 30), "Trois nouvelles quêtes chaque jour. Chacune donne aussi 4 d'ambre et 20 points de passe.", 22, Color(1, 1, 1, 0.75), 5, Style.gras(), 1))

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
			Son.jouer("texte", null, -12.0, {"mousse": 0.7, "glouk": 0.85, "aman": 0.75, "pic": 1.05, "luce": 1.5, "hulotte": 1.25, "motte": 1.15, "noisette": 1.3, "nacre": 1.1, "suie": 0.95, "tisse": 1.2, "sylve": 0.6, "orage": 0.8, "brasero": 0.65, "selene": 1.05}.get(q[0], 1.0))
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
	_texte(p, "Sève 3.0, un jeu de Julien. Seul ou en ligne, sans pub, sans achat : l'ambre se gagne en jouant.\nPolices Bagel Fat One et Baloo 2 (OFL). Instruments FluidR3 (MIT). Moteur Godot (MIT).", Rect2(m + 34, 352, m - 78, 110), 18, Color(1, 1, 1, 0.7))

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

## On prête le héros le temps d'un tour dans le pré.
static func regle_essai(id: String, h: int) -> Dictionary:
	return {"mode": "entrainement", "essai": id, "arene": "clairiere", "objectif": 99, "duree": 9999.0, "equipes": [
		[{"id": id, "habillage": h, "niveau": Sauve.niveau(id), "nom": Sauve.p.nom, "humain": true}, {"id": "luce", "nom": "Ami"}],
		[{"id": "mousse", "nom": "Souche"}, {"id": "braise", "nom": "Bûche"}, {"id": "pic", "nom": "Fagot"}]]}

# ------------------------------------------------------------ résultats

func _valeurs(mode: String, s: Dictionary) -> Array:
	var l := [["crane", s.ko], ["cible", s.degats]]
	match mode:
		"noix": l.push_front(["noix", s.buts])
		"couronnes": l.push_front(["couronne", s.couronnes])
		"cercle": l.push_front(["cercle", "%d s" % int(s.tenu)])
		"escargot": l.push_front(["escargot", "%d s" % int(s.tenu)])
		"brume": l.push_front(["force", s.fruits])
		_: l.push_front(["goutte", s.depots])
	return l

func _resultats() -> void:
	fond(0.72)
	var r := resultat
	var g := gains
	var v: bool = r.gagnant == 0
	var brume: bool = r.mode == "brume"
	var titre := "Victoire" if v else ("Égalité" if r.gagnant < 0 else "Défaite")
	if r.mode == "nuit" and not g.has("chapitre"): titre = "Vague %d" % r.vague
	if brume: titre = "Dernier debout !" if r.place == 1 else "%de sur 6" % r.place
	var bien: bool = v or r.mode == "nuit" or (brume and r.place <= 3)
	var y0 := 128.0
	dessin(func(d: Control):
		Style.ecrit(d, Vector2(W / 2, 70), titre, 62, Style.OR if bien else Color("b9c9d4"), 16, null, 1)
		if g.get("record", false): Style.ecrit(d, Vector2(W / 2, 106), "Nouveau record", 28, Style.OR, 7, null, 1)
		elif r.mode in ["noix", "cercle", "escargot", "couronnes", "floraison"]:
			var u := " %" if r.mode in ["cercle", "escargot"] else ""
			Style.ecrit(d, Vector2(W / 2, 106), "%d%s à %d%s" % [int(r.score[0]), u, int(r.score[1]), u], 28, Color.WHITE, 7, null, 1))
	# meilleurs
	var mvp := {}
	var best := -1e9
	for j: Dictionary in r.joueurs:
		var s: Dictionary = j.stats
		var n: float = s.depots * 130.0 + s.vols * 200.0 + s.ko * 350.0 + s.degats * 0.09 + s.soins * 0.09 - s.morts * 120.0 + s.buts * 900.0 + s.couronnes * 60.0 + s.tenu * 25.0
		if brume: n = -j.place
		j["note"] = n
		if n > best: best = n; mvp = j
	var col := [[], []]
	if brume:
		var l2: Array = r.joueurs.duplicate()
		l2.sort_custom(func(a, z): return a.place < z.place)
		for i in l2.size(): col[0 if i < 3 else 1].append(l2[i])
	else:
		for j: Dictionary in r.joueurs: col[j.equipe].append(j)
	var cols := 2 if col[1].size() else 1
	var l := minf(640.0, (W - 90) / 2)
	for k in cols:
		var x0 := W / 2 - l - 12 if k == 0 and cols == 2 else (W / 2 + 12 if k == 1 else W / 2 - l / 2)
		for i in col[k].size():
			var j: Dictionary = col[k][i]
			var p := Cadre.neuf(Rect2(x0, y0 + i * 112, l, 102), (Color("2467a8") if k == 0 and not brume else (Color("3f5f7a") if brume else Color("a8374a"))) if not j.humain else Color("4f8f1f"))
			p.rayon = 36
			add_child(p)
			var d := Dessin.new()
			d.f = func(c: Control):
				var t := portrait(j.id, j.habillage)
				if t: c.draw_texture_rect(t, Rect2(10, -4, 100, 100), false)
				var tt := 27
				while Style.largeur(j.nom, tt) > l - 330 - 134: tt -= 1
				Style.ecrit(c, Vector2(118, 42), j.nom, tt, Color.WHITE, 7)
				if r.get("en_ligne", false) and j.get("vrai", false): Style.image(c, "enligne", Vector2(118 + Style.largeur(j.nom, tt) + 24, 33), 28)
				if brume: Style.ecrit(c, Vector2(118, 78), "1er" if j.place == 1 else "%de" % j.place, 26, Style.OR if j.place <= 3 else Color(1, 1, 1, 0.75), 6)
				elif j == mvp:
					Style.image(c, "trophee", Vector2(136, 70), 32)
					Style.ecrit(c, Vector2(158, 78), "Pilier", 20, Style.OR, 5, Style.gras())
				else: Style.ecrit(c, Vector2(118, 76), Donnees.nom(j.id), 20, Color(1, 1, 1, 0.75), 4, Style.gras())
				var xx := l - 326
				for q: Array in _valeurs(r.mode, j.stats):
					Style.image(c, q[0], Vector2(xx, 46), 36)
					var tx: String = str(q[1]) if typeof(q[1]) == TYPE_STRING or q[1] < 10000 else ("%.1fk" % (q[1] / 1000.0)).replace(".", ",")
					Style.ecrit(c, Vector2(xx + 24, 57), tx, 26, Color.WHITE, 6)
					xx += 110 if q[0] != "crane" else 86
			p.add_child(d)
	# gains
	var d := Dessin.new()
	d.anime = true
	d.f = func(c: Control):
		var k := clampf((float(c.get("t")) - 0.3) / 0.8, 0.0, 1.0)
		var items: Array = []
		if g.get("petales", 0) != 0: items.append(["petale", int(g.petales * k), Color("ffb3c8") if g.petales > 0 else Color("b9c9d4")])
		if g.get("graines", 0) != 0: items.append(["graine", int(g.graines * k), Color("d6ff9a")])
		if g.get("points", 0) != 0: items.append(["passe", int(g.points * k), Color("ffb0dc")])
		var x := MG + 14.0
		for q in items:
			var t := "%+d" % q[1]
			Style.image(c, q[0], Vector2(x + 24, H - 74), 56)
			Style.ecrit(c, Vector2(x + 56, H - 60), t, 38, q[2], 10)
			x += 84 + Style.largeur("%+d" % (g.petales if q[0] == "petale" else (g.graines if q[0] == "graine" else g.points)), 38)
		if g.get("cosse", false): Style.image(c, "cosse", Vector2(x + 30, H - 74), 62 + 5 * sin(float(c.get("t")) * 5.0))
		elif g.has("points"):
			Style.image(c, "cosse", Vector2(x + 26, H - 74), 44)
			Style.ecrit(c, Vector2(x + 52, H - 64), "%d/%d" % [Sauve.p.vers_cosse, Saison.VERS_COSSE], 26, Style.CREME, 7)
		var li := ""
		if g.get("premiere", false): li = "Première victoire du jour"
		elif g.get("serie", 0) >= 2: li = "Série de %d" % g.serie
		if g.get("cosse", false): li += ("   " if li != "" else "") + "Une cosse gagnée !"
		if li != "": Style.ecrit(c, Vector2(MG + 18, H - 16), li, 22, Style.OR, 6, Style.gras())
	add_child(d)
	var cont := b("Continuer", "", Style.OR, Rect2(W - MD - 260, H - 122, 260, 94), _apres_resultats, 36)
	var groupe: Array = []
	for j: Dictionary in r.joueurs:
		if j.equipe == 0 and j.get("habitue", "") != "": groupe.append(j.habitue)
	if r.get("en_ligne", false): _suites_en_ligne(cont)
	elif g.has("chapitre"):
		if not v: b("Rejouer", "", Color("2f9bd8"), Rect2(W - MD - 490, H - 122, 218, 94), func(): lance.emit(_regle_chapitre()), 30)
	else:
		b("Rejouer", "", Color("2f9bd8"), Rect2(W - MD - 490, H - 122, 218, 94), func(): prepare_salon(r.mode), 30)
		if groupe.size() == 2:
			var ge := b("Même équipe", "", Color("4f9a3f"), Rect2(W - MD - 720, H - 122, 218, 94), func(): prepare_salon(r.mode, groupe), 26)
			ge.sous = "On les garde"

func _suites_en_ligne(_g: Galet) -> void: pass
func prepare_salon(_m: String, _g: Array = []) -> void: pass

func _apres_resultats() -> void:
	var g := gains
	var suite := func(): va("aventure" if g.has("chapitre") else "accueil", false)
	var fin := func():
		if g.has("offres") and g.offres.size(): _offre(g.offres, suite)
		else: suite.call()
	if g.has("chapitre") and resultat.gagnant == 0: dialogue(Donnees.CHAPITRES[g.chapitre].apres, fin)
	else: fin.call()
