class_name Ecrans extends Menus
## La forêt autour des parties : salon, cosses surprises, passe, boutique, profil, succès, classement, courrier.

const PANNEAU := Color("1d4a43")
var _ong := "profil"
var _hab := ""

# ------------------------------------------------------------ aides

func _defile(r: Rect2, large: float, haut: float) -> Array:
	var s := ScrollContainer.new()
	s.position = r.position
	s.size = r.size
	var horizontal := large > r.size.x
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if horizontal else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if horizontal else ScrollContainer.SCROLL_MODE_DISABLED
	s.scroll_deadzone = 14
	add_child(s)
	var c := Control.new()
	c.custom_minimum_size = Vector2(large, haut)
	c.mouse_filter = MOUSE_FILTER_PASS
	s.add_child(c)
	return [s, c]

func _d(p: Control, f: Callable, anime := false) -> Dessin:
	var d := Dessin.new()
	d.f = f
	d.anime = anime
	p.add_child(d)
	return d

func _petit(ic: String, r: Rect2, col: Color, f: Callable, n := 0) -> Galet:
	var g := b("", ic, col, r, f)
	g.taille_ico = r.size.y * 0.68
	g.pastille = n
	return g

func _bulle(x: CanvasItem, p: Vector2, txt: String, k := 1.0, taille := 21, max_l := 300.0) -> void:
	var lig := _coupe(txt, Style.gras(), taille, max_l)
	var l := 0.0
	for s: String in lig: l = maxf(l, Style.largeur(s, taille, Style.gras()))
	l += 34
	var h: float = lig.size() * (taille + 3) + 20
	x.draw_set_transform(p, 0, Vector2.ONE * maxf(0.02, k))
	x.draw_colored_polygon(PackedVector2Array([Vector2(-11, -13), Vector2(12, -13), Vector2(1, 5)]), Style.ENCRE)
	Style.bloc(x, Rect2(-l / 2 - 3, -h - 13, l + 6, h + 6), Style.ENCRE, 22, 0, 3, false)
	Style.bloc(x, Rect2(-l / 2, -h - 10, l, h), Color("fffaf0"), 20, 0, 3, false)
	x.draw_colored_polygon(PackedVector2Array([Vector2(-7, -13), Vector2(8, -13), Vector2(1, -2)]), Color("fffaf0"))
	for i in lig.size(): Style.ecrit(x, Vector2(0, -h + 6 + taille * 0.72 + i * (taille + 3)), str(lig[i]).strip_edges(), taille, Style.ENCRE, 0, Style.gras(), 1)
	x.draw_set_transform(Vector2.ZERO)

func _montre(l: Array, suite: Callable) -> void:
	if l.is_empty(): suite.call()
	else: _offre(l.map(func(x): return [0] + x), suite)

static func _place(n: int) -> String: return "1er" if n == 1 else "%de" % n
func _ratio(n: int) -> String: return "%dk" % (n / 1000) if n >= 10000 else str(n)

# ------------------------------------------------------------ accueil

const SALUTS := ["On y va ?", "Encore une partie !", "J'ai dormi dans une souche.", "Tu sens la sève, toi.", "Il fait bon ici.", "On est prêts ?", "Hé, ça chatouille !", "On prend l'escargot ?", "J'ai faim de fruits.", "La brume approche..."]

