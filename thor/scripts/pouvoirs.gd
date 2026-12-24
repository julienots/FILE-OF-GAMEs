class_name Pouvoirs extends Node
## Tous les pouvoirs. Chaque entrée : nom, forme, foudre, recharge, geste, description.
const P := {
	"eclair": ["Éclair dirigé", 1, 14, 1.2, "sort_bras", "Un trait de foudre vers la cible. Il saute de proche en proche."], "frappe_sol": ["Frappe au sol", 1, 20, 4.0, "sort_sol", "Le marteau ouvre la terre et soulève ce qui s'y tient."], "colonne": ["Appel de la foudre", 1, 26, 6.0, "sort_ciel", "Trois éclairs tombent devant toi."],
	"teleport": ["Pas de foudre", 2, 12, 1.4, "", "Tu deviens l'éclair jusqu'à la cible."], "orage": ["Orage vivant", 2, 40, 16.0, "sort_ciel", "L'orage te suit et frappe seul."], "tornade": ["Tornade", 2, 34, 13.0, "sort_bras", "Elle avance, aspire, et prend la foudre si on l'y jette."], "poings": ["Mille coups", 2, 24, 14.0, "transfo", "Tes poings portent la foudre et ne s'arrêtent plus."],
	"gravite": ["Poids nul", 3, 28, 10.0, "sort_sol", "Les corps montent. Puis ils retombent."], "telekinesie": ["Main d'Odin", 3, 22, 5.0, "sort_bras", "Arrache des rochers et les jette."], "temps_lent": ["Sable d'Odin", 3, 36, 18.0, "sort_canal", "Le monde ralentit. Pas toi."], "lances": ["Pluie de Gungnir", 3, 32, 9.0, "sort_ciel", "Neuf lances. Elles ne ratent pas."], "einherjar": ["Einherjar", 3, 46, 26.0, "sort_ciel", "Trois morts d'Odin se battent pour toi."], "bouclier": ["Rempart doré", 3, 30, 16.0, "sort_canal", "Il tient, puis il rend ce qu'il a pris."], "jugement": ["Jugement", 3, 60, 30.0, "sort_ciel", "Le ciel tombe sur un cercle entier."],
	"matiere": ["Pierre vive", 4, 26, 9.0, "sort_bras", "Les ennemis deviennent pierre. La pierre se brise."], "faille": ["Faille", 4, 24, 7.0, "sort_bras", "Une porte s'ouvre ici, une autre là-bas."], "doubles": ["Doubles", 4, 38, 20.0, "sort_canal", "Deux ombres de toi répètent tes coups."], "temps_stop": ["Arrêt du temps", 4, 60, 28.0, "sort_canal", "Tout s'arrête. Les coups attendent, puis arrivent ensemble."], "desintegration": ["Désagrégation", 4, 44, 14.0, "sort_bras", "Un rayon qui défait ce qu'il touche."], "chaines": ["Chaînes de Gleipnir", 4, 26, 9.0, "sort_sol", "Elles sortent du sol et ne cèdent pas."], "prescience": ["Prescience", 4, 24, 18.0, "sort_canal", "Tu vois les coups avant qu'ils partent. Les secrets aussi."], "muraille": ["Terre levée", 4, 20, 6.0, "sort_sol", "Le sol se dresse en mur, ou te porte vers le haut."],
	"trou_noir": ["Trou noir", 5, 60, 20.0, "sort_bras", "Il avale les corps, les pierres, la lumière."], "absorption": ["Absorption", 5, 10, 12.0, "sort_canal", "Tu bois les attaques. Elles deviennent ta foudre."], "meteores": ["Météores", 5, 55, 18.0, "sort_ciel", "Le ciel se vide sur eux."], "distorsion": ["Distorsion", 5, 30, 8.0, "sort_bras", "L'espace se plie et les écrase."], "pas_du_vide": ["Pas du vide", 5, 20, 3.0, "", "Tu es là-bas. Tu y as toujours été."], "forteresse": ["Forteresse noire", 5, 40, 22.0, "sort_sol", "Des aiguilles de vide jaillissent tout autour."], "ciel": ["Changer le ciel", 5, 25, 12.0, "sort_ciel", "Ouvre ou déchaîne la tempête. Chaque éclair choisit une cible."],
	"foudre_absolue": ["Foudre absolue", 6, 40, 6.0, "sort_bras", "Un fleuve de foudre, sans fin."], "tempete_monde": ["Tempête-monde", 6, 60, 24.0, "sort_ciel", "L'orage couvre tout ce que tu vois."], "effacement": ["Effacement", 6, 80, 30.0, "sort_canal", "Les faibles n'ont jamais existé."], "reconstruction": ["Reconstruction", 6, 40, 16.0, "sort_sol", "Les murs se relèvent. Toi aussi."], "colosse": ["Colosse", 6, 70, 32.0, "sort_ciel", "Toi, mais à la taille des montagnes."], "arme_cosmique": ["Lame d'étoile", 6, 50, 14.0, "sort_ciel", "Une épée de lumière fend l'horizon."]}
var th: Thor; var rech := {}; var choix := ["eclair", "frappe_sol"]; var poings := 0.0; var actifs: Array[Dictionary] = []; var _en := ""; var _canal := 0.0; var bouclier := 0.0; var boucl_pris := 0.0; var absorption := 0.0; var _bu := {}; var doubles: Array[Perso] = []; var _dt_doubles := 0.0; var prescience := 0.0; var gratuit := false
func preparer(t: Thor) -> void: th = t; var c = Etat.s.get("choix"); if c is Array and c.size() == 2 and P.has(c[0]) and P.has(c[1]): choix = c.duplicate()
func dispo(id: String) -> bool: return P[id][1] <= Etat.s.formes and (P[id][1] == th.forme or th.forme == 6 or P[id][1] == 1)
func liste() -> Array:
	var L := []; for id in P: if P[id][1] == th.forme: L.append(id)
	return L
func forme_change() -> void: # la forme amène ses propres pouvoirs ; ceux d'avant restent dans la roue
	var L := liste(); if P[choix[0]][1] == th.forme: return
	var c: Array = Etat.s.get("favoris", {}).get(str(th.forme), []); choix = c.duplicate() if c.size() == 2 else [L[0], L[1]]
func choisir(n: int, id: String) -> void:
	if choix[1 - n] == id: choix[1 - n] = choix[n]
	choix[n] = id; if not Etat.s.has("favoris"): Etat.s["favoris"] = {}
	Etat.s.favoris[str(th.forme)] = choix.duplicate(); Etat.s["choix"] = choix.duplicate()
