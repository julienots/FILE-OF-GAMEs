class_name Ennemi extends CharacterBody3D
## Un mort, une bête, un géant. Elle traque, contourne, attend, recule, et se relève quand elle peut.
enum {DORT, PATROUILLE, TRAQUE, ENCERCLE, EMBUSCADE, ATTAQUE, RETRAITE, ETOURDI, VOLE_, SAISI, PIERRE, MORT, APPARAIT, OBSERVE}
## vie, dégâts, vitesse marche, course, portée, rayon, hauteur, poids (0 léger 1 lourd), sang-froid (attente entre attaques), xp, modèle, échelle
const T := {
	"draugr": {"vie": 62, "deg": 11, "vm": 1.3, "vc": 4.4, "po": 2.3, "ra": 0.45, "ha": 1.95, "po_": 0.2, "at": 1.7, "xp": 9, "m": "draugr", "e": 1.0, "metal": true, "cri": "draugr_attaque", "idle": "draugr_idle", "mort": "draugr_mort"}, "draugr_chef": {"vie": 190, "deg": 19, "vm": 1.3, "vc": 4.9, "po": 2.9, "ra": 0.62, "ha": 2.6, "po_": 0.55, "at": 1.5, "xp": 28, "m": "draugr", "e": 1.34, "metal": true, "cri": "draugr_attaque", "idle": "draugr_idle", "mort": "draugr_mort"},
	"spectre": {"vie": 70, "deg": 14, "vm": 1.6, "vc": 6.2, "po": 2.8, "ra": 0.5, "ha": 2.2, "po_": 0.1, "at": 2.2, "xp": 14, "m": "spectre", "e": 1.0, "cri": "spectre_attaque", "idle": "spectre_murmure", "mort": "spectre_mort"}, "pendu_": {"vie": 80, "deg": 15, "vm": 1.7, "vc": 6.6, "po": 2.8, "ra": 0.5, "ha": 2.2, "po_": 0.1, "at": 2.0, "xp": 18, "m": "spectre", "e": 1.05, "voile": true, "cri": "spectre_attaque", "idle": "spectre_murmure", "mort": "spectre_mort"},
	"varg": {"vie": 78, "deg": 13, "vm": 2.0, "vc": 10.5, "po": 3.0, "ra": 0.75, "ha": 1.5, "po_": 0.25, "at": 1.5, "xp": 14, "m": "varg", "e": 1.0, "cri": "varg_attaque", "idle": "varg_grogne", "mort": "varg_mort"}, "jotunn": {"vie": 420, "deg": 30, "vm": 1.9, "vc": 4.6, "po": 5.0, "ra": 1.5, "ha": 5.0, "po_": 1.0, "at": 2.6, "xp": 60, "m": "jotunn", "e": 1.0, "grand": true, "cri": "jotunn_cri", "idle": "jotunn_cri", "mort": "jotunn_mort"},
	"rampant": {"vie": 66, "deg": 14, "vm": 2.4, "vc": 8.6, "po": 2.8, "ra": 0.6, "ha": 1.4, "po_": 0.1, "at": 1.6, "xp": 15, "m": "rampant", "e": 1.0, "cri": "rampant_cri", "idle": "rampant_clic", "mort": "rampant_mort"}, "ombre": {"vie": 130, "deg": 20, "vm": 1.8, "vc": 7.5, "po": 3.0, "ra": 0.5, "ha": 2.2, "po_": 0.2, "at": 1.4, "xp": 24, "m": "spectre", "e": 1.12, "noir": true, "cri": "spectre_attaque", "idle": "regard_present", "mort": "spectre_mort"}}
var genre := ""; var D := {}; var mo: Monde; var mod: Perso; var etat := PATROUILLE; var vie := 1.0; var vie_max := 1.0; var mort := false; var grand := false; var chef := false; var metal := false; var rayon := 0.5; var hauteur := 2.0; var lac := 0.0; var t := 0.0; var ch := {}; var camp := ""
var maison := Vector3.ZERO; var but := Vector3.ZERO; var alerte := 0.0; var att_t := 1.0; var act := {}; var au_sol := false; var leve := false; var lent := 0.0; var etd := 0.0; var chaine_ := 0.0; var pierre_ := 0.0; var t_faille := 0.0; var fache := 0.0; var cote := 1.0; var _jet := 0.0; var _n := 0; var _choc := 0.0; var _dis := -1.0; var voile_ := 0.0; var vu := 0.0; var plafond := false; var _attente := 0.0; var allie_ := false; var duree_vie := 0.0; var _ci: Node3D = null; var _tc := 0.0; var _idle := 3.0; var _ev := Vector3.ZERO; var _tev := 0.0; var _diff := []; var jauge := 0.0; var _pas_l := false; var ech_ := 1.0; var tue_par := ""
signal tombe(e: Ennemi)

