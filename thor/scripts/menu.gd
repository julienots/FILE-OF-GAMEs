class_name Menu extends CanvasLayer
## Titre, sauvegardes, réglages, pause, progression, voyage. Tout est dessiné et se touche au doigt.
var app: Node; var hud: Hud; var c: Toile; var page := ""; var pile: Array[String] = []; var _z: Array[Dictionary] = []; var _d := -1; var _dp := Vector2.ZERO; var _dz := {}; var _glisse := false; var defil := 0.0; var _dv := 0.0; var _hmax := 0.0; var _a := 0.0; var _t := 0.0; var ongl := 0; var _place := 0; var _libre := false; var _diff := 1; var _sel := ""; var _conf := {}; var _larg := Rect2()
var charge := -1.0; var _cv := 0.0; var _astuce := 0; var tf: Font; var xf: Font; var _vues: Array = []; var _cl := Vector2.ZERO
const ASTUCES := ["La foudre court dans l'eau et dans le fer. Attire-les là où c'est mouillé.", "Le marteau frappe aussi en revenant. Place-toi pour qu'il passe par eux.", "Garde le doigt sur un pouvoir pour ouvrir la roue.", "Ce que tu ne vois pas, un éclair le montre.", "Saisis un ennemi, envole-toi, puis fais-le redescendre avec toi.", "Un ennemi à genoux peut être exécuté. Tu y gagnes de la vie.", "Une tornade et un éclair ne font plus qu'un.", "Attaque lourde après une, deux ou trois légères : trois fins différentes. Tu les choisis dans Combos.", "Si tu entends ton marteau revenir alors que tu le tiens, ne te retourne pas tout de suite."]
class Toile extends Control:
	var m: Menu
	func _draw() -> void: m.dessiner()
func _ready() -> void: layer = 20; process_mode = Node.PROCESS_MODE_ALWAYS; tf = load("res://polices/Cinzel.ttf"); xf = load("res://polices/Inter.ttf"); c = Toile.new(); c.m = self; c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(c)
func ouvrir(p: String, nette := false) -> void:
	if nette: pile.clear()
	elif page != "": pile.append(page)
	page = p; defil = 0.0; _dv = 0.0; _a = 0.0; _sel = ""; _d = -1; if p == "voyage": _vues = _autels()
	Son.jouer("ui_ouvre")
func revenir() -> void:
	Son.jouer("ui_ferme"); Etat.regler(); if pile.is_empty():
		if app.jeu.titre: page = "titre"
		else: fermer()
	else: page = pile.pop_back()
	defil = 0.0; _a = 0.0; _sel = ""
func fermer() -> void: page = ""; pile.clear(); app.jeu.pause = false; get_tree().paused = false; hud.cache_ = false
func pause() -> void:
	if page != "" or app.jeu.titre or not app.jeu.pret: return
	get_tree().paused = true; app.jeu.pause = true; hud.cache_ = true; ouvrir("pause", true)
func ouvrir_jeu(p: String) -> void: pause(); if page == "pause": pile.clear(); page = ""; ouvrir(p, true)
func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _conf.size(): _conf = {}
		elif hud.edition: hud.edition = false; Etat.regler(); revenir()
		elif page == "" : pause()
		elif page != "titre": revenir()
	elif q == NOTIFICATION_APPLICATION_PAUSED: if app and app.jeu and app.jeu.pret and not app.jeu.titre: app.jeu.sauver_ici(); pause()
func _input(e: InputEvent) -> void:
	if page == "" or hud.edition or charge >= 0.0: return
	if e is InputEventScreenTouch:
		if e.pressed and _d < 0:
			_d = e.index; _dp = e.position; _glisse = false; _dz = _zone(e.position); if _dz.has("g"): _dz.g.call(clampf((e.position.x - _dz.r.position.x) / _dz.r.size.x, 0, 1))
		elif not e.pressed and e.index == _d:
			_d = -1; var z := _zone(e.position); if not _glisse and z.has("a") and _dz.get("r") == z.r: Son.jouer(z.get("s", "ui_choix")); Etat.vib(14, 0.25); z.a.call()
			_dz = {}
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and e.index == _d:
		if _dz.has("g"): _dz.g.call(clampf((e.position.x - _dz.r.position.x) / _dz.r.size.x, 0, 1)); _glisse = true
		elif _glisse or e.position.distance_to(_dp) > 14.0: _glisse = true; defil = clampf(defil - e.relative.y, 0.0, _hmax); _dv = -e.velocity.y
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and page != "titre": revenir(); get_viewport().set_input_as_handled()
func _zone(p: Vector2) -> Dictionary:
	for k in range(_z.size() - 1, -1, -1): if _z[k].r.has_point(p) and (not _z[k].get("f", false) or _larg.has_point(p)): return _z[k]
	return {}
func _process(dt0: float) -> void:
	var dt := dt0 / maxf(Engine.time_scale, 0.05); _t += dt; _a = minf(1.0, _a + dt * 3.5); if _d < 0 and absf(_dv) > 5.0: defil = clampf(defil + _dv * dt, 0.0, _hmax); _dv *= exp(-dt * 5.0)
	if charge >= 0.0: _cv = move_toward(_cv, charge, dt * 1.6)
	else: _cv = 0.0
	c.visible = page != "" or charge >= 0.0; if c.visible: c.queue_redraw()