func cout(id: String) -> float: return P[id][2]
func reste(id: String) -> float: return clampf(rech.get(id, 0.0) / maxf(P[id][3], 0.1), 0.0, 1.0)
func duree(x: float) -> float: return x * (1.0 + Etat.bonus("duree"))
func lancer(n: int) -> bool: return lancer_id(choix[n])
func lancer_id(id: String) -> bool:
	if not th.etat in [Thor.SOL, Thor.AIR, Thor.VOL] and not (th.etat == Thor.ACTION and th.act.get("libre", false) and not th.act.has("sort")): return false
	if not dispo(id) or th.saisi: return false
	if rech.get(id, 0.0) > 0.0 or (th.foudre < cout(id) and not gratuit): Son.jouer("ui_retour", null, -8.0); return false
	if not gratuit: th.foudre -= cout(id); rech[id] = P[id][3] * maxf(0.35, 1.0 - Etat.bonus("recharge")) * (0.35 if Etat.s.libre else 1.0)
	_en = id; th.combat = 6.0; var c := th.viser(45.0, 0.9, true); if c: th._tourner(c.global_position - th.global_position)
	else: th._tourner(th.cam.av())
	var g: String = P[id][4]
	if g == "": call("p_" + id); return true
	var vol := th.etat == Thor.VOL or (not th.au_sol and th.etat != Thor.AIR); th.etat = Thor.ACTION; th._te = 0.0; th.act = {"sort": id, "vol": vol, "td": 1.4, "fait": false, "libre": false}; th.corps.jouer(g, 0.08, 1.35 if g != "transfo" else 2.4, true); var im := th.corps.impacts(g); th.act["ti"] = (float(im[0]) if im.size() else th.corps.duree(g) * 0.4) / th.corps.vit; th.act.td = th.corps.duree(g) / th.corps.vit + 0.1; if randf() < 0.6: Son.jouer("effort", th.centre(), -2.0)
	return true
func pendant(_dt: float) -> void: if not th.act.fait and th._te >= th.act.ti: th.act.fait = true; geste()
func geste() -> void: if _en != "": var e := _en; _en = ""; th.act["libre"] = true; call("p_" + e); Etat.vib(80, 0.8)
# --- outils ---
func _c(ouv := 0.9, L := 60.0) -> Ennemi: return th.viser(L, ouv, true)
func _but(L := 40.0, ouv := 0.9) -> Vector3: # point visé, au sol
	var c := _c(ouv, L); if c: return c.sol()
	var d := th._vers_visee(L); var x := minf(Monde.i.rayon(th.centre(), d, L, 1.0), L); return th.sol_sous(th.centre() + d * x)
func _fx() -> Fx: return Fx.i
func _col() -> Color: return th.couleur()
func _s() -> float: return th.sort()
func _zone(p: Vector3, r: float, d: float, o := {}) -> int: return Jeu.i.degats_zone(p, r, d, o)
func _durer(id: String, t: float, f: Callable, fin := Callable()) -> Dictionary: var a := {"id": id, "t": 0.0, "d": t, "f": f, "fin": fin, "k": {}}; actifs.append(a); return a
func tout_arreter() -> void:
	for a in actifs: if a.fin.is_valid(): a.fin.call(a)
	actifs.clear(); poings = 0.0; bouclier = 0.0; absorption = 0.0; prescience = 0.0; Jeu.i.tps = 1.0; th.fdm = 1.0; _vider_doubles()
func _process(dt: float) -> void:
	if th == null: return
	for k in rech: rech[k] = maxf(0.0, rech[k] - dt)
	poings = maxf(0.0, poings - dt); prescience = maxf(0.0, prescience - dt); absorption = maxf(0.0, absorption - dt)
	if bouclier > 0.0: bouclier -= dt; if bouclier <= 0.0: _rendre()
	for k in range(actifs.size() - 1, -1, -1):
		var a := actifs[k]; a.t += dt; a.f.call(a, dt)
		if a.t >= a.d: actifs.erase(a); if a.fin.is_valid(): a.fin.call(a)
	_suivre_doubles(dt)
# --- défense passive ---
func pare(d: float, src: Vector3) -> bool:
	if absorption > 0.0: th.foudre = minf(Etat.foudre_max(), th.foudre + d * 1.5); th.soigner(d * 0.35); th.ulti = minf(100.0, th.ulti + d * 0.3); _fx().eclair(src, th.centre(), _col(), 0.2, 0.3, 2); Son.jouer("absorbe", th.centre(), -4.0); return true
	if bouclier > 0.0: boucl_pris += d; if not _bu.is_empty(): _bu.choc = 1.2
	if bouclier > 0.0: Son.jouer("bouclier", th.centre(), -8.0, 1.4); return true
	return false
func _rendre() -> void: var r := 7.0 + minf(boucl_pris * 0.08, 6.0); _fx().onde(th.global_position, r * 1.3, _col(), 0.6, 4.0); _zone(th.global_position, r, 12.0 + boucl_pris * 0.9, {"type": "foudre", "recul": 14.0, "leve": 5.0, "etourdi": 1.2}); _fx().secouer(0.5); Son.jouer("onde", th.global_position)
# --- forme 1 ---
func chaine(a: Vector3, e: Ennemi, d: float, sauts: int, col: Color, large := 0.2) -> void:
	var vus := {}; var p := a; var c := e
	while c != null and sauts >= 0:
		vus[c] = 1; var q := c.point(p); _fx().eclair(p, q, col, large, 0.34, 4); _fx().gerbe("foudre", q, Vector3.UP, 0.8, {"col": col}); var k := 1.0; if Monde.i.mouille(c.global_position) > 0.05 or c.metal: k = 1.4 + Etat.bonus("conduit"); th.conduire(q, 9.0)
		c.degats(d * k, p, {"type": "foudre", "recul": (q - p).normalized() * 3.0, "etourdi": 0.6, "p": q}); p = q; d *= 0.8; large *= 0.8; sauts -= 1; var b: Ennemi = null; var bd := 12.0
		for x in Jeu.i.ennemis: if not x.mort and not vus.has(x): var l := x.proche(p); if l < bd: bd = l; b = x
		c = b
func p_eclair() -> void:
	var c := _c(0.7); var o := th.mj.global_position if th.mj.en_main() else th.main_d(); _fx().lumiere(o, _col(), 8.0, 18.0, 0.25); Son.jouer("eclair", o); Monde.i.eclairer(th.av() + Vector3.UP, Fx.v3(_col()), 0.55); _fx().secouer(0.25)
	if c: chaine(o, c, 24.0 * _s(), 1 + int(Etat.bonus("chaine")) + int(th.forme >= 2), _col(), 0.26)
	else: var d := th._vers_visee(45.0); var x := minf(Monde.i.rayon(o, d, 45.0), 45.0); var q := o + d * x; _fx().eclair(o, q, _col(), 0.26, 0.34, 4); _impact_f(q, d)
	_electriser(o, c.centre() if c else o + th._vers_visee(45.0) * 40.0)
func _impact_f(q: Vector3, d: Vector3) -> void: _fx().gerbe("foudre", q, -d, 1.0, {"col": _col()}); _fx().gerbe("gravats", q, -d, 0.7); Monde.i.decor.frapper(q, 2.0, 3.0 * _s(), d); if Monde.i.mouille(q) > 0.05: th.conduire(q, 8.0)
func _electriser(a: Vector3, b: Vector3) -> void: # foudre jetée dans une tornade ou un trou noir : combinaison
	for k in actifs: if k.id in ["tornade", "trou_noir"] and not k.k.get("elec", false): var p: Vector3 = k.k.p; if Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p) < 7.0: k.k["elec"] = true; Jeu.i.exploit("combinaison"); _fx().lumiere(p, _col(), 9.0, 20.0, 0.5); Son.jouer("tonnerre_proche", p)