func _accueil() -> void:
	var id: String = Sauve.p.choix
	vitrine.cote_but = 0.0
	vitrine.zoom_but = 1.0
	vitrine.montre(id, Sauve.porte(id))
	vitrine.compagnie(Sauve.p.heros.filter(func(x): return x != id))
	Sauve.verifier_jour()
	Sauve.sauver()
	# on peut toucher les héros
	var zone := Control.new()
	zone.position = Vector2(W * 0.27, 100)
	zone.size = Vector2(W * 0.42, H - 200)
	zone.mouse_filter = MOUSE_FILTER_STOP
	zone.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			var k := vitrine.touche(e.global_position)
			if k != "": vitrine.dit(k, SALUTS.pick_random() if randf() < 0.7 else "Moi, c'est %s." % Donnees.nom(k)))
	add_child(zone)
	dessin(func(d: Control):
		d.draw_texture_rect(FX.tex("doux"), Rect2(-W * 0.35, H * 0.45, W * 0.95, H), false, Color(0.02, 0.1, 0.1, 0.5))
		d.draw_texture_rect(FX.tex("doux"), Rect2(W * 0.5, H * 0.45, W * 0.95, H), false, Color(0.02, 0.1, 0.1, 0.5))
		var x := W * 0.475
		var ra: Dictionary = Donnees.RARETES[Donnees.HEROS[id].rarete]
		Style.ecrit(d, Vector2(x, H - 78), Donnees.HEROS[id].nom, 54, Color.WHITE, 14, null, 1)
		var s := str(Sauve.petales(id))
		var t := "Niveau %d" % Sauve.niveau(id)
		var ls := Style.largeur(s, 26)
		var tot := 34 + ls + 24 + Style.largeur(t, 24)
		var x0 := x - tot / 2
		Style.image(d, "petale", Vector2(x0 + 14, H - 47), 32)
		Style.ecrit(d, Vector2(x0 + 34, H - 38), s, 26, Color("ffb3c8"), 7)
		Style.ecrit(d, Vector2(x0 + 58 + ls, H - 38), t, 24, Color(ra.couleur).lightened(0.35), 7))
	var bu := dessin(func(d: Control):
		for q: Dictionary in vitrine.bulles:
			var p := vitrine.sur_ecran(q.id)
			if p != Vector2.INF: _bulle(d, p, q.txt, (1.0 + 0.4 * exp(-9.0 * q.t) * cos(20.0 * q.t)) * minf(1.0, q.t / 0.07) * clampf((q.d - q.t) / 0.15, 0, 1), 21, 260))
	bu.anime = true
	# profil
	var pr := b("", "", Color("2a6f66"), Rect2(MG, 16, 296, 80), func(): _ong = "profil"; va("profil"))
	pr.pastille = Sauve.succes_prets() + Sauve.non_lus()
	_d(pr, func(d: Control):
		var t := portrait(Sauve.p.icone, 0)
		Style.bloc(d, Rect2(9, 6, 62, 62), Donnees.couleur(Sauve.p.icone).darkened(0.1), 24, 0, 2, false)
		if t: d.draw_texture_rect(t, Rect2(8, 3, 64, 64), false)
		Style.ecrit(d, Vector2(84, 35), Sauve.p.nom, 27, Color.WHITE, 7)
		Style.ecrit(d, Vector2(84, 60), Saison.TITRES.get(Sauve.p.titre, "Nouvelle pousse"), 18, Style.OR, 4, Style.gras()))
	# chemin des saisons
	var prets := Sauve.paliers_prets()
	var ch := b("", "", Color("2a6f66"), Rect2(MG + 308, 16, 330, 80), func(): va("chemin"))
	ch.pastille = prets
	var suiv: int = Donnees.CHEMIN[mini(Sauve.p.chemin, Donnees.CHEMIN.size() - 1)][0]
	var av: int = Donnees.CHEMIN[Sauve.p.chemin - 1][0] if Sauve.p.chemin > 0 else 0
	_d(ch, func(d: Control):
		Style.image(d, "petale", Vector2(42, 36), 52)
		Style.ecrit(d, Vector2(76, 36), str(Sauve.total()), 28, Color.WHITE, 7)
		var tx := "À prendre !" if prets > 0 else ("Palier : %d" % suiv if Sauve.p.chemin < Donnees.CHEMIN.size() else "Terminé")
		Style.ecrit(d, Vector2(308, 34), tx, 18, Style.CREME if prets == 0 else Style.OR, 4, Style.gras(), 2)
		Style.barre(d, Rect2(78, 46, 230, 14), clampf(float(Sauve.p.record_petales - av) / maxf(1.0, suiv - av), 0, 1), Color("ff86a8")))
	_bourse()
	_petit("reglages", Rect2(W - MD - 74, 16, 74, 62), Color("2c7f77"), func(): va("reglages"))
	_petit("courrier", Rect2(W - MD - 156, 16, 74, 62), Color("2c7f77"), func(): _ong = "courrier"; va("profil"), Sauve.non_lus())
	# deux colonnes à gauche
	var lb := 196.0
	var hb := 92.0
	var y := H - 28 - 3 * (hb + 12) - 44
	var l := [["Héros", "heros", "ff8f3d", func(): choisi = Sauve.p.choix; va("heros"), 0, "%d sur %d" % [Sauve.p.heros.size(), Donnees.ORDRE.size()]],
		["Boutique", "boutique", "e0567a", func(): va("boutique"), 1 if Sauve.cadeau_pret() else 0, "Cadeau prêt" if Sauve.cadeau_pret() else "Offres du jour"],
		["Cosses", "cosse", "4fa83a", func(): va("cosses"), Sauve.p.cosses[0] + Sauve.p.cosses[1] + Sauve.p.cosses[2], "Prochaine %d/%d" % [Sauve.p.vers_cosse, Saison.VERS_COSSE]],
		["Quêtes", "quetes", "2f9bd8", func(): va("quetes"), Sauve.quetes_pretes(), "Trois par jour"],
		["Aventure", "livre", "8a6bf0", func(): va("aventure"), 0, "Terminée" if Sauve.p.chapitre >= Donnees.CHAPITRES.size() else "Chapitre %d" % (Sauve.p.chapitre + 1)],
		["Habitués", "classement", "c98a2a", func(): _ong = "classement"; va("profil"), 0, "%s de la forêt" % _place(_rang())]]
	for i in 6:
		var o: Array = l[i]
		var g := b(o[0], o[1], Color(o[2]), Rect2(MG + (i % 2) * (lb + 12), y + (i / 2) * (hb + 12), lb, hb), o[3], 25)
		g.sous = o[5]
		g.pastille = o[4]
		g.align = 0
		g.marge = 13
		g.taille_ico = 48
	# la musique qui passe
	var mu := b("", "", Color("1f5750"), Rect2(MG, H - 62, 2 * lb + 12, 44), func(): Son.passer())
	mu.rayon = 22
	mu.son = ""
	_d(mu, func(d: Control):
		Style.image(d, "musique", Vector2(28, 19), 26)
		var t := Son.titre(Son.musique_en_cours())
		Style.ecrit(d, Vector2(50, 26), t, 18, Style.CREME, 4, Style.gras())
		Style.image(d, "suivant", Vector2(2 * lb - 14, 19), 24), true)
	# passe
	var ld := 420.0
	var pas := b("", "", Color("b8458a"), Rect2(W - MD - ld, H - 456, ld, 78), func(): va("passe"))
	pas.pastille = Sauve.passe_prets()
	_d(pas, func(d: Control):
		Style.image(d, "passe", Vector2(48, 37), 58)
		Style.ecrit(d, Vector2(88, 34), Saison.nom(Sauve.p.saison), 25, Color.WHITE, 7)
		var n := Sauve.palier_atteint()
		Style.barre(d, Rect2(90, 46, 230, 14), 1.0 if n >= Saison.PALIERS else fposmod(Sauve.p.points, Saison.COUT_PALIER) / Saison.COUT_PALIER, Style.OR)
		Style.ecrit(d, Vector2(ld - 24, 60), "%d/%d" % [n, Saison.PALIERS], 24, Style.OR, 6, null, 2))
	# jouer
	var m: String = Sauve.p.mode
	var mo: Dictionary = Donnees.MODES[m]
	var md := b(mo.nom, mo.icone, Color(mo.couleur), Rect2(W - MD - ld, H - 274, ld, 92), func(): va("modes"), 32)
	md.sous = "Record : vague %d" % Sauve.p.nuit_record if m == "nuit" and Sauve.p.nuit_record > 0 else (str(mo.contre) if m == "nuit" else Donnees.ARENES[_arene_du_moment()].nom)
	md.taille_ico = 62
	var j := b("JOUER", "", Style.OR, Rect2(W - MD - ld, H - 170, ld, 134), jouer, 64)
	j.pulse = true
	j.rayon = 48
	if Sauve.p.serie >= 2: dessin(func(d: Control): Style.ecrit(d, Vector2(W - MD - ld / 2, H - 12), "%d victoires de suite" % Sauve.p.serie, 20, Style.OR, 6, Style.gras(), 1))
	elif Sauve.p.mode != "nuit" and Sauve.p.victoire_jour != Saison.jour(): dessin(func(d: Control): Style.ecrit(d, Vector2(W - MD - ld / 2, H - 12), "Première victoire du jour : +40 au passe", 20, Style.CREME, 6, Style.gras(), 1))

func _arene_du_moment() -> String: return Rencontre.arene_du_moment(Sauve.p.mode)

func _rang() -> int:
	var moi := Sauve.total()
	var n := 1
	for h: String in Habitues.TOUS:
		if Sauve.petales_habitue(h) > moi: n += 1
	return n

# ------------------------------------------------------------ choix du mode

func _modes() -> void:
	fond(0.62)
	_entete("Choisis ta partie")
	var n := Donnees.ORDRE_MODES.size()
	var cols := 4
	var l := minf(364.0, (W - MG - MD - 3 * 16) / cols)
	var hh := minf(340.0, (H - 112 - 20 - 16) / 2.0)
	var y0 := 104.0 + maxf(0.0, (H - 148 - 2 * hh) * 0.4)
	for i in n:
		var m: String = Donnees.ORDRE_MODES[i]
		var o: Dictionary = Donnees.MODES[m]
		var rang := i / cols
		var nb := cols if rang == 0 else n - cols
		var x := W / 2 - (nb * (l + 16) - 16) / 2 + (i % cols) * (l + 16)
		var g := b("", "", Color(o.couleur), Rect2(x, y0 + rang * (hh + 14), l, hh), func():
			Sauve.p.mode = m
			Sauve.sauver()
			va("accueil"))
		g.rayon = 40
		var pris: bool = Sauve.p.mode == m
		_d(g, func(d: Control):
			Style.image(d, o.icone, Vector2(60, 58), 84)
			var tt := 29
			while Style.largeur(o.nom, tt) > l - 128: tt -= 1
			Style.ecrit(d, Vector2(112, 54), o.nom, tt, Color.WHITE, 8)
			Style.ecrit(d, Vector2(112, 82), o.contre, 19, Color(1, 1, 1, 0.92), 5, Style.gras())
			Style.ecrit(d, Vector2(l / 2, hh - 32), "Record : vague %d" % Sauve.p.nuit_record if m == "nuit" else Donnees.ARENES[Rencontre.arene_du_moment(m)].nom, 21, Style.OR, 6, Style.gras(), 1)
			if not Sauve.p.modes_jour.has(m) and Sauve.p.parties > 0 and Sauve.p.quetes.any(func(q): return q.id == "modes" and not q.pris): Style.image(d, "etoile", Vector2(l - 36, hh - 40), 34)
			if pris: Style.image(d, "coche", Vector2(l - 34, 32), 50))
		var t := Style.etiquette(o.txt, 21, Color.WHITE, Style.gras(), HORIZONTAL_ALIGNMENT_CENTER, 5)
		t.position = Vector2(24, 108)
		t.size = Vector2(l - 48, hh - 170)
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		g.add_child(t)

func jouer() -> void:
	if _bloque: return
	Son.jouer("ui_deblocage")
	prepare_salon(Sauve.p.mode)

