class_name Hud extends CanvasLayer
## Tout ce qu'on touche et tout ce qu'on lit en jeu. Dessiné à la main, multipoint, déplaçable.
const B0 := { # x, y depuis le bord (négatif : droite / bas), rayon
	"leg": [-158, -150, 68], "lourd": [-312, -104, 54], "marteau": [-282, -244, 56], "saut": [-112, -312, 52], "esquive": [-436, -88, 46], "parade": [-232, -376, 44], "pa": [-408, -218, 48], "pb": [-372, -344, 48], "vol": [-96, -432, 42], "ulti": [-216, -492, 46], "inter": [-540, -196, 48], "verrou": [-534, -84, 34], "forme": [92, -500, 44], "sprint": [92, -386, 38], "pause": [-52, 52, 30]}
const NOMB := {"leg": "Attaque légère", "lourd": "Attaque lourde", "marteau": "Mjöllnir", "saut": "Saut, monter", "esquive": "Esquive", "parade": "Parade", "pa": "Pouvoir 1", "pb": "Pouvoir 2", "vol": "Envol, descendre", "ulti": "Ultime", "inter": "Action", "verrou": "Verrouillage", "forme": "Formes", "sprint": "Course", "pause": "Pause"}
var j: Jeu; var c: Toile; var menu: Menu; var ec: ColorRect; var ms: ShaderMaterial; var titre_f: Font; var texte_f: Font; var cache_ := false; var edition := false
var _doigts := {}; var _joy := -1; var _jo := Vector2.ZERO; var _jp := Vector2.ZERO; var _cam := -1; var _pos := {}; var _pr := {}; var _bandes := 0.0; var _bb := 0.0; var _noir := 0.0; var _nb := 0.0; var _nv := 1.0; var _fl := Color(0, 0, 0, 0); var _fd := 1.0; var _bl := 0.0; var _voiles := {}
var _st := ""; var _sq := ""; var _std := 0.0; var _toasts: Array[Dictionary] = []; var _msg := {}; var _lieu := ""; var _ld := 0.0; var _obj := ""; var _od := 0.0; var _boss: Boss = null; var _bv := 1.0; var _bt := ""; var _btd := 0.0; var _tn := ""; var _tnd := 0.0; var _sv := 0.0; var _gen := -1.0; var _con := []; var _cd := 0.0; var _chap := 0; var _chd := 0.0; var _def := 0.0; var _vr := 1.0; var _fr := 1.0; var _t := 0.0
var roue := ""; var _rs := -1; var _rt := 0.0; var _ro := -1; var _rf := 0; var _rl: Array = []; var _rc := Vector2.ZERO; var marge := Vector4.ZERO; var fps_ := 0.0; var _ed := ""; var _pinch := 0.0; var montre := {}
class Toile extends Control:
	var h: Hud
	func _draw() -> void: h.dessiner()
func _ready() -> void:
	layer = 5; process_mode = Node.PROCESS_MODE_ALWAYS; titre_f = load("res://polices/Cinzel.ttf"); texte_f = load("res://polices/Inter.ttf"); var l := CanvasLayer.new(); l.layer = 2; add_child(l); ec = ColorRect.new(); ec.set_anchors_preset(Control.PRESET_FULL_RECT); ec.mouse_filter = Control.MOUSE_FILTER_IGNORE; ms = ShaderMaterial.new(); ms.shader = load("res://shaders/ecran.gdshader"); ec.material = ms; ec.visible = false; l.add_child(ec)
	c = Toile.new(); c.h = self; c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(c); get_viewport().size_changed.connect(placer); placer()
func taille() -> Vector2: return c.get_viewport_rect().size
func placer() -> void:
	var s := taille(); var w := Vector2(DisplayServer.window_get_size()); var sa := DisplayServer.get_display_safe_area(); marge = Vector4(14, 10, 14, 10); if OS.has_feature("mobile") and w.x > 0: var k := s.x / w.x; marge = Vector4(maxf(14.0, sa.position.x * k), maxf(10.0, sa.position.y * k), maxf(14.0, (w.x - sa.end.x) * k), maxf(10.0, (w.y - sa.end.y) * k))
	for id in B0: _pos[id] = _place(id)
func _place(id: String) -> Vector3:
	var s := taille(); var b: Array = Etat.r.pos.get(id, B0[id]); var x: float = b[0]; var y: float = b[1]; return Vector3(x + marge.x if x >= 0 else s.x + x - marge.z + 14.0, y + marge.y if y >= 0 else s.y + y - marge.w + 10.0, b[2] * Etat.r.btn)
func visible_(id: String) -> bool:
	if edition: return true
	if j == null or j.thor == null: return false
	var t := j.thor; match id:
		"inter": return not j.contexte.is_empty()
		"vol": return not j.sans_vol()
		"ulti": return Etat.s.chap != 1 or Etat.s.formes > 1 or Etat.s.libre or t.ulti >= 100.0
		"forme": return Etat.s.formes > 1
		"pa", "pb", "leg", "lourd", "parade": return Etat.s.etape != "reveil" and Etat.s.etape != "marteau"
		"verrou": return t.cam.cible != null or t.cible_vue != null
	return true
# --- doigts ---
func _input(e: InputEvent) -> void:
	if j == null or j.titre or not j.pret or cache_ and not edition: return
	if e is InputEventScreenTouch: _touche(e.index, e.position, e.pressed)
	elif e is InputEventScreenDrag: _glisse(e.index, e.position, e.relative)
	elif e is InputEventKey and not e.echo: _clavier(e)
func _bouton(p: Vector2) -> String:
	var b := ""; var bd := 1e9
	for id in _pos: if visible_(id): var q: Vector3 = _pos[id]; var d := p.distance_to(Vector2(q.x, q.y)) / q.z; if d < 1.22 and d < bd: bd = d; b = id
	return b
func _touche(n: int, p: Vector2, bas: bool) -> void:
	if edition: _editer(n, p, bas); return
	if bas:
		if j.film.actif: j.film.passer(); return
		var b := _bouton(p); if b != "": _doigts[n] = b; _pr[b] = 1.0; _appuyer(b, n, p); return
		if p.x < taille().x * 0.42 and p.y > taille().y * 0.25 and _joy < 0: _joy = n; _jo = p; _jp = p
		elif _cam < 0: _cam = n
	else:
		if n == _joy: _joy = -1; if j.thor: j.thor.stick = Vector2.ZERO
		if n == _cam: _cam = -1
		if _doigts.has(n): var b: String = _doigts[n]; _doigts.erase(n); _lacher(b, n)