func p_frappe_sol() -> void: th.choc_sol(th.sol_sous(th.global_position + th.av() * 1.4), 7.5 + th.forme * 0.4, 26.0 * _s(), 1.4); for k in 5: var a := th.lac + (k - 2) * 0.32; for j in 3: _fx().gerbe("gravats", th.sol_sous(th.global_position + Vector3(sin(a), 0, cos(a)) * (4.0 + j * 3.0)), Vector3.UP, 0.8)
func p_colonne() -> void:
	Son.jouer("orage_boucle", null, -20.0); var c := _but(26.0); for k in 3: var p := th.sol_sous(c + Vector3(randf_range(-3.5, 3.5), 0, randf_range(-3.5, 3.5)) * float(k > 0)); _plus_tard(0.12 + k * 0.17, func(): _fx().foudroie(p, _col(), 1.0); _zone(p, 4.6, 22.0 * _s(), {"type": "foudre", "leve": 5.0, "etourdi": 0.9, "recul": 4.0}); Monde.i.decor.frapper(p, 3.0, 5.0); _electriser(p, p + Vector3.UP * 20.0))
func _plus_tard(t: float, f: Callable) -> void: _durer("diff", t, func(_a, _d): pass, func(_a): f.call())
# --- forme 2 ---
func p_teleport() -> void:
	var c := _c(1.0, 55.0); var p := th.global_position + th._vers_visee(26.0) * 24.0
	if c: var d := c.global_position - th.global_position; p = c.global_position - d.normalized() * (c.rayon + 1.7); p.y = c.global_position.y + (c.hauteur * 0.3 if c.grand else 0.0)
	th._teleflash(p); if c: th._tourner(c.global_position - th.global_position); c.degats(18.0 * _s(), th.global_position, {"type": "foudre", "recul": th.av() * 4.0, "etourdi": 0.9}); _fx().onde(th.sol_sous(th.global_position), 5.0, _col(), 0.45, 1.4)
	th.inv = 0.35; Etat.vib(50, 0.8)
func p_orage() -> void:
	Son.boucle("orage", "orage_boucle", th, -4.0); _durer("orage", duree(10.0), func(a, dt):
		Monde.i.tempete = 1.0; a.k["n"] = a.k.get("n", 0.3) - dt
		if a.k.n < 0.0:
			a.k.n = 0.42; var L := Jeu.i.proches(th.global_position, 24.0); var p := th.sol_sous(th.global_position + Vector3(randf_range(-14, 14), 0, randf_range(-14, 14)))
			if L.size(): p = L.pick_random().sol()
			_fx().foudroie(p, _col(), 0.75, randf() < 0.4, randf() < 0.6); _zone(p, 3.6, 12.0 * _s(), {"type": "foudre", "etourdi": 0.6, "leve": 2.0, "recul": 2.0}), func(_a): Son.arreter("orage"))
func p_tornade() -> void: _tornade(th.sol_sous(th.global_position + th.av() * 3.0), th.av(), duree(7.5), 9.0, 7.0)
func _tornade(p: Vector3, d0: Vector3, t: float, r: float, dps: float) -> void:
	var fx := _fx(); var id := "tor%d" % randi(); var n := Node3D.new(); Jeu.i.add_child(n); n.global_position = p; Son.boucle(id, "tornade_boucle", n)
	var g: Array = []; for k in 3: g.append(fx.gerbe("poussiere", p, Vector3.UP, 1.5 + k * 0.7, {"boucle": true, "tenue": t, "spire": 5.5 - k, "rayon": 2.0 + k * 1.8, "vit": 9.0, "cone": 0.22, "grav": 2.0, "duree": 1.6, "suit": n, "dec": Vector3.UP * k * 3.0, "n": 2}))
	g.append(fx.gerbe("gravats", p, Vector3.UP, 1.2, {"boucle": true, "tenue": t, "spire": 6.0, "rayon": 3.0, "vit": 8.0, "cone": 0.25, "grav": 1.0, "suit": n, "n": 1})); g.append(fx.gerbe("foudre", p, Vector3.UP, 1.3, {"boucle": true, "tenue": t, "spire": 7.0, "rayon": 2.4, "cone": 0.3, "grav": 3.0, "vit": 9.0, "duree": 1.1, "suit": n, "col": _col()}))
	var a := _durer("tornade", t, func(a, dt):
		var q: Vector3 = a.k.p; var c: Ennemi = null; var L := Jeu.i.proches(q, 26.0); if L.size(): c = L[0]
		var d: Vector3 = a.k.d
		if c: d = d.lerp((c.global_position - q).normalized(), dt * 1.2).normalized(); a.k.d = d
		q = th.sol_sous(q + Vector3(d.x, 0, d.z) * 6.5 * dt); a.k.p = q; n.global_position = q; a.k["n"] = a.k.get("n", 0.0) - dt; var ct: bool = a.k.n < 0.0; if ct: a.k.n = 0.35; Monde.i.decor.frapper(q + Vector3.UP * 2.0, r * 0.4, 1.6)
		for e in L: if e.proche(q) < r: e.attirer(q + Vector3.UP * 5.0, 26.0 * dt, true); if ct: e.degats(dps * 0.35 * _s() * (2.2 if a.k.get("elec", false) else 1.0), q, {"type": "foudre" if a.k.get("elec", false) else "vent", "leve": 3.0, "etourdi": 0.5}); if a.k.get("elec", false): fx.eclair(q + Vector3.UP * 5.0, e.centre(), _col(), 0.12, 0.25, 3)
		if a.k.get("elec", false) and randf() < dt * 9.0: fx.eclair(q + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), q + Vector3(randf_range(-5, 5), 14, randf_range(-5, 5)), _col(), 0.2, 0.2, 5), func(_a): Son.arreter(id); n.queue_free())
	a.k["p"] = p; a.k["d"] = d0
func lame_vent(p: Vector3, d: Vector3) -> void: _tornade(th.sol_sous(p), d, 1.7, 5.0, 26.0)
func p_poings() -> void: poings = duree(9.0); th.fdm = 1.35; _fx().onde(th.global_position, 7.0, _col(), 0.5, 3.0); Son.jouer("cri_guerre", th.centre()); _zone(th.global_position, 6.0, 10.0 * _s(), {"type": "foudre", "recul": 9.0, "etourdi": 0.8}); _durer("poings", poings, func(a, dt): a.k["n"] = a.k.get("n", 0.0) - dt; if a.k.n < 0.0: a.k.n = 0.3; _fx().gerbe("foudre", th.main_d(), Vector3.UP, 0.35, {"col": _col(), "n": 0}), func(_a): th.fdm = 1.0)
# --- forme 3 ---
func p_gravite() -> void:
	var c := _but(30.0); var fx := _fx(); Son.jouer("gravite", c); fx.sceau(c, 11.0, 1, _col(), duree(4.0), 0.9); for k in 22: fx.morceau(randi() % 3, c + Vector3(randf_range(-9, 9), 0.3, randf_range(-9, 9)), Vector3(0, randf_range(9, 14), 0), randf_range(0.4, 1.3))
	_durer("gravite", duree(3.6), func(a, dt):
		for e in Jeu.i.proches(c, 11.5):
			if not e.grand: e.leviter(c.y + 4.5 + 1.2 * sin(a.t * 2.0 + e.get_index()), dt)
			else: e.lent = 0.4
		if randf() < dt * 8.0: fx.gerbe("ames", th.sol_sous(c + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))), Vector3.UP, 0.8, {"col": _col(), "n": 0}), func(_a): _choc_retour(c))