# --- briques ---
func T(f: Font, p: Vector2, t: String, s: int, col: Color, al := 0) -> void: # 0 gauche, 1 centre, 2 droite
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x; p.x -= [0.0, w * 0.5, w][al]; col.a *= _a; c.draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 4, Color(0, 0, 0, 0.6 * col.a)); c.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)
func M(p: Vector2, t: String, w: float, s: int, col: Color) -> void: col.a *= _a; c.draw_multiline_string(xf, p, t, HORIZONTAL_ALIGNMENT_LEFT, w, s, -1, col)
func filet(p: Vector2, w: float, col: Color) -> void: c.draw_polyline_colors(PackedVector2Array([p, p + Vector2(w, 0)]), PackedColorArray([Color(col, col.a * _a), Color(col, 0)]), 2.0, true)
func plaque(r: Rect2, on := false, col := Color(0.45, 0.7, 1.0)) -> void: # bords brisés, comme une pierre taillée
	var k := minf(16.0, r.size.y * 0.3); var a := r.position; var b := r.end; var P := PackedVector2Array([a + Vector2(k, 0), Vector2(b.x - k * 0.3, a.y), Vector2(b.x, a.y + k * 0.8), Vector2(b.x, b.y - k * 0.4), Vector2(b.x - k, b.y), Vector2(a.x + k * 0.5, b.y), Vector2(a.x, b.y - k * 0.6), Vector2(a.x, a.y + k * 0.5)])
	c.draw_colored_polygon(P, Color(0.10, 0.15, 0.22, 0.80 * _a) if on else Color(0.02, 0.026, 0.036, 0.66 * _a)); P.append(P[0]); c.draw_polyline(P, Color(col, (0.9 if on else 0.22) * _a), 2.0 if on else 1.3, true)
func zone(r: Rect2, a: Callable, d := {}) -> void: var z := {"r": r, "a": a}; z.merge(d); _z.append(z)
func _presse(r: Rect2) -> bool: return _d >= 0 and not _glisse and _dz.get("r") == r
func entree(p: Vector2, t: String, a: Callable, s := 33, actif := true, w := 420.0) -> void:
	var r := Rect2(p.x - 14, p.y - s - 6, w, s + 24); var on := _presse(r); T(tf, p + Vector2(8.0 if on else 0.0, 0), t, s, Color(0.62, 0.84, 1.0) if on else (Color(0.93, 0.92, 0.88) if actif else Color(0.5, 0.52, 0.55, 0.6))); if on: filet(p + Vector2(0, 12), w * 0.8, Color(0.5, 0.78, 1.0))
	if actif: zone(r, a)
func bouton(r: Rect2, t: String, a: Callable, actif := true, s := 24, d := {}) -> void: plaque(r, _presse(r)); T(tf, r.position + Vector2(r.size.x * 0.5, r.size.y * 0.5 + s * 0.36), t, s, Color(0.95, 0.94, 0.9) if actif else Color(0.55, 0.57, 0.6, 0.7), 1); if actif: zone(r, a, d)
func voile_fond(s: Vector2, a := 0.72) -> void: c.draw_rect(Rect2(Vector2.ZERO, s), Color(0.006, 0.009, 0.015, a * minf(1.0, _a * 1.5 + 0.4)))
func entete(t: String, s: Vector2) -> void: T(tf, Vector2(hud.marge.x + 104, 66), t, 38, Color(0.95, 0.93, 0.88)); filet(Vector2(hud.marge.x + 104, 84), 520, Color(0.5, 0.75, 1.0, 0.8)); var r := Rect2(hud.marge.x + 18, 26, 64, 58); plaque(r, _presse(r)); var o := r.get_center(); c.draw_polyline(PackedVector2Array([o + Vector2(8, -13), o + Vector2(-8, 0), o + Vector2(8, 13)]), Color(0.95, 0.95, 0.95, _a), 3.5, true); zone(r, revenir, {"s": "ui_glisse"}); var _s := s
func demander(t: String, oui: String, a: Callable) -> void: _conf = {"t": t, "oui": oui, "a": a}
func duree(x: float) -> String: return "%d h %02d" % [int(x / 3600.0), int(x / 60.0) % 60] if x >= 3600.0 else "%d min" % maxi(1, int(x / 60.0))
# --- pages ---
func dessiner() -> void:
	var s := c.get_viewport_rect().size; _z.clear(); if charge >= 0.0: _a = 1.0; _chargement(s); return
	if page == "" or hud.edition: return
	_larg = Rect2(0, 96, s.x, s.y - 96); call("p_" + page, s); if _hmax > 4.0: var h := s.y - 130.0; var k := h / (h + _hmax); var y := 110.0 + (h * (1.0 - k)) * defil / _hmax; c.draw_line(Vector2(s.x - 8, y), Vector2(s.x - 8, y + h * k), Color(0.7, 0.8, 0.95, 0.5), 3.0, true)
	if _conf.size(): _z.clear(); voile_fond(s, 0.8); var o := s * 0.5; T(tf, o + Vector2(0, -50), _conf.t, 30, Color(0.95, 0.93, 0.88), 1); bouton(Rect2(o.x - 300, o.y, 270, 70), _conf.oui, func(): var a: Callable = _conf.a; _conf = {}; a.call()); bouton(Rect2(o.x + 30, o.y, 270, 70), "Annuler", func(): _conf = {})
