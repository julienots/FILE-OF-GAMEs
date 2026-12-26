class_name Jeu extends Node3D
## Chef d'orchestre : carte, histoire, rencontres, butin, reprise. Un seul à la fois.
static var i: Jeu
var monde: Monde; var thor: Thor; var cam: Cam; var fx: Fx; var hud: Hud; var film: Film; var regard: Regard
var ennemis: Array[Ennemi] = []; var allies: Array[Ennemi] = []; var tps := 1.0; var fige_ := false; var eau_elec := 0.0; var ciel_ouvert := false; var boss: Boss = null; var titre := false; var pret := false; var pause := false
var _jet := {}; var _ral := 0.0; var _ech := 1.0; var _proj: Array[Dictionary] = []; var _camps := {}; var _tc := 0.0; var _zone := ""; var _ts := 0.0; var marques := {}; var _rep := {}; var contexte := {}; var _tctx := 0.0; var _arene: Array[Node3D] = []; var vagues := {}; var _mus := ""; var _combat := 0.0; var _tm := 0.0; var pts := {}; var _tp := 0.0; var essai := ""; var journal: Array[String] = []; var _vag_n := 0; var _t := 0.0
signal charge(p: float)
const ETAPES := { # étape → [chapitre, texte du but, nombre, étape suivante]
	"reveil": [1, "Réveille-toi", 0, "marteau"], "marteau": [1, "Rappelle Mjöllnir", 0, "braises"], "braises": [1, "Prends les braises divines", 3, "boss_heimdall"], "boss_heimdall": [1, "Entre dans la salle du Veilleur", 0, "coeurs"],
	"coeurs": [2, "Arrête les cœurs de la forêt", 3, "boss_mere"], "boss_mere": [2, "Trouve la Mère des Pendus", 0, "cornes"], "cornes": [3, "Sonne les cornes des géants", 3, "boss_hrungnir"], "boss_hrungnir": [3, "La montagne s'est levée", 0, "tombe_odin"], "tombe_odin": [3, "Recueille-toi sur la tombe d'Odin", 0, "bateaux"],
	"bateaux": [4, "Allume les bateaux des morts", 3, "boss_serpent"], "boss_serpent": [4, "Appelle le serpent sur la grève", 0, "ygg"], "ygg": [5, "Descends au pied d'Yggdrasil", 0, "runes"], "runes": [5, "Lis les quatre runes", 4, "boss_nidhogg"], "boss_nidhogg": [5, "Fais taire celui qui ronge", 0, "echos"],
	"echos": [6, "Écoute les échos", 3, "boss_imitateur"], "boss_imitateur": [6, "Affronte ta voix", 0, "etincelle"], "etincelle": [7, "Approche l'étincelle", 0, "boss_regard"], "boss_regard": [7, "Fais-le regarder", 0, "fin"], "fin": [7, "Le monde est à toi", 0, ""], "libre": [0, "Mode libre", 0, ""]}
const CHAP := ["", "LES RUINES D'ASGARD", "LA FORÊT DES PENDUS", "LES MONTAGNES DES GÉANTS", "LE ROYAUME DES MORTS", "LES PROFONDEURS D'YGGDRASIL", "LE VIDE PRIMORDIAL", "LE SANCTUAIRE DE LA CRÉATION"]
const CARTE_CH := ["monde", "monde", "monde", "monde", "monde", "racines", "vide", "sanctuaire"]
const ZN := {"asgard": "Ruines d'Asgard", "foret": "Forêt des pendus", "montagnes": "Montagnes des géants", "helheim": "Royaume des morts", "lande": "Lande des vaincus", "yggdrasil": "Au pied d'Yggdrasil", "racines": "Profondeurs d'Yggdrasil", "vide": "Vide primordial", "sanctuaire": "Sanctuaire de la création"}
const AMB_S := {"asgard": "amb_pluie", "foret": "amb_foret", "montagnes": "amb_blizzard", "helheim": "amb_ocean", "lande": "amb_vent", "yggdrasil": "amb_vent", "racines": "amb_racines", "vide": "amb_vide", "sanctuaire": "amb_sanctuaire"}
const MUS := {"asgard": "mus_asgard", "foret": "mus_foret", "montagnes": "mus_montagnes", "helheim": "mus_helheim", "lande": "mus_asgard", "yggdrasil": "mus_racines", "racines": "mus_racines", "vide": "mus_vide", "sanctuaire": "mus_sanctuaire"}
const PEUPLE := {"asgard": ["draugr", "draugr", "draugr", "draugr_chef"], "foret": ["pendu_", "varg", "draugr", "pendu_", "varg"], "lande": ["varg", "draugr", "draugr", "draugr_chef", "varg"], "montagne": ["jotunn", "varg", "varg", "draugr_chef"], "mort": ["draugr", "spectre", "draugr_chef", "spectre", "draugr"], "racines": ["rampant", "rampant", "rampant", "draugr_chef"], "vide": ["ombre", "spectre", "ombre", "spectre"], "sanctuaire": ["ombre", "ombre", "ombre", "jotunn"]}
const ICO := {"braises": ["Prendre la braise", Color(1.0, 0.45, 0.12)], "coeurs": ["Arrêter le cœur", Color(1.0, 0.12, 0.10)], "cornes": ["Sonner la corne", Color(0.6, 0.85, 1.0)], "bateaux": ["Allumer le bateau", Color(0.3, 0.9, 1.0)], "runes": ["Lire la rune", Color(0.25, 1.0, 0.65)], "echos": ["Écouter l'écho", Color(0.8, 0.3, 1.0)], "etincelle": ["Toucher l'étincelle", Color(1.0, 0.9, 0.6)]}

