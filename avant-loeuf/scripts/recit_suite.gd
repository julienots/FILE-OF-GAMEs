extends "res://scripts/recit.gd"
## Chapitres 4 à 8 : le fermier, l’envol, la ville, la Terre, la fin de tout. Voir docs/SUITE.md.
const LAMPES := [Vector3(8.6, 0, 7.6), Vector3(17.4, 0, .4), Vector3(25.2, 0, -15.0)]
var _vu := 0.0
var _rates := 0

# ================================================================ 4. Le fermier
func _nuit_ferme(p: Vector3, c: float) -> void:
	_adulte(p, c, 23.4); jeu.troupeau(false); jeu.aspect(); jeu.monde.ouvre("portail", true); jeu.monde.trou_ouvert(true); jeu.monde.fenetres(true); jeu.gloutonne = false
	for q in jeu.poules: if q.visible: q.dirigee = true
	Son.ambiance({"a_nuit": .9, "m_fermier": .6})
func _lampes(ok := true) -> Array:
	var l := []
	for i in LAMPES.size():
		var d := Accessoires.lampe_cour(jeu.au_sol(LAMPES[i]), i); jeu.add_child(d.n); _n.append(d.n); l.append(d); if not ok: _eteint(d, false)
	return l
func _eteint(d: Dictionary, bruit := true) -> void:
	d.ok = false; d.l.light_energy = 0.0; d.a.material_override.emission_enabled = false; d.a.material_override.albedo_color = Color(.12, .11, .10)
	if bruit: Son.joue("lampe_casse", d.p + Vector3.UP * 2.7, 2.0); jeu.fx.braise(d.p + Vector3(.5, 2.6, 0), .8)
## Ce que le fermier perçoit : sa lanterne, les lampes de la cour, le bruit. Plus il a tiré, moins il voit loin. Rend vrai quand il l’a reconnue.
func _guet(f: Node3D, lampes: Array) -> bool:
	var dt := get_process_delta_time(); var p: Vector3 = j.global_position + Vector3.UP * .3 * j.ech; var clair := 0.0; var d: float = f.plat(p); var m := 0.0; var fac := pow(.86, _rates)
	for l in lampes: if l.ok: clair = maxf(clair, 1.0 - smoothstep(2.6, 6.2, Vector2(p.x - l.p.x, p.z - l.p.z).length()))
	var devant: float = (-f.global_basis.z).dot(Vector3(p.x - f.global_position.x, 0, p.z - f.global_position.z).normalized())
	if f.voit(p, 9.0 * fac): m = 1.5 - .9 * d / 9.0
	elif clair > .15 and d < 17.0 * fac and devant > .25 and jeu.libre(f.global_position + Vector3.UP * 1.5, p): m = clair * (.75 - .02 * d)
	elif d < 3.0 * fac and j._v() > 1.5: m = .8
	_vu = clampf(_vu + (m * fac * dt if m > 0.0 else -.30 * dt), 0, 1); hud.vu = _vu; return _vu >= 1.0
func _tire(f: Node3D, retour: Vector3, c: float) -> void:
	_rates += 1; cinema(true); hud.but = null; tache = {}; jeu.contexte = {}; f.stop(); f.vers(j.global_position); f.porte(true, true); f.h.aiming = true; Son.joue("fusil_clic", f.global_position, 2.0)
	var d: Vector3 = (j.global_position - f.global_position).normalized(); vue.plan(f.global_position + Vector3.UP * 1.75 - d * .9 + Vector3(-d.z, 0, d.x) * .45, f.global_position + Vector3.UP * 1.7 - d * .6 + Vector3(-d.z, 0, d.x) * .42, j, 1.6, 44.0, Vector3.UP * .2); await dit("Le fermier", ["Toi !", "Je t’ai vue !", "Bouge plus !"].pick_random())
	f.h.shoot(); Son.joue("fusil", f.global_position, 5.0); Son.joue("plomb", j.global_position, 0.0); vue.secoue(1.0); await noir(1.0, .06); await attends(.7); await pense(["Du plomb plein les plumes. Il en faudrait plus.", "Ça pique. Ça n’entre pas.", "Il tire sur ce qu’il voit. Alors qu’il ne voie rien."][(_rates - 1) % 3])
	_vu = 0.0; hud.vu = 0.0; f.h.aiming = false; j.place(jeu.pose(retour) + Vector3.UP * .03, c); vue.derriere(c); cinema(false)
