extends Node3D
const Corps := preload("res://scripts/poule_corps.gd")
## La ferme en vie : monde, heure, bêtes, gestes de la joueuse, transformation. Le récit (recit.gd) mène l’histoire.
signal vide                           # retour au titre demandé
const Matieres = preload("res://scripts/matieres.gd")
const COLLEGUES := [["Rousse", "rousse", 1], ["Duchesse", "blanche", 0], ["Griffue", "noire", 2], ["Margot", "sussex", 3], ["Ficelle", "coucou", 4], ["Bulle", "fauve", 5]]
signal fin_atteinte
var monde: Node3D
var ciel: Node3D
var joueuse: CharacterBody3D
var vue: Camera3D
var hud: CanvasLayer
var fx: Node3D
var recit: Node
var poules: Array = []                # collègues adultes ; [0] est la mère
var poussins: Array = []
var renards: Array = []
var fermier: Node3D
var robot := false
var pret := false
var progres := 0.0
var en_jeu := false
var coule := false                    # le temps passe tout seul
var contexte := {}                    # {icone, texte, tenir (s), fait: Callable, ou: Vector3, r}
var tenu := 0.0
var _tient := false
var crainte := 0.0                    # peur qu’on inspire
var gloutonne := false                # la gueule répond au bouton
var graines: Array = []               # graines noires du monde libre : {n, p}
var _vers: Array = []                 # [noeud, point]
var _cible = null                     # ver ou grain visé par le bec
var _sauve := 0.0
var _mes := Vector2(-3.0, 0.0)
var _plafond := 2; var _bons := 0; var ips := 0.0
var _cpt := Vector2.ZERO
var qualite := 2
var devore_en_cours := false
# --- Les mondes : la ferme reste en mémoire, la ville et le cosmos se chargent quand on y va.
var ici := "ferme"                    # ferme, ville, terre, espace, vide
var ville: Node3D
var cosmos: Node3D
var chantier: Node                    # règles de la géante (ville.gd du jeu) : reçoit les boutons
var _dernier_sol := Vector3.ZERO
var _coup := 0.0
var heure: float:
	get: return Etat.partie["heure"]
	set(v): Etat.partie["heure"] = fposmod(v, 24.0); if ciel: ciel.heure = Etat.partie["heure"]

func construit() -> void:
	fx = preload("res://scripts/fx.gd").new(); add_child(fx)
	ciel = load("res://monde/ciel.gd").new(); add_child(ciel); ciel.heure = 6.2
	monde = load("res://monde/monde.gd").new(); monde.process_priority = 100; add_child(monde)      # après la caméra : le sol se découpe sur son regard
	while not monde.pret: progres = .78 * monde.progres; await get_tree().process_frame
	vue = preload("res://scripts/vue.gd").new(); vue.jeu = self; add_child(vue); vue.current = true
	joueuse = preload("res://scripts/joueuse.gd").new(); joueuse.jeu = self; add_child(joueuse); joueuse.gratte.connect(_apres_gratte); joueuse.picore.connect(_apres_pic)
	hud = preload("res://scripts/hud.gd").new(); hud.jeu = self; add_child(hud); hud.visible = false; progres = .84; await get_tree().process_frame
	for c in COLLEGUES: var p = preload("res://scripts/collegue.gd").new(); p.jeu = self; p.nom = c[0]; p.robe = c[1]; p.rang = c[2]; add_child(p); poules.append(p); progres += .015; await get_tree().process_frame
	for i in 3: var p = preload("res://scripts/collegue.gd").new(); p.jeu = self; p.modele = "poussin"; p.robe = "poussin"; p.rang = i; add_child(p); poussins.append(p); await get_tree().process_frame
	fermier = preload("res://scripts/fermier.gd").new(); fermier.jeu = self; add_child(fermier); await get_tree().process_frame
	regle_qualite(); Etat.change.connect(regle_qualite); _precharge(); await get_tree().process_frame; progres = 1.0; pret = true; range_tout()

