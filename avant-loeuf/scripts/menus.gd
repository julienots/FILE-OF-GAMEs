extends CanvasLayer
## Titre, pause, réglages, crédits.
signal choix(quoi: String)
const COQ := Color("F2E3CB"); const PLUME := Color("120D10"); const CRETE := Color("B5121B"); const PAILLE := Color("E9B44C")
var titre_f: Font = preload("res://polices/Caprasimo-Regular.ttf")
var texte_f: Font = preload("res://polices/texte.tres")
var page := ""
var _b: Control
var _de := ""

func _ready() -> void: layer = 30; process_mode = Node.PROCESS_MODE_ALWAYS
func ferme() -> void: page = ""; if _b: _b.queue_free(); _b = null
func _marge() -> float: return 34.0 if OS.get_name() != "Android" else maxf(40.0, 12.0 + DisplayServer.get_display_safe_area().position.x * get_viewport().get_visible_rect().size.x / maxf(1.0, DisplayServer.window_get_size().x))
func _ouvre(p: String, voile: float, gauche := true) -> Control:
	ferme(); page = p; _b = Control.new(); _b.set_anchors_preset(Control.PRESET_FULL_RECT); _b.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(_b)
	var g := TextureRect.new(); g.set_anchors_preset(Control.PRESET_FULL_RECT); g.mouse_filter = Control.MOUSE_FILTER_IGNORE; var t := GradientTexture2D.new(); t.gradient = Gradient.new(); t.gradient.colors = [Color(PLUME, voile), Color(PLUME, 0.0 if gauche else voile)]; t.gradient.offsets = [.10, .75]; t.width = 512; g.texture = t; g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _b.add_child(g)
	_b.modulate.a = 0; _b.create_tween().tween_property(_b, "modulate:a", 1.0, .3); return _b
func _texte(p: Node, s: String, f: Font, t: int, c := COQ) -> Label: var l := Label.new(); l.text = s; l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", t); l.add_theme_color_override("font_color", c); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(l); return l
func _style(c: Color, bas: Color, dy: float) -> StyleBoxFlat: var b := StyleBoxFlat.new(); b.bg_color = c; b.set_corner_radius_all(31); b.border_color = bas; b.border_width_bottom = int(dy); b.content_margin_left = 34; b.content_margin_right = 34; b.content_margin_top = 11 + (5 - dy); b.content_margin_bottom = 11 + dy; b.anti_aliasing = true; return b
func _bouton(p: Node, s: String, f: Callable, fort := false, l := 330.0) -> Button:
	var b := Button.new(); b.text = s; b.custom_minimum_size = Vector2(l, 62); b.focus_mode = Control.FOCUS_NONE; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.add_theme_font_override("font", titre_f); b.add_theme_font_size_override("font_size", 27)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, COQ)
	b.add_theme_color_override("font_disabled_color", Color(COQ, .35)); var c := CRETE if fort else Color(Color("2c2126"), .92); var d := Color("6b080f") if fort else Color("120D10")
	b.add_theme_stylebox_override("normal", _style(c, d, 5)); b.add_theme_stylebox_override("hover", _style(c, d, 5)); b.add_theme_stylebox_override("pressed", _style(c.darkened(.12), d, 0)); b.add_theme_stylebox_override("disabled", _style(Color(c, .4), Color(d, .4), 5))
	b.pressed.connect(func(): Son.joue("ui_touche", null, -4.0); f.call()); p.add_child(b); return b
func _colonne(p: Control, x: float, y: float, sep := 14) -> VBoxContainer: var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep); v.position = Vector2(x, y); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(v); return v