func _ready() -> void:
	i = self; cam = Cam.new(); cam.regler(); add_child(cam); cam.make_current(); process_mode = Node.PROCESS_MODE_PAUSABLE
## Lecture en tâche de fond : l'écran de chargement reste vivant.
func prechauffer(carte: String) -> void:
	var L := ["res://tex/mat_col.webp", "res://tex/mat_nor.webp", "res://tex/bruit.png", "res://data/decor.res", "res://modeles/persos/thor.glb", "res://modeles/persos/mjolnir.glb"]; var P := ["thor"]; P.append_array({"monde": ["draugr", "varg", "spectre", "jotunn", "regard"], "racines": ["rampant", "draugr", "regard"], "vide": ["spectre", "regard"], "sanctuaire": ["spectre", "regard", "jotunn"]}[carte])
	for p in P: L.append("res://modeles/persos/%s.glb" % p); for s in ["col", "nor", "orm", "mas"]: L.append("res://modeles/persos/%s_%s.webp" % [p, s])
	for s in DirAccess.get_files_at("res://shaders"): if s.trim_suffix(".remap").ends_with(".gdshader"): L.append("res://shaders/" + s.trim_suffix(".remap"))
	var F := []; for f in L: if ResourceLoader.exists(f) and not f in F: F.append(f); ResourceLoader.load_threaded_request(f)
	_garde.clear(); for k in F.size():
		while ResourceLoader.load_threaded_get_status(F[k]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: await get_tree().process_frame
		_garde.append(ResourceLoader.load_threaded_get(F[k])); charge.emit(0.85 * (k + 1) / F.size())
var _garde := []
func charger(carte: String, titre_ := false) -> void:
	pret = false; titre = titre_; cam.film = titre_; cam.cible = null; await prechauffer(carte); vider(); await get_tree().process_frame
	monde = Monde.new(); add_child(monde); monde.charger(carte); charge.emit(0.92); await get_tree().process_frame
	fx = Fx.new(); add_child(fx); fx.preparer(monde); fx.dens = [0.5, 0.7, 1.0, 1.2, 1.5][int(Etat.r.qualite)]; thor = Thor.new(); add_child(thor); pts = monde.J.points; var d: Dictionary = pts.get("reveil", pts.get("entree", {"p": [0, 0, 0], "yaw": 180})); var p := _p(d); if carte == Etat.s.carte and Etat.s.pos.size() == 3 and not titre: p = Vector3(Etat.s.pos[0], Etat.s.pos[1], Etat.s.pos[2])
	thor.global_position = Vector3(p.x, maxf(p.y, monde.hp(p)), p.z); thor.preparer(monde, cam); thor.lac = deg_to_rad(d.get("yaw", 180)); thor.vaincu.connect(_vaincu); cam.th = thor; cam.lac = thor.lac; cam.tan_ = -0.12; cam.placer(); film = Film.new(); add_child(film); film.preparer(self); regard = Regard.new(); add_child(regard); regard.preparer(self); monde.tonnerre.connect(Son.tonnerre)
	charge.emit(0.97); await get_tree().process_frame; _marquer(); monde.ambiance(monde.zone(p), true); monde.suivre(cam, 0.016); _zone = ""; pret = true; Etat.s.carte = carte if not titre else Etat.s.carte; charge.emit(1.0)
	if not titre: Etat.sauver()
func vider() -> void:
	Son.tout_arreter(); Engine.time_scale = 1.0; tps = 1.0; fige_ = false; ennemis.clear(); allies.clear(); _proj.clear(); _camps.clear(); _jet.clear(); boss = null; marques.clear(); vagues.clear(); _arene.clear(); contexte = {}
	for n in get_children(): if n != cam: remove_child(n); n.queue_free()
	Fx.i = null; Monde.i = null; monde = null; thor = null
static func _p(d: Dictionary) -> Vector3: return Vector3(d.p[0], d.p[1], d.p[2])

# --- temps, écran ---
func ralenti(e: float, d: float) -> void:
	if not Etat.r.ralenti: d = minf(d, 0.15)
	_ech = minf(_ech, e) if _ral > 0.0 else e; _ral = maxf(_ral, d)
func arret(d: float) -> void: ralenti(0.06, d)
func flash(c: Color, d: float) -> void: if hud: hud.flash(c, d)
func voile(n: String, f: float, d: float) -> void: if hud: hud.voile(n, f, d)
func fige_monde(b: bool) -> void: fige_ = b
func film_actif() -> bool: return film != null and film.actif
func film_impact(n: int) -> void: film.impact(n)
func passer(_k: String) -> void: if film: film.passer()
func sans_vol() -> bool: return Etat.s.etape in ["reveil", "marteau"]
func point(p: Vector3, d: float) -> Node3D: var n := Node3D.new(); add_child(n); n.global_position = p; get_tree().create_timer(d).timeout.connect(n.queue_free); return n
func panneau(p: Vector3, r: float, genre: float, c: Color) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = fx._mq; var s := ShaderMaterial.new(); s.shader = load("res://shaders/trou.gdshader"); s.set_shader_parameter("genre", genre); s.set_shader_parameter("couleur", Fx.v3(c)); s.set_shader_parameter("bruit", monde.bruit); n.material_override = s; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.extra_cull_margin = 20.0; add_child(n); n.global_position = p; n.scale = Vector3.ONE * r; s.set_shader_parameter("force", 1.0); _pann.append(n); return n
var _pann: Array[MeshInstance3D] = []

# --- ennemis ---
func creer(g: String, p: Vector3, camp := "", surgit := false) -> Ennemi:
	if ennemis.size() >= 16: return null
	var y := monde.hp(p); if y < -900.0: return null
	var e := Ennemi.new(); add_child(e); e.naitre(g, Vector3(p.x, maxf(y, monde.eau - 0.6), p.z), monde); e.camp = camp; ennemis.append(e); e.tombe.connect(_tombe); if surgit: e._surgir()
	return e
func allie(p: Vector3, d: float) -> void:
	var e := Ennemi.new(); add_child(e); e.allie_ = true; e.naitre("spectre", p, monde); e.duree_vie = d; e.vie = 300.0; e.vie_max = 300.0; e.D = e.D.duplicate(); e.D.deg = 16.0 * thor.sort(); e.D.at = 0.8; e.collision_layer = 0; e.etat = Ennemi.TRAQUE; e.mod.param("rune", Vector3(1.0, 0.72, 0.28)); e.mod.param("yeux", Vector3(1.0, 0.8, 0.4)); allies.append(e); e.tombe.connect(func(x): allies.erase(x))
func proches(p: Vector3, r: float) -> Array:
	var L := []; for e in ennemis: if not e.mort and e.proche(p) < r: L.append(e)
	L.sort_custom(func(a, b): return a.global_position.distance_squared_to(p) < b.global_position.distance_squared_to(p)); return L
func degats_zone(p: Vector3, r: float, d: float, o := {}, sauf: Ennemi = null) -> int:
	var n := 0
	for e in ennemis.duplicate():
		if e.mort or e == sauf: continue
		var l: float = e.proche(p + Vector3.UP * 0.5); if l > r: continue
		var q := o.duplicate(); var v: Vector3 = e.global_position - p; v.y = 0; q["recul"] = v.normalized() * float(o.get("recul", 0.0)); q["p"] = e.point(p + Vector3.UP); e.degats(d * (1.0 - 0.45 * l / maxf(r, 0.1)), p, q); n += 1
	if n > 0: thor.touche_ok(minf(n * 1.5, 6.0))
	return n
func jeton(e: Ennemi) -> bool: # peu frappent à la fois ; les autres tournent
	if _jet.has(e): _jet[e] = 3.5; return true
	if _jet.size() >= [1, 2, 3, 4][int(Etat.s.diff)]: return false
	_jet[e] = 3.5; return true
func jeton_libre() -> bool: return _jet.size() < [1, 2, 3, 4][int(Etat.s.diff)]
func rendre_jeton(e: Ennemi) -> void: _jet.erase(e)
func coup_porte(_e: Ennemi, _d: float) -> void: _combat = 7.0
func blesse(d: float) -> void: _combat = 8.0; if hud: hud.blesse(d)
func _tombe(e: Ennemi) -> void:
	ennemis.erase(e); _jet.erase(e); Etat.s.tues += 1; var niv := Etat.gagner(int(e.D.xp)); thor.foudre = minf(Etat.foudre_max(), thor.foudre + 6.0 + Etat.bonus("vol")); thor.ulti = minf(100.0, thor.ulti + 3.0); fx.gerbe("ames", e.centre(), Vector3.UP, 1.0, {"col": thor.couleur()})
	if niv: Son.jouer("ui_niveau"); hud.toast("Niveau %d. Un point de compétence." % Etat.s.niv); thor.soigner(30.0)
	if e == boss: _boss_mort(); return
	if ennemis.filter(func(x): return x.camp == e.camp).is_empty() and e.camp != "": _camp_vide(e.camp)
	if randf() < 0.25 and ennemis.size() == 0: ralenti(0.3, 0.6)
func _camp_vide(c: String) -> void:
	if c.begins_with("camp") and not Etat.s.camps.has(monde.nom + c):
		_camps.erase(c); if Etat.s.libre: return
		Etat.s.camps.append(monde.nom + c); Etat.s.uru += 1; hud.toast("Lieu apaisé. Éclat d'uru : %d" % Etat.s.uru); Son.jouer("ui_quete"); _quete_camps()
	elif vagues.has(c): var f: Callable = vagues[c]; vagues.erase(c); f.call()
func _quete_camps() -> void:
	var n: int = Etat.s.camps.size(); if n == 10: donner_arte("dent")
	elif n == 22: donner_arte("caillou")
	elif n == 36: donner_arte("braise")
func vague(id: String, L: Array, p: Vector3, r: float, apres: Callable) -> void:
	var n := 0
	for k in L.size():
		var a := randf() * TAU; var q := p + Vector3(cos(a), 0, sin(a)) * randf_range(r * 0.5, r); for x in 6: if monde.hp(q) < -900.0 or absf(monde.hp(q) - p.y) > 9.0: a = randf() * TAU; q = p + Vector3(cos(a), 0, sin(a)) * randf_range(3.0, r)
		if creer(L[k], q, id, true): n += 1
	if n == 0: apres.call()
	else: vagues[id] = apres
func _camps_maj() -> void:
	var p := thor.global_position
	for id in pts:
		var c: Dictionary = pts[id]; if c.genre != "camp" or (Etat.s.camps.has(monde.nom + id) and not Etat.s.libre): continue
		var d := p.distance_to(_p(c)); if not _camps.has(id) and d < 72.0 and boss == null and ennemis.size() < 11:
			_camps[id] = 1; var T: Array = PEUPLE.get(c.zone, PEUPLE.asgard)
			for k in int(c.n):
				var a: float = k * TAU / c.n + randf(); var g: String = T[(k + hash(id)) % T.size()]; if g == "jotunn" and k > 0: g = "varg"
				var e := creer(g, _p(c) + Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 8.0), id); if e == null: continue
				if g == "rampant" and k % 2 == 0: e.plafond = true; e.global_position.y = monde.haut(e.global_position) - 0.2; e.etat = Ennemi.EMBUSCADE
				elif g in ["pendu_", "ombre"] and k % 2 == 1: e.etat = Ennemi.EMBUSCADE
				elif g == "draugr" and k % 3 == 2: e.etat = Ennemi.EMBUSCADE; e._jouer("idle")
		elif _camps.has(id) and d > 125.0:
			_camps.erase(id); for e in ennemis.duplicate(): if e.camp == id: ennemis.erase(e); e.queue_free()
