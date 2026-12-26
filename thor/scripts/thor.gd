class_name Thor extends CharacterBody3D
## Le héros. Le relief est lu dans le monde, le décor passe par la physique.
enum {SOL, AIR, VOL, ACTION, ESQUIVE, PARADE, TOUCHE, SAISIE, CINE, MORT}
signal vaincu
signal coup(n: int)
const F := {"force": [0, 1.0, 1.25, 1.35, 1.3, 1.6, 2.1], "course": [0, 7.0, 9.0, 7.6, 8.2, 10.0, 12.0], "sprint": [0, 13.0, 20.0, 14.5, 16.0, 26.0, 32.0], "vol": [0, 20.0, 30.0, 24.0, 26.0, 42.0, 50.0], "rapide": [0, 52.0, 78.0, 62.0, 68.0, 135.0, 170.0]}
const ATT := { # dégâts, portée, demi-angle, recul, soulèvement, étourdi, avance, vitesse
	"leg1": [9, 2.9, 1.25, 3.0, 0, 0.12, 3.0, 1.15], "leg2": [9, 2.9, 1.35, 3.0, 0, 0.12, 3.0, 1.15], "leg3": [11, 3.0, 1.2, 4.0, 0, 0.2, 3.5, 1.15], "leg4": [17, 3.2, 1.7, 9.0, 1.5, 0.5, 3.5, 1.1], "poing1": [7, 2.6, 1.1, 2.5, 0, 0.12, 3.2, 1.25], "poing2": [7, 2.6, 1.1, 2.5, 0, 0.12, 3.2, 1.25], "poing3": [13, 2.8, 1.3, 7.0, 2.0, 0.4, 3.8, 1.15],
	"lourd1": [24, 3.4, 1.3, 7.0, 6.0, 0.7, 4.0, 1.1], "lourd2": [32, 3.8, 1.6, 10.0, 2.0, 0.9, 4.0, 1.1], "air1": [10, 3.2, 1.6, 1.0, 1.5, 0.3, 2.0, 1.15], "air2": [13, 3.2, 1.6, 4.0, 1.0, 0.4, 2.0, 1.1]}
const COMBOS := {"onde": "Onde de choc", "eclair": "Colonne d'éclair", "projection": "Projection au ciel", "tornade": "Lame de vent", "telefrappe": "Frappe déplacée", "implosion": "Implosion"}
var etat := AIR; var mo: Monde; var cam: Cam; var corps: Perso; var mj: Mjolnir; var pv: Pouvoirs; var cape: Cape; var sillage: Sillage; var main: BoneAttachment3D
var vie := 100.0; var foudre := 100.0; var ulti := 0.0; var forme := 1; var lac := PI; var stick := Vector2.ZERO; var tenu := {}; var sprint := false; var au_sol := false; var lueur := 0.4; var inv := 0.0; var absorbe := 0.0; var armure_b := 0.0; var combat := 0.0; var refus := true
var act := {}; var _te := 0.0; var seq := ""; var _ts := 0.0; var _tampon := ""; var _tb := 0.0; var saisi: Ennemi = null; var _saut2 := false; var _vz := 0.0; var _sur := Vector3.ZERO; var _tp := 0.0; var _dd := Vector3.ZERO; var _coll: CollisionShape3D; var prec := 0.0; var _vc := Vector3.ZERO; var _inc := Vector3.ZERO; var _super := false; var cible_vue: Ennemi = null; var _tcv := 0.0; var temps_vol := 0.0; var fdm := 1.0; var touche_t := 0.0; var _cb := 0; var _reg := 0.0; var pesanteur := 1.0; var chute_max := 0.0

func preparer(m: Monde, c: Cam) -> void:
	mo = m; cam = c; collision_layer = 8; collision_mask = 2; var s := CapsuleShape3D.new(); s.radius = 0.48; s.height = 2.05; _coll = CollisionShape3D.new(); _coll.shape = s; _coll.position.y = 1.06; add_child(_coll); safe_margin = 0.04; floor_max_angle = 0.95; floor_snap_length = 0.35; platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	corps = Perso.new(); add_child(corps); corps.charger("thor", mo.bruit); corps.impact.connect(_impact); corps.pas.connect(_pas); corps.fini.connect(_fini); main = corps.attache("main_d"); mj = Mjolnir.new(); add_child(mj); mj.preparer(self); pv = Pouvoirs.new(); add_child(pv); pv.preparer(self); cape = Cape.new(); add_child(cape); cape.preparer(self); sillage = Sillage.new(); add_child(sillage); sillage.preparer(self)
	vie = minf(float(Etat.s.vie), Etat.vie_max()); foudre = Etat.foudre_max(); vetir(); forme_net(int(Etat.s.forme)); Etat.change.connect(vetir); corps.jouer("idle")
func vetir() -> void: var c: Color = Etat.ARMURES[Etat.s.armure][3]; corps.param("teinte", Vector3(c.r, c.g, c.b)); vie = minf(vie, Etat.vie_max()); foudre = minf(foudre, Etat.foudre_max())
func couleur() -> Color: return Etat.COUL_F[forme]
func force() -> float: return F.force[forme] * (1.0 + Etat.bonus("force")) * fdm
func sort() -> float: return (0.8 + 0.22 * forme) * (1.0 + Etat.bonus("sort") + 0.06 * Etat.s.marteau.foudre) * fdm
func main_d() -> Vector3: return main.global_position
func prise() -> Transform3D: var g := main.global_transform; var b: Dictionary = corps.info.get("prise", {}); var T := Transform3D(g.basis.orthonormalized(), g.origin); return T * (_prise_cache if _prise_cache != Transform3D.IDENTITY else _lire_prise(b))
var _prise_cache := Transform3D.IDENTITY
func _lire_prise(b: Dictionary) -> Transform3D:
	if b.is_empty(): return Transform3D.IDENTITY
	var p: Array = b.get("pos", [0, 0, 0]); var r: Array = b.get("rot", [0, 0, 0]); _prise_cache = Transform3D(Basis.from_euler(Vector3(deg_to_rad(r[0]), deg_to_rad(r[1]), deg_to_rad(r[2]))), Vector3(p[0], p[1], p[2])); return _prise_cache
func centre() -> Vector3: return global_position + Vector3.UP * 1.15
func av() -> Vector3: return Vector3(sin(lac), 0, cos(lac))
func en_air() -> bool: return etat == AIR or etat == VOL or (not au_sol)
func libre() -> bool: return etat in [SOL, AIR, VOL]

# --- formes ---
const APP := {1: {"runes": 0.45, "arcs": 0.0, "fiss": 0.0, "oeil": 0.35, "bord": Vector3(0.02, 0.05, 0.10)}, 2: {"runes": 1.1, "arcs": 1.0, "fiss": 0.0, "oeil": 1.0, "bord": Vector3(0.10, 0.24, 0.42)}, 3: {"runes": 1.3, "arcs": 0.0, "fiss": 0.0, "oeil": 1.0, "bord": Vector3(0.22, 0.13, 0.03)}, 4: {"runes": 2.2, "arcs": 0.0, "fiss": 0.0, "oeil": 1.0, "bord": Vector3(0.02, 0.20, 0.12)}, 5: {"runes": 0.5, "arcs": 0.0, "fiss": 0.85, "oeil": 1.2, "bord": Vector3(0.16, 0.02, 0.20)}, 6: {"runes": 2.4, "arcs": 0.7, "fiss": 0.38, "oeil": 1.5, "bord": Vector3(0.34, 0.30, 0.20)}}
func forme_net(f: int) -> void:
	forme = f; Etat.s.forme = f; var A: Dictionary = APP[f]; var c := Fx.v3(couleur()); corps.param("rune", c); corps.param("yeux", c); corps.param("fcol", Vector3(0.85, 0.10, 0.42) if f == 5 else Vector3(1.0, 0.75, 0.35)); for k in A: corps.param(k, A[k])
	for q in [["f3_armure", 3], ["f4_runes", 4], ["f5_vide", 5], ["f6_origine", 6]]: corps.montrer(q[0], f == q[1])
	cape.habiller(f); mj.param("fiss", APP[f].fiss); mj.param("arcs", APP[f].arcs * 0.8); for k in range(2, 7): Son.arreter("aura%d" % k)
	if f > 1: Son.boucle("aura%d" % f, "aura_%d" % f, self, -6.0)
	pv.forme_change()
