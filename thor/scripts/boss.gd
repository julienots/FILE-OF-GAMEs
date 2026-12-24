class_name Boss extends Ennemi
## Les sept grands. Chaque attaque s'annonce au sol avant de tomber ; chaque phase change le combat.
const B := {
	"heimdall": {"nom": "HEIMDALL, LE VEILLEUR CREVÉ", "vie": 1500, "deg": 22, "vm": 2.4, "vc": 6.0, "po": 7.0, "ra": 1.5, "ha": 6.0, "m": "heimdall", "e": 1.0, "metal": true, "ph": 2, "xp": 260, "cri": "heimdall_cri", "mort": "heimdall_cri", "oeil": Vector3(1.0, 0.62, 0.2), "L": [["epee", 3, 0, 11], ["fend", 3, 0, 22], ["bifrost", 2, 6, 60], ["charge", 2, 12, 60]], "L2": [["cor", 2, 0, 60], ["ailes", 2, 0, 30]]},
	"mere": {"nom": "LA MÈRE DES PENDUS", "vie": 1900, "deg": 24, "vm": 0.0, "vc": 0.0, "po": 11.0, "ra": 2.4, "ha": 9.0, "m": "mere", "e": 1.0, "ph": 2, "xp": 320, "cri": "mere_cri", "mort": "mere_cri", "oeil": Vector3(0.9, 0.35, 0.15), "L": [["racines", 3, 0, 60], ["balaye", 3, 0, 14], ["corde", 2, 12, 60], ["pendus", 1, 0, 60]], "L2": [["hurle", 2, 0, 40], ["racines2", 3, 0, 60]]},
	"hrungnir": {"nom": "HRUNGNIR, LA MONTAGNE", "vie": 3400, "deg": 34, "vm": 5.0, "vc": 9.0, "po": 22.0, "ra": 7.5, "ha": 30.0, "m": "hrungnir", "e": 1.0, "ph": 2, "xp": 480, "cri": "hrungnir_cri", "mort": "hrungnir_cri", "oeil": Vector3(0.4, 0.8, 1.0), "L": [["poing", 3, 0, 34], ["pietine", 3, 0, 30], ["rocs", 3, 18, 120]], "L2": [["blizzard", 1, 0, 120], ["seisme", 3, 0, 90], ["rocs", 3, 0, 120]]},
	"serpent": {"nom": "JÖRMUNGANDR, LE MORT QUI ENTOURE", "vie": 2600, "deg": 27, "vm": 0.0, "vc": 0.0, "po": 56.0, "ra": 5.0, "ha": 30.0, "m": "serpent", "e": 1.9, "ph": 2, "xp": 560, "cri": "serpent_cri", "mort": "serpent_cri", "oeil": Vector3(0.5, 1.0, 0.6), "pts": true, "L": [["morsure", 4, 0, 60], ["vague", 3, 0, 120], ["venin", 3, 0, 120]], "L2": [["plonge", 2, 0, 120], ["vague", 3, 0, 120], ["foudre_noire", 2, 0, 120]]},
	"nidhogg": {"nom": "NÍÐHÖGGR, CELUI QUI RONGE", "vie": 2800, "deg": 27, "vm": 3.2, "vc": 9.0, "po": 9.5, "ra": 2.6, "ha": 4.5, "m": "nidhogg", "e": 1.0, "ph": 2, "xp": 640, "cri": "nidhogg_cri", "mort": "nidhogg_cri", "oeil": Vector3(0.8, 1.0, 0.3), "pts": true, "L": [["croque", 4, 0, 13], ["souffle", 3, 5, 40], ["queue", 2, 0, 15], ["charge", 2, 14, 70]], "L2": [["plafond_", 3, 0, 90], ["nuee", 1, 0, 90], ["souffle", 3, 0, 40]]},
	"imitateur": {"nom": "L'IMITATEUR", "vie": 2150, "deg": 20, "vm": 3.0, "vc": 9.5, "po": 3.4, "ra": 0.6, "ha": 2.2, "m": "thor", "e": 1.08, "ph": 3, "xp": 720, "cri": "cri_guerre", "mort": "douleur", "oeil": Vector3(1.0, 0.12, 0.25), "L": [["trois", 4, 0, 6], ["lance", 3, 6, 60], ["eclair_n", 3, 5, 60], ["tombe_", 3, 4, 50]], "L2": [["pas", 3, 0, 60], ["pluie", 2, 0, 60], ["trou", 1, 6, 60]]},
	"regard": {"nom": "CELUI QUI REGARDE", "vie": 5200, "deg": 36, "vm": 3.0, "vc": 7.5, "po": 9.0, "ra": 1.6, "ha": 8.0, "m": "regard", "e": 1.0, "ph": 3, "xp": 1500, "cri": "regard_cri", "mort": "regard_cri", "oeil": Vector3(1.0, 0.85, 0.9), "L": [["main", 4, 0, 13], ["oeil_", 3, 6, 90], ["pluie", 2, 0, 90], ["pas", 2, 14, 90]], "L2": [["trou", 2, 6, 90], ["ombres", 1, 0, 90], ["lances_n", 3, 0, 90], ["croix", 3, 0, 90]]}}