func _chargement(s: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, s), Color(0.008, 0.010, 0.016)); var o := Vector2(s.x * 0.5, s.y * 0.42); for k in 24: var a := k * TAU / 24.0 + _t * 0.05; var on := k / 24.0 < _cv; hud._rune(o + Vector2.from_angle(a - PI * 0.5) * 150.0, 13, k, Color(0.5, 0.78, 1.0, (0.65 + 0.35 * sin(_t * 5.0 + k)) if on else 0.13), 2.2, c)
	T(tf, o + Vector2(0, 14), "THOR", 46, Color(0.9, 0.89, 0.86), 1); T(xf, Vector2(s.x * 0.5, s.y * 0.80), ASTUCES[_astuce % ASTUCES.size()], 22, Color(0.72, 0.76, 0.82), 1)
func p_titre(s: Vector2) -> void:
	_hmax = 0.0; var g := PackedColorArray([Color(0, 0, 0, 0.78), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.78)]); c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x * 0.58, 0), Vector2(s.x * 0.58, s.y), Vector2(0, s.y)]), g); var x := hud.marge.x + 70; T(tf, Vector2(x - 5, 158), "THOR", 118, Color(0.96, 0.94, 0.90)); T(tf, Vector2(x, 206), "LE DERNIER TONNERRE", 31, Color(0.55, 0.80, 1.0)); filet(Vector2(x, 226), 440, Color(0.5, 0.78, 1.0))
	var y := 300.0; var d := Etat.derniere(); if d >= 0: entree(Vector2(x, y), "Continuer", func(): app.continuer(d), 37); y += 62.0
	entree(Vector2(x, y), "Nouvelle partie", func(): _libre = false; ouvrir("places"), 33); y += 56.0; if d >= 0: entree(Vector2(x, y), "Choisir une sauvegarde", func(): _libre = false; ouvrir("charger"), 33); y += 56.0
	entree(Vector2(x, y), "Mode libre", func(): _libre = true; ouvrir("places"), 33); y += 56.0; entree(Vector2(x, y), "Réglages", func(): ouvrir("reglages"), 33); y += 56.0; entree(Vector2(x, y), "Commandes", func(): ouvrir("aide"), 33); y += 56.0; entree(Vector2(x, y), "Crédits", func(): ouvrir("credits"), 33); T(xf, Vector2(s.x - hud.marge.z - 20, s.y - 22), "1.1", 16, Color(0.6, 0.65, 0.7, 0.7), 2)
func _carte_partie(r: Rect2, n: int, d: Dictionary) -> void:
	plaque(r, _presse(r)); var x := r.position.x + 26; var y := r.position.y; if d.is_empty(): T(tf, r.get_center() + Vector2(0, 8), "Vide", 26, Color(0.6, 0.64, 0.7, 0.8), 1); return
	var lib: bool = d.get("libre", false); T(tf, Vector2(x, y + 44), "Mode libre" if lib else "Chapitre %d" % int(d.chap), 27, Color(0.95, 0.93, 0.88)); T(xf, Vector2(x, y + 76), "Toutes les formes" if lib else Jeu.CHAP[int(d.chap)].capitalize(), 19, Color(0.6, 0.8, 1.0)); T(xf, Vector2(x, y + 106), "Niveau %d   %s   %s" % [int(d.niv), Etat.DIFF[int(d.diff)], duree(d.temps)], 18, Color(0.75, 0.78, 0.82)); T(xf, Vector2(x, y + 132), str(d.get("date", "")).left(16), 16, Color(0.55, 0.58, 0.63)); for k in 6: c.draw_circle(Vector2(r.end.x - 40 - (5 - k) * 24, y + 36), 7, Color(Etat.COUL_F[k + 1], _a) if k < int(d.formes) else Color(0.25, 0.27, 0.3, _a)); var _n := n
func _grille(s: Vector2, n: int) -> Rect2: var w := (s.x - hud.marge.x - hud.marge.z - 150.0) * 0.5; return Rect2(hud.marge.x + 50 + (n % 2) * (w + 40), 130 + int(n / 2.0) * 230, w, 160)
func p_places(s: Vector2) -> void:
	_hmax = 0.0; voile_fond(s); entete("Mode libre" if _libre else "Nouvelle partie", s); for n in 4: var r := _grille(s, n); var d := Etat.voir(n); _carte_partie(r, n, d); zone(r, _prendre_place.bind(n, d.is_empty()))
func _prendre_place(n: int, vide: bool) -> void:
	_place = n
	if vide: ouvrir("difficulte")
	else: demander("Remplacer cette partie ?", "Remplacer", func(): ouvrir("difficulte"))
func p_charger(s: Vector2) -> void:
	_hmax = 0.0; voile_fond(s); entete("Sauvegardes", s); for n in 4:
		var r := _grille(s, n); var d := Etat.voir(n); _carte_partie(r, n, d); if not d.is_empty(): zone(r, func(): app.continuer(n)); var q := Rect2(r.end.x - 142, r.end.y + 8, 142, 42); bouton(q, "Effacer", func(): demander("Effacer cette partie ? Elle sera perdue.", "Effacer", func(): Etat.effacer(n)), true, 18)
