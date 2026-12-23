class_name Hud extends CanvasLayer
## Interface tactile dessinée à la main : manche, pouvoirs, jauges, carte, viseur, menus.
const CU := Color(1.0, 0.56, 0.24)
const IV := Color(0.95, 0.93, 0.89)
const B := {"eclats": [-118, -122, 60, "ÉCLATS"], "emprise": [-254, -94, 51, "EMPRISE"], "vol": [-370, -74, 42, "ENVOL"], "bouclier": [-236, -216, 46, "BOUCLIER"], "lancer": [-108, -262, 47, "LANCER"], "fil": [-448, -318, 36, "TRACER"], "dash": [-158, -374, 40, "ÉLAN"], "onde": [-350, -178, 42, "ONDE"],
	"pieux": [-474, -44, 36, "PIEUX"], "broyer": [-458, -132, 36, "DÉMONTER"], "tempete": [-446, -228, 36, "LÉVITER"], "arrache": [-346, -290, 36, "ARRACHER"], "meteore": [-228, -326, 36, "MÉTÉORE"], "monte": [-54, -432, 31, ""], "descend": [-54, -358, 31, ""]}
var r: Control
var d: Control
var au_titre := false
var passer := false
var cinzel: Font
var inter: Font
var gras: Font
var visible_jeu := false
var _doigts := {}          # index → rôle
var _manche := Vector2.ZERO
var _origine := Vector2.ZERO
var _tenu := {}
var _trait := PackedVector2Array()   # tracé du doigt
var _td := -1
var _tfil := 0
var _sur := ""
var _t := 0.0
var _obj := ""
var _objt := 0.0
var _boss := []
var _bosspv := {}
var _band := ["", "", 0.0]
var _court := ["", 0.0]
var _st := ["", "", 0.0]
var _nomh := ["", "", Color.WHITE, 0.0]
var _aide := ["", 0.0]
var _degats := []
var _bandes := 0.0
var _bv := false
var _fondu := 0.0
var _fb := 0.0
var _fv := 1.0
var _rouge := 0.0
var _flash := 0.0
var _cligne := 0.0
var _carte: Texture2D
var _menu: Control
var _ecran := ""
var _pv := 1.0
var _fx := 1.0
var _marge := 0.0
var _vig: ColorRect
var _niv := [0, 0.0, []]
var _alpha := 0.0
var _xp := 0.0

func _ready() -> void:
	layer = 5; process_mode = PROCESS_MODE_ALWAYS; cinzel = load("res://fonts/Cinzel.ttf"); inter = load("res://fonts/Inter.ttf"); var fv := FontVariation.new(); fv.base_font = inter; fv.variation_opentype = {"wght": 700}; gras = fv; _carte = load("res://tex/carte.png")
	r = Control.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(r)
	_vig = ColorRect.new(); _vig.set_anchors_preset(Control.PRESET_FULL_RECT); _vig.mouse_filter = Control.MOUSE_FILTER_IGNORE; var vm := ShaderMaterial.new(); vm.shader = load("res://shaders/vignette.gdshader"); _vig.material = vm; r.add_child(_vig)
	d = Control.new(); d.set_anchors_preset(Control.PRESET_FULL_RECT); d.mouse_filter = Control.MOUSE_FILTER_IGNORE; d.draw.connect(_dessiner); r.add_child(d); _menu = Control.new(); _menu.set_anchors_preset(Control.PRESET_FULL_RECT); _menu.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.add_child(_menu); r.theme = _theme()
	Son.replique.connect(func(q, t, du, _id): _st = [q, t, du + 0.35]); Son.silence.connect(func(): _st[2] = minf(_st[2], 0.35)); var sa := DisplayServer.get_display_safe_area(); var ws := DisplayServer.window_get_size(); if ws.x > 0 and OS.has_feature("mobile"): _marge = clampf(maxf(sa.position.x, ws.x - sa.end.x) * 720.0 / maxf(1, ws.y), 0, 60)
func taille() -> Vector2: return d.size
func _pos(n: String) -> Vector2: return Vector2(taille().x - _marge + B[n][0], taille().y + B[n][1])

# ---------- Appels du jeu ----------
var discret := false            # plan de caméra en jeu : les commandes restent actives, l'écran se vide
func afficher(b: bool) -> void: visible_jeu = b; discret = false; if not b: _relacher()
func bandes(b: bool) -> void: _bv = b; passer = false
func fondu(a: float, du: float) -> void: _fb = a; _fv = 1.0 / maxf(du, 0.01)
func objectif(t: String) -> void: if t != _obj: _obj = t; _objt = 0.0
func boss(l: Array) -> void: _boss = l.duplicate(); _bosspv.clear()
func bandeau(t: String, s: String) -> void: _band = [t, s, 4.6]
func bandeau_court(t: String) -> void: _court = [t, 2.0]
func astuce(t: String) -> void: _aide = [t, 11.0]
func aide(k: String) -> void: _aide = [{"bouge": "Pouce gauche pour marcher, pouce droit pour regarder.", "lance": "EMPRISE pour prendre, encore pour en prendre d'autres. LANCER : un appui, un objet ; maintiens et tout part.", "vol": "En vol, tu vas où tu regardes. ENVOL pour te poser.", "fil": "TRACER : le temps ralentit. Dessine le chemin au doigt, le métal le suit et transperce tout."}[k], 9.0]
func surligner(n: String) -> void: _sur = n
func douleur(x: float) -> void: _rouge = minf(1, _rouge + 0.15 + x * 0.018)
func flash(a: float) -> void: _flash = a
func touche(p: Vector3, x: float) -> void: if x >= 4: _degats.append([p + Vector3(randf_range(-0.5, 0.5), 0.8, 0), str(int(x)), 0.0, IV if x < 120 else CU]); if _degats.size() > 14: _degats.pop_front()
func point(t: String, p: Vector3) -> void: _degats.append([p + Vector3.UP, t, 0.0, CU])
func niveau(n: int) -> void: _niv = [n, 5.0, Etat.POUVOIRS.keys().filter(func(k): return Etat.POUVOIRS[k] == n).map(func(k): return B[k][3])]
func nom_heros(a: String, b: String, c: Color) -> void: _nomh = [a, b, c, 4.2]
func carte_maj() -> void: pass

# ---------- Entrées ----------
func _role(p: Vector2) -> String:
	var best := ""; var dm := 1e9
	for n in B: if _montre(n): var x = p.distance_to(_pos(n)) - B[n][2]; if x < 13 and x < dm: dm = x; best = n
	if best != "": return best
	if p.distance_to(Vector2(taille().x - _marge - 44, 42)) < 42: return "pause"
	if p.distance_to(Vector2(_marge + 92, 92)) < 80: return "carte"
	return "manche" if p.x < taille().x * 0.42 else "cam"
func _montre(n: String) -> bool:
	if n in ["monte", "descend"]: return Jeu.moi.joueur.vol
	if n == "lancer": return not Jeu.moi.joueur.tenus.is_empty()
	if n in ["fil", "pieux", "broyer", "tempete", "arrache", "meteore"]: return Etat.a(n)
	if n == "onde": return Etat.a("onde")
	return true
