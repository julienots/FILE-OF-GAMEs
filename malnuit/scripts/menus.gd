class_name Menus extends Control
## Titre, pause, réglages, le livre, cartes de souvenir, dialogue final. Papier, encre, rien d'autre.
const ROMAIN = preload("res://fonts/IMFePIrm28P.ttf")
const ITALIQUE = preload("res://fonts/IMFePIit28P.ttf")
const PETITES = preload("res://fonts/IMFePIsc28P.ttf")
const OS_ := Color("e9dfca")
const ENCRE := Color("231a14")
signal suite
var monde: Node
var page := ""
var _boite: Control
var _retour := Callable()
var _lignes := []
var _passer := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS

func fermer() -> void:
	page = ""
	if _boite: _boite.queue_free(); _boite = null
	mouse_filter = MOUSE_FILTER_IGNORE

func _ouvrir(p: String, fond := 0.0) -> Control:
	fermer()
	page = p
	_boite = Control.new()
	_boite.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_boite.mouse_filter = MOUSE_FILTER_STOP
	add_child(_boite)
	if fond > 0.0:
		var r := ColorRect.new()
		r.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/encre.gdshader")
		m.set_shader_parameter("force", fond)
		r.material = m
		r.mouse_filter = MOUSE_FILTER_IGNORE
		_boite.add_child(r)
	_boite.modulate.a = 0.0
	_boite.create_tween().tween_property(_boite, "modulate:a", 1.0, 0.35)
	return _boite