const FOND := 10.4 # le serpent sort de dix mètres d'eau
const NOIR := Color(1.0, 0.16, 0.30)
var phase := 1; var arene := Vector3.ZERO; var ar := 50.0; var _f: Array[Dictionary] = []; var _der := ""; var pret := false; var _pts := PackedVector3Array(); var _fp := -1; var _ex := {}; var teint := Color(1, 0.5, 0.2); var _prof := 0.0; var final_ := false; var mjn: Node3D; var intro_ := 0.0; var _y0 := 0.0; var faible := 0.0
func naitre_boss(g: String, p: Vector3, m: Monde, r: float) -> Boss: chef = true; genre = g; D = B[g].duplicate(); D["at"] = 1.6; D["po_"] = 1.0; mo = m; global_position = p; maison = p; arene = p; ar = r; D["grand"] = g != "imitateur"; _regler(); _naitre2(); return self
func _naitre2() -> void:
	vie_max = D.vie * Etat.diff_vie() * (1.0 + 0.05 * (Etat.s.niv - 1)); vie = vie_max; mod.param("yeux", D.oeil); mod.param("oeil", 1.6); mod.param("teinte", Vector3.ONE); mod.param("runes", 1.0); teint = Color(D.oeil.x, D.oeil.y, D.oeil.z); grand = true
	if genre == "hrungnir": mod.param("ech", 12.0); mod.param("teinte", Vector3(0.75, 0.8, 0.9)); mod.param("runes", 1.6); mod.param("rune", Vector3(0.3, 0.7, 1.0))
	if genre == "mere": mod.param("rune", Vector3(1.0, 0.35, 0.1))
	if genre == "nidhogg": mod.param("rune", Vector3(0.6, 0.9, 0.2))
	if genre == "serpent": mod.param("rune", Vector3(0.2, 0.9, 0.6)); collision_mask = 0
	if genre == "imitateur":
		grand = false; mod.param("noirceur", 0.94); mod.param("fiss", 0.55); mod.param("fcol", Vector3(1.0, 0.08, 0.2)); mod.param("rune", Vector3(1.0, 0.1, 0.2)); for q in ["f3_armure", "f4_runes", "f5_vide", "f6_origine"]: mod.montrer(q, false)
		mjn = Perso.scene("mjolnir").instantiate(); var a := mod.attache("main_d"); a.add_child(mjn); mjn.transform = Jeu.i.thor._prise_cache; for x in mjn.find_children("*", "MeshInstance3D", true, false): x.material_override = mod.mats[0]
	if genre == "regard": mod.param("rune", Vector3(0.9, 0.7, 0.8)); mod.param("fcol", Vector3(0.8, 0.1, 0.3))
	lac = atan2(Jeu.i.thor.global_position.x - global_position.x, Jeu.i.thor.global_position.z - global_position.z)
func commencer() -> void: pret = true; etat = TRAQUE; att_t = 1.2; t = 0.0
func th() -> Thor: return Jeu.i.thor
func _points() -> PackedVector3Array:
	if _fp == Engine.get_physics_frames(): return _pts
	_fp = Engine.get_physics_frames(); _pts.clear(); var n := mod.sk.get_bone_count(); var pas := maxi(1, n / 26); var G := mod.sk.global_transform
	for k in range(0, n, pas): _pts.append(G * mod.sk.get_bone_global_pose(k).origin)
	return _pts
func proche(p: Vector3) -> float:
	if not D.get("pts", false): return super(p)
	var b := 1e9; for q in _points(): b = minf(b, q.distance_to(p))
	return maxf(0.0, b - rayon * 0.75)
func proche_seg(a: Vector3, b: Vector3) -> float:
	if not D.get("pts", false): return super(a, b)
	var m := 1e9; for q in _points(): m = minf(m, Geometry3D.get_closest_point_to_segment(q, a, b).distance_to(q))
	return maxf(0.0, m - rayon * 0.75)
func point(p: Vector3) -> Vector3:
	if not D.get("pts", false): return super(p)
	var b := centre(); var m := 1e9; for q in _points(): var l := q.distance_to(p); if l < m: m = l; b = q
	return b + (p - b).limit_length(rayon * 0.6)
func centre() -> Vector3:
	if D.get("pts", false): var k := mod.os("tete"); if k >= 0: return mod.pos_os("tete")
	return global_position + Vector3.UP * hauteur * (0.55 if genre != "hrungnir" else 0.42)
func cache() -> bool: return _prof > 6.0
func degats(d: float, src: Vector3, o := {}) -> void:
	if not pret or mort or _prof > 8.0: return
	plancher = vie_max * 0.02 if genre == "regard" and not Etat.s.libre and not (final_ and o.get("type", "") == "fin") else -1e9
	if genre == "hrungnir" and o.get("p", src).y > global_position.y + hauteur * 0.62: d *= 1.6
	if genre == "serpent" and o.get("type", "") == "foudre": d *= 1.35
	if phase < D.ph and vie - d < vie_max * (1.0 - float(phase) / D.ph): vie = vie_max * (1.0 - float(phase) / D.ph); d = 0.01; _changer_phase()
	super(d, src, o)
func _reagir(d: float, _s: Vector3, o: Dictionary) -> void:
	faible += (d / vie_max * 4.5 + float(o.get("etourdi", 0.0)) * 0.03) if etat != ETOURDI else 0.0; if faible > 1.0 and etat != ETOURDI and _prof < 1.0: faible = -0.7; _f.clear(); act = {}; etat = ETOURDI; t = 0.0; etd = 2.2; _jouer("touche", 0.1, 0.8, true); Son.jouer(D.cri, centre(), 0.0, 1.15)