# ------------------------------------------------------------ salon

var _salle := {}
func prepare_salon(mode: String, groupe: Array = []) -> void:
	_salle = Rencontre.regle(Sauve.p.choix, mode, "", groupe)
	va("salon", false)

## Les habitués arrivent un par un, disent bonjour, puis on part.
func _salon() -> void:
	fond(0.66)
	var r := _salle
	var mo: Dictionary = Donnees.MODES[r.mode]
	var brume: bool = r.mode == "brume"
	var gens: Array = []
	var t := 0.25
	for k in r.equipes.size():
		for i in r.equipes[k].size():
			var f: Dictionary = r.equipes[k][i]
			var moi: bool = f.get("humain", false)
			gens.append({"f": f, "k": k, "i": i, "t": 0.0 if moi else -1.0, "mot": "" if moi or randf() < 0.45 else Habitues.mot(f.habitue, "salut")})
	var ordre := gens.filter(func(g): return g.t < 0.0)
	ordre.shuffle()
	for g: Dictionary in ordre:
		g.t = t
		t += randf_range(0.14, 0.42)
	var fin := t + 1.5
	var e := {"son": 0, "parti": false}
	var lc := minf(236.0, (W - 140) / 6 - 14) if not brume else 236.0
	var hc := 300.0 if not brume else 226.0
	var d := dessin(func(x: Control):
		var tt: float = x.get("t")
		Style.image(x, mo.icone, Vector2(W / 2 - Style.largeur(mo.nom, 44) / 2 - 40, 50), 66)
		Style.ecrit(x, Vector2(W / 2 + 8, 66), mo.nom, 44, Style.CREME, 12, null, 1)
		Style.ecrit(x, Vector2(W / 2, 100), Donnees.ARENES[r.arene].nom, 24, Style.OR, 6, Style.gras(), 1)
		for g: Dictionary in gens:
			var p: Vector2
			if brume: p = Vector2(W / 2 + (g.k % 3 - 1) * (lc + 30), 128 + (g.k / 3) * (hc + 18))
			elif r.equipes.size() == 1: p = Vector2(W / 2 + (g.i - 1) * (lc + 22), 200)
			else: p = Vector2(W / 2 + ((g.i - 3) * (lc + 14) - 40 if g.k == 0 else g.i * (lc + 14) + 40 + lc), 190)
			p.x -= lc / 2 if brume or r.equipes.size() == 1 else 0.0
			if r.equipes.size() == 2 and g.k == 1: p.x -= lc
			_carte(x, g, Rect2(p, Vector2(lc, hc)), tt)
		if r.equipes.size() == 2 and not brume: Style.ecrit(x, Vector2(W / 2, 350), "VS", 58, Color.WHITE, 16, null, 1)
		var la := 0
		for g: Dictionary in gens:
			if tt >= g.t: la += 1
		if la > e.son:
			e.son = la
			if la > 1: Son.jouer("arrive", null, -3.0, 0.92 + 0.05 * la)
			if la == gens.size(): Son.jouer("equipe_prete")
		var s := "Les habitués arrivent" + ".".repeat(1 + int(tt * 3) % 3) if la < gens.size() else "Tout le monde est là !"
		Style.ecrit(x, Vector2(W / 2, H - 34), s, 28, Color.WHITE, 8, Style.gras(), 1)
		if tt > fin and not e.parti:
			e.parti = true
			lance.emit.call_deferred(r))
	d.anime = true
	var g := b("Annuler", "", Color("5d7672"), Rect2(MG, H - 88, 190, 66), func():
		if not e.parti:
			e.parti = true
			va("accueil", false), 26)
	g.son = "ui_retour"

func _carte(x: Control, g: Dictionary, r: Rect2, tt: float) -> void:
	var la: bool = tt >= g.t
	var f: Dictionary = g.f
	var u := clampf((tt - g.t) / 0.28, 0.0, 1.0)
	var k := 1.0 + 0.16 * exp(-7.0 * (tt - g.t)) * cos(16.0 * (tt - g.t)) if la else 1.0
	var c := r.get_center()
	x.draw_set_transform(c, 0, Vector2.ONE * k)
	var q := Rect2(-r.size / 2, r.size)
	var moi: bool = f.get("humain", false)
	var col := Color("4f8f1f") if moi else (Color("2467a8") if g.k == 0 else Color("a8374a"))
	if not la:
		Style.bloc(x, q, Color("24463f"), 38, 7, g.i, false)
		for i in 3: x.draw_circle(Vector2((i - 1) * 26, 0), 7.0 + 3.0 * sin(tt * 6.0 - i), Color(1, 1, 1, 0.35))
		x.draw_set_transform(Vector2.ZERO)
		return
	Style.bloc(x, q, col, 38, 7, g.i, false)
	var ra: Dictionary = Donnees.RARETES[Donnees.HEROS[f.id].rarete]
	x.draw_texture_rect(FX.tex("doux"), Rect2(-r.size.x * 0.5, -r.size.y * 0.52, r.size.x, r.size.x), false, Color(Color(ra.couleur), 0.75))
	var tp := minf(r.size.x - 20, r.size.y - 76)
	var t := portrait(f.id, f.get("habillage", 0))
	if t: x.draw_texture_rect(t, Rect2(-tp / 2, -r.size.y / 2 + 2, tp, tp), false, Color(1, 1, 1, u))
	var y := r.size.y / 2
	var tt2 := 25
	while Style.largeur(f.nom, tt2) > r.size.x - 22: tt2 -= 1
	Style.ecrit(x, Vector2(0, y - 52), f.nom, tt2, Color.WHITE, 7, null, 1)
	var n := Sauve.total() if moi else Sauve.petales_habitue(f.habitue)
	var ln := Style.largeur(str(n), 22)
	Style.image(x, "petale", Vector2(-ln / 2 - 12, y - 28), 26)
	Style.ecrit(x, Vector2(-ln / 2 + 6, y - 20), str(n), 22, Color("ffd0dc"), 5)
	x.draw_set_transform(Vector2.ZERO)
	var dt: float = tt - g.t - 0.35
	if g.mot != "" and dt > 0.0: _bulle(x, Vector2(c.x, r.position.y + 34), g.mot, (1.0 + 0.35 * exp(-9.0 * dt) * cos(20.0 * dt)) * minf(1.0, dt / 0.07), 20, r.size.x - 10)

# ------------------------------------------------------------ cosses surprises