const DD := ["Pour suivre l'histoire. Les coups font moitié moins mal.", "L'équilibre voulu.", "Ils frappent plus fort, à plusieurs, et tiennent plus longtemps.", "Deux erreurs suffisent."]
func p_difficulte(s: Vector2) -> void:
	_hmax = 0.0; voile_fond(s); entete("Difficulté", s); for k in 4: var r := Rect2(hud.marge.x + 104, 124 + k * 112, minf(860, s.x - 420), 94); plaque(r, _diff == k or _presse(r)); T(tf, r.position + Vector2(28, 42), Etat.DIFF[k], 28, Color(0.95, 0.93, 0.88)); T(xf, r.position + Vector2(28, 72), DD[k], 19, Color(0.72, 0.76, 0.82)); zone(r, func(): _diff = k)
	bouton(Rect2(s.x - hud.marge.z - 280, s.y - 104, 250, 74), "Commencer", func(): app.nouvelle(_place, _diff, _libre), true, 27)
# --- réglages ---
func _lib(x: float, y: float, t: String, d := "") -> void: T(xf, Vector2(x, y), t, 23, Color(0.92, 0.92, 0.9)); if d != "": T(xf, Vector2(x, y + 24), d, 16, Color(0.6, 0.64, 0.7))
func jauge(y: float, t: String, k: String, a: float, b: float, s: Vector2, pct := true) -> float:
	var x := hud.marge.x + 104; if y > 60 and y < s.y + 40: _lib(x, y, t); var r := Rect2(s.x * 0.5, y - 26, minf(480, s.x * 0.34), 42); var v: float = (float(Etat.r[k]) - a) / (b - a); var o := r.position + Vector2(0, 19); c.draw_line(o, o + Vector2(r.size.x, 0), Color(0.3, 0.36, 0.44, _a), 5, true); c.draw_line(o, o + Vector2(r.size.x * v, 0), Color(0.45, 0.72, 1.0, _a), 5, true); c.draw_circle(o + Vector2(r.size.x * v, 0), 14, Color(0.93, 0.95, 0.98, _a)); T(xf, Vector2(r.end.x + 26, y), "%d %%" % roundi(Etat.r[k] * 100) if pct else "%.1f" % Etat.r[k], 20, Color(0.75, 0.8, 0.86)); _z.append({"r": r.grow_individual(12, 8, 12, 8), "f": true, "g": func(q): var w := clampf((q * (r.size.x + 24) - 12) / r.size.x, 0, 1); Etat.r[k] = snappedf(a + (b - a) * w, 0.05); Etat.change.emit()})
	return y + 62.0
func choix(y: float, t: String, k: String, L: Array, V: Array, s: Vector2, d := "") -> float:
	if y > 40 and y < s.y + 60: _lib(hud.marge.x + 104, y, t, d); var w := minf(700.0, s.x - s.x * 0.5 - hud.marge.z - 30) / L.size(); for q in L.size(): var r := Rect2(s.x * 0.5 + q * w, y - 32, w - 8, 50); var on: bool = Etat.r[k] == V[q] or (V[q] is int and int(Etat.r[k]) == V[q] and not Etat.r[k] is bool); plaque(r, on); T(xf, r.get_center() + Vector2(0, 7), L[q], 19, Color.WHITE if on else Color(0.68, 0.72, 0.78), 1); zone(r, func(): Etat.r[k] = V[q]; Etat.regler(); app.appliquer(), {"f": true})
	return y + 70.0
const ON := ["Image", "Son", "Commandes", "Confort"]
func p_reglages(s: Vector2) -> void:
	voile_fond(s, 0.82); var y := 200.0 - defil; match ongl:
		0: y = choix(y, "Qualité", "qualite", Etat.QUAL, [0, 1, 2, 3, 4], s); y = choix(y, "Images par seconde", "fps", ["30", "60", "90", "120"], [30, 60, 90, 120], s, "Selon ce que l'écran permet"); y = choix(y, "Résolution dynamique", "dyn", ["Oui", "Non"], [true, false], s, "Baisse un peu la finesse si l'image ralentit"); y = jauge(y, "Luminosité", "lumi", 0.6, 1.8, s); y = choix(y, "Afficher les mesures", "fpsv", ["Oui", "Non"], [true, false], s)
		1: y = jauge(y, "Volume général", "vol_g", 0.0, 1.0, s); y = jauge(y, "Musique", "vol_m", 0.0, 1.0, s); y = jauge(y, "Effets et ambiance", "vol_s", 0.0, 1.0, s); y = jauge(y, "Voix", "vol_v", 0.0, 1.0, s)
		2: y = jauge(y, "Sensibilité de la caméra", "sens", 0.3, 2.5, s); y = choix(y, "Axe vertical", "inv_y", ["Normal", "Inversé"], [false, true], s); y = jauge(y, "Aide à la visée", "visee", 0.0, 1.0, s); y = choix(y, "Verrouillage", "verrou", ["Autorisé", "Coupé"], [true, false], s); y = jauge(y, "Taille des boutons", "btn", 0.7, 1.5, s); y = jauge(y, "Opacité des boutons", "opac", 0.15, 1.0, s); y = jauge(y, "Vibrations", "vib", 0.0, 1.0, s); if not app.jeu.titre: bouton(Rect2(s.x * 0.5, y - 32, 360, 56), "Placer les boutons", func(): hud.placer(); hud.edition = true, true, 22, {"f": true}); y += 76.0
		3: y = choix(y, "Sous-titres", "st", ["Oui", "Non"], [true, false], s); y = jauge(y, "Taille des sous-titres", "st_t", 0.8, 1.6, s); y = choix(y, "Fond des sous-titres", "contraste", ["Opaque", "Aucun"], [true, false], s); y = jauge(y, "Secousses", "secousse", 0.0, 1.0, s); y = jauge(y, "Intensité des éclairs", "flash", 0.1, 1.0, s); y = choix(y, "Ralentis", "ralenti", ["Oui", "Courts"], [true, false], s)
	_hmax = maxf(0.0, y + defil - s.y + 20.0); defil = minf(defil, _hmax); c.draw_rect(Rect2(0, 0, s.x, 158), Color(0.008, 0.011, 0.018, 0.97)); entete("Réglages", s); for k in 4: var r := Rect2(hud.marge.x + 104 + k * 210, 100, 200, 48); plaque(r, ongl == k); T(tf, r.get_center() + Vector2(0, 7), ON[k], 20, Color.WHITE if ongl == k else Color(0.7, 0.74, 0.8), 1); zone(r, func(): ongl = k; defil = 0.0)
	_larg = Rect2(0, 158, s.x, s.y)
