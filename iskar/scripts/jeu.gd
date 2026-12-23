class_name Jeu extends Node3D
## Chef d'orchestre : monde vivant, alerte, régions, héros, histoire.
static var moi: Jeu
signal region_prise(k: String)
var monde: Monde
var joueur: Joueur
var fx: FX
var tirs: Tirs
var hud: Hud
var scene: Node3D
var cibles := []
var engins := []
var civils := []
var alerte := 0
var final_en_cours := false
var orage_force := false
var en_jeu := false
var libre := false             # monde ouvert actif
var boss: Array = []
var relais := {}
var objectif_pos := Vector3.INF
var film: Film
var clous_n := {}
var _chal := 0.0
var _vague := 8.0
var _tv := 0.0
var _tc := 0.0
var _garn := {}
var _sauve := 0.0
var _tour := false
var _barks := 0.0
var _mus := 0.0
var _partie := 0
var _mo: Node3D
var _qt := 0.0
var _qn := 0
var _ech := 1.0
var _porte_tombee := false
var _routes := []
var fige_qualite := false
const VILLE_R := 340.0
const CLOUS := [[-262, -756], [-505, -610], [0, 62], [160, 160], [-160, 240], [240, -160], [-240, -240], [640, 150], [760, -40], [-100, 670], [50, 700], [-690, 420], [-640, 300], [-330, 420], [330, -420]]
const ZEN := ["volta", "cendre", "bastion", "aster"]

func _ready() -> void:
	moi = self; process_mode = Node.PROCESS_MODE_PAUSABLE; randomize(); get_tree().auto_accept_quit = true
	monde = Monde.new(); add_child(monde); fx = FX.new(); add_child(fx); tirs = Tirs.new(); add_child(tirs); scene = Node3D.new(); add_child(scene)
	joueur = Joueur.new(); joueur.actif = false; joueur.position = monde.sol(Vector3(0, 0, 60)); add_child(joueur); joueur.mort.connect(_mort)
	_routes = JSON.parse_string(FileAccess.get_file_as_string("res://data/routes.json")).values()[0]
	for k in Monde.REGIONS: _poser_region(k)
	for i in CLOUS.size(): _poser_clou(i)
	film = Film.new(); add_child(film); hud = Hud.new(); add_child(hud); joueur.message.connect(hud.bandeau_court); Etat.niveau_gagne.connect(_niveau); Etat.rang_gagne.connect(func(n): hud.bandeau_court("POIGNE %d : tu soulèves jusqu'à %s" % [n, Etat.texte_masse()]); Son.joue("niveau", -8, 1.3)); qualite(); titre()

# ---------- Accueil ----------
func titre() -> void:
	_partie += 1; en_jeu = false; libre = false; vider(); joueur.actif = false; joueur.visible = true; joueur.suivi = false; joueur.habiller("iskar"); monde.fige = true; monde.heure = 18.1; monde.orage = 0; monde.regler(0, true); Son.taire(); Son.couper_boucles(); Son.mus("titre"); joueur.vol = true; joueur.p.mode = "vol"; joueur.velocity = Vector3.ZERO
	joueur.global_position = Vector3(-14, 74, 214); joueur.rotation.y = 0.5; hud.titre()
func _cam_titre(t: float) -> void:
	var c := joueur.cam; var a := 0.42 + sin(t * 0.07) * 0.18; var o := joueur.global_position + Vector3(0, 1.25, 0); c.global_position = o + Vector3(sin(a) * 4.6, -0.7 + sin(t * 0.11) * 0.25, cos(a) * 4.6); c.look_at(o + Vector3(-1.5, 0.5, 0) + Vector3(cos(a), 0, -sin(a)) * -0.2); c.fov = 52; joueur.p.geste("r", Vector3(0.5, 0.25, -1), 0.3); joueur.global_position.y = 74 + sin(t * 0.6) * 0.12
	for i in 2: if randf() < 0.3: FX.trait_(joueur.p.main_("r"), joueur.p.main_("r") + Vector3(randf_range(-1, 1), randf_range(-0.5, 1), -1.4), Color(1, 0.45, 0.14), 0.03, 0.12, 0.0, 0.5)
func jouer(neuf: bool) -> void:
	_partie += 1; var id := _partie; Son.taire(); if neuf: Etat.nouveau()
	hud.fondu(1.0, 0.6); await attendre(0.7); if id != _partie: return
	hud.cacher_titre(); monde.fige = false; joueur.cam.fov = joueur.fov; joueur.suivi = true
	_rafraichir_regions(); monde.restaurer(Etat.etape == 4)
	if Etat.etape == 0:
		await film.intro(); if id != _partie: return
		Etat.etape = 1; Etat.sauver()
	if Etat.etape == 1: _evasion(id)
	else: _monde_ouvert(id, false)
func attendre(s: float) -> void: await get_tree().create_timer(s, false).timeout
func voix(id: String) -> void:
	Son.dire(id); await attendre(Son.duree(id) + 0.25)
func vider() -> void:
	for n in scene.get_children(): n.queue_free()
	for c in cibles.duplicate(): if not (c is Structure and c.genre == "relais"): cibles.erase(c)
	engins.clear(); civils.clear(); tirs.l.clear(); boss.clear(); _garn.clear(); _chal = 0; alerte = 0; final_en_cours = false; _suite = false; objectif_pos = Vector3.INF; joueur.tenus.clear(); joueur.tempete = 0; joueur.bat = null; if hud: hud.boss([]); hud.objectif("")
func debuter(pos: Vector3, lacet := 0.0, m := "iskar") -> void:
	if joueur.modele != m: joueur.habiller(m)
	joueur.relever(pos); joueur.lacet = lacet; joueur.rotation.y = lacet; joueur.tangage = -0.1; joueur.visible = true; joueur.actif = true; joueur.suivi = true; joueur.cam.make_current(); en_jeu = true; hud.afficher(true); hud.bandes(false); hud.fondu(0.0, 0.8)