var plancher := -1e9 # le dernier regard ne meurt que sous le dernier tonnerre
func naitre(g: String, p: Vector3, m: Monde) -> Ennemi:
	genre = g; D = T.get(g, {}); mo = m; global_position = p; maison = p; but = p; _regler(); return self
func _regler() -> void:
	vie_max = D.vie * Etat.diff_vie() * (1.0 + 0.055 * (Etat.s.niv - 1)) * (1.0 + 0.10 * (Etat.s.formes - 1)); vie = vie_max; rayon = D.ra; hauteur = D.ha; grand = D.get("grand", false); metal = D.get("metal", false); ech_ = D.e; cote = 1.0 if randf() < 0.5 else -1.0; collision_layer = 4; collision_mask = 2; lac = randf() * TAU
	var s := CapsuleShape3D.new(); s.radius = minf(rayon, hauteur * 0.45); s.height = hauteur; var c := CollisionShape3D.new(); c.shape = s; c.position.y = hauteur * 0.5; add_child(c); mod = Perso.new(); add_child(mod); mod.charger(D.m, mo.bruit); mod.scale = Vector3.ONE * D.e; mod.impact.connect(_impact); mod.fini.connect(_fini); mod.pas.connect(_pas)
	mod.param("efface", 1.0); mod.param("oeil", 0.8); mod.param("runes", 0.6); mod.param("yeux", Vector3(0.45, 0.85, 1.0)); mod.param("teinte", Vector3.ONE * randf_range(0.8, 1.1) * Vector3(randf_range(0.94, 1.05), 1, randf_range(0.94, 1.06))); if D.get("voile", false): voile_ = 1.0
	if D.get("noir", false): mod.param("noirceur", 0.92); mod.param("yeux", Vector3(1.0, 0.15, 0.3)); mod.param("oeil", 1.6)
	if D.m == "spectre" and not D.get("noir", false): mod.param("esprit", 0.75); mod.param("rune", Vector3(0.35, 0.65, 0.75))
	_jouer("idle"); mod.ap.advance(randf() * 2.0)
func _jouer(n: String, f := 0.2, v := 1.0, enc := false) -> void: mod.jouer(n, f, v, enc)
func centre() -> Vector3: return global_position + Vector3.UP * hauteur * 0.55 * (-1.0 if plafond else 1.0)
func sol_() -> float: return mo.hp(global_position)
func sol_sous_() -> Vector3: var y := sol_(); return Vector3(global_position.x, y if y > -900.0 else global_position.y, global_position.z)
func cache() -> bool: return voile_ > 0.6 and vu <= 0.0
func proche(p: Vector3) -> float: # distance d'un point à la peau
	var a := global_position + Vector3.UP * rayon; var b := global_position + Vector3.UP * maxf(hauteur - rayon, rayon + 0.01); if plafond: b = global_position - Vector3.UP * hauteur
	return maxf(0.0, Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p) - rayon)
func proche_seg(a: Vector3, b: Vector3) -> float:
	var c := global_position + Vector3.UP * rayon; var d := global_position + Vector3.UP * maxf(hauteur - rayon, rayon + 0.01); var q := Geometry3D.get_closest_points_between_segments(a, b, c, d); return maxf(0.0, q[0].distance_to(q[1]) - rayon)
func point(p: Vector3) -> Vector3: var a := global_position + Vector3.UP * 0.4; var b := global_position + Vector3.UP * hauteur * 0.85; var q := Geometry3D.get_closest_point_to_segment(p, a, b); return q + (p - q).limit_length(rayon * 0.8)
func sol() -> Vector3: return sol_sous_()