func _texte(p: Node, t: String, f: Font, s: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", s); l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = al
	l.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(l)
	return l

func _lien(p: Node, t: String, f: Callable, s := 34, c := OS_, al := HORIZONTAL_ALIGNMENT_LEFT) -> Button:
	var b := Button.new()
	b.text = t
	b.flat = true
	b.alignment = al
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", ROMAIN); b.add_theme_font_size_override("font_size", s)
	for k in ["font_color", "font_hover_color", "font_focus_color"]: b.add_theme_color_override(k, c)
	b.add_theme_color_override("font_pressed_color", Color("e0523c"))
	b.add_theme_color_override("font_hover_pressed_color", Color("e0523c"))
	b.add_theme_color_override("font_disabled_color", Color(c, 0.35))
	for k in ["normal", "hover", "pressed", "disabled", "focus"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_top = 7; e.content_margin_bottom = 7; e.content_margin_left = 6; e.content_margin_right = 6
		b.add_theme_stylebox_override(k, e)
	b.pressed.connect(func(): Son.joue("bouton", null, -4.0); f.call())
	p.add_child(b)
	return b

func _colonne(p: Control, r: Rect2, sep := 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.anchor_left = r.position.x; v.anchor_top = r.position.y; v.anchor_right = r.end.x; v.anchor_bottom = r.end.y
	return v

# ------------------------------------------------------------ titre et pause

func titre() -> void:
	var b := _ouvrir("titre", 0.55)
	var v := _colonne(b, Rect2(0.09, 0.13, 0.5, 0.8), 0)
	var t := _texte(v, "Malnuit", ROMAIN, 138, OS_)
	t.add_theme_constant_override("outline_size", 10); t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.4))
	_texte(v, "Ils ont noué leurs cauchemars à ton nom.", ITALIQUE, 29, Color(OS_, 0.85))
	var e := Control.new(); e.custom_minimum_size.y = 50; v.add_child(e)
	if Etat.existe(): _lien(v, "Reprendre", monde.reprendre, 42)
	_lien(v, "Commencer" if not Etat.existe() else "Tout recommencer", _nouvelle, 42 if not Etat.existe() else 34)
	_lien(v, "Réglages", func(): reglages(titre), 34)
	_lien(v, "Crédits", _credits, 34)
	if not Etat.fins.is_empty():
		_texte(b, "Fins vécues : " + ", ".join(Etat.fins.map(func(f): return "rendre la nuit" if f == "rendre" else "régner")), ITALIQUE, 22, Color(OS_, 0.7)).set_position(Vector2(120, 660))

func _nouvelle() -> void:
	if not Etat.existe(): monde.nouvelle(); return
	var b := _ouvrir("sur", 0.8)
	var v := _colonne(b, Rect2(0.09, 0.3, 0.7, 0.6), 8)
	_texte(v, "Ta partie en cours sera effacée.", ROMAIN, 40, OS_)
	_lien(v, "Recommencer depuis le début", monde.nouvelle, 34)
	_lien(v, "Revenir", titre, 34)

func _credits() -> void:
	var b := _ouvrir("credits", 0.9)
	var v := _colonne(b, Rect2(0.09, 0.08, 0.82, 0.84), 5)
	_texte(v, "Crédits", ROMAIN, 54, OS_)
	for l in ["Une idée de Julien. Écrit, modelé, sonorisé et programmé avec Claude.", "Corps et vêtements : MakeHuman et sa communauté, domaine public. Mouvements : captures de l'université Carnegie Mellon, mocap.cs.cmu.edu, base financée par la NSF (EIA-0196217).", "Matières, meubles, arbres et ciels : Poly Haven, domaine public.", "Sons enregistrés : auteurs d'OpenGameArt, domaine public. Musiques, voix, cloche et bruits de la Malnuit composés pour le jeu.", "Caractères IM Fell DW Pica d'Igino Marini, licence OFL.", "Moteur Godot 4.5, licence MIT. godotengine.org/license"]:
		var t := _texte(v, l, ITALIQUE, 25, Color(OS_, 0.9)); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lien(v, "Revenir", titre, 34)

func pause() -> void:
	var b := _ouvrir("pause", 0.85)
	var v := _colonne(b, Rect2(0.09, 0.14, 0.6, 0.8), 2)
	_texte(v, "Tu retiens ton souffle", ROMAIN, 58, OS_)
	_texte(v, "%s %d. %d nœud%s sur 7 défait%s." % ["Nuit" if monde.phase == "nuit" else "Jour", Etat.jour, Etat.noeuds.size(), "s" if Etat.noeuds.size() > 1 else "", "s" if Etat.noeuds.size() > 1 else ""], ITALIQUE, 26, Color(OS_, 0.85))
	var e := Control.new(); e.custom_minimum_size.y = 26; v.add_child(e)
	_lien(v, "Continuer", monde.reprendre_jeu, 40)
	if monde.etat == "jeu" and not monde.rose_puits: _lien(v, "Attendre l'aube" if monde.phase == "nuit" else "Attendre la nuit", monde.attendre, 34)
	if monde.reve: _lien(v, "Quitter le rêve", monde.quitter_reve, 34)
	_lien(v, "Réglages", func(): reglages(pause), 34)
	_lien(v, "Sauver et revenir au titre", monde.au_titre, 34)

func reglages(retour: Callable) -> void:
	var b := _ouvrir("reglages", 0.9)
	var v := _colonne(b, Rect2(0.09, 0.08, 0.72, 0.86), 6)
	_texte(v, "Réglages", ROMAIN, 54, OS_)
	var g := GridContainer.new(); g.columns = 2
	g.add_theme_constant_override("h_separation", 50); g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	_texte(g, "Image", ITALIQUE, 28, OS_)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 26); g.add_child(h)
	var l := []
	for i in 3:
		var bt := _lien(h, ["Légère", "Belle", "Superbe"][i], func(): Etat.reglages["auto"] = false; Etat.regler("qualite", i); monde.qualite(); _marquer(l, i), 28)
		l.append(bt)
	_marquer(l, Etat.reglages["qualite"])
	for q in [["Luminosité", "luminosite", 0.7, 2.0], ["Musique", "musique", 0.0, 1.0], ["Sons", "sons", 0.0, 1.0], ["Vitesse du regard", "sensibilite", 0.3, 2.0]]:
		_texte(g, q[0], ITALIQUE, 28, OS_)
		var s := HSlider.new()
		s.min_value = q[2]; s.max_value = q[3]; s.step = 0.05; s.value = Etat.reglages[q[1]]
		s.custom_minimum_size = Vector2(380, 46)
		s.focus_mode = Control.FOCUS_NONE
		var st := StyleBoxFlat.new(); st.bg_color = Color(OS_, 0.28); st.content_margin_top = 2; st.content_margin_bottom = 2; st.set_corner_radius_all(2)
		var sg: StyleBoxFlat = st.duplicate(); sg.bg_color = Color(OS_, 0.9)
		s.add_theme_stylebox_override("slider", st); s.add_theme_stylebox_override("grabber_area", sg); s.add_theme_stylebox_override("grabber_area_highlight", sg)
		var bille := _bille()
		s.add_theme_icon_override("grabber", bille); s.add_theme_icon_override("grabber_highlight", bille)
		s.value_changed.connect(func(x): Etat.regler(q[1], x))
		g.add_child(s)
	for q in [["Vibrations", "vibration"], ["Regard vertical inversé", "inverser"]]:
		_texte(g, q[0], ITALIQUE, 28, OS_)
		var bt := _lien(g, "", func(): pass, 28)
		bt.text = "oui" if Etat.reglages[q[1]] else "non"
		bt.pressed.connect(func(): Etat.regler(q[1], not Etat.reglages[q[1]]); bt.text = "oui" if Etat.reglages[q[1]] else "non")
	_lien(v, "Revenir", retour, 34)