func titre() -> void:
	var b := _ouvre("titre", .86); var s := get_viewport().get_visible_rect().size; var x := _marge() + 36; var t := _texte(b, "Avant l’œuf", titre_f, 104); t.position = Vector2(x - 4, s.y * .12); var d := _texte(b, "Tu nais poule. L’univers finit dans ton ventre.", texte_f, 25, Color(COQ, .82)); d.position = Vector2(x, s.y * .12 + 122)
	var v := _colonne(b, x, s.y * .12 + 190)
	if Etat.existe(): _bouton(v, "Continuer", func(): choix.emit("continue"), true); _bouton(v, "Nouvelle vie", func(): _sur())
	else: _bouton(v, "Naître", func(): choix.emit("nouvelle"), true)
	if int(Etat.lu().get("atteint", 0)) >= 4: _bouton(v, "Chapitres", func(): chapitres())
	_bouton(v, "Réglages", func(): reglages("titre")); _bouton(v, "Crédits", func(): credits())
## Rejouer un chapitre déjà atteint.
const CHAPITRES := [["L’œuf", 0], ["La basse-cour", 4], ["La graine noire", 10], ["Le renard", 13], ["Les grands champs", 16], ["Le fermier", 17], ["L’envol", 20], ["La ville", 22], ["La Terre", 26], ["La fin de tout", 28]]
func chapitres() -> void:
	var b := _ouvre("chapitres", .94, false); var s := get_viewport().get_visible_rect().size; var t := _texte(b, "Chapitres", titre_f, 50); t.position = Vector2(s.x * .5 - 420, 30); var at := int(Etat.lu().get("atteint", 0)); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 24); g.add_theme_constant_override("v_separation", 14); g.position = Vector2(s.x * .5 - 420, 118); b.add_child(g)
	for i in CHAPITRES.size():
		var c: Array = CHAPITRES[i]; var ouvert: bool = at >= c[1]; var bt := _bouton(g, "%d.  %s" % [i + 1, c[0]] if ouvert else "%d.  . . ." % (i + 1), func(): choix.emit("chapitre:%d" % c[1]), false, 408); bt.disabled = not ouvert; bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var f := _bouton(b, "Retour", retour, true, 220); f.position = Vector2(s.x * .5 - 110, s.y - 92)
func _sur() -> void:
	var b := _ouvre("sur", .92, false); var s := get_viewport().get_visible_rect().size; var v := _colonne(b, s.x * .5 - 280, s.y * .28, 20); var l := _texte(v, "Recommencer depuis l’œuf ?", titre_f, 40); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.custom_minimum_size.x = 560; var m := _texte(v, "La vie en cours sera effacée.", texte_f, 25, Color(COQ, .8)); m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", 20); v.add_child(h); _bouton(h, "Garder", func(): titre(), false, 230); _bouton(h, "Renaître", func(): choix.emit("nouvelle"), true, 230)
func pause() -> void:
	var b := _ouvre("pause", .90, false); var s := get_viewport().get_visible_rect().size; Son.joue("ui_ouvre", null, -8.0); var v := _colonne(b, s.x * .5 - 165, s.y * .16); var l := _texte(v, "Pause", titre_f, 58); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.custom_minimum_size.x = 330
	_bouton(v, "Reprendre", func(): choix.emit("reprend"), true); _bouton(v, "Réglages", func(): reglages("pause")); _bouton(v, "Reprendre l’étape", func(): choix.emit("etape")); _bouton(v, "Écran titre", func(): choix.emit("titre"))
	var p: Dictionary = Etat.partie; var n := _texte(b, "Jour %d     Œufs pondus : %d     Renards dévorés : %d     Graines noires : %d" % [p.jour, p.oeufs, p.devores, p.graines], texte_f, 21, Color(COQ, .7)); n.position = Vector2(0, s.y - 62); n.size.x = s.x; n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