func _loin(q: Vector3) -> Vector3:
	var m: Vector3 = Vector3.ZERO; var k := -1.0; for p in [Vector3(16, 0, 8), Vector3(24, 0, -4), Vector3(20.5, 0, -24), Vector3(2, 0, 7)]: if p.distance_to(q) > k: k = p.distance_to(q); m = p
	return jeu.pose(m)

func il_compte() -> void:
	await noir(1.0, 0.0); _rates = 0; _vu = 0.0; _nuit_ferme(Vector3(-9.0, 0, 3.4), -1.57); var lampes := _lampes(); var f = jeu.fermier; await hud.carton("Le fermier", "Il a enfin compté.", 2.6)
	# Il compte, de dehors, à la lanterne
	cinema(true); jeu.montre(f, jeu.pose(Vector3(1.9, 0, 5.6)), 0.0); f.porte(true); f.vers(Vector3(0, 0, 0)); vue.plan(jeu.pose(Vector3(4.6, 0, 8.4)) + Vector3.UP * 1.5, jeu.pose(Vector3(3.9, 0, 7.6)) + Vector3.UP * 1.45, f, 9.0, 40.0, Vector3.UP * 1.25); noir(0.0, 1.4); await attends(1.0)
	Son.joue("homme_marmonne", f.global_position); await dit("Le fermier", "Six, sept, huit."); await attends(.5); await dit("Le fermier", "Sept renards en moins. Une poule en trop."); await attends(.4)
	f.porte(true, true); Son.joue("fusil_clic", f.global_position, 2.0); await dit("Le fermier", "Une grande. Noire. Je l’ai vue dans le champ."); f.va(jeu.pose(Vector3(9, 0, 5)), 1.5); await attends(1.4); await noir(1.0, .4); cinema(false); j.place(jeu.pose(Vector3(-9.0, 0, 3.4)), -1.57); vue.derriere(-1.57); vue.rend(); noir(0.0, .8)
	hud.dit("", "Il te cherche avec sa lumière. Trois lampes, trois fils."); var reste := 3; var t := 0.0; var trouble = null; var i := 0; var ronde := [Vector3(11, 0, 3.4), Vector3(17, 0, 7), Vector3(24, 0, -3), Vector3(21.5, 0, -12), Vector3(17, 0, 5), Vector3(6, 0, 7.6)]
	while reste > 0:
		await image(); t -= get_process_delta_time(); var but: Dictionary = {}; var m := 1e9
		var ko: int = lampes.filter(func(l): return not l.ok).size()
		for l in lampes: if l.ok and l.p.distance_to(j.global_position) < m: m = l.p.distance_to(j.global_position); but = l
		if ko > 3 - reste:
			reste = 3 - ko; jeu.contexte = {}; hud.avance = 0.0; t = 0.0; f.stop(); trouble = lampes.filter(func(l): return not l.ok and not l.has("vu"))[0].p; for l in lampes: if not l.ok: l["vu"] = true
			if reste > 0: hud.dit("Le fermier", ["Les plombs. C’est les plombs.", "Qui est là ?"][reste - 1])
			continue
		hud.objectif("Coupe le fil des lampes  %d / 3" % (3 - reste)); hud.but = jeu.passage(but.p); tache = {"va": hud.but, "r": .9} if m > 1.3 else {"tient": true}
		if m < 1.4 and jeu.contexte.is_empty(): jeu.action_tient("bec", "Couper", .9, func(): _eteint(but), but.p, 1.5)
		elif m > 1.7 and not jeu.contexte.is_empty(): jeu.contexte = {}
		if _guet(f, lampes): await _tire(f, Vector3(-9.0, 0, 3.4) if reste == 3 else (Vector3(6.0, 0, -6.5) if reste == 2 else Vector3(15.5, 0, -8.0)), 0.0); f.place(_loin(j.global_position), 0.0); trouble = null; t = 1.0; noir(0.0, .8); continue
		if _vu > .30 and f.but != null and t < 0.0 and trouble == null: f.stop(); f.vers(j.global_position); t = 1.6; Son.joue("homme_marmonne", f.global_position, -2.0); hud.dit("Le fermier", ["C’est toi ?", "Y a quelqu’un ?", "Petit, petit, petit."].pick_random())
		elif f.but == null and t < 0.0:
			if trouble != null: f.va(jeu.pose(trouble + Vector3(1.4, 0, 1.2)), 2.0, .5); trouble = null; t = 1.0
			else: i = (i + 1) % ronde.size(); f.va(jeu.pose(ronde[i]), 1.15, .5); t = randf_range(1.5, 3.5)
	hud.vu = 0.0; hud.but = null; hud.objectif(""); tache = {}; Son.ambiance({"a_nuit": .8, "coeur_lent": .7}); await attends(1.0); await dit("Le fermier", "Bon. Bon. J’ai encore ma lanterne."); await noir(1.0, .8)