func transformer(f: int, court := false) -> bool:
	if f == forme or f > Etat.s.formes or not etat in [SOL, AIR, VOL] or saisi: return false
	Etat.noter("vu_forme%d" % f); etat = CINE; _te = 0.0; velocity = Vector3.ZERO; inv = 3.0; corps.jouer("transfo", 0.12, 1.35 if court else 1.0, true); act = {"transfo": f, "fait": false, "vol": not au_sol}; Son.jouer("transfo_%d" % f, null); var c: Color = Etat.COUL_F[f]; var fx := Fx.i; Etat.vib(260, 0.6)
	fx.gerbe("ames", global_position, Vector3.UP, 1.5, {"col": c, "boucle": true, "tenue": 1.6, "spire": 4.0, "rayon": 2.4, "n": 2}); fx.sceau(global_position, 5.0, 1, c, 2.6, 1.2); mo.tempete = maxf(mo.tempete, 0.7)
	if f == 5: for k in 26: fx.morceau(randi() % 3, global_position + Vector3(randf_range(-6, 6), 0.4, randf_range(-6, 6)), Vector3(0, randf_range(5, 9), 0), randf_range(0.3, 1.1))
	return true
func _transfo_choc() -> void:
	var f: int = act.transfo; act.fait = true; forme_net(f); var c := couleur(); var p := global_position; var fx := Fx.i; fx.onde(p, 14.0, c, 0.8, 5.0, 1.4); fx.lumiere(centre(), c, 12.0, 30.0, 0.7); fx.secouer(0.9); mo.eclairer(Vector3(0.2, 1, 0.3), Fx.v3(c), 1.5); fx.gerbe("poussiere", p, Vector3.UP, 2.4); Etat.vib(320, 1.0); cam.pousse = 16.0; Jeu.i.flash(c, 0.35)
	if f in [1, 2, 6]: for k in 6: var a := k * TAU / 6.0; fx.foudroie(sol_sous(p + Vector3(cos(a), 0, sin(a)) * 5.0), c, 0.7, false, k == 0)
	if au_sol: mo.cratere(p, 4.0, 1.0, c, 1.0)
	Jeu.i.degats_zone(p, 11.0, 20.0 * sort(), {"type": "foudre", "recul": 14.0, "leve": 6.0, "etourdi": 1.6}); Jeu.i.forme_changee(f)
func sol_sous(p: Vector3) -> Vector3: var y := mo.hp(p); return Vector3(p.x, y if y > -900.0 else p.y, p.z)

# --- entrées ---
func appui(k: String) -> void:
	tenu[k] = true
	if etat == MORT: return
	if etat == CINE: Jeu.i.passer(k); return
	match k:
		"leg", "lourd": _demande(k)
		"marteau": marteau()
		"saut": saut()
		"esquive": _demande(k)
		"parade": parer()
		"inter": Jeu.i.interagir()
		"ulti": ultime()
		"vol": voler(etat != VOL)
		"sprint": sprint = not sprint
func relache(k: String) -> void:
	tenu.erase(k)
	if k == "parade" and etat == PARADE: _repos()
	if k == "lourd" and etat == ACTION and act.get("charge", false): _lacher_charge()
func _demande(k: String) -> void:
	if etat == ACTION and not act.get("libre", false): _tampon = k; _tb = 0.45; return
	if etat in [TOUCHE, ESQUIVE] and _te < 0.35: _tampon = k; _tb = 0.4; return
	if k == "esquive": esquiver()
	else: attaquer(k == "lourd")
func saut() -> void:
	if etat == SAISIE:
		if au_sol: velocity.y = 13.0; au_sol = false
		else: act["envol"] = true
	elif etat == VOL: pass
	elif etat == SOL or (etat in [ACTION, PARADE] and au_sol and act.get("libre", true)): etat = AIR; act = {}; velocity.y = 11.5; au_sol = false; _saut2 = false; corps.jouer("saut", 0.08); Son.jouer("saut", global_position); Fx.i.gerbe("poussiere", global_position, Vector3.UP, 0.5)
	elif etat == AIR: voler(true)
func voler(oui: bool) -> void:
	if oui:
		if etat == SAISIE and saisi and not Jeu.i.sans_vol(): # il monte avec sa prise
			if au_sol: Fx.i.onde(global_position, 5.0, Color(0.6, 0.65, 0.7), 0.5, 0.6, 0.35); Fx.i.gerbe("poussiere", global_position, Vector3.UP, 1.3); Etat.vib(60, 0.7)
			act["envol"] = true; act["monte"] = 1.5; _te = minf(_te, 1.0); velocity.y = maxf(velocity.y, 14.0); au_sol = false; Son.jouer("supersonique", null, -9.0, 1.5); return
		if not etat in [SOL, AIR, ACTION] or Jeu.i.sans_vol(): return
		var s := au_sol; etat = VOL; act = {}; temps_vol = 0.0; au_sol = false; velocity.y = 15.0 if s else maxf(velocity.y, 5.0); corps.jouer("decollage" if s else "vol_statique", 0.12); Son.jouer("supersonique", null, -9.0, 1.5); Son.boucle("vol", "vol_boucle", null, -20.0)
		if s: Fx.i.onde(global_position, 5.0, Color(0.6, 0.65, 0.7), 0.5, 0.6, 0.35); Fx.i.gerbe("poussiere", global_position, Vector3.UP, 1.3); Fx.i.gravats(global_position, 5, 0.7); Fx.i.secouer(0.25); Etat.vib(60, 0.7)
	elif etat == VOL: etat = AIR; Son.arreter("vol"); corps.jouer("chute", 0.25)
func esquiver() -> void:
	if not etat in [SOL, AIR, VOL, ACTION, PARADE, TOUCHE]: return
	var d := dir_monde(); if d.length() < 0.2: d = -av() if not cible_vue else (global_position - cible_vue.global_position); d.y = 0.0; d = d.normalized()
	var l := wrapf(atan2(d.x, d.z) - lac, -PI, PI); var n := "esquive_av" if absf(l) < 0.8 else ("esquive_ar" if absf(l) > 2.35 else ("esquive_g" if l > 0 else "esquive_d")); etat = ESQUIVE; _te = 0.0; act = {"d": d, "vol": not au_sol}; inv = 0.34; corps.jouer(n, 0.06, 1.1, true); Son.jouer("esquive", global_position); prec = 0.16
	if forme in [2, 6]: _teleflash(global_position + d * 9.0) # la Fureur se déplace en éclair
	elif forme == 5: corps.param("esprit", 0.8); act["fant"] = true
func _teleflash(p: Vector3) -> void:
	var a := centre(); var d := p - global_position; var q := PhysicsTestMotionParameters3D.new(); q.from = global_transform; q.motion = d; var r := PhysicsTestMotionResult3D.new(); if PhysicsServer3D.body_test_motion(get_rid(), q, r): d = r.get_travel()
	global_position += d; var y := mo.hp(global_position); if global_position.y < y: global_position.y = y
	Fx.i.eclair(a, centre(), couleur(), 0.35, 0.3, 4); Fx.i.eclair(a, centre(), Color.WHITE, 0.12, 0.2, 1); Fx.i.lumiere(centre(), couleur(), 6.0, 12.0, 0.25); Fx.i.gerbe("foudre", centre(), -d, 0.8, {"col": couleur()}); Son.jouer("teleport", global_position); mo.eclairer(d, Fx.v3(couleur()), 0.25)
	for e in Jeu.i.ennemis: if not e.mort and e.proche_seg(a, centre()) < 1.2: e.degats(8.0 * sort(), a, {"type": "foudre", "recul": d.normalized() * 3.0, "etourdi": 0.4})
