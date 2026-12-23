extends Node
## Joue le jeu entier tout seul, de l'évasion au règne libre. Sans affichage : godot --headless tests/robot.tscn -- [vitesse] [étape] [limite s]
var j: Jeu
var t := 0.0
var morts := 0
var _e := 0.0
var _log := {}
var _film := true
var _cote := 1.0
var _bl := 0.0
var _det := 0.0
var _pp := Vector3.ZERO
var lim := 1500.0
var usages := {}
var _duel := ""
var _td := 0.0
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var v := float(a[0]) if a.size() > 0 else 4.0; Etat.sauver_actif = false; Etat.nouveau(); lim = float(a[2]) if a.size() > 2 else 1500.0
	match int(a[1]) if a.size() > 1 else 0:
		1: Etat.etape = 1
		2: Etat.etape = 2; Etat.gagner(400)
		3: Etat.etape = 3; Etat.gagner(8800); Etat.regions = Monde.REGIONS.keys(); Etat.heros = Jeu.ZEN.duplicate()
	Engine.max_physics_steps_per_frame = 24; j = load("res://main.tscn").instantiate(); get_tree().root.add_child.call_deferred(j); await get_tree().create_timer(0.3).timeout; j.joueur.mort.connect(func(): morts += 1; print("%6.0f s  mort n° %d (étape %d, niveau %d)" % [t, morts, Etat.etape, Etat.niveau])); j._ech = v; Engine.time_scale = v; j.jouer(false)