# --- coups reçus ---
func degats(d: float, src: Vector3, o := {}) -> void:
	if mort or etat == APPARAIT and chef: return
	var ty: String = o.get("type", "coup"); vu = maxf(vu, 5.0 if ty == "foudre" else 2.4)
	if Jeu.i.fige_ and ty != "execution": _diff.append([d, src, o]); _choc = 0.6; Fx.i.gerbe("etincelles", o.get("p", centre()), Vector3.UP, 0.4, {"n": 0}); return
	if pierre_ > 0.0: d *= 1.8; if d > 12.0 or vie - d < vie_max * 0.25: d *= 2.0; pierre_ = 0.0; Fx.i.debris(centre(), rayon * 2.0, centre() - src, false, "pierre")
	if etat in [ETOURDI, VOLE_] or chaine_ > 0.0: d *= 1.2
	if lent > 0.0: d *= 1.1
	vie = maxf(vie - d, plancher); _choc = 1.0; alerte = 14.0; fache = minf(1.0, fache + 0.2); jauge = 3.0; Jeu.i.coup_porte(self, d)
	var p: Vector3 = o.get("p", centre()); if ty != "vent": Fx.i.gerbe("sang" if not D.m in ["spectre", "jotunn"] else ("ames" if D.m == "spectre" else "gravats"), p, (p - src).normalized() + Vector3.UP * 0.3, 0.8 if d < 20 else 1.2)
	if float(o.get("foudre", 0.0)) > 0.0: Fx.i.eclair(p, p + Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)) * hauteur * 0.5, Etat.COUL_F[Jeu.i.thor.forme], 0.06, 0.2, 2)
	if vie <= 0.0: _mourir(o, src); return
	_reagir(d, src, o)
func _reagir(d: float, src: Vector3, o: Dictionary) -> void:
	if etat == SAISI or etat == PIERRE: return
	var po: float = D.po_; var r: Vector3 = o.get("recul", Vector3.ZERO) if o.get("recul") is Vector3 else (centre() - src).normalized() * float(o.get("recul", 0.0)); r.y = maxf(r.y, 0.0); var l := float(o.get("leve", 0.0)) * (1.0 - po * 0.75); var e := float(o.get("etourdi", 0.0)) * (1.0 - po * 0.55)
	if grand: # un géant ne vole pas : il chancelle quand on insiste
		_n += 1; etd += d / vie_max * 5.0; if etd > 1.0 or e > 0.9: etd = 0.0; etourdir(1.6)
		return
	velocity += r * (1.0 - po * 0.6); if l > 1.0 or (velocity.y > 2.0): velocity.y = maxf(velocity.y, l); _envoler()
	elif e > 0.1 or d > 5.0: act = {}; etat = ETOURDI; t = 0.0; etd = maxf(e, 0.28); _jouer("touche", 0.05, 1.2, true); plafond = false
func _envoler() -> void: etat = VOLE_; t = 0.0; act = {}; au_sol = false; plafond = false; _jouer("touche", 0.05, 0.6, true)
func etourdir(x: float) -> void:
	if mort or etat == SAISI: return
	act = {}; if etat != VOLE_: etat = ETOURDI
	t = 0.0; etd = maxf(etd, x); _jouer("touche", 0.08, 0.7 if x > 1.0 else 1.0, true)
func secoue() -> void: _choc = 1.0; _jouer("touche", 0.03, 1.6, true)
func pare(_d: float) -> void: etourdir(2.6 if not chef else 1.8); velocity = -av() * 5.0; _choc = 1.0; Son.jouer(D.get("cri", ""), centre(), -4.0, 0.9)
func projeter(v: Vector3, d: float) -> void: if etat == SAISI or not mort: etat = VOLE_; t = 0.0; velocity = v; _jet = d; au_sol = false; plafond = false; collision_mask = 2; mod.basis = Basis.IDENTITY; _jouer("touche", 0.05, 0.5, true)
func saisir() -> void: etat = SAISI; act = {}; velocity = Vector3.ZERO; plafond = false; _jouer("touche", 0.1, 0.5, true)
func lacher(v: Vector3) -> void: if not mort: _envoler(); velocity = v
func attirer(p: Vector3, x: float, leve_: bool) -> void:
	if mort or etat == SAISI: return
	var v := p - centre(); if grand: global_position += Vector3(v.x, 0, v.z).limit_length(x * 0.05); return
	velocity += v.normalized() * x; velocity = velocity.limit_length(26.0); if etat != VOLE_ and leve_: _envoler()
func leviter(y: float, dt: float) -> void:
	if mort or etat == SAISI: return
	if etat != VOLE_: _envoler(); Son.jouer(D.get("cri", ""), centre(), -8.0)
	t = 0.0; velocity = velocity.lerp(Vector3(0, (y - global_position.y) * 2.0, 0), 1.0 - exp(-dt * 5.0)); velocity.y += 19.0 * dt
func petrifier(x: float) -> void:
	if mort: return
	etat = PIERRE; pierre_ = x; act = {}; velocity = Vector3.ZERO; mod.fige = true; plafond = false; Son.jouer("matiere", centre(), -8.0)