func parer() -> void:
	if not etat in [SOL, AIR, VOL, ACTION] or (etat == ACTION and not act.get("libre", false) and _te > 0.18): return
	act = {"vol": not au_sol and etat == VOL}; etat = PARADE; _te = 0.0; corps.jouer("parade", 0.06)
func marteau() -> void:
	if mj.etat != Mjolnir.MAIN:
		if mj.etat != Mjolnir.RETOUR:
			mj.rappeler()
			if etat == SOL: corps.jouer("rappel", 0.1)
		return
	if not etat in [SOL, AIR, VOL] or saisi: return
	var c := viser(80.0, 0.5 + 0.5 * Etat.r.visee, true); var d := cam.regard(); if c: d = (c.centre() - centre()).normalized()
	else: d = _vers_visee(80.0)
	_tourner(d); act = {"lancer": c, "d": d, "vol": etat == VOL}; etat = ACTION; _te = 0.0; corps.jouer("lancer", 0.08, 1.5, true)
func _vers_visee(L: float) -> Vector3:
	var o := cam.global_position; var r := cam.regard(); var q := PhysicsRayQueryParameters3D.create(o, o + r * L, 2); var h := get_world_3d().direct_space_state.intersect_ray(q); var x := mo.rayon(o, r, L, 1.5); if not h.is_empty(): x = minf(x, o.distance_to(h.position))
	return (o + r * maxf(x, 8.0) - centre()).normalized()
func _lancer_vrai() -> void:
	var c = act.get("lancer"); if c != null and not is_instance_valid(c): c = null
	mj.lancer(main_d(), act.d if c == null else (c.centre() - main_d()), c, 62.0 + forme * 7.0); mj.charge = 0.0; Fx.i.secouer(0.12)
func attrape() -> void: if etat == SOL and velocity.length() < 1.0: corps.jouer("attrape", 0.05, 1.3)
func ultime() -> void:
	if ulti < 100.0 or not libre(): return
	if pv.ultime(): ulti = 0.0; Etat.vib(400, 1.0)

# --- attaques ---
func viser(portee: float, ouvert := 1.0, camera := false) -> Ennemi: # la meilleure cible devant le joystick ou la caméra
	if cam.cible and is_instance_valid(cam.cible) and cam.cible.global_position.distance_to(global_position) < portee * 1.5: return cam.cible
	var d := cam.regard() if camera else (dir_monde() if stick.length() > 0.3 else av()); var b: Ennemi = null; var bs := 1e9
	for e in Jeu.i.ennemis:
		if e.mort or e.cache(): continue
		var v := e.centre() - centre(); var l := maxf(0.1, v.length() - e.rayon); if l > portee: continue
		if not camera: v.y = 0.0
		var a := v.normalized().angle_to(d); if a > ouvert * (1.5 if l < 4.0 else 1.0): continue
		var s := l * (1.0 if not camera else 0.35) + a * (4.0 if not camera else 30.0); if s < bs: bs = s; b = e
	return b
func _tourner(d: Vector3) -> void: if Vector2(d.x, d.z).length() > 0.01: lac = atan2(d.x, d.z)
func attaquer(lourd: bool) -> void:
	if etat == SAISIE: _projeter(lourd); return
	if etat == PARADE and lourd: return
	combat = 6.0; var c := viser(3.5 + 6.5 * Etat.r.visee + (3.0 if not au_sol else 0.0), 1.9)
	if not au_sol and (etat in [AIR, VOL] or (etat == ACTION and act.get("air", false))):
		if lourd: plonger(); return
		var n := "air2" if act.get("anim", "") == "air1" else "air1"; var vol: bool = etat == VOL or act.get("vol", false); _porter(n, c); act["air"] = true; act["vol"] = vol; velocity = velocity * 0.2 + (Vector3.UP * 2.5 if not vol else Vector3.ZERO); return
	if not au_sol: return
	var n := ""; var eff := ""
	if not lourd:
		var k := seq.length() - seq.rstrip("L").length()
		if not mj.en_main() or (forme == 2 and pv.poings > 0.0): n = "poing%d" % (k % 3 + 1)
		else: n = "leg%d" % (k % 4 + 1)
		seq += "L"
	else:
		var s := seq; seq += "H"; if s.ends_with("H"): eff = Etat.r.combos[3]; n = "lourd2"
		elif s.ends_with("LLL"): eff = Etat.r.combos[0]; n = "lourd2"
		elif s.ends_with("LL"): eff = Etat.r.combos[1]; n = "lourd2"
		elif s.ends_with("L"): eff = Etat.r.combos[2]; n = "lourd1"
		else: n = "lourd1"
	if seq.length() > 6 or eff != "": seq = "" if eff != "" else seq.right(3)
	_ts = 1.1; _porter(n, c, eff)
	if lourd and eff == "": act["peut_charger"] = true
func _porter(n: String, c: Ennemi, eff := "") -> void:
	var A: Array = ATT[n]; var d := (c.global_position - global_position) if c else (dir_monde() if stick.length() > 0.3 else av()); d.y = 0.0; if d.length() > 0.05: _tourner(d)
	etat = ACTION; _te = 0.0; act = {"anim": n, "att": A, "c": c, "eff": eff, "libre": false, "n": 0, "vus": {}, "vol": false}; corps.jouer(n, 0.07, A[7] * (1.0 + 0.05 * (forme - 1)), true); var imp := corps.impacts(n); act["ti"] = (float(imp[0]) if imp.size() else corps.duree(n) * 0.4) / corps.vit; act["td"] = corps.duree(n) / corps.vit; act["sans"] = imp.is_empty(); act["dist"] = maxf(0.0, Vector2(c.global_position.x - global_position.x, c.global_position.z - global_position.z).length() - c.rayon - 1.15) if c else 0.0
	Son.jouer("marteau_souffle" if mj.en_main() else "esquive", main_d(), -3.0); if randf() < (0.8 if A[0] > 20 else 0.3): Son.jouer("effort", centre(), -3.0)
func plonger() -> void: # redescend comme la foudre
	etat = ACTION; _te = 0.0; act = {"plonge": true, "libre": false, "h": global_position.y - maxf(mo.hp(global_position), mo.eau)}; corps.jouer("air_slam", 0.08); inv = 0.6; Son.jouer("cri_guerre", centre()); Son.arreter("vol"); var c := viser(26.0, 1.4); var d := cam.regard(); d.y = minf(d.y, -0.55); if c: d = (c.global_position - global_position); d.y = minf(d.y, -d.length() * 0.45)
	act["d"] = d.normalized(); Fx.i.eclair(centre() + Vector3.UP * 50.0, centre(), couleur(), 0.4, 0.3, 4); mo.eclairer(Vector3.UP, Fx.v3(couleur()), 0.5)
func _arrive_plonge(h: float) -> void:
	var f := clampf(0.8 + h / 30.0, 0.8, 2.6) * (1.0 + Etat.bonus("chute")); var p := global_position; var r := 4.0 + 2.6 * f; corps.jouer("atterrit_lourd", 0.04, 1.2, true); etat = ACTION; act = {"anim": "atterrit_lourd", "libre": false, "td": 0.65, "n": 9}; _te = 0.0; velocity = Vector3.ZERO; choc_sol(p, r, 26.0 * f * force(), f)
	if saisi: var e := saisi; saisi = null; e.lacher(Vector3.UP * 5.0); e.degats(60.0 * f * force(), p, {"type": "coup", "etourdi": 2.0, "leve": 7.0}); Jeu.i.exploit("cratere")