func _cosses() -> void:
	fond(0.62)
	_entete("Cosses surprises")
	var l := minf(400.0, (W - MG - MD - 60) / 3)
	var hh := H - 100 - 126
	for k in 3:
		var s: Dictionary = Saison.COSSES[k]
		var p := Cadre.neuf(Rect2(W / 2 + (k - 1.5) * (l + 20) + 10, 100, l, hh), Color(s.couleur).darkened(0.45))
		p.rayon = 44
		add_child(p)
		var n: int = Sauve.p.cosses[k]
		_d(p, func(x: Control):
			var t: float = x.get("t")
			x.draw_texture_rect(FX.tex("doux"), Rect2(l / 2 - 170, 0, 340, 340), false, Color(Color(s.couleur), 0.6))
			var q := 0.06 * sin(t * 9.0) * maxf(0.0, sin(t * 1.3 + k * 1.7)) if n > 0 else 0.0
			x.draw_set_transform(Vector2(l / 2, 160), q, Vector2.ONE * (1.0 + 0.015 * sin(t * 2.0 + k)))
			Style.cosse(x, k, Vector2.ZERO, 250)
			x.draw_set_transform(Vector2.ZERO)
			Style.ecrit(x, Vector2(l / 2, 296), s.nom, 36, Color.WHITE, 10, null, 1)
			Style.ecrit(x, Vector2(l / 2, 324), s.txt, 19, Color(1, 1, 1, 0.9), 4, Style.gras(), 1)
			if n > 0:
				Style.bloc(x, Rect2(l - 92, 18, 72, 52), Style.CORAIL, 24, 5, 3, false)
				Style.ecrit(x, Vector2(l - 56, 53), "x%d" % n, 28, Color.WHITE, 6, null, 1), true)
		var y := hh - 124.0
		if n > 0:
			var g := Galet.neuf("Ouvrir", "", Style.OR, Rect2(28, y, l - 56, 96), func(): _ouvrir(k), 40)
			g.pulse = true
			p.add_child(g)
		else:
			var prix: Array = []
			if s.graines > 0: prix.append(["graines", "graine", s.graines])
			if s.ambre > 0: prix.append(["ambre", "ambre", s.ambre])
			var lp := (l - 56 - (prix.size() - 1) * 10) / prix.size()
			for i in prix.size():
				var o: Array = prix[i]
				var ok: bool = Sauve.p[o[0]] >= o[2]
				var g := Galet.neuf(str(o[2]), o[1], (Style.VERT if o[0] == "graines" else Color("f08a1f")) if ok else Color("5d7672"), Rect2(28 + i * (lp + 10), y, lp, 96), func():
					if Sauve.paie(o[0], o[2]):
						Sauve.p.cosses[k] += 1
						Sauve.sauver()
						Son.jouer("ui_achat")
						va("cosses", false)
					else:
						Son.jouer("ui_refus")
						_mot_bas("Il te manque %d %s." % [o[2] - Sauve.p[o[0]], "graines" if o[0] == "graines" else "d'ambre"]), 34)
				p.add_child(g)
	var g := b("Les chances", "info", Color("2c7f77"), Rect2(W - MD - 250, H - 104, 250, 78), func(): va("chances"), 26)
	g.taille_ico = 40
	dessin(func(x: Control):
		var r: int = mini(int(Sauve.p.garantie), Saison.GARANTIE)
		Style.ecrit(x, Vector2(MG + 6, H - 72), "Légendaire assuré", 24, Color(Donnees.RARETES.legendaire.couleur).lightened(0.2), 6)
		Style.barre(x, Rect2(MG + 8, H - 56, 250, 20), float(r) / Saison.GARANTIE, Color(Donnees.RARETES.legendaire.couleur))
		Style.ecrit(x, Vector2(MG + 133, H - 38), "%d / %d" % [r, Saison.GARANTIE], 19, Color.WHITE, 5, null, 1)
		var rm: int = mini(int(Sauve.p.garantie_m), Saison.GARANTIE_M)
		Style.ecrit(x, Vector2(MG + 288, H - 72), "Mythique assuré", 24, Color(Donnees.RARETES.mythique.couleur).lightened(0.35), 6)
		Style.barre(x, Rect2(MG + 290, H - 56, 250, 20), float(rm) / Saison.GARANTIE_M, Color(Donnees.RARETES.mythique.couleur))
		Style.ecrit(x, Vector2(MG + 415, H - 38), "%d / %d" % [rm, Saison.GARANTIE_M], 19, Color.WHITE, 5, null, 1)
		if W > 1450: Style.ecrit(x, Vector2(MG + 566, H - 40), "Une victoire vaut deux points, une partie un point. À six, une cosse.", 20, Color(1, 1, 1, 0.8), 5, Style.gras()))

var _mb: Dessin
func _mot_bas(t: String) -> void:
	if is_instance_valid(_mb): _mb.queue_free()
	_mb = dessin(func(x: Control):
		var a := clampf((2.2 - x.get("t")) * 3.0, 0.0, 1.0)
		if a <= 0.0: return
		var l := Style.largeur(t, 28, Style.gras()) + 60
		x.modulate.a = a
		Style.bloc(x, Rect2(W / 2 - l / 2, H / 2 - 34, l, 68), Style.ENCRE, 30, 5, 2, false)
		Style.ecrit(x, Vector2(W / 2, H / 2 + 8), t, 28, Style.CREME, 0, Style.gras(), 1))
	_mb.anime = true

func _chances() -> void:
	fond(0.66)
	_entete("Les chances, sans mystère")
	var l := minf(1240.0, W - 120)
	var p := Cadre.neuf(Rect2(W / 2 - l / 2, 104, l, H - 134), PANNEAU)
	p.rayon = 44
	add_child(p)
	var lig := [["Héros mythique", "mythique", Donnees.RARETES.mythique.couleur], ["Héros légendaire", "legendaire", Donnees.RARETES.legendaire.couleur], ["Héros épique", "epique", Donnees.RARETES.epique.couleur], ["Héros rare", "rare", Donnees.RARETES.rare.couleur], ["Habillage", "habillage", "9a7bff"], ["Bulle", "emote", "ffcf4a"], ["Ambre", "", "ff9a1f"]]
	_d(p, func(x: Control):
		for k in 3:
			Style.cosse(x, k, Vector2(l * (0.5 + k * 0.18), 52), 84)
			Style.ecrit(x, Vector2(l * (0.5 + k * 0.18), 110), "%d surprise%s" % [k + 1, "s" if k else ""], 19, Color(1, 1, 1, 0.85), 4, Style.gras(), 1)
		for i in lig.size():
			var y := 152.0 + i * minf(62.0, (H - 134 - 128 - 160) / 7.0)
			Style.barre(x, Rect2(44, y - 24, 14, 26), 1.0, Color(lig[i][2]))
			Style.ecrit(x, Vector2(78, y), lig[i][0], 27, Color.WHITE, 6)
			for k in 3:
				var c: Dictionary = Saison.CHANCES[k]
				var v: float = c[lig[i][1]] if lig[i][1] != "" else 100.0 - c.values().reduce(func(a, q): return a + q, 0.0)
				Style.ecrit(x, Vector2(l * (0.5 + k * 0.18), y), ("%.1f %%" % v).replace(".", ",").replace(",0 ", " "), 27, Color(lig[i][2]).lightened(0.3), 6, null, 1))
	_texte(p, "Ce sont les chances de chaque surprise, en plus des graines. Les jauges : une cosse compte 1, une grosse 3, une royale 10. À %d, la surprise suivante est un légendaire, à %d un mythique, puis la jauge repart. Un héros en double devient de l'ambre (rare %d, épique %d, légendaire %d, mythique %d). L'ambre se gagne en jouant, il ne s'achète pas." % [Saison.GARANTIE, Saison.GARANTIE_M, Donnees.RARETES.rare.doublon, Donnees.RARETES.epique.doublon, Donnees.RARETES.legendaire.doublon, Donnees.RARETES.mythique.doublon], Rect2(44, H - 134 - 128, l - 88, 110), 20, Color(1, 1, 1, 0.82))