# ---------- Évasion ----------
func _evasion(id: int) -> void:
	vider(); _viser_relais(false); monde.heure = 8.4; monde.fige = true; monde.orage = 0.35; orage_force = true; monde.regler(0, true); Son.mus("perte"); var c := Vector3(-520, 0, -560); var g := monde.portails.filter(func(q): return q[1].distance_to(Vector2(c.x, c.z)) < 120); var pg := Vector2.ZERO; for q in g: pg += q[1]
	pg = pg / g.size() if not g.is_empty() else Vector2(-452, -540); var rg: float = -g[0][2] if not g.is_empty() else PI / 2
	var porte := Structure.creer("portail", monde.sol(Vector3(pg.x, 0, pg.y)), rg, 60); _porte_tombee = false; porte.detruit.connect(func(_s): _porte_tombee = true); scene.add_child(porte); var mir := []
	for q in [Vector2(-575, -606), Vector2(-575, -512), Vector2(-466, -508)]: var m := Structure.creer("mirador", monde.sol(Vector3(q.x, 0, q.y)), 0, 90); scene.add_child(m); mir.append(m)
	var dep := monde.sol(Vector3(-507, 0, -577)); debuter(dep + Vector3.UP * 0.2, PI * 0.75, "evade"); FX.explosion(dep + Vector3(0, 1, -3), 3); _sirene(true)
	for q in [Vector2(-524, -556), Vector2(-515, -550), Vector2(-531, -563)]: _soldat(q, true)
	hud.aide("bouge"); Son.dire("e01"); Son.dire("e02"); objectif("Arrache-leur leurs fusils avec EMPRISE", Vector3(-522, 0, -556)); await attendre(3.0); hud.surligner("emprise"); await _tant(id, func(): return _soldats() > 0); if id != _partie: return
	hud.surligner(""); Son.dire("e03"); Etat.atteindre(2); await attendre(2.4); if id != _partie: return
	var cam_ := Engin.creer("camion", monde.sol(Vector3(-532, 0, -548)) + Vector3.UP * 1.6, 0.6, "", Color(0.5, 0.52, 0.45)); scene.add_child(cam_); for q in [Vector2(-498, -540), Vector2(-505, -532), Vector2(-552, -560), Vector2(-488, -556)]: _soldat(q, true)
	Son.dire("e07"); Son.dire("e04"); hud.surligner("emprise"); objectif("Saisis le camion et lance-le sur le portail", porte.centre()); hud.aide("lance"); await _tant(id, func(): return not _porte_tombee and _relancer_camion()); if id != _partie: return
	hud.surligner(""); Son.dire("e05"); Son.mus("combat"); for q in [Vector2(-540, -540), Vector2(-560, -585), Vector2(-478, -575)]: _soldat(q, true)
	while id == _partie:
		var v := mir.filter(func(m): return is_instance_valid(m) and m.vivant); if v.is_empty(): break
		objectif("Abats les miradors : %d" % v.size(), v[0].centre()); if not _fil_vu: _fil_vu = true; hud.surligner("fil"); hud.aide("fil")
		await attendre(0.4)
	if id != _partie: return
	hud.surligner(""); objectif("Il ne reste que la montagne et toi"); Son.dire("e06"); await attendre(Son.duree("e06") + 1); if id != _partie: return
	Son.dire("e08"); Etat.atteindre(3); _sirene(false); objectif("Envole-toi"); hud.surligner("vol"); hud.aide("vol"); await _tant(id, func(): return not joueur.vol or joueur.global_position.y < monde.h(joueur.global_position.x, joueur.global_position.z) + 12); if id != _partie: return
	hud.surligner(""); Etat.etape = 2; Etat.sauver(); await attendre(2.0); hud.fondu(1.0, 1.0); await attendre(1.1); if id == _partie: _monde_ouvert(id, true)
func _viser_relais(b: bool) -> void: for k in relais: if is_instance_valid(relais[k]) and relais[k].vivant: relais[k].hostile = b
func _relancer_camion() -> bool: # le camion a été détruit : un autre arrive
	for e in engins: if is_instance_valid(e) and e.genre == "camion" and not e.epave: return true
	scene.add_child(Engin.creer("camion", monde.sol(Vector3(-532, 0, -548)) + Vector3.UP * 1.6, 0.6, "", Color(0.5, 0.52, 0.45))); return true
func _tant(id: int, f: Callable) -> void: while id == _partie and f.call(): await get_tree().create_timer(0.2, false).timeout
func _sirene(b: bool) -> void: Son.boucle("sirene", 0.22 if b else 0.0)
func _soldat(q: Vector2, vu := false, garde := false) -> Soldat: var p := monde.sol(Vector3(q.x, 0, q.y)); var s := Soldat.creer(p, p if garde else Vector3.INF); s.vu = vu; scene.add_child(s); return s
func _soldats() -> int: return cibles.filter(func(c): return is_instance_valid(c) and c is Soldat and c.vivant and c.arme).size()
func _hostiles() -> int: return cibles.filter(func(c): return is_instance_valid(c) and c.vivant and c.hostile and not (c is Structure)).size()

# ---------- Monde ouvert ----------
func _monde_ouvert(id: int, debut: bool) -> void:
	vider(); _viser_relais(true); orage_force = false; monde.orage = 0; monde.fige = false; monde.heure = 8.6 if debut else 10.0; monde.regler(0, true); libre = true; _sirene(false); Son.mus("monde"); Etat.atteindre(3); var p := Vector3(-430, 0, -470)
	if not debut and not Etat.regions.is_empty(): var r: Vector2 = Monde.REGIONS[Etat.regions[-1]]["pos"]; p = Vector3(r.x + 40, 0, r.y + 60)
	if Etat.etape >= 3: p = Vector3(0, 0, 60)
	debuter(monde.sol(p) + Vector3.UP * 34, atan2(p.x, p.z)); joueur.vol = true
	if debut:
		Son.dire("r01"); Son.dire("r02"); await attendre(3); hud.bandeau("LE RÈGNE DU FER", "Cinq régions à prendre"); await attendre(22); if id == _partie: Son.dire("v01")
	elif Etat.etape == 4: hud.bandeau("RÈGNE LIBRE", "La Terre est à toi. Elle résiste encore.")
	_suivre(id)
## Une seule suite à la fois : une région et un héros peuvent tomber dans la même seconde.
var _suite := false
var _fil_vu := false
func _suivre(id: int) -> void:
	if id != _partie or _suite or final_en_cours or not boss.is_empty(): return
	# Reprise d'un héros non encore affronté
	var n := mini(Etat.regions.size(), 4)
	if Etat.etape == 2:
		if Etat.heros.size() < n:
			_suite = true; await attendre(6); if id != _partie: return
			_suite = false; _duel(id, ZEN[Etat.heros.size()]); return
		if id == _partie and Etat.regions.size() >= 5 and Etat.heros.size() >= 4: _final(id); return
	elif Etat.etape == 3: _final(id); return
	if id == _partie: _cap()
func _cap() -> void:
	if not libre or not boss.is_empty() or final_en_cours: return
	if Etat.etape == 4: objectif("Règne libre : %d immeubles, %d soldats à terre" % [Etat.bilan["immeubles"], Etat.bilan["soldats"]]); return
	var best := ""; var dm := 1e9
	for k in Monde.REGIONS: if not k in Etat.regions: var d := Vector2(joueur.global_position.x, joueur.global_position.z).distance_to(Monde.REGIONS[k]["relais"]) + (260 if k == "ville" else 0); if d < dm: dm = d; best = k
	if best != "": objectif("Détruis le relais : %s" % Monde.REGIONS[best]["nom"], relais[best].centre() if is_instance_valid(relais.get(best)) else Vector3.INF)
func objectif(t: String, pos := Vector3.INF) -> void: objectif_pos = pos if pos == Vector3.INF or pos.y != 0 else monde.sol(pos) + Vector3.UP * 1.5; hud.objectif(t)
func _poser_region(k: String) -> void:
	var r: Vector2 = Monde.REGIONS[k]["relais"]; var s := Structure.creer("relais", monde.sol(Vector3(r.x, 0, r.y)), 0, 900 if k != "ville" else 1500); add_child(s); s.detruit.connect(_relais_detruit.bind(k)); relais[k] = s
## Le monument de Concorde gêne la bataille finale : il n'apparaît qu'après.
func _cacher_monument(b: bool) -> void:
	for m in get_tree().get_nodes_in_group("monuments"):
		if m.get_meta("region", "") != "ville": continue
		m.visible = not b
		for c in m.find_children("*", "CollisionShape3D", true, false): c.disabled = b