## Choc au sol commun : cratère, onde, dégâts, décor brisé.
func choc_sol(p: Vector3, r: float, d: float, f := 1.0) -> void:
	var c := couleur(); mo.cratere(p, r * 0.55, minf(0.35 + f * 0.75, r * 0.22), c, 1.0); Fx.i.onde(p, r * 1.7, c, 0.65, 1.5 + f, 1.0); Fx.i.gerbe("poussiere", p, Vector3.UP, 1.4 + f * 0.8); Fx.i.gerbe("gravats", p, Vector3.UP, 0.9 + f * 0.4, {"n": 2}); Fx.i.gravats(p, int(5 + f * 6), 0.8 + f * 0.25); Fx.i.lumiere(p + Vector3.UP, c, 7.0 + f * 3.0, 12.0 + r, 0.4); Fx.i.secouer(0.35 + f * 0.3, p); Son.jouer("impact_sol", p, f * 2.0); Etat.vib(int(70 + f * 70), 1.0); Jeu.i.degats_zone(p, r, d, {"type": "coup", "recul": 9.0 + f * 3.0, "leve": 5.0 + f * 2.0, "etourdi": 0.7 + f * 0.3}); mo.decor.frapper(p, r * 0.75, 3.0 + f * 3.0)
	if mo.mouille(p) > 0.05: Fx.i.gerbe("eau", Vector3(p.x, mo.eau, p.z), Vector3.UP, 1.0 + f); conduire(p, r * 2.2)
## La foudre portée par l'eau ou le métal.
func conduire(p: Vector3, r: float) -> void:
	var d := 14.0 * sort() * (1.0 + Etat.bonus("conduit")); var n := 0; Jeu.i.elec = Vector4(p.x, p.z, r, 1.0); Jeu.i.eau_elec = 1.0
	for e in Jeu.i.ennemis: if not e.mort and e.global_position.distance_to(p) < r and (mo.mouille(e.global_position) > 0.05 or e.metal): e.degats(d, p, {"type": "foudre", "etourdi": 1.2}); Fx.i.eclair(p, e.centre(), couleur(), 0.10, 0.3, 2); n += 1; if n > 7: break
	Son.jouer("arc", p, 2.0)
func _impact(n: int) -> void:
	if etat == ACTION and act.has("lancer"): _lancer_vrai(); act["libre"] = true; return
	if etat == SAISIE and act.has("jet"): _jet(); return
	if etat == ACTION and act.has("exec"): _exec_coup(n); return
	if etat == CINE: Jeu.i.film_impact(n); return
	if etat == ACTION and act.has("att"): _frapper()
func _frapper() -> void:
	var A: Array = act.att; var geste_: String = act.anim; var eff_: String = str(act.get("eff", "")); act.n += 1; act.libre = true; var o := centre() + av() * 0.4; var t := 0; var d: float = A[0] * force() * (1.0 + 0.07 * Etat.s.marteau.poids if mj.en_main() else 1.0) * (1.0 + act.get("puiss", 0.0)); var pe: float = A[1] + 0.12 * forme; var lourd: bool = A[0] > 20; var pt := o + av() * 1.4
	for e in Jeu.i.ennemis:
		if e.mort: continue
		var l := e.proche(o); if l > pe: continue
		var v := e.centre() - o; v.y = 0.0; if l > 0.7 and v.length() > 0.6 and v.normalized().angle_to(av()) > A[2] and not e.grand: continue
		if e.grand and l > 0.8 and v.normalized().angle_to(av()) > 1.9: continue
		var p := e.point(o); t += 1; pt = p; e.degats(d, global_position, {"type": "marteau" if mj.en_main() else "coup", "recul": av() * A[3] + Vector3.ZERO, "leve": A[4], "etourdi": A[5], "p": p, "lourd": lourd, "foudre": 0.25 if forme in [2, 6] else 0.0})
	var br := mo.decor.frapper(centre() + av() * 1.5, 1.3, (2.5 if lourd else 1.0) * (0.7 + 0.3 * forme), av())
	if t > 0: _touche_ennemi(pt, lourd, t)
	elif br > 0: Fx.i.secouer(0.3); Jeu.i.arret(0.05)
	if etat != ACTION: return # le coup a déclenché une scène
	if lourd: _effet(eff_, pt)
	elif geste_ in ["leg4", "poing3"]: Fx.i.onde(global_position + av() * 1.6, 3.2, couleur(), 0.4, 0.5, 0.6); Fx.i.secouer(0.16)
func _touche_ennemi(p: Vector3, lourd: bool, n: int) -> void:
	var c := couleur(); Son.jouer("marteau_coup" if mj.en_main() else "poing", p, 2.0 if lourd else 0.0); Fx.i.gerbe("foudre" if forme in [2, 6] or lourd else "etincelles", p, av() + Vector3.UP * 0.4, 1.1 if lourd else 0.8, {"col": c} if lourd else {}); Fx.i.lumiere(p, c, 5.0 if lourd else 3.0, 8.0, 0.18); Fx.i.secouer(0.30 if lourd else 0.15); Jeu.i.arret(0.085 if lourd else 0.045); Etat.vib(55 if lourd else 25, 0.9 if lourd else 0.45); touche_ok(6.0 if lourd else 3.0)
func touche_ok(x: float) -> void: foudre = minf(Etat.foudre_max(), foudre + x); ulti = minf(100.0, ulti + x * 0.32 * (1.0 + Etat.bonus("ultime"))); combat = 6.0; coup.emit(1)
func _effet(eff: String, p: Vector3) -> void: # fin de combinaison, choisie par le joueur
	var g := sol_sous(global_position + av() * 2.0); var c := couleur(); var f: float = 1.0 + act.get("puiss", 0.0)
	match eff:
		"": choc_sol(g, 3.4 * f, 8.0 * force() * f, 0.35 * f)
		"onde": choc_sol(g, 7.5, 20.0 * force(), 1.1)
		"eclair": var e := viser(16.0, 1.2); var q := e.sol() if e else g + av() * 4.0; Fx.i.foudroie(q, c, 1.1); Jeu.i.degats_zone(q, 4.5, 30.0 * sort(), {"type": "foudre", "leve": 6.0, "etourdi": 1.2, "recul": 3.0})
		"projection": Jeu.i.degats_zone(global_position + av() * 2.2, 3.6, 14.0 * force(), {"type": "coup", "leve": 15.0, "etourdi": 1.4, "recul": 0.5}); Fx.i.onde(g, 4.0, c, 0.5, 6.0); Fx.i.gerbe("poussiere", g, Vector3.UP, 1.4, {"cone": 0.3, "vit": 14.0}); velocity.y = 12.5; au_sol = false; act["air"] = true
		"tornade": pv.lame_vent(global_position + av() * 1.5, av())
		"telefrappe": var e := viser(30.0, 2.4); if e: _teleflash(e.global_position - (e.global_position - global_position).normalized() * (e.rayon + 1.6)); _tourner(e.global_position - global_position); e.degats(34.0 * force(), global_position, {"type": "foudre", "recul": av() * 12.0, "leve": 5.0, "etourdi": 1.0}); Fx.i.onde(sol_sous(global_position), 5.0, c)
		"implosion": pv.implosion(g + av() * 2.0)
func _lacher_charge() -> void: act.charge = false; var k: float = clampf(act.tc / 1.1, 0.0, 1.0); act["puiss"] = k * 1.6; corps.fige = false; corps.jouer("lourd2", 0.06, 1.3, true); act.anim = "lourd2"; act.att = ATT.lourd2; act.libre = false; act.ti = 0.4; act.td = corps.duree("lourd2") / 1.3; _te = 0.0; Son.jouer("effort", centre(), 2.0)