func etourdir(x: float) -> void: if x > 0.9: faible += 0.12
func pare(_d: float) -> void: faible = maxf(faible, 0.0) + 0.45; if faible > 1.0: _reagir(0.0, Vector3.ZERO, {})
func petrifier(x: float) -> void: lent = x
func projeter(_v: Vector3, d: float) -> void: degats(d, centre(), {})
func leviter(_y: float, _dt: float) -> void: lent = 0.5
func attirer(_p: Vector3, _x: float, _l: bool) -> void: pass
func effacer() -> void: pass
func _changer_phase() -> void:
	phase += 1; _f.clear(); act = {"rage": true}; etat = APPARAIT; t = 0.0; faible = 0.0; act["d"] = minf(mod.duree("rage"), 3.2); _jouer("rage" if mod.a("rage") else "transfo", 0.15, 1.0, true); Son.jouer(D.cri, centre(), 5.0, 0.85); Fx.i.secouer(1.0); Fx.i.onde(sol(), 26.0, teint, 1.0, 5.0, 1.2); mo.tempete = 1.6; mo.eclairer(Vector3.UP, D.oeil, 1.0); mod.param("runes", 1.0 + phase); mod.param("fiss", 0.25 * (phase - 1) if genre != "imitateur" else 0.55 + 0.12 * phase); Jeu.i.phase_boss(self, phase)
	if th().global_position.distance_to(global_position) < rayon + 10.0: th()._encaisse((th().global_position - global_position).normalized(), true, 16.0)
func _mourir(o: Dictionary, src: Vector3) -> void: _f.clear(); super({"type": o.get("type", ""), "recul": Vector3.ZERO}, src); _dis = 5.5 if genre != "hrungnir" else 7.0; mod.param("dcol", D.oeil); Fx.i.secouer(1.2)

# --- boucle de combat ---
func _plus(d: float, f: Callable) -> void: _f.append({"t": d, "f": f})
func _penser(dt: float) -> void:
	if mort: return
	for k in range(_f.size() - 1, -1, -1):
		if k >= _f.size(): continue
		var q := _f[k]; q.t -= dt; if q.t <= 0.0: _f.erase(q); q.f.call()
	if not pret: _vers(Vector3.ZERO, 40, dt); if anim_libre(): _jouer("observe" if genre == "regard" and mod.a("observe") else "idle", 0.4)
	if not pret: return
	var v := th().global_position - global_position; var l := maxf(0.0, Vector2(v.x, v.z).length() - rayon)
	match etat:
		APPARAIT: _vers(Vector3.ZERO, 40, dt); if t > act.get("d", 1.5): etat = TRAQUE; act = {}; att_t = 0.5
		ETOURDI: _vers(Vector3.ZERO, 30, dt); etd -= dt; if etd <= 0.0: etat = TRAQUE; att_t = 0.3
		ATTAQUE:
			if act.get("tourne", 0.0) > 0.0 and t < act.ti: _face(v, act.tourne, dt)
			if act.has("fonce") and t > act.ti:
				_vers(act.fonce, 200, dt); if not act.f and proche(th().centre()) < 1.2: act.f = true; th().degats(D.deg * 1.1, global_position, {"lourd": true, "recul": 16.0})
			else: _vers(Vector3.ZERO, 40, dt)
			if not act.fait and t >= act.ti: act.fait = true; call("m_" + act.m)
			if etat != ATTAQUE or not act.has("td"): return # paré ou changé de phase pendant son propre coup
			if t > act.td: etat = TRAQUE; act = {}; att_t = randf_range(0.7, 1.5) * (1.15 - phase * 0.15) * [1.5, 1.0, 0.8, 0.6][int(Etat.s.diff)]; t = 0.0
		_:
			if D.vm > 0.0 and l > D.po * 0.75: _marcher(v, D.vc if l > D.po * 1.8 else D.vm, dt)
			else: _vers(Vector3.ZERO, 20, dt); _face(v, 2.2 if genre != "imitateur" else 8.0, dt); if anim_libre(): _jouer("idle_combat" if genre == "imitateur" else "idle", 0.3)
			if att_t < 0.0 and th().vie > 0.0: _choisir(l)
func anim_libre() -> bool: return mod.anim != "apparait" or not mod.ap.is_playing()
func _choisir(l: float) -> void:
	var L: Array = D.L.duplicate(); if phase > 1: L.append_array(D.L2)
	var s := 0.0; var O := []
	for q in L: if l >= q[2] and l <= q[3] and (q[0] != _der or L.size() < 3): s += q[1]; O.append(q)
	if O.is_empty(): att_t = 0.4; return
	var x := randf() * s; for q in O: x -= q[1]; if x <= 0.0: _lancer_m(q[0]); return