func _appuyer(b: String, n: int, p: Vector2) -> void:
	Etat.vib(12, 0.2); match b:
		"pa", "pb", "forme": _ro = n; _rt = 0.0; _rc = p; roue = ""; montre["r"] = b
		"pause": menu.pause()
		"vol":
			if j.thor.etat == Thor.VOL: j.thor.tenu["descendre"] = true
			else: j.thor.appui("vol")
		"verrou": j.cam.cible = null if j.cam.cible else j.thor.cible_vue; Son.jouer("ui_glisse")
		_: j.thor.appui(b)
func _lacher(b: String, n: int) -> void:
	match b:
		"pa", "pb", "forme":
			if n == _ro:
				if roue == "":
					if b == "forme": _ouvrir_roue("forme"); montre["fixe"] = true
					else: j.thor.pv.lancer(0 if b == "pa" else 1)
				else: _fermer_roue(true)
				_ro = -1
		"pause", "verrou": pass
		"vol": j.thor.tenu.erase("descendre")
		_: j.thor.relache(b)
func _glisse(n: int, p: Vector2, r: Vector2) -> void:
	if edition: _editer_g(n, p, r); return
	if n == _joy:
		_jp = p; var v := (p - _jo) / 92.0; var l := v.length(); if l > 1.0: _jo = _jo.lerp(p - v / l * 92.0, 0.35); if l > 1.55 and v.y < 0.0: j.thor.sprint = true
		j.thor.stick = v.limit_length(1.0) if l > 0.12 else Vector2.ZERO
	elif n == _cam: j.cam.tourner(r)
	elif n == _ro and roue != "": _viser_roue(p)
	elif _doigts.has(n) and not _doigts[n] in ["pa", "pb", "forme", "pause"] and roue == "": j.cam.tourner(r * 0.8) # on garde la caméra en gardant le bouton
func _clavier(e: InputEventKey) -> void: # pour les essais au bureau
	var m := {KEY_J: "leg", KEY_K: "lourd", KEY_L: "marteau", KEY_SPACE: "saut", KEY_SHIFT: "esquive", KEY_I: "parade", KEY_E: "inter", KEY_U: "ulti", KEY_F: "vol", KEY_R: "sprint"}
	if m.has(e.keycode) and j.thor:
		if e.pressed: j.thor.appui(m[e.keycode])
		else: j.thor.relache(m[e.keycode])
	if e.pressed and e.keycode == KEY_ESCAPE: menu.pause()
	if e.pressed and e.keycode >= KEY_1 and e.keycode <= KEY_6 and j.thor: j.thor.transformer(e.keycode - KEY_0)
	var s := Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))); if _joy < 0 and j.thor: j.thor.stick = s.limit_length(1.0)
# --- roues ---
func _ouvrir_roue(g: String) -> void:
	roue = g; _rs = -1; var pv := j.thor.pv; Son.jouer("ui_glisse"); if g == "forme": _rl = range(1, int(Etat.s.formes) + 1)
	else: if j.thor.forme == 6 and _rf == 0: _rf = 6
	if g != "forme": _rl = pv.liste() if j.thor.forme != 6 else Pouvoirs.P.keys().filter(func(k): return Pouvoirs.P[k][1] == _rf); if j.thor.forme > 1 and j.thor.forme < 6: _rl.append("eclair")
func _fermer_roue(ok: bool) -> void:
	var g := roue; roue = ""; montre.erase("fixe"); if not ok or _rs < 0 or _rs >= _rl.size(): return
	if g == "forme": j.thor.transformer(int(_rl[_rs]), Etat.fait("vu_forme%d" % int(_rl[_rs])))
	else: var n := 0 if g == "pa" else 1; j.thor.pv.choisir(n, _rl[_rs]); j.thor.pv.lancer(n)
func _viser_roue(p: Vector2) -> void:
	var o := taille() * 0.5; var v := p - o; if montre.get("r", "") != "" and not montre.get("fixe", false): v = p - _rc
	var l := v.length(); var ex := _rs; if j.thor.forme == 6 and roue != "forme" and l > 26.0 and l < 74.0: # couronne intérieure : de quelle forme vient le pouvoir
		var f := posmod(roundi((v.angle() + PI * 0.5) / TAU * 6.0), 6) + 1; if f != _rf: _rf = f; _ouvrir_roue(roue)
		_rs = -1; return
	_rs = -1 if l < (34.0 if j.thor.forme != 6 or roue == "forme" else 80.0) else posmod(roundi((v.angle() + PI * 0.5) / TAU * _rl.size()), _rl.size()); if _rs != ex and _rs >= 0: Son.jouer("ui_choix", null, -8.0); Etat.vib(10, 0.2)
# --- édition des boutons ---
func _editer(n: int, p: Vector2, bas: bool) -> void:
	if bas:
		if p.y < 70.0 and absf(p.x - taille().x * 0.5) < 330.0:
			if p.x < taille().x * 0.5 - 110.0: Etat.r.pos = {}; placer()
			elif p.x > taille().x * 0.5 + 110.0: edition = false; Etat.regler(); menu.revenir()
			return
		if _doigts.size() > 0: _doigts[n] = ""; return # second doigt, où qu'il soit : il règle la taille du bouton tenu
		var b := _bouton(p); if b != "": _doigts[n] = b; _ed = b
	else:
		var tenu: bool = _doigts.get(n, "") != ""; _doigts.erase(n); if tenu: _doigts.clear()
func _editer_g(n: int, p: Vector2, r: Vector2) -> void:
	if _doigts.get(n, "?") == "" and _ed != "": var b: Array = (Etat.r.pos.get(_ed, B0[_ed]) as Array).duplicate(); b[2] = clampf(b[2] + (r.x - r.y) * 0.12, 26.0, 96.0); Etat.r.pos[_ed] = b; placer(); return
	if not _doigts.has(n): return
	var id: String = _doigts[n]; var s := taille(); var q: Vector3 = _pos[id]; var x := q.x + r.x; var y := q.y + r.y; var b := [0.0, 0.0, Etat.r.pos.get(id, B0[id])[2]]; b[0] = x - marge.x if x < s.x * 0.5 else minf(-1.0, x - s.x + marge.z - 14.0); b[1] = y - marge.y if y < s.y * 0.5 else minf(-1.0, y - s.y + marge.w - 10.0); Etat.r.pos[id] = b; placer(); var _p := p