func _input(e: InputEvent) -> void:
	if e is InputEventKey: _clavier(e); return
	if not (e is InputEventScreenTouch or e is InputEventScreenDrag): return
	if _bandes > 0.5 and _bv:
		if e is InputEventScreenTouch and e.pressed and e.position.x > taille().x - 260 and e.position.y > taille().y - 110: passer = true; Son.joue("clic")
		return
	if not visible_jeu or _ecran != "": return
	var j := Jeu.moi.joueur
	if j.trace: # le doigt dessine
		if e is InputEventScreenTouch:
			if e.pressed: _trait = PackedVector2Array([e.position]); _td = e.index
			elif e.index == _td and _trait.size() > 1: _doigts.erase(e.index); _td = -1; j.fil_fin(_trait); _trait = PackedVector2Array(); _tenu["fil"] = false; return
			if not e.pressed: _doigts.erase(e.index); if not "manche" in _doigts.values(): j.dep = Vector2.ZERO; _manche = Vector2.ZERO
		elif e.index == _td or _td == -1:
			_td = e.index; if _trait.is_empty() or _trait[-1].distance_to(e.position) > 9: _trait.append(e.position)
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			var ro := _role(e.position)
			if ro == "manche" and "manche" in _doigts.values(): ro = "cam"
			_doigts[e.index] = ro; if ro == "manche": _origine = e.position; _manche = Vector2.ZERO
			else: if ro != "cam": appuyer(ro, true)
		elif _doigts.has(e.index):
			var ro: String = _doigts[e.index]; _doigts.erase(e.index)
			if ro == "manche": _manche = Vector2.ZERO; j.dep = Vector2.ZERO
			elif ro != "cam": appuyer(ro, false)
	else:
		var ro: String = _doigts.get(e.index, "")
		if ro == "manche":
			_manche = (e.position - _origine).limit_length(72); var v := _manche / 72.0; j.dep = Vector2(v.x, -v.y) if v.length() > 0.12 else Vector2.ZERO; if (e.position - _origine).length() > 105: _origine += (e.position - _origine).normalized() * ((e.position - _origine).length() - 105)
		elif ro in ["cam", "eclats", "bouclier"]: var k: float = 0.0042 * Etat.opt["sensib"]; j.lacet -= e.relative.x * k; j.tangage -= e.relative.y * k * 0.85
func appuyer(n: String, b: bool) -> void:
	var j := Jeu.moi.joueur; _tenu[n] = b; if b and n not in ["pause", "carte"]: Etat.vibrer(8)
	match n:
		"eclats": j.tient_eclats = b
		"emprise": j.tient_emprise = b
		"lancer": j.tient_lancer = b
		"bouclier": j.veut_bouclier = b
		"monte": j.monte = 1.0 if b else 0.0
		"descend": j.monte = -1.0 if b else 0.0
	if not b: return
	if n == _sur and n != "eclats": _sur = ""
	match n:
		"emprise": j.emprise()
		"vol": j.sauter()
		"dash": j.dash()
		"fil": if j.fil_debut(): _trait = PackedVector2Array(); _td = -1; _tfil = Time.get_ticks_msec()
		"onde": j.onde()
		"broyer": j.broyer()
		"pieux": j.pieux()
		"tempete": j.lancer_tempete()
		"arrache": j.arrachement()
		"meteore": j.meteore()
		"pause": pause(true)
		"carte": grande_carte()
func _relacher() -> void:
	_doigts.clear(); _tenu.clear(); _manche = Vector2.ZERO; var j := Jeu.moi.joueur if Jeu.moi else null
	if j: j.dep = Vector2.ZERO; j.tient_eclats = false; j.veut_bouclier = false; j.tient_emprise = false; j.tient_lancer = false; j.monte = 0; if j.trace: j.fil_fin(PackedVector2Array())
func _clavier(e: InputEventKey) -> void:
	if e.echo or not visible_jeu or _ecran != "": return
	var c := {KEY_F: "emprise", KEY_SPACE: "vol", KEY_SHIFT: "dash", KEY_E: "onde", KEY_R: "bouclier", KEY_C: "eclats", KEY_1: "broyer", KEY_2: "tempete", KEY_3: "arrache", KEY_4: "meteore", KEY_5: "pieux", KEY_Q: "lancer", KEY_T: "fil", KEY_ESCAPE: "pause"}
	if c.has(e.keycode): appuyer(c[e.keycode], e.pressed)
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)); var y := int(Input.is_physical_key_pressed(KEY_W)) - int(Input.is_physical_key_pressed(KEY_S)); Jeu.moi.joueur.dep = Vector2(x, y).limit_length(1)
func retour() -> void:
	if _ecran in ["reglages", "credits", "ameliorer"]: Son.joue("clic"); (titre() if au_titre else pause(true)); return
	if _ecran == "carte" or _ecran == "pause": pause(false); return
	if au_titre: get_tree().quit(); return
	if _bv: passer = true
	elif visible_jeu: pause(true)

# ---------- Dessin ----------
func _process(dt: float) -> void:
	_t += dt; var u := dt; _fondu = move_toward(_fondu, _fb, dt * _fv); _bandes = move_toward(_bandes, 1.0 if _bv else 0.0, dt * 2.6); _rouge = maxf(0, _rouge - dt * 1.3); _flash = maxf(0, _flash - dt * 1.1); _alpha = move_toward(_alpha, 1.0 if visible_jeu and not discret and _ecran == "" else 0.0, dt * 4)
	if get_tree().paused: u = 0
	for a in [_band]: a[2] = maxf(0, a[2] - u)
	_court[1] = maxf(0, _court[1] - u); _st[2] = maxf(0, _st[2] - u); _nomh[3] = maxf(0, _nomh[3] - u); _aide[1] = maxf(0, _aide[1] - u); _niv[1] = maxf(0, _niv[1] - u); _objt += u
	for q in _degats: q[2] += u
	_degats = _degats.filter(func(q): return q[2] < 0.95)
	var j := Jeu.moi.joueur if Jeu.moi else null
	if j: _pv = lerpf(_pv, j.pv / Etat.vie_max(), 1 - exp(-9 * dt)); _fx = lerpf(_fx, j.flux / Etat.flux_max(), 1 - exp(-12 * dt)); _vig.material.set_shader_parameter("rouge", clampf(_rouge + (0.35 * (1 - _pv / 0.35) if _pv < 0.35 and visible_jeu else 0.0), 0, 1)); _vig.material.set_shader_parameter("fer", (0.5 if j.tempete > 0 else 0.0) + 0.35 * j.bouclier)
	var nx := 1.0; if Etat.niveau < 12: nx = float(Etat.xp - Etat.XP[Etat.niveau - 1]) / (Etat.XP[Etat.niveau] - Etat.XP[Etat.niveau - 1])
	_xp = nx if nx < _xp else lerpf(_xp, nx, 1 - exp(-5 * dt)); d.queue_redraw()
func _txt(p: Vector2, t: String, f: Font, s: int, c: Color, al := 0, ombre := true) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x; var q := p - Vector2(w * al * 0.5, 0)
	if ombre: d.draw_string_outline(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 5, Color(0.02, 0.02, 0.03, 0.72 * c.a))
	d.draw_string(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)