func reveler(r: float, t: float) -> void:
	for e in proches(thor.global_position, r): e.vu = maxf(e.vu, t)
	for id in pts: if pts[id].genre in ["coffre", "corbeau", "tombe", "forge"] and _p(pts[id]).distance_to(thor.global_position) < r * 2.0 and not _pris(id): fx.eclair(_p(pts[id]) + Vector3.UP * 40.0, _p(pts[id]), Etat.COUL_F[4], 0.5, 1.6, 0, 0.02)

# --- projectiles ---
func projectile(p: Vector3, v: Vector3, r: float, d: float, o := {}) -> void:
	var n := Node3D.new(); add_child(n); n.global_position = p; var q := {"n": n, "v": v, "r": r, "d": d, "o": o, "t": 0.0, "vie": o.get("vie", 5.0), "g": o.get("g", 0.0)}; var c: Color = o.get("col", Color(0.8, 0.8, 0.9))
	if o.get("roc", false): var m := MeshInstance3D.new(); m.mesh = monde.decor.mail["rocher_a"][1]; m.material_override = monde.decor.matiere("rocher_a"); m.scale = Vector3.ONE * r * 0.55; n.add_child(m); q["m"] = m; fx.gerbe("poussiere", p, Vector3.UP, 1.4, {"boucle": true, "tenue": 3.0, "suit": n, "vit": 1.0})
	elif o.has("mj"):
		var m: Node3D = Perso.scene("mjolnir").instantiate(); for x in m.find_children("*", "MeshInstance3D", true, false): x.material_override = o.mj.mod.mats[0]
		n.add_child(m); q["m"] = m; fx.gerbe("foudre", p, Vector3.UP, 0.9, {"boucle": true, "tenue": 4.0, "suit": n, "col": c, "vit": 3.0})
	else: fx.gerbe("foudre" if o.get("t", "") == "foudre" else ("vide" if o.get("t", "") == "vide" else "etincelles"), p, -v, r * 1.4, {"boucle": true, "tenue": q.vie, "suit": n, "col": c, "vit": 3.0, "duree": 0.5, "grav": 0.0, "n": 0}); if fmod(_t, 0.2) < 0.1: fx.lumiere(p, c, 3.0, 8.0, 0.4)
	_proj.append(q)