# --- messages ---
func flash(col: Color, d: float) -> void: _fl = Color(col.r, col.g, col.b, 0.85 * Etat.r.flash); _fd = d
func blesse(d: float) -> void: _bl = minf(1.0, _bl + 0.25 + d * 0.012)
func voile(n: String, f: float, d: float) -> void: _voiles[n] = [f, d, d]
func bandes(b: bool) -> void: _bb = 1.0 if b else 0.0; if b: _doigts.clear(); _joy = -1; _cam = -1; roue = ""
func noir(a: float, d: float) -> void: _nb = a; _nv = 1.0 / maxf(d, 0.001); if d <= 0.0: _noir = a
func texte_noir(t: String) -> void: _tn = t; _tnd = 0.0
func sous_titre(id: String, d: float) -> void: var q: Dictionary = Son.Etat_textes().get(id, {}); _st = q.get("texte", ""); _sq = {"VOLVA": "La Völva", "THOR": "Thor", "HEIMDALL": "Heimdall", "MERE": "La Mère", "HRUNGNIR": "Hrungnir", "ODIN": "Odin", "HEL": "Hel", "REGARD": "???" if Etat.s.chap < 6 else "Celui Qui Regarde"}.get(q.get("qui", ""), ""); _std = d + 0.3
func toast(t: String) -> void: _toasts.append({"t": t, "v": 0.0}); if _toasts.size() > 3: _toasts.pop_front()
func message(a: String, b: String) -> void: _msg = {"a": a, "b": b, "v": 0.0}
func conseil(id: String, t: String) -> void: if not Etat.fait("con_" + id): Etat.noter("con_" + id); _con = [id, t]; _cd = 9.0
func lieu(n: String) -> void: if n != _lieu: _lieu = n; _ld = 4.5
func objectif(t: String) -> void: if t != _obj: _obj = t; _od = 7.0
func titre_boss(n: String) -> void: _bt = n; _btd = 4.2
func titre_chapitre(n: int) -> void: _chap = n; _chd = 5.5
func boss(b: Boss) -> void: _boss = b; _bv = 1.0
func phase(_b: Boss) -> void: Etat.vib(300, 0.8)
func forme(f: int) -> void: toast(Etat.NOMS_F[f])
func sauve() -> void: _sv = 2.0
func defaite() -> void: _def = 3.4; Son.jouer("ui_mort")
func generique() -> void: _gen = 0.0
func ouvrir(p: String) -> void: menu.ouvrir_jeu(p)
func _process(dt0: float) -> void:
	var dt := dt0 / maxf(Engine.time_scale, 0.05); _t += dt; if j == null: return
	fps_ = lerpf(fps_, 1.0 / maxf(dt, 0.001), 0.05); _bandes = move_toward(_bandes, _bb, dt * 2.5); _noir = move_toward(_noir, _nb, dt * _nv); _fl.a = maxf(0.0, _fl.a - dt / maxf(_fd, 0.05)); _bl = maxf(0.0, _bl - dt * 0.9); _std -= dt; _ld -= dt; _od -= dt; _btd -= dt; _chd -= dt; _sv -= dt; _cd -= dt; _def -= dt; _tnd += dt; if _gen >= 0.0: _gen += dt; if _gen > 25.0: _gen = -1.0
	for k in _pr: _pr[k] = 1.0 if k in _doigts.values() else maxf(0.0, _pr[k] - dt * 5.0)
	for q in _toasts.duplicate(): q.v += dt; if q.v > 3.6: _toasts.erase(q)
	if not _msg.is_empty(): _msg.v += dt; if _msg.v > 5.0: _msg = {}
	if _ro >= 0 and roue == "": _rt += dt; if _rt > 0.20: _ouvrir_roue(montre.r)
	if roue != "" and not j.pause: j.ralenti(0.12, 0.06)
	if j.thor: var t := j.thor; _vr = lerpf(_vr, t.vie / Etat.vie_max(), 1.0 - exp(-dt * 6.0)); _fr = lerpf(_fr, t.foudre / Etat.foudre_max(), 1.0 - exp(-dt * 9.0))
	if _boss and is_instance_valid(_boss): _bv = lerpf(_bv, _boss.vie / _boss.vie_max, 1.0 - exp(-dt * 4.0))
	var u := {"radial": 0.0, "gris": 0.0, "aber": 0.0}
	for k in _voiles.keys():
		var q: Array = _voiles[k]; q[1] -= dt; if q[1] <= 0.0: _voiles.erase(k)
		else: u[k] = q[0] * minf(1.0, minf(q[1] * 3.0, (q[2] - q[1]) * 6.0 + 0.2))
	if j.thor and j.thor.vie < Etat.vie_max() * 0.25 and j.thor.vie > 0.0: u.gris = maxf(u.gris, 0.45)
	if j.thor and j.thor.etat == Thor.VOL and j.thor.velocity.length() > 50.0 and Etat.r.qualite > 1: u.radial = maxf(u.radial, 0.02)
	ec.visible = u.radial > 0.002 or u.gris > 0.01 or u.aber > 0.002; if ec.visible: for k in u: ms.set_shader_parameter(k, u[k])
	c.queue_redraw()