# --- saisie, exécution ---
func saisir(e: Ennemi) -> void:
	if not libre() or e.grand or e.mort: return
	saisi = e; e.saisir(); etat = SAISIE; _te = 0.0; act = {"vol": not au_sol}; corps.jouer("saisir", 0.08, 1.2, true); Son.jouer("saisir", centre()); Etat.vib(50, 0.7); _tourner(e.global_position - global_position); seq = ""
func _projeter(lourd: bool) -> void:
	if act.has("jet") or saisi == null: return
	if lourd and not au_sol: var h := global_position.y - mo.hp(global_position); plonger(); act.h = h; return
	act["jet"] = true; act["lourd"] = lourd; var c := viser(40.0, 0.8, true); act["d"] = (c.centre() - centre()).normalized() if c and c != saisi else _vers_visee(60.0); _tourner(act.d); _te = 0.0; corps.jouer("projeter", 0.06, 1.3, true)
func _jet() -> void:
	if saisi: var e := saisi; saisi = null; var v: Vector3 = act.d * (30.0 + forme * 3.0) + Vector3.UP * 3.0; e.projeter(v, 24.0 * force()); Son.jouer("marteau_souffle", centre(), 3.0); Fx.i.secouer(0.2); Etat.vib(60, 0.8)
	etat = ACTION; act = {"anim": "projeter", "libre": true, "td": 0.5, "n": 9, "vol": act.get("vol", false)}; _te = 0.0
func executer(e: Ennemi) -> void:
	if not libre() or e.mort: return
	etat = ACTION; _te = 0.0; var a := "execution1" if randf() < 0.5 else "execution2"; if e.grand: a = "execution2"
	var d := e.global_position - global_position; d.y = 0; _tourner(d); if not e.grand: global_position = _corrige(e.global_position - d.normalized() * (1.35 + e.rayon * 0.4)); e.etourdir(4.0)
	act = {"exec": e, "libre": false, "td": corps.duree(a) / 1.05, "n": 0, "nb": maxi(1, corps.impacts(a).size())}; corps.jouer(a, 0.08, 1.05, true); inv = act.td + 0.3; Son.jouer("execution", centre()); Jeu.i.ralenti(0.45, 0.5); cam.recul = -1.4
func _corrige(p: Vector3) -> Vector3:
	var y := mo.hp(p); if absf(y - global_position.y) < 2.5: p.y = maxf(y, p.y if not au_sol else y)
	return p
func _exec_coup(n: int) -> void:
	var e: Ennemi = act.exec; if not is_instance_valid(e): return
	act.n += 1; var p := e.centre(); Fx.i.gerbe("sang", p, av() + Vector3.UP, 1.4); Son.jouer("os_brise", p, 2.0); Fx.i.secouer(0.4); Etat.vib(90, 1.0); Jeu.i.arret(0.10)
	if act.n >= act.nb: Son.jouer("marteau_coup", p, 3.0); Fx.i.foudroie(e.sol(), couleur(), 0.7, true); e.degats(9999.0 if not e.chef else e.vie_max * 0.12, global_position, {"type": "execution", "recul": av() * 6.0, "leve": 3.0, "etourdi": 1.0}); soigner(8.0 + Etat.bonus("soin_exec")); touche_ok(14.0); cam.recul = 0.0
	else: e.secoue()

# --- dégâts reçus ---
func soigner(x: float) -> void: vie = minf(Etat.vie_max(), vie + x)
## Renvoie vrai si le coup a porté. o : lourd, imparable, foudre
func degats(d: float, src: Vector3, o := {}) -> bool:
	if etat in [MORT, CINE] or Jeu.i.film_actif(): return false
	if inv > 0.0:
		if etat == ESQUIVE and prec > 0.0: prec = 0.0; Jeu.i.ralenti(0.35, 0.5); ulti = minf(100.0, ulti + 5.0); Fx.i.gerbe("ames", centre(), Vector3.UP, 0.8, {"col": couleur()}); Son.jouer("prescience", null, -10.0, 1.4)
		return false
	if pv.pare(d, src): return false
	var v := src - global_position; v.y = 0.0; combat = 8.0
	if etat == PARADE and not o.get("imparable", false) and (v.length() < 0.5 or v.normalized().dot(av()) > -0.2):
		_tourner(v)
		if _te < 0.24 * (1.0 + Etat.bonus("parade")): _parfaite(src, d, o); return false
		d *= 0.22; foudre = maxf(0.0, foudre - d * 0.5); Son.jouer("parade", centre()); Fx.i.gerbe("etincelles", centre() + av() * 0.8, v.normalized(), 0.9); Fx.i.secouer(0.22); velocity = -v.normalized() * (7.0 if o.get("lourd", false) else 3.0); Etat.vib(40, 0.6); vie -= d; if vie <= 0.0: vie = 1.0
		return false
	d *= Jeu.i.pitie() * Etat.diff_degats() * maxf(0.25, 1.0 - Etat.bonus("armure") - armure_b) * (0.6 if etat == SAISIE else 1.0) / (0.85 + forme * 0.15); vie -= d; touche_t = 1.0; Son.jouer("chair", centre()); if d > 9.0 or randf() < 0.4: Son.jouer("douleur", centre())
	Fx.i.gerbe("sang", centre(), -v.normalized() + Vector3.UP * 0.4, 0.7); Fx.i.secouer(clampf(d * 0.022, 0.15, 0.7)); Etat.vib(int(40 + d * 3), clampf(d * 0.04, 0.3, 1.0)); Jeu.i.blesse(d)
	if vie <= 0.0:
		if Etat.bonus("refus") > 0.0 and refus: refus = false; vie = Etat.vie_max() * 0.33; inv = 2.0; Fx.i.foudroie(global_position, couleur(), 1.6); Jeu.i.degats_zone(global_position, 9.0, 30.0 * sort(), {"type": "foudre", "recul": 14.0, "leve": 6.0, "etourdi": 1.5}); return true
		_mourir(); return true
	if saisi and o.get("lourd", false): saisi.lacher(Vector3.UP * 3.0); saisi = null
	if etat == SAISIE and saisi: return true
	if o.get("lourd", false) and _solide <= 0.0: _encaisse(-v.normalized(), true, float(o.get("recul", 9.0)))
	elif not (etat == ACTION and act.get("att", [0])[0] > 20) and d > 5.0: _encaisse(-v.normalized(), false, 3.0)
	return true
var _solide := 0.0
func _encaisse(d: Vector3, fort: bool, r: float) -> void:
	corps.fige = false; var vol: bool = etat == VOL; etat = TOUCHE; _te = 0.0; act = {"fort": fort, "vol": vol}; velocity = d * r + Vector3.UP * (5.0 if fort else 0.0)
	if fort: au_sol = false; inv = 2.0; _solide = 4.5 # à terre on ne le frappe plus, relevé on ne le renverse pas aussitôt
	corps.jouer("touche_fort" if fort else "touche", 0.05, 1.0, true)
	if fort: _tourner(-d)
func _parfaite(src: Vector3, d: float, _o: Dictionary) -> void:
	Son.jouer("parade_parfaite", null); corps.jouer("parade_ok", 0.03, 1.2, true); Jeu.i.arret(0.12); Jeu.i.ralenti(0.3, 0.55); Fx.i.lumiere(centre() + av(), Color(1, 0.95, 0.8), 9.0, 14.0, 0.3); Fx.i.gerbe("etincelles", centre() + av() * 0.9, Vector3.UP, 1.6, {"n": 2}); Fx.i.onde(global_position, 5.0, couleur(), 0.4, 1.0); Etat.vib(90, 1.0); inv = 0.5; foudre = minf(Etat.foudre_max(), foudre + 20.0); touche_ok(16.0); act["libre"] = true; Jeu.i.exploit("parade")
	for e in Jeu.i.ennemis: if not e.mort and e.proche(src) < 2.5 + e.rayon and e.proche(centre()) < 9.0: e.pare(d); Fx.i.eclair(main_d(), e.centre(), couleur(), 0.18, 0.3, 3)