# --- pause ---
func p_pause(s: Vector2) -> void:
	_hmax = 0.0; voile_fond(s, 0.68); var x := hud.marge.x + 80; T(tf, Vector2(x, 92), "Pause", 50, Color(0.95, 0.93, 0.88)); T(xf, Vector2(x, 124), app.jeu.but_texte(), 20, Color(0.6, 0.82, 1.0)); var y := 196.0
	for q in [["Reprendre", fermer], ["Compétences" + ("   %d" % Etat.s.points if Etat.s.points > 0 else ""), ouvrir.bind("comp")], ["Armures et artefacts", ouvrir.bind("tenue")], ["Combos", ouvrir.bind("combos")], ["Carte", ouvrir.bind("carte")], ["Commandes", ouvrir.bind("aide")], ["Réglages", ouvrir.bind("reglages")], ["Retour au titre", func(): demander("Quitter vers le titre ? La partie est sauvegardée.", "Quitter", func(): app.jeu.sauver_ici(); app.titre())]]: entree(Vector2(x, y), q[0], q[1], 29); y += 57.0
	x = s.x * 0.60; y = 180.0; for q in [["Niveau", "%d" % Etat.s.niv], ["Expérience", "%d / %d" % [Etat.s.xp, Etat.xp_pour(Etat.s.niv)]], ["Formes", "%d / 6" % Etat.s.formes], ["Éclats d'uru", "%d" % Etat.s.uru], ["Armure", Etat.ARMURES[Etat.s.armure][0]], ["Ennemis tombés", "%d" % Etat.s.tues], ["Défaites", "%d" % Etat.s.morts], ["Temps", duree(Etat.s.temps)], ["Difficulté", Etat.DIFF[Etat.s.diff]]]: T(xf, Vector2(x, y), q[0], 20, Color(0.62, 0.67, 0.73)); T(xf, Vector2(s.x - hud.marge.z - 60, y), q[1], 20, Color(0.93, 0.93, 0.9), 2); y += 42.0