func _choc_retour(c: Vector3) -> void:
	_fx().onde(c, 14.0, _col(), 0.5, 1.0); _fx().secouer(0.7, c); Son.jouer("impact_sol", c, 3.0); Monde.i.cratere(c, 7.0, 1.6, _col(), 1.0); _fx().gravats(c, 14, 1.2)
	for e in Jeu.i.proches(c, 13.0):
		if not e.grand: e.projeter(Vector3(0, -34, 0), 38.0 * _s())
		else: e.degats(26.0 * _s(), c, {"type": "coup", "etourdi": 1.4})
func p_telekinesie() -> void: # arrache le décor alentour ou la roche du sol, puis jette
	var fx := _fx(); Son.jouer("telekinesie", th.centre()); var de := Monde.i.decor; var n := 0; var L := de.autour(th.global_position, 18.0); var R: Array = []
	for k in L: if n < 3 and de.pv[k] > 0.0 and de.ra[k] < 5.5 and de.ra[k] > 0.6: n += 1; var m := MeshInstance3D.new(); m.mesh = de.mail[de.noms[de.ty[k]]][1]; m.material_override = de.matiere(de.noms[de.ty[k]]); Jeu.i.add_child(m); m.global_transform = de.tr[k]; R.append([m, de.po[k] - de.tr[k].origin, de.ra[k]]); de.retirer(k); de.pv[k] = 0.0
	while R.size() < 3 and de.mail.has("eclat_a") and de.mail.has("rocher_c") and de.mail.has("eclat_b"):
		var nm: String = ["rocher_c", "eclat_a", "eclat_b"].pick_random(); var m := MeshInstance3D.new(); m.mesh = de.mail[nm][0]; m.material_override = de.matiere(nm); Jeu.i.add_child(m); var p := th.sol_sous(th.global_position + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))); var e := 0.9 if nm == "rocher_c" else 2.8; m.global_transform = Transform3D(Basis().scaled(Vector3.ONE * e), p - Vector3.UP); R.append([m, Vector3.UP * 0.5, 1.4]); fx.gerbe("gravats", p, Vector3.UP, 1.0); fx.gerbe("poussiere", p, Vector3.UP, 1.0)
	fx.secouer(0.35); Son.jouer("rocher_leve", th.global_position)
	for k in R.size(): _rocher(R[k][0], R[k][1], R[k][2], k)
func _rocher(m: Node3D, _dec: Vector3, r: float, k: int) -> void:
	var d0 := m.global_position; var lance := false; var v := Vector3.ZERO; var ax := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized(); var K := {"l": lance, "v": v}
	_durer("rocher", 5.0, func(a, dt):
		if not is_instance_valid(m): a.t = 99.0; return
		m.global_basis = m.global_basis.rotated(ax, dt * (1.5 if not K.l else 6.0))
		if not K.l:
			var b := th.global_position + th.cam.dt_() * (k - 1) * 4.0 + Vector3.UP * (5.0 + 0.5 * k); m.global_position = m.global_position.lerp(b, 1.0 - exp(-dt * 5.0))
			if a.t > 0.75 + k * 0.22: K.l = true; var c := _c(1.2); K.v = ((c.centre() if c else th.centre() + th._vers_visee(50.0) * 40.0) - m.global_position).normalized() * 58.0; Son.jouer("marteau_souffle", m.global_position, 4.0)
		else:
			var p0 := m.global_position; K.v.y -= 6.0 * dt; m.global_position += K.v * dt; var t := false
			for e in Jeu.i.ennemis: if not e.mort and e.proche_seg(p0, m.global_position) < r * 0.6: t = true; break
			if t or Monde.i.plein(m.global_position): var p := m.global_position; _zone(p, 3.0 + r * 0.8, 30.0 * _s(), {"type": "coup", "recul": 12.0, "leve": 5.0, "etourdi": 1.1}); _fx().debris(p, r, -K.v, false, "rocher"); Monde.i.decor.frapper(p, 2.0, 6.0, K.v); if not t: Monde.i.cratere(p, r + 1.0, 0.7, _col(), 0.6)
			if t or Monde.i.plein(m.global_position): a.t = 99.0, func(_a): if is_instance_valid(m): m.queue_free())
	var _x := d0
func p_temps_lent() -> void: Son.jouer("temps_lent", null); Jeu.i.tps = 0.22; Jeu.i.voile("gris", 0.45, duree(5.5)); _fx().onde(th.global_position, 30.0, _col(), 1.4, 0.4, 0.7); _durer("temps_lent", duree(5.5), func(_a, _d): Jeu.i.tps = 0.22, func(_a): Jeu.i.tps = 1.0; Son.jouer("temps_reprise", null))
func p_lances() -> void:
	var L := Jeu.i.proches(th.global_position, 45.0); for k in 9: var e: Ennemi = L[k % L.size()] if L.size() else null; var p := th.sol_sous(th.global_position + th.av() * randf_range(6, 16) + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))); _lance(e, p, k)
func _lance(e: Ennemi, p: Vector3, k: int) -> void:
	var o := th.global_position - th.cam.av() * 2.0 + th.cam.dt_() * (k - 4) * 1.3 + Vector3.UP * (5.5 - absf(k - 4) * 0.35); _fx().gerbe("ames", o, Vector3.UP, 0.5, {"col": _col(), "n": 0}); _plus_tard(0.25 + k * 0.09, func():
		var q := e.point(o) if e != null and is_instance_valid(e) and not e.mort else p; Son.jouer("lance", q, -2.0); _fx().eclair(o, q, _col(), 0.30, 0.45, 0, 0.05); _fx().eclair(o, q, Color(1, 0.95, 0.8), 0.10, 0.3, 0, 0.02); _fx().gerbe("etincelles", q, o - q, 1.0, {"col": _col()}); _fx().lumiere(q, _col(), 4.0, 9.0, 0.2); _fx().secouer(0.12, q); _zone(q, 2.0, 15.0 * _s(), {"type": "lance", "etourdi": 0.5, "recul": 3.0}))
func p_einherjar() -> void: Son.jouer("einherjar", th.centre()); var n := 3 + int(Etat.bonus("doubles")); for k in n: var a := th.lac + (k - (n - 1) * 0.5) * 0.9; var p := th.sol_sous(th.global_position + Vector3(sin(a), 0, cos(a)) * 3.5); _fx().foudroie(p, _col(), 0.5, false, k == 0); Jeu.i.allie(p, duree(16.0))
func p_bouclier() -> void: bouclier = duree(6.0); boucl_pris = 0.0; Son.jouer("bouclier", th.centre()); _bu = _fx().bulle(th, 2.3, _col(), bouclier, 0.8, Vector3.UP * 1.1); th.act = {"td": 0.3, "vol": th.act.get("vol", false)}
func p_jugement() -> void:
	var c := _but(45.0); Son.jouer("jugement", c); _fx().sceau(c, 13.0, 1, _col(), 2.6, 1.4); Monde.i.tempete = 1.0
	_plus_tard(1.25, func():
		for k in 9: _plus_tard(k * 0.05, func(): var p := th.sol_sous(c + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))); _fx().eclair(p + Vector3.UP * 80.0, p, _col(), 1.1, 0.5, 1, 0.12); _fx().lumiere(p + Vector3.UP * 2.0, _col(), 10.0, 26.0, 0.4); _fx().gerbe("poussiere", p, Vector3.UP, 2.0))
		_fx().eclair(c + Vector3.UP * 90.0, c, _col(), 3.6, 0.9, 5, 0.2); _fx().eclair(c + Vector3.UP * 90.0, c, Color.WHITE, 1.4, 0.7, 0, 0.1); Monde.i.eclairer(Vector3.UP, Fx.v3(_col()), 2.2); th_choc(c, 13.0, 95.0 * _s(), 2.6))