## Fait compiler les matières rares pendant le chargement, pas en pleine scène.
func _precharge() -> void:
	joueuse.devient("poule"); joueuse.place(Vector3(0, hauteur_sol(Vector3(0, 0, 6)) + .1, 6)); joueuse.machoire = .5; await get_tree().create_timer(.25).timeout; joueuse.machoire = 0.0

func regle_qualite() -> void:
	var q := int(Etat.reglages["qualite"]); qualite = q if q >= 0 else clampi(int(Etat.reglages["niveau"]), 0, 2); _plafond = 2; _bons = 0; _applique(); _mes = Vector2(-3.0, 0.0); ciel.luminosite = Etat.reglages["lumiere"]
func _note_niveau() -> void: Etat.reglages["niveau"] = float(qualite); _applique(); Etat._ecrit(Etat.REGLAGES, Etat.reglages)
func _applique() -> void:
	Corps.portee = [2.4, 3.4, 4.5, 8.0][qualite]
	for p in poules + poussins: p.corps.regle_portee()
	monde.qualite(qualite); ciel.qualite(qualite); if ville: ville.qualite(qualite)
	if cosmos: cosmos.qualite(qualite)
	var v := get_viewport(); v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X][qualite]; v.scaling_3d_scale = [.62, .75, .9, 1.0][qualite]

## Change de monde derrière un écran noir. L’attente s’affiche avec une phrase du lore.
func va_au(n: String) -> void:
	if ici == n and (n == "ferme" or (n == "ville" and ville) or (n != "ville" and cosmos)): return
	for x in [ville, cosmos]:
		if x and is_instance_valid(x): x.queue_free()
	ville = null; cosmos = null; ici = n
	for x in [monde, ciel]:
		if n == "ferme" and x.get_parent() == null: add_child(x)
	if n != "ferme" and monde.get_parent(): remove_child(monde)
	if n != "ferme":      # la basse-cour ne suit pas : sans la ferme, elle tomberait dans le vide
		cache(fermier); for p in poules + poussins: cache(p)
		for r in renards: if is_instance_valid(r): r.queue_free()
		renards.clear()
	if n in ["terre", "espace", "vide"] and ciel.get_parent(): remove_child(ciel)
	elif n == "ville" and ciel.get_parent() == null: add_child(ciel)
	await get_tree().process_frame
	if n == "ferme": return
	var x: Node3D = load("res://ville/ville.gd" if n == "ville" else "res://cosmos/%s.gd" % n).new()
	if n == "ville": ville = x; x.cible = joueuse
	else: cosmos = x
	hud._lore += 1; hud.charge = 0.0; await get_tree().process_frame; await get_tree().process_frame; add_child(x)
	while not x.pret: hud.charge = x.progres; await get_tree().process_frame
	x.qualite(qualite); hud.charge = 1.0; await get_tree().create_timer(.2, true, false, true).timeout; hud.charge = -1.0

# --- Repères
func lieu(n: String) -> Vector3: return monde.lieu(n) if ici == "ferme" else ville.lieu(n)
func hauteur_sol(p: Vector3, marge := 1.3) -> float:
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * marge, p - Vector3.UP * (marge + .6), 1)); return r.position.y if r else haut(p.x, p.z)
func pose(p: Vector3, marge := 1.3) -> Vector3: return Vector3(p.x, hauteur_sol(p, marge), p.z)
func au_sol(p: Vector3) -> Vector3: return Vector3(p.x, haut(p.x, p.z), p.z)
func sol_nom(p: Vector3) -> String: return monde.sol(p.x, p.z) if ici == "ferme" else (ville.sol(p.x, p.z) if ici == "ville" and ville and ville.pret else "")
func haut(x: float, z: float) -> float: return monde.hauteur(x, z) if ici == "ferme" else (ville.hauteur(x, z) if ici == "ville" and ville and ville.pret else -1e6)
func repli() -> Vector3: return lieu("mangeoire") if ici == "ferme" else (au_sol(Vector3(_dernier_sol.x, 0, _dernier_sol.z)) if ici == "ville" else Vector3.ZERO)
func sain(p: Node3D) -> void: if p.visible and not p.libre and p != joueuse: p.descend(pose(p.global_position), p.cap)
func couleur(r: String) -> Color: return (Matieres.ROBES[r]["corps"] as Color).lightened(.25)
func nuit() -> float: return clampf(maxf((heure - 20.6) / 1.2, (5.9 - heure) / .9), 0, 1)
func menace() -> Vector3:
	for r in renards: if is_instance_valid(r) and not r.avale: return r.global_position
	return joueuse.global_position