func _al(c: Color, a: float) -> Color: return Color(c.r, c.g, c.b, c.a * a)
func _jauge(p: Vector2, L: float, h: float, k: float, c: Color, a: float) -> void:
	var bi := h * 0.9; var f := PackedVector2Array([p, p + Vector2(L, 0), p + Vector2(L - bi, h), p + Vector2(-bi * 0.0, h)]); d.draw_colored_polygon(f, Color(0.02, 0.02, 0.03, 0.62 * a)); k = clampf(k, 0, 1); if k > 0.02: var x := L * k; d.draw_polygon(PackedVector2Array([p + Vector2(0, 1.5), p + Vector2(x, 1.5), p + Vector2(maxf(0, x - bi), h - 1.5), p + Vector2(0, h - 1.5)]), PackedColorArray([_al(c.darkened(0.35), a), _al(c.lightened(0.2), a), _al(c, a), _al(c.darkened(0.5), a)]))
## Mode ralenti : tracé lumineux, ennemis accrochés, temps restant.
func _tracer(T: Vector2, j: Joueur, cam: Camera3D) -> void:
	var k := 1.0 - (Time.get_ticks_msec() - _tfil) / 6000.0; d.draw_rect(Rect2(Vector2.ZERO, T), Color(0.03, 0.05, 0.10, 0.34)); if k <= 0: j.fil_fin(_trait); _trait = PackedVector2Array(); _td = -1; return
	var vus := {}
	for i in range(0, _trait.size(), 2): var c = j.sous(_trait[i]); if c: vus[c] = true
	for c in Jeu.moi.cibles: if is_instance_valid(c) and c.vivant and c.hostile and not cam.is_position_behind(c.centre()) and c.centre().distance_to(j.centre()) < 90: var p := cam.unproject_position(c.centre()); var on: bool = vus.has(c); d.draw_arc(p, 30 if on else 22, 0, TAU, 32, CU if on else Color(1, 1, 1, 0.45), 4.0 if on else 1.6, true); if on: d.draw_circle(p, 6, CU)
	if _trait.size() > 1: d.draw_polyline(_trait, Color(1, 0.35, 0.08, 0.35), 20, true); d.draw_polyline(_trait, Color(1, 0.6, 0.25, 0.9), 7, true); d.draw_polyline(_trait, Color(1, 0.95, 0.85), 2.5, true)
	else: _txt(Vector2(T.x / 2, T.y * 0.30), "TRACE LE CHEMIN", cinzel, 34, IV, 1); _txt(Vector2(T.x / 2, T.y * 0.30 + 32), "Passe sur les ennemis, puis relâche", inter, 18, CU, 1)
	d.draw_rect(Rect2(T.x / 2 - 150, T.y * 0.08, 300, 5), Color(0, 0, 0, 0.5)); d.draw_rect(Rect2(T.x / 2 - 150, T.y * 0.08, 300 * k, 5), CU)