func th_choc(p: Vector3, r: float, d: float, f: float) -> void: th.choc_sol(p, r, d, f); Son.jouer("explosion", p, 4.0)
# --- forme 4 ---
func p_matiere() -> void:
	var c := _but(26.0); Son.jouer("matiere", c); _fx().sceau(c, 7.5, 1, _col(), 2.0, 1.2); _fx().onde(c, 9.0, _col(), 0.6, 1.2)
	for e in Jeu.i.proches(c, 8.0): e.petrifier(duree(5.0) * (0.35 if e.grand else 1.0))
	for k in 5: var a := k * TAU / 5.0; Monde.i.decor.frapper(c + Vector3(cos(a), 0, sin(a)) * 5.0, 2.0, 3.0)
func p_faille() -> void: # deux portes : ce qui entre par l'une sort par l'autre
	var a := th.global_position + th.av() * 2.6 + Vector3.UP * 1.6; var b := _but(60.0, 0.7) + Vector3.UP * 1.8 - th.av() * 2.0; if Monde.i.hp(b) > -900.0: b.y = maxf(b.y, Monde.i.hp(b) + 1.8)
	Son.jouer("faille_ouvre", a); var F := [Jeu.i.panneau(a, 1.5, 1.0, _col()), Jeu.i.panneau(b, 1.5, 1.0, _col())]; var id := "fai%d" % randi(); Son.boucle(id, "faille_boucle", F[0]); var K := {"cd": 0.4}
	_durer("faille", duree(12.0), func(q, dt):
		K.cd -= dt; for n in F: n.material_override.set_shader_parameter("force", clampf(minf(q.t * 3.0, (q.d - q.t) * 2.0), 0.0, 1.2))
		for k in 2:
			var u: Vector3 = [a, b][k]; var v: Vector3 = [b, a][k]
			if K.cd < 0.0 and th.centre().distance_to(u) < 1.5: K.cd = 1.2; th.global_position = v - Vector3.UP * 1.0; th.velocity = th.velocity.length() * th.av(); th.cape.replacer(); th.cam.placer(); Son.jouer("teleport", v); Jeu.i.flash(_col(), 0.25)
			for e in Jeu.i.ennemis: if not e.mort and not e.grand and e.t_faille <= 0.0 and e.centre().distance_to(u) < 1.7: e.t_faille = 2.0; e.global_position = v; e.degats(16.0 * _s(), u, {"type": "vide", "etourdi": 1.2}), func(_q): Son.arreter(id); for n in F: n.queue_free())
	th.inv = maxf(th.inv, 0.4)
func p_doubles() -> void:
	_vider_doubles(); Son.jouer("doubles", th.centre())
	for k in 2 + int(Etat.bonus("doubles")):
		var p := Perso.new(); Jeu.i.add_child(p); p.charger("thor", Monde.i.bruit); p.param("rune", Fx.v3(_col())); p.param("esprit", 1.0); p.param("runes", 2.0); for q in ["f3_armure", "f4_runes", "f5_vide", "f6_origine"]: p.montrer(q, false)
		p.set_meta("k", k); p.global_position = th.global_position; p.impact.connect(_double_frappe.bind(p)); doubles.append(p); _fx().gerbe("ames", th.centre(), Vector3.UP, 1.2, {"col": _col()})
	_dt_doubles = duree(12.0)
func _suivre_doubles(dt: float) -> void:
	if doubles.is_empty(): return
	_dt_doubles -= dt; if _dt_doubles < 0.0: _vider_doubles(); return
	for p in doubles:
		var k: int = p.get_meta("k"); var s := -1.0 if k % 2 == 0 else 1.0; var b := th.global_position + th.cam.dt_() * s * (2.3 + k * 0.4) - th.av() * 0.7; b.y = maxf(b.y, Monde.i.hp(b)) if not th.en_air() else b.y; p.global_position = p.global_position.lerp(b, 1.0 - exp(-dt * 9.0)); p.rotation.y = th.lac
		if p.anim != th.corps.anim.trim_suffix("_"): p.jouer(th.corps.anim.trim_suffix("_"), 0.1, th.corps.vit, true)
		p.vit = th.corps.vit; p.avancer(dt)
func _double_frappe(_n: int, p: Perso) -> void: if th.etat == Thor.ACTION and th.act.has("att"): var o := p.global_position + Vector3.UP * 1.2 + th.av(); if _zone(o, 2.4, th.act.att[0] * 0.55 * th.force(), {"type": "coup", "etourdi": 0.3, "recul": 3.0}) > 0: _fx().gerbe("eclats", o, th.av(), 0.7, {"col": _col()})
func _vider_doubles() -> void:
	for p in doubles: _fx().gerbe("ames", p.global_position + Vector3.UP, Vector3.UP, 1.0, {"col": _col()}); p.queue_free()
	doubles.clear()
func p_temps_stop() -> void: # les dégâts s'accumulent et tombent à la reprise
	Son.jouer("temps_stop", null); Son.silence(0.6); Jeu.i.tps = 0.0; Jeu.i.voile("gris", 0.9, duree(4.5)); _fx().onde(th.global_position, 60.0, _col(), 1.0, 0.3, 0.8); Jeu.i.fige_monde(true); _durer("temps_stop", duree(4.5), func(_a, _d): Jeu.i.tps = 0.0, func(_a): Jeu.i.tps = 1.0; Son.silence(0.0); Son.jouer("temps_reprise", null); Jeu.i.fige_monde(false); _fx().secouer(0.6))
func p_desintegration() -> void:
	Son.jouer("desintegre", th.centre()); var K := {"n": 0.0, "e": null}; th.act["td"] = 2.3; th.act["libre"] = false; _durer("desintegration", 1.7, func(_a, dt):
		if th.etat != Thor.ACTION: return
		var o := th.main_d(); var c := _c(0.9, 40.0); var d := (c.centre() - o).normalized() if c else th._vers_visee(40.0); th._tourner(d); var L := minf(Monde.i.rayon(o, d, 40.0), 40.0); if c: L = o.distance_to(c.point(o))
		var q := o + d * L; K.n -= dt; if K.n < 0.0: K.n = 0.10; _fx().eclair(o, q, _col(), 0.34, 0.16, 0, 0.12); _fx().eclair(o, q, Color.WHITE, 0.12, 0.13, 1, 0.3); _fx().gerbe("cendre", q, -d, 1.0, {"n": 0}); _fx().lumiere(q, _col(), 5.0, 10.0, 0.15); _fx().secouer(0.14); Monde.i.decor.frapper(q, 1.5, 1.5, d); if c: c.degats(9.5 * _s(), o, {"type": "matiere", "etourdi": 0.3, "dissout": true}))