func dans_le_noir() -> void:
	await noir(1.0, 0.0); _vu = 0.0; _nuit_ferme(Vector3(17.5, 0, -7.5), -1.57); jeu.ciel.couverture = .55; jeu.monde.fenetres(false); var lampes := _lampes(false); var f = jeu.fermier; jeu.montre(f, jeu.pose(Vector3(25.5, 0, -1.5)), PI); f.porte(true); Son.ambiance({"a_nuit": .7, "coeur_lent": .8, "m_fermier": .5}); noir(0.0, 1.2)
	hud.dit("", "Il n’a plus que sa lanterne. Et il lui tourne le dos."); var pts := [Vector3(25.8, 0, -11.5), Vector3(20.5, 0, -14.0), Vector3(19.5, 0, -3.0), Vector3(26.0, 0, -1.0)]; var i := 0; var t := 1.0; var dos := Node3D.new(); jeu.add_child(dos); _n.append(dos); var fait := [false]; f.va(jeu.pose(pts[0]), .85, .4)
	while not fait[0]:
		await image(); t -= get_process_delta_time(); dos.global_position = f.global_position + f.global_basis.z * 1.5; var d: float = f.plat(j.global_position); var derriere: bool = (-f.global_basis.z).dot(Vector3(j.global_position.x - f.global_position.x, 0, j.global_position.z - f.global_position.z).normalized()) < .1
		hud.objectif("Approche-le par-derrière. Marche, ne cours pas"); hud.but = dos.global_position; tache = {"va": dos, "r": .8} if d > 2.3 or not derriere else {"tient": true}
		if d < 2.6 and derriere: if jeu.contexte.is_empty(): jeu.action_tient("machoire", "Ouvrir", 0.0, func(): fait[0] = true); hud.pulse("action"); Son.joue("coeur", null, -4.0)
		elif not jeu.contexte.is_empty(): jeu.contexte = {}
		if not fait[0] and _guet(f, lampes): await _tire(f, Vector3(17.5, 0, -7.5), -1.57); f.place(jeu.pose(Vector3(25.5, 0, -1.5)), PI); f.porte(true); noir(0.0, .8); i = 0; f.va(jeu.pose(pts[0]), .85, .4); continue
		if f.but == null and t < 0.0: i = (i + 1) % pts.size(); f.va(jeu.pose(pts[i]), .85, .4); t = randf_range(2.5, 4.0)
	jeu.contexte = {}; await _ombre(f); jeu.ciel.couverture = 0.0