func _reste(s: Vector2, t: String) -> void: T(tf, Vector2(s.x - hud.marge.z - 30, 66), t, 25, Color(1.0, 0.85, 0.55), 2)
func p_comp(s: Vector2) -> void:
	_hmax = 0.0; voile_fond(s, 0.85); entete("Compétences", s); _reste(s, "Points : %d" % Etat.s.points); var W := (s.x - hud.marge.x - hud.marge.z - 60) / 3.0; var pos := func(d: Array) -> Vector2: return Vector2(hud.marge.x + 30 + W * d[0] + W * (0.32 + 0.36 * d[1]), 172 + d[2] * 106)
	for b in 3: T(tf, Vector2(hud.marge.x + 30 + W * (b + 0.5), 122), ["Chair", "Foudre", "Esprit"][b], 24, [Color(1.0, 0.62, 0.5), Color(0.55, 0.8, 1.0), Color(0.6, 1.0, 0.8)][b], 1)
	for k in Etat.COMP: var d: Array = Etat.COMP[k]; if d[6] != "": var a: Vector2 = pos.call(Etat.COMP[d[6]]); var b: Vector2 = pos.call(d); c.draw_line(a + (b - a).normalized() * 36, b - (b - a).normalized() * 36, Color(0.5, 0.7, 0.95, (0.8 if int(Etat.s.comp.get(d[6], 0)) > 0 else 0.2) * _a), 2.5, true)
	var i := 0; for k in Etat.COMP:
		var d: Array = Etat.COMP[k]; var p: Vector2 = pos.call(d); var n := int(Etat.s.comp.get(k, 0)); var ouv: bool = d[6] == "" or int(Etat.s.comp.get(d[6], 0)) > 0; var col: Color = [Color(1.0, 0.5, 0.38), Color(0.4, 0.7, 1.0), Color(0.35, 0.95, 0.68)][d[0]]; c.draw_circle(p, 34, Color(0.03, 0.036, 0.05, 0.95 * _a)); if n > 0: c.draw_circle(p, 34, Color(col, 0.28 * _a))
		c.draw_arc(p, 34, 0, TAU, 48, Color(col, (1.0 if _sel == k else (0.75 if ouv else 0.2)) * _a), 4.0 if _sel == k else 2.0, true); hud._rune(p, 16, 20 + i, Color(col.lerp(Color.WHITE, 0.5), (1.0 if ouv else 0.3) * _a), 2.6, c); for q in int(d[5]): c.draw_circle(p + Vector2((q - (d[5] - 1) * 0.5) * 15, 46), 4.5, Color(col, _a) if q < n else Color(0.3, 0.33, 0.38, _a)); zone(Rect2(p - Vector2(44, 40), Vector2(88, 94)), func(): _sel = k); i += 1
	plaque(Rect2(hud.marge.x + 24, s.y - 128, s.x - hud.marge.x - hud.marge.z - 48, 108)); var x := hud.marge.x + 54; if _sel != "": var d: Array = Etat.COMP[_sel]; var n := int(Etat.s.comp.get(_sel, 0)); T(tf, Vector2(x, s.y - 84), "%s   %d/%d" % [d[3], n, d[5]], 26, Color(0.95, 0.93, 0.88)); T(xf, Vector2(x, s.y - 48), d[4], 20, Color(0.76, 0.8, 0.85)); var ok: bool = Etat.s.points > 0 and n < d[5] and (d[6] == "" or int(Etat.s.comp.get(d[6], 0)) > 0); bouton(Rect2(s.x - hud.marge.z - 270, s.y - 108, 220, 68), "Apprendre" if n < d[5] else "Complet", func(): if Etat.apprendre(_sel): Son.jouer("ui_niveau"), ok)
	else: T(xf, Vector2(x, s.y - 66), "Touche une rune pour la lire.", 21, Color(0.7, 0.74, 0.8))
func p_tenue(s: Vector2) -> void:
	voile_fond(s, 0.85); var w := (s.x - hud.marge.x - hud.marge.z - 100) * 0.5; var x := hud.marge.x + 40; var y := 150.0 - defil; T(tf, Vector2(x, y), "Armures", 25, Color(0.6, 0.82, 1.0)); T(tf, Vector2(x + w + 20, y), "Artefacts, trois à la fois", 25, Color(0.6, 0.82, 1.0)); y += 20; var y2 := y
	for a in Etat.ARMURES:
		var A: bool = Etat.s.armures.has(a); var r := Rect2(x, y, w, 84); plaque(r, Etat.s.armure == a); T(tf, r.position + Vector2(22, 36), Etat.ARMURES[a][0] if A else "Pas encore trouvée", 22, Color(0.95, 0.93, 0.88) if A else Color(0.5, 0.53, 0.58)); if A: T(xf, r.position + Vector2(22, 64), Etat.ARMURES[a][1], 16, Color(0.72, 0.76, 0.82)); zone(r, func(): Etat.s.armure = a; Etat.recalc(), {"f": true})
		y += 94
	for a in Etat.ARTE:
		var A: bool = Etat.s.arte.has(a); var r := Rect2(x + w + 20, y2, w, 70); plaque(r, Etat.s.equip.has(a), Color(1.0, 0.8, 0.45)); T(tf, r.position + Vector2(22, 32), Etat.ARTE[a][0] if A else "Pas encore trouvé", 20, Color(0.95, 0.93, 0.88) if A else Color(0.5, 0.53, 0.58)); if A: T(xf, r.position + Vector2(22, 56), Etat.ARTE[a][1], 16, Color(0.72, 0.76, 0.82)); zone(r, func(): _porter(a), {"f": true})
		y2 += 80
	_hmax = maxf(0.0, maxf(y, y2) + defil - s.y + 10); c.draw_rect(Rect2(0, 0, s.x, 98), Color(0.008, 0.011, 0.018, 0.97)); entete("Armures et artefacts", s)
func _porter(a: String) -> void:
	if Etat.s.equip.has(a): Etat.s.equip.erase(a)
	else:
		if Etat.s.equip.size() >= 3: Etat.s.equip.pop_front()
		Etat.s.equip.append(a)
	Etat.recalc()
func p_forge(s: Vector2) -> void:
	_hmax = 0.0; voile_fond(s, 0.85); entete("Forge", s); _reste(s, "Éclats d'uru : %d" % Etat.s.uru); var y := 150.0; for q in [["poids", "Poids", "Coups de marteau +8 % par rang."], ["foudre", "Foudre", "Pouvoirs +6 % par rang."], ["retour", "Mémoire", "Il revient plus vite et frappe plus fort au retour."]]:
		var n := int(Etat.s.marteau[q[0]]); var r := Rect2(hud.marge.x + 104, y, s.x - 208 - hud.marge.x - hud.marge.z, 120); plaque(r); T(tf, r.position + Vector2(30, 48), q[1], 29, Color(0.95, 0.93, 0.88)); T(xf, r.position + Vector2(30, 84), q[2], 20, Color(0.74, 0.78, 0.84)); for k in 5: hud._rune(Vector2(r.end.x - 560 + k * 42, y + 60), 14, k + 3, Color(1.0, 0.78, 0.42, _a) if k < n else Color(0.33, 0.36, 0.4, _a), 2.6, c)
		bouton(Rect2(r.end.x - 290, y + 26, 262, 68), "Complet" if n >= 5 else "Forger   %d uru" % (2 + n * 2), func(): if Etat.forger(q[0]): Son.jouer("matiere"); Etat.sauver(), n < 5 and Etat.s.uru >= 2 + n * 2, 21); y += 142.0