func _monument(k: String, anime: bool) -> void:
	var r: Vector2 = Monde.REGIONS[k]["relais"]; var o := Objets.noeud("monument", Color.WHITE, 1600); o.name = "monument_" + k; o.position = monde.sol(Vector3(r.x, 0, r.y)); o.set_meta("region", k); add_child(o); o.add_to_group("monuments")
	if anime: var y := o.position.y; o.position.y = y - 14; var tw := create_tween(); tw.tween_interval(3.4); tw.tween_property(o, "position:y", y + 5.6, 3.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else: o.position.y += 5.6
	if final_en_cours: _cacher_monument(true)
func _rafraichir_regions() -> void:
	for m in get_tree().get_nodes_in_group("monuments"): m.queue_free()
	for k in Monde.REGIONS:
		var v: bool = is_instance_valid(relais.get(k)) and relais[k].vivant
		if k in Etat.regions:
			if v: cibles.erase(relais[k]); relais[k]._corps.queue_free(); relais[k].queue_free()
			_monument(k, false)
		elif not v: _poser_region(k)
	for i in clous_n: clous_n[i].visible = not i in Etat.clous
func _relais_detruit(_s: Structure, k: String) -> void:
	if k in Etat.regions: return
	var id := _partie; Etat.regions.append(k); Etat.gagner(260 + 90 * Etat.regions.size()); Etat.atteindre([0, 4, 5, 6, 8, 9][mini(5, Etat.regions.size())]); Etat.sauver(); _monument(k, true); Son.joue("capture", 2); hud.bandeau(Monde.REGIONS[k]["nom"].to_upper(), "Région prise : %d sur 5" % Etat.regions.size()); hud.carte_maj(); region_prise.emit(k); _chal = 0
	Son.dire("r_" + k, true); for c in cibles.duplicate(): if is_instance_valid(c) and c is Soldat and c.vivant and c.arme and randf() < 0.6: c.desarmer()
	await attendre(9.0); if id != _partie or not libre: return
	if Etat.regions.size() == 1: Son.dire("v03")
	elif Etat.regions.size() == 2: Son.dire("v02")
	await attendre(9.0); if id == _partie and boss.is_empty() and not final_en_cours: _suivre(id)

# ---------- Héros ----------
func _place(d: float, av := true) -> Vector3:
	var a := joueur.lacet + (0.0 if av else PI)
	for k in 14:
		var q := joueur.global_position + Vector3(-sin(a), 0, -cos(a)) * d; q = monde.sol(q); if q.y > 1.0 and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 130, q + Vector3.UP * 0.8, 1)).is_empty(): return q
		a += 0.55 * (k + 1) * (1 if k % 2 == 0 else -1); d += 2
	return monde.sol(joueur.global_position + Vector3(3, 0, 3))
func _duel(id: int, g: String) -> void:
	for c in cibles.duplicate(): if is_instance_valid(c) and (c is Soldat or c is Engin): c.retirer()
	_chal = 0; var h := Heros.creer(g, _place(20)); scene.add_child(h); boss = [h]; if g == "aster": h.position.y += 9
	await _presenter(h, Heros.D[g]["v"][0], {"volta": "vo0", "cendre": "ce0", "bastion": "ba0", "aster": "as0"}[g]); if id != _partie: return
	h.actif = true; Son.mus("zenith"); hud.boss(boss); objectif("Bats %s" % Heros.D[g]["nom"]); hud.astuce(Heros.D[g]["astuce"]); var dit := false; var t0 := 0.0
	while id == _partie and is_instance_valid(h) and h.vivant: await attendre(0.25); t0 += 0.25; if not dit and t0 > 14: dit = true; Son.dire(Heros.D[g]["v"][1])
	if id != _partie: return
	hud.boss([]); Engine.time_scale = minf(Engine.time_scale, 1.0) * 0.35; await get_tree().create_timer(1.1, false, false, true).timeout; Engine.time_scale = _ech; if id != _partie: return
	await _achever(h, id); if id != _partie: return
	Etat.heros.append(g); Etat.gagner(420 + 160 * Etat.heros.size()); hud.bandeau(Heros.D[g]["nom"] + " À TERRE", "Le Zénith a perdu un des siens"); Son.dire({"volta": "vo4", "cendre": "ce4", "bastion": "ba4", "aster": "as4"}[g]); Etat.sauver(); if g != "bastion": Son.dire({"volta": "vo5", "cendre": "ce5", "aster": "as5"}[g])
	await attendre(5.0); if id != _partie: return
	if is_instance_valid(h): h.partir()
	boss.clear(); Son.mus("monde"); if g == "bastion": Son.dire("ba5"); await attendre(3); Son.dire("v04")
	if id == _partie: await attendre(2.0); _suivre(id)
## Entrée d'un adversaire : contre-plongée, visage, puis la réponse d'Iskar.
func _presenter(h: Heros, ligne: String, reponse := "") -> void:
	joueur.finir_cine(); joueur.actif = false; joueur.dep = Vector2.ZERO; joueur.tient_eclats = false; joueur.veut_bouclier = false; joueur.suivi = false; hud.afficher(false); hud.bandes(true); Son.mus("zenith"); await attendre(0.05); if joueur.vol: joueur.velocity = Vector3.ZERO
	var v := h.centre() - joueur.centre(); joueur.rotation.y = atan2(-v.x, -v.z); hud.nom_heros(Heros.D[h.genre]["nom"], Heros.D[h.genre]["titre"], Heros.D[h.genre]["col"]); var L := Son.duree(ligne); var pl := func(k: float) -> Array: # du sol jusqu'au visage
		var u := (joueur.centre() - h.centre()); u.y = 0; u = u.normalized(); return [h.centre() + u.rotated(Vector3.UP, 0.62 - 0.2 * k) * (3.9 - 0.5 * k) + Vector3.UP * (-1.0 + 0.15 * k), h.centre().lerp(h.p.os_("head"), smoothstep(0, 0.8, k)) - Vector3.UP * 0.7 * (1 - k), 52.0]
	await _plan(1.5, pl); if is_instance_valid(h): Son.dire(ligne, true); h.p.parle = L
	await _plan(L * 0.55, func(k: float) -> Array: var u := (joueur.centre() - h.centre()); u.y = 0; u = u.normalized(); var te := h.p.os_("head") + Vector3.UP * 0.06; return [te + u.rotated(Vector3.UP, 0.42 - 0.12 * k) * (1.55 - 0.25 * k) * h.p.scale.y - Vector3.UP * 0.10, te - Vector3.UP * 0.04, 34.0])
	await _plan(L * 0.45 + 0.35, func(k: float) -> Array: var u := (h.centre() - joueur.centre()).normalized(); var la := u.cross(Vector3.UP).normalized(); return [joueur.centre() - u * (1.9 - 0.2 * k) + la * 0.75 + Vector3.UP * 0.55, h.centre() + Vector3.UP * 0.2, 44.0])
	if reponse != "" and not hud.passer:
		var r := Son.duree(reponse); Son.dire(reponse, true); joueur.p.parle = r; joueur.p.puiss = 1.0
		await _plan(r + 0.4, func(k: float) -> Array: joueur._pic = 1.0; var u := (h.centre() - joueur.centre()); u.y = 0; u = u.normalized(); return [joueur.centre() + u.rotated(Vector3.UP, -0.42 + 0.18 * k) * (1.55 - 0.25 * k) + Vector3.UP * 0.32, joueur.centre() + Vector3.UP * 0.50, 36.0])
	hud.passer = false; joueur.suivi = true; joueur.actif = true; hud.afficher(true); hud.bandes(false)