func _mourir() -> void:
	vie = 0.0; etat = MORT; _te = 0.0; corps.fige = false; velocity = Vector3.ZERO; if saisi: saisi.lacher(Vector3.ZERO); saisi = null
	corps.jouer("mort", 0.1); Son.jouer("douleur", null, 3.0, 0.8); Son.arreter("vol"); pv.tout_arreter(); vaincu.emit()
func relever(p: Vector3, l := PI) -> void: # reprise à un autel
	global_position = p; velocity = Vector3.ZERO; vie = Etat.vie_max(); foudre = Etat.foudre_max(); etat = SOL; act = {}; lac = l; inv = 2.0; refus = true; au_sol = true; corps.jouer("idle", 0.0); mj.saisir_(); cape.replacer(); cam.lac = l; cam.tan_ = -0.12; cam.cible = null; cam.placer()

# --- boucle ---
func dir_monde() -> Vector3: return (cam.av() * -stick.y + cam.dt_() * stick.x).limit_length(1.0)
func _fini(a: String) -> void:
	if etat == CINE and act.has("transfo"): _repos()
	elif etat == ACTION and (act.has("lancer") or act.has("exec") or act.has("att") or act.has("sort")) and a == corps.anim:
		if act.has("sort") and not act.get("fait", false): act["fait"] = true; pv.geste()
		if etat == ACTION: _repos()
	elif etat == TOUCHE:
		if a == "touche_fort": corps.jouer("chute_sol", 0.1)
		elif a == "chute_sol": corps.jouer("releve", 0.1, 1.5)
		else: _repos()
	elif etat == PARADE and a == "parade_ok": _repos()
	elif etat == SAISIE and act.has("jet"): _jet()
	elif a in ["atterrit", "atterrit_lourd", "attrape", "rappel", "decollage"]: corps.anim = a + "_"
func _repos() -> void:
	corps.fige = false; corps.param("esprit", 0.0); var v: bool = act.get("vol", false) and not au_sol; act = {}; _te = 0.0; etat = VOL if v else (SOL if au_sol else AIR); if etat == VOL: Son.boucle("vol", "vol_boucle", null, -20.0)
	if _tampon != "" and _tb > 0.0: var k := _tampon; _tampon = ""; _demande(k)
func _pas(_n: int) -> void:
	if not au_sol or not etat in [SOL, ACTION, ESQUIVE]: return
	var p := global_position; var v := velocity.length(); var s := "pas_pierre"
	if mo.mouille(p) > 0.08: s = "pas_eau"; Fx.i.gerbe("eau", Vector3(p.x, mo.eau, p.z), Vector3.UP, 0.35, {"n": 0})
	elif Monde.i.am.pl == 1.0 or mo.zone(p) == "montagnes": s = "pas_neige"
	elif mo.zone(p) in ["foret", "lande", "racines"]: s = "pas_boue"
	Son.jouer(s, p, -6.0 + minf(v, 14.0) * 0.4); if v > 11.0: Fx.i.gerbe("poussiere", p, -velocity, 0.45, {"n": 0}); Fx.i.secouer(0.05)
func _physics_process(dt: float) -> void:
	if mo == null: return
	dt = minf(dt, 0.05); _te += dt; _ts -= dt; _tb -= dt; inv = maxf(0.0, inv - dt); prec -= dt; _solide -= dt; combat -= dt; touche_t = maxf(0.0, touche_t - dt * 2.5); if _ts < 0.0 and etat != ACTION: seq = ""
	_ressources(dt); var d := dir_monde(); var g := 25.0 * pesanteur
	match etat:
		SOL: _au_sol(d, dt)
		AIR: _en_air(d, dt, g)
		VOL: _en_vol(d, dt)
		ACTION: _action(d, dt, g)
		ESQUIVE: _esq(dt, g)
		PARADE:
			velocity.x = move_toward(velocity.x, 0, 30 * dt); velocity.z = move_toward(velocity.z, 0, 30 * dt); velocity.y = 0.0 if act.get("vol", false) else velocity.y - g * dt
		TOUCHE:
			velocity.x = move_toward(velocity.x, 0, 11 * dt); velocity.z = move_toward(velocity.z, 0, 11 * dt); velocity.y = 0.0 if act.get("vol", false) and not act.fort else velocity.y - g * dt; if _te > 2.6: _repos()
		SAISIE: _tient(d, dt, g)
		CINE:
			if act.has("transfo"):
				velocity = Vector3.UP * (0.5 if act.vol else 0.0); var ti := corps.duree("transfo") / corps.vit; if not act.fait and _te > ti * 0.42: _transfo_choc()
				if _te > ti + 0.3: _repos()
			elif not act.get("libre_y", false): velocity = Vector3(0, velocity.y - g * dt, 0)
		MORT: velocity = Vector3(0, velocity.y - g * dt, 0)
	_bouger(dt)
func _ressources(dt: float) -> void:
	_reg += dt; foudre = minf(Etat.foudre_max(), foudre + dt * (4.5 + 1.2 * forme) * (1.0 + Etat.bonus("regen")) * (1.5 if combat < 0.0 else 1.0)); if combat < 0.0 and vie > 0.0: vie = minf(Etat.vie_max(), vie + dt * (0.6 + Etat.bonus("soin"))); refus = true
	_tcv -= dt; if _tcv < 0.0: _tcv = 0.12; cible_vue = viser(14.0, 1.4)
func _vers(v: Vector3, k: float, dt: float) -> void: var w := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3(v.x, 0, v.z), k * dt); velocity.x = w.x; velocity.z = w.z
func _virer(d: Vector3, k: float, dt: float) -> void: if Vector2(d.x, d.z).length() > 0.05: lac = lerp_angle(lac, atan2(d.x, d.z), 1.0 - exp(-dt * k))
func _au_sol(d: Vector3, dt: float) -> void:
	var m := d.length(); var eauv := mo.mouille(global_position); if m < 0.15: sprint = false
	var v := 0.0; if m > 0.08: v = 2.4 if m < 0.45 else F.course[forme]; if sprint and m > 0.6: v = F.sprint[forme]
	v *= clampf(1.0 - eauv * 0.35, 0.45, 1.0) * (1.0 + mo.normale(global_position).dot(d.normalized()) * 0.25 if m > 0.1 else 1.0); _vers(d.normalized() * v if m > 0.08 else Vector3.ZERO, (30.0 if m > 0.08 else 38.0) + v, dt); _virer(d, 11.0 - minf(velocity.length() * 0.22, 5.0), dt); velocity.y = -2.0; var h := Vector2(velocity.x, velocity.z).length(); var ua := corps.anim in ["atterrit", "attrape", "rappel"] and h < 1.5
	if ua: pass
	elif h < 0.3: corps.jouer("idle_combat" if combat > 0.0 else "idle", 0.25)
	elif h < 3.4: corps.jouer("marche", 0.22, clampf(h / 1.9, 0.6, 1.7)); corps.vit = clampf(h / 1.9, 0.6, 1.7)
	elif h < 10.8: corps.jouer("course", 0.18, h / 6.4); corps.vit = h / 6.4
	else: corps.jouer("sprint", 0.18, h / 12.5); corps.vit = clampf(h / 12.5, 0.8, 1.9)
	if not au_sol: etat = AIR; velocity.y = 0.0; _cb = 0
func _en_air(d: Vector3, dt: float, g: float) -> void:
	velocity.y -= g * dt * (0.65 if tenu.has("saut") and velocity.y > 0.0 else 1.0); _vers(d * maxf(F.course[forme], Vector2(velocity.x, velocity.z).length()), 14.0, dt); _virer(d, 5.0, dt); chute_max = minf(chute_max, velocity.y)
	if velocity.y < -1.0 and corps.anim != "saut" or velocity.y < -6.0: corps.jouer("chute", 0.3)
	if au_sol: _atterrir()