# --- dessin ---
func _tx(f: Font, p: Vector2, t: String, s: int, col: Color, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	if al == HORIZONTAL_ALIGNMENT_CENTER and w < 0: w = 1400.0; p.x -= 700.0
	elif al == HORIZONTAL_ALIGNMENT_RIGHT and w < 0: w = 900.0; p.x -= 900.0
	c.draw_string_outline(f, p, t, al, w, s, 5, Color(0, 0, 0, col.a * 0.65)); c.draw_string(f, p, t, al, w, s, col)
func _multi(f: Font, p: Vector2, t: String, w: float, s: int, col: Color) -> void: c.draw_multiline_string_outline(f, p - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_CENTER, w, s, -1, 5, Color(0, 0, 0, col.a * 0.7)); c.draw_multiline_string(f, p - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_CENTER, w, s, -1, col)
func dessiner() -> void:
	var s := taille(); if _bl > 0.01 or _def > 0.0: _vignette(s, Color(0.35, 0.0, 0.01, maxf(_bl * 0.75, clampf(3.4 - _def, 0.0, 1.0) * float(_def > 0.0))))
	if j and j.pret and not j.titre and j.thor and not cache_: if _bandes < 0.5: _jeu(s)
	if edition: _dessin_edition(s)
	if _bandes > 0.01: var h := 62.0 * smoothstep(0.0, 1.0, _bandes); c.draw_rect(Rect2(0, 0, s.x, h), Color.BLACK); c.draw_rect(Rect2(0, s.y - h, s.x, h), Color.BLACK); if _bandes > 0.9 and not j.film.insaut and _noir < 0.5: _tx(texte_f, Vector2(s.x - marge.z - 10, 40), "Toucher pour passer", 17, Color(0.7, 0.72, 0.75, 0.55), HORIZONTAL_ALIGNMENT_RIGHT)
	if _fl.a > 0.004: c.draw_rect(Rect2(Vector2.ZERO, s), _fl)
	if _noir > 0.002: c.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, _noir))
	if _tn != "": _tx(titre_f, Vector2(s.x * 0.5, s.y * 0.5), _tn, 34, Color(0.86, 0.84, 0.78, smoothstep(0.0, 0.9, _tnd)), HORIZONTAL_ALIGNMENT_CENTER)
	if _gen >= 0.0: _generique(s)
	if _btd > 0.0: var a := clampf(minf(_btd, (4.2 - _btd) * 1.6), 0.0, 1.0); _tx(titre_f, Vector2(s.x * 0.5, s.y * 0.80), _bt, 46, Color(0.95, 0.90, 0.82, a), HORIZONTAL_ALIGNMENT_CENTER); _filet(Vector2(s.x * 0.5, s.y * 0.83), 300.0 * smoothstep(0.0, 1.0, (4.2 - _btd)), Color(0.9, 0.3, 0.25, a))
	if _chd > 0.0 and _bandes < 0.5: var a := clampf(minf(_chd, (5.5 - _chd) * 1.2), 0.0, 1.0); _tx(titre_f, Vector2(s.x * 0.5, s.y * 0.30), "Chapitre %s" % ["", "I", "II", "III", "IV", "V", "VI", "VII"][_chap], 24, Color(0.75, 0.78, 0.82, a), HORIZONTAL_ALIGNMENT_CENTER); _tx(titre_f, Vector2(s.x * 0.5, s.y * 0.385), Jeu.CHAP[_chap], 46, Color(0.95, 0.92, 0.86, a), HORIZONTAL_ALIGNMENT_CENTER); _filet(Vector2(s.x * 0.5, s.y * 0.42), 260.0 * smoothstep(0.0, 1.0, 5.5 - _chd), Color(0.5, 0.75, 1.0, a))
	if Etat.r.st and _std > 0.0 and _st != "":
		var a := clampf(_std * 3.0, 0.0, 1.0); var ty := int(25 * Etat.r.st_t); _tx(titre_f, Vector2(s.x * 0.5, s.y - 104 - (ty - 25)), _sq, int(17 * Etat.r.st_t), Color(0.62, 0.78, 0.95, a), HORIZONTAL_ALIGNMENT_CENTER); if Etat.r.contraste: var w := texte_f.get_string_size(_st, HORIZONTAL_ALIGNMENT_LEFT, -1, ty).x; c.draw_rect(Rect2(s.x * 0.5 - w * 0.5 - 16, s.y - 98, w + 32, 40), Color(0, 0, 0, 0.75 * a))
		_multi(texte_f, Vector2(s.x * 0.5, s.y - 72), _st, 860, ty, Color(0.96, 0.96, 0.95, a))
	if _def > 0.0: var a := clampf((3.4 - _def) * 0.9, 0.0, 1.0); _tx(titre_f, Vector2(s.x * 0.5, s.y * 0.5), "TU TOMBES", 64, Color(0.92, 0.88, 0.84, a), HORIZONTAL_ALIGNMENT_CENTER)
func _filet(p: Vector2, w: float, col: Color) -> void: c.draw_polyline_colors(PackedVector2Array([p - Vector2(w, 0), p, p + Vector2(w, 0)]), PackedColorArray([Color(col, 0), col, Color(col, 0)]), 2.0, true)
func _vignette(s: Vector2, col: Color) -> void:
	var o := Color(col, 0); var m := s * 0.5; var a := PackedVector2Array(); var n := 32; for k in n + 1: var t := k * TAU / n; a.append(Vector2(cos(t), sin(t)))
	for k in n: c.draw_polygon(PackedVector2Array([m + a[k] * m * 0.86, m + a[k + 1] * m * 0.86, m + a[k + 1] * m * 1.6, m + a[k] * m * 1.6]), PackedColorArray([o, o, col, col]))
func _jauge(p: Vector2, w: float, h: float, v: float, vr: float, col: Color) -> void: # biseautée, usée au bout
	var f := func(x: float) -> PackedVector2Array: return PackedVector2Array([p, p + Vector2(w * x, 0), p + Vector2(maxf(0.0, w * x - h * 0.8), h), p + Vector2(h * 0.4, h)])
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-3, -3), p + Vector2(w + 5, -3), p + Vector2(w - h * 0.8 + 1, h + 3), p + Vector2(h * 0.4 - 3, h + 3)]), Color(0.01, 0.012, 0.018, 0.62)); if vr > v + 0.004 and w * vr > h * 1.6: c.draw_colored_polygon(f.call(clampf(vr, 0.02, 1.0)), Color(0.85, 0.8, 0.7, 0.75))
	if w * v > h * 1.6: var g: PackedVector2Array = f.call(clampf(v, 0.02, 1.0)); c.draw_polygon(g, PackedColorArray([col.darkened(0.35), col, col.darkened(0.15), col.darkened(0.5)])); c.draw_line(g[0] + Vector2(1, 1.5), g[1] + Vector2(-2, 1.5), Color(1, 1, 1, 0.28), 1.5)