## Un plan pendant le jeu : f(k) → [position, regard, focale].
func _plan(D: float, f: Callable) -> void:
	var t := 0.0; var c := joueur.cam; var g := randf() * 40; c.make_current()
	while t < D and not hud.passer and en_jeu:
		t += get_process_delta_time(); var q: Array = f.call(clampf(t / D, 0, 1)); var p: Vector3 = q[0]; p.y = maxf(p.y, monde.h(p.x, p.z) + 0.3); var s := fx.secousse * 0.08; c.global_position = p + Vector3(sin(t * 1.1 + g), sin(t * 1.4 + g * 2), 0) * 0.008 + Vector3(randf_range(-s, s), randf_range(-s, s), randf_range(-s, s)); c.look_at(q[1], Vector3.UP); c.fov = q[2]; var mp := p.distance_to(q[1]); FX.flou(c, mp, clampf((46.0 - c.fov) / 10.0, 0, 1) if mp < 3.0 else 0.0); await get_tree().process_frame
	FX.flou(c)
## Mise à terre d'un héros : pris par son propre métal, soulevé, puis écrasé au sol.
func _achever(h: Heros, id: int) -> void:
	joueur.finir_cine(); joueur.actif = false; joueur.dep = Vector2.ZERO; joueur.monte = 0; joueur.tient_eclats = false; joueur.veut_bouclier = false; joueur.suivi = false; joueur.velocity = Vector3.ZERO; joueur.invul = 9; hud.afficher(false); hud.bandes(true); tirs.l.clear(); for e in joueur.tenus.duplicate(): if is_instance_valid(e): e.lacher()
	joueur.tenus.clear(); joueur.tempete = 0; joueur.bouclier = 0; var u := h.global_position - joueur.global_position; u.y = 0; u = u.normalized() if u.length() > 0.5 else Vector3.FORWARD
	var so := h._sol(h.global_position); var jp := monde.sol(so - u * 4.8); if absf(jp.y - so.y) > 3 or get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(so + Vector3.UP * 1.5, jp + Vector3.UP * 1.5, 1)): jp = so - u * 4.8 + Vector3.UP * 0.5
	joueur.global_position = jp; joueur.vol = false; joueur.p.mode = "sol"; joueur.p.pench = 0; joueur.p.roulis = 0; joueur.lacet = atan2(-u.x, -u.z); joueur.rotation.y = joueur.lacet; h.couche = false; h.p.mode = "vol"; h.p.force_clip = "souleve"; h.global_position = so + Vector3.UP * 0.2
	var la := u.cross(Vector3.UP).normalized(); var ec := []; for i in 26: var o := Objets.noeud("eclat", Color(0.42, 0.43, 0.46)); scene.add_child(o); ec.append(o)
	var etau := func(k: float, y: float): # les éclats convergent, puis serrent
		h.global_position = so + Vector3.UP * y; var c := h.centre(); joueur.p.tenir("tient", true); joueur._pic = 1.2; if randf() < 0.35: FX.trait_(joueur.p.main_("r"), c + Vector3(randf_range(-0.4, 0.4), randf_range(-0.8, 0.8), randf_range(-0.4, 0.4)), Color(1, 0.45, 0.15), 0.04, 0.10, 0, 0.6)
		for i in ec.size(): var a := i * 2.39996 + k * 9.0 * (1.0 - k * 0.6); var r := lerpf(7.0, 0.42, smoothstep(0, 0.8, k)) + 0.1 * (i % 3); ec[i].global_position = c + Vector3(cos(a) * r, lerpf(-1.0, 0.0, k) + (i / 26.0 - 0.5) * 1.8, sin(a) * r); ec[i].global_basis = Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, 0.6) * Basis.from_scale(Vector3.ONE * (0.32 + 0.1 * (i % 3)))
	Son.la("saisir", so, 6, 0.6); FX.fissure(so, 3.0, 0.7); FX.distord(h.centre(), 5, 0.6)
	await _plan(1.5, func(k: float) -> Array: etau.call(k * 0.7, 0.2 + 2.6 * smoothstep(0, 1, k)); return [joueur.centre() - u * (2.4 - 0.5 * k) + la * 1.0 + Vector3.UP * (-0.7 + 0.3 * k), h.centre() + Vector3.UP * 0.1, 50.0])
	var x: String = ["x1", "x2"][Etat.heros.size() % 2]; Son.dire(x, true); joueur.p.parle = Son.duree(x)
	await _plan(maxf(1.1, Son.duree(x) + 0.25), func(k: float) -> Array: etau.call(0.7 + 0.3 * k, 2.8 + 0.1 * sin(k * 40)); return [joueur.centre() + u.rotated(Vector3.UP, 0.40) * (1.35 - 0.2 * k) + Vector3.UP * 0.22, joueur.centre() + Vector3.UP * 0.50, 38.0])
	joueur.p._an = ""; joueur.p.action("abat", 1.9, true); joueur.p._at = 0.75; var fait := [false]
	await _plan(2.7, func(k: float) -> Array:
		var q := clampf((k - 0.07) / 0.085, 0, 1); if q < 1: h.global_position = so + Vector3.UP * lerpf(3.4, 0.0, q * q)
		elif not fait[0]:
			fait[0] = true; h.global_position = so; h.couche = true; h.p.mode = "sol"; h.p.force_clip = "genou"; FX.fissure(so, 7.0, 1.4, 14.0); FX.gerbe("poussiere", so - la * 1.5, 1.1); FX.gerbe("debris", so + Vector3.UP * 0.4, 0.9); FX.gerbe("etincelles", so + Vector3.UP, 1.8); FX.anneau(so + Vector3.UP * 0.4, 22, Color(1, 0.65, 0.4), 0.8); FX.distord(so + Vector3.UP, 12, 0.7); FX.eclair_lum(so + Vector3.UP * 2, Color(1, 0.6, 0.3), 14, 40); FX.secouer(1.0); Son.la("explosion", so, 8, 0.6); Son.la("lourd", so, 8, 0.5); Etat.vibrer(500)
			for o: MeshInstance3D in ec: var tw := o.create_tween().set_parallel(); tw.tween_property(o, "global_position", o.global_position + Vector3(randf_range(-6, 6), randf_range(-1, 1), randf_range(-6, 6)), 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD); tw.tween_property(o, "scale", Vector3.ONE * 0.01, 1.4)
		var e := smoothstep(0.25, 1.0, k); return [so + la * lerpf(5.6, 3.4, e) - u * lerpf(2.0, -0.6, e) + Vector3.UP * lerpf(0.7, 0.9, k), so + Vector3.UP * lerpf(2.2, 0.8, smoothstep(0.05, 0.25, k)) - u * lerpf(1.6, 0.9, e), 50.0])
	for o in ec: if is_instance_valid(o): o.queue_free()
	if is_instance_valid(h): h.couche = true; h.global_position = so; h.p.mode = "sol"; h.p.force_clip = "genou"
	if id != _partie: return
	hud.passer = false; joueur.p._an = ""; joueur.p._tenu = -1; joueur.suivi = true; joueur.actif = true; joueur.cam.make_current(); hud.afficher(true); hud.bandes(false)