const GESTE := {"epee": "attaque1", "fend": "attaque2", "bifrost": "attaque3", "charge": "attaque4", "cor": "attaque3", "ailes": "attaque4", "racines": "attaque2", "racines2": "attaque4", "balaye": "attaque1", "corde": "attaque3", "pendus": "attaque4", "hurle": "rage", "poing": "attaque1", "pietine": "attaque2", "rocs": "attaque2", "blizzard": "rage", "seisme": "attaque1", "morsure": "attaque1", "vague": "attaque2", "venin": "attaque3", "plonge": "attaque4", "foudre_noire": "rage", "croque": "attaque1", "souffle": "attaque3", "queue": "attaque2", "plafond_": "rage", "nuee": "rage", "main": "attaque1", "oeil_": "attaque3", "pluie": "attaque4", "pas": "", "trou": "attaque2", "ombres": "rage", "lances_n": "attaque4", "croix": "attaque3", "trois": "leg1", "lance": "lancer", "eclair_n": "sort_bras", "tombe_": "sort_ciel"}
func _lancer_m(m: String) -> void:
	_der = m; etat = ATTAQUE; t = 0.0; var a: String = GESTE.get(m, "attaque1"); if genre == "imitateur": a = {"pluie": "sort_ciel", "trou": "sort_canal"}.get(m, a)
	act = {"m": m, "fait": false, "f": false, "tourne": (0.0 if m == "queue" else 2.6) if genre != "imitateur" else 9.0, "ti": 0.7, "td": 1.6}
	if a != "" and mod.a(a): var im := mod.impacts(a); var vt := 1.0 + 0.10 * (phase - 1); _jouer(a, 0.15, vt, true); act.ti = maxf((float(im[0]) if im.size() else mod.duree(a) * 0.45) / vt, 0.35); act.td = maxf(mod.duree(a) / vt, act.ti + 0.4)
	if m == "pas": act.ti = 0.05; act.td = 0.5
	if has_method("p_" + m): call("p_" + m)
	if randf() < 0.5: Son.jouer(D.cri, centre(), -2.0)
func _impact(_k: int) -> void: if genre == "imitateur" and etat == ATTAQUE and act.m == "trois": _coup_trois()
# --- briques ---
func _d() -> float: return D.deg * (1.0 + 0.12 * (phase - 1))
func cercle(p: Vector3, r: float, delai: float, d: float, o := {}) -> void:
	p = th().sol_sous(p); var c: Color = o.get("col", teint); Fx.i.sceau(p, r, 2, c, delai, 0.75, true, delai); _plus(delai, func(): _tombe_cercle(p, r, d, c, o))
func _tombe_cercle(p: Vector3, r: float, d: float, c: Color, o: Dictionary) -> void:
	var q := th().global_position; if Vector2(q.x - p.x, q.z - p.z).length() < r and absf(q.y - p.y) < o.get("h", 5.0): th().degats(d, p, {"lourd": o.get("lourd", true), "recul": 11.0})
	for a in Jeu.i.allies: if a.global_position.distance_to(p) < r: a.degats(d, p, {"etourdi": 0.6})
	mo.decor.frapper(p, r * 0.8, 6.0)
	match o.get("fx", "choc"):
		"choc": Fx.i.onde(p, r * 1.4, c, 0.5, 2.0); Fx.i.gerbe("gravats", p, Vector3.UP, 0.8 + r * 0.12); Fx.i.gerbe("poussiere", p, Vector3.UP, 1.0 + r * 0.2); mo.cratere(p, r * 0.6, minf(1.6, 0.2 + r * 0.13), c, 0.6); Fx.i.secouer(0.25 + r * 0.05, p); Son.jouer("impact_sol", p); Fx.i.gravats(p, int(r))
		"foudre": Fx.i.foudroie(p, c, 0.7 + r * 0.12)
		"lumiere": Fx.i.eclair(p + Vector3.UP * 70.0, p, c, r * 0.35, 0.5, 0, 0.03); Fx.i.eclair(p + Vector3.UP * 70.0, p, Color.WHITE, r * 0.12, 0.4, 0, 0.02); Fx.i.lumiere(p + Vector3.UP, c, 8.0, 16.0, 0.4); Fx.i.gerbe("etincelles", p, Vector3.UP, 1.3, {"col": c}); Son.jouer("lance", p); Fx.i.secouer(0.2, p)
		"racine": _racine(p, r); Son.jouer("pierre_casse", p)
		"eau": Fx.i.gerbe("eau", p, Vector3.UP, 1.5 + r * 0.2); Son.jouer("serpent_eau", p)
func _racine(p: Vector3, r: float) -> void:
	Fx.i.gerbe("gravats", p, Vector3.UP, 1.4); Fx.i.gerbe("poussiere", p, Vector3.UP, 1.6); Fx.i.secouer(0.25, p); var de := mo.decor; if not de.mail.has("racines_sol"): return
	var m := MeshInstance3D.new(); m.mesh = de.mail["racines_sol"][1]; m.material_override = de.matiere("racines_sol"); Jeu.i.add_child(m); m.global_transform = Transform3D(Basis.from_euler(Vector3(PI * 0.5 + randf_range(-0.3, 0.3), randf() * TAU, 0)).scaled(Vector3.ONE * r * 0.35), p - Vector3.UP * r * 1.4); var w := m.create_tween(); w.tween_property(m, "position:y", p.y + r * 0.4, 0.12); w.tween_interval(0.9); w.tween_property(m, "position:y", p.y - r * 2.0, 0.6); w.tween_callback(m.queue_free)
func anneau(p: Vector3, R: float, d: float, vit := 16.0, col := teint) -> void: # onde à sauter
	Fx.i.onde(p, R * 1.05, col, R / vit * 1.25, 1.2, 1.3); var K := {"r": 0.0, "f": false}; var pas := 0.05; var n := int(R / vit / pas); for k in n: _plus(k * pas, func():
		K.r = vit * pas * k; var q := th().global_position; var l := Vector2(q.x - p.x, q.z - p.z).length(); if not K.f and absf(l - K.r) < 1.3 and th().au_sol: K.f = true; th().degats(d, p, {"lourd": true, "recul": 10.0, "imparable": true}))