func _dessiner() -> void:
	var T := taille(); var g := Jeu.moi; if g == null or g.joueur == null: return
	var j := g.joueur; var cam := get_viewport().get_camera_3d()
	if _flash > 0: d.draw_rect(Rect2(Vector2.ZERO, T), Color(1, 0.93, 0.85, _flash))
	if _alpha > 0.01:
		var a := _alpha; _viseurs(cam, j, a); _objectif3d(cam, g, a); _hors_champ(cam, g, a)
		for q in _degats: if cam and not cam.is_position_behind(q[0]): var p := cam.unproject_position(q[0]) - Vector2(0, 46 * q[2]); _txt(p, q[1], gras, 21, _al(q[3], a * minf(1, (0.95 - q[2]) * 3)), 1)
		_boutons(j, a); _manchette(a); _etat(j, a); _minicarte(g, a); _bosses(a)
		if _obj != "" and _boss.is_empty(): var k := smoothstep(0, 0.5, _objt); _txt(Vector2(_marge + 24, 222), "OBJECTIF", gras, 13, _al(CU, a * k)); d.draw_multiline_string_outline(inter, Vector2(_marge + 24, 243), _obj, HORIZONTAL_ALIGNMENT_LEFT, 300, 17, 3, 5, Color(0, 0, 0, 0.65 * a * k)); d.draw_multiline_string(inter, Vector2(_marge + 24, 243), _obj, HORIZONTAL_ALIGNMENT_LEFT, 300, 17, 3, _al(IV, a * k))
		if _aide[1] > 0: var k := minf(1, _aide[1] * 2) * a; var w := inter.get_string_size(_aide[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 44; _pastille(Vector2(T.x / 2, 128 if _boss.size() < 2 else 178), w, 36, k); _txt(Vector2(T.x / 2, (128 if _boss.size() < 2 else 178) + 6), _aide[0], inter, 17, _al(IV, k), 1, false)
	if j.trace: _tracer(T, j, cam)
	if _band[2] > 0 and _ecran == "" and (not _bv or _fondu > 0.9 or _band[0] in ["LE RÈGNE COMMENCE"]): var k := minf(1, _band[2] * 1.6) * minf(1, (4.6 - _band[2]) * 3); var e = (4.6 - _band[2]) * 3; _filet(Vector2(T.x / 2, T.y * 0.31 + 20), 190 + e * 8, k); _txt(Vector2(T.x / 2, T.y * 0.31), _band[0], cinzel, 40, _al(IV, k), 1); _txt(Vector2(T.x / 2, T.y * 0.31 + 50), _band[1], inter, 19, _al(CU.lightened(0.25), k), 1)
	if _niv[1] > 0 and _ecran == "": var k := minf(1, _niv[1] * 1.6) * minf(1, (5 - _niv[1]) * 3); var y := T.y * 0.44 if _band[2] <= 0 else T.y * 0.50; _txt(Vector2(T.x / 2, y), "PUISSANCE %d : %s" % [_niv[0], Etat.TITRES[_niv[0] - 1].to_upper()], cinzel, 28, _al(CU.lightened(0.2), k), 1); _txt(Vector2(T.x / 2, y + 30), "Masse maximale : " + Etat.texte_masse() + ("" if _niv[2].is_empty() else "     Nouveau pouvoir : " + ", ".join(_niv[2])), inter, 18, _al(IV, k), 1)
	if _court[1] > 0: _txt(Vector2(T.x / 2, T.y * 0.60), _court[0], gras, 19, _al(IV, minf(1, _court[1] * 2)), 1)
	if _bandes > 0: var h := T.y * 0.105 * _bandes; d.draw_rect(Rect2(0, 0, T.x, h), Color.BLACK); d.draw_rect(Rect2(0, T.y - h, T.x, h), Color.BLACK); if _bandes > 0.9 and not au_titre: _txt(Vector2(T.x - _marge - 34, T.y - 26), "PASSER  »", gras, 17, Color(1, 1, 1, 0.5), 2, false)
	if _nomh[3] > 0: var k := minf(1, _nomh[3] * 2) * minf(1, (4.2 - _nomh[3]) * 3); var c: Color = _nomh[2]; var x = _marge + 90 + (4.2 - _nomh[3]) * 7; _txt(Vector2(x, T.y * 0.66), _nomh[0], cinzel, 76, _al(IV, k)); d.draw_polygon(PackedVector2Array([Vector2(x, T.y * 0.66 + 14), Vector2(x + 330, T.y * 0.66 + 15.5), Vector2(x, T.y * 0.66 + 17)]), PackedColorArray([_al(c, k), _al(c, 0), _al(c, k)])); _txt(Vector2(x + 2, T.y * 0.66 + 44), _nomh[1], inter, 22, _al(c.lightened(0.3), k))
	if _fondu > 0: d.draw_rect(Rect2(Vector2.ZERO, T), Color(0, 0, 0, _fondu))
	if _st[2] > 0 and Etat.opt["soustitres"] and _st[1] != "" and _ecran in ["", "titre"]:
		var k := minf(1, _st[2] * 3); var f := inter; var s := 21; var L := minf(760, T.x * 0.56); var tot := f.get_multiline_string_size(_st[1], HORIZONTAL_ALIGNMENT_CENTER, L, s); var y := T.y - (T.y * 0.105 * _bandes) - 26 - tot.y; if visible_jeu: y = T.y - 34 - tot.y
		var cx := T.x / 2 - (70 if visible_jeu else 0); _pastille(Vector2(cx, y + tot.y / 2 - 13), minf(L, tot.x) + 60, tot.y + 40, k * 0.85); _txt(Vector2(cx, y - 14), _st[0].to_upper(), gras, 13, _al(CU, k), 1, false); d.draw_multiline_string(f, Vector2(cx - L / 2, y + 11), _st[1], HORIZONTAL_ALIGNMENT_CENTER, L, s, -1, _al(IV, k))
func _pastille(c: Vector2, w: float, h: float, a: float) -> void: var e := minf(18, h / 2); var x := w / 2; var y := h / 2; d.draw_colored_polygon(PackedVector2Array([c + Vector2(-x + e, -y), c + Vector2(x, -y), c + Vector2(x, y - e), c + Vector2(x - e, y), c + Vector2(-x, y), c + Vector2(-x, -y + e)]), Color(0.03, 0.03, 0.04, 0.62 * a))
func _filet(c: Vector2, L: float, a: float) -> void: d.draw_polygon(PackedVector2Array([c - Vector2(L, 0), c - Vector2(0, 1.6), c + Vector2(L, 0), c + Vector2(0, 1.6)]), PackedColorArray([_al(CU, 0), _al(CU, a), _al(CU, 0), _al(CU, a)]))
func _viseurs(cam: Camera3D, j: Joueur, a: float) -> void:
	var m := taille() / 2; d.draw_circle(m, 2.2, Color(1, 1, 1, 0.75 * a)); d.draw_arc(m, 9, 0, TAU, 24, Color(1, 1, 1, 0.22 * a), 1.2, true)
	if cam == null: return
	if j.cible and is_instance_valid(j.cible) and j.cible.vivant and not cam.is_position_behind(j.cible.centre()):
		var p := cam.unproject_position(j.cible.centre()); var R := 24 + 3 * sin(_t * 5); for k in 3: var x := _t * 1.4 + TAU * k / 3; d.draw_arc(p, R, x, x + 1.1, 14, _al(Color(1, 0.36, 0.22), a), 2.6, true)
		if j.cible.pv < j.cible.pvm and not j.cible is Heros: _jauge(p + Vector2(-26, R + 8), 52, 5, j.cible.pv / j.cible.pvm, Color(0.95, 0.3, 0.2), a)
	if not j.tenus.is_empty(): var k := j.charge_() / Etat.masse(); _txt(m + Vector2(0, 58), "%d objet%s   %s" % [j.tenus.size(), "s" if j.tenus.size() > 1 else "", Engin.texte_t(j.charge_())], gras, 15, _al(IV.lerp(Color(1, 0.4, 0.25), clampf(k - 0.4, 0, 1)), a), 1)
	if not j.effort.is_empty() and is_instance_valid(j.effort["e"]): # il force
		var f: Dictionary = j.effort; var k: float = clampf(f["t"] / f["d"], 0, 1); var c := Color(1, 0.3, 0.2) if f["trop"] else CU; d.draw_arc(m, 54, 0, TAU, 60, _al(Color(0, 0, 0), 0.5 * a), 9, true); d.draw_arc(m, 54, -PI / 2, -PI / 2 + TAU * k, 60, _al(c, a), 7, true); _txt(m + Vector2(0, 88), f["e"].nom_().capitalize() + "  " + f["e"].texte_masse(), gras, 17, _al(IV, a), 1); _txt(m + Vector2(0, 110), "TU FORCES", gras, 13, _al(c, a * (0.7 + 0.3 * sin(_t * 9))), 1)
	elif j.prise and is_instance_valid(j.prise) and not cam.is_position_behind(j.prise.global_position): var p := cam.unproject_position(j.prise.global_position); var rr: float = j.prise.masse / Etat.masse(); var cc := CU if rr < 0.5 else (Color(1, 0.78, 0.25) if rr <= 1.0 else (Color(1, 0.45, 0.2) if rr <= 1.6 else Color(0.95, 0.2, 0.16))); d.draw_arc(p, 34, 0, TAU, 40, _al(cc, 0.75 * a), 1.6, true); d.draw_arc(p, 40, _t, _t + 1.5, 16, _al(cc, a), 2.4, true); d.draw_arc(p, 40, _t + PI, _t + PI + 1.5, 16, _al(cc, a), 2.4, true); _txt(p + Vector2(0, 62), j.prise.nom_().capitalize() + "  " + j.prise.texte_masse(), gras, 15, _al(IV if rr <= 1.6 else cc, a), 1); if rr > 0.12: _txt(p + Vector2(0, 80), "léger effort" if rr < 0.4 else ("il faut forcer" if rr <= 1.0 else ("à la limite" if rr <= 1.6 else "trop lourd pour l'instant")), inter, 13, _al(cc, a), 1)
	if j.bat: _txt(m + Vector2(0, 44), "%d TONNES. LANCE !" % int(j.bat["b"]["h"] * 24), gras, 17, _al(CU, a), 1)
## Chevron rouge au bord de l'écran vers un héros hors champ.
func _hors_champ(cam: Camera3D, g: Jeu, a: float) -> void:
	if cam == null: return
	var T := taille(); var c := T / 2
	for h in g.boss:
		if not is_instance_valid(h) or not h.vivant: continue
		var o: Vector3 = h.centre(); var der := cam.is_position_behind(o); var p := cam.unproject_position(o); if not der and Rect2(40, 40, T.x - 80, T.y - 80).has_point(p): continue
		var v := (p - c) * (-1.0 if der else 1.0); v = v.normalized() if v.length() > 1 else Vector2.DOWN; var q := c + v * minf((T.x / 2 - 110) / maxf(0.01, absf(v.x)), (T.y / 2 - 120) / maxf(0.01, absf(v.y))); var w := v.orthogonal(); d.draw_polyline(PackedVector2Array([q - v * 12 + w * 20, q + v * 6, q - v * 12 - w * 20]), _al(Heros.D[h.genre]["col"], a), 6, true)
func _objectif3d(cam: Camera3D, g: Jeu, a: float) -> void:
	if g.objectif_pos == Vector3.INF or cam == null: return
	var T := taille(); var o := g.objectif_pos; var dd := g.joueur.global_position.distance_to(o); var der := cam.is_position_behind(o); var p := cam.unproject_position(o); var c := T / 2; if der: p = c - (p - c); p.y = T.y
	var bord := der or p.x < 60 or p.x > T.x - 60 or p.y < 60 or p.y > T.y - 60
	if bord: var v := (p - c); var k := minf((T.x / 2 - 70) / maxf(1, absf(v.x)), (T.y / 2 - 70) / maxf(1, absf(v.y))); p = c + v * k
	var s := 9 + sin(_t * 4) * 1.2; d.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 1.5), p + Vector2(s, 0), p + Vector2(0, s * 1.5), p + Vector2(-s, 0)]), _al(CU, 0.9 * a)); d.draw_polyline(PackedVector2Array([p + Vector2(0, -s * 2.3), p + Vector2(s * 1.6, 0), p + Vector2(0, s * 2.3), p + Vector2(-s * 1.6, 0), p + Vector2(0, -s * 2.3)]), _al(IV, 0.55 * a), 1.4, true); _txt(p + Vector2(0, 38), "%d m" % int(dd), gras, 14, _al(IV, a), 1)