func _final(id: int) -> void:
	final_en_cours = true; Etat.etape = 3; Etat.sauver(); _cacher_monument(true); objectif("Rejoins la place de Concorde", monde.sol(Vector3(0, 0, 40)) + Vector3.UP * 4); hud.bandeau("LE ZÉNITH AU COMPLET", "Ils t'attendent à Concorde"); await _tant(id, func(): return Vector2(joueur.global_position.x, joueur.global_position.z).length() > 95); if id != _partie: return
	for c in cibles.duplicate(): if is_instance_valid(c) and (c is Soldat or c is Engin): c.retirer()
	Etat.atteindre(11); orage_force = true; create_tween().tween_property(monde, "orage", 0.75, 4.0); boss = []
	var i := 0
	for g in ["aster", "bastion", "volta", "cendre"]: var a := -0.9 + i * 0.6; var h := Heros.creer(g, monde.sol(Vector3(sin(a) * 30, 0, -cos(a) * 30)), 0.85); h.position.y += 6.0 if g == "aster" else 0.0; scene.add_child(h); boss.append(h); i += 1
	joueur.velocity = Vector3.ZERO; var lc := atan2(joueur.global_position.x, joueur.global_position.z + 25); joueur.lacet = lc; await _presenter(boss[0], "z1"); if id != _partie: return
	Son.dire("z2"); for h in boss: h.actif = true
	hud.boss(boss); objectif("Bats le Zénith"); Son.mus("zenith"); await attendre(6); Son.dire("p_meteore"); hud.surligner("meteore"); await attendre(4); hud.surligner("")
	await _tant(id, func(): return boss.any(func(h): return is_instance_valid(h) and h.vivant)); if id != _partie: return
	if joueur.pv <= 0: joueur.relever(joueur.global_position); hud.fondu(0.0, 0.3)
	joueur.invul = 8.0; hud.boss([]); Engine.time_scale = 0.35; await get_tree().create_timer(1.1, false, false, true).timeout; Engine.time_scale = _ech; tirs.l.clear(); Etat.bilan["zenith"] = 1; Etat.gagner(900); joueur.actif = false; hud.afficher(false); hud.bandes(true); Son.mus("perte"); await film.zenith_vaincu(boss); if id != _partie: return
	for h in boss: if is_instance_valid(h): h.partir()
	boss.clear(); hud.passer = false; await _nox(id); if id != _partie: return
	joueur.actif = true; joueur.suivi = true; joueur.cam.make_current(); hud.afficher(true); hud.bandes(false); joueur.pv = Etat.vie_max(); joueur.flux = Etat.flux_max(); joueur.cd.erase("meteore"); Son.mus("combat"); Son.dire("z6")
	_tour = true; joueur.cd.erase("meteore"); joueur.flux = Etat.flux_max(); objectif("Vise la tour de Vael et déclenche MÉTÉORE", Vector3(Monde.TOUR.x, 90, Monde.TOUR.y)); hud.surligner("meteore"); _salves(id); await _tant(id, func(): return _tour); if id != _partie: return
	hud.surligner(""); tirs.l.clear(); joueur.actif = false; hud.afficher(false); hud.bandes(true); await film.chute(); if id != _partie: return
	if scene.has_node("Lena"): scene.get_node("Lena").queue_free()
	await film.fin(); if id != _partie: return
	_cacher_monument(false); Etat.atteindre(12); Etat.etape = 4; Etat.sauver(); final_en_cours = false; orage_force = false; _monde_ouvert(id, false)
## Dernier duel : l'arme de Vael a son pouvoir, et son sang.
func _nox(id: int) -> void:
	joueur.pv = Etat.vie_max(); joueur.flux = Etat.flux_max(); joueur.vol = false; joueur.velocity = Vector3.ZERO; joueur.visible = true; joueur.cam.make_current(); Son.dire("nx0", true); hud.bandes(true); await _plan(Son.duree("nx0") + 0.2, func(k: float) -> Array: return [joueur.centre() + joueur._rep(1.7 - 0.3 * k, 0.7, 0.3), joueur.centre() + Vector3.UP * 0.5, 38.0]); if id != _partie: return
	var h := Heros.creer("nox", _place(18), 1.0); scene.add_child(h); boss = [h]; h.position.y += 2.5; joueur.actif = true; await _presenter(h, "nx1", "nx2"); if id != _partie: return
	h.actif = true; Son.mus("zenith"); hud.boss(boss); objectif("Arrête Nox"); hud.astuce(Heros.D["nox"]["astuce"]); var t0 := 0.0; var dit := false
	while id == _partie and is_instance_valid(h) and h.vivant: await attendre(0.25); t0 += 0.25; if not dit and t0 > 12 and h._phase == 0: dit = true; Son.dire("nx3")
	if id != _partie: return
	if joueur.pv <= 0: joueur.relever(joueur.global_position); hud.fondu(0.0, 0.3)
	joueur.invul = 8.0; hud.boss([]); tirs.l.clear(); Engine.time_scale = 0.35; await get_tree().create_timer(0.9, false, false, true).timeout; Engine.time_scale = _ech; if id != _partie: return
	Etat.bilan["nox"] = 1; Etat.gagner(700); joueur.actif = false; hud.afficher(false); hud.bandes(true); Son.mus("perte"); await film.lena(h)
	if is_instance_valid(h): cibles.erase(h); h.queue_free()
	boss.clear()
## La tour vide ses batteries sur la place tant qu'elle tient debout.
func _salves(id: int) -> void:
	var n := 0
	while id == _partie and _tour:
		await attendre(2.6 if n == 0 else 6.0); if id != _partie or not _tour: return
		n += 1; if n == 1: hud.bandeau_court("MISSILES : LÈVE TON BOUCLIER")
		for k in 5: if _tour and id == _partie: var o := Vector3(Monde.TOUR.x, 60 + k * 5, Monde.TOUR.y); var u := joueur.centre() - o; u.y = 0; o += u.normalized() * 30 + u.normalized().cross(Vector3.UP) * (k - 2) * 7; tirs.tirer("roquette", o, joueur.centre() - o, 9.0, 1); Son.la("lancer", o, 6, 0.6); await attendre(0.16)
func meteore(c: Vector3) -> void:
	var tv := Vector3(Monde.TOUR.x, 0, Monde.TOUR.y)
	var vt := Vector2(tv.x - joueur.global_position.x, tv.z - joueur.global_position.z).normalized(); if _tour and (Vector2(c.x - tv.x, c.z - tv.z).length() < 75 or vt.dot(Vector2(-sin(joueur.lacet), -cos(joueur.lacet))) > 0.7): _tour = false; return
	if _tour: joueur.cd["meteore"] = 3.0; joueur.flux = Etat.flux_max(); hud.bandeau_court("TOURNE-TOI VERS LA TOUR") # raté : on recommence tout de suite
	var o := c + Vector3(110, 330, 70); var s := Objets.noeud("satellite", Color(0.7, 0.7, 0.7)); scene.add_child(s); s.global_position = o; s.scale = Vector3.ONE * 0.8; FX.trainee(s, 12.0); FX.anneau(c + Vector3.UP * 0.5, 34, Color(1, 0.4, 0.15), 2.4); Son.joue("meteore", 3); var t := 0.0; var id := _partie
	while t < 2.3 and id == _partie and is_instance_valid(s):
		var dt := get_physics_process_delta_time(); t += dt; var k := pow(t / 2.3, 1.7); s.global_position = o.lerp(c, k); s.rotation += Vector3(1.5, 0.8, 2.1) * dt; var v := (c - o).normalized(); FX.trait_(s.global_position - v * 60, s.global_position, Color(1, 0.45, 0.12), 5.5, 0.09); FX.trait_(s.global_position - v * 90, s.global_position, Color(1, 0.7, 0.3), 2.2, 0.12)
		FX.secouer(0.2 + 0.4 * k); await get_tree().physics_frame
	if is_instance_valid(s): s.queue_free()
	if id != _partie: return
	impact_geant(c, 40, 620 * Etat.degats())