## L’ombre sur le mur de la maison. On ne voit rien d’autre.
func _ombre(f: Node3D) -> void:
	cinema(true); hud.vu = 0.0; hud.but = null; hud.objectif(""); tache = {}; Son.ambiance({"coeur_lent": 1.0}); await noir(1.0, .15); var z := -4.6; var mur := 29.9; var r := get_viewport().get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(26, 1.6, z), Vector3(34, 1.6, z), 1)); if r: mur = r.position.x
	f.place(jeu.pose(Vector3(mur - 1.9, 0, z - .95)), PI * .5); f.porte(false); j.place(jeu.pose(Vector3(mur - 4.45, 0, z + .30)), -.30); j.corps.etat = "auto"; var l := SpotLight3D.new(); l.light_color = Color(1, .66, .32); l.spot_range = 12.0; l.spot_angle = 66.0; l.spot_angle_attenuation = .4; l.light_energy = 5.0; l.spot_attenuation = .7; l.shadow_enabled = true; l.shadow_bias = .04; jeu.add_child(l); _n.append(l); l.global_position = jeu.pose(Vector3(mur - 5.6, 0, z - .1)) + Vector3.UP * .20; l.look_at(Vector3(mur, 1.9, z - .3)); var l2 := OmniLight3D.new(); l2.light_color = l.light_color; l2.omni_range = 3.0; l2.light_energy = .8; l.add_child(l2)
	var lan: MeshInstance3D = f.Human.prop("lantern"); jeu.add_child(lan); _n.append(lan); lan.global_position = l.global_position + Vector3(-.22, .0, .06); lan.rotation.z = 1.4; Son.joue("lanterne_tombe", l.global_position, 0.0)
	vue.plan(Vector3(mur - 5.0, .95, z + 1.9), Vector3(mur - 4.6, 1.0, z + 1.7), Vector3(mur, 1.75, z + .15), 9.0, 60.0); noir(0.0, .5); await attends(1.3); await dit("Le fermier", "Ah. C’est que toi."); await attends(.7); Son.joue("mue", null, -2.0); var w := create_tween(); w.tween_property(j, "machoire", .55, 1.2).set_trans(Tween.TRANS_SINE); vue.secoue(.3); await attends(.6); f.h.scream(); Son.joue("homme_effroi", f.global_position, 2.0); await dit("Le fermier", "T’es pas une poule.")
	j.corps.gueule_ouvre = 1.15; w = create_tween().set_parallel(); w.tween_property(j, "machoire", 1.25, .22).set_ease(Tween.EASE_OUT); w.tween_property(j, "ech_vue", 1.9, .5); Son.joue("machoire_ouvre", j.global_position, 5.0); vue.secoue(1.2); await attends(.75)
	hud.voile(1.0, .02); l.light_energy = 0.0; Son.joue("machoire_claque", j.global_position, 6.0); if Etat.reglages["vibre"]: Input.vibrate_handheld(320)
	Son.ambiance({}); await attends(.25); jeu.cache(f); f.porte(false); lan.visible = false; Son.joue("chute_corps", j.global_position, -4.0); await attends(1.4); Son.joue("avale", null, 0.0, .6); j.machoire = 0.0; j.corps.gueule_ouvre = 1.0; j.ech_vue = 1.0; await attends(1.2)
	# Le chapeau
	var ch := Accessoires.chapeau(); jeu.add_child(ch); _n.append(ch); var pc: Vector3 = jeu.pose(Vector3(mur - 3.0, 0, z + .5)); jeu.heure = 4.9; j.place(jeu.pose(Vector3(mur - 4.2, 0, z - .8)), -1.9); ch.global_position = pc + Vector3(.1, .9, 0); ch.rotation = Vector3(.4, 0, .5); vue.plan(pc + Vector3(-1.2, .32, 1.1), pc + Vector3(-1.0, .28, .9), pc + Vector3.UP * .12, 6.0, 42.0); Son.ambiance({"a_nuit": .6}); noir(0.0, 1.0)
	w = create_tween().set_parallel(); w.tween_property(ch, "global_position", pc + Vector3.UP * .012, .9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); w.tween_property(ch, "rotation", Vector3(0, 1.2, 0), .9); await w.finished; jeu.fx.bouffee(pc, .6); Son.joue("paille", pc, -2.0); await attends(1.8); await pense("Plus personne ne compte."); await noir(1.0, 1.0)