## On secoue, ça craque, ça s'ouvre.
func _ouvrir(k: int) -> void:
	var l := Sauve.ouvre_cosse(k)
	if l.is_empty(): return
	_bloque = true
	var beau := 0
	for r: Array in l:
		if r[0] == "heros" or r.size() > 2 and Donnees.HEROS.has(r[2]): beau = maxi(beau, Donnees.RANGS.find(Donnees.HEROS[r[1] if r[0] == "heros" else r[2]].rarete))
	var v := Control.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = MOUSE_FILTER_STOP
	add_child(v)
	var col := Color(Saison.COSSES[k].couleur)
	var lum := Color(Donnees.RARETES[Donnees.RANGS[beau]].couleur) if beau > 0 else col
	var e := {"coups": 0, "ouv": -1.0, "sec": -9.0, "sort": -1.0}
	var d := _d(v, func(x: Control):
		var t: float = x.get("t")
		x.draw_rect(Rect2(-50, -50, W + 100, H + 100), Color("0b2622"))
		var c := Vector2(W / 2, H * 0.5)
		var f: float = 0.25 + 0.2 * e.coups
		var cc: Color = col.lerp(lum, e.coups / 3.0)
		for i in 16:
			var an: float = i * TAU / 16 + t * (0.2 + 0.25 * e.coups)
			x.draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(an - 0.09) * 1000, c + Vector2.from_angle(an + 0.09) * 1000]), Color(cc, 0.06 + 0.05 * e.coups))
		x.draw_texture_rect(FX.tex("doux"), Rect2(c - Vector2(420, 420), Vector2(840, 840)), false, Color(cc, f))
		if e.sort >= 0.0:
			var k2: float = t - e.sort
			var ra := 300.0 + 1500.0 * k2
			x.draw_texture_rect(FX.tex("doux"), Rect2(c - Vector2(ra, ra), Vector2(ra, ra) * 2), false, Color(lum.lightened(0.35), minf(0.9, k2 * 3.0)))
		if e.ouv < 0.0: Style.ecrit(x, Vector2(W / 2, H - 50), ["Touche la cosse", "Encore", "Encore un coup !"][mini(2, e.coups)], 32, Color(1, 1, 1, 0.75 + 0.25 * sin(t * 5)), 8, null, 1), true)
	var sv := SubViewportContainer.new()
	sv.stretch = true
	sv.mouse_filter = MOUSE_FILTER_IGNORE
	sv.size = Vector2(W, H)
	v.add_child(sv)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	sv.add_child(vp)
	# les rayons sont peints sur un fond derrière la cosse : sa lumière s'y ajoute sans bord
	var vf := SubViewport.new()
	vf.size = Vector2i(int(W), int(H))
	vf.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.add_child(vf)
	d.reparent(vf, false)
	var o := Objet.creer("coffre_%d" % k)
	vp.add_child(o)
	var cam := Camera3D.new()
	cam.fov = 30
	var ho: float = o.hauteur
	cam.position = Vector3(0, ho * 1.05, ho * 3.5)
	vp.add_child(cam)
	cam.look_at(Vector3(0, ho * 0.47, 0))
	var fo := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(W / H, 1.0) * 2.0 * 30.0 * tan(deg_to_rad(15.0)) * 1.002
	fo.mesh = qm
	var mf := StandardMaterial3D.new()
	mf.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mf.albedo_texture = vf.get_texture()
	fo.material_override = mf
	fo.position = Vector3(0, 0, -30.0)
	cam.add_child(fo)
	var en := Environment.new()
	en.background_mode = Environment.BG_COLOR
	en.background_color = Color("0b2622")
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color("cfe0ff")
	en.ambient_light_energy = 0.75
	cam.environment = en
	var s := DirectionalLight3D.new()
	s.rotation_degrees = Vector3(-46, 34, 0)
	s.light_color = Color("fff0d0")
	s.light_energy = 1.35
	vp.add_child(s)
	o.jouer("attente")
	Son.jouer("coffre_tombe")
	var fl := ColorRect.new()
	fl.color = Color(1, 1, 1, 0)
	fl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fl.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(fl)
	var fin := func():
		v.queue_free()
		_bloque = false
		_montre(l, func(): va("cosses", false))
	v.gui_input.connect(func(ev: InputEvent):
		if not (ev is InputEventMouseButton and ev.pressed) or e.ouv >= 0.0 or d.t - e.sec < 0.22: return
		e.sec = d.t
		e.coups += 1
		Sauve.vibre(20 + 10 * e.coups)
		if e.coups < 3:
			o.jouer("secoue")
			Son.jouer("coffre_secoue", null, 0.0, 0.92 + 0.1 * e.coups)
		else:
			e.ouv = d.t
			o.jouer("ouverture")
			Son.jouer("coffre_secoue", null, 2.0, 0.8)
			o.ouvert.connect(func():
				Son.jouer("coffre_ouvre")
				if beau >= 2: Son.jouer("ui_deblocage")
				Sauve.vibre(60)
				e.sort = d.t
				var t := create_tween()
				t.tween_interval(0.62)
				t.tween_property(fl, "color", Color(lum.lightened(0.7), 1.0), 0.24)
				t.tween_callback(fin), CONNECT_ONE_SHOT)
		var t2 := create_tween()
		t2.tween_property(o, "scale", Vector3(1.12, 0.9, 1.12), 0.07)
		t2.tween_property(o, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))

# ------------------------------------------------------------ passe de saison

func _passe() -> void:
	fond(0.62)
	var n: int = Sauve.p.saison
	_entete(Saison.nom(n))
	var at := Sauve.palier_atteint()
	var ve := Saison.vedette(n)
	var haut := 104.0
	dessin(func(x: Control):
		var tt := portrait(ve)
		x.draw_texture_rect(FX.tex("doux"), Rect2(MG - 60, haut - 40, 300, 300), false, Color(Donnees.couleur(ve), 0.6))
		if tt: x.draw_texture_rect(tt, Rect2(MG, haut, 170, 170), false)
		Style.ecrit(x, Vector2(MG + 190, haut + 42), "Palier %d" % at, 38, Style.OR, 10)
		var pts := "%d / %d" % [int(fposmod(Sauve.p.points, Saison.COUT_PALIER)), Saison.COUT_PALIER] if at < Saison.PALIERS else "Terminé"
		Style.barre(x, Rect2(MG + 192, haut + 60, 380, 24), 1.0 if at >= Saison.PALIERS else fposmod(Sauve.p.points, Saison.COUT_PALIER) / Saison.COUT_PALIER, Style.OR)
		Style.ecrit(x, Vector2(MG + 382, haut + 80), pts, 21, Color.WHITE, 6, null, 1)
		var j := Saison.jours_restants()
		Style.ecrit(x, Vector2(MG + 192, haut + 118), "Encore %d jour%s. Chaque partie fait avancer." % [j, "s" if j > 1 else ""], 21, Color(1, 1, 1, 0.85), 5, Style.gras())
		Style.ecrit(x, Vector2(MG + 192, haut + 148), "Au bout de la voie d'or : %s." % Donnees.nom(ve), 21, Color(Donnees.RARETES.legendaire.couleur).lightened(0.3), 5, Style.gras()))
	if not Sauve.p.or:
		var ok: bool = Sauve.p.ambre >= Saison.PRIX_OR
		var g := b("Voie d'or", "ambre", Color("f0901f") if ok else Color("6f7f70"), Rect2(W - MD - 300, haut + 10, 300, 100), func():
			if Sauve.paie("ambre", Saison.PRIX_OR):
				Sauve.p.or = true
				Sauve.sauver()
				Son.jouer("ui_deblocage")
				va("passe", false)
			else:
				Son.jouer("ui_refus")
				_mot_bas("Il te manque %d d'ambre. Quêtes, succès et cadeaux en donnent." % (Saison.PRIX_OR - Sauve.p.ambre)), 34)
		g.sous = "%d d'ambre" % Saison.PRIX_OR
		g.taille_ico = 58
	if Sauve.passe_prets() > 0:
		var g := b("Tout prendre", "cadeau", Style.VERT, Rect2(W - MD - 300 - (320 if not Sauve.p.or else 0), haut + 10, 300, 100), func():
			var l: Array = []
			for i in at:
				for o in [false, true]:
					var d := Sauve.prend_passe(i, o)
					if d.size(): l.append(d)
			_montre(_groupe(l), func(): va("passe", false)), 32)
		g.pulse = true
	var pas := 136.0
	var y0 := 290.0
	var hh := H - y0
	var sc := _defile(Rect2(0, y0, W, hh), pas * Saison.PALIERS + 180, hh)
	var c: Control = sc[1]
	var hc := minf(250.0, (hh - 62) / 2.0)
	_d(c, func(x: Control):
		Style.ecrit(x, Vector2(MG + 6, hc / 2 + 4), "Libre", 25, Style.CREME, 7)
		Style.ecrit(x, Vector2(MG + 6, hc + 44 + hc / 2), "D'or", 25, Style.OR, 7)
		var y := hc + 20
		Style.barre(x, Rect2(128, y - 8, pas * Saison.PALIERS - 30, 16), clampf((float(Sauve.p.points) / Saison.COUT_PALIER) / Saison.PALIERS, 0, 1), Style.OR))
	for i in Saison.PALIERS:
		var x0 := 120.0 + i * pas
		for o in 2:
			var r: Array = Saison.palier(n, i, o == 1)
			var pris: bool = (Sauve.p.pris_or if o else Sauve.p.pris).has(i)
			var dispo: bool = i < at and not pris and (o == 0 or Sauve.p.or)
			var col := Style.VERT if dispo else ((Color("8a6420") if o else Color("2a6058")) if not pris else Color("24463f"))
			var g := Galet.neuf("", "", col, Rect2(x0, 4 if o == 0 else hc + 40, pas - 12, hc - 6), func():
				if dispo: _montre([Sauve.prend_passe(i, o == 1)], func(): va("passe", false)))
			g.pulse = dispo
			g.rayon = 30
			g.son = "palier" if dispo else ""
			c.add_child(g)
			_d(g, func(x: Control):
				_recompense(x, [0] + r, Vector2((pas - 12) / 2, hc / 2 - 10), pris, minf(hc / 155.0, 0.92))
				if o == 1 and not Sauve.p.or: Style.image(x, "cadenas", Vector2(pas - 34, 20), 28))
		_d(c, func(x: Control):
			x.draw_circle(Vector2(x0 + (pas - 12) / 2, hc + 20), 20, Style.ENCRE)
			x.draw_circle(Vector2(x0 + (pas - 12) / 2, hc + 20), 16, Style.OR if i < at else Color("3f6a63"))
			Style.ecrit(x, Vector2(x0 + (pas - 12) / 2, hc + 27), str(i + 1), 18, Color.WHITE, 5, null, 1))
	sc[0].set_deferred("scroll_horizontal", int(maxf(0.0, 120 + at * pas - W / 2)))