func impact_geant(c: Vector3, r: float, deg: float) -> void:
	FX.explosion(c, 20); for k in 6: var a := TAU * k / 6; FX.gerbe("poussiere", c + Vector3(cos(a), 0.05, sin(a)) * r * 0.5, 5); if k % 2 == 0: FX.gerbe("feu", c + Vector3(cos(a), 0.1, sin(a)) * r * 0.3, 3.6)
	FX.anneau(c + Vector3.UP * 1.5, r * 1.9, Color(1, 0.7, 0.4), 1.2); FX.eclair_lum(c + Vector3.UP * 14, Color(1, 0.7, 0.4), 22, 140); FX.secouer(1.0); Son.joue("explosion", 6, 0.5); Etat.vibrer(700); hud.flash(0.75); zone(c, r, deg, 0)
	for b in monde.batiments: if b["chute"] < 0 and Vector2(b["pos"].x - c.x, b["pos"].z - c.z).length() < r + 6: choc_immeuble(b, deg * 1.3, c)

# ---------- Combats ----------
func proches(p: Vector3, r: float) -> Array: return cibles.filter(func(c): return is_instance_valid(c) and c.vivant and c.hostile and c.centre().distance_to(p) < r + c.rayon)
func zone(p: Vector3, r: float, deg: float, camp: int, exclu = null) -> void:
	if camp == 1:
		var d := joueur.centre().distance_to(p); if d < r: joueur.blesser(deg * (1.0 - 0.6 * d / r), (joueur.centre() - p).normalized(), "souffle")
	else: for c in proches(p, r): if c != exclu: c.blesser(deg * (1.0 - 0.5 * clampf(c.centre().distance_to(p) / (r + c.rayon), 0, 1)), (c.centre() - p + Vector3.UP * 2).normalized(), "zone")
	for e in engins.duplicate(): if is_instance_valid(e) and not e.hostile and not e.epave and not e.tenu and e != exclu and e.lance <= 0 and e.global_position.distance_to(p) < r + 1: e.blesser(deg * 0.7, (e.global_position - p + Vector3.UP * 2).normalized(), "zone")
	for c in civils: if is_instance_valid(c) and c.global_position.distance_to(p) < 45: c.peur = 14
func choc_immeuble(b: Dictionary, deg: float, p: Vector3) -> void:
	if b["g"] == 13: deg *= 0.0
	chaleur(3); if monde.frapper(b, deg): Etat.bilan["immeubles"] += 1; Etat.gagner(40); chaleur(10); Son.la("explosion", b["pos"], 9, 0.55); FX.secouer(0.8, b["pos"]); _ecroule(b)
	else: FX.gerbe("poussiere", p, 2.4); FX.gerbe("debris", p, 1.6)
func _ecroule(b: Dictionary) -> void:
	for n in 9: var a := randf() * TAU; FX.gerbe("poussiere", monde.sol(b["pos"] + Vector3(cos(a) * b["l"] * 0.6, 0, sin(a) * b["p"] * 0.6)), 4.2); await attendre(0.42); if n % 3 == 0: FX.gerbe("debris", b["pos"] + Vector3(cos(a) * 8, 4, sin(a) * 8), 2.6)
func dif_deg() -> float: return 0.6 if Etat.etape == 1 else (0.8 if not boss.is_empty() else 0.9)
func bruit() -> void: chaleur(0.25)
func chaleur(x: float) -> void: _chal = clampf(_chal + x, 0, 100); if x > 2: _barks = 0
var _serie := 0
var _ts := 0.0
func abattu(e) -> void:
	_serie = _serie + 1 if _t - _ts < 0.8 else 1; _ts = _t; if _serie == 3 and boss.is_empty(): FX.ralenti(0.5, 0.30); if _barks <= 0: _barks = 9; Son.crier(["i9", "i10", "i11", "i7"][randi() % 4])
	chaleur(4.0); if e is Engin: hud.point("+%d" % Engin.T[e.genre]["xp"], e.global_position)
	else: hud.point("+10", e.centre())
	if _barks <= 0 and randf() < 0.22 and boss.is_empty(): _barks = 11; Son.crier("i%d" % [1, 2, 3, 4, 5, 6, 7, 10, 11][randi() % 9])
func _niveau(n: int) -> void:
	if not en_jeu: return
	joueur.pv = Etat.vie_max(); joueur.flux = Etat.flux_max(); hud.niveau(n); Son.joue("niveau", 2); FX.anneau(joueur.centre(), 14, Color(1, 0.6, 0.25), 1.0); FX.eclair_lum(joueur.centre(), Color(1, 0.6, 0.25), 10, 30); FX.gerbe("etincelles", joueur.centre(), 1.6); Etat.vibrer(160)
	for p in Etat.POUVOIRS: if Etat.POUVOIRS[p] == n and T_P.has(p) and Etat.etape >= 2: Son.dire(T_P[p])
const T_P := {"vol": "p_vol", "broyer": "p_broyer", "tempete": "p_tempete", "arrache": "p_arrache"}
func _mort() -> void:
	var id := _partie; Son.dire("i8", true); hud.bandeau("À TERRE", "Le fer te relève"); hud.fondu(1.0, 2.2); await attendre(2.8); if id != _partie or joueur.pv > 0: return
	for c in cibles.duplicate(): if is_instance_valid(c) and (c is Soldat or c is Engin) and c.global_position.distance_to(joueur.global_position) < 90 and Etat.etape > 1: c.retirer()
	tirs.l.clear(); _chal *= 0.4; for h in boss: if is_instance_valid(h) and h.vivant: h.pv = minf(h.pvm, h.pv + h.pvm * 0.12)
	joueur.relever(monde.sol(joueur.global_position) + Vector3.UP * 0.3); hud.fondu(0.0, 0.8)

# ---------- Boucle ----------
func _process(dt: float) -> void:
	_t += dt; _barks -= dt
	if not en_jeu: if hud and hud.au_titre: _cam_titre(_t)
	if not en_jeu: return
	Etat.bilan["temps"] += dt; _ambiance(dt); _adapter(dt)
	if not libre: _chal = maxf(_chal, 15 if Etat.etape == 1 else 0); alerte = 1; return
	_sauve -= dt; if _sauve < 0: _sauve = 20; Etat.sauver(); if boss.is_empty(): _cap()
	_chal = maxf(0, _chal - dt * (2.4 if _hostiles() == 0 else 0.8)); alerte = 0 if _chal < 6 else (1 if _chal < 20 else (2 if _chal < 38 else (3 if _chal < 58 else (4 if _chal < 80 else 5)))); if Etat.etape == 4 and _chal < 25: _chal += dt * 0.6
	_regions(); _circuler(dt); _clous_(dt)
	if boss.is_empty() and not final_en_cours:
		_vague -= dt; if alerte > 0 and _vague < 0: _vague = 26.0 - alerte * 1.6; _renfort()