func p_combos(s: Vector2) -> void:
	_hmax = 0.0; voile_fond(s, 0.85); entete("Combos", s); T(xf, Vector2(hud.marge.x + 104, 122), "Choisis ce que déclenche l'attaque lourde, selon ce qui la précède.", 20, Color(0.72, 0.76, 0.82)); var K: Array = Thor.COMBOS.keys(); for q in [[2, "Légère, lourde"], [1, "Légère, légère, lourde"], [0, "Trois légères, lourde"], [3, "Lourde, lourde"]]:
		var k: int = q[0]; var y: float = 160.0 + [2, 1, 0, 3][k] * 128; T(tf, Vector2(hud.marge.x + 60, y + 34), q[1], 23, Color(0.95, 0.93, 0.88)); var w := (s.x - hud.marge.x - hud.marge.z - 440) / K.size(); for m in K.size(): var r := Rect2(hud.marge.x + 380 + m * w, y, w - 8, 62); var on: bool = Etat.r.combos[k] == K[m]; plaque(r, on); T(xf, r.get_center() + Vector2(0, 6), Thor.COMBOS[K[m]], 16, Color.WHITE if on else Color(0.66, 0.7, 0.76), 1); zone(r, func(): Etat.r.combos[k] = K[m]; Etat.regler())
const AIDE := [["Joystick à gauche", "Marcher, courir. Pousser au-delà du bord : sprint."], ["Glisser à droite", "Tourner la caméra, même en gardant un bouton."], ["Attaque lourde gardée", "Charge le coup. Relâche pour frapper le sol."], ["Mjöllnir", "Une pression le lance. Une autre le rappelle : il traverse tout au retour."], ["Saut, deux fois", "Second saut. L'aile fait décoller."], ["En vol", "Saut pour monter, aile pour descendre, course pour passer le mur du son. Lourde : redescendre en éclair."], ["Parade", "Au dernier instant, elle renvoie le coup et ouvre l'ennemi."], ["Main", "Le bouton change selon la situation : exécuter, saisir, ouvrir, prier."], ["Un ennemi saisi", "Légère : frapper. Lourde : projeter. Aile : s'envoler avec lui."], ["Pouvoirs", "Une pression lance. Garder le doigt ouvre la roue."], ["Six points", "La roue des formes, disponible dès la seconde."], ["Éclair cerclé", "L'ultime, quand le cercle est plein."]]
const CREDITS := [["Direction", "Julien"], ["Jeu, modèles, animations, musiques", "Conçus pour THOR avec Claude, Blender et Godot Engine"], ["Voix", "Voix de synthèse, produites avec Supertonic 2 (Supertone Inc.), puis retravaillées"], ["Orchestre", "VSCO 2 Community Edition et Versilian Community Sample Library, Versilian Studios (CC0)"], ["Doublure du chœur", "FluidR3 GM, Frank Wen et Toby Smithe (licence MIT)"], ["Bruitages", "OpenGameArt, archive.org, iNaturalist et aporee (CC0 ou domaine public)"], ["Polices", "Cinzel et Inter (SIL Open Font License 1.1)"], ["Moteur", "Godot Engine (licence MIT)"]]
const MIT := "FluidR3 GM : copyright (c) 2000-2002, 2008 Frank Wen, (c) 2008 Toby Smithe. Supertonic : copyright (c) 2025 Supertone Inc."
func p_credits(s: Vector2) -> void:
	voile_fond(s, 0.88); var x := hud.marge.x + 104; var y := 140.0 - defil; for q in CREDITS: T(tf, Vector2(x, y), q[0], 23, Color(0.62, 0.84, 1.0)); y += 30.0; T(xf, Vector2(x, y), q[1], 20, Color(0.88, 0.89, 0.9)); y += 48.0
	var l := s.x - x - hud.marge.z - 90.0; var gris := Color(0.62, 0.65, 0.7, _a); y += 16.0
	for q in [MIT, Engine.get_license_text()]: c.draw_multiline_string(xf, Vector2(x, y), q, HORIZONTAL_ALIGNMENT_LEFT, l, 16, -1, gris); y += xf.get_multiline_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, l, 16).y + 24.0
	_hmax = maxf(0.0, y + defil - s.y); c.draw_rect(Rect2(0, 0, s.x, 98), Color(0.008, 0.011, 0.018, 0.97)); entete("Crédits", s)
func p_aide(s: Vector2) -> void:
	voile_fond(s, 0.85); var y := 140.0 - defil; for q in AIDE: T(tf, Vector2(hud.marge.x + 104, y), q[0], 23, Color(0.62, 0.84, 1.0)); T(xf, Vector2(hud.marge.x + 470, y), q[1], 20, Color(0.88, 0.89, 0.9)); y += 50.0
	_hmax = maxf(0.0, y + defil - s.y); c.draw_rect(Rect2(0, 0, s.x, 98), Color(0.008, 0.011, 0.018, 0.97)); entete("Commandes", s)