func enchainer(x: float) -> void: chaine_ = x; etourdir(minf(x, 1.2)); vu = maxf(vu, x)
func effacer() -> void:
	if mort: return
	vie = 0.0; _mourir({"dissout": true, "vite": true}, centre())
func _mourir(o: Dictionary, src: Vector3) -> void:
	mort = true; etat = MORT; t = 0.0; mod.fige = false; pierre_ = 0.0; collision_layer = 0; vu = 9.0; tue_par = o.get("type", ""); Son.jouer(D.get("mort", ""), centre()); var r: Vector3 = o.get("recul", Vector3.ZERO) if o.get("recul") is Vector3 else (centre() - src).normalized() * float(o.get("recul", 0.0)); if not grand: velocity = (velocity + r * 1.3).limit_length(24.0); velocity.y = maxf(velocity.y, float(o.get("leve", 0.0)) * 0.7)
	_jouer("mort", 0.08, 1.15, true); _dis = 2.6 if not o.get("vite", false) else 0.05; if o.get("dissout", false): _dis = 0.05; mod.param("dcol", Fx.v3(Etat.COUL_F[Jeu.i.thor.forme]))
	tombe.emit(self)

# --- esprit ---
func av() -> Vector3: return Vector3(sin(lac), 0, cos(lac))
func cible() -> Node3D: # le héros, ou l'allié le plus proche
	_tc -= 0.016
	if _ci != null and is_instance_valid(_ci) and _tc > 0.0 and not (_ci is Ennemi and _ci.mort): return _ci
	_tc = 0.6; _ci = null; var b := 1e9
	if allie_:
		for e in Jeu.i.ennemis: if not e.mort and not e.cache(): var l: float = e.global_position.distance_to(global_position); if l < b: b = l; _ci = e
		if b > 40.0: _ci = Jeu.i.thor
	else:
		_ci = Jeu.i.thor; b = global_position.distance_to(Jeu.i.thor.global_position); for e in Jeu.i.allies: if not e.mort: var l: float = e.global_position.distance_to(global_position) * 1.25; if l < b: b = l; _ci = e
	return _ci
func _physics_process(dt0: float) -> void:
	if mo == null: return
	var dt := dt0 * (Jeu.i.tps if not allie_ else 1.0) * (0.4 if lent > 0.0 else 1.0); lent = maxf(0.0, lent - dt0); if Jeu.i.fige_ and not allie_: return
	if _diff.size() and not mort:
		var L := _diff; _diff = []; var s := 0.0
		for q in L: s += q[0]
		var der: Array = L[-1]; Fx.i.lumiere(centre(), Etat.COUL_F[4], 6.0, 10.0, 0.3); degats(s * 1.15, der[1], der[2]); if mort: return
	dt = minf(dt, 0.05); if dt <= 0.0: return
	t += dt; att_t -= dt; alerte -= dt; vu = maxf(0.0, vu - dt); t_faille -= dt; chaine_ = maxf(0.0, chaine_ - dt); jauge -= dt; _choc = maxf(0.0, _choc - dt * 6.0); _tev -= dt; if duree_vie > 0.0: duree_vie -= dt; if duree_vie <= 0.0 and not mort: effacer()
	_penser(dt); _bouger(dt)
func _process(dt0: float) -> void:
	if mo == null: return
	var dt := dt0 * (Jeu.i.tps if not allie_ else 1.0) * (0.4 if lent > 0.0 else 1.0); if Jeu.i.fige_ and not allie_: dt = 0.0
	var c := get_viewport().get_camera_3d(); var l := c.global_position.distance_to(global_position) if c else 0.0; mod.cadence(1 if l < 30.0 or grand else (2 if l < 60.0 else 4)); mod.avancer(dt); _afficher(dt, l)
func _afficher(dt: float, l: float) -> void:
	mod.visible = l < 160.0 or grand; mod.param("choc", _choc * 0.7); mod.param("pierre", 1.0 if pierre_ > 0.0 else 0.0)
	if voile_ > 0.0: mod.param("voile", clampf(1.0 - vu * 2.0, 0.0, 1.0) * (0.5 if etat == ATTAQUE else 1.0) * (1.0 - 0.4 * smoothstep(7.0 + 6.0 * Etat.bonus("vue"), 2.0, Jeu.i.thor.global_position.distance_to(global_position))))
	if mort and _dis >= 0.0: _dis -= dt; if _dis < 0.0: _dis = -1.0; _dt_dis = 0.001
	if _dt_dis > 0.0: _dt_dis += dt * 0.75; mod.param("dissout", _dt_dis); if _dt_dis > 1.0: queue_free()
	var b := Basis(Vector3.UP, lac); if plafond: b = b * Basis(Vector3.BACK, PI)
	elif au_sol and D.get("m") in ["varg", "rampant"]: var n := mo.normale(global_position, 1.0); b = Basis(Quaternion(Vector3.UP, n)) * b
	if etat == VOLE_ or etat == SAISI: _tour += dt * (velocity.length() * 0.22 if _jet > 0.0 else 0.6); b = b * Basis(Vector3.RIGHT, _tour if _jet > 0.0 else sin(_tour) * 0.5)
	else: _tour = 0.0
	mod.basis = mod.basis.orthonormalized().slerp(b.orthonormalized(), 1.0 - exp(-dt0_ * 14.0)).scaled(Vector3.ONE * ech_)