func cone(portee: float, demi: float, d: float, o := {}) -> void:
	var v := th().global_position - global_position; if absf(v.y) > hauteur + 2.0: return
	v.y = 0.0; if v.length() - rayon < portee and (v.length() < rayon + 1.0 or v.normalized().angle_to(av()) < demi): th().degats(d, global_position, {"lourd": o.get("lourd", true), "recul": o.get("recul", 13.0)})
	for a in Jeu.i.allies: if a.global_position.distance_to(global_position) - rayon < portee: a.degats(d, global_position, {"etourdi": 0.6})
	mo.decor.frapper(global_position + av() * (rayon + portee * 0.6) + Vector3.UP * 2.0, portee * 0.45, 8.0, av())
func trait_(a: Vector3, b: Vector3, r: float, d: float, col: Color, l := 0.5) -> void: Fx.i.eclair(a, b, col, l, 0.35, 3); Fx.i.eclair(a, b, Color.WHITE, l * 0.3, 0.25, 0); Fx.i.lumiere(b, col, 8.0, 16.0, 0.3); if Geometry3D.get_closest_point_to_segment(th().centre(), a, b).distance_to(th().centre()) < r + 0.6: th().degats(d, a, {"lourd": d > 24.0, "recul": 9.0})
func boule(p: Vector3, v: Vector3, r: float, d: float, o := {}) -> void: Jeu.i.projectile(p, v, r, d, o)
func _vers_th(av_ := 0.35) -> Vector3: return th().global_position + th().velocity * av_
# --- Heimdall ---
func m_epee() -> void: cone(9.5, 1.5, _d()); Son.jouer("marteau_souffle", centre(), 5.0, 0.6); Fx.i.gerbe("poussiere", sol() + av() * 6.0, av(), 2.0); if phase > 1: _plus(0.45, func(): anneau(sol(), 20.0, _d() * 0.7))
func p_fend() -> void: for k in 6: cercle(global_position + av() * (4.0 + k * 3.6), 2.6, act.ti + k * 0.09, _d() * 1.1, {"col": teint})
func m_fend() -> void: Fx.i.secouer(0.7, global_position)
func m_bifrost() -> void: Son.jouer("jugement", centre(), -2.0); for k in 7 + phase * 3: _plus(k * 0.16, func(): var p := _vers_th(0.5) + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7)) * float(k % 3 != 0); cercle(p, 2.6, 0.75, _d() * 0.8, {"fx": "lumiere", "col": Color.from_hsv(fmod(k * 0.13, 1.0), 0.55, 1.0), "h": 60.0, "lourd": false}))
func m_charge() -> void: var v := _vers_th() - global_position; v.y = 0; act["fonce"] = v.normalized() * 30.0; act.td = act.ti + minf(v.length() / 30.0 + 0.25, 1.3); Son.jouer("marteau_souffle", centre(), 6.0, 0.5); Fx.i.gerbe("poussiere", sol(), -av(), 2.4)
func m_cor() -> void: Son.jouer("heimdall_cor", centre(), 5.0); anneau(sol(), 40.0, _d() * 0.6, 20.0, Color(1, 0.8, 0.4)); for k in 3: var a := randf() * TAU; Jeu.i.creer("draugr", arene + Vector3(cos(a), 0, sin(a)) * 16.0, "boss", true)
func m_ailes() -> void: for k in 9: var a := lac + (k - 4) * 0.22; boule(centre() + Vector3.UP * 1.5, Vector3(sin(a), -0.10, cos(a)) * 26.0, 0.7, _d() * 0.7, {"col": Color(1.0, 0.7, 0.3), "t": "etincelles"}); Son.jouer("lance", centre())
# --- La Mère ---
func m_racines() -> void: Son.jouer("mere_corde", centre()); for k in 6: _plus(k * 0.28, func(): cercle(_vers_th(0.3), 2.8, 0.75, _d() * 0.8, {"fx": "racine", "h": 7.0}))
func m_racines2() -> void: for k in 14: var a := k * TAU / 14.0; for j in 2: cercle(arene + Vector3(cos(a), 0, sin(a)) * (10.0 + j * 9.0), 3.0, 0.8 + j * 0.5, _d() * 0.8, {"fx": "racine", "h": 7.0})
func m_balaye() -> void: cone(14.0, 1.7, _d()); Son.jouer("marteau_souffle", centre(), 6.0, 0.5); Fx.i.secouer(0.5); Fx.i.gerbe("poussiere", sol() + av() * 8.0, Vector3.UP, 3.0)
func m_corde() -> void:
	var a := mod.pos_os("main_d") if mod.os("main_d") >= 0 else centre(); var b := th().centre(); Son.jouer("mere_corde", b, 3.0); Fx.i.eclair(a, b, Color(0.35, 0.22, 0.12), 0.35, 0.5, 0, 0.25); if th().inv <= 0.0 and b.distance_to(a) < 60.0: th().velocity = (global_position + av() * 9.0 - th().global_position).limit_length(30.0) * 1.7 + Vector3.UP * 6.0; th().degats(_d() * 0.4, a, {"lourd": false}); cercle(global_position + av() * 9.0, 5.0, 0.95, _d(), {})