func _manchette(a: float) -> void:
	var act: bool = "manche" in _doigts.values(); var o := _origine if act else Vector2(_marge + 150, taille().y - 140); d.draw_circle(o, 74, Color(0.05, 0.05, 0.06, (0.34 if act else 0.2) * a)); d.draw_arc(o, 74, 0, TAU, 60, _al(IV, (0.45 if act else 0.25) * a), 2, true); d.draw_circle(o + _manche, 31, _al(Color(0.16, 0.16, 0.18), 0.85 * a)); d.draw_arc(o + _manche, 31, 0, TAU, 40, _al(CU if act else IV, 0.8 * a), 2.2, true)
func _boutons(j: Joueur, a: float) -> void:
	for n in B:
		if not _montre(n): continue
		var p := _pos(n); var R: float = B[n][2]; var dispo := true; var cd := 0.0; if Joueur.CD.has(n): cd = j.cd.get(n, 0.0) / Joueur.CD[n]; dispo = j.flux >= Joueur.COUT.get(n, 0.0)
		var on: bool = _tenu.get(n, false) or (n == "vol" and j.vol) or (n == "emprise" and not j.tenus.is_empty()) or (n == "tempete" and j.tempete > 0); var c := CU if on else IV; var k := a * (0.95 if dispo and cd <= 0 else 0.45); if on: R *= 1.05
		d.draw_circle(p, R, Color(0.045, 0.045, 0.055, 0.58 * a)); d.draw_circle(p, R * 0.94, _al(CU, 0.20 * a) if on else Color(0.12, 0.12, 0.14, 0.35 * a)); d.draw_arc(p, R, 0, TAU, 60, _al(c, 0.55 * k), 2.2, true); d.draw_arc(p, R - 5, -2.3, -0.8, 20, _al(Color.WHITE, 0.16 * a), 2, true)
		if cd > 0.0 and Joueur.CD[n] > 0.6: d.draw_arc(p, R - 1, -PI / 2, -PI / 2 + TAU * (1 - cd), 48, _al(CU, 0.95 * a), 3.4, true); _txt(p + Vector2(0, 7), str(int(ceil(cd * Joueur.CD[n]))), gras, 20, _al(IV, a), 1)
		else: _icone(n, p - Vector2(0, 5 if B[n][3] != "" else 0), R * 0.46, _al(c, k))
		if B[n][3] != "": _txt(p + Vector2(0, R * 0.70), B[n][3], gras, 11 if R > 40 else 9, _al(c, k * 0.95), 1)
		if (_sur == n and not (n == "emprise" and not j.tenus.is_empty())) or (n == "lancer" and _sur == "emprise"): for q in 2: var x := fmod(_t * 0.9 + q * 0.5, 1.0); d.draw_arc(p, R + 4 + x * 30, 0, TAU, 60, _al(CU, (1 - x) * a), 3.5, true)
	var q := Vector2(taille().x - _marge - 44, 42); d.draw_circle(q, 24, Color(0.045, 0.045, 0.055, 0.55 * a)); for x in [-5, 5]: d.draw_line(q + Vector2(x, -8), q + Vector2(x, 8), _al(IV, 0.85 * a), 4, true)