var _t := 0.0
func _ambiance(dt: float) -> void:
	_mus -= dt; if _mus > 0: return
	_mus = 1.0; var p := joueur.global_position; var r := monde.region_de(p); var ht := clampf((p.y - monde.h(p.x, p.z)) / 90, 0, 1)
	Son.boucle("b_ville", 0.4 * (1 - ht) if r == "ville" else 0.0); Son.boucle("b_usine", 0.4 * (1 - ht) if r == "usine" else 0.0); Son.boucle("b_mer", 0.45 if monde.h(p.x, p.z) < 6 and p.y < 60 else 0.0); Son.boucle("b_vent", 0.10 + 0.3 * ht + (0.2 if r in ["puits", "desert"] else 0.0))
	var hd := 1e9; for e in engins: if is_instance_valid(e) and e.ia == "helico": hd = minf(hd, e.global_position.distance_to(p))
	Son.boucle("b_helico", clampf(1.0 - hd / 110, 0, 1) * 0.7); var bl := 1e9; for e in engins: if is_instance_valid(e) and e.ia in ["blinde", "char"]: bl = minf(bl, e.global_position.distance_to(p))
	Son.boucle("b_moteur", clampf(1.0 - bl / 60, 0, 1) * 0.5)
	if libre and boss.is_empty() and not final_en_cours: Son.mus("combat" if _hostiles() > 2 and alerte > 0 else "monde")
func _regions() -> void:
	if Engine.get_process_frames() % 20 != 0 or not boss.is_empty() or final_en_cours: return
	for k in Monde.REGIONS:
		if k in Etat.regions: continue
		var r: Vector2 = Monde.REGIONS[k]["relais"]; var d := Vector2(joueur.global_position.x, joueur.global_position.z).distance_to(r)
		if d < 175 and not _garn.has(k): _garn[k] = true; _garnison(k, r); hud.bandeau(Monde.REGIONS[k]["nom"].to_upper(), "Tenu par la Directive")
		elif d > 300 and _garn.has(k): _garn.erase(k)
func _garnison(_k: String, r: Vector2) -> void:
	var n := Etat.regions.size(); for i in 5 + mini(3, n): var a := TAU * i / (5 + n); _soldat(_degage(r + Vector2(cos(a), sin(a)) * randf_range(12, 26)), false, true)
	for i in 1 + n / 2: _engin("blinde", _degage(r + Vector2(cos(i * 2.2 + 1), sin(i * 2.2 + 1)) * 34))
	for i in 1 + n: _engin("drone", r + Vector2(cos(i * 1.9), sin(i * 1.9)) * 16, 10)
	if n >= 2: _engin("char", _degage(r + Vector2(-30, 30)))
	if n >= 3: _engin("helico", r + Vector2(40, 40), 34)
	for i in 3: var q := _degage(r + Vector2(cos(i * 2.1 + 0.6), sin(i * 2.1 + 0.6)) * 21); scene.add_child(Engin.creer(["voiture", "container", "camion"][i], monde.sol(Vector3(q.x, 0, q.y)) + Vector3.UP * 1.7, i * 1.3))
func _degage(q: Vector2) -> Vector2:
	for k in 10:
		var p := monde.sol(Vector3(q.x, 0, q.y)); if p.y > 0.8 and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 120, p + Vector3.UP * 0.9, 1)).is_empty(): return q
		q += Vector2(randf_range(-9, 9), randf_range(-9, 9))
	return q
func _engin(g: String, q: Vector2, haut := 1.0) -> Engin: var p := monde.sol(Vector3(q.x, 0, q.y)); p.y = maxf(p.y, 0) + haut; var e := Engin.creer(g, p, randf() * TAU, g); scene.add_child(e); return e
func _autour(d: float) -> Vector2:
	var p := Vector2(joueur.global_position.x, joueur.global_position.z); var a := randf() * TAU; var q := p + Vector2(cos(a), sin(a)) * d
	if q.length() < VILLE_R and q.length() > 85: # dans la rue la plus proche
		if absf(q.x - roundf(q.x / 80) * 80) < absf(q.y - roundf(q.y / 80) * 80): q.x = roundf(q.x / 80) * 80
		else: q.y = roundf(q.y / 80) * 80
	return _degage(q)
func _renfort() -> void:
	var n := _hostiles(); if n >= 6 + alerte: return
	var q := _autour(randf_range(52, 74)); for i in 3 + mini(alerte, 3): _soldat(_degage(q + Vector2(randf_range(-6, 6), randf_range(-6, 6))), true)
	if randf() < 0.3: Son.crier(["s1", "s5", "s8", "s11"][randi() % 4])
	if alerte >= 2: for i in alerte - 1: _engin("drone", _autour(48), 14)
	if alerte >= 3: _engin("blinde", _autour(80))
	if alerte >= 4: _engin("helico", _autour(150), 50); if randf() < 0.5: Son.crier("s6")
	if alerte >= 5: _engin("char", _autour(90)); _engin("blinde", _autour(95))

func _circuler(dt: float) -> void:
	_tv -= dt; _tc -= dt; var p := Vector2(joueur.global_position.x, joueur.global_position.z); engins = engins.filter(func(e): return is_instance_valid(e)); civils = civils.filter(func(c): return is_instance_valid(c)); var bas := joueur.global_position.y - monde.h(p.x, p.y) < 110; var nt := engins.filter(func(e): return e.ia == "trafic").size()
	if _tv < 0:
		_tv = 0.7
		if p.length() < VILLE_R + 40:
			if nt < [6, 11, 15][Etat.opt["qualite"]] and bas: _auto_ville(p)
		elif nt < 3: _auto_route(p)
	if _tc < 0:
		_tc = 0.5; var ha := _hameau(p)
		if bas and ha != [] and civils.size() < [2, 4, 6][Etat.opt["qualite"]]: # la rue du village
			var u := Vector2.from_angle(ha[1]); var s := 1.0 if randf() < 0.5 else -1.0; var q: Vector2 = ha[0] + u * randf_range(-46, 46) + u.orthogonal() * s * 1.9; if q.distance_to(p) > 26: _passant(q, u * s, Vector3(ha[0].x, ha[0].y, 50))
		elif bas and p.length() < 130 and randf() < 0.6 and civils.size() < [6, 13, 20][Etat.opt["qualite"]]: # promeneurs de la place
			var s := 1.0 if randf() < 0.5 else -1.0; var q := Vector2(42.5 * s, randf_range(-50, 50)); var an := Vector3(42.5 * s, 0, 54); if randf() < 0.45: q = Vector2(2.4 * s, randf_range(17, 68)); an = Vector3(0, 42, 28)
			var t := (randi() % 4) * PI / 2; var c := Vector2(an.x, an.y).rotated(t); q = q.rotated(t); if q.distance_to(p) > 24: _passant(q, Vector2(0, 1.0 if randf() < 0.5 else -1.0).rotated(t), Vector3(c.x, c.y, an.z))
		elif bas and p.length() < VILLE_R and civils.size() < [5, 11, 17][Etat.opt["qualite"]]:
			var i := clampi(roundi(p.x / 80) + randi_range(-1, 1), -4, 4); var t := p.y + randf_range(38, 80) * (1 if randf() < 0.5 else -1); var v := randf() < 0.5; if not v: i = clampi(roundi(p.y / 80) + randi_range(-1, 1), -4, 4); t = p.x + randf_range(38, 80) * (1 if randf() < 0.5 else -1)
			var c := i * 80 + (9.7 if randf() < 0.5 else -9.7); var q := Vector2(c, t) if v else Vector2(t, c); if q.length() < 330 and q.length() > 84: var s := 1.0 if randf() < 0.5 else -1.0; var k := Civil.creer(monde.sol(Vector3(q.x, 0, q.y)), Vector2(0, s) if v else Vector2(s, 0)); scene.add_child(k); civils.append(k)