func p_chaines() -> void:
	var L := Jeu.i.proches(th.global_position, 24.0); Son.jouer("chaines", th.global_position); for k in mini(6, L.size()): var e: Ennemi = L[k]; e.enchainer(duree(5.0) * (0.45 if e.grand else 1.0)); for j in 4: var a := j * TAU / 4.0 + 0.4; var p := th.sol_sous(e.global_position + Vector3(cos(a), 0, sin(a)) * (e.rayon + 2.2)); _fx().eclair(p, e.point(p), _col(), 0.14, duree(3.0), 0, 0.10); _fx().gerbe("gravats", p, Vector3.UP, 0.6, {"n": 0})
func p_prescience() -> void: prescience = duree(14.0); Son.jouer("prescience", null); _fx().onde(th.global_position, 45.0, _col(), 1.6, 0.4, 0.6); Jeu.i.reveler(120.0, prescience)
func p_muraille() -> void: # des pierres dressées, vraies : elles arrêtent les coups et portent le héros
	Son.jouer("muraille", th.global_position); var de := Monde.i.decor; _fx().secouer(0.4); var v := th.stick.length() < 0.2 and not th.en_air()
	for k in 5: var a := th.lac + (k - 2) * 0.34; var p := th.sol_sous(th.global_position + Vector3(sin(a), 0, cos(a)) * 5.0); var j := de.ajouter("pierre_runique" if k % 2 == 0 else "rocher_b", Transform3D(Basis(Vector3.UP, a + randf()).scaled(Vector3.ONE * (1.15 if k % 2 == 0 else 0.55)), p - Vector3.UP * 0.4)); if j >= 0: de.pv[j] = 5.0; _fx().gerbe("poussiere", p, Vector3.UP, 1.6); _fx().gerbe("gravats", p, Vector3.UP, 1.0); _plus_tard(duree(18.0) + k * 0.2, func(): if de.vis[j] == 1: de.casser(j, Vector3.UP))
	de._cc = Vector2i(99999, 0); de._cp = Vector3(1e9, 0, 0); de._pcol = Vector3(1e9, 0, 0); _zone(th.global_position + th.av() * 5.0, 5.0, 22.0 * _s(), {"type": "coup", "leve": 11.0, "etourdi": 1.0, "recul": 6.0}); if v: pass
# --- forme 5 ---
func p_trou_noir() -> void:
	var c := _but(40.0) + Vector3.UP * 5.5; var fx := _fx(); var n := Jeu.i.panneau(c, 9.0, 0.0, Color(1.0, 0.25, 0.45)); var id := "tn%d" % randi(); Son.boucle(id, "trou_noir", n, 2.0); Monde.i.tempete = 1.0; var de := Monde.i.decor; for k in 24: fx.morceau(randi() % 3, c + Vector3(randf_range(-14, 14), -5, randf_range(-14, 14)), Vector3(0, 4, 0), randf_range(0.5, 1.6))
	var g := fx.gerbe("poussiere", c, Vector3.UP, 2.0, {"boucle": true, "tenue": duree(5.5), "vit": -11.0, "cone": 1.0, "rayon": 15.0, "grav": 0.0, "spire": 2.5, "n": 2}); g.n.visible = true
	var a := _durer("trou_noir", duree(5.5), func(a, dt):
		n.scale = Vector3.ONE * 9.0 * smoothstep(0.0, 0.8, a.t) * (1.0 - smoothstep(a.d - 0.35, a.d, a.t)); a.k["n"] = a.k.get("n", 0.0) - dt; var ct: bool = a.k.n < 0.0; if ct: a.k.n = 0.3; fx.secouer(0.22, c); de.frapper(c - Vector3.UP * 3.0, 9.0, 1.2, Vector3.UP)
		for m in fx._d: var v: Vector3 = c - m.p; var l := v.length(); if l < 26.0: m.v += v / maxf(l, 1.0) * 60.0 * dt; m.w = 6.0; m.p.y += 6.0 * dt; if l < 1.6: m.vie = 0.0
		for e in Jeu.i.proches(c, 24.0): var l: float = e.centre().distance_to(c); e.attirer(c, (34.0 if not e.grand else 7.0) * dt * clampf(16.0 / maxf(l, 3.0), 0.7, 2.6), true); if ct: e.degats((16.0 if l < 5.0 else 5.0) * _s() * (1.7 if a.k.get("elec", false) else 1.0), c, {"type": "vide", "etourdi": 0.5}); if a.k.get("elec", false): fx.eclair(c, e.centre(), _col(), 0.16, 0.25, 3), func(_a): _fin_trou(c); Son.arreter(id); n.queue_free())
	a.k["p"] = c
func _fin_trou(c: Vector3) -> void: Son.jouer("trou_noir_fin", c, 3.0); _fx().onde(c, 22.0, _col(), 0.6, 0.5, 1.4, false); _fx().lumiere(c, _col(), 14.0, 40.0, 0.5); _fx().secouer(1.0, c); Monde.i.cratere(th.sol_sous(c), 9.0, 2.6, Color(0.8, 0.2, 1.0), 1.0); _zone(c, 14.0, 70.0 * _s(), {"type": "vide", "recul": 22.0, "leve": 9.0, "etourdi": 1.6}); Monde.i.eclairer(Vector3.UP, Vector3(0.7, 0.3, 1.0), 1.3)
func implosion(p: Vector3) -> void:
	var c := p + Vector3.UP * 1.5; for e in Jeu.i.proches(c, 11.0): e.attirer(c, 5.0, false)
	_fx().onde(p, 9.0, _col(), 0.35, 1.0); _plus_tard(0.22, func(): th.choc_sol(p, 6.5, 34.0 * th.force(), 1.3))
func p_absorption() -> void: absorption = duree(5.0); Son.jouer("absorbe", th.centre()); _fx().bulle(th, 2.6, _col(), absorption, 0.7, Vector3.UP * 1.1); th.act = {"td": 0.3, "vol": th.act.get("vol", false)}; _fx().gerbe("vide", th.centre(), Vector3.UP, 1.4, {"boucle": true, "tenue": absorption, "suit": th, "dec": Vector3.UP, "vit": -5.0, "rayon": 4.0})
func p_meteores() -> void:
	var c := _but(60.0, 1.2); Monde.i.tempete = 1.0; Son.jouer("ciel", null); for k in 9: var p := th.sol_sous(c + Vector3(randf_range(-13, 13), 0, randf_range(-13, 13)) * float(k > 0)); _fx().sceau(p, 4.5, 2, Color(1.0, 0.35, 0.2), 0.9 + k * 0.28, 0.5, true, 0.9 + k * 0.28); _meteore(p, 0.8 + k * 0.28, k)