func _icone(n: String, p: Vector2, s: float, c: Color) -> void:
	var w := maxf(2.0, s * 0.13)
	match n:
		"eclats":
			for k in 3: var o := p + Vector2(-s * 0.35 + k * s * 0.35, s * 0.35 - k * s * 0.1 - absf(k - 1) * -s * 0.0); var v := Vector2(0.42, -0.9).normalized() * s; d.draw_colored_polygon(PackedVector2Array([o + v * (0.95 if k == 1 else 0.7), o + v.orthogonal() * 0.17, o - v * 0.35, o - v.orthogonal() * 0.17]), c)
		"emprise":
			for x in [-1, 1]: var l := PackedVector2Array(); l.append_array(range(13).map(func(i): return p + Vector2(cos(PI * i / 12), sin(PI * i / 12)) * s * 0.62 + Vector2(0, s * 0.05))); d.draw_polyline(l, c, w * 1.9, true); d.draw_line(p + Vector2(x * s * 0.62, s * 0.05), p + Vector2(x * s * 0.62, -s * 0.45), c, w * 1.9, true)
			for x in [-1, 1]: d.draw_line(p + Vector2(x * s * 0.62, -s * 0.62), p + Vector2(x * s * 0.62, -s * 0.85), _al(CU, c.a), w * 1.9, true)
			d.draw_circle(p + Vector2(0, -s * 0.55), s * 0.15, _al(CU, c.a))
		"bouclier":
			var l := PackedVector2Array([p + Vector2(-s * 0.75, -s * 0.62)]); for i in 21: var t := float(i) / 20 * 2 - 1; l.append(p + Vector2(t * s * 0.75, s * 0.95 - pow(absf(t), 1.6) * s * 1.45))
			l.append(p + Vector2(s * 0.75, -s * 0.62)); l.append(p + Vector2(0, -s * 0.8)); l.append(p + Vector2(-s * 0.75, -s * 0.62)); d.draw_polyline(l, c, w, true); d.draw_line(p + Vector2(0, -s * 0.4), p + Vector2(0, s * 0.55), _al(CU, c.a), w, true)
		"vol": for x in [-1, 1]: for i in 3: var a0 := p + Vector2(x * s * 0.12, s * 0.4 - i * s * 0.1); d.draw_polyline(PackedVector2Array([a0, p + Vector2(x * s * (0.55 - i * 0.05), s * 0.02 - i * s * 0.22), p + Vector2(x * s * (1.0 - i * 0.18), -s * 0.1 - i * s * 0.32)]), c, w, true)
		"dash": for i in 3: var x := p.x - s * 0.7 + i * s * 0.45; d.draw_polyline(PackedVector2Array([Vector2(x, p.y - s * 0.55), Vector2(x + s * 0.5, p.y), Vector2(x, p.y + s * 0.55)]), _al(c, 0.4 + 0.3 * i), w * 1.3, true)
		"onde": d.draw_circle(p, s * 0.18, _al(CU, c.a)); for i in 3: for x in [0.0, PI]: d.draw_arc(p, s * (0.42 + i * 0.27), x - 0.75, x + 0.75, 14, _al(c, 1 - i * 0.22), w, true)
		"lancer": d.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.8, s * 0.5), p + Vector2(-s * 0.1, -s * 0.15), p + Vector2(s * 0.75, -s * 0.5)]), c, w * 1.5, true); d.draw_colored_polygon(PackedVector2Array([p + Vector2(s * 1.05, -s * 0.62), p + Vector2(s * 0.45, -s * 0.78), p + Vector2(s * 0.68, -s * 0.12)]), _al(CU, c.a))
		"fil":
			var l := PackedVector2Array(); for i in 22: var t := float(i) / 21; l.append(p + Vector2(lerpf(-s * 0.9, s * 0.8, t), sin(t * TAU * 1.1 + 0.4) * s * 0.55))
			d.draw_polyline(l, c, w, true); d.draw_circle(l[-1], s * 0.18, _al(CU, c.a))
		"pieux": for i in 5: var x := p.x + (i - 2) * s * 0.36; var h: float = [0.55, 1.0, 1.5, 1.15, 0.7][i] * s; d.draw_colored_polygon(PackedVector2Array([Vector2(x - s * 0.13, p.y + s * 0.7), Vector2(x + s * 0.13, p.y + s * 0.7), Vector2(x + (i - 2) * s * 0.10, p.y + s * 0.7 - h)]), _al(CU, c.a) if i == 2 else c)
		"broyer":
			for x in [-1, 1]: d.draw_polyline(PackedVector2Array([p + Vector2(x * s, -s * 0.6), p + Vector2(x * s * 0.42, 0), p + Vector2(x * s, s * 0.6)]), c, w * 1.4, true)
			d.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 0.3), p + Vector2(s * 0.24, 0), p + Vector2(0, s * 0.3), p + Vector2(-s * 0.24, 0)]), _al(CU, c.a))
		"tempete":
			var l := PackedVector2Array()
			for i in 40: var t := float(i) / 39; var a := t * TAU * 2.4 + _t * 1.5; l.append(p + Vector2(cos(a) * s * (0.12 + 0.8 * t), s * 0.8 - t * s * 1.55 + sin(a) * s * 0.16 * t))
			d.draw_polyline(l, c, w, true)
		"arrache":
			d.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.4, s * 0.35), p + Vector2(-s * 0.4, -s * 0.8), p + Vector2(s * 0.4, -s * 0.8), p + Vector2(s * 0.4, s * 0.35)]), c, w, true); for y in 3: d.draw_line(p + Vector2(-s * 0.2, -s * 0.55 + y * s * 0.28), p + Vector2(s * 0.2, -s * 0.55 + y * s * 0.28), c, w * 0.8, true)
			d.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.9, s * 0.75), p + Vector2(-s * 0.35, s * 0.6), p + Vector2(-s * 0.1, s * 0.85), p + Vector2(s * 0.3, s * 0.6), p + Vector2(s * 0.9, s * 0.75)]), _al(CU, c.a), w, true)
		"meteore": d.draw_circle(p + Vector2(-s * 0.3, s * 0.35), s * 0.34, _al(CU, c.a)); for i in 3: var o := Vector2(-0.12 + i * 0.22, -0.02 + (i - 1) * 0.02) * s; d.draw_line(p + Vector2(-s * 0.3, s * 0.35) + Vector2(0.28 + (i - 1) * 0.2, -0.28 + (i - 1) * 0.2) * s * 1.1, p + Vector2(s * (0.75 + (i - 1) * 0.12), -s * (0.75 - (i - 1) * 0.12)), c, w, true)
		"monte": d.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.7, s * 0.35), p + Vector2(0, -s * 0.45), p + Vector2(s * 0.7, s * 0.35)]), c, w * 1.5, true)
		"descend": d.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.7, -s * 0.35), p + Vector2(0, s * 0.45), p + Vector2(s * 0.7, -s * 0.35)]), c, w * 1.5, true)
func _etat(j: Joueur, a: float) -> void:
	var x := _marge + 188; _jauge(Vector2(x, 30), 250, 15, _pv, Color(0.86, 0.22, 0.16), a); _jauge(Vector2(x, 50), 215, 10, _fx, CU, a); _jauge(Vector2(x, 64), 180, 4, _xp, Color(0.85, 0.82, 0.72), a)
	_txt(Vector2(x, 90), "PUISSANCE %d" % Etat.niveau, gras, 16, _al(IV, a)); _txt(Vector2(x + 136, 90), Etat.texte_masse(), gras, 16, _al(CU.lightened(0.15), a))
	if Jeu.moi.libre and Jeu.moi.alerte > 0:
		for k in 5: var p := Vector2(x + 8 + k * 19, 109); var v := k < Jeu.moi.alerte; d.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(7, 0), p + Vector2(0, 7), p + Vector2(-7, 0)]), _al(Color(1, 0.25, 0.16) if v else Color(0.1, 0.1, 0.11), a * (0.75 + 0.25 * sin(_t * 7 + k) if v else 0.5)))
func _minicarte(g: Jeu, a: float) -> void:
	var c := Vector2(_marge + 92, 92); var R := 68.0; var pj := Vector2(g.joueur.global_position.x, g.joueur.global_position.z); var z := 260.0; var pts := PackedVector2Array(); var uv := PackedVector2Array(); for i in 48: var v := Vector2.from_angle(TAU * i / 48); pts.append(c + v * R); uv.append(((pj + v * z) + Vector2(1024, 1024)) / 2048)
	d.draw_circle(c, R + 5, Color(0.03, 0.03, 0.04, 0.75 * a)); d.draw_colored_polygon(pts, Color(1, 1, 1, 0.92 * a), uv, _carte); d.draw_arc(c, R + 3, 0, TAU, 64, _al(CU, 0.7 * a), 2, true)
	for e in g.cibles: if is_instance_valid(e) and e.hostile and e.vivant and not e is Structure: var v := (Vector2(e.global_position.x, e.global_position.z) - pj) / z * R; if v.length() < R - 3: d.draw_circle(c + v, 3.2 if not e is Heros else 5.5, _al(Color(1, 0.25, 0.15), a))
	for k in Monde.REGIONS: var v: Vector2 = (Monde.REGIONS[k]["relais"] - pj) / z * R; v = v.limit_length(R); _losange(c + v, 6, CU if k in Etat.regions else Color(1, 0.3, 0.2), a)
	if g.objectif_pos != Vector3.INF: var v := ((Vector2(g.objectif_pos.x, g.objectif_pos.z) - pj) / z * R).limit_length(R); d.draw_arc(c + v, 9 + sin(_t * 4), 0, TAU, 20, _al(IV, a), 1.8, true)
	var u := Vector2(-sin(g.joueur.lacet), -cos(g.joueur.lacet)); d.draw_colored_polygon(PackedVector2Array([c + u * 10, c - u * 6 + u.orthogonal() * 6, c - u * 2.5, c - u * 6 - u.orthogonal() * 6]), _al(IV, a))