func _atterrir() -> void:
	var c := -chute_max; chute_max = 0.0; etat = SOL
	if c > 24.0: _arrive_plonge(clampf((c - 20.0) * 1.5, 2.0, 40.0)); return
	corps.jouer("atterrit", 0.06, 1.3, true); Son.jouer("atterrit", global_position, -4.0 + c * 0.3); Fx.i.gerbe("poussiere", global_position, Vector3.UP, 0.4 + c * 0.03); if c > 13.0: Fx.i.secouer(0.2); Etat.vib(35, 0.5)
	if forme in [2, 6] and c > 9.0: Fx.i.onde(global_position, 6.0, couleur(), 0.5, 1.2); Jeu.i.degats_zone(global_position, 5.5, 10.0 * sort(), {"type": "foudre", "recul": 8.0, "leve": 3.0, "etourdi": 0.7})
func _en_vol(d: Vector3, dt: float) -> void:
	temps_vol += dt; var m := d.length(); if m < 0.2: sprint = false
	var r := cam.regard(); var v := (r * -stick.y + cam.dt_() * stick.x).limit_length(1.0); if tenu.has("saut"): v.y += 0.9
	if tenu.has("descendre"): v.y -= 1.0
	var vm: float = F.rapide[forme] if sprint and m > 0.6 else F.vol[forme]; var k := 2.4 if not sprint else 1.5; if m < 0.2 and not tenu.has("saut"): k = 3.0
	velocity = velocity.lerp(v * vm, 1.0 - exp(-dt * k)); var s := velocity.length(); if m > 0.1: _virer(d if s < 9.0 else d * 0.35 + Vector3(velocity.x, 0, velocity.z).normalized(), lerpf(6.0, 4.2, smoothstep(10.0, 50.0, s)), dt)
	elif cible_vue and combat > 0.0: _virer(cible_vue.global_position - global_position, 4.0, dt)
	_frein -= dt; var hs := Vector2(velocity.x, velocity.z).length()
	if m < 0.2 and hs > 13.0 and corps.anim in ["vol_avant", "vol_rapide"]: _frein = 0.62; corps.jouer("vol_frein", 0.14, 1.0, true); cam.pousse = -5.0; Son.jouer("esquive", global_position, -3.0, 0.75); Etat.vib(40, 0.4)
	elif m > 0.3 and _frein > 0.0: _frein = 0.0
	if corps.anim != "decollage" and _frein <= 0.0: corps.jouer("vol_statique" if s < 6.0 or (velocity.y < 0.0 and hs < 5.0) else ("vol_avant" if s < 38.0 else "vol_rapide"), 0.38)
	Son.boucle("vol", "vol_boucle", null, -24.0 + clampf(s * 0.3, 0.0, 20.0), 0.85 + clampf(s / 160.0, 0.0, 0.6))
	if s > 46.0 and not _super: _super = true; Son.jouer("supersonique", null, 1.0); sillage.choc(velocity); Fx.i.secouer(0.5); cam.pousse = 14.0; Etat.vib(130, 0.9)
	elif s < 34.0: _super = false
	if s > 40.0: var p := global_position; var y := p.y - maxf(mo.hp(p), mo.eau); if y < 9.0 and fmod(_reg, 0.12) < dt: Fx.i.gerbe("eau" if mo.mouille(p) > 0.3 else "poussiere", Vector3(p.x, p.y - y, p.z), Vector3.UP, 1.6)
	if au_sol and temps_vol > 0.4 and (tenu.has("descendre") or velocity.y < -1.0):
		Son.arreter("vol")
		if s > 38.0: _arrive_plonge(s * 0.35)
		else: etat = SOL; corps.jouer("atterrit", 0.1, 1.2, true); chute_max = 0.0
func _action(d: Vector3, dt: float, g: float) -> void:
	if act.has("plonge"):
		velocity = act.d * minf(30.0 + _te * 160.0, 95.0) if _te > 0.16 else Vector3.UP * 1.5
		if _te > 0.16 and fmod(_te, 0.05) < dt: Fx.i.eclair(centre() - act.d * 9.0, centre(), couleur(), 0.25, 0.16, 2)
		if au_sol and _te > 0.18: _arrive_plonge(act.h)
		elif _te > 5.0: _repos()
		return
	if act.get("charge", false):
		act.tc += dt; velocity = Vector3(0, velocity.y - g * dt, 0); _virer(d, 6.0, dt); if fmod(act.tc, 0.12) < dt: Fx.i.eclair(mj.global_position + Vector3(randf_range(-2, 2), randf_range(0, 3), randf_range(-2, 2)), mj.global_position, couleur(), 0.05 + act.tc * 0.06, 0.12, 1); Son.jouer("arc", mj.global_position, -8.0)
		if act.tc > 1.6: _lacher_charge()
		return
	var vol: bool = act.get("vol", false); var air: bool = act.get("air", false) or not au_sol
	if act.has("att") or act.has("exec"):
		if act.has("att") and act.sans and act.n == 0 and _te > act.ti: _frapper()
		var c = act.get("c"); if c != null and is_instance_valid(c) and not c.mort and _te < act.ti: # rejoint sa cible au moment de l'impact
			var q: Vector3 = c.global_position - global_position
			if air: q.y += c.hauteur * 0.3 - 0.6
			else: q.y = 0.0
			var l: float = maxf(0.0, q.length() - c.rayon - 1.2); var vv := q.normalized() * minf(l / maxf(act.ti - _te, 0.05), 34.0)
			if air: velocity = vv
			else: velocity.x = vv.x; velocity.z = vv.z
			_tourner(q)
		elif air: velocity = velocity.move_toward(Vector3.ZERO, 26.0 * dt)
		else: var a: float = act.att[6] if act.has("att") and _te < act.ti else 0.0; _vers(av() * a, 60.0, dt)
		if not vol and not au_sol: velocity.y -= g * dt * (0.18 if _te < 0.45 else 0.8)
		elif not air: velocity.y = -2.0
		if act.get("peut_charger", false) and tenu.has("lourd") and _te > act.ti * 0.62 and act.n == 0 and au_sol: act.erase("peut_charger"); act["charge"] = true; act["tc"] = 0.0; corps.jouer("lourd_charge", 0.12)
		if _te > act.td: _repos()
		elif act.libre and _te > act.ti + 0.12 and _tampon != "" and _tb > 0.0: var k := _tampon; _tampon = ""; _demande(k)
		elif act.libre and act.has("att") and _te > act.ti + 0.22 and stick.length() > 0.5: _repos()
		return
	if vol: velocity = velocity.lerp(d * 8.0, 1.0 - exp(-dt * 3.0))
	else: _vers(d * (4.5 if act.has("lancer") else 1.5), 40.0, dt); velocity.y = velocity.y - g * dt * (0.4 if act.has("lancer") else 1.0) if not au_sol else -2.0
	if act.has("sort"): pv.pendant(dt)
	if act.has("lancer") and not act.get("libre", false) and _te > 0.5: _lancer_vrai(); act.libre = true
	if _te > act.get("td", 1.6): _repos()
func _esq(dt: float, g: float) -> void:
	var k := clampf(1.0 - _te / 0.5, 0.0, 1.0); var v: Vector3 = act.d * (4.0 + 17.0 * k * k) * (0.35 if forme in [2, 6] else 1.0) * (1.4 if forme == 5 else 1.0); velocity.x = v.x; velocity.z = v.z; velocity.y = 0.0 if act.vol else velocity.y - g * dt; if absf(wrapf(atan2(act.d.x, act.d.z) - lac, -PI, PI)) < 0.8: _virer(act.d, 14.0, dt)
	if _te > 0.46: _repos()