func _jeu(s: Vector2) -> void:
	var t := j.thor; var fc := t.couleur(); var x := marge.x + 18; var y := marge.y + 18
	_jauge(Vector2(x, y), 330, 15, t.vie / Etat.vie_max(), _vr, Color(0.72, 0.13, 0.11)); _jauge(Vector2(x + 6, y + 25), 258, 9, t.foudre / Etat.foudre_max(), 0.0, fc.lerp(Color(0.3, 0.6, 1.0), 0.25)); _tx(texte_f, Vector2(x + 6, y + 58), "%s   ·   niveau %d" % [Etat.NOMS_F[t.forme], Etat.s.niv], 18, Color(fc.lerp(Color.WHITE, 0.62), 0.95))
	if _od > 0.0 or j._combat < 0.0: var a := 1.0 if _od > 0.0 else 0.62; _tx(texte_f, Vector2(x + 6, y + 84), _obj, 19, Color(0.93, 0.92, 0.88, a))
	if _cd > 0.0 and _con.size(): var cc := Color(0.65, 0.82, 1.0, clampf(_cd, 0, 1)); c.draw_multiline_string_outline(texte_f, Vector2(x + 6, y + 112), _con[1], HORIZONTAL_ALIGNMENT_LEFT, 430, 18, 2, 5, Color(0, 0, 0, cc.a * 0.6)); c.draw_multiline_string(texte_f, Vector2(x + 6, y + 112), _con[1], HORIZONTAL_ALIGNMENT_LEFT, 430, 18, 2, cc)
	if not edition and not (_boss and is_instance_valid(_boss)): _boussole(s)
	_ennemis(s)
	if _boss and is_instance_valid(_boss): var w := minf(720.0, s.x * 0.5); var p := Vector2(s.x * 0.5 - w * 0.5, marge.y + 52); _tx(titre_f, Vector2(s.x * 0.5, p.y - 9), _boss.D.nom, 21, Color(0.94, 0.90, 0.84), HORIZONTAL_ALIGNMENT_CENTER); _jauge(p, w, 11, _boss.vie / _boss.vie_max, _bv, Color(0.78, 0.16, 0.12)); for k in range(1, int(_boss.D.ph)): var q := p.x + w * k / float(_boss.D.ph); c.draw_line(Vector2(q, p.y - 4), Vector2(q - 6, p.y + 15), Color(0, 0, 0, 0.8), 3.0)
	for k in _toasts.size(): var q := _toasts[k]; var a := clampf(minf(q.v * 5.0, (3.6 - q.v) * 2.0), 0.0, 1.0); _tx(texte_f, Vector2(s.x * 0.5, s.y * 0.235 + k * 30), q.t, 21, Color(0.95, 0.93, 0.86, a), HORIZONTAL_ALIGNMENT_CENTER)
	if not _msg.is_empty() and _chd <= 0.0: var a := clampf(minf(_msg.v * 2.5, (5.0 - _msg.v) * 1.6), 0.0, 1.0); _tx(titre_f, Vector2(s.x * 0.5, s.y * 0.355), _msg.a, 40, Color(1.0, 0.95, 0.85, a), HORIZONTAL_ALIGNMENT_CENTER); _filet(Vector2(s.x * 0.5, s.y * 0.38), 240, Color(fc, a)); _multi(texte_f, Vector2(s.x * 0.5, s.y * 0.425), _msg.b, 760, 21, Color(0.86, 0.87, 0.88, a))
	if _ld > 0.0 and not edition and _chd <= 0.0 and _msg.is_empty(): _tx(titre_f, Vector2(s.x * 0.5, s.y * 0.21), _lieu, 30, Color(0.9, 0.9, 0.88, clampf(minf(_ld, (4.5 - _ld) * 1.5), 0, 1)), HORIZONTAL_ALIGNMENT_CENTER)
	if _sv > 0.0: _rune(Vector2(s.x - marge.z - 110, marge.y + 42), 13, 6, Color(0.7, 0.85, 1.0, minf(_sv, 1.0) * (0.6 + 0.4 * sin(_t * 6.0))), 2.0)
	if Etat.r.fpsv: _tx(texte_f, Vector2(s.x * 0.5, s.y - 12), "%d i/s   %d dessins   %dk tri" % [roundi(fps_), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000], 15, Color(0.7, 0.9, 0.7, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	_manette(s); if roue != "": _dessin_roue(s)
func _manette(s: Vector2) -> void:
	var o := float(Etat.r.opac); var jb := _jo if _joy >= 0 else Vector2(marge.x + 190, s.y - marge.w - 170); var a := (0.9 if _joy >= 0 else 0.4) * o; c.draw_circle(jb, 96, Color(0.02, 0.025, 0.035, 0.28 * a)); c.draw_arc(jb, 96, 0, TAU, 64, Color(0.75, 0.8, 0.86, 0.45 * a), 2.0, true); var k := (_jp - _jo).limit_length(92.0) if _joy >= 0 else Vector2.ZERO
	for q in 4: var d := Vector2.from_angle(q * PI * 0.5); c.draw_line(jb + d * 84, jb + d * 92, Color(0.8, 0.86, 0.95, 0.6 * a), 2.5, true)
	c.draw_circle(jb + k, 38, Color(0.55, 0.62, 0.72, 0.30 * a)); c.draw_arc(jb + k, 38, 0, TAU, 40, Color(0.92, 0.95, 1.0, 0.75 * a), 2.5, true); for id in _pos: if visible_(id): _btn(id, _pos[id], o)
func _btn(id: String, q: Vector3, o: float) -> void:
	var p := Vector2(q.x, q.y); var r := q.z; var t := j.thor; var pr: float = _pr.get(id, 0.0); var fc: Color = t.couleur() if t else Color(0.4, 0.7, 1.0); var on := false; var r2 := r * (1.0 - pr * 0.08); var ch := 0.0; var fe := 1.0
	match id:
		"sprint": on = t and t.sprint
		"verrou": on = j.cam.cible != null
		"marteau": on = t and not t.mj.en_main()
		"ulti": on = t and t.ulti >= 100.0
		"inter": on = true
		"vol": on = t and t.etat == Thor.VOL
		"pa", "pb": if t: var P: String = t.pv.choix[0 if id == "pa" else 1]; ch = t.pv.reste(P); if t.foudre < t.pv.cout(P): fe = 0.4
	c.draw_circle(p, r2, Color(0.02, 0.025, 0.035, (0.60 + 0.2 * pr) * o)); if on: c.draw_circle(p, r2, Color(fc, 0.20 * o))
	c.draw_arc(p, r2, 0, TAU, 56, Color(fc.lerp(Color.WHITE, 0.55 - 0.4 * float(on)), (0.42 + 0.5 * maxf(pr, float(on))) * o), 2.0 + 1.5 * pr + float(on), true)
	if id == "ulti" and t: c.draw_arc(p, r2 + 5, -PI * 0.5, -PI * 0.5 + TAU * t.ulti / 100.0, 56, Color(fc, (0.9 + 0.1 * sin(_t * 8.0)) * o), 4.0, true)
	var w := Color(0.95, 0.96, 0.98, 0.92 * o * fe)
	if id in ["pa", "pb"] and t:
		var P: String = t.pv.choix[0 if id == "pa" else 1]; var pc: Color = Etat.COUL_F[Pouvoirs.P[P][1]]; _rune(p, r * 0.46, Pouvoirs.P.keys().find(P), Color(pc.lerp(Color.WHITE, 0.45), w.a * (0.35 if ch > 0.0 else 1.0)), 3.2)
		if ch > 0.0: c.draw_arc(p, r2 - 5, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - ch), 48, Color(pc, 0.8 * o), 4.0, true); _tx(texte_f, p + Vector2(0, 8), "%d" % ceili(t.pv.rech[P]), 22, Color(1, 1, 1, 0.9 * o), HORIZONTAL_ALIGNMENT_CENTER)
	elif id == "inter": _icone(id, p - Vector2(0, 6), r * 0.42, w); _tx(texte_f, p + Vector2(0, r + 20), str(j.contexte.get("t", "Action")), 19, Color(1.0, 0.95, 0.82, o + 0.3), HORIZONTAL_ALIGNMENT_CENTER)
	else: _icone(id, p, r * 0.5, w)
func L(p: Vector2, r: float, pts: Array, col: Color, w := 3.0) -> void:
	var a := PackedVector2Array(); for q in pts: a.append(p + Vector2(q[0], q[1]) * r)
	c.draw_polyline(a, col, w, true)
func _icone(id: String, p: Vector2, r: float, k: Color) -> void:
	match id:
		"leg": L(p, r, [[-0.75, 0.85], [-0.15, 0.1], [0.55, -0.95], [0.30, 0.0], [-0.35, 0.95]], k); L(p, r, [[0.35, 0.85], [0.75, 0.35], [0.9, -0.3]], Color(k, k.a * 0.6), 2.5)
		"lourd": L(p, r, [[-0.8, -0.1], [-0.55, -0.75], [0.25, -0.9], [0.55, -0.35], [0.25, 0.1], [-0.55, 0.25], [-0.8, -0.1]], k); L(p, r, [[0.0, 0.15], [0.55, 0.95]], k, 5.0); L(p, r, [[-0.95, 0.9], [-0.5, 0.65], [-0.25, 0.95]], Color(k, k.a * 0.6), 2.5)
		"marteau":
			var m: bool = j.thor != null and not j.thor.mj.en_main(); L(p, r, [[-0.7, -0.75], [0.7, -0.75], [0.85, -0.45], [0.7, -0.1], [-0.7, -0.1], [-0.85, -0.45], [-0.7, -0.75]], k); L(p, r, [[0, -0.1], [0, 0.75]], k, 5.5); c.draw_arc(p + Vector2(0, r * 0.88), r * 0.13, 0, TAU, 16, k, 2.0, true); if m: L(p, r, [[1.0, 0.75], [0.5, 0.5], [0.62, 0.95], [0.5, 0.5], [0.85, 0.1]], k, 2.5)
		"saut": L(p, r, [[-0.7, 0.1], [0, -0.7], [0.7, 0.1]], k, 4.0); L(p, r, [[-0.7, 0.75], [0, -0.05], [0.7, 0.75]], Color(k, k.a * 0.55), 3.0)
		"vol":
			if j.thor and j.thor.etat == Thor.VOL: L(p, r, [[-0.7, -0.1], [0, 0.7], [0.7, -0.1]], k, 4.0); L(p, r, [[-0.7, -0.75], [0, 0.05], [0.7, -0.75]], Color(k, k.a * 0.55), 3.0)
			else: L(p, r, [[0, 0.7], [0, -0.3]], k); L(p, r, [[0, 0.25], [-0.55, 0.0], [-0.95, -0.7], [-0.45, -0.45], [0, -0.3], [0.45, -0.45], [0.95, -0.7], [0.55, 0.0], [0, 0.25]], k)
		"esquive": L(p, r, [[-0.9, 0.35], [-0.2, -0.45], [0.75, -0.15]], k, 3.5); L(p, r, [[0.35, -0.55], [0.8, -0.13], [0.3, 0.3]], k, 3.5); L(p, r, [[-0.95, 0.75], [-0.3, 0.2], [0.2, 0.35]], Color(k, k.a * 0.5), 2.5)
		"parade": L(p, r, [[0, -0.9], [0.75, -0.6], [0.65, 0.3], [0, 0.95], [-0.65, 0.3], [-0.75, -0.6], [0, -0.9]], k); L(p, r, [[0, -0.55], [0, 0.55]], Color(k, k.a * 0.6), 2.5); L(p, r, [[-0.42, -0.1], [0.42, -0.1]], Color(k, k.a * 0.6), 2.5)
		"ulti": L(p, r, [[0.25, -1.0], [-0.45, 0.1], [0.05, 0.1], [-0.25, 1.0], [0.55, -0.2], [0.05, -0.2], [0.25, -1.0]], k, 3.2)
		"inter": L(p, r, [[-0.6, 0.2], [-0.6, -0.5], [-0.3, -0.5], [-0.3, -0.9], [0.0, -0.9], [0.05, -0.75], [0.3, -0.75], [0.35, -0.5], [0.62, -0.5], [0.62, 0.35], [0.3, 0.9], [-0.35, 0.9], [-0.95, 0.15], [-0.6, 0.2]], k)
		"verrou": c.draw_arc(p, r * 0.6, 0, TAU, 32, k, 2.5, true); for q in 4: var d := Vector2.from_angle(q * PI * 0.5) * r; c.draw_line(p + d * 0.35, p + d * 1.0, k, 2.5, true)
		"forme": for q in 6: var d := Vector2.from_angle(q * TAU / 6.0 - PI * 0.5) * r * 0.78; var f: bool = q < int(Etat.s.formes); c.draw_circle(p + d, r * (0.24 if j.thor and j.thor.forme == q + 1 else 0.16), Color(Etat.COUL_F[q + 1], k.a) if f else Color(0.3, 0.32, 0.36, k.a * 0.6))
		"sprint": L(p, r, [[-0.75, -0.6], [-0.1, 0], [-0.75, 0.6]], k, 4.0); L(p, r, [[0.05, -0.6], [0.7, 0], [0.05, 0.6]], k, 4.0)
		"pause": L(p, r, [[-0.38, -0.7], [-0.38, 0.7]], k, 5.0); L(p, r, [[0.38, -0.7], [0.38, 0.7]], k, 5.0)
## Chaque pouvoir a son signe : tracés tirés du futhark ancien et de ligatures.
const RUNES := [[[0, -1, 0, 1], [0, -1, .6, -.45], [0, -.4, .6, .15]], [[-.5, 1, -.5, -1], [-.5, -1, .5, -.4], [.5, -.4, .5, 1]], [[0, 1, 0, -1], [0, -.6, .55, 0], [.55, 0, 0, .6]], [[.4, -1, -.4, -.2], [-.4, -.2, .4, .2], [.4, .2, -.4, 1]], [[-.5, -1, -.5, 1], [.5, -1, .5, 1], [-.5, -.3, .5, .3]], [[0, -1, 0, 1], [-.5, -.5, .5, .5]], [[-.6, -1, .6, 1], [.6, -1, -.6, 1]], [[0, -1, 0, 1], [0, -1, -.6, -.4], [0, -1, .6, -.4]], [[0, 1, 0, -1], [0, 0, -.6, -.7], [0, 0, .6, -.7]], [[-.5, 1, -.5, -1], [-.5, -1, .4, -.6], [.4, -.6, -.5, 0], [-.5, 0, .5, 1]], [[-.6, 1, -.6, -1], [-.6, -1, 0, -.3], [0, -.3, .6, -1], [.6, -1, .6, 1]], [[0, -1, .55, -.4], [.55, -.4, 0, .2], [0, .2, -.55, -.4], [-.55, -.4, 0, -1], [0, .2, -.5, 1], [0, .2, .5, 1]], [[-.5, -1, -.5, 1], [-.5, -1, .5, -.5], [.5, -.5, -.5, 0], [-.5, 0, .5, .5], [.5, .5, -.5, 1]], [[0, -.8, .6, 0], [.6, 0, 0, .8], [0, .8, -.6, 0], [-.6, 0, 0, -.8]], [[-.4, 1, -.4, -1], [-.4, -1, .4, -.4]], [[-.6, -1, -.6, 1], [.6, -1, .6, 1], [-.6, -1, .6, 0], [.6, -1, -.6, 0]], [[-.6, -.8, -.6, .8], [-.6, -.8, .6, .8], [.6, .8, .6, -.8], [.6, -.8, -.6, .8]], [[.3, -1, -.3, -.4], [-.3, -.4, .3, 0], [-.3, 0, .3, .4], [.3, .4, -.3, 1]], [[0, -1, 0, 1], [-.6, -.2, 0, .3], [0, .3, .6, -.2]], [[-.5, -1, .5, -1], [0, -1, 0, 1], [-.5, 1, .5, 1]], [[-.5, -.7, .5, -.7], [.5, -.7, -.5, .7], [-.5, .7, .5, .7], [0, -1, 0, 1]], [[-.6, 0, 0, -.8], [0, -.8, .6, 0], [-.6, .5, 0, -.3], [0, -.3, .6, .5]], [[-.6, .8, 0, -.9], [0, -.9, .6, .8], [-.35, .2, .35, .2]], [[-.6, .9, -.6, 0], [-.2, .9, -.2, -.5], [.2, .9, .2, -.9], [.6, .9, .6, -.2]], [[0, -.5, .5, 0], [.5, 0, 0, .5], [0, .5, -.5, 0], [-.5, 0, 0, -.5], [0, -1, 0, -.7], [0, .7, 0, 1], [-1, 0, -.7, 0], [.7, 0, 1, 0]], [[-.7, -.7, 0, 0], [.7, -.7, 0, 0], [0, 0, 0, 1]], [[.6, -.9, -.2, .1], [.2, -.9, -.5, 0], [-.5, .5, 0, .2], [0, .2, .1, .7], [.1, .7, -.4, .9], [-.4, .9, -.5, .5]], [[-.8, -.4, -.2, 0], [-.2, 0, .2, -.4], [.2, -.4, .8, 0], [-.8, .3, -.2, .7], [-.2, .7, .2, .3], [.2, .3, .8, .7]], [[-.7, -.7, -.7, .7], [.7, -.7, .7, .7], [-.3, 0, .3, 0], [.05, -.25, .3, 0], [.05, .25, .3, 0]], [[-.7, .9, -.4, -.4], [-.4, -.4, -.1, .9], [-.1, .9, .2, -.9], [.2, -.9, .5, .9]], [[-.8, 0, .8, 0], [-.5, -.5, .5, -.5], [-.3, .5, -.6, 1], [.1, .5, -.2, 1], [.5, .5, .2, 1]], [[.2, -1, -.4, 0], [-.4, 0, .2, 0], [.2, 0, -.3, 1], [-.8, -.6, -.5, -.3], [.8, .2, .5, .4]], [[-.8, -.3, 0, -.9], [0, -.9, .8, -.3], [0, -.4, -.3, .3], [-.3, .3, .3, .2], [.3, .2, 0, 1]], [[-.7, -.7, .7, .7], [.7, -.7, .1, -.1], [-.1, .1, -.7, .7]], [[-.7, .9, -.7, .1], [-.7, .1, 0, -.9], [0, -.9, .7, .1], [.7, .1, .7, .9], [-.25, .9, 0, .4], [0, .4, .25, .9]], [[0, -1, -.35, -.5], [-.35, -.5, .35, -.5], [.35, -.5, 0, -1], [0, -.5, 0, .3], [-.6, -.1, .6, -.1], [0, .3, -.45, 1], [0, .3, .45, 1]], [[0, 1, 0, -1], [-.45, .5, .45, .5], [0, -1, -.2, -.6], [0, -1, .2, -.6]]]
func _rune(p: Vector2, r: float, n: int, col: Color, w: float, cv: CanvasItem = c) -> void: for q in RUNES[posmod(n, RUNES.size())]: cv.draw_line(p + Vector2(q[0], q[1]) * r, p + Vector2(q[2], q[3]) * r, col, w, true)
func _dessin_roue(s: Vector2) -> void:
	var o := s * 0.5; c.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.42)); var n := _rl.size(); var R := 205.0; var f6 := j.thor.forme == 6 and roue != "forme"; c.draw_arc(o, R + 66, 0, TAU, 96, Color(0.7, 0.8, 0.95, 0.25), 1.5, true); c.draw_arc(o, R - 66, 0, TAU, 96, Color(0.7, 0.8, 0.95, 0.25), 1.5, true); var nom := ""; var des := ""
	for k in n:
		var a := k * TAU / n - PI * 0.5; var p := o + Vector2.from_angle(a) * R; var on := k == _rs; var fo: int = int(_rl[k]) if roue == "forme" else int(Pouvoirs.P[_rl[k]][1]); var col: Color = Etat.COUL_F[fo]; var r := 50.0 if on else 42.0; if n > 9: r *= 0.86
		c.draw_circle(p, r, Color(0.02, 0.025, 0.035, 0.85)); if on: c.draw_circle(p, r, Color(col, 0.30))
		c.draw_arc(p, r, 0, TAU, 48, Color(col, 1.0 if on else 0.55), 3.5 if on else 2.0, true)
		if roue == "forme":
			_tx(titre_f, p + Vector2(0, 11), ["", "I", "II", "III", "IV", "V", "VI"][fo], 30, col.lerp(Color.WHITE, 0.4), HORIZONTAL_ALIGNMENT_CENTER); if on: nom = Etat.NOMS_F[fo]; des = ["", "Le marteau, la foudre, le ciel.", "Plus vite que le regard. L'orage te suit.", "Le poids, le temps, les morts d'Odin.", "Ce qui est peut devenir autre chose.", "Tu es le trou où tombent les choses.", "Avant toi, il n'y avait rien à craindre."][fo]
		else:
			_rune(p, r * 0.5, Pouvoirs.P.keys().find(_rl[k]), col.lerp(Color.WHITE, 0.5), 3.0); var re: float = j.thor.pv.reste(_rl[k]); if re > 0.0: c.draw_arc(p, r - 5, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - re), 40, Color(col, 0.9), 4.0, true)
			if on: nom = Pouvoirs.P[_rl[k]][0]; des = Pouvoirs.P[_rl[k]][5] + "  (%d foudre)" % Pouvoirs.P[_rl[k]][2]
	if f6: for k in 6: var p := o + Vector2.from_angle(k * TAU / 6.0 - PI * 0.5) * 100.0; c.draw_circle(p, 17.0, Color(Etat.COUL_F[k + 1], 0.75 if _rf == k + 1 else 0.22)); _tx(titre_f, p + Vector2(0, 6), ["I", "II", "III", "IV", "V", "VI"][k], 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if nom != "": _tx(titre_f, Vector2(o.x, o.y + R + 104), nom, 31, Color(0.97, 0.95, 0.9), HORIZONTAL_ALIGNMENT_CENTER); _tx(texte_f, Vector2(o.x, o.y + R + 134), des, 20, Color(0.8, 0.83, 0.87), HORIZONTAL_ALIGNMENT_CENTER)
	if montre.get("fixe", false): _tx(texte_f, Vector2(o.x, o.y + 6), "Choisis", 18, Color(0.8, 0.82, 0.86, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
func _boussole(s: Vector2) -> void:
	var o := Vector2(s.x * 0.5, marge.y + 24); var W := 250.0; var l := j.cam.lac; _filet(o + Vector2(0, 11), W, Color(0.8, 0.84, 0.9, 0.5)); for k in 8: var a := wrapf(l - k * PI * 0.25 - PI, -PI, PI); if absf(a) < 1.3: var x := a / 1.3 * W; var al := 1.0 - absf(a) / 1.3; _tx(titre_f, o + Vector2(x, 5), ["N", "", "O", "", "S", "", "E", ""][k] if k % 2 == 0 else "·", 17, Color(0.85, 0.87, 0.9, 0.75 * al), HORIZONTAL_ALIGNMENT_CENTER)
	var p := j.thor.global_position; var pr := ""; var pd := 1e9 # seule la marque utile la plus proche affiche sa distance
	for id in j.marques:
		var q: Dictionary = j.marques[id]; var u: float = p.distance_to(q.p) + (0.0 if q.g == "obj" else 1e5)
		if q.g in ["obj", "boss"] and u < pd: pd = u; pr = id
	for id in j.marques:
		var m: Dictionary = j.marques[id]; var d: Vector3 = m.p - p; var L_ := Vector2(d.x, d.z).length(); if m.g != "obj" and m.g != "boss" and L_ > 90.0 + 90.0 * Etat.bonus("vue"): continue
		var a := wrapf(l - atan2(d.x, d.z), -PI, PI); var ho := absf(a) > 1.3; if ho and m.g != "obj" and m.g != "boss": continue
		var x := clampf(a / 1.3, -1.0, 1.0) * W; var q := o + Vector2(x, 13); var r := 6.0 if m.g in ["obj", "boss"] else 3.6; c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r), q + Vector2(r * 0.8, 0), q + Vector2(0, r), q + Vector2(-r * 0.8, 0)]), Color(m.c, 0.95 if id == pr or m.g not in ["obj", "boss"] else 0.55)); if id == pr: _tx(texte_f, q + Vector2(0, 27), "%d m" % roundi(L_), 18, Color(m.c.lerp(Color.WHITE, 0.4), 0.85), HORIZONTAL_ALIGNMENT_CENTER)