# --- carte et voyage ---
const NA := {"monde:autel0": "Le temple effondré", "monde:autel1": "Porte du Veilleur", "monde:autel2": "Lisière des pendus", "monde:autel3": "Clairière de la Mère", "monde:autel4": "Pied d'Yggdrasil", "monde:autel5": "Col des géants", "monde:autel6": "Cirque de Hrungnir", "monde:autel7": "Route des morts", "monde:autel8": "Grève de Naglfar"}
func _autels() -> Array:
	var L := []; for a in Etat.s.autels: var q: PackedStringArray = str(a).split(":"); L.append([a, q[0], q[1], NA.get(a, {"racines": "Profondeurs d'Yggdrasil", "vide": "Vide primordial", "sanctuaire": "Sanctuaire"}.get(q[0], q[0]))])
	if Etat.s.fini or Etat.s.libre: for m in [["monde", "autel4", "Pied d'Yggdrasil"], ["racines", "", "Profondeurs d'Yggdrasil"], ["vide", "", "Vide primordial"], ["sanctuaire", "", "Sanctuaire de la création"]]: if m[0] != app.jeu.monde.nom: L.append(["", m[0], m[1], m[2]])
	return L
func p_voyage(s: Vector2) -> void:
	voile_fond(s, 0.82); var y := 130.0 - defil
	for q in _vues:
		var r := Rect2(hud.marge.x + 104, y, minf(760, s.x - 240), 66); plaque(r, _presse(r)); T(tf, r.position + Vector2(28, 43), q[3], 24, Color(0.95, 0.93, 0.88)); if q[1] != app.jeu.monde.nom: T(xf, Vector2(r.end.x - 24, y + 42), "Loin d'ici", 17, Color(0.6, 0.8, 1.0), 2)
		zone(r, func(): fermer(); app.jeu.voyager(q[1], q[2]), {"f": true}); y += 76.0
	_hmax = maxf(0.0, y + defil - s.y + 10); c.draw_rect(Rect2(0, 0, s.x, 98), Color(0.008, 0.011, 0.018, 0.97)); entete("Voyager", s)
var _img := {}
func p_carte(s: Vector2) -> void:
	_hmax = 0.0; voile_fond(s, 0.9); entete("Carte", s); var m: Monde = app.jeu.monde; if not _img.has(m.nom): _img[m.nom] = m.vignette(256)
	var R := Rect2(s.x * 0.5 - 300, 100, s.y - 120, s.y - 120); R.position.x = s.x * 0.5 - R.size.x * 0.5; c.draw_texture_rect(_img[m.nom], R, false, Color(1, 1, 1, _a)); var L := m.N * m.cell; var P := func(p: Vector3) -> Vector2: return R.position + Vector2(p.x / L + 0.5, p.z / L + 0.5) * R.size
	for id in app.jeu.marques:
		var q: Dictionary = app.jeu.marques[id]; if q.g in ["coffre", "corbeau", "tombe"] and q.p.distance_to(app.jeu.thor.global_position) > 160.0 + 160.0 * Etat.bonus("vue"): continue
		var o: Vector2 = P.call(q.p); var r := 8.0 if q.g in ["obj", "boss"] else 5.0; c.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -r), o + Vector2(r, 0), o + Vector2(0, r), o + Vector2(-r, 0)]), Color(q.c, _a)); if q.g == "obj": c.draw_arc(o, 13 + 3 * sin(_t * 4), 0, TAU, 24, Color(q.c, 0.8 * _a), 2, true)
	var t: Thor = app.jeu.thor; var o: Vector2 = P.call(t.global_position); var d := Vector2(sin(t.lac), cos(t.lac)); var n := d.orthogonal(); c.draw_colored_polygon(PackedVector2Array([o + d * 15, o - d * 8 + n * 9, o - d * 4, o - d * 8 - n * 9]), Color(0.98, 0.98, 1.0, _a)); var x := R.end.x + 40; var y := 150.0
	for q in [["Objectif", Color(1.0, 0.6, 0.3)], ["Autel", Color(0.45, 0.7, 1.0)], ["Grand ennemi", Color(1.0, 0.2, 0.2)], ["Secret proche", Color(0.9, 0.8, 0.5)]]: c.draw_circle(Vector2(x, y - 6), 6, Color(q[1], _a)); T(xf, Vector2(x + 20, y), q[0], 18, Color(0.8, 0.83, 0.87)); y += 34
	if m.nom == "monde":
		for z in [["Asgard", 0, 760], ["Forêt des pendus", -650, 180], ["Géants", 640, -480], ["Morts", -560, -880], ["Yggdrasil", -40, 60]]: var lp: Vector2 = P.call(Vector3(z[1], 0, z[2])) + Vector2(0, -18); for dq in [Vector2(2, 2), Vector2(-2, 1), Vector2(1, -2), Vector2.ZERO]: T(tf, lp + dq, z[0], 23, Color(0, 0, 0, 0.75) if dq != Vector2.ZERO else Color(0.98, 0.96, 0.9), 1)