func _tient(d: Vector3, dt: float, g: float) -> void:
	if saisi == null or not is_instance_valid(saisi) or saisi.mort: saisi = null; _repos(); return
	if not act.has("jet") and _te > 0.35: corps.jouer("tenir", 0.2)
	if _te > 6.5 and not act.has("jet"): saisi.lacher(Vector3.UP * 2.0); saisi = null; _repos(); return
	var vol: bool = act.get("envol", false) or act.get("vol", false)
	act["monte"] = float(act.get("monte", 0.0)) - dt
	if (tenu.has("saut") or act.monte > 0.0) and not au_sol: act["envol"] = true; velocity = velocity.lerp(d * F.vol[forme] * 0.7 + Vector3.UP * 16.0, 1.0 - exp(-dt * 3.0))
	elif vol and not au_sol: velocity = velocity.lerp(d * F.vol[forme] * 0.7, 1.0 - exp(-dt * 3.0))
	else: _vers(d * 4.2, 30.0, dt); velocity.y = -2.0 if au_sol else velocity.y - g * dt
	if not act.has("jet"): _virer(d, 6.0, dt)
	var m := corps.pos_os("main_g"); var p := m + av() * 0.35; saisi.global_position = p - Vector3.UP * saisi.hauteur * 0.80; saisi.lac = lac + PI; if act.has("jet") and _te > 0.9: _jet()
func _bouger(dt: float) -> void:
	var p0 := global_position; motion_mode = MOTION_MODE_FLOATING if etat == VOL else MOTION_MODE_GROUNDED
	if etat == CINE and act.get("fige", false): velocity = Vector3.ZERO
	else: move_and_slide()
	var p := global_position; var fl := is_on_floor() and velocity.y <= 0.5; var y := mo.hp(p); var sol := fl; var e := mo.eau - 1.25
	if y > -900.0:
		var n := mo.normale(p); if y < e: y = e
		if p.y <= y + 0.02 or (au_sol and etat != VOL and velocity.y <= 0.0 and p.y < y + 0.55 and not fl):
			if p.y < y - 1.2 and etat == VOL: velocity += n * 6.0
			p.y = y; sol = true; if n.y < 0.52 and etat != VOL and not fl: var gl := Vector3(n.x, 0, n.z).normalized(); p += gl * 9.0 * dt; p.y = minf(p.y, mo.hp(p)); velocity.x += gl.x * 14.0 * dt; velocity.z += gl.z * 14.0 * dt
	if mo.plaf and not mo.dessous: var h := mo.haut(p); if p.y + 2.2 > h: p.y = h - 2.2; velocity.y = minf(velocity.y, 0.0); if mo.hp(p) > p.y + 0.3: p = p0
	if absf(p.x) > mo.demi - 20.0 or absf(p.z) > mo.demi - 20.0: p.x = clampf(p.x, -mo.demi + 20.0, mo.demi - 20.0); p.z = clampf(p.z, -mo.demi + 20.0, mo.demi - 20.0)
	p = Jeu.i.borner(p); p.y = minf(p.y, 620.0); if sol and velocity.y < 0.0 and etat != ACTION: chute_max = minf(chute_max, velocity.y); velocity.y = 0.0
	au_sol = sol; global_position = p; if sol and etat in [SOL, ACTION] and y > -900.0 and fmod(_reg, 0.5) < dt: _sur = p
	if p.y < -170.0 and mo.dessous: Jeu.i.flash(Color.BLACK, 0.5); global_position = _sur + Vector3.UP * 1.0; velocity = Vector3.ZERO; vie = maxf(1.0, vie - 12.0); cape.replacer(); etat = AIR; act = {}
	mo.decor.collisions(p)
func _process(dt: float) -> void:
	if mo == null: return
	corps.avancer(dt); _pencher(dt); var c := couleur(); lueur = lerpf(lueur, 0.35 + 0.25 * (forme - 1) * 0.6 + (0.8 if etat == ACTION and act.has("plonge") else 0.0), 1.0 - exp(-dt * 4.0)); corps.param("choc", touche_t * 0.35); var k: float = [0.0, 0.45, 1.3, 1.0, 1.0, 0.8, 1.7][forme] * (1.0 + 0.12 * sin(mo.temps * 9.0)) + (0.75 if mo.nom == "racines" else 0.0); RenderingServer.global_shader_parameter_set("aura_pos", Vector4(global_position.x, global_position.y + 1.4, global_position.z, 7.0 + forme * 1.3 + (6.0 if mo.nom == "racines" else 0.0))); RenderingServer.global_shader_parameter_set("aura_col", Fx.v3(c) * k)
	mj.suivre(dt); cape.simuler(dt); sillage.suivre(dt); _tp -= dt
	if forme in [2, 6] and _tp < 0.0 and corps.visible: _tp = randf_range(0.12, 0.5); var o := centre() + Vector3(randf_range(-0.5, 0.5), randf_range(-0.7, 0.9), randf_range(-0.5, 0.5)); var q := sol_sous(global_position + Vector3(randf_range(-2.4, 2.4), 0, randf_range(-2.4, 2.4))); if q.distance_to(o) < 5.0: Fx.i.eclair(o, q, c, 0.05, 0.14, 2); if randf() < 0.35: Son.jouer("arc", q, -14.0)
func _pencher(dt: float) -> void: # inclinaison du corps : poids dans les virages et en vol
	var v := velocity; var s := v.length(); var but := Vector3.ZERO
	_rl = lerpf(_rl, angle_difference(_lp, lac) / maxf(dt, 0.004), 1.0 - exp(-dt * 7.0)); _lp = lac
	if etat == VOL: # couché sur sa trajectoire, il s'incline dans les virages et se redresse pour freiner
		var g := Vector3(cos(lac), 0, -sin(lac)); var hs := Vector2(v.x, v.z).length(); var w := smoothstep(4.0, 24.0, s) * (1.0 if v.y > 0.0 else smoothstep(3.0, 11.0, hs)); var e := asin(clampf(v.y / maxf(s, 0.1), -1.0, 1.0)); but.x = clampf(PI * 0.5 - e, 0.0, 2.6) * w * 0.94
		but.z = clampf(-atan(_rl * s / 22.0) * 0.85 - v.dot(g) * 0.010, -1.05, 1.05)
		if _frein > 0.0: but.x = -0.34 * smoothstep(0.0, 0.3, _frein)
		elif s < 5.0: but.x += 0.05 * sin(mo.temps * 1.1); but.z += 0.04 * sin(mo.temps * 0.8)
	elif etat == SOL and s > 4.0: var a := (v - _vc) / maxf(dt, 0.005); var r := Vector3(cos(lac), 0, -sin(lac)); but.z = clampf(-a.dot(r) * 0.006, -0.22, 0.22)
	elif etat == ACTION and act.has("plonge"): but.x = 0.5
	_vc = _vc.lerp(v, 1.0 - exp(-dt * 10.0)); _inc = _inc.lerp(but, 1.0 - exp(-dt * (6.0 if etat != VOL else (7.5 if _frein > 0.0 else 4.5)))); corps.basis = Basis(Vector3.UP, lac) * Basis(Vector3.BACK, _inc.z) * Basis(Vector3.RIGHT, _inc.x)
	_piv = lerpf(_piv, 1.0 if etat == VOL else 0.0, 1.0 - exp(-dt * 8.0)); var c := Vector3(0, 1.05, 0); corps.position = (c - corps.basis * c) * _piv + Vector3(0, sin(mo.temps * 1.7) * 0.08 * _piv * (1.0 - smoothstep(3.0, 12.0, s)), 0) # il pivote autour du bassin, pas des pieds
var _rl := 0.0; var _lp := 0.0; var _piv := 0.0; var _frein := 0.0