func m_pendus() -> void: Jeu.i.replique("m02", 25.0); for k in 2 + phase: var a := randf() * TAU; Jeu.i.creer("pendu_", arene + Vector3(cos(a), 0, sin(a)) * randf_range(9, 20), "boss", true)
func m_hurle() -> void: Son.jouer("mere_cri", centre(), 5.0); Jeu.i.voile("aber", 0.03, 1.2); anneau(sol(), 34.0, _d() * 0.8, 15.0); _plus(0.7, func(): anneau(sol(), 34.0, _d() * 0.8, 15.0))
# --- Hrungnir ---
func p_poing() -> void: cercle(_vers_th(0.5), 9.5, act.ti, _d() * 1.2, {"h": 14.0})
func m_poing() -> void: Fx.i.secouer(1.1); Son.jouer("impact_sol", th().global_position, 6.0, 0.7)
func m_pietine() -> void: anneau(sol(), 48.0, _d() * 0.8, 24.0, Color(0.6, 0.7, 0.8)); Fx.i.secouer(1.0); Fx.i.gerbe("neige", sol(), Vector3.UP, 5.0); Son.jouer("hrungnir_pas", sol(), 5.0)
func m_rocs() -> void: for k in 3 + phase: _plus(k * 0.35, func(): var a := centre() + Vector3.UP * 8.0; var b := _vers_th(1.0); var T := 1.5; boule(a, (b - a) / T + Vector3.UP * 0.5 * 16.0 * T, 2.4, _d(), {"g": 16.0, "roc": true, "zone": 5.0}); cercle(b, 5.0, T, 0.0, {"fx": ""}))
func m_blizzard() -> void: mo.tempete = 2.6; Son.jouer("hrungnir_cri", centre(), 6.0); Jeu.i.replique("g02", 60.0); for k in 3: var a := randf() * TAU; Jeu.i.creer("varg", arene + Vector3(cos(a), 0, sin(a)) * 30.0, "boss", true)
func m_seisme() -> void:
	Fx.i.secouer(1.3)
	for k in 3: _plus(k * 0.55, func(): anneau(sol(), 60.0, _d() * 0.7, 26.0, Color(0.6, 0.75, 0.9)); Son.jouer("impact_sol", sol(), 5.0, 0.7))
	for k in 10: _plus(randf() * 1.6, func(): cercle(th().global_position + Vector3(randf_range(-16, 16), 0, randf_range(-16, 16)), 3.0, 0.9, _d() * 0.7, {}))
# --- Le serpent ---
func p_morsure() -> void: cercle(_vers_th(0.6), 7.0, act.ti, _d() * 1.2, {"h": 14.0, "col": Color(0.3, 1.0, 0.6)})
func m_morsure() -> void: Fx.i.secouer(1.0); Son.jouer("serpent_cri", centre(), 4.0)
func m_vague() -> void:
	Son.jouer("serpent_eau", centre(), 6.0); var d := av(); var r := d.cross(Vector3.UP); for k in 13: _plus(k * 0.11, func():
		var p := global_position + d * (12.0 + k * 5.6); for j in 5: var q := p + r * (j - 2) * 9.0; q.y = maxf(mo.hp(q), mo.eau); if q.y < 9.0: Fx.i.gerbe("eau", q, Vector3.UP + d * 0.6, 2.6, {"n": 1})
		var v := th().global_position - p; if absf(v.dot(d)) < 3.4 and absf(v.dot(r)) < 24.0 and v.y < 4.5: th().degats(_d() * 0.8, p, {"lourd": true, "recul": 15.0, "imparable": true}))
func m_venin() -> void: for k in 5 + phase * 2: _plus(k * 0.14, func(): var a := centre(); var b := th().global_position + Vector3(randf_range(-11, 11), 0, randf_range(-11, 11)) * float(k > 0); var T := 1.15; boule(a, (b - a) / T + Vector3.UP * 0.5 * 14.0 * T, 1.0, _d() * 0.6, {"g": 14.0, "zone": 3.6, "col": Color(0.20, 0.50, 0.24, 0.6), "t": "vide"}))
func m_plonge() -> void:
	Son.jouer("serpent_eau", centre(), 6.0); Fx.i.gerbe("eau", Vector3(global_position.x, mo.eau, global_position.z), Vector3.UP, 5.0); _ex["plonge"] = 3.4; act.td = act.ti + 3.6; var a := randf_range(-0.9, 0.9); _plus(1.7, func(): global_position = maison + Vector3(sin(a) * 40.0, 0, 0); Fx.i.gerbe("eau", Vector3(global_position.x, mo.eau, global_position.z), Vector3.UP, 5.0); Son.jouer("serpent_cri", global_position + Vector3.UP * 8.0, 5.0)); for k in 3: Jeu.i.creer("draugr", arene + Vector3(randf_range(-20, 20), 0, 14.0 + randf_range(-4, 8)), "boss", true)