func _projectiles(dt0: float) -> void:
	var dt := dt0 * tps; if fige_: return
	for k in range(_proj.size() - 1, -1, -1):
		var q := _proj[k]; q.t += dt; var a: Vector3 = q.n.global_position; q.v.y -= q.g * dt; if q.o.has("mj") and q.t > 1.0 and is_instance_valid(q.o.mj): q.v = (q.o.mj.centre() - a).normalized() * 50.0; if a.distance_to(q.o.mj.centre()) < 1.6: q.o.mj.mjn.visible = true; q.t = 99.0
		var b: Vector3 = a + q.v * dt; q.n.global_position = b; if q.has("m"): q.m.rotate_object_local(Vector3.RIGHT, dt * 9.0)
		var fin: bool = q.t > q.vie; var c := thor.centre(); if not fin and Geometry3D.get_closest_point_to_segment(c, a, b).distance_to(c) < q.r + 0.55 and not q.get("tou", false):
			q["tou"] = true; if thor.etat == Thor.PARADE and thor._te < 0.24 and not q.o.has("mj"): q.v = -q.v * 1.4; q["renv"] = true; thor.degats(1.0, a); continue
			thor.degats(q.d, a, {"lourd": q.o.get("lourd", q.d > 20.0), "recul": 9.0}); fin = not q.o.has("mj")
		if q.get("renv", false): for e in ennemis: if e.proche(b) < q.r: e.degats(q.d * 2.0, a, {"type": "foudre", "etourdi": 1.0}); fin = true; break
		if monde.plein(b) and not q.o.has("mj"): fin = true; var p := thor.sol_sous(b); fx.onde(p, q.r * 2.5 + q.o.get("zone", 0.0), q.o.get("col", Color(0.6, 0.6, 0.65)), 0.5, 1.0); fx.gerbe("poussiere", p, Vector3.UP, 0.8 + q.r); if q.o.get("roc", false): fx.debris(b, q.r, Vector3.UP, false, "rocher"); monde.cratere(p, q.r * 1.4, 0.9, Color.BLACK, 0.0)
		if fin:
			if q.o.has("zone") and q.t < 90.0 and thor.global_position.distance_to(b) < q.o.zone: thor.degats(q.d, b, {"lourd": true, "recul": 9.0})
			q.n.queue_free(); _proj.remove_at(k)

