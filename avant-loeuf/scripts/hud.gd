extends CanvasLayer
## Interface de jeu : manche à gauche, caméra au glissé à droite, boutons ronds, sous-titres, objectif.
signal action
signal pause
const COQ := Color("F2E3CB"); const PLUME := Color("120D10"); const CRETE := Color("B5121B"); const PAILLE := Color("E9B44C")
var jeu: Node3D
var titre: Font = preload("res://polices/Caprasimo-Regular.ttf")
var texte: Font = preload("res://polices/texte.tres")
var gras := FontVariation.new()
var pad: Control
var _doigts := {}                     # index -> [genre, origine, position]
var _boutons := {}                    # nom -> {icone, texte, r, pos, vis, tenu, force}
var _dit: Label; var _nom: Label; var _boite: Control; var _obj: Label; var _objc: Control
var _voile: ColorRect; var _carton: Control; var _ct: Label; var _cs: Label
var _dit_t := 0.0; var _obj_a := 0.0; var actif := false
var avance := 0.0                     # anneau de progression autour du bouton d’action
var _ic := {}
var but = null                        # Vector3 : repère à l’écran
var faim := .8; var forme := 1.0; var jauges := true
var _anneau := 0.0
var _bandes := 0.0; var bandes := false

func _ready() -> void:
	layer = 10; gras.base_font = load("res://polices/Figtree.ttf"); gras.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 740}
	for n in ["machoire", "bec", "gratte", "aile", "cri", "nid", "dodo", "poussiere", "graine", "pause", "but"]: _ic[n] = load("res://ui/%s.svg" % n)
	pad = Control.new(); pad.set_anchors_preset(Control.PRESET_FULL_RECT); pad.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(pad); pad.draw.connect(_dessine)
	_objc = _panneau(); pad.add_child(_objc); _obj = _label(texte, 25, COQ); _objc.add_child(_obj); _obj.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_boite = Control.new(); pad.add_child(_boite); _nom = _label(titre, 24, PAILLE); _dit = _label(texte, 29, COQ); _boite.add_child(_nom); _boite.add_child(_dit)
	_voile = ColorRect.new(); _voile.color = Color(0, 0, 0, 0); _voile.set_anchors_preset(Control.PRESET_FULL_RECT); _voile.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_voile)
	_carton = Control.new(); _carton.set_anchors_preset(Control.PRESET_FULL_RECT); _carton.mouse_filter = Control.MOUSE_FILTER_IGNORE; _carton.modulate.a = 0; add_child(_carton)
	_ct = _label(titre, 78, COQ); _cs = _label(texte, 28, COQ); _carton.add_child(_ct); _carton.add_child(_cs)
	_boutons = {"action": {"icone": "bec", "texte": "Picorer", "r": 62.0, "vis": true, "a": 1.0}, "gratte": {"icone": "gratte", "texte": "Gratter", "r": 44.0, "vis": true, "a": 1.0}, "saut": {"icone": "aile", "texte": "Battre", "r": 47.0, "vis": true, "a": 1.0}, "cri": {"icone": "cri", "texte": "", "r": 42.0, "vis": true, "a": 1.0}, "pause": {"icone": "pause", "texte": "", "r": 30.0, "vis": true, "a": 1.0}}
	get_viewport().size_changed.connect(_range); _range()

func _label(f: Font, t: int, c: Color) -> Label:
	var l := Label.new(); l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", t); l.add_theme_color_override("font_color", c); l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .75)); l.add_theme_constant_override("shadow_offset_x", 0); l.add_theme_constant_override("shadow_offset_y", 2); l.add_theme_constant_override("shadow_outline_size", 7); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l
func _panneau() -> Control: var c := Control.new(); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c

func marge() -> Vector2:
	var s := get_viewport().get_visible_rect().size; var e := DisplayServer.get_display_safe_area(); var w := Vector2(DisplayServer.window_get_size())
	if w.x < 1 or OS.get_name() != "Android": return Vector2(34, 24)
	return Vector2(maxf(34.0, maxf(e.position.x, w.x - e.end.x) * s.x / w.x + 12.0), 24.0)