func m_foudre_noire() -> void: mo.tempete = 2.0; for k in 12: _plus(k * 0.2, func(): cercle(_vers_th(0.4) + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9)) * float(k % 3 != 0), 3.4, 0.7, _d() * 0.8, {"fx": "foudre", "col": Color(0.3, 1.0, 0.6), "h": 60.0}))
# --- Níðhöggr ---
func m_croque() -> void: cone(8.5, 0.9, _d() * 1.15); Son.jouer("os_brise", centre(), 4.0, 0.7); Fx.i.secouer(0.6)
func m_queue() -> void: cone(13.0, 3.2, _d() * 0.9); anneau(sol(), 22.0, _d() * 0.5, 18.0); Fx.i.gerbe("gravats", sol(), Vector3.UP, 2.4)
func m_souffle() -> void: Son.jouer("nidhogg_souffle", centre(), 5.0); act.td = act.ti + 1.9; act["tourne"] = 0.0; for k in 15: _plus(k * 0.11, func(): var v := (th().centre() - centre()).normalized(); lac = lerp_angle(lac, atan2(v.x, v.z), 0.14); var d := (av() * 0.8 + v * 0.35).normalized(); boule(centre() + av() * 2.0, d * 24.0 + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), 1.1, _d() * 0.42, {"col": Color(0.36, 0.52, 0.12, 0.42), "t": "vide", "lourd": false, "vie": 1.3}))
func m_plafond_() -> void: Son.jouer("nidhogg_cri", centre(), 6.0); Fx.i.secouer(1.2); for k in 16: _plus(k * 0.13, func(): var p := _vers_th(0.3) + Vector3(randf_range(-13, 13), 0, randf_range(-13, 13)) * float(k % 4 != 0); cercle(p, 2.8, 0.95, _d() * 0.8, {}); _plus(0.55, func(): Fx.i.morceau(randi() % 3, Vector3(p.x, mo.haut(p) - 1.0, p.z), Vector3(0, -22, 0), 3.4)))
func m_nuee() -> void: for k in 3: var p := th().global_position + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12)); var e := Jeu.i.creer("rampant", p, "boss", false); if e: e.plafond = true; e.global_position.y = mo.haut(p) - 0.2; e.etat = EMBUSCADE; e.alerte = 9.0
# --- L'Imitateur ---
func _coup_trois() -> void:
	if proche(th().centre()) < 2.6 and (th().global_position - global_position).normalized().dot(av()) > 0.2: th().degats(_d() * 0.8, global_position, {"lourd": act.get("k", 0) == 2, "recul": 12.0})
	Son.jouer("marteau_souffle", centre(), 0.0, 0.8); act["k"] = act.get("k", 0) + 1; if act.k < 3: var a: String = ["leg1", "leg2", "leg4"][act.k]; _plus(0.16, func(): if etat == ATTAQUE and act.get("m") == "trois": _jouer(a, 0.06, 1.15, true); t = 0.1; act.td = mod.duree(a) / 1.15 + 0.2; velocity = av() * 11.0)
func m_trois() -> void: velocity = av() * 9.0
func m_lance() -> void: var a := centre() + av(); var v := (th().centre() - a).normalized(); mjn.visible = false; boule(a, v * 46.0, 0.6, _d(), {"mj": self, "col": NOIR, "t": "foudre", "retour": true}); Son.jouer("marteau_lancer", a, 0.0, 0.8)
func m_eclair_n() -> void: var n := 1 + phase; for k in n: _plus(k * 0.38, func(): var a := centre() + av(); var b := _vers_th(0.0) + Vector3.UP; Fx.i.eclair(a, b, NOIR, 0.05, 0.22, 0, 0.05); _plus(0.24, func(): Son.jouer("eclair", a); trait_(a, a + (b - a) * 1.4, 0.7, _d() * 0.75, NOIR, 0.35)))
func m_tombe_() -> void: var p := _vers_th(0.3); Fx.i.eclair(centre(), centre() + Vector3.UP * 40.0, NOIR, 0.5, 0.4, 4); global_position.y += 40.0; act.td = act.ti + 1.4; cercle(p, 6.0, 0.8, _d() * 1.2, {"fx": "foudre", "col": NOIR}); _plus(0.78, func(): global_position = th().sol_sous(p); velocity = Vector3.ZERO; mod.jouer("atterrit_lourd", 0.02, 1.0, true); anneau(p, 18.0, _d() * 0.6, 18.0, NOIR))
func m_pas() -> void:
	var a := centre(); var d := -th().av() if randf() < 0.6 else th().av(); var p := th().global_position + d * (rayon + 2.4); if mo.hp(p) < -900.0: p = th().global_position - d * 2.0
	if mo.hp(p) < -900.0: return
	global_position = Vector3(p.x, mo.hp(p), p.z); Fx.i.eclair(a, centre(), NOIR, 0.4, 0.3, 4); Fx.i.gerbe("vide", centre(), Vector3.UP, 1.4 * maxf(1.0, hauteur / 4.0)); Son.jouer("teleport", centre(), 0.0, 0.75); var v := th().global_position - global_position; lac = atan2(v.x, v.z); att_t = 0.25
func m_pluie() -> void: mo.tempete = 1.6; for k in 8 + phase * 4: _plus(k * 0.15, func(): cercle(_vers_th(0.35) + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8)) * float(k % 3 != 0), 3.0, 0.7, _d() * 0.75, {"fx": "foudre", "col": NOIR, "h": 60.0}))
func m_trou() -> void:
	var c := th().global_position + Vector3.UP * 3.0; var n := Jeu.i.panneau(c, 6.0, 0.0, NOIR); Son.jouer("trou_noir_fin", c, 0.0, 0.7); for k in 44: _plus(k * 0.06, func(): var v := c - th().centre(); if v.length() < 17.0 and th().etat != Thor.CINE: th().velocity += v.normalized() * 2.6; if v.length() < 2.4 and k % 6 == 0: th().degats(_d() * 0.3, c, {"imparable": true}))
	_plus(2.8, func(): n.queue_free(); Fx.i.onde(c, 14.0, NOIR, 0.5, 0.5, 1.3, false); if c.distance_to(th().centre()) < 7.0: th().degats(_d(), c, {"lourd": true, "recul": 18.0}))