# --- boucle ---
func _process(dt0: float) -> void:
	var dr := dt0 / maxf(Engine.time_scale, 0.03); if _ral > 0.0: _ral -= dr; Engine.time_scale = _ech; if _ral <= 0.0: Engine.time_scale = 1.0; _ech = 1.0
	if not pret: return
	_t += dt0; _pann = _pann.filter(func(n): return is_instance_valid(n)); for n in _pann: n.material_override.set_shader_parameter("t", _t)
	if not film.actif: cam.suivre(dr if Engine.time_scale > 0.2 else dt0 * 2.0)
	else: cam._t += dt0; cam._secouer()
	monde.suivre(cam, dt0); monde.tempete = maxf(0.0, monde.tempete - dt0 * 0.35); eau_elec = maxf(0.0, eau_elec - dt0 * 1.2)
	if monde.mm_eau: monde.mm_eau.set_shader_parameter("elec", Vector4(elec.x, elec.y, elec.z, eau_elec))
	_projectiles(dt0); for e in _jet.keys(): _jet[e] -= dt0; if not is_instance_valid(e) or e.mort or _jet[e] < 0.0 or e.etat in [Ennemi.ETOURDI, Ennemi.VOLE_, Ennemi.SAISI, Ennemi.PIERRE, Ennemi.RETRAITE]: _jet.erase(e)
	if titre: return
	Etat.s.temps += dr; _tc -= dt0; if _tc < 0.0: _tc = 0.6; if not film.actif: _camps_maj()
	_tctx -= dt0; if _tctx < 0.0: _tctx = 0.12; contexte = _contexte()
	_combat -= dt0; _tm -= dt0; if _tm < 0.0: _tm = 0.5; _musique()
	var z := monde.zone(thor.global_position); if z != _zone: _changer_zone(z)
	_ts += dr; if _ts > 45.0 and _combat < 0.0 and thor.au_sol and not film.actif: _ts = 0.0; sauver_ici()
	if monde.nom == "monde" and not film.actif: _seuils()
	if Etat.s.etape == "marteau" and not film.actif and thor.mj.en_main(): film.eveil()
var elec := Vector4()
func _musique() -> void:
	if film.actif or titre: return
	var c := ennemis.any(func(e): return e.etat in [Ennemi.TRAQUE, Ennemi.ENCERCLE, Ennemi.ATTAQUE] and e.global_position.distance_to(thor.global_position) < 45.0)
	if c: _combat = maxf(_combat, 4.0)
	var m: String = MUS.get(_zone, ""); if boss: m = "mus_final" if boss.genre == "regard" else ("mus_boss_1" if boss.genre in ["heimdall", "mere", "imitateur"] else "mus_boss_2")
	elif _combat > 0.0: m = "mus_combat"
	Son.musique(m)
func _changer_zone(z: String) -> void: _zone = z; ciel_ouvert = false; monde.ambiance(z); Son.ambiance(AMB_S.get(z, "amb_vent")); if not film.actif and ZN.has(z): hud.lieu(ZN[z])

# --- sauvegarde, défaite ---
func sauver_ici() -> void:
	if boss or titre: return
	var p := thor.global_position; Etat.s.pos = [p.x, p.y, p.z]; Etat.s.vie = thor.vie; Etat.s.carte = monde.nom; if Etat.sauver(): hud.sauve()
func _vaincu() -> void:
	_tombe_et = ""
	if boss: _echecs[boss.genre] = int(_echecs.get(boss.genre, 0)) + 1
	Etat.s.morts += 1; Son.musique("mus_mort"); ralenti(0.25, 1.6); hud.defaite(); await get_tree().create_timer(3.4, true, false, true).timeout; if not is_inside_tree() or thor == null: return
	reprendre()
var _echecs := {}
func pitie() -> float: # vaincu plusieurs fois par le même : ses coups pèsent un peu moins (jamais en difficulté haute)
	return 1.0 if boss == null or int(Etat.s.diff) > 1 else 1.0 - 0.09 * clampf(float(_echecs.get(boss.genre, 0)) - 1.0, 0.0, 4.0)
var _seuil := Vector3.INF # d'où il est entré dans l'arène
func _reprise() -> Vector3: # vaincu par un grand : devant son arène ; sinon l'autel le plus proche
	if boss and _seuil != Vector3.INF: return _seuil
	var m := thor.global_position; var r := _p(pts.get("reveil", pts.get("entree"))); var bd := 1e9
	if pts.has(Etat.s.autel): r = _p(pts[Etat.s.autel]) + Vector3(1.8, 0, 1.8)
	for id in pts:
		if pts[id].genre != "autel": continue
		var q := _p(pts[id]); var d := q.distance_to(m); if d < bd: bd = d; r = q + Vector3(1.8, 0, 1.8)
	return r
func reprendre() -> void:
	var ou := _reprise(); var vers := boss.arene if boss else Vector3.INF
	for e in ennemis: e.queue_free()
	ennemis.clear(); _camps.clear(); _jet.clear(); vagues.clear(); for q in _proj: q.n.queue_free()
	_proj.clear(); boss = null; hud.boss(null); arene(false); tps = 1.0; fige_ = false; Son.silence(0.0); _tp = 2.0; thor.relever(ou, atan2(vers.x - ou.x, vers.z - ou.z) if vers != Vector3.INF else PI); thor.global_position.y = monde.hp(thor.global_position); cam.placer(); _combat = 0.0; hud.noir(0.0, 0.8); Etat.sauver(); _marquer()

# --- lieux, quêtes ---
func _pris(id: String) -> bool: return Etat.fait(monde.nom + id)
func but_texte() -> String:
	var E: Array = ETAPES.get(Etat.s.etape, ["", "", 0]); var t: String = E[1]; if int(E[2]) > 0: t += "  %d/%d" % [compte(Etat.s.etape), E[2]]
	return t
func compte(e: String) -> int:
	var n := 0; for id in Etat.s.faits: if id.begins_with("obj_" + e): n += 1
	return n