func _hameau(p: Vector2) -> Array:
	for h in monde._campagne.hameaux: if h[0].distance_to(p) < 120: return h
	return []
func _passant(q: Vector2, dir: Vector2, an: Vector3) -> void: var k := Civil.creer(monde.sol(Vector3(q.x, 0, q.y)), dir); k.ancre = an; scene.add_child(k); civils.append(k)
func _auto_ville(p: Vector2) -> void:
	var n := Vector2i(clampi(roundi(p.x / 80) + randi_range(-1, 1), -4, 4), clampi(roundi(p.y / 80) + randi_range(-1, 1), -4, 4)); var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]; var d: Vector2i = dirs[randi() % 4]
	if n == Vector2i.ZERO or Vector2(n).length() > 4.2: return
	var dv := Vector2(d); var q := Vector2(n) * 80 + dv * 12 + Vector2(-dv.y, dv.x) * 3.2; var dist := q.distance_to(p); if dist < 45 or dist > 170: return
	for e in engins: if Vector2(e.global_position.x, e.global_position.z).distance_to(q) < 13: return
	var rt := [q]; var c := n
	for k in 9:
		var s := c + d; if s == Vector2i.ZERO or Vector2(s).length() > 4.2:
			var ch := false; for o in dirs: if o != -d and o != d and c + o != Vector2i.ZERO and Vector2(c + o).length() <= 4.2: d = o; ch = true; break
			if not ch: break
			s = c + d
		var a := Vector2(d); var g := Vector2(-a.y, a.x) * 3.2; var x := Vector2(s) * 80; rt.append(Vector2(c) * 80 + a * 11 + g); rt.append(x - a * 11 + g); c = s
		if randf() < 0.3: var o: Vector2i = dirs[randi() % 4]; if o != -d and c + o != Vector2i.ZERO and Vector2(c + o).length() <= 4.2: d = o
	var g2: String = ["voiture", "voiture", "voiture", "voiture", "voiture", "camion", "bus"][randi() % 7]; var e := Engin.creer(g2, monde.sol(Vector3(q.x, 0, q.y)) + Vector3.UP, atan2(-dv.x, -dv.y), "trafic"); e.route = rt; e.vit = 9; scene.add_child(e)
func _auto_route(p: Vector2) -> void:
	var r: Array = _routes[randi() % _routes.size()]; var i := randi_range(2, r.size() - 3); var q := Vector2(r[i][0], r[i][1]); var d := q.distance_to(p); if d < 90 or d > 260 or q.length() < 350: return
	var s := 1 if randf() < 0.5 else -1; var rt := []; var k := i
	while k >= 1 and k < r.size() - 1: var a := Vector2(r[k][0], r[k][1]); var b := Vector2(r[k + s][0], r[k + s][1]); var u := (b - a).normalized(); rt.append(a + Vector2(-u.y, u.x) * 2.4); k += s; if a.length() < 345: break
	if rt.size() < 3: return
	var v: Vector2 = rt[1] - rt[0]; var e := Engin.creer(["voiture", "camion", "camion", "bus"][randi() % 4], monde.sol(Vector3(rt[0].x, 0, rt[0].y)) + Vector3.UP, atan2(-v.x, -v.y), "trafic"); e.route = rt; e.vit = 10; scene.add_child(e)

func _poser_clou(i: int) -> void:
	var n := Node3D.new(); var q := Vector2(CLOUS[i][0], CLOUS[i][1]); n.position = monde.sol(Vector3(q.x, 0, q.y)) + Vector3.UP * 1.5; var o := Objets.noeud("eclat", Color(0.5, 0.5, 0.5), 240); o.scale = Vector3(1.5, 1.5, 3.2); o.rotation.x = PI / 2; o.material_override = o.material_override.duplicate(); o.material_override.set_shader_parameter("emprise", 2.6); n.add_child(o)
	var h := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(3.4, 3.4); var m := StandardMaterial3D.new(); m.albedo_texture = load("res://tex/halo.png"); m.albedo_color = Color(1, 0.5, 0.16, 0.8); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 2.5; m.distance_fade_max_distance = 9.0; qm.material = m; h.mesh = qm; h.visibility_range_end = 240; n.add_child(h); add_child(n); clous_n[i] = n
func _clous_(dt: float) -> void:
	for i in clous_n:
		var n: Node3D = clous_n[i]; if not n.visible: continue
		n.rotation.y += dt * 1.6; var d := n.global_position.distance_to(joueur.centre())
		if d < 11: n.global_position = n.global_position.move_toward(joueur.centre(), dt * 16)
		if d < 1.6: n.visible = false; Etat.clous.append(i); Etat.gagner(60); Son.joue("capture", -4, 1.4); hud.bandeau("CLOU %d / %d" % [Etat.clous.size(), CLOUS.size()], "Masse maximale + 4 %"); FX.gerbe("etincelles", n.global_position, 1.2); Etat.sauver()

# ---------- Qualité ----------
func qualite() -> void:
	var q: int = Etat.opt["qualite"]; get_viewport().scaling_3d_scale = [0.62, 0.8, 1.0][q]; monde.soleil.directional_shadow_max_distance = [55.0, 100.0, 150.0][q]; monde.env.glow_enabled = q > 0; get_viewport().msaa_3d = Viewport.MSAA_2X if q == 2 else Viewport.MSAA_DISABLED; get_viewport().mesh_lod_threshold = [5.0, 3.0, 1.5][q]; get_viewport().positional_shadow_atlas_size = 0; monde.env.adjustment_brightness = Etat.opt["lumiere"]
	_detail()
## Densité de l'herbe et portée des ornements : selon le réglage, puis selon ce que l'appareil supporte.
var _det := 1.0
func _detail() -> void:
	var q: int = Etat.opt["qualite"]
	for o in get_tree().get_nodes_in_group("ornements"): o.visibility_range_end = [48.0, 72.0, 105.0][q] * (0.4 + 0.6 * _det) + 14.0
	monde.brins.multimesh.visible_instance_count = int(monde.brins.multimesh.instance_count * [0.38, 0.60, 1.0][q] * _det); monde.gazon.multimesh.visible_instance_count = int(monde.gazon.multimesh.instance_count * [0.42, 0.65, 1.0][q] * _det)
## Baisse la résolution 3D si l'appareil peine, la remonte s'il respire.
func _adapter(dt: float) -> void:
	if fige_qualite: return
	_qt += dt; _qn += 1; if _qt < 3.0: return
	var f := _qn / _qt; _qt = 0; _qn = 0; var s := get_viewport().scaling_3d_scale; var mx: float = [0.62, 0.8, 1.0][Etat.opt["qualite"]]
	if f < 27:
		if s < 0.66 and _det > 0.35: _det = maxf(0.35, _det - 0.2); _detail()
		s = maxf(0.45, s - 0.08)
	elif f > 52:
		if s >= mx and _det < 1.0: _det = minf(1.0, _det + 0.1); _detail()
		s = minf(mx, s + 0.04)
	get_viewport().scaling_3d_scale = s
func quitter_vers_titre() -> void: Etat.sauver(); get_tree().paused = false; Engine.time_scale = 1; titre()
func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_GO_BACK_REQUEST and hud: hud.retour()
	if w == NOTIFICATION_APPLICATION_PAUSED and en_jeu: Etat.sauver(); hud.pause(true)