func pause(t: float) -> void: await get_tree().create_timer(t, false).timeout
func va_heure(h: float, t: float) -> void: var d := fposmod(h - heure, 24.0); var a := heure; await create_tween().tween_method(func(x: float): heure = a + d * x, 0.0, 1.0, t).set_trans(Tween.TRANS_SINE).finished

# --- Mise en place
func range_tout() -> void:
	for p in poules + poussins: cache(p)
	cache(fermier); for r in renards: if is_instance_valid(r): r.queue_free()
	renards.clear(); fx.vide(); contexte = {}; tenu = 0.0; _tient = false; for v in _vers: v[0].queue_free()
	_vers.clear(); joueuse.ailes = 0.0; joueuse.pose_toi(); joueuse.lache(); joueuse.machoire = 0.0; joueuse.lente = 1.0; joueuse.bloquee = false; Engine.time_scale = 1.0; devore_en_cours = false; hud.but = null; hud.objectif(""); hud.avance = 0.0; hud.vu = 0.0; hud.chrono = ""; hud.geante = false; hud._choix = []; hud.charge = -1.0; chantier = null; if vue: vue.recul = 1.25
	hud.tais(); hud.range_carton(); hud.bandes = false; coule = false; monde.trou_ouvert(false); monde.ouvre("trappe", true); monde.ouvre("porte", false); monde.fenetres(false); for g in graines: g.n.queue_free()
	graines.clear(); if ciel: ciel.rouge = 0.0
func cache(a: Node3D) -> void: a.visible = false; a.libre = false; a.process_mode = Node.PROCESS_MODE_DISABLED; a.stop(); a.collision_layer = 0
func montre(a: Node3D, p: Vector3, c := 0.0) -> void:
	a.process_mode = Node.PROCESS_MODE_INHERIT; a.visible = true; a.collision_layer = 4; a.libre = true; a.place(p, c)
	if a.has_method("descend"): a.descend(p, c); a.dirigee = false; a.suit = null
## Les collègues encore là, dehors, réparties dans la cour.
func troupeau(dehors := true) -> Array:
	var l := []
	for i in poules.size():
		var p = poules[i]; if p.nom in Etat.partie["vu"].get("partis", []): cache(p); continue
		l.append(p)
		if dehors: montre(p, pose(Vector3(-7.0 + i * 2.7, 0, 5.0 + 2.6 * sin(i * 2.4))), i * 1.3)
		else: montre(p, perchoir(i + 1), 0.0); p.perche(perchoir(i + 1), PI)
	return l
func perchoir(i: int) -> Vector3:
	var l = monde.LIEUX.get("perchoir"); if l is Array: return l[i % l.size()]
	return lieu("perchoir") + Vector3(-1.2 + i * .42, 0, 0)
func parti(nom: String) -> void:
	var l: Array = Etat.partie["vu"].get("partis", [])
	if not nom in l: l.append(nom)
	Etat.partie["vu"]["partis"] = l
func renard(p: Vector3, c := 0.0) -> Node3D:
	var r = preload("res://scripts/renard.gd").new(); r.jeu = self; add_child(r); r.place(p, c); r.maison = p; renards.append(r); return r