func _range() -> void:
	var s := get_viewport().get_visible_rect().size; var m := marge()
	_boutons.action.pos = Vector2(s.x - m.x - 78, s.y - m.y - 96); _boutons.gratte.pos = Vector2(s.x - m.x - 208, s.y - m.y - 62); _boutons.saut.pos = Vector2(s.x - m.x - 176, s.y - m.y - 182); _boutons.cri.pos = Vector2(s.x - m.x - 54, s.y - m.y - 238); _boutons.pause.pos = Vector2(s.x - m.x - 26, m.y + 28)
	_objc.position = Vector2(m.x + 10, m.y + 4); _obj.position = Vector2(34, 0); _obj.size = Vector2(minf(s.x * .5, 640), 40); _obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_boite.position = Vector2(s.x * .5 - 330, s.y - 176); _nom.size = Vector2(660, 30); _dit.position = Vector2(0, 32); _dit.size = Vector2(660, 90); _dit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ct.position = Vector2(0, s.y * .5 - 78); _ct.size = Vector2(s.x, 90); _cs.position = Vector2(s.x * .5 - 440, s.y * .5 + 22); _cs.size = Vector2(880, 80); _cs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

# --- Textes
func objectif(t: String) -> void:
	if t == _obj.text: return
	if t != "" : Son.joue("objectif", null, -10.0)
	_obj_a = 0.0; _obj.text = t
func dit(n: String, t: String, d := 0.0) -> void:
	_nom.text = n; _dit.text = t; _dit_t = d if d > 0 else 1.6 + t.length() * .058; _dit.visible_ratio = 0.0
	create_tween().tween_property(_dit, "visible_ratio", 1.0, minf(1.4, t.length() * .022))
func duree(t: String) -> float: return 1.6 + t.length() * .058
func tais() -> void: _dit_t = 0.0
func voile(a: float, t: float, c := Color.BLACK) -> void:
	var b := Color(c, a); if t <= 0: _voile.color = b; return
	_voile.color = Color(c, _voile.color.a); var w := create_tween(); w.tween_property(_voile, "color", b, t); await w.finished
func carton(a: String, b := "", t := 3.2) -> void:
	_ct.text = a; _cs.text = b; Son.joue("chapitre", null, -4.0)
	var w := create_tween(); w.tween_property(_carton, "modulate:a", 1.0, .9); w.tween_interval(t); w.tween_property(_carton, "modulate:a", 0.0, .9); await w.finished
func bouton(n: String, icone: String, t: String, vis := true) -> void:
	var b: Dictionary = _boutons[n]; b.icone = icone; b.texte = t; b.vis = vis
func pulse(n: String) -> void: _boutons[n].pulse = 1.0

# --- Doigts
func _input(e: InputEvent) -> void:
	if not actif or get_tree().paused: return
	if e is InputEventScreenTouch:
		var s := get_viewport().get_visible_rect().size
		if e.pressed:
			for n in _boutons:
				var b: Dictionary = _boutons[n]
				if b.vis and e.position.distance_to(b.pos) < zone(b) and not (bandes and n != "pause"):
					_doigts[e.index] = [n, e.position, e.position]; b.tenu = true; _presse(n); get_viewport().set_input_as_handled(); return
			_doigts[e.index] = ["manche" if e.position.x < s.x * .45 else "camera", e.position, e.position]
		else: _leve(e.index)
	elif e is InputEventScreenDrag and _doigts.has(e.index):
		var d: Array = _doigts[e.index]; d[2] = e.position
		if d[0] == "camera" and not bandes: jeu.vue.tourne(e.relative)
		elif d[0] == "manche":
			var v: Vector2 = d[2] - d[1]; if v.length() > 86.0: d[1] = d[2] - v.normalized() * 86.0
	_manche()
func zone(b: Dictionary) -> float: return maxf(b.r + 12.0, 48.0)      # 48 dp au moins sous le doigt
func _leve(i: int) -> void:
	if not _doigts.has(i): return
	var n: String = _doigts[i][0]; _doigts.erase(i)
	if _boutons.has(n): _boutons[n].tenu = false; _relache(n)