func _ennemis(s: Vector2) -> void:
	var cam := j.cam; for e in j.ennemis:
		if e.mort or e == _boss: continue
		var h := e.global_position + Vector3.UP * (e.hauteur + 0.35); var vu := not cam.is_position_behind(h); var p := cam.unproject_position(h) if vu else Vector2.ZERO
		if e.jauge > 0.0 and vu and not e.cache(): var a := clampf(e.jauge, 0, 1); var w := 34.0 + e.rayon * 14.0; c.draw_line(p - Vector2(w, 0), p + Vector2(w, 0), Color(0, 0, 0, 0.55 * a), 6.0); c.draw_line(p - Vector2(w, 0), p + Vector2(w * (2.0 * e.vie / e.vie_max - 1.0), 0), Color(0.82, 0.2, 0.15, a), 3.0)
		if e.etat == Ennemi.ATTAQUE and (not vu or not Rect2(Vector2.ZERO, s).has_point(p)): var d := e.global_position - j.thor.global_position; var an := cam.lac - atan2(d.x, d.z) - PI * 0.5; c.draw_arc(s * 0.5, 190, an - 0.16, an + 0.16, 12, Color(1.0, 0.3, 0.2, 0.75), 5.0, true) # coup qui vient hors de l'image
	if cam.cible and is_instance_valid(cam.cible) and not cam.is_position_behind(cam.cible.centre()): var p := cam.unproject_position(cam.cible.centre()); for k in 3: var a := _t * 0.8 + k * TAU / 3.0; c.draw_arc(p, 26, a, a + 1.1, 12, Color(j.thor.couleur(), 0.85), 2.5, true)