static var _b: Texture2D
static func _bille() -> Texture2D:
	if _b == null:
		var im := Image.create_empty(34, 34, false, Image.FORMAT_RGBA8)
		for y in 34:
			for x in 34: im.set_pixel(x, y, Color(0.93, 0.89, 0.8, smoothstep(12.5, 11.0, Vector2(x - 16.5, y - 16.5).length())))
		_b = ImageTexture.create_from_image(im)
	return _b

func _marquer(l: Array, i: int) -> void:
	for k in l.size(): for c in ["font_color", "font_hover_color"]: l[k].add_theme_color_override(c, OS_ if k == i else Color(OS_, 0.4))

# ------------------------------------------------------------ le livre

func livre() -> void:
	var b := _ouvrir("livre", 0.75)
	var p := ColorRect.new()
	p.anchor_left = 0.5; p.anchor_right = 0.5; p.anchor_top = 0.5; p.anchor_bottom = 0.5
	p.offset_left = -575; p.offset_right = 575; p.offset_top = -346; p.offset_bottom = 346
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/papier.gdshader")
	m.set_shader_parameter("taille", Vector2(1150, 692))
	p.material = m
	b.add_child(p)
	var g := _colonne(p, Rect2(0.055, 0.05, 0.42, 0.9), 0)
	_texte(g, "Ceux qui t'ont noué", ROMAIN, 34, ENCRE)
	for mi in Donnees.MAISONS:
		var fait: bool = mi["id"] in Etat.noeuds
		var t := _texte(g, mi["nom"] + (". Le nœud est défait." if fait else ""), PETITES, 20, Color("8a2a1c") if fait else ENCRE)
		t.custom_minimum_size.y = 27
		t.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		for q in mi["gens"]:
			var f := Etat.personne(q["id"])
			var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); h.custom_minimum_size.y = 26
			g.add_child(h)
			var n := _texte(h, q["nom"] + ", " + q["metier"], ITALIQUE, 18, Color(ENCRE, 0.45 if f["brise"] else 0.95))
			n.custom_minimum_size.x = 300; n.clip_text = true
			var j := Jauge.new(); j.k = f["raison"] / 100.0; j.custom_minimum_size = Vector2(140, 20); j.brise = f["brise"]
			h.add_child(j)
	var d := _colonne(p, Rect2(0.535, 0.05, 0.415, 0.9), 0)
	var et := HBoxContainer.new(); d.add_child(et)
	var tt := _texte(et, "Ce que la peur t'apprend", ROMAIN, 34, ENCRE); tt.size_flags_horizontal = SIZE_EXPAND_FILL
	_texte(et, "%d effroi" % Etat.effroi, PETITES, 24, Color("8a2a1c"))
	for a in Donnees.AMELIORATIONS:
		var su := Etat.a(a["id"])
		var h := HBoxContainer.new(); h.custom_minimum_size.y = 58; h.add_theme_constant_override("separation", 8)
		d.add_child(h)
		var c := VBoxContainer.new(); c.size_flags_horizontal = SIZE_EXPAND_FILL; c.add_theme_constant_override("separation", -5); h.add_child(c)
		_texte(c, a["nom"], ROMAIN, 23, Color(ENCRE, 0.5) if su else ENCRE)
		var x := _texte(c, a["texte"], ITALIQUE, 17, Color(ENCRE, 0.5 if su else 0.85))
		x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; x.custom_minimum_size.x = 350; x.add_theme_constant_override("line_spacing", -4)
		if su: _texte(h, "appris", ITALIQUE, 20, Color(ENCRE, 0.5))
		else:
			var bt := _lien(h, "%d" % a["prix"], func():
				if Etat.acheter(a["id"]): Son.joue("effroi", null, -4.0); Etat.vibrer(60); livre(), 28, Color("8a2a1c"))
			bt.add_theme_color_override("font_disabled_color", Color(ENCRE, 0.35))
			bt.disabled = Etat.effroi < a["prix"]
			bt.custom_minimum_size = Vector2(74, 52)
	var f := _lien(b, "Fermer", monde.reprendre_jeu, 30)
	f.anchor_left = 1; f.anchor_right = 1; f.offset_left = -130; f.offset_right = -20; f.offset_top = 14