func _meteore(p: Vector3, t: float, k: int) -> void:
	var o := p + Vector3(60 + k * 4, 130, -50 + k * 9); var de := Monde.i.decor; var m := MeshInstance3D.new(); m.visible = false; Jeu.i.add_child(m); if de.mail.has("rocher_c"): m.mesh = de.mail["rocher_c"][1]; m.material_override = de.matiere("rocher_c")
	var K := {"g": {}}; _durer("met", t, func(a, _dt):
		var u: float = clampf((a.t - (a.d - 0.75)) / 0.75, 0.0, 1.0); if u <= 0.0: return
		if not m.visible: m.visible = true; K.g = _fx().gerbe("feu", o, o - p, 6.0, {"boucle": true, "tenue": 1.2, "suit": m, "vit": 6.0, "duree": 0.5, "rayon": 1.0, "n": 1}); Son.jouer("meteore_chute", p, -4.0)
		m.global_transform = Transform3D(Basis.from_euler(Vector3(a.t * 5.0, a.t * 3.0, 0)).scaled(Vector3.ONE * 1.7), o.lerp(p, u * u)); if Engine.get_process_frames() % 2 == 0: _fx().eclair(m.global_position + (o - p).normalized() * 9.0, m.global_position, Color(1.0, 0.4, 0.15), 0.9, 0.16, 0, 0.1), func(_a): m.queue_free(); th.choc_sol(p, 7.0, 44.0 * _s(), 1.5); _fx().gerbe("feu", p, Vector3.UP, 4.0, {"n": 1, "vit": 7.0, "duree": 0.8}); _fx().gerbe("fumee", p, Vector3.UP, 2.0); Son.jouer("explosion", p, 2.0))
func p_distorsion() -> void:
	var c := _but(35.0) + Vector3.UP * 1.6; Son.jouer("distorsion", c); Jeu.i.voile("aber", 0.05, 0.6); Jeu.i.voile("radial", 0.12, 0.35); _fx().bulle(Jeu.i.point(c, 1.2), 7.0, _col(), 0.9, 1.2); for e in Jeu.i.proches(c, 9.0): e.attirer(c, 7.0, false); e.etourdir(1.4)
	_plus_tard(0.55, func(): _fx().onde(c, 12.0, _col(), 0.5, 0.4, 1.2, false); _fx().secouer(0.8, c); _zone(c, 9.5, 48.0 * _s(), {"type": "vide", "recul": 18.0, "leve": 7.0, "etourdi": 1.4}); Monde.i.decor.frapper(c, 6.0, 7.0); Son.jouer("onde", c, 3.0))
func p_pas_du_vide() -> void: # loin, d'un seul geste
	var o := th.centre(); var c := _c(0.5, 160.0); var d := th.cam.regard(); if d.y < 0.0 and not th.en_air(): d = Vector3(d.x, maxf(d.y, -0.15), d.z).normalized()
	var L := maxf(6.0, minf(Monde.i.rayon(o, d, 160.0, 2.0) - 3.0, 160.0)); var p := o + d * L; if c: p = c.global_position - (c.global_position - o).normalized() * (c.rayon + 2.0)
	var y := Monde.i.hp(p); if y > -900.0: p.y = maxf(p.y, y); if Monde.i.plaf and not Monde.i.dessous: p.y = clampf(p.y, y, Monde.i.haut(p) - 2.5)
	_fx().gerbe("vide", o, Vector3.UP, 1.8); _fx().onde(o, 6.0, _col(), 0.5, 0.3, 1.2, false); Son.jouer("teleport", null, 0.0, 0.7); th.global_position = p; th.velocity *= 0.2; th.cape.replacer(); th.cam.placer(); Jeu.i.voile("radial", 0.22, 0.3); Jeu.i.flash(Color(0.2, 0.0, 0.3), 0.25); th.inv = 0.6
	_plus_tard(0.05, func(): _fx().gerbe("vide", th.centre(), Vector3.UP, 1.8); _zone(th.global_position, 6.0, 24.0 * _s(), {"type": "vide", "recul": 9.0, "leve": 4.0, "etourdi": 1.0})); if not th.au_sol and th.etat != Thor.VOL and not Jeu.i.sans_vol(): th.etat = Thor.VOL; th.temps_vol = 0.0
func p_forteresse() -> void:
	Son.jouer("muraille", th.global_position, 2.0, 0.7); _fx().secouer(0.7); var de := Monde.i.decor; for k in 11: var a := k * TAU / 11.0; var p := th.sol_sous(th.global_position + Vector3(cos(a), 0, sin(a)) * 7.5); var j := de.ajouter("cristal_noir", Transform3D((Basis(Vector3.UP, randf() * 6.0) * Basis(Vector3(sin(a), 0, -cos(a)), -0.28)).scaled(Vector3.ONE * randf_range(0.8, 1.15)), p - Vector3.UP * 0.5)); _fx().gerbe("vide", p, Vector3.UP, 1.2); if j >= 0: de.pv[j] = 6.0; _plus_tard(duree(16.0) + k * 0.1, func(): if de.vis[j] == 1: de.casser(j, Vector3.UP))
	de._cc = Vector2i(99999, 0); de._cp = Vector3(1e9, 0, 0); de._pcol = Vector3(1e9, 0, 0); _zone(th.global_position, 9.5, 44.0 * _s(), {"type": "vide", "leve": 13.0, "recul": 10.0, "etourdi": 1.4}); _fx().onde(th.global_position, 12.0, _col(), 0.6, 3.0)
func p_ciel() -> void:
	Son.jouer("ciel", null, 2.0); var m := Monde.i; if m.am_v.get("co", 1.0) > 0.5 and m.nom == "monde" and not Jeu.i.ciel_ouvert: Jeu.i.ciel_ouvert = true; m.am_v = m.am_v.duplicate(); m.am_v.co = 0.12; m.am_v.pd = 0.0; m.am_v.lf *= 1.7; m.am_v.fd *= 0.35; m.am_v["or"] = 0.0; m.am_v.au = 1.0
	else: Jeu.i.ciel_ouvert = false; m.ambiance(m.zone(th.global_position)); m.tempete = 1.6
	for e in Jeu.i.proches(th.global_position, 60.0): var p: Vector3 = e.sol(); _plus_tard(randf_range(0.2, 1.4), func(): _fx().foudroie(p, _col(), 1.1); _zone(p, 4.0, 40.0 * _s(), {"type": "foudre", "etourdi": 1.2, "leve": 6.0}))
# --- forme 6 ---
func p_foudre_absolue() -> void:
	th.act["td"] = 2.6; th.act["libre"] = false; Son.jouer("eclair", th.centre(), 4.0); Son.boucle("abs", "arc_boucle", th, 6.0); var K := {"n": 0.0}; _durer("absolue", 2.0, func(_a, dt):
		if th.etat != Thor.ACTION: return
		var o := th.main_d(); var c := _c(0.9, 90.0); var d := (c.centre() - o).normalized() if c else th._vers_visee(90.0); th._tourner(d); var L := minf(Monde.i.rayon(o, d, 90.0, 1.5), 90.0); var q := o + d * L; K.n -= dt; if K.n < 0.0:
			K.n = 0.09; for k in 3: _fx().eclair(o, q + Vector3(randf_range(-3, 3), randf_range(-1, 3), randf_range(-3, 3)), _col() if k else Color.WHITE, 0.75 - k * 0.15, 0.15, 5)
			_fx().lumiere(q, _col(), 12.0, 26.0, 0.2); _fx().secouer(0.4); Monde.i.eclairer(d, Fx.v3(_col()), 0.7); _fx().gerbe("foudre", q, -d, 1.8, {"col": _col()}); Monde.i.decor.frapper(q, 5.0, 4.0, d); if L < 89.0: Monde.i.cratere(q, 6.0, 1.4, _col())
			for e in Jeu.i.ennemis: if not e.mort and e.proche_seg(o, q) < 3.6: e.degats(12.0 * _s(), o, {"type": "foudre", "recul": d * 5.0, "etourdi": 0.5}), func(_a): Son.arreter("abs"))