## Regroupe les petites récompenses pour ne pas en montrer trente à la suite.
func _groupe(l: Array) -> Array:
	var g := 0
	var a := 0
	var co := [0, 0, 0]
	var r: Array = []
	for x: Array in l:
		if x.size() > 2 and Donnees.HEROS.has(x[2]): r.append(x)
		elif x[0] == "graines": g += x[1]
		elif x[0] == "ambre": a += x[1]
		elif x[0] == "cosse": co[x[1]] += 1
		else: r.append(x)
	if a > 0: r.push_front(["ambre", a])
	if g > 0: r.push_front(["graines", g])
	for k in 3:
		if co[k] > 0: r.append(["cosse", k, co[k]])
	return r

# ------------------------------------------------------------ boutique

func _boutique() -> void:
	fond(0.62)
	_entete("Boutique")
	# cadeau du jour
	var lj := (W - MG - MD - 40) / 7
	var pj := Cadre.neuf(Rect2(MG, 100, W - MG - MD, 196), PANNEAU)
	pj.rayon = 38
	add_child(pj)
	var ou: int = Sauve.p.cadeau_n % 7
	var pret := Sauve.cadeau_pret()
	_d(pj, func(x: Control): Style.ecrit(x, Vector2(28, 36), "Cadeau du jour" if pret else "Reviens demain pour la suite", 24, Style.CREME, 6))
	for i in 7:
		var fait: bool = i < ou or (ou == 0 and not pret and Sauve.p.cadeau_n > 0)
		var dispo: bool = i == ou and pret
		var g := Galet.neuf("", "", Style.OR if dispo else (Color("24463f") if fait else Color("2a6f66")), Rect2(20 + i * lj, 48, lj - 10, 132), func():
			if dispo: _montre([Sauve.prend_cadeau()], func(): va("boutique", false)))
		g.pulse = dispo
		if not dispo: g.son = ""
		pj.add_child(g)
		_d(g, func(x: Control):
			_recompense(x, [0] + Saison.CADEAUX[i], Vector2((lj - 10) / 2, 56), fait, 0.86)
			Style.ecrit(x, Vector2(14, 26), str(i + 1), 20, Color(1, 1, 1, 0.8), 5))
	# offres
	var of := Sauve.offres()
	var n := of.size() + 1
	var l := (W - MG - MD - (n - 1) * 14) / n
	var y := 344.0
	var hh := H - y - 26
	dessin(func(x: Control): Style.ecrit(x, Vector2(MG + 8, 332), "Offres du jour", 26, Style.CREME, 7))
	for i in of.size():
		var o: Array = of[i]
		var pris: bool = Sauve.offre_prise(i)
		var ok: bool = Sauve.p[o[2]] >= o[3]
		var ra := ""
		if o[0] == "heros": ra = Donnees.HEROS[o[1]].rarete
		var p := Cadre.neuf(Rect2(MG + i * (l + 14), y, l, hh), Color(Donnees.RARETES[ra].couleur).darkened(0.35) if ra != "" else Color("2a5f58"))
		add_child(p)
		_d(p, func(x: Control):
			_recompense(x, [0, o[0], o[1]], Vector2(l / 2, hh / 2 - 48), pris, minf(1.4, hh / 240.0))
			if ra != "": Style.ecrit(x, Vector2(l / 2, 34), Donnees.RARETES[ra].nom, 20, Color(Donnees.RARETES[ra].couleur).lightened(0.4), 5, Style.gras(), 1)
			elif o[0] == "habillage": Style.ecrit(x, Vector2(l / 2, 34), "Pour %s" % Donnees.nom(str(o[1]).split(":")[0]), 19, Color(1, 1, 1, 0.85), 4, Style.gras(), 1))
		if not pris:
			var g := Galet.neuf(str(o[3]), "graine" if o[2] == "graines" else "ambre", (Style.VERT if o[2] == "graines" else Color("f08a1f")) if ok else Color("5d7672"), Rect2(20, hh - 96, l - 40, 76), func():
				var d := Sauve.prend_offre(i)
				if d.size(): _montre([d], func(): va("boutique", false))
				else:
					Son.jouer("ui_refus")
					_mot_bas("Il te manque %d %s." % [o[3] - Sauve.p[o[2]], "graines" if o[2] == "graines" else "d'ambre"]), 32)
			p.add_child(g)
	var gc := b("Cosses", "cosse", Color("4fa83a"), Rect2(MG + of.size() * (l + 14), y, l, hh), func(): va("cosses"), 32)
	gc.sous = "Des surprises"
	gc.pastille = Sauve.p.cosses[0] + Sauve.p.cosses[1] + Sauve.p.cosses[2]
	gc.taille_ico = 70

# ------------------------------------------------------------ profil et onglets

func _profil() -> void:
	fond(0.64)
	_entete("")
	var o := [["profil", "Profil", "profil", 0], ["succes", "Succès", "trophee", Sauve.succes_prets()], ["classement", "Habitués", "classement", 0], ["courrier", "Courrier", "courrier", Sauve.non_lus()]]
	var x0 := MG + 100
	var l := minf(214.0, (W - MG - MD - 100 - 400) / 4 - 8)
	for i in 4:
		var g := b(o[i][1], o[i][2], Style.OR if _ong == o[i][0] else Color("2a6058"), Rect2(x0 + i * (l + 8), 18, l, 66), func():
			_ong = o[i][0]
			va("profil", false), 24)
		g.son = "ui_onglet"
		g.taille_ico = 36
		g.pastille = o[i][3]
	call("_onglet_" + _ong)