func relache_tout() -> void:
	for i in _doigts.keys(): _leve(i)
	_manche()
func _manche() -> void:
	var v := Vector2.ZERO
	for i in _doigts: if _doigts[i][0] == "manche": v = (_doigts[i][2] - _doigts[i][1]) / 74.0
	if v.length() < .12: v = Vector2.ZERO
	if jeu.joueuse and not jeu.robot: jeu.joueuse.commande = Vector2(v.x, -v.y).limit_length(1.0)
func _presse(n: String) -> void:
	if Etat.reglages["vibre"]: Input.vibrate_handheld(14)
	match n:
		"pause": Son.joue("ui_touche", null, -8.0); pause.emit()
		"saut": jeu.joueuse.saut = true
		_: jeu.presse(n)
func _relache(n: String) -> void:
	if n == "saut": jeu.joueuse.saut = false
	elif n != "pause": jeu.relache(n)

func _process(dt: float) -> void:
	_dit_t -= dt; _boite.modulate.a = move_toward(_boite.modulate.a, 1.0 if _dit_t > 0 else 0.0, dt * 4.0); _obj_a = move_toward(_obj_a, 1.0 if _obj.text != "" and not bandes else 0.0, dt * 2.0); _objc.modulate.a = _obj_a
	_bandes = move_toward(_bandes, 1.0 if bandes else 0.0, dt * 2.5)
	for n in _boutons: var b: Dictionary = _boutons[n]; b.a = move_toward(b.a, 1.0 if b.vis and actif and (not bandes or n == "pause") else 0.0, dt * 5.0); b.pulse = maxf(0.0, b.get("pulse", 0.0) - dt * 1.5)
	pad.queue_redraw()