const dt0_ := 0.016
var _tour := 0.0; var _dt_dis := 0.0
func _voit(c: Node3D) -> bool:
	var v := c.global_position - global_position; var l := v.length(); var po := 26.0 if alerte <= 0.0 else 60.0; if l > po: return false
	if l < 7.0: return true
	if v.normalized().dot(av()) < -0.1 and alerte <= 0.0: return false
	var q := PhysicsRayQueryParameters3D.create(centre(), c.global_position + Vector3.UP * 1.4, 2); return get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _penser(dt: float) -> void:
	var c := cible(); var v := c.global_position - global_position; var l := Vector2(v.x, v.z).length(); var ra: float = c.rayon if c is Ennemi else 0.5; _idle -= dt; if _idle < 0.0 and not mort and etat < ATTAQUE and l < 40.0: _idle = randf_range(5.0, 13.0); Son.jouer(D.get("idle", ""), centre(), -5.0)
	match etat:
		APPARAIT:
			_vers(Vector3.ZERO, 40, dt); if t > act.get("d", 1.4): etat = TRAQUE; t = 0.0
		DORT:
			if l < 9.0 or alerte > 0.0: _surgir()
		PATROUILLE:
			if (_attente - dt < 0.0) and alerte > 0.0 or (Engine.get_physics_frames() + get_index()) % 14 == 0 and _voit(c): _alerter(); return
			_attente -= dt; var w := but - global_position; w.y = 0.0
			if w.length() < 1.2:
				_vers(Vector3.ZERO, 8, dt); _jouer("idle", 0.3); if _attente < -randf_range(2.0, 6.0): but = maison + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9)); _attente = 0.0
			else: _marcher(w, D.vm, dt)
		TRAQUE:
			if l > 75.0 or (l > 42.0 and alerte < 0.0): etat = PATROUILLE; but = maison; return
			if allie_ and not c is Ennemi:
				if l > 5.0: _marcher(v, D.vc, dt)
				else: _vers(Vector3.ZERO, 14, dt); _jouer("idle", 0.3)
			elif l - ra < D.po * 0.95 and absf(v.y) < hauteur + 1.6:
				if att_t < 0.0 and (allie_ or Jeu.i.jeton(self)): _attaquer()
				else: etat = ENCERCLE; t = 0.0
			elif l < 13.0 and not allie_ and not grand and att_t > 0.4 and not Jeu.i.jeton_libre(): etat = ENCERCLE; t = 0.0
			elif D.m == "varg" and l < 11.0 and l > 5.5 and att_t < 0.0 and Jeu.i.jeton(self): _bondir(v)
			elif D.m == "rampant" and l < 9.0 and l > 4.5 and att_t < 0.0 and Jeu.i.jeton(self): _bondir(v)
			else:
				var p := v; if l > 9.0 and not grand: p = v.rotated(Vector3.UP, cote * 0.55 * clampf((l - 9.0) / 14.0, 0.0, 1.0))
				_marcher(p, D.vc, dt)
		ENCERCLE: # tourne autour, menace, cherche le dos
			var rd: float = D.po + 2.2 + 1.8 * absf(sin(get_index() * 1.7)); var tg := v.normalized().rotated(Vector3.UP, cote * PI * 0.5); var w := tg + v.normalized() * clampf((l - rd) * 0.6, -1.0, 1.0); _face(v, 6.0, dt); _vers(w.normalized() * D.vm * 1.35, 10, dt); _jouer("marche", 0.25, 1.1)
			if t > 1.0 and randf() < dt * 0.5: cote = -cote
			if l > rd + 7.0: etat = TRAQUE
			elif att_t < 0.0 and t > 0.35 and Jeu.i.jeton(self):
				etat = TRAQUE; att_t = -1.0; if l > D.po: _elan(v, l)
			elif vie < vie_max * 0.28 and not grand and fache < 0.95 and randf() < dt * 0.35: etat = RETRAITE; t = 0.0
		EMBUSCADE:
			_vers(Vector3.ZERO, 20, dt); _jouer("idle", 0.4); if l < 7.5 or alerte > 0.0 and l < 14.0: _surgir()
		RETRAITE: # se replie, reprend son souffle, revient par un autre côté
			_marcher(-v.rotated(Vector3.UP, cote * 0.5), D.vc * 0.9, dt); if t > 2.6 or l > 22.0: etat = TRAQUE; fache = 1.0; vie = minf(vie_max, vie + vie_max * 0.08); cote = -cote
		ATTAQUE: _agir(dt, c, v, l)
		ETOURDI:
			_vers(Vector3.ZERO, 12, dt); etd -= dt; if etd <= 0.0 and chaine_ <= 0.0: etat = TRAQUE; att_t = maxf(att_t, 0.35); t = 0.0
		VOLE_:
			if au_sol and t > 0.15: _retombe()
		PIERRE:
			_vers(Vector3.ZERO, 40, dt); pierre_ -= dt; if pierre_ <= 0.0: mod.fige = false; etat = TRAQUE
		SAISI, MORT: pass
		OBSERVE: _face(v, 3.0, dt); _vers(Vector3.ZERO, 10, dt)