func _marquer() -> void: # objets de quête et repères
	for k in marques: if is_instance_valid(marques[k].get("n")): marques[k].n.queue_free()
	marques.clear(); if titre: return
	var et: String = Etat.s.etape
	for id in pts:
		var c: Dictionary = pts[id]; var p := _p(c); match c.genre:
			"objectif": if c.etape == et and not Etat.fait("obj_%s_%s" % [et, id]): _repere(id, p, ICO[et][1], "obj")
			"boss": if ("boss_" + c.boss == et) or Etat.s.libre: _repere(id, p, Color(1.0, 0.2, 0.2), "boss")
			"tombe_odin": if et == "tombe_odin": _repere(id, p, Color(1.0, 0.75, 0.3), "obj")
			"passage": if et == "ygg" and c.vers == "racines" or (c.vers == "racines" and (Etat.s.fini or Etat.s.libre)): _repere(id, p, Color(0.4, 1.0, 0.7), "obj")
			"autel": _repere(id, p, Color(0.45, 0.7, 1.0), "autel")
			"coffre", "tombe", "corbeau", "forge": if c.genre == "forge" or not _pris(id): _repere(id, p, Color(0.9, 0.8, 0.5), c.genre)
	if hud: hud.objectif(but_texte())
func _repere(id: String, p: Vector3, c: Color, g: String) -> void:
	var m := {"p": p, "c": c, "g": g, "n": null}; if g == "obj": var n := Node3D.new(); add_child(n); n.global_position = p; m.n = n; fx.gerbe("braises", p, Vector3.UP, 2.4, {"boucle": true, "tenue": 1e6, "suit": n, "dec": Vector3.UP * 1.2, "col": c, "n": 1, "rayon": 0.6}); fx.gerbe("feu", p, Vector3.UP, 1.1, {"boucle": true, "tenue": 1e6, "suit": n, "dec": Vector3.UP * 1.1, "col": c}); var l := OmniLight3D.new(); l.light_color = c; l.light_energy = 3.0; l.omni_range = 13.0; l.position.y = 1.8; n.add_child(l)
	marques[id] = m
func portee(g: String) -> float: # un bateau se touche depuis sa coque, une braise de près
	if g == "obj": return {"bateaux": 10.5, "coeurs": 7.0, "cornes": 7.0, "runes": 7.0, "ygg": 8.0, "tombe_odin": 8.0, "etincelle": 8.0}.get(Etat.s.etape, 5.0)
	return 12.0 if g == "boss" else 5.0
func _contexte() -> Dictionary: # le bouton dit toujours ce qu'il fera
	if film.actif or thor.etat in [Thor.MORT, Thor.CINE, Thor.SAISIE]: return {}
	var p := thor.global_position; var b := {}; var bd := 1e9
	for e in ennemis:
		if e.mort or e.cache(): continue
		var l: float = e.proche(thor.centre()); if l < (2.4 if not e.chef else 5.0) and l < bd:
			if (e.etat == Ennemi.ETOURDI and e.etd > 0.4 or e.vie < e.vie_max * 0.22) and (not e.chef or e.etat == Ennemi.ETOURDI): b = {"t": "Exécuter", "k": "exec", "e": e}; bd = l - 2.0
			elif not e.grand and not e.chef and l < 1.8: b = {"t": "Saisir", "k": "saisir", "e": e}; bd = l
	if not b.is_empty(): return b
	for id in marques:
		var m: Dictionary = marques[id]; var d: float = p.distance_to(m.p); if d < bd and d < portee(m.g) and boss == null:
			var t := ""; match m.g:
				"obj": t = ICO[Etat.s.etape][0] if ICO.has(Etat.s.etape) else ("Se recueillir" if Etat.s.etape == "tombe_odin" else "Descendre")
				"boss": t = "Défier" if Etat.s.libre else ""
				"autel": t = "Prier" if Etat.s.autel != id or not Etat.s.autels.has(monde.nom + ":" + id) else "Voyager"
				"coffre": t = "Ouvrir"
				"corbeau": t = "Libérer le corbeau"
				"tombe": t = "Honorer la tombe"
				"forge": t = "Forger"
			if t != "": b = {"t": t, "k": m.g, "id": id}; bd = d
	return b
func interagir() -> void:
	var c := _contexte(); if c.is_empty(): return
	match c.k:
		"exec": thor.executer(c.e)
		"saisir": thor.saisir(c.e)
		"obj": _objectif(c.id)
		"boss": lancer_boss(c.id)
		"autel": _autel(c.id)
		"coffre": _coffre(c.id)
		"corbeau": _corbeau(c.id)
		"tombe": _tombe_h(c.id)
		"forge": hud.ouvrir("forge")
func _autel(id: String) -> void:
	var cle := monde.nom + ":" + id; if Etat.s.autel == id and Etat.s.autels.has(cle): hud.ouvrir("voyage"); return
	Etat.s.autel = id; if not Etat.s.autels.has(cle): Etat.s.autels.append(cle)
	thor.vie = Etat.vie_max(); thor.foudre = Etat.foudre_max(); fx.sceau(_p(pts[id]), 4.0, 1, Color(0.5, 0.75, 1.0), 2.5); fx.gerbe("ames", _p(pts[id]), Vector3.UP, 1.6); Son.jouer("ui_sauve"); hud.toast("Autel lié. Tu reviendras ici."); sauver_ici()
func donner_arte(a: String) -> void:
	if Etat.s.arte.has(a): return
	Etat.s.arte.append(a); if Etat.s.equip.size() < 3: Etat.s.equip.append(a)
	Etat.recalc(); hud.message(Etat.ARTE[a][0], Etat.ARTE[a][1]); Son.jouer("ui_secret")
func donner_armure(a: String) -> void:
	if Etat.s.armures.has(a): return
	Etat.s.armures.append(a); Etat.s.armure = a; Etat.recalc(); hud.message(Etat.ARMURES[a][0], Etat.ARMURES[a][1])