## Ce qu’elle devient : plumage qui noircit, yeux, taille.
func aspect() -> void:
	if joueuse.corps == null or joueuse.age == "poussin": crainte = 0.0; return
	var n: int = int(Etat.partie["devores"]) + int(Etat.partie["graines"]); var t := clampf(n / 7.0, 0, 1); crainte = clampf(n * .3, 0, 1); var a: Dictionary = Matieres.ROBES["rousse"]; var b: Dictionary = Matieres.ROBES["monstre"]
	for k in ["corps", "poitrail", "camail", "aile", "queue", "lisere"]: joueuse.corps.mats[0].set_shader_parameter(k, (a[k] as Color).lerp(b[k], t))
	joueuse.corps.mats[0].set_shader_parameter("irise", lerpf(.5, 1.2, t)); joueuse.corps.mats[0].set_shader_parameter("braise", .0 if n < 4 else (t - .4) * .8)
	if n > 0: joueuse.corps.mats[1].set_shader_parameter("iris", Color(.004, .002, .003)); joueuse.corps.mats[1].set_shader_parameter("lueur", Color(1.0, .05, .02)); joueuse.corps.mats[1].set_shader_parameter("lueur_force", 1.2 * nuit() + .35 * t)
	joueuse.taille(1.0 + .55 * t)

# --- Gestes
func action_tient(icone: String, texte: String, duree: float, fait: Callable, ou = null, r := 1.0) -> void: contexte = {"icone": icone, "texte": texte, "tenir": duree, "fait": fait, "ou": ou, "r": r}; tenu = 0.0
func a_portee() -> bool: return not contexte.is_empty() and (contexte.ou == null or Vector2(contexte.ou.x - joueuse.global_position.x, contexte.ou.z - joueuse.global_position.z).length() < contexte.r)
## Par où passer pour aller en p : la brèche ou le portail quand la clôture est entre les deux.
const ENCLOS := Rect2(-13, -10, 26, 20)
func passage(p: Vector3) -> Vector3:
	var o: Vector3 = joueuse.global_position; var dedans := ENCLOS.has_point(Vector2(o.x, o.z))
	if dedans == ENCLOS.has_point(Vector2(p.x, p.z)): return p
	var mieux := p; var long := 1e9
	for n in ["trou", "portail"]:
		if not monde.ouvert.get(n, false): continue
		var q: Vector3 = lieu(n); var dehors: Vector3 = Vector3(0, 0, -1) if n == "trou" else Vector3(1, 0, 0); var l := o.distance_to(q) + q.distance_to(p)
		if l < long: long = l; mieux = au_sol(q + dehors * (.9 if dedans else -.9)) if absf((o - q).dot(dehors)) < 1.3 and (o - q - dehors * (o - q).dot(dehors)).length() < .5 else au_sol(q - dehors * (.9 if dedans else -.9))
	return mieux
## Rien de solide entre deux points (mur, clôture).
func libre(a: Vector3, b: Vector3) -> bool: return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()
func proie_proche(d := 2.4) -> Node3D:
	var m: Node3D = null
	for r in renards: if is_instance_valid(r) and not r.avale and r.visible: var k: float = r.plat(joueuse.global_position); if k < d * maxf(1.0, joueuse.ech) and libre(joueuse.global_position + Vector3.UP * .3, r.global_position + Vector3.UP * .3): d = k; m = r
	return m
func presse(n: String) -> void:
	if joueuse.bloquee or devore_en_cours: return
	if chantier and not (n == "action" and a_portee()): chantier.presse(n); return
	if n == "action":
		if a_portee():
			if contexte.tenir > 0.0:
				_tient = true; if contexte.has("pose"): joueuse.fait(contexte.pose, 60.0)
			else: contexte.fait.call()
			return
		if gloutonne:
			var r := proie_proche()
			if r: devore(r); return
		pic()
	elif n == "gratte":
		if joueuse.geste == "" and joueuse.is_on_floor(): joueuse.fait("gratte", 1.05)
	elif n == "cri": crie()
func relache(n: String) -> void:
	if n != "action" or not _tient: return
	_tient = false; if tenu < .6 and contexte.get("tenir", 0.0) > .6: hud.dit("", "Reste appuyé.")
	if contexte.has("pose"): joueuse.lache()