func _alerter() -> void:
	if etat == PATROUILLE: etat = TRAQUE; t = 0.0; alerte = 16.0; att_t = randf_range(0.4, 1.4); Son.jouer(D.get("cri", ""), centre(), -2.0); for e in Jeu.i.ennemis: if e != self and e.global_position.distance_to(global_position) < 18.0: e.alerte = 16.0
func _surgir() -> void: # du sol, du plafond ou de l'ombre
	var pl := plafond; etat = APPARAIT; t = 0.0; alerte = 20.0; vu = 1.5; att_t = 0.8; Son.jouer(D.get("cri", ""), centre(), 2.0); if pl: plafond = false; etat = VOLE_; velocity = Vector3(0, -6, 0); return
	act = {"d": minf(mod.duree("apparait"), 2.4)}; _jouer("apparait", 0.05, 1.0, true); Fx.i.gerbe("poussiere", global_position, Vector3.UP, 1.2); Fx.i.gerbe("gravats", global_position, Vector3.UP, 0.8)
func _face(v: Vector3, k: float, dt: float) -> void: if Vector2(v.x, v.z).length() > 0.05: lac = lerp_angle(lac, atan2(v.x, v.z), 1.0 - exp(-dt * k))
func _vers(v: Vector3, k: float, dt: float) -> void: var w := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3(v.x, 0, v.z), k * dt); velocity.x = w.x; velocity.z = w.z
func _marcher(v: Vector3, vit: float, dt: float) -> void:
	v.y = 0.0; var d := v.normalized(); if _tev > 0.0: d = (d + _ev * 1.6).normalized()
	elif is_on_wall(): _ev = get_wall_normal().rotated(Vector3.UP, cote * 1.1); _ev.y = 0; _tev = 0.7
	for e in Jeu.i.ennemis: if e != self and not e.mort: var q: Vector3 = global_position - e.global_position; q.y = 0; var l := q.length(); var m: float = rayon + e.rayon + 0.5; if l < m and l > 0.01: d += q / l * (m - l) * 1.4
	if mo.dessous and mo.hp(global_position + d * 2.5) < -900.0: _vers(Vector3.ZERO, 40, dt); _jouer("idle"); return
	_face(d, 7.0 if not grand else 2.6, dt); _vers(d * vit, 24.0, dt); var h := Vector2(velocity.x, velocity.z).length(); if h < 0.4: _jouer("idle", 0.25)
	elif vit < D.vc * 0.6: _jouer("marche", 0.25); mod.vit = clampf(h / _allure("marche", D.vm * 1.05), 0.5, 1.9)
	else: _jouer("course", 0.2); mod.vit = clampf(h / _allure("course", D.vc), 0.6, 1.7)