const BUTIN := {"coffre0": "plume", "coffre3": "anneau", "coffre8": "larme", "coffre11": "corde", "coffre16": "clou", "coffre19": "uru", "coffre50": "sable", "coffre52": "uru", "coffre60": "corne", "coffre62": "uru", "coffre70": "uru"}
func _coffre(id: String) -> void:
	Etat.noter(monde.nom + id); marques.erase(id); fx.gerbe("etincelles", _p(pts[id]) + Vector3.UP, Vector3.UP, 1.2); Son.jouer("bois_casse", _p(pts[id])); var b: String = BUTIN.get(id, "uru"); if b == "uru": Etat.s.uru += 5; hud.message("Éclats d'uru", "Cinq morceaux du métal dont fut fait Mjöllnir."); Son.jouer("ui_secret")
	else: donner_arte(b)
	Etat.sauver()
func _corbeau(id: String) -> void:
	Etat.noter(monde.nom + id); marques.erase(id); fx.gerbe("vide", _p(pts[id]) + Vector3.UP * 3.0, Vector3.UP, 1.4, {"vit": 12.0}); Son.jouer("ui_secret"); var n := 0; for k in Etat.s.faits: if "corbeau" in k: n += 1
	hud.toast("Corbeaux d'Odin : %d / 12" % n); Etat.gagner(40); if n == 4: Etat.s.points += 2; hud.message("Mémoire", "Les corbeaux t'ont rendu ce qu'ils savaient. Deux points de compétence.")
	if n == 8: Etat.s.uru += 8
	if n >= 12: donner_armure("origine")
	Etat.sauver()
func _tombe_h(id: String) -> void: # les Einherjar mettent à l'épreuve
	var p := _p(pts[id]); marques.erase(id); Son.jouer("einherjar", p); vague("tb_" + id, ["spectre", "spectre", "draugr_chef"] if monde.nom != "vide" else ["ombre", "ombre", "ombre"], p, 9.0, func(): Etat.noter(monde.nom + id); Etat.s.uru += 3; Etat.gagner(80); Son.jouer("ui_quete"); hud.message("Tombe honorée", "Trois éclats d'uru. Un nom de moins à porter."); Etat.sauver())
func suite(e: String) -> void:
	Etat.s.etape = e; var c: int = ETAPES[e][0]; if c > 0 and c != Etat.s.chap: Etat.s.chap = c
	Etat.sauver(); _marquer(); Son.jouer("ui_quete")
func _objectif(id: String) -> void:
	var et: String = Etat.s.etape; var p := _p(pts[id])
	if et == "tombe_odin": film.tombe_odin(); return
	if pts[id].genre == "passage": voyager(pts[id].vers); return
	if et == "etincelle": film.etincelle(id); return
	Etat.noter("obj_%s_%s" % [et, id]); var c: Color = ICO[et][1]; var n := compte(et); thor._tourner(p - thor.global_position); fx.onde(p, 10.0, c, 0.8, 3.0); fx.gerbe("ames", p + Vector3.UP, Vector3.UP, 2.0, {"col": c, "n": 2}); fx.lumiere(p + Vector3.UP, c, 10.0, 22.0, 0.8); fx.secouer(0.35); Etat.vib(120, 0.8); Etat.gagner(35); thor.soigner(40.0); _marquer()
	var V := []; match et:
		"braises": V = [["draugr", "draugr", "draugr"], ["draugr", "draugr", "draugr", "draugr_chef"], ["draugr", "draugr_chef", "draugr", "draugr"]][mini(n - 1, 2)]; Son.jouer("absorbe", p); if n == 1: replique("v07", 0.0)
		"coeurs": V = ["pendu_", "pendu_", "varg"] if n < 3 else ["pendu_", "pendu_", "pendu_", "varg", "varg"]; Son.jouer("chair", p, 6.0, 0.6); if n == 1: replique("t03", 0.0)
		"cornes": V = ["jotunn", "varg", "varg"] if n < 3 else ["jotunn", "jotunn"]; Son.jouer("heimdall_cor", p, 6.0, 0.8); if n == 2: film.montagne()
		"bateaux": V = ["draugr", "spectre", "spectre", "draugr_chef"]; Son.jouer("eclair", p); fx.gerbe("feu", p, Vector3.UP, 5.0, {"boucle": true, "tenue": 60.0, "col": c, "n": 1, "rayon": 3.0}); if n < 3: replique(["e01", "e02"][n - 1], 0.0)
		"runes": V = ["rampant", "rampant", "rampant"]; Son.jouer("matiere", p); if n == 2: replique("r02", 0.0)
		"echos": V = ["ombre", "ombre"] if n < 3 else ["ombre", "ombre", "ombre"]; Son.jouer("regard_present", p, 5.0); if n == 1: replique("r05", 0.0)
	if et == "runes" and n >= int(ETAPES[et][2]): film.revelation(); return
	vague("qt_" + id, V, p, 11.0, _apres_objectif.bind(et))
func _apres_objectif(et: String) -> void:
	if compte(et) < int(ETAPES[et][2]) or Etat.s.etape != et: return
	suite(ETAPES[et][3])
	if et == "braises": replique("v08", 0.0)
	elif et == "bateaux": replique("v17", 0.0)
func replique(id: String, cd := 30.0) -> void:
	if _rep.get(id, -1e9) + cd > _t and _rep.has(id): return
	_rep[id] = _t; _file.append(id); if _file.size() == 1: _parler()
var _file: Array[String] = []
func _parler() -> void:
	while _file.size() and is_inside_tree(): var id := _file[0]; var d := Son.voix(id); hud.sous_titre(id, d); await get_tree().create_timer(d + 0.35).timeout; if _file.size(): _file.pop_front()