func crie() -> void:
	if joueuse.age == "poussin": Son.joue("pepie", joueuse.global_position, -2.0); joueuse.corps.crie(.25); return
	joueuse.corps.crie(.5)
	if crainte > .55: Son.joue("rugit", joueuse.global_position, -2.0); vue.secoue(.5); joueuse.corps.crie(1.0); _effraie()
	else: Son.joue("gloussement", joueuse.global_position, 0.0); _reponses()
func _effraie() -> void:
	for p in poules: if p.visible and p.libre and p.plat(joueuse.global_position) < 7.0: p.panique(joueuse.global_position, 2.5)
func _reponses() -> void:
	for p in poules: if p.visible and p.libre and not p.dirigee and randf() < .35: p._voix = randf_range(.4, 1.4)
func pic() -> void:
	if joueuse.geste != "" or not joueuse.is_on_floor(): return
	var b: Vector3 = joueuse.point_bec(); _cible = null; var d: float = .55 * joueuse.ech + .1
	for v in _vers: if Vector2(v[1].x - b.x, v[1].z - b.z).length() < d: d = Vector2(v[1].x - b.x, v[1].z - b.z).length(); _cible = v[1]
	if _cible == null: var i: int = fx.proche(b, d); if i >= 0: _cible = fx.grains[i]
	joueuse.fait("picore", .52, _cible)
func _apres_pic(p: Vector3) -> void:
	for v in _vers.duplicate():
		if Vector2(v[1].x - p.x, v[1].z - p.z).length() < .12 * joueuse.ech + .05: _vers.erase(v); v[0].queue_free(); _nourrit(.12, "ver"); return
	var i: int = fx.proche(p, .10 * joueuse.ech + .05); if i >= 0: fx.mange(i); _nourrit(.025, "grain")
func _nourrit(q: float, quoi: String) -> void:
	Son.joue("avale", joueuse.global_position, -10.0); if Etat.reglages["vibre"]: Input.vibrate_handheld(10)
	Etat.partie["grains"] += 1; if gloutonne: q *= .15
	Etat.partie["faim"] = minf(1.0, Etat.partie["faim"] + q); if recit: recit.mange.emit(quoi)
func _apres_gratte(p: Vector3) -> void:
	if recit: recit.gratte.emit(p)
	if sol_nom(p) == "eau": return
	if randf() < .45 and _vers.size() < 6: pond_ver(p)
	elif randf() < .5: fx.seme(p, 3, .08, func(q): return hauteur_sol(q, .3))
func pond_ver(p: Vector3) -> void:
	var v := Accessoires.ver(); add_child(v); var q := p + Vector3(randf_range(-.05, .05), 0, randf_range(-.05, .05)); q.y = hauteur_sol(q, .3); v.global_position = q; v.rotation.y = randf() * TAU; _vers.append([v, q])

# --- La gueule
## Plan de profil sur la gueule : on prend le côté le plus dégagé, au ras du sol, avec un contre-jour.
func plan_gueule(r: Node3D) -> Array:
	var a: Vector3 = joueuse.global_position; var f: Vector3 = r.global_position - a; f.y = 0.0; f = f.normalized() if f.length() > .05 else -joueuse.global_basis.z
	var ec: float = clampf(Vector2(r.global_position.x - a.x, r.global_position.z - a.z).length(), .6, 2.6); var m: Vector3 = a + f * ec * .52 + Vector3.UP * .38; var e := get_world_3d().direct_space_state; var choix := Vector3.ZERO; var mieux := -1.0; var large := 0.0; var recul: float = 1.35 + ec * .55
	for g in [78.0, -78.0, 108.0, -108.0, 50.0, -50.0, 140.0, -140.0]:
		var d: Vector3 = f.rotated(Vector3.UP, deg_to_rad(g)); var q := PhysicsRayQueryParameters3D.create(m, m + d * (recul + .15) + Vector3.DOWN * .12, 1); var t := e.intersect_ray(q)
		var l: float = recul if t.is_empty() else m.distance_to(t.position) - .15
		var o: Vector3 = m + d * l * .8; var note: float = l + (1.0 if libre(o, a + Vector3.UP * .3) else 0.0) + (1.0 if libre(o, r.global_position + Vector3.UP * .3) else 0.0)
		if note > mieux + .05: mieux = note; large = l; choix = d
	mieux = maxf(large, .7); hud.relache_tout(); hud.bandes = true; vue.plan(m + choix * mieux + Vector3.DOWN * .16, m + choix * mieux * .80 + Vector3.DOWN * .20, m, 1.9, 46.0 if mieux > 1.2 else 64.0)
	var nuit: float = 1.0 - smoothstep(5.8, 7.5, heure) * (1.0 - smoothstep(18.8, 20.8, heure)); var lum: Array = []
	for x in [[m - choix * 1.1 + Vector3.UP * .75, Color(.55, .70, 1.0), .5 + 2.6 * nuit, 3.2], [m + choix * 1.0 + Vector3.UP * .5 + f * .4, Color(1.0, .80, .62), .15 + .75 * nuit, 2.6]]:
		var o := OmniLight3D.new(); o.light_color = x[1]; o.light_energy = 0.0; o.omni_range = x[3]; o.shadow_enabled = false; add_child(o); o.global_position = x[0]; lum.append(o); create_tween().set_ignore_time_scale().tween_property(o, "light_energy", x[2], .25)
	return lum