func _elan(v: Vector3, l: float) -> void: velocity = v.normalized() * minf(l * 2.4, D.vc * 1.7)
func _attaquer() -> void:
	etat = ATTAQUE; t = 0.0; var a := "attaque1" if randf() < 0.55 else "attaque2"; act = {"a": a, "vus": {}, "f": false}; _jouer(a, 0.12, 1.0 + fache * 0.12 + (0.1 if Etat.s.diff > 1 else 0.0), true); act["ti"] = (float(mod.impacts(a)[0]) if mod.impacts(a).size() else mod.duree(a) * 0.45) / mod.vit; act["td"] = mod.duree(a) / mod.vit; if not grand: act.ti = maxf(act.ti, 0.38)
	if randf() < 0.6: Son.jouer(D.get("cri", ""), centre(), -3.0)
	if grand: Fx.i.sceau(global_position + av() * D.po * 0.65, 3.4, 2, Color(1.0, 0.25, 0.12), act.ti, 0.35, true, act.ti)
	if Jeu.i.thor.pv.prescience > 0.0: Fx.i.sceau(global_position + av() * D.po * 0.5, D.po * 0.8, 2, Etat.COUL_F[4], act.ti, 0.6, true, act.ti)
func _bondir(v: Vector3) -> void:
	etat = ATTAQUE; t = 0.0; var a := "bond" if mod.a("bond") else "attaque2"; act = {"a": a, "bond": v, "vus": {}, "f": false, "ti": 0.45, "td": 1.5}; _jouer(a, 0.1, 1.0, true); Son.jouer(D.get("cri", ""), centre())
func _agir(dt: float, c: Node3D, v: Vector3, l: float) -> void:
	if act.has("bond"):
		if t < 0.4: _face(v, 8.0, dt); _vers(Vector3.ZERO, 30, dt)
		elif not act.has("parti"): act["parti"] = true; var h := v.limit_length(12.0); velocity = Vector3(h.x, 0, h.z) * 1.75 + Vector3.UP * 5.2; au_sol = false
		elif not act.f and proche(c.global_position + Vector3.UP) < 1.0: act.f = true; _toucher(c, D.deg * 1.2, true)
		if t > 0.75 and au_sol: _vers(Vector3.ZERO, 26, dt); if t > act.td: _finir_attaque()
		return
	if t < act.ti * 0.8: _face(v, 5.0 if not grand else 2.4, dt); var ra: float = c.rayon if c is Ennemi else 0.5; _vers(v.normalized() * (D.vc * 0.85 if l - ra > D.po * 0.6 else 0.0), 20, dt)
	else: _vers(Vector3.ZERO, 20, dt)
	if mod.impacts(act.a).is_empty() and not act.f and t > act.ti: _impact(0)
	if t > act.td: _finir_attaque()
func _finir_attaque() -> void: etat = TRAQUE if randf() < 0.5 else ENCERCLE; t = 0.0; att_t = D.at * randf_range(0.7, 1.4) * [1.5, 1.0, 0.75, 0.55][int(Etat.s.diff)]; act = {}; Jeu.i.rendre_jeton(self)
func _toucher(c: Node3D, d: float, lourd: bool) -> void:
	if c is Ennemi: c.degats(d * (2.2 if allie_ else 0.6), global_position, {"type": "coup", "recul": 4.0, "etourdi": 0.4})
	elif not allie_:
		if voile_ > 0.6: # le sang le trahit
			vu = maxf(vu, 2.6); Jeu.i.hud.conseil("voile", "Certains morts ne se voient pas. La foudre les révèle : lance un pouvoir.")
		c.degats(d, global_position, {"lourd": lourd, "recul": 9.0 if not grand else 15.0})
func _impact(_k: int) -> void:
	if etat != ATTAQUE or mort or act.has("bond"): return
	act.f = true; var o: Vector3 = global_position + av() * D.po * 0.55 + Vector3.UP * 1.0; if grand: var g: Vector3 = sol_sous_() + av() * D.po * 0.65; Fx.i.onde(g, 6.0, Color(0.5, 0.55, 0.6), 0.5, 1.0, 0.5); Fx.i.gerbe("poussiere", g, Vector3.UP, 1.6); Fx.i.gravats(g, 6); Fx.i.secouer(0.5, g); Son.jouer("impact_sol", g); mo.cratere(g, 2.4, 0.5, Color.BLACK, 0.0); mo.decor.frapper(g, 3.0, 4.0, av())
	else: Son.jouer("marteau_souffle", o, -9.0, 1.3)
	for c in ([Jeu.i.thor] + Jeu.i.allies) if not allie_ else Jeu.i.ennemis:
		if c is Ennemi and c.mort: continue
		var ra: float = c.rayon if c is Ennemi else 0.5; var v: Vector3 = c.global_position - global_position; if absf(v.y) > hauteur * 0.6 + 1.6: continue
		v.y = 0.0; if v.length() - ra < D.po * 1.12 and (v.length() < 1.2 or v.normalized().dot(av()) > 0.35): _toucher(c, D.deg, grand or act.get("a") == "attaque2" and randf() < 0.4 or genre == "draugr_chef")