func _dessin_edition(s: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.45)); for id in _pos: _btn(id, _pos[id], 1.0); _tx(texte_f, Vector2(_pos[id].x, _pos[id].y + _pos[id].z + 18), NOMB[id] if id != "action" else "", 15, Color(0.85, 0.88, 0.92), HORIZONTAL_ALIGNMENT_CENTER)
	_tx(texte_f, Vector2(s.x * 0.5, 96), "Glisse un bouton pour le déplacer. Garde un doigt dessus et glisse un second doigt pour l'agrandir.", 18, Color(0.85, 0.88, 0.92), HORIZONTAL_ALIGNMENT_CENTER); _tx(titre_f, Vector2(s.x * 0.5 - 220, 46), "Rétablir", 24, Color(0.9, 0.8, 0.65), HORIZONTAL_ALIGNMENT_CENTER); _tx(titre_f, Vector2(s.x * 0.5 + 220, 46), "Terminer", 24, Color(0.65, 0.85, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
const GEN := ["THOR", "LE DERNIER TONNERRE", "", "Une histoire de", "Julien", "", "Conçu, écrit, modelé et programmé avec", "Claude", "", "Moteur", "Godot Engine", "", "Corps et peaux", "MakeHuman, domaine public", "Gestes captés", "Université Carnegie Mellon", "Voix de synthèse", "Supertonic 2", "Polices", "Cinzel, Inter", "", "", "Il a regardé.", "Merci d'avoir joué."]
func _generique(s: Vector2) -> void: for k in GEN.size(): var y := s.y + 60.0 + k * 46.0 - _gen * 68.0; if y > -40.0 and y < s.y + 40.0: _tx(titre_f, Vector2(s.x * 0.5, y), GEN[k], 40 if k < 2 else 25, Color(0.92, 0.9, 0.85, clampf(minf(y, s.y - y) / 120.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER)