func devore(r: Node3D) -> void:
	if devore_en_cours: return
	devore_en_cours = true; joueuse.bloquee = true; joueuse.lache(); r.stop(); r.dirige = true; r.libre = false; joueuse.cap = atan2(-(r.global_position.x - joueuse.global_position.x), -(r.global_position.z - joueuse.global_position.z)); var j := joueuse
	r.lache(); r.corps.etat = "peur"; Engine.time_scale = .30; Son.etouffe(.8); joueuse.corps.regard = r.global_position + Vector3.UP * .3; var lum := plan_gueule(r); await get_tree().create_timer(.5, true, false, true).timeout
	Son.joue("machoire_ouvre", j.global_position, 3.0); vue.secoue(1.0); if Etat.reglages["vibre"]: Input.vibrate_handheld(420)
	j.corps.gueule_ouvre = 1.15; var w := create_tween().set_ignore_time_scale(); w.tween_property(j, "machoire", 1.18, .13).set_ease(Tween.EASE_OUT); w.tween_property(j, "machoire", 1.0, .12); fx.plumes(j.tete(), couleur("rousse"), .8); await w.finished
	await get_tree().create_timer(.35, true, false, true).timeout; Engine.time_scale = 1.0; Son.etouffe(0.0); r.corps.etat = "cri"; Son.joue("renard_cri", r.global_position, 3.0); r.avale = true; Son.joue("devore", j.global_position, 2.0)
	var d := r.global_position; w = create_tween(); w.tween_method(func(x: float): var g: Vector3 = j.gorge(); r.corps.aspire = g; r.corps.mange(x); r.global_position = d.lerp(Vector3(g.x, d.y, g.z) - (g - d).normalized() * .35, minf(1.0, x * 1.2)), 0.0, 1.0, 1.05).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); await pause(.55); fx.sang(j.gorge(), -j.global_basis.z); await w.finished
	j.corps.gueule_ouvre = 0.0; Son.joue("machoire_claque", j.global_position, 4.0); vue.secoue(.9); if Etat.reglages["vibre"]: Input.vibrate_handheld(160)
	fx.plumes(j.gorge(), Color(.75, .33, .12), .8); fx.sang(j.gorge()); r.visible = false; renards.erase(r); r.queue_free(); Etat.partie["devores"] += 1; Etat.partie["faim"] = 1.0; await pause(.5); Son.joue("avale", j.global_position, 2.0, .7)
	w = create_tween(); w.tween_property(j, "machoire", 0.0, .38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN); await w.finished; j.corps.gueule_ouvre = 1.0; aspect(); Son.joue("secoue", j.global_position); j.corps.regard = null; j.corps.crie(.2); await pause(.4); Son.joue("gloussement", j.global_position); devore_en_cours = false; j.bloquee = false; hud.bandes = false; vue.rend()
	for o in lum: var tl := create_tween(); tl.tween_property(o, "light_energy", 0.0, .6); tl.tween_callback(o.queue_free)
	if recit: recit.devoree.emit()