func _fini(a: String) -> void: if a == "touche" and etat == ETOURDI: _jouer("idle", 0.2)
func _pas(_k: int) -> void: if grand: Son.jouer("jotunn_pas", global_position); Fx.i.secouer(0.28, global_position); Fx.i.gerbe("poussiere", global_position, Vector3.UP, 1.0, {"n": 0})
func _retombe() -> void:
	var v := -_ev_y; t = 0.0
	if _jet > 0.0 or v > 13.0: var p := sol_sous_(); var f := clampf(v / 26.0, 0.5, 1.6); Fx.i.gerbe("poussiere", p, Vector3.UP, 1.2 * f); Fx.i.gravats(p, int(5 * f), f); Son.jouer("impact_sol", p, -3.0); Fx.i.secouer(0.3 * f, p); mo.cratere(p, 1.6 + f, 0.35 + 0.3 * f, Color.BLACK, 0.0); var d := _jet + maxf(0.0, v - 10.0) * 1.4; _jet = 0.0; etat = ETOURDI; etd = 1.3; Jeu.i.degats_zone(p, 3.0, d * 0.7, {"type": "coup", "recul": 6.0, "leve": 3.0, "etourdi": 0.7}, self); degats(d, p + Vector3.UP * 3.0, {"type": "chute", "etourdi": 1.4}); velocity = Vector3.ZERO; if mort: return
	etat = ETOURDI; etd = maxf(etd, 0.7); velocity *= 0.4; _jouer("touche", 0.1, 0.8, true)
var _ev_y := 0.0
func _bouger(dt: float) -> void:
	if etat == SAISI: return
	if plafond: var h := mo.haut(global_position); global_position.y = h - 0.15; global_position += Vector3(velocity.x, 0, velocity.z) * dt; if h - sol_() < 3.0: plafond = false
	if plafond: return
	_ev_y = velocity.y; if not au_sol: velocity.y -= 19.0 * dt * (1.0 if etat != MORT or not grand else 1.0)
	else: velocity.y = maxf(velocity.y, -1.0)
	if chaine_ > 0.0: velocity.x = 0.0; velocity.z = 0.0
	var v0 := velocity; var loin := global_position.distance_squared_to(Jeu.i.thor.global_position) > 3000.0
	if loin: global_position += velocity * dt
	else: move_and_slide()
	if etat == VOLE_ and _jet > 0.0 and get_slide_collision_count() > 0 and v0.length() > 14.0: var q := get_slide_collision(0); var k := mo.decor.objet(q.get_collider_rid()); mo.decor.frapper(q.get_position(), 1.6, 8.0, v0); if k >= 0: Fx.i.debris(q.get_position(), 1.4, -v0, false, ""); var d := _jet; _jet = 0.0; degats(d * 1.3, global_position - v0, {"type": "chute", "etourdi": 1.4, "leve": 2.0}); velocity = -v0 * 0.2
	if etat == VOLE_ and _jet > 0.0: for e in Jeu.i.ennemis: if e != self and not e.mort and e.proche(centre()) < rayon + 0.5: var d := _jet; _jet = 0.0; e.degats(d, global_position - v0, {"type": "coup", "recul": v0.normalized() * 11.0, "leve": 5.0, "etourdi": 1.2}); degats(d * 0.8, e.global_position, {"type": "chute", "etourdi": 1.0}); velocity *= 0.3; Son.jouer("os_brise", centre()); Fx.i.secouer(0.3, centre()); break
	var p := global_position; var y := mo.hp(p); var e := mo.eau - hauteur * 0.6; if y > -900.0 and y < e: y = e
	var fl := is_on_floor() and velocity.y < 0.5 and not loin
	if y > -900.0 and (p.y <= y + 0.02 or au_sol and velocity.y <= 0.5 and p.y < y + 0.7 and not fl):
		p.y = y; au_sol = true; if velocity.y < 0.0: velocity.y = 0.0
	else: au_sol = fl
	if mo.plaf and not mo.dessous: var h := mo.haut(p); if p.y + hauteur > h and h > y + hauteur: p.y = h - hauteur; velocity.y = minf(velocity.y, 0.0)
	global_position = p; if p.y < -150.0 and mo.dessous and not mort: effacer()

func _allure(a: String, d: float) -> float: # vitesse au sol du geste : les pieds ne glissent pas
	return maxf(0.3, float(mod.info.get("anims", {}).get(a, {}).get("vitesse", d / ech_)) * ech_)