# --- boss ---
var _tombe_et := "" # étape du boss qui vient de tomber : il ne se relève pas pendant l'attente de sa scène
func _seuils() -> void:
	_tp -= 0.016; if _tp > 0.0: return
	_tp = 0.4; _entrer_boss()
func _entrer_boss() -> void:
	if boss or film.actif or Etat.s.libre or thor.etat == Thor.MORT or _tombe_et == Etat.s.etape: return
	for id in pts: var c: Dictionary = pts[id]; if c.genre == "boss" and "boss_" + c.boss == Etat.s.etape and thor.global_position.distance_to(_p(c)) < float(c.r) * 0.72: lancer_boss(id); return
func _physics_process(_dt: float) -> void: if pret and not titre and monde.nom != "monde": _seuils()
func lancer_boss(id: String) -> void:
	var c: Dictionary = pts[id]; for e in ennemis: e.queue_free()
	var dq := thor.global_position - _p(c); dq.y = 0.0; dq = dq.normalized() if dq.length() > 1.0 else Vector3.BACK; _seuil = _p(c) + dq * float(c.r) * 0.70
	if monde.hp(_seuil) < -900.0 or not monde.dans(_seuil) or monde.eau > monde.hp(_seuil): _seuil = thor.global_position
	ennemis.clear(); _camps.clear(); _jet.clear(); var p := _p(c); if c.boss == "serpent": p = p + Vector3(0, 0, -62.0)
	elif c.boss == "mere": pass
	elif c.boss != "hrungnir": p += Vector3(0, 0, -float(c.r) * 0.35)
	else: p += Vector3(0, 0, -30.0)
	p.y = monde.eau - Boss.FOND if c.boss == "serpent" else monde.hp(p); boss = Boss.new(); add_child(boss); boss.naitre_boss(c.boss, p, monde, float(c.r)); boss.arene = _p(c); if c.boss == "serpent": boss.ar = 200.0; boss.global_position.y = monde.eau - Boss.FOND
	ennemis.append(boss); boss.tombe.connect(_tombe); boss.set_meta("id", id); arene(true, _p(c), float(c.r)); film.boss_entre(boss)
func arene(oui: bool, p := Vector3.ZERO, r := 0.0) -> void:
	for n in _arene: n.queue_free()
	_arene.clear(); if not oui: return
	var n := Node3D.new(); add_child(n); n.global_position = p; _arene.append(n); n.set_meta("r", r)
func borner(p: Vector3) -> Vector3: # pendant un boss, l'arène retient le héros
	if _arene.is_empty(): return p
	var c := _arene[0].global_position; var r: float = _arene[0].get_meta("r") + 4.0; var d := Vector2(p.x - c.x, p.z - c.z); if d.length() > r: d = d.normalized() * r; return Vector3(c.x + d.x, p.y, c.z + d.y)
	return p
func phase_boss(b: Boss, n: int) -> void:
	hud.phase(b); match [b.genre, n]:
		["heimdall", 2]: replique("h03", 0.0)
		["mere", 2]: replique("m01", 0.0)
		["imitateur", 2]: replique("t09", 0.0)
		["imitateur", 3]: replique("r07", 0.0)
		["regard", 2]: replique("r09", 0.0); replique("t11", 0.0)
		["regard", 3]: film.forme6()
func _boss_mort() -> void:
	var b := boss; boss = null; _tombe_et = "boss_" + b.genre; hud.boss(null); arene(false); for e in ennemis.duplicate(): if e.camp == "boss": e.effacer()
	ralenti(0.22, 2.2); thor.soigner(200.0); Etat.s.uru += 6; for q in _proj: q.n.queue_free()
	_proj.clear(); if Etat.s.libre: hud.message("Tombé", b.D.nom); return
	if b.genre == "regard" and film.actif: return # la scène en cours enchaîne elle-même sur l'épilogue
	film.boss_tombe(b.genre)
func forme_changee(f: int) -> void:
	if hud: hud.forme(f)
	monde.ambiance(_zone)
func debloquer(f: int) -> void:
	if Etat.s.formes < f: Etat.s.formes = f; Etat.sauver(); hud.message(Etat.NOMS_F[f].to_upper(), "Nouvelle forme. Ouvre la roue pour en changer.")
func exploit(id: String) -> void: if not Etat.fait("ex_" + id): Etat.noter("ex_" + id); Etat.s.points += 1; hud.toast({"cratere": "Descendu avec lui. Un point de compétence.", "parade": "Parade parfaite. Un point de compétence.", "combinaison": "Pouvoirs combinés. Un point de compétence."}.get(id, id))
func dernier_tonnerre() -> void: film.dernier_tonnerre()
signal changer_carte(n: String, point: String)
func voyager(carte: String, pt := "") -> void:
	if carte != monde.nom: Etat.s.pos = []; Etat.s.autel = pt; Etat.s.carte = carte; if Etat.s.etape == "ygg" and carte == "racines": Etat.s.etape = "runes"
	if carte != monde.nom: Etat.sauver(); changer_carte.emit(carte, pt)
	elif pts.has(pt):
		hud.noir(1.0, 0.35); await get_tree().create_timer(0.4).timeout; for e in ennemis: e.queue_free()
		ennemis.clear(); _camps.clear(); thor.relever(_p(pts[pt]) + Vector3(1.8, 0, 1.8)); thor.global_position.y = monde.hp(thor.global_position); cam.placer(); Son.jouer("teleport"); hud.noir(0.0, 0.6)
func exploit_vu() -> void:
	if Etat.s.vus == 5: hud.toast("Il sait que tu l'as vu.")
	elif Etat.s.vus == 12: Etat.s.points += 1; hud.toast("Douze fois. Un point de compétence.")