# --- Boucle
func _process(dt: float) -> void:
	if not pret or not en_jeu: return
	if coule: heure += dt / 38.0       # un jour en 15 minutes
	hud.faim = Etat.partie["faim"]; hud.forme = Etat.partie["forme"]
	if coule: Etat.partie["faim"] = maxf(0.0, Etat.partie["faim"] - dt * .0011); Etat.partie["forme"] = clampf(Etat.partie["forme"] + dt * (-.012 if joueuse._v() > 1.5 else .02), 0.0 if Etat.partie["faim"] > .05 else 0.0, 1.0); joueuse.lente = 1.0 if Etat.partie["forme"] > .05 and Etat.partie["faim"] > .02 else .7
	# Bouton d’action selon ce qu’on peut faire
	var p := a_portee(); var r: Node3D = proie_proche() if gloutonne and not devore_en_cours else null
	if p: hud.bouton("action", contexte.icone, contexte.texte)
	elif r: if hud._boutons.action.icone != "machoire": hud.pulse("action"); Son.joue("coeur", null, -6.0)
	if not p and r: hud.bouton("action", "machoire", "Dévorer")
	elif not p and chantier: hud.bouton("action", chantier.icone, chantier.mot)
	elif not p and not r: hud.bouton("action", "bec", "Picorer", not joueuse.en_vol)
	if _tient and p:
		tenu += dt; hud.avance = tenu / contexte.tenir
		if tenu >= contexte.tenir: _tient = false; hud.avance = 0.0; joueuse.lache(); var f: Callable = contexte.fait; contexte = {}; f.call()
	elif not contexte.is_empty() and contexte.tenir > 0.0: tenu = maxf(0.0, tenu - dt * .5); hud.avance = tenu / contexte.tenir; _tient = false
	_cpt += Vector2(dt / maxf(Engine.time_scale, .01), 1.0)
	if _cpt.x > .5: ips = _cpt.y / _cpt.x; _cpt = Vector2.ZERO
	# Qualité automatique : elle part du dernier niveau tenu, descend dès que ça rame, remonte après 20 s fluides, et ne retente pas un niveau raté.
	if int(Etat.reglages["qualite"]) < 0 and not robot:
		_mes.x += dt; if _mes.x > 0.0: _mes.y += 1.0
		if _mes.x > 5.0:
			var m := _mes.y / _mes.x; _mes = Vector2(-1.5, 0); _bons = _bons + 1 if m > 55.0 else 0
			if m < 36.0 and qualite > 0: qualite -= 1; _plafond = qualite; _note_niveau()
			elif _bons >= 4 and qualite < _plafond: qualite += 1; _bons = 0; _note_niveau()
	if ici == "ferme": monde.marcheur(joueuse.global_position)
	if joueuse.is_on_floor(): _dernier_sol = joueuse.global_position
	fermier.Human.focus = joueuse
	_sauve += dt; if _sauve > 20.0 and recit and recit.libre: _sauve = 0.0; sauve()
func sauve() -> void: var p := joueuse.global_position; Etat.partie["pos"] = [p.x, p.y, p.z]; Etat.sauve()

func commence() -> void:
	_quitte()
	if ici != "ferme": await va_au("ferme")
	range_tout(); en_jeu = true; hud.visible = true; hud.actif = true; recit = preload("res://scripts/recit_suite.gd").new(); recit.jeu = self; add_child(recit); recit.lance()
func _quitte() -> void:
	if recit == null: return
	for n in recit._n: if is_instance_valid(n) and n.get_parent(): n.get_parent().remove_child(n)
	recit.queue_free(); recit = null
func arrete() -> void:
	en_jeu = false; _quitte()
	hud.relache_tout(); hud.actif = false; hud.visible = false; if ici != "ferme": va_au("ferme")
	range_tout(); Son.filtre(0.0); Son.etouffe(0.0)