func personne_ne_compte() -> void:
	await noir(1.0, 0.0); _adulte(Vector3(3.2, 0, 7.6), .5, 6.3); jeu.monde.ouvre("portail", true); jeu.monde.ouvre("porte", true); jeu.monde.fenetres(false); Son.ambiance({"a_aube": .9, "m_ferme": .25}); jeu.gloutonne = false; var b = jeu.poules[1]; var du = jeu.poules[0]
	for q in jeu.poules: if "Bulle" in q.nom: b = q
	for q in jeu.poules: if "Duchesse" in q.nom: du = q
	for q in jeu.poules: if q.visible and q != b: q.zone = Rect2(-9, 4, 9, 4)
	jeu.montre(b, jeu.pose(Vector3(1.4, 0, 5.4)), 0.0); b.dirigee = true; b.vers(j.global_position); b.rotation.y = b.cap; b.corps.regard = j.tete(); noir(0.0, 1.6); await attends(1.0); hud.dit("", "Six heures. Le seau n’est pas venu."); await rejoins(b.global_position, 1.5, "Va voir Bulle")
	cinema(true); hud.objectif(""); var c: Vector3 = b.global_position; var dj: Vector3 = (j.global_position - c).normalized(); j.cap = atan2(dj.x, dj.z); b.vers(j.global_position); vue.plan(j.global_position + dj * .75 + Vector3(-dj.z, 0, dj.x) * .42 + Vector3.UP * .62, j.global_position + dj * .62 + Vector3(-dj.z, 0, dj.x) * .40 + Vector3.UP * .60, b, 14.0, 40.0, Vector3.UP * .26)
	await dit("Bulle", "Il va revenir, le fermier ?"); await attends(.5); await dit("Bulle", "T’es grande, maintenant. T’es toujours toi ?"); b.fait("couve"); await dit("Bulle", "J’ai plus peur, moi. C’est bizarre, non ?"); tache = {"choix": randi() % 2}; var r: int = await hud.choix("La laisser vivre", "La manger"); tache = {}; Etat.partie["bulle"] = ["laissee", "mangee"][r]
	if r == 0: j.fait("alerte", 1.5); Son.joue("contente", j.global_position, 0.0, .7); await attends(1.0); await dit("Bulle", "Alors je te garde une place."); await pense("C’est la seule chose que tu n’as pas mangée.")
	else:
		create_tween().tween_property(j, "machoire", .8, .5); Son.joue("mue", null, -4.0); await attends(.4); await dit("Bulle", "Ah."); hud.voile(1.0, .03); Son.joue("machoire_claque", null, 3.0); await attends(.3); Son.ambiance({}); jeu.parti(b.nom); jeu.cache(b); j.machoire = 0.0; await attends(1.6); Etat.partie["devores"] += 1; await pense("Elle avait le goût du poulailler."); vue.plan(j.global_position + dj * .9 + Vector3.UP * .5, j.global_position + dj * 1.6 + Vector3.UP * .9, du, 6.0, 46.0, Vector3.UP * .25); noir(0.0, 1.0); Son.ambiance({"a_aube": .7}); await dit("Duchesse", "On n’a rien vu. Personne n’a rien vu.")
	await noir(1.0, 1.0)

# ================================================================ 5. L’envol
const PENSE_VOL := ["Une poule, ça ne vole pas. Encore.", "Presque. Le sol t’a rattrapée.", "Plus haut. Tes os sont creux, maintenant.", "Le vent te porte. Il a compris."]
func les_ailes() -> void:
	await noir(1.0, 0.0); _adulte(Vector3(0, 0, 7.5), PI, 17.6); jeu.monde.ouvre("portail", true); jeu.monde.trou_ouvert(true); jeu.aspect(); jeu.gloutonne = false; for q in jeu.poules: q.dirigee = false
	j.place(jeu.pose(Vector3(40, 0, 16)) + Vector3.UP * .03, PI); vue.derriere(PI); vue.rend(); Son.ambiance({"a_soir": .8, "m_envol": .4}); await hud.carton("L’envol", "La ferme est finie. Il reste le ciel.", 2.6); noir(0.0, 1.4)
	hud.dit("", "Des oies passent, très haut. Elles vont quelque part."); hud.pulse("saut"); var essai := 0; var mieux := 0.0; j.ailes = 2.2; var pose := [false]; var c := func(_x: float): pose[0] = true
	j.atterrit.connect(c); j.limites = Rect2(-330, -330, 660, 660); tache = {"vole": true}
	while mieux < 12.0:
		await image(); hud.objectif("Cours et garde Battre enfoncé" if essai < 2 else "Reste 12 secondes en l’air"); mieux = maxf(mieux, j.vol_t if j.en_vol else 0.0); hud.chrono = "%.1f s" % j.vol_t if j.en_vol else ""; hud.avance = mieux / 12.0
		if pose[0]:
			pose[0] = false; hud.chrono = ""; if mieux >= 12.0: break
			essai += 1; j.ailes = [2.2, 4.0, 7.0, 11.0, 15.0][mini(essai, 4)]; hud.dit("", PENSE_VOL[mini(essai - 1, 3)]); jeu.fx.plumes(j.global_position + Vector3.UP * .2, Color(.12, .09, .09), .8)
	j.atterrit.disconnect(c); hud.chrono = ""; hud.avance = 0.0; hud.objectif(""); j.ailes = 999.0; Son.ambiance({"a_vol": .7, "a_soir": .3, "m_envol": .9}); vue.secoue(.4); await pense("Le sol n’est plus obligatoire."); tache = {}; await noir(1.0, 1.2)

