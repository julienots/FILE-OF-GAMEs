extends Node
## Banc tactile : vrais évènements d'écran, plusieurs doigts à la fois, puis sauvegarde, reprise et menus. essai:doigts
var m: Node; var j: Jeu; var ok := 0; var ko := 0
func att(x: float) -> void: await get_tree().create_timer(x, true, false, true).timeout
func T(n: int, p: Vector2, on: bool) -> void: var e := InputEventScreenTouch.new(); e.index = n; e.position = _ec(p); e.pressed = on; Input.parse_input_event(e)
func G(n: int, p: Vector2, r: Vector2) -> void: var e := InputEventScreenDrag.new(); e.index = n; e.position = _ec(p); e.relative = get_viewport().get_screen_transform().basis_xform(r); Input.parse_input_event(e)
func _ec(p: Vector2) -> Vector2: return get_viewport().get_screen_transform() * p
func v(n: String, c: bool, d = "") -> void:
	if c: ok += 1
	else: ko += 1
	print("ok   " if c else "ÉCHEC ", n, "  ", d)
func b(id: String) -> Vector2: return Vector2(m.hud._pos[id].x, m.hud._pos[id].y)
func _ready() -> void:
	m = load("res://main.tscn").instantiate(); add_child(m); j = m.jeu; Etat.r.dyn = false; Etat.r.qualite = 1; await att(0.5)
	m.nouvelle(2, 1, true); await att(1.0)
	while not j.pret or m._occ: await get_tree().process_frame
	await att(0.6); var t := j.thor; j._camps.clear(); var h: Hud = m.hud; var s := h.taille(); print("écran ", s, " boutons ", h._pos.size())
	# deux boutons ne se chevauchent pas, aucun ne sort de l'écran
	var ch := []; var de := []; for a in h._pos: for c in h._pos: if a < c and h.visible_(a) and h.visible_(c) and b(a).distance_to(b(c)) < (h._pos[a].z + h._pos[c].z) * 0.94: ch.append([a, c])
	for a in h._pos: var q: Vector3 = h._pos[a]; if q.x - q.z < 0 or q.y - q.z < 0 or q.x + q.z > s.x or q.y + q.z > s.y: de.append(a)
	v("boutons sans chevauchement", ch.is_empty(), ch); v("boutons dans l'écran", de.is_empty(), de)
	var p0 := t.global_position; var l0 := j.cam.lac; var J := Vector2(s.x * 0.14, s.y * 0.72)
	T(0, J, true); await att(0.05); G(0, J + Vector2(0, -90), Vector2(0, -90)); await att(0.4); v("joystick avance", t.global_position.distance_to(p0) > 0.8, t.global_position.distance_to(p0))
	T(1, Vector2(s.x * 0.56, s.y * 0.35), true); for k in 8: G(1, Vector2(s.x * 0.56 + k * 14, s.y * 0.35), Vector2(14, 0)); await get_tree().process_frame
	await att(0.2); v("caméra pendant la course", absf(angle_difference(l0, j.cam.lac)) > 0.15 and t.velocity.length() > 2.0, [j.cam.lac - l0, t.velocity.length()])
	T(2, b("saut"), true); await att(0.12); v("troisième doigt : saut", t.velocity.y > 1.0 or not t.au_sol, t.velocity.y); T(2, b("saut"), false); await att(1.3)
	T(2, b("leg"), true); await att(0.06); T(2, b("leg"), false); await att(0.1); v("attaque en courant", t.etat == Thor.ACTION, t.etat); await att(0.9)
	T(1, Vector2(s.x * 0.6, s.y * 0.35), false); T(0, J, false); await att(0.8); v("tout lâché : il s'arrête", Vector2(t.velocity.x, t.velocity.z).length() < 0.5 and t.stick.length() < 0.01, t.velocity.length())
	T(0, b("vol"), true); await att(0.06); T(0, b("vol"), false); await att(0.9); v("vol", t.etat == Thor.VOL, t.etat); T(0, b("vol"), true); await att(0.06); T(0, b("vol"), false); await att(2.5)
	T(0, b("marteau"), true); await att(0.06); T(0, b("marteau"), false); await att(0.5); v("marteau lancé", not t.mj.en_main(), t.mj.etat); await att(3.0)
	if not t.mj.en_main(): T(0, b("marteau"), true); await att(0.06); T(0, b("marteau"), false); await att(2.0)
	v("marteau revenu", t.mj.en_main(), t.mj.etat)
	t.foudre = 100; var P: String = t.pv.choix[0]; T(0, b("pa"), true); await att(0.08); T(0, b("pa"), false); await att(0.25); v("pouvoir lancé", t.foudre < 97.0, [P, t.foudre]); await att(1.5)
	if h._pos.has("forme"): var c := b("forme"); T(0, c, true); await att(0.6); v("roue des formes", h._ro != -1, h._rc); G(0, h._rc + Vector2(120, 0), Vector2(120, 0)); await att(0.15); var ch_: int = h._rs; T(0, h._rc + Vector2(120, 0), false); await att(3.4); v("transformation par la roue", t.forme != 1, [ch_, t.forme])
	Etat.s.pos = []; j.sauver_ici(); var f := t.forme; var pos := t.global_position; m.titre(); await att(1.0)
	while not j.pret or m._occ: await get_tree().process_frame
	v("titre", j.titre and m.menu.page == "titre", m.menu.page); v("partie visible", not Etat.voir(2).is_empty()); m.continuer(2); await att(1.0)
	while not j.pret or m._occ: await get_tree().process_frame
	await att(0.5); v("reprise au même endroit", j.thor.global_position.distance_to(pos) < 40.0, [pos.round(), j.thor.global_position.round()]); v("forme et mode gardés", Etat.s.libre and int(Etat.s.formes) == 6, f)
	h.placer(); h.edition = true; await att(0.1); var q0: Vector3 = h._pos["saut"]; T(0, b("saut"), true); await att(0.05); G(0, b("saut") + Vector2(-60, -40), Vector2(-60, -40)); await att(0.1); var q1: Vector3 = h._pos["saut"]; v("bouton déplacé au doigt", absf(q1.x - q0.x + 60.0) < 8.0 and absf(q1.y - q0.y + 40.0) < 8.0, [q0, q1])
	T(1, s * 0.4, true); await att(0.05); for k in 5: G(1, s * 0.4 + Vector2(20 * k, 0), Vector2(20, 0)); await get_tree().process_frame
	await att(0.1); var q2: Vector3 = h._pos["saut"]; v("bouton agrandi au second doigt", q2.z > q1.z + 6.0 and Vector2(q2.x, q2.y).distance_to(Vector2(q1.x, q1.y)) < 6.0, [q1, q2]); T(1, s * 0.4, false); T(0, b("saut"), false); await att(0.1)
	Etat.regler(); T(0, Vector2(s.x * 0.5 - 220, 40), true); T(0, Vector2(s.x * 0.5 - 220, 40), false); await att(0.1); v("rétablir les places", Vector2(h._pos["saut"].x, h._pos["saut"].y).distance_to(Vector2(q0.x, q0.y)) < 2.0, h._pos["saut"]); T(0, Vector2(s.x * 0.5 + 220, 40), true); T(0, Vector2(s.x * 0.5 + 220, 40), false); await att(0.2); v("terminer l'édition", not h.edition, m.menu.page); m.menu.fermer(); await att(0.2)
	m.menu.pause(); await att(0.3); v("pause", get_tree().paused or j.pause, m.menu.page)
	for p in ["comp", "tenue", "forge", "combos", "aide", "reglages", "carte", "voyage", "pause"]: m.menu.ouvrir(p); await att(0.35); v("page " + p, m.menu.page == p, m.menu._z.size() if "_z" in m.menu else "")
	m.menu.fermer(); await att(0.4); v("retour au jeu", not get_tree().paused, m.menu.page); print("RÉSULTAT ", ok, " réussis, ", ko, " ratés"); get_tree().quit()