func _onglet_profil() -> void:
	var lg := (W - MG - MD) * 0.5 - 10
	var hh := H - 104 - 24
	var p := Cadre.neuf(Rect2(MG, 104, lg, hh), PANNEAU)
	add_child(p)
	var fav := "braise"
	for h: String in Sauve.p.heros:
		if Sauve.petales(h) > Sauve.petales(fav): fav = h
	_d(p, func(x: Control):
		Style.bloc(x, Rect2(26, 24, 128, 128), Donnees.couleur(Sauve.p.icone).darkened(0.1), 44, 5, 2, false)
		var t := portrait(Sauve.p.icone)
		if t: x.draw_texture_rect(t, Rect2(24, 18, 130, 130), false)
		Style.ecrit(x, Vector2(176, 64), Sauve.p.nom, 40, Color.WHITE, 10)
		Style.ecrit(x, Vector2(176, 98), Saison.TITRES.get(Sauve.p.titre, "Nouvelle pousse"), 24, Style.OR, 6, Style.gras())
		Style.ecrit(x, Vector2(176, 132), "%s sur %d dans la forêt" % [_place(_rang()), Habitues.TOUS.size() + 1], 21, Color(1, 1, 1, 0.8), 5, Style.gras())
		var pa: int = maxi(1, Sauve.compteur("parties"))
		var st := [["petale", "Pétales", Sauve.total()], ["trophee", "Victoires", Sauve.compteur("victoires")], ["horloge", "Réussite", "%d %%" % int(100.0 * Sauve.compteur("victoires") / pa)], ["crane", "KO", Sauve.compteur("ko")], ["goutte", "Gouttes versées", Sauve.compteur("depot")], ["noix", "Buts", Sauve.compteur("but")], ["couronne", "Couronnes", Sauve.compteur("couronne")], ["lune", "Vague record", Sauve.p.nuit_record], ["brume", "Brumes gagnées", Sauve.compteur("v_brume")], ["heros", "Héros favori", Donnees.nom(fav)]]
		for i in st.size():
			var q := Vector2(30 + (i % 2) * (lg / 2 - 16), 186 + (i / 2) * minf(76.0, (hh - 190) / 5))
			Style.image(x, st[i][0], q + Vector2(24, 18), 44)
			Style.ecrit(x, q + Vector2(56, 16), str(st[i][2]), 26, Color.WHITE, 6)
			Style.ecrit(x, q + Vector2(56, 38), st[i][1], 18, Color(1, 1, 1, 0.7), 4, Style.gras()))
	var x2 := MG + lg + 20
	var p2 := Cadre.neuf(Rect2(x2, 104, lg, hh), PANNEAU)
	add_child(p2)
	_d(p2, func(x: Control):
		Style.ecrit(x, Vector2(28, 42), "Ton image et ton titre", 25, Style.CREME, 6)
		Style.ecrit(x, Vector2(28, hh * 0.47 + 4), "Tes bulles en partie", 25, Style.CREME, 6)
		Style.ecrit(x, Vector2(lg - 28, hh * 0.47 + 4), "%d sur %d" % [Sauve.p.roue.size(), Saison.BULLES], 21, Style.OR, 5, null, 2))
	var g := Galet.neuf("Image", "heros", Color("ff8f3d"), Rect2(26, 60, (lg - 64) / 2, 78), func():
		var i: int = Sauve.p.heros.find(Sauve.p.icone)
		Sauve.p.icone = Sauve.p.heros[(i + 1) % Sauve.p.heros.size()]
		Sauve.sauver()
		va("profil", false), 26)
	p2.add_child(g)
	var t2 := Galet.neuf("Titre", "etoile", Color("8a6bf0"), Rect2(38 + (lg - 64) / 2, 60, (lg - 64) / 2, 78), func():
		var l: Array = [""] + Sauve.p.titres
		Sauve.p.titre = l[(l.find(Sauve.p.titre) + 1) % l.size()]
		Sauve.sauver()
		if l.size() == 1: _mot_bas("Les titres se gagnent dans les succès.")
		else: va("profil", false), 26)
	t2.sous = "%d gagné%s" % [Sauve.p.titres.size(), "s" if Sauve.p.titres.size() > 1 else ""]
	p2.add_child(t2)
	var nom := Galet.neuf("Changer de nom", "", Color("2f9bd8"), Rect2(26, 150, lg - 52, 62), func(): va("nom"), 24)
	p2.add_child(nom)
	var ids := Saison.EMOTES.keys()
	var y0 := hh * 0.47 + 20
	var cols := 6
	var le := (lg - 44) / cols
	var he := minf(118.0, (hh - y0 - 14) / 2)
	for i in ids.size():
		var id: String = ids[i]
		var a: bool = Sauve.p.emotes.has(id)
		var mis: bool = Sauve.p.roue.has(id)
		var ge := Galet.neuf("", "", Style.OR if mis else (Color("2a6f66") if a else Color("24463f")), Rect2(22 + (i % cols) * le, y0 + (i / cols) * he, le - 8, he - 8), func():
			if not a: _mot_bas("Cette bulle se trouve dans les cosses et le passe.")
			elif mis and Sauve.p.roue.size() > 1: Sauve.p.roue.erase(id)
			elif not mis and Sauve.p.roue.size() < Saison.BULLES: Sauve.p.roue.append(id)
			elif not mis: _mot_bas("Six bulles au plus : retires-en une.")
			Sauve.sauver()
			if a and (mis or Sauve.p.roue.has(id)): va("profil", false))
		ge.rayon = 26
		p2.add_child(ge)
		_d(ge, func(x: Control):
			Style.image(x, "e_" + id, Vector2((le - 8) / 2, (he - 8) / 2 - 12), minf(58, he - 50), Color.WHITE if a else Color(0.25, 0.35, 0.34))
			Style.ecrit(x, Vector2((le - 8) / 2, he - 24), Saison.EMOTES[id] if a else "?", 15, Color.WHITE, 4, Style.gras(), 1))

func _onglet_succes() -> void:
	var l := (W - MG - MD - 16) / 2
	var hh := 116.0
	var n := Saison.SUCCES.size()
	var sc := _defile(Rect2(MG, 100, W - MG - MD, H - 100), W - MG - MD, ceilf(n / 2.0) * (hh + 12) + 30)
	var c: Control = sc[1]
	# ce qui est à prendre d'abord
	var tri := Saison.SUCCES.duplicate()
	tri.sort_custom(func(a, z): return _note_succes(a) > _note_succes(z))
	for i in n:
		var s: Dictionary = tri[i]
		var k := int(Sauve.p.succes.get(s.id, 0))
		var fini := k >= 3
		var v := Sauve.compteur(s.id)
		var but: int = s.n[mini(k, 2)]
		var pret := not fini and v >= but
		var p := Cadre.neuf(Rect2((i % 2) * (l + 16), 8 + (i / 2) * (hh + 12), l, hh), Color("2f7a5a") if fini else PANNEAU)
		p.mouse_filter = MOUSE_FILTER_PASS
		c.add_child(p)
		_d(p, func(x: Control):
			Style.image(x, s.ico, Vector2(58, 52), 66)
			for q in 3: Style.image(x, "etoile", Vector2(34 + q * 24, 92), 24, Color.WHITE if q < k else Color(0.1, 0.2, 0.2, 0.8))
			var tt := 25
			while Style.largeur(s.txt % but, tt) > l - 270: tt -= 1
			Style.ecrit(x, Vector2(108, 42), s.txt % but, tt, Color.WHITE, 6)
			if fini: Style.ecrit(x, Vector2(108, 80), "Titre : " + Saison.TITRES[s.titre], 21, Style.OR, 5, Style.gras())
			else:
				Style.barre(x, Rect2(110, 60, l - 290, 18), float(v) / but, Style.OR if pret else Style.BLEU)
				Style.ecrit(x, Vector2(110 + (l - 290) / 2, 77), "%d / %d" % [mini(v, but), but], 18, Color.WHITE, 5, null, 1)
				if k == 2: Style.ecrit(x, Vector2(108, 98), "Titre : " + Saison.TITRES[s.titre], 17, Style.OR, 4, Style.gras())
				if not pret:
					Style.image(x, "ambre", Vector2(l - 122, 52), 44)
					Style.ecrit(x, Vector2(l - 92, 63), str(Saison.GAIN_SUCCES[k]), 30, Style.CREME, 7))
		if pret:
			var g := Galet.neuf("+%d" % Saison.GAIN_SUCCES[k], "ambre", Style.OR, Rect2(l - 164, 18, 146, 74), func(): _montre(Sauve.prend_succes(s), func(): va("profil", false)), 28)
			g.son = "succes"
			g.pulse = true
			p.add_child(g)