func note(k: String) -> void: if not _log.has(k): _log[k] = t; print("%6.0f s  %-34s niveau %d  xp %d" % [t, k, Etat.niveau, Etat.xp])
func use(n: String) -> void: usages[n] = usages.get(n, 0) + 1
func _physics_process(dt: float) -> void:
	if j == null or j.joueur == null or j.hud == null: return
	t += dt; j.hud.passer = j.hud._bv; var jo := j.joueur; _e -= dt
	for k in Etat.regions: note("région " + k)
	for k in Etat.heros: note("héros " + k)
	note("étape %d" % Etat.etape); if j.boss.size() == 4: note("zénith complet")
	if j._tour: note("tour de Vael")
	var nb := ""; for h in j.boss: if is_instance_valid(h) and h.vivant and h.actif: nb = "zénith" if j.boss.size() == 4 else h.genre
	if nb != _duel: if _duel != "": print("%6.0f s  duel %s : %.0f s" % [t, _duel, t - _td])
	if nb != _duel: _duel = nb; _td = t
	if Etat.etape == 4 and j.libre and j.en_jeu: _finir(true); return
	if t > lim: _finir(false); return
	if int(t / 60) != int((t - dt) / 60): print("        . %4.0f s  %s  pos %s  objectif à %s  pv %d  hostiles %d  alerte %d" % [t, j.hud._obj, jo.global_position.round(), j.objectif_pos.round() if j.objectif_pos != Vector3.INF else "-", jo.pv, j._hostiles(), j.alerte])
	if not j.en_jeu or not jo.actif or jo.pv <= 0: jo.dep = Vector2.ZERO; return
	var but = null; var dm := 1e9
	for h in j.boss: if is_instance_valid(h) and h.vivant and h.centre().distance_to(jo.centre()) < dm: dm = h.centre().distance_to(jo.centre()); but = h
	if but == null: for c in j.cibles: if is_instance_valid(c) and c.vivant and c.hostile and not (c is Structure and c.genre == "relais" and c.centre().distance_to(jo.centre()) > 190): var d: float = c.centre().distance_to(jo.centre()) * (0.6 if c is Structure else 1.0); if d < dm and d < 90: dm = d; but = c
	if int(t / 20) != int((t - dt) / 20) and Etat.etape == 1: print("   cible ", but.nom_() if but and but.has_method("nom_") else but, " à ", dm, " pv ", but.pv if but else 0, " pos ", jo.global_position.round(), " tenus ", jo.tenus.map(func(e): return e.genre), " vise ", jo.cible)
	var p: Vector3 = but.centre() if but else j.objectif_pos
	if j._tour: p = Vector3(Monde.TOUR.x, 60, Monde.TOUR.y)
	if p == Vector3.INF: p = jo.centre() + Vector3(5, 0, 5)
	var v := p - jo.cam.global_position; jo.lacet = rotate_toward(jo.lacet, atan2(-v.x, -v.z), dt * 5); jo.tangage = rotate_toward(jo.tangage, clampf(atan2(v.y, Vector2(v.x, v.z).length()), -1.1, 1.0), dt * 4)
	var d := (p - jo.centre()).length(); var libre_ := j.objectif_pos != Vector3.INF and but == null; if Etat.a("vol") and not jo.vol and Etat.etape >= 1 and (Etat.etape > 1 or j.hud._sur == "vol"): jo.sauter(); use("vol")
	var y := jo.global_position.y - j.monde.h(jo.global_position.x, jo.global_position.z)
	if but: jo.dep = Vector2(0.7 * _cote, 0.9 if d > 32 else (-0.8 if d < 13 else 0.0))
	else: jo.dep = Vector2(_cote if _det > 0 else 0.0, 1.0 if d > 6 and _det <= 0 else -0.3 if _det > 0 else 0.0)
	if Etat.etape == 1 and not jo.vol: # à pied dans le camp : passer par la cour
		var g := jo.global_position; var but2 := Vector3(p.x, g.y, p.z); if g.z < -553 and p.x > -505: but2 = Vector3(-512, g.y, -545) if g.x > -511 or g.z > -575 or true else but2
		if g.x > -509 and g.z < -553: but2 = Vector3(-512, g.y, g.z)
		if g.distance_to(but2) > 7 and d > 22: var w := (but2 - g).rotated(Vector3.UP, -jo.lacet).normalized(); jo.dep = Vector2(w.x, -w.z)
	_det -= dt
	if j._tour: jo.dep = Vector2(0, 1 if d > 110 else -0.5)
	jo.monte = 0.0 if not jo.vol else (1.0 if y < (10 if but else 45) else (-0.4 if y > 60 else 0.0)); jo.tient_eclats = jo.cible != null and jo.flux > 12
	_bl += dt
	if _bl > 1.2:
		_bl = 0
		if jo.global_position.distance_to(_pp) < 1.5 and jo.dep.length() > 0.5: _cote = -_cote; _det = randf_range(1.2, 3.5); jo.monte = 1; if not jo.vol: jo.sauter()
		_pp = jo.global_position; if randf() < 0.25: _cote = -_cote
	var ray := false; for h in j.boss: if is_instance_valid(h) and h.etat in ["rayon", "prepare"]: ray = true
	jo.veut_bouclier = (ray or j.tirs.l.any(func(q): return q["camp"] == 1 and q["p"].distance_to(jo.centre()) < 14)) and jo.flux > 15
	if _e > 0: return
	_e = 0.7; var pr := j.proches(jo.centre(), 14).size()
	if j._tour or (Etat.a("meteore") and but and d > 45 and jo.pret("meteore")): jo.meteore(); use("meteore"); return
	if pr >= 2 and Etat.a("onde") and jo.pret("onde"): jo.onde(); use("onde"); return
	if but and Etat.a("tempete") and jo.pret("tempete") and pr > 0: jo.lancer_tempete(); use("tempete"); return
	if but and Etat.a("arrache") and jo.pret("arrache") and jo.bat == null and randf() < 0.3: jo.arrachement(); use("arrache"); return
	if but and Etat.a("broyer") and jo.pret("broyer") and but is Engin: jo.broyer(); use("broyer"); return
	if but and Etat.a("fil") and jo.pret("fil") and d < 60 and jo._user("fil"): jo.tracer_monde(PackedVector3Array([jo.centre().lerp(p, 0.5) + Vector3.UP * 3, p])); use("fil"); return
	if but and not jo.tenus.is_empty() and randf() < 0.55: jo.lancer(); use("lancer"); return
	if but and randf() < 0.75: jo.emprise(); use("emprise")
	elif randf() < 0.2: jo.dash(); use("dash")
func _finir(ok: bool) -> void:
	print("RÉSULTAT ", "TERMINÉ" if ok else "ÉCHEC (étape %d, objectif %s, pos %s)" % [Etat.etape, j.hud._obj, j.joueur.global_position], "  temps %d s, morts %d, niveau %d, pouvoirs %s, bilan %s" % [int(t), morts, Etat.niveau, usages, Etat.bilan]); print("noeuds ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " orphelins ", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)); get_tree().quit(0 if ok else 1); set_physics_process(false)