func _losange(p: Vector2, s: float, c: Color, a: float) -> void: d.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)]), _al(c, a))
func _bosses(a: float) -> void:
	var v := _boss.filter(func(h): return is_instance_valid(h)); if v.is_empty(): return
	var L := 460.0 if v.size() == 1 else 215.0; var i := 0
	for h in v:
		var x := taille().x / 2 - L / 2 + 60; var y := 34.0; if v.size() > 1: x = taille().x / 2 - L - 6 + 60 + (i % 2) * (L + 14); y = 26 + (i / 2) * 42
		_txt(Vector2(x, y), h.nom_(), cinzel, 22 if v.size() == 1 else 15, _al(IV, a)); if v.size() == 1: _txt(Vector2(x + L - 8, y), Heros.D[h.genre]["titre"], inter, 15, _al(Heros.D[h.genre]["col"].lightened(0.25), a), 2)
		var k: float = h.pv / h.pvm; _bosspv[h] = lerpf(_bosspv.get(h, 1.0), k, 0.05); _jauge(Vector2(x, y + 8), L, 11 if v.size() == 1 else 7, _bosspv[h], Color(0.9, 0.85, 0.8), a * 0.6); _jauge(Vector2(x, y + 8), L, 11 if v.size() == 1 else 7, k, Heros.D[h.genre]["col"], a); i += 1

# ---------- Menus ----------
func _theme() -> Theme:
	var t := Theme.new(); t.default_font = inter; t.default_font_size = 20
	for e in ["normal", "hover", "pressed", "focus", "disabled"]:
		var s := StyleBoxFlat.new(); s.bg_color = Color(0.05, 0.05, 0.06, 0.72) if e != "pressed" else Color(0.55, 0.27, 0.10, 0.9); s.border_color = Color(1, 0.56, 0.24, 0.55 if e != "disabled" else 0.15); s.border_width_left = 3; s.corner_radius_top_right = 18; s.corner_radius_bottom_left = 18; s.corner_radius_top_left = 3; s.corner_radius_bottom_right = 3; s.content_margin_left = 24; s.content_margin_right = 24; s.content_margin_top = 11; s.content_margin_bottom = 11; s.anti_aliasing = true
		t.set_stylebox(e, "Button", s if e != "focus" else StyleBoxEmpty.new())
	t.set_color("font_color", "Button", IV); t.set_color("font_hover_color", "Button", IV); t.set_color("font_pressed_color", "Button", Color.WHITE); t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3)); t.set_color("font_color", "Label", IV)
	var ra := StyleBoxFlat.new(); ra.bg_color = Color(1, 1, 1, 0.14); ra.set_corner_radius_all(4); ra.content_margin_top = 4; ra.content_margin_bottom = 4; t.set_stylebox("slider", "HSlider", ra); var rb := ra.duplicate(); rb.bg_color = CU; t.set_stylebox("grabber_area", "HSlider", rb); t.set_stylebox("grabber_area_highlight", "HSlider", rb)
	var im := Image.create(30, 30, false, Image.FORMAT_RGBA8); for y in 30: for x in 30: var q := Vector2(x - 14.5, y - 14.5).length(); im.set_pixel(x, y, Color(0.95, 0.93, 0.89, clampf(14 - q, 0, 1)))
	var it := ImageTexture.create_from_image(im); for g in ["grabber", "grabber_highlight"]: t.set_icon(g, "HSlider", it)
	return t
func _vide(n: String) -> void:
	for c in _menu.get_children(): c.queue_free()
	_ecran = n; _relacher()
func _bouton(t: String, p: Control, f: Callable, w := 330) -> Button: var b := Button.new(); b.text = t; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(w, 54); b.focus_mode = Control.FOCUS_NONE; b.pressed.connect(func(): Son.joue("clic", -2); f.call()); p.add_child(b); return b
func _label(t: String, p: Control, f: Font, s: int, c := IV) -> Label: var l := Label.new(); l.text = t; l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", s); l.add_theme_color_override("font_color", c); p.add_child(l); return l
func _voile(a: float) -> void: var c := ColorRect.new(); c.color = Color(0.015, 0.016, 0.022, a); c.set_anchors_preset(Control.PRESET_FULL_RECT); _menu.add_child(c)
func _colonne(x: float, y: float, w := 420.0) -> VBoxContainer: var v := VBoxContainer.new(); v.position = Vector2(x, y); v.custom_minimum_size.x = w; v.add_theme_constant_override("separation", 11); _menu.add_child(v); return v
func titre() -> void:
	_vide("titre"); au_titre = true; visible_jeu = false; _bv = false; fondu(0.0, 1.2); get_tree().paused = false
	var g := TextureRect.new(); var gr := Gradient.new(); gr.set_color(0, Color(0.01, 0.01, 0.015, 0.86)); gr.set_color(1, Color(0.01, 0.01, 0.015, 0)); var gt := GradientTexture2D.new(); gt.gradient = gr; gt.width = 128; gt.height = 4; g.texture = gt; g.set_anchors_preset(Control.PRESET_FULL_RECT); g.stretch_mode = TextureRect.STRETCH_SCALE; g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; g.anchor_right = 0.62; g.mouse_filter = Control.MOUSE_FILTER_IGNORE; _menu.add_child(g)
	var v := _colonne(_marge + 78, 92); var t := _label("ISKAR", v, cinzel, 104); t.add_theme_constant_override("line_spacing", 0); var s := _label("LE RÈGNE DU FER", v, cinzel, 27, CU); s.position.y -= 10; var e := Control.new(); e.custom_minimum_size.y = 26; v.add_child(e)
	if Etat.etape > 0: _bouton("Continuer", v, func(): _lancer(false)); _bouton("Nouvelle partie", v, _confirmer)
	else: _bouton("Jouer", v, func(): _lancer(true))
	_bouton("Réglages", v, reglages); _bouton("Crédits", v, credits)
	if Etat.etape > 0: var l := _label("Puissance %d, %s. %d régions sur 5." % [Etat.niveau, Etat.TITRES[Etat.niveau - 1], Etat.regions.size()], v, inter, 16, Color(1, 1, 1, 0.6)); l.name = "Etat"
func _confirmer() -> void: _vide("credits"); _voile(0.8); var v := _colonne(taille().x / 2 - 210, 230); _label("Tout recommencer ?", v, cinzel, 34); _label("Ta progression sera effacée.", v, inter, 19, Color(1, 1, 1, 0.7)); _bouton("Oui, repartir de zéro", v, func(): _lancer(true)); _bouton("Non, revenir", v, titre)
func _lancer(n: bool) -> void: _vide("depart"); Jeu.moi.jouer(n)
func cacher_titre() -> void: _vide(""); au_titre = false
func pause(b: bool) -> void:
	if au_titre: return
	get_tree().paused = b; if not b: _vide(""); return
	if _bv: get_tree().paused = false; return
	_vide("pause"); _voile(0.72); var v := _colonne(_marge + 90, 96); _label("PAUSE", v, cinzel, 52); _bouton("Reprendre", v, func(): pause(false)); _bouton("Améliorations" + ("  (%d)" % Etat.points if Etat.points > 0 else ""), v, ameliorer); _bouton("Carte", v, grande_carte); _bouton("Réglages", v, reglages); _bouton("Menu principal", v, func(): cacher_titre(); Jeu.moi.quitter_vers_titre())
	var w := _colonne(taille().x * 0.55, 120, 440); _label("PUISSANCE %d" % Etat.niveau, w, gras, 15, CU); _label(Etat.TITRES[Etat.niveau - 1], w, cinzel, 34); _label("Masse maximale : %s\nRégions : %d / 5\nZénith vaincu : %d / 4\nClous : %d / %d\nSoldats à terre : %d\nMachines détruites : %d\nImmeubles tombés : %d\nTemps de jeu : %d min" % [Etat.texte_masse(), Etat.regions.size(), Etat.heros.size(), Etat.clous.size(), Jeu.CLOUS.size(), Etat.bilan["soldats"], Etat.bilan["blindes"], Etat.bilan["immeubles"], int(Etat.bilan["temps"] / 60)], w, inter, 19, Color(1, 1, 1, 0.8))