func _note_succes(s: Dictionary) -> float:
	var k := int(Sauve.p.succes.get(s.id, 0))
	if k >= 3: return -1.0
	var r: float = float(Sauve.compteur(s.id)) / s.n[k]
	return 10.0 + r if r >= 1.0 else r

func _onglet_classement() -> void:
	var l: Array = []
	for h: String in Habitues.TOUS: l.append([h, Sauve.petales_habitue(h)])
	l.append(["", Sauve.total()])
	l.sort_custom(func(a, z): return a[1] > z[1] if a[1] != z[1] else a[0] == "")
	var hh := 74.0
	var lg := (W - MG - MD) * 0.56
	var sc := _defile(Rect2(MG, 100, lg, H - 100), lg, l.size() * (hh + 6) + 24)
	var c: Control = sc[1]
	var ou := 0
	for i in l.size():
		var h: String = l[i][0]
		var moi := h == ""
		if moi: ou = i
		var nom: String = Sauve.p.nom if moi else Habitues.pseudo(h)
		var ic: String = Sauve.p.icone if moi else Habitues.TOUS[h][1][0]
		var g := Galet.neuf("", "", Color("4f8f1f") if moi else (Color("3f7a86") if h == _hab else Color("235850")), Rect2(0, 6 + i * (hh + 6), lg - 8, hh), func():
			if not moi:
				_hab = h
				va("profil", false))
		g.rayon = 28
		c.add_child(g)
		_d(g, func(x: Control):
			var m: Color = [Style.OR, Color("d5e2e8"), Color("e09a5a")][i] if i < 3 else Color.WHITE
			Style.ecrit(x, Vector2(44, 45), str(i + 1), 28, m, 7, null, 1)
			var t := portrait(ic)
			if t: x.draw_texture_rect(t, Rect2(82, 0, 66, 66), false)
			Style.ecrit(x, Vector2(162, 34), nom, 26, Color.WHITE, 6)
			Style.ecrit(x, Vector2(162, 57), Saison.TITRES.get(Sauve.p.titre, "Nouvelle pousse") if moi else Habitues.caractere(h).nom, 18, Color(1, 1, 1, 0.75), 4, Style.gras())
			Style.image(x, "petale", Vector2(lg - 116, 34), 34)
			Style.ecrit(x, Vector2(lg - 94, 44), str(l[i][1]), 26, Color("ffd0dc"), 6))
	sc[0].set_deferred("scroll_vertical", int(maxf(0.0, ou * (hh + 6) - 220)) if _hab == "" else _defil)
	sc[0].get_v_scroll_bar().value_changed.connect(func(v): _defil = int(v))
	# fiche
	var lp := W - MD - MG - lg - 14
	var hp := H - 104 - 24
	var p := Cadre.neuf(Rect2(MG + lg + 14, 104, lp, hp), PANNEAU)
	add_child(p)
	if _hab == "":
		_texte(p, "Quarante habitués vivent dans cette forêt. Ce sont des personnages du jeu : ils ont leurs héros préférés, leur caractère et leurs manies, et ils se souviennent de vos parties. Touche un nom pour faire connaissance.", Rect2(34, 40, lp - 68, hp - 80), 25, Style.CREME)
		return
	var f: Array = Habitues.TOUS[_hab]
	var s: Dictionary = Sauve.p.habitues.get(_hab, {"avec": 0, "gagne": 0, "contre": 0, "perdu": 0})
	_d(p, func(x: Control):
		for i in 2:
			var t := portrait(f[1][i])
			if t: x.draw_texture_rect(t, Rect2(26 + i * 122, 14, 130, 130), false)
		Style.ecrit(x, Vector2(30, 186), f[0], 36, Color.WHITE, 9)
		Style.ecrit(x, Vector2(30, 216), Habitues.caractere(_hab).nom, 22, Style.OR, 5, Style.gras())
		var l2 := [["Ensemble", s.avec, "%d gagnée%s" % [s.gagne, "s" if s.gagne > 1 else ""]], ["Face à face", s.contre, "%d pour toi" % (s.contre - s.perdu)]]
		for i in 2:
			var y := hp - 130 + i * 50
			Style.ecrit(x, Vector2(32, y), l2[i][0], 24, Style.CREME, 6)
			Style.ecrit(x, Vector2(lp * 0.52, y), str(l2[i][1]), 28, Color.WHITE, 7, null, 1)
			Style.ecrit(x, Vector2(lp - 30, y), l2[i][2], 21, Color(1, 1, 1, 0.8), 5, Style.gras(), 2))
	_texte(p, "« %s »" % f[5], Rect2(30, 232, lp - 60, 110), 26, Color(1, 1, 1, 0.9))
var _defil := 0

func _onglet_courrier() -> void:
	var l: Array = Sauve.p.courrier
	if l.is_empty():
		dessin(func(x: Control):
			Style.image(x, "courrier", Vector2(W / 2, H / 2 - 30), 130)
			Style.ecrit(x, Vector2(W / 2, H / 2 + 80), "Rien pour l'instant. Joue avec les habitués, ils t'écriront.", 28, Style.CREME, 7, Style.gras(), 1))
		return
	var ll := minf(1100.0, W - 140)
	var hs: Array = []
	var tot := 20.0
	for m: Dictionary in l:
		var n := _coupe(m.txt, Style.gras(), 24, ll - 180).size()
		hs.append(76.0 + n * 32)
		tot += 88.0 + n * 32
	var sc := _defile(Rect2(W / 2 - ll / 2, 100, ll, H - 100), ll, tot)
	var y := 8.0
	for i in l.size():
		var m: Dictionary = l[i]
		var hh: float = hs[i]
		var neuf: bool = not m.lu
		var p := Cadre.neuf(Rect2(4, y, ll - 8, hh), Color("2a6f66") if neuf else PANNEAU)
		p.mouse_filter = MOUSE_FILTER_PASS
		sc[1].add_child(p)
		_d(p, func(x: Control):
			var t := portrait(Habitues.TOUS[m.de][1][0]) if m.de != "" and Habitues.TOUS.has(m.de) else null
			if t: x.draw_texture_rect(t, Rect2(18, 4, 92, 92), false)
			else: Style.image(x, "arbre", Vector2(64, 48), 70)
			Style.ecrit(x, Vector2(128, 38), Habitues.pseudo(m.de) if m.de != "" else "La forêt", 26, Style.OR if neuf else Style.CREME, 6)
			var lig := _coupe(m.txt, Style.gras(), 24, ll - 180)
			for k in lig.size(): Style.ecrit(x, Vector2(128, 70 + k * 32), lig[k], 24, Color.WHITE, 0, Style.gras()))
		m.lu = true
		y += hh + 12
	Sauve.sauver()