func reglages(de: String) -> void:
	_de = de; var b := _ouvre("reglages", .94, false); var s := get_viewport().get_visible_rect().size; var x := s.x * .5 - 330; var t := _texte(b, "Réglages", titre_f, 50); t.position = Vector2(x, 34); var v := _colonne(b, x, 118, 6)
	for r in [["musique", "Musique", 0.0, 1.0], ["sons", "Sons", 0.0, 1.0], ["lumiere", "Luminosité", .7, 1.6], ["sensibilite", "Vitesse de la caméra", .4, 2.0]]:
		var h := HBoxContainer.new(); h.custom_minimum_size = Vector2(660, 58); v.add_child(h); var l := _texte(h, r[1], texte_f, 25); l.custom_minimum_size.x = 290; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var g := HSlider.new(); g.min_value = r[2]; g.max_value = r[3]; g.step = .05; g.value = Etat.reglages[r[0]]; g.custom_minimum_size = Vector2(360, 52); g.size_flags_vertical = Control.SIZE_SHRINK_CENTER; _curseur(g); h.add_child(g); g.value_changed.connect(func(k: float): Etat.reglages[r[0]] = k; Etat.change.emit())
	var q := HBoxContainer.new(); q.custom_minimum_size = Vector2(660, 74); q.add_theme_constant_override("separation", 0); v.add_child(q); var a := _texte(q, "Graphismes", texte_f, 25); a.custom_minimum_size.x = 290; a.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var noms := ["Automatique", "Bas", "Moyen", "Haut", "Maximum"]; var bq := _bouton(q, noms[int(Etat.reglages["qualite"]) + 1], func(): pass, false, 360); bq.pressed.connect(func(): Etat.reglages["qualite"] = posmod(int(Etat.reglages["qualite"]) + 2, 5) - 1; bq.text = noms[int(Etat.reglages["qualite"]) + 1]; Etat.change.emit())
	var z := HBoxContainer.new(); z.custom_minimum_size = Vector2(660, 74); z.add_theme_constant_override("separation", 0); v.add_child(z)
	for r in [["vibre", "Vibrations", 150], ["compteur", "Images par seconde", 222]]:
		if r[0] == "compteur": var vide := Control.new(); vide.custom_minimum_size.x = 42; z.add_child(vide)
		var c := _texte(z, r[1], texte_f, 25); c.custom_minimum_size.x = r[2]; c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var cle: String = r[0]; var bv := _bouton(z, "Oui" if Etat.reglages[cle] else "Non", func(): pass, false, 110)
		bv.pressed.connect(func(): Etat.reglages[cle] = not Etat.reglages[cle]; bv.text = "Oui" if Etat.reglages[cle] else "Non")
	var f := _bouton(b, "Retour", retour, true, 220); f.position = Vector2(s.x * .5 - 110, s.y - 92)
func _curseur(g: HSlider) -> void:
	var f := StyleBoxFlat.new(); f.bg_color = Color(COQ, .18); f.set_corner_radius_all(6); f.content_margin_top = 6; f.content_margin_bottom = 6; var p := f.duplicate(); p.bg_color = PAILLE; g.add_theme_stylebox_override("slider", f); g.add_theme_stylebox_override("grabber_area", p); g.add_theme_stylebox_override("grabber_area_highlight", p)
	var i := Image.create(40, 40, false, Image.FORMAT_RGBA8)
	for k in 1600: var x := k % 40; var y := k / 40; i.set_pixel(x, y, Color(COQ, clampf(18.5 - Vector2(x - 19.5, y - 19.5).length(), 0, 1)))
	var t := ImageTexture.create_from_image(i); g.add_theme_icon_override("grabber", t); g.add_theme_icon_override("grabber_highlight", t)
func credits() -> void:
	_de = "titre"; var b := _ouvre("credits", .95, false); var s := get_viewport().get_visible_rect().size; var t := _texte(b, "Crédits", titre_f, 50); t.position = Vector2(s.x * .5 - 420, 34); var d := ScrollContainer.new(); d.position = Vector2(s.x * .5 - 420, 112); d.size = Vector2(840, s.y - 226); b.add_child(d); var l := _texte(d, FileAccess.get_file_as_string("res://credits.txt"), texte_f, 21, Color(COQ, .88)); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 810
	var f := _bouton(b, "Retour", retour, true, 220); f.position = Vector2(s.x * .5 - 110, s.y - 92)
func retour() -> void:
	Son.joue("ui_retour", null, -6.0)
	match page:
		"reglages":
			Etat.sauve_reglages()
			if _de == "pause": pause()
			else: titre()
		"credits", "sur", "chapitres": titre()
		"pause": choix.emit("reprend")
		"titre": get_tree().quit()