class Jauge extends Control:
	var k := 1.0
	var brise := false
	func _draw() -> void:
		var y := size.y / 2
		if brise:
			draw_string(preload("res://fonts/IMFePIit28P.ttf"), Vector2(0, y + 6), "sa raison a cédé", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("8a2a1c"))
			return
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.14, 0.1, 0.08, 0.25), 1.5, true)
		for i in 24:
			var x := i / 24.0
			if x > k: break
			draw_line(Vector2(x * size.x, y + 4 + sin(i * 1.7)), Vector2(x * size.x + 4, y - 5 + cos(i * 2.3)), Color(0.14, 0.1, 0.08, 0.9), 1.8, true)

# ------------------------------------------------------------ cartes et dialogue

func carte(t: String, texte: String, fond := 0.95, passe := "Continuer") -> void:
	## Une page de souvenir : le texte vient mot à mot, un toucher l'affiche entier, un second ferme.
	var b := _ouvrir("carte", fond)
	var v := _colonne(b, Rect2(0.17, 0.22, 0.66, 0.6), 18)
	if t != "": _texte(v, t, PETITES, 34, Color("e0523c"), HORIZONTAL_ALIGNMENT_CENTER)
	var l := _texte(v, texte, ITALIQUE, 35, OS_, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.visible_characters = 0
	var tw := b.create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(l, "visible_characters", texte.length(), texte.length() * 0.036)
	var f := _lien(v, passe, func(): pass, 27, Color(OS_, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	f.modulate.a = 0.0
	tw.tween_callback(func(): l.visible_characters = -1)
	tw.tween_property(f, "modulate:a", 1.0, 0.5)
	f.mouse_filter = MOUSE_FILTER_IGNORE
	b.gui_input.connect(func(e):
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed: avancer(l, tw, f))
	_avance = func(): avancer(l, tw, f)
	await suite
	fermer()

var _avance := Callable()
func avancer(l: Label, tw: Tween, f: Control) -> void:
	if l.visible_characters >= 0 and l.visible_characters < l.text.length():
		tw.kill()
		l.visible_characters = -1
		f.modulate.a = 1.0
	else: suite.emit()

func choix(texte: String, a: Array, r: Callable) -> void:
	var b := _ouvrir("choix", 0.7)
	var v := _colonne(b, Rect2(0.15, 0.2, 0.7, 0.62), 14)
	var l := _texte(v, texte, ITALIQUE, 34, OS_, HORIZONTAL_ALIGNMENT_CENTER); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var e := Control.new(); e.custom_minimum_size.y = 16; v.add_child(e)
	for q in a:
		_lien(v, q[1], func(): fermer(); r.call(q[0]), 42, OS_, HORIZONTAL_ALIGNMENT_CENTER)
		_texte(v, q[2], ITALIQUE, 23, Color(OS_, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