func p_tempete_monde() -> void:
	Son.boucle("orage", "orage_boucle", null, 2.0); _durer("tempete_monde", duree(12.0), func(a, dt):
		Monde.i.tempete = 1.8; a.k["n"] = a.k.get("n", 0.2) - dt; if a.k.n < 0.0:
			a.k.n = 0.17; var L := Jeu.i.proches(th.global_position, 120.0); var p := th.sol_sous(th.global_position + Vector3(randf_range(-60, 60), 0, randf_range(-60, 60))); if L.size() and randf() < 0.7: p = L.pick_random().sol()
			_fx().foudroie(p, _col(), 1.2, randf() < 0.3, randf() < 0.35); _zone(p, 5.5, 26.0 * _s(), {"type": "foudre", "etourdi": 0.8, "leve": 4.0, "recul": 4.0}); Monde.i.decor.frapper(p, 3.0, 4.0), func(_a): Son.arreter("orage"))
func p_effacement() -> void:
	Son.jouer("efface", null, 3.0); Son.silence(0.7); Jeu.i.flash(Color(1, 0.98, 0.92), 0.9); Jeu.i.voile("gris", 1.0, 1.0); _plus_tard(0.5, func():
		Son.silence(0.0)
		for e in Jeu.i.proches(th.global_position, 90.0):
			if e.chef: e.degats(140.0 * _s(), th.global_position, {"type": "vide", "etourdi": 1.6})
			elif e.grand: e.degats(e.vie_max * 0.6, th.global_position, {"type": "vide", "dissout": true})
			else: e.effacer())
func p_reconstruction() -> void:
	Son.jouer("reconstruit", null, 2.0); var n := Monde.i.decor.reparer(th.global_position, 90.0); Monde.i.reparer(th.global_position, 90.0); th.soigner(Etat.vie_max() * 0.5); _fx().onde(th.global_position, 60.0, _col(), 2.0, 1.0); for k in 30: _fx().morceau(randi() % 3, th.global_position + Vector3(randf_range(-14, 14), 0.3, randf_range(-14, 14)), Vector3(0, randf_range(8, 16), 0), randf_range(0.4, 1.4))
	if n > 0: Son.jouer("pierre_casse", th.global_position, 0.0, 0.7)
func p_colosse() -> void: # un géant de lumière à ton image frappe l'horizon
	Son.jouer("colosse", null, 4.0); var c := _but(70.0, 1.2); var d := th.cam.av(); var p := Perso.new(); Jeu.i.add_child(p); p.charger("thor", Monde.i.bruit); for q in ["f3_armure", "f4_runes", "f5_vide"]: p.montrer(q, false)
	p.param("esprit", 1.0); p.param("rune", Fx.v3(_col()) * 1.2); p.param("runes", 3.0); p.scale = Vector3.ONE * 17.0; var b := c - d * 24.0; b.y = Monde.i.hp(b); if b.y < -900.0: b.y = c.y - 6.0
	p.global_position = b; p.rotation.y = atan2(d.x, d.z); p.param("ech", 14.0); p.jouer("lourd2", 0.0, 0.42); var fr := {"f": false}; p.impact.connect(func(_n):
		if fr.f: return
		fr.f = true; th_choc(c, 20.0, 170.0 * _s(), 3.4); Monde.i.cratere(c, 14.0, 4.0, _col()); _fx().foudroie(c, _col(), 2.4); Monde.i.decor.frapper(c, 18.0, 30.0))
	_durer("colosse", 4.2, func(a, dt): p.avancer(dt); p.param("dissout", clampf((a.t - 3.2) / 1.0, 0.0, 1.0)); p.param("dcol", Fx.v3(_col())), func(_a): p.queue_free())
func p_arme_cosmique() -> void: # une lame de 90 m qui balaie
	Son.jouer("arme_cosmique", null, 3.0); var d := th.av(); var K := {"v": {}}; _durer("lame", 1.0, func(a, _dt):
		var o := th.centre() + Vector3.UP * 0.5; var an := lerpf(-1.25, 1.25, smoothstep(0.25, 0.85, a.t)); var r := d.rotated(Vector3.UP, -an); var q := o + r * 75.0 + Vector3.UP * lerpf(26.0, -1.0, smoothstep(0.0, 0.3, a.t)); _fx().eclair(o, q, _col(), 2.0, 0.09, 0, 0.02); _fx().eclair(o, q, Color.WHITE, 0.7, 0.09, 0, 0.01); Monde.i.eclairer(r, Fx.v3(_col()), 0.4)
		for e in Jeu.i.ennemis: if not e.mort and not K.v.has(e) and a.t > 0.25 and e.proche_seg(o, q) < 4.0: K.v[e] = 1; e.degats(85.0 * _s(), o, {"type": "foudre", "recul": r * 12.0, "leve": 6.0, "etourdi": 1.4}); _fx().lumiere(e.centre(), _col(), 8.0, 16.0, 0.3)
		if a.t > 0.25: for k in 3: var p := th.sol_sous(o + r * (12.0 + k * 20.0)); _fx().gerbe("poussiere", p, Vector3.UP, 1.8, {"n": 0}); Monde.i.decor.frapper(p, 3.5, 12.0, r))
# --- ultimes ---
func ultime() -> bool:
	if th.forme == 6: Jeu.i.dernier_tonnerre(); return true
	var c := _but(35.0, 1.4); th.etat = Thor.ACTION; th._te = 0.0; th.act = {"td": 1.7, "vol": not th.au_sol, "libre": false}; th.inv = 2.2; th.corps.jouer("sort_ciel", 0.08, 1.0, true); Monde.i.tempete = 1.6; Son.jouer("cri_guerre", th.centre(), 3.0); Jeu.i.ralenti(0.45, 0.8); var f := th.forme
	_fx().sceau(th.global_position, 9.0, 1, _col(), 2.6, 1.6)
	_plus_tard(0.8, func():
		for k in 7 + f * 2: _plus_tard(k * 0.07, func(): var p := th.sol_sous(c + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10)) * float(k > 0)); _fx().foudroie(p, _col(), 1.3 + f * 0.1, k % 3 == 0, k % 2 == 0); _zone(p, 6.0, 26.0 * _s(), {"type": "foudre", "leve": 7.0, "etourdi": 1.3, "recul": 6.0}); Monde.i.decor.frapper(p, 4.0, 8.0))
		_plus_tard(0.8 + f * 0.1, func(): th_choc(c, 15.0, 90.0 * _s(), 2.8); _fx().foudroie(c, _col(), 2.4)))
	return true