func ameliorer() -> void:
	_vide("ameliorer"); _voile(0.82); var v := _colonne(taille().x / 2 - 330, 78, 660); _label("AMÉLIORATIONS", v, cinzel, 40); _label("Points à dépenser : %d" % Etat.points, v, gras, 19, CU)
	for q in [["force", "Force du fer", "+15 % de dégâts sur tout ce que tu lances"], ["flux", "Flux", "+20 d'énergie pour enchaîner les pouvoirs"], ["peau", "Peau d'acier", "+40 de vie"], ["poigne", "Poigne", "+20 % de masse soulevée, prises plus rapides, plus d'objets en orbite"]]:
		var n: int = Etat.get(q[0]); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 20); v.add_child(h); var c := VBoxContainer.new(); c.custom_minimum_size.x = 440; c.add_theme_constant_override("separation", 1); h.add_child(c); _label("%s   %s" % [q[1], "■".repeat(0) + "%d / 5" % n], c, gras, 21); _label(q[2], c, inter, 16, Color(1, 1, 1, 0.65))
		var b := _bouton("Améliorer" if n < 5 else "Au maximum", h, func(): Etat.points -= 1; Etat.set(q[0], n + 1); Son.joue("niveau", -6); Etat.sauver(); ameliorer(), 190); b.disabled = Etat.points <= 0 or n >= 5
	_bouton("Retour", v, func(): pause(true), 190)
func reglages() -> void:
	_vide("reglages"); _voile(0.84); var v := _colonne(taille().x / 2 - 430, 46, 400); _label("RÉGLAGES", v, cinzel, 38)
	for q in [["musique", "Musique", 0, 1], ["sons", "Bruitages", 0, 1], ["voix", "Voix", 0, 1], ["sensib", "Sensibilité de la caméra", 0.4, 2.2], ["lumiere", "Luminosité", 0.8, 1.4]]:
		_label(q[1], v, inter, 17, Color(1, 1, 1, 0.8)); var s := HSlider.new(); s.min_value = q[2]; s.max_value = q[3]; s.step = 0.05; s.value = Etat.opt[q[0]]; s.custom_minimum_size = Vector2(400, 34); s.focus_mode = Control.FOCUS_NONE; v.add_child(s); s.value_changed.connect(func(x): Etat.opt[q[0]] = x; Son.volumes(); Jeu.moi.monde.env.adjustment_brightness = Etat.opt["lumiere"])
	var w := _colonne(taille().x / 2 + 50, 112, 380); var ql := ["Économique", "Équilibrée", "Belle"]
	_bouton("Image : " + ql[Etat.opt["qualite"]], w, func(): Etat.opt["qualite"] = (Etat.opt["qualite"] + 1) % 3; Jeu.moi.qualite(); reglages(), 380); _bouton("Sous-titres : " + ("oui" if Etat.opt["soustitres"] else "non"), w, func(): Etat.opt["soustitres"] = not Etat.opt["soustitres"]; reglages(), 380); _bouton("Plans de caméra sur les pouvoirs : " + ("oui" if Etat.opt["cinema"] else "non"), w, func(): Etat.opt["cinema"] = not Etat.opt["cinema"]; reglages(), 380); _bouton("Vibrations : " + ("oui" if Etat.opt["vibre"] else "non"), w, func(): Etat.opt["vibre"] = not Etat.opt["vibre"]; reglages(), 380)
	var e := Control.new(); e.custom_minimum_size.y = 40; w.add_child(e); _bouton("Retour", w, func(): Etat.sauver(); (titre() if au_titre else pause(true)), 380)
func credits() -> void:
	_vide("credits"); _voile(0.86); var v := _colonne(taille().x / 2 - 400, 70, 800); _label("CRÉDITS", v, cinzel, 40); var l := _label("Une idée de Julien.\n\nCorps : MakeHuman et MPFB (CC0). Mouvements : base de capture CMU.\nVoix de synthèse : Supertonic (licence MIT).\nPolices Cinzel et Inter (OFL). Moteur Godot (MIT).\nMatières et ciels photographiques : ambientCG et Poly Haven (CC0). Quelques bruits d'ambiance CC0.\nMusique, décors, objets et effets faits pour le jeu.", v, inter, 19, Color(1, 1, 1, 0.82)); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 800; _bouton("Retour", v, titre, 220)
func grande_carte() -> void:
	get_tree().paused = true; _vide("carte"); _voile(0.88); var c := Control.new(); var s := minf(taille().y - 70, 640); c.size = Vector2(s, s); c.position = Vector2(taille().x / 2 - s / 2 - 130, 35); _menu.add_child(c)
	c.draw.connect(func():
		c.draw_texture_rect(_carte, Rect2(0, 0, s, s), false, Color(0.95, 0.95, 0.95)); c.draw_rect(Rect2(0, 0, s, s), CU, false, 2)
		var q := func(p: Vector2) -> Vector2: return (p + Vector2(1024, 1024)) / 2048 * s
		for k in Monde.REGIONS: var p: Vector2 = q.call(Monde.REGIONS[k]["relais"]); var pris: bool = k in Etat.regions; c.draw_circle(p, 13, Color(0, 0, 0, 0.6)); c.draw_circle(p, 9, CU if pris else Color(0.9, 0.22, 0.15)); c.draw_string_outline(gras, p + Vector2(18, 6), Monde.REGIONS[k]["nom"], 0, -1, 17, 6, Color(0, 0, 0, 0.8)); c.draw_string(gras, p + Vector2(18, 6), Monde.REGIONS[k]["nom"], 0, -1, 17, IV)
		var j: Vector2 = q.call(Vector2(Jeu.moi.joueur.global_position.x, Jeu.moi.joueur.global_position.z)); var u := Vector2(-sin(Jeu.moi.joueur.lacet), -cos(Jeu.moi.joueur.lacet)); c.draw_colored_polygon(PackedVector2Array([j + u * 15, j - u * 9 + u.orthogonal() * 9, j - u * 4, j - u * 9 - u.orthogonal() * 9]), Color.WHITE))
	var v := _colonne(c.position.x + s + 36, 90, 260); _label("CARTE", v, cinzel, 38); _label("Orange : région prise\nRouge : tenue par la Directive\nBlanc : toi", v, inter, 17, Color(1, 1, 1, 0.75)); _bouton("Fermer", v, func(): pause(false), 220)