func la_route() -> void:
	await noir(1.0, 0.0); _adulte(Vector3(0, 0, 7.5), PI, 19.4); jeu.aspect(); jeu.gloutonne = false; j.taille(1.62); j.limites = Rect2(-900, -500, 1800, 3000); j.plafond = 120.0; j.ailes = 999.0
	var o := preload("res://scripts/oies.gd").new(); o.jeu = jeu; var ch := []; for k in 15: ch.append(Vector3(30.0 + 60.0 * sin(k * .55), 0, 55.0 + k * 52.0))
	o.chemin = ch; jeu.add_child(o); _n.append(o); var d := Vector3(30, 0, 18); j.place(Vector3(d.x, jeu.haut(d.x, d.z) + 26.0, d.z), PI); j._decolle(); j.velocity = Vector3(0, 0, 8); vue.derriere(PI); vue.rend(); Son.ambiance({"a_vol": .9, "m_envol": 1.0}); boutons(true); hud.bouton("gratte", "gratte", "", false)
	var lu := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(1500, 330); lu.mesh = q; var ms := ShaderMaterial.new(); ms.shader = load("res://shaders/lueur_ville.gdshader"); lu.material_override = ms; lu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; lu.extra_cull_margin = 2000; jeu.add_child(lu); _n.append(lu)
	create_tween().tween_property(jeu, "heure", 21.7, 62.0); noir(0.0, 1.2); hud.dit("", "Suis-les."); hud.objectif("Suis les oies"); var dit_ := 0; var prix := false
	while not o.fini():
		await image(); var loin: float = o.tete().distance_to(j.global_position); o.allure = clampf(11.0 - loin * .12, 3.5, 10.0); hud.but = o.tete() if loin > 14.0 else null; tache = {"suit": o.tete()}; var k: float = o.s / o._long; ms.set_shader_parameter("force", smoothstep(.25, .80, k) * 2.2); lu.global_position = Vector3(j.global_position.x * .92 + 5.0, 118.0 + j.global_position.y * .75, j.global_position.z + 1100.0); lu.rotation.y = PI
		if dit_ == 0 and k > .22: dit_ = 1; hud.dit("", "Les champs n’ont plus de clôture, vus d’ici.")
		elif dit_ == 1 and k > .46: dit_ = 2; hud.dit("", "Là-bas, le ciel est orange. Ce n’est pas le soleil.")
		elif dit_ == 2 and k > .72: dit_ = 3; hud.dit("", "Ça respire. Ça sent le pain et l’essence.")
		var p: Dictionary = o.proche(j.gorge(), 3.6)
		if not p.is_empty() and jeu.contexte.is_empty(): jeu.action_tient("machoire", "Gober", 0.0, _gobe.bind(o)); hud.pulse("action")
		elif p.is_empty() and not jeu.contexte.is_empty(): jeu.contexte = {}
		if not prix and o.vivantes() == 0: prix = true; hud.dit("", "Plus de guides. Tu n’en as plus besoin."); break
	jeu.contexte = {}; hud.but = null; hud.objectif(""); tache = {}; if o.vivantes() > 0: o.fuit = true; await dit("", "Elles contournent. Toi, non.")
	create_tween().tween_method(func(x: float): ms.set_shader_parameter("force", x), 2.2, 3.4, 3.0); await attends(2.0); await noir(1.0, 1.4)
func _gobe(o: Node3D) -> void:
	jeu.contexte = {}; var p: Dictionary = o.proche(j.gorge(), 5.0); if p.is_empty(): return
	p.avale = true; var n: Node3D = p.n; var a := n.global_position; Son.joue("machoire_ouvre", j.global_position, -2.0); var w := create_tween(); w.tween_property(j, "machoire", .9, .10); w.tween_interval(.16); w.tween_property(j, "machoire", 0.0, .14); var v := create_tween(); v.tween_method(func(x: float): n.global_position = a.lerp(j.gorge(), x); n.scale = Vector3.ONE * lerpf(1.15, .3, x), 0.0, 1.0, .24); await v.finished; n.queue_free()
	Son.joue("machoire_claque", j.global_position); jeu.fx.plumes(j.gorge(), Color(.6, .56, .5), 1.4); Etat.partie["oies"] += 1; Etat.partie["devores"] += 1; j.taille(1.62 + .05 * Etat.partie["oies"])