func _dessine() -> void:
	var s := pad.size
	if _bandes > 0.0: var h := s.y * .085 * smoothstep(0, 1, _bandes); pad.draw_rect(Rect2(0, 0, s.x, h), Color.BLACK); pad.draw_rect(Rect2(0, s.y - h, s.x, h), Color.BLACK)
	if _obj_a > 0.0: pad.draw_circle(_objc.position + Vector2(12, 17), 7.0, Color(PAILLE, _obj_a), true, -1, true); pad.draw_arc(_objc.position + Vector2(12, 17), 11.5, 0, TAU, 24, Color(PAILLE, _obj_a * .5), 2.0, true)
	if not actif: return
	if Etat.reglages["compteur"]: var ti := "%d images/s   %s" % [roundi(jeu.ips), ["Bas", "Moyen", "Haut", "Maximum"][jeu.qualite]]; var li := gras.get_string_size(ti, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x; pad.draw_string_outline(gras, Vector2((s.x - li) * .5, 34), ti, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0, 0, 0, .7)); pad.draw_string(gras, Vector2((s.x - li) * .5, 34), ti, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COQ)
	var vis := 1.0 - _bandes
	# Manche
	var base := Vector2(marge().x + 116, s.y - marge().y - 118); var bout := base; var fort := .32
	for i in _doigts: if _doigts[i][0] == "manche": base = _doigts[i][1]; bout = _doigts[i][2]; fort = .75
	if vis > 0.0:
		pad.draw_circle(base, 78.0, Color(PLUME, .28 * vis * (fort + .4)), true, -1, true); pad.draw_arc(base, 78.0, 0, TAU, 56, Color(COQ, .55 * fort * vis), 2.5, true); pad.draw_circle(base + (bout - base).limit_length(74.0), 32.0, Color(COQ, .85 * fort * vis), true, -1, true)
	for n in _boutons:
		var b: Dictionary = _boutons[n]; var a: float = b.a; if a <= 0.0: continue
		var p: Vector2 = b.pos; var r: float = b.r * (.93 if b.get("tenu", false) else 1.0) * (1.0 + .12 * b.pulse); var rouge: bool = b.icone in ["machoire", "graine"]; var dy := 0.0 if b.get("tenu", false) else -4.0
		if n != "pause": pad.draw_circle(p + Vector2(0, 4), r, Color(Color("5c060c") if rouge else Color(0, 0, 0), .55 * a), true, -1, true)
		pad.draw_circle(p + Vector2(0, dy), r, Color(CRETE if rouge else PLUME, (.96 if rouge else .55) * a), true, -1, true)
		if not rouge: pad.draw_arc(p + Vector2(0, dy), r, 0, TAU, 56, Color(COQ, .45 * a), 2.0, true)
		if n == "action" and avance > 0.0: pad.draw_arc(p + Vector2(0, dy), r + 9, -PI / 2, -PI / 2 + TAU * clampf(avance, 0, 1), 64, Color(PAILLE, a), 7.0, true)
		if b.pulse > 0.0: pad.draw_arc(p, r + 34 * (1.0 - b.pulse), 0, TAU, 56, Color(PAILLE, b.pulse * a), 4.0, true)
		var t := r * 1.16; pad.draw_texture_rect(_ic[b.icone], Rect2(p + Vector2(-t * .5, -t * .5 + dy), Vector2(t, t)), false, Color(1, 1, 1, a))
		if b.texte != "":
			var w := gras.get_string_size(b.texte, HORIZONTAL_ALIGNMENT_CENTER, -1, 19).x; var q := p + Vector2(-w * .5, r + 21); pad.draw_string_outline(gras, q, b.texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 6, Color(0, 0, 0, .6 * a)); pad.draw_string(gras, q, b.texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(COQ, a))
	# Jauges : deux arcs autour d’un oeuf, en haut à droite.
	if jauges and vis > 0.0:
		var c := Vector2(s.x - marge().x - 108, marge().y + 28)
		for k in 2:
			var v: float = [faim, forme][k]; var col: Color = [PAILLE, Color("9DB36A")][k]; if v < .25: col = CRETE.lightened(.2 + .2 * sin(Time.get_ticks_msec() * .008))
			var o := c - Vector2(k * 66, 0); pad.draw_circle(o, 28.5, Color(PLUME, .62 * vis), true, -1, true); pad.draw_arc(o, 24, 0, TAU, 40, Color(PLUME, .5 * vis), 7.0, true); pad.draw_arc(o, 24, -PI / 2, -PI / 2 + TAU * v, 40, Color(col, vis), 6.0, true); pad.draw_texture_rect(_ic[["bec", "dodo"][k]], Rect2(o - Vector2(13, 13), Vector2(26, 26)), false, Color(1, 1, 1, .9 * vis))
	# Repère du but
	if but != null and vis > 0.0 and not bandes:
		var cam := get_viewport().get_camera_3d(); if cam == null: return
		var g: Vector3 = but + Vector3.UP * .45; var d := cam.global_position.distance_to(g); var p := cam.unproject_position(g); var dehors := cam.is_position_behind(g); if dehors: p = s - p
		var bord := Rect2(Vector2(90, 90), s - Vector2(180, 260)); if dehors or not bord.has_point(p): var o := p - s * .5; o = o.normalized() * 2000.0 if dehors and o.length() > .1 else o; var kx := (bord.size.x * .5) / maxf(absf(o.x), 1); var ky := (bord.size.y * .5) / maxf(absf(o.y), 1); p = s * .5 + o * minf(1.0, minf(kx, ky))
		var a := vis * (.95 if d > 1.2 * jeu.joueuse.ech + .4 else .35); var by := 5.0 * sin(Time.get_ticks_msec() * .004); pad.draw_texture_rect(_ic.but, Rect2(p + Vector2(-19, -38 + by), Vector2(38, 38)), false, Color(PAILLE, a))
		if d > 6.0: var t := "%d m" % roundi(d); var w := gras.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x; pad.draw_string_outline(gras, p + Vector2(-w * .5, 22), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0, .6 * a)); pad.draw_string(gras, p + Vector2(-w * .5, 22), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(COQ, a))