# --- Celui Qui Regarde ---
func m_main() -> void: cone(12.0, 1.2, _d()); Fx.i.secouer(0.7); Son.jouer("impact_sol", sol() + av() * 7.0, 3.0); mo.cratere(sol() + av() * 8.0, 4.5, 1.0, NOIR, 0.5); if phase > 1: anneau(sol(), 30.0, _d() * 0.6, 20.0, NOIR)
func m_oeil_() -> void: Son.jouer("regard_oeil", centre(), 4.0); act.td = act.ti + 1.9; act["tourne"] = 0.0; var K := {"b": th().centre()}; for k in 26: _plus(k * 0.07, func():
		var a := mod.pos_os("tete"); K.b = K.b.lerp(th().centre(), 0.17); var d: Vector3 = (K.b - a).normalized(); var b := a + d * minf(mo.rayon(a, d, 90.0, 1.5), 90.0); if k < 7: Fx.i.eclair(a, b, NOIR, 0.06, 0.09, 0, 0.02); return
		Fx.i.eclair(a, b, Color(1, 0.7, 0.75), 0.5, 0.1, 1, 0.05); Fx.i.lumiere(b, NOIR, 7.0, 13.0, 0.12); if k % 3 == 0: Fx.i.gerbe("etincelles", b, -d, 0.9, {"n": 0, "col": NOIR}); mo.cratere(b, 2.0, 0.4, NOIR); mo.decor.frapper(b, 1.5, 3.0, d)
		if Geometry3D.get_closest_point_to_segment(th().centre(), a, b).distance_to(th().centre()) < 1.1: th().degats(_d() * 0.28, a, {"imparable": k % 5 == 0}))
func m_ombres() -> void: Son.jouer("regard_present", null, 4.0); for k in 1 + phase: var a := randf() * TAU; Jeu.i.creer("ombre", th().sol_sous(arene + Vector3(cos(a), 0, sin(a)) * 18.0), "boss", true)
func m_lances_n() -> void: for k in 12: _plus(0.1 + k * 0.12, func(): var a := centre() + Vector3(randf_range(-9, 9), randf_range(6, 11), randf_range(-9, 9)); var b := _vers_th(0.12) + Vector3.UP * 0.6; Fx.i.eclair(a, b, NOIR, 0.05, 0.42, 0, 0.0); _plus(0.42, func(): trait_(a, b, 0.8, _d() * 0.55, NOIR, 0.32); Son.jouer("lance", b, -3.0)))
func m_croix() -> void: for j in 1 + int(phase > 2): _plus(j * 0.9, func(): var o := arene if randf() < 0.4 else th().global_position; var r := randf() * PI; for k in 4: var a := r + k * PI * 0.5; for q in 7: cercle(o + Vector3(cos(a), 0, sin(a)) * q * 5.0, 2.9, 0.95 + q * 0.05, _d() * 0.8, {"fx": "lumiere", "col": NOIR, "h": 40.0}))
func _bouger(dt: float) -> void:
	if genre == "serpent":
		var b: float = _ex.get("plonge", 0.0); if b > 0.0: _ex.plonge = b - dt
		var but := 44.0 if b > 0.6 else 0.0; _prof = lerpf(_prof, but, 1.0 - exp(-dt * 2.6)); global_position.y = mo.eau - FOND - _prof; if mort: _prof = lerpf(_prof, 48.0, dt * 0.25)
		return
	if genre == "imitateur" and etat == ATTAQUE and act.get("m") == "tombe_" and global_position.y > mo.hp(global_position) + 15.0: velocity = Vector3.ZERO; return
	super(dt); var d := global_position - arene; d.y = 0.0; if d.length() > ar - 3.0 and not mort: var q := arene + d.limit_length(ar - 3.0); global_position.x = q.x; global_position.z = q.z
var _rt := 0.0
func _retenir(dt: float) -> void: # la gueule du serpent s'arrête sur Thor au lieu de le traverser et d'avaler la caméra
	if genre != "serpent" or mort: return
	var v := av(); var g: Transform3D = mod.sk.global_transform * mod.sk.get_bone_global_pose(mod.os("tete")); var z := g.basis.z; var bout := g.origin + z * 8.4 - mod.global_position; var th_ := th().global_position - global_position; var lat := absf(th_.dot(v.cross(Vector3.UP)))
	var trop := maxf(0.0, bout.dot(v) - (th_.dot(v) - 1.2)) if lat < 14.0 and th_.dot(v) > 8.0 else 0.0; _rt = maxf(trop, lerpf(_rt, trop, 1.0 - exp(-dt * 5.0))) if trop < _rt else trop; mod.global_position = global_position - v * minf(_rt, 30.0)
func _afficher(dt: float, l: float) -> void: super(dt, minf(l, 100.0)); _retenir(dt); if final_ and not mort: mod.param("fiss", 0.75 + 0.1 * sin(mo.temps * 9.0))
