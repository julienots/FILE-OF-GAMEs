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
	elif clair > .15 and d < 17.0 * fac and devant > .25 and jeu.libre(f.global_position + Vector3.UP * 1.5, p): m = clair * (.45 - .012 * d)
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
		if m < 2.1 and jeu.contexte.is_empty(): jeu.action_tient("bec", "Couper", 0.0, func(): if but.ok: j.fait("picore", .45); _eteint(but), but.p, 2.2); hud.pulse("action")      # une tape suffit
		elif m > 2.3 and not jeu.contexte.is_empty(): jeu.contexte = {}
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
	cinema(true); hud.objectif(""); var c: Vector3 = b.global_position; var dj: Vector3 = (j.global_position - c).normalized(); j.cap = atan2(dj.x, dj.z); b.vers(j.global_position); if j.global_position.distance_to(c) < 1.25: j.place(jeu.pose(c + dj * 1.25), j.cap)
	var mi: Vector3 = (c + j.global_position) * .5; var pr := Vector3(-dj.z, 0, dj.x); if pr.z < 0.0: pr = -pr
	j.corps.regard = b.tete_m(); vue.plan(mi + pr * 1.75 + dj * .25 + Vector3.UP * .30, mi + pr * 1.45 + dj * .1 + Vector3.UP * .27, mi + Vector3.UP * .33, 16.0, 42.0)
	await dit("Bulle", "Il va revenir, le fermier ?"); await attends(.5); await dit("Bulle", "T’es grande, maintenant. T’es toujours toi ?"); b.fait("couve"); await dit("Bulle", "J’ai plus peur, moi. C’est bizarre, non ?"); tache = {"choix": randi() % 2}; var r: int = await hud.choix("La laisser vivre", "La manger"); tache = {}; j.corps.regard = null; Etat.partie["bulle"] = ["laissee", "mangee"][r]
	if r == 0: j.fait("alerte", 1.5); Son.joue("contente", j.global_position, 0.0, .7); await attends(1.0); await dit("Bulle", "Alors je te garde une place."); await pense("C’est la première fois que tu n’as pas faim.")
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
	await noir(1.0, 0.0); _adulte(Vector3(0, 0, 7.5), PI, 19.4); _monstre(0.0); jeu.gloutonne = false; j.taille(1.62); j.limites = Rect2(-900, -500, 1800, 3000); j.plafond = 120.0; j.ailes = 999.0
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

# ================================================================ 6. La ville
## Ce qu’elle est devenue : plus noire, braises sous les plumes, yeux rouges puis blancs.
func _monstre(k: float, yeux := Color(1.0, .04, .02), force := 4.0) -> void:
	jeu.aspect(); var m: Array = j.corps.mats; m[0].set_shader_parameter("braise", .8 + .7 * k); m[1].set_shader_parameter("noirceur", .55 + .3 * k); m[1].set_shader_parameter("teinte_patte", Color(.20, .15, .14)); m[1].set_shader_parameter("teinte_peau", Color(.62, .30, .28)); m[1].set_shader_parameter("lueur", yeux); m[1].set_shader_parameter("iris", yeux * .6); m[1].set_shader_parameter("lueur_force", force); j.corps.envergure = 1.6
	var au := preload("res://scripts/aura.gd").new(); au.j = j; au.couleur = yeux; au.force = .7 + .5 * k; j.get_parent().add_child(au); _n.append(au)
func _etape_ville(d: Dictionary) -> void:
	var neuf: bool = jeu.ici != "ville"; jeu.gloutonne = false
	if neuf: await noir(1.0, .4); await jeu.va_au("ville"); j.devient("poule"); j.visible = true; jeu.crainte = 1.0
	_monstre(d.k); boutons(true); hud.bouton("gratte", "serre", "Piétiner"); hud.bouton("saut", "aile", "Voler"); hud.bouton("cri", "cri", ""); jeu.heure = d.h; j.ailes = 999.0; j.limites = jeu.ville.bornes.grow(-12.0) if "bornes" in jeu.ville else Rect2(-440, -590, 880, 1200); j.plafond = 30.0 + d.a * 5.0
	var g := preload("res://scripts/geante.gd").new(); g.jeu = jeu; g.j = j; g.ville = jeu.ville; g.hud = hud; g.de = d.de; g.a = d.a; g.besoin = d.besoin; g.vise = d.get("vise", Callable()); g.large = d.get("large", 1.0); jeu.ville.taille = d.de; _n.append(g); jeu.add_child(g); Son.ambiance(d.son)
	if neuf: j.place(jeu.au_sol(jeu.lieu(d.ou)) + Vector3.UP * (d.de * .1 + .2), d.cap); vue.derriere(d.cap); vue.rend()
	else: await noir(1.0, .5)
	await hud.carton(d.titre, d.sous, 2.4); jeu.chantier = g; noir(0.0, 1.2); hud.dit("", d.dit); hud.objectif(d.objectif); tache = {"ville": g}
	var lignes: Array = d.radio.duplicate(); var pas := 1.0 / (lignes.size() + 1.0); var suiv := pas; var al := -1; var palier := .5; var tombe := [false]; g.terrassee.connect(func(): tombe[0] = true); g.pts = 0.0; var fin: Callable = d.get("fin", func(): return g.pts >= g.besoin)
	while not fin.call():
		await image(); var k: float = g.pts / g.besoin
		if k > suiv and not lignes.is_empty(): suiv += pas; var l: Array = lignes.pop_front(); hud.dit(l[0], l[1]); if l[0] == "Haut-parleur": Son.joue("haut_parleur", j.global_position + Vector3(20, 4, -20))
		var na: int = 0; for q in d.alertes: if k >= q[0]: na = q[1]
		if na != al: al = na; jeu.ville.alerte(al)
		if k > palier: palier += .5; Son.joue("grandit", null, 0.0); Son.joue("etape_taille", null, -4.0)
		if tombe[0]:
			tombe[0] = false; tache = {}; cinema(true); Son.joue("chute_appareil", j.global_position, -4.0, .6); vue.secoue(1.0); await noir(1.0, .35); await attends(.9); await pense(["Ils ont applaudi. Pas longtemps.", "On ne tue pas ce qui a faim.", "Elle s’est relevée avant la poussière."].pick_random()); g.vie = 1.0; g.pts *= .92; var p: Vector3 = jeu.au_sol(jeu.lieu(d.ou)); j.place(p + Vector3.UP * (g._taille * .1 + .2), d.cap); vue.derriere(d.cap); vue.rend(); cinema(false); noir(0.0, .8); tache = {"ville": g}
	jeu.chantier = null; hud.but = null; hud.objectif(""); tache = {}; hud.geante = false; j.taille(d.a / .45 / j.corps.ech); jeu.ville.taille = d.a
func _rugit_plan(d := 3.4) -> void:
	cinema(true); if jeu.ville: jeu.ville.alerte(0)
	if j.en_vol: j.place(jeu.au_sol(j.global_position) + Vector3.UP * .1 * j.ech, j.cap)
	# Elle se tourne vers le côté le plus dégagé : aucun toit entre la caméra et sa tête.
	var es := j.get_world_3d().direct_space_state; var mieux: float = j.cap; var n0 := -1
	for i in 16:
		var ca: float = j.cap + (i + 1) / 2 * (1 if i % 2 else -1) * PI / 8.0; var d1 := -Basis(Vector3.UP, ca).z; var n := 0; var o: Vector3 = j.global_position
		for k: float in [.12, .22, .34, .44]: for l: float in [.35, .8]: if not es.intersect_ray(PhysicsRayQueryParameters3D.create(o + (d1 * 1.2 + Vector3(-d1.z, 0, d1.x) * .4) * j.ech + Vector3.UP * .12 * j.ech, o + (d1 * l + Vector3.UP * k) * j.ech, 1)): n += 1
		if not es.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3.UP * .4 * j.ech, o + (d1 * 1.2 + Vector3(-d1.z, 0, d1.x) * .4) * j.ech + Vector3.UP * .12 * j.ech, 1)): n += 3
		var cam: Vector3 = o + (d1 * 1.25 + Vector3(-d1.z, 0, d1.x) * .35 + Vector3.UP * .1) * j.ech      # rien autour de la caméra non plus
		for m in 6: if not es.intersect_ray(PhysicsRayQueryParameters3D.create(cam + Vector3.UP * .5 * j.ech, cam + Basis(Vector3.UP, m * PI / 3.0).x * .12 * j.ech, 1)): n += 1
		var ds := PhysicsPointQueryParameters3D.new(); ds.position = cam; ds.collision_mask = 1; if es.intersect_point(ds, 1).is_empty(): n += 4
		if n > n0: n0 = n; mieux = ca
		if n == 21: break
	j.cap = mieux; j.corps.rotation.y = mieux
	if jeu.ville and jeu.ville.semis: var av := -Basis(Vector3.UP, mieux).z; for l: float in [.45, .85, 1.2]: jeu.ville.semis.ecrase(jeu.au_sol(j.global_position + (av * l + Vector3(-av.z, 0, av.x) * .25 * l) * j.ech), .3 * j.ech, 6.0, {})      # son souffle couche les arbres devant la caméra
	var e: float = j.ech; var fr := -Basis(Vector3.UP, j.cap).z; var cote := Vector3(-fr.z, 0, fr.x); var c := j.global_position; vue.near = .1 * e; vue.plan(c + (fr * 1.25 + cote * .35) * e + Vector3.UP * .10 * e, c + (fr * 1.05 + cote * .45) * e + Vector3.UP * .14 * e, j, d, 52.0, Vector3.UP * .33 * e); await attends(.7); Son.joue("rugit_geant", c, 4.0); j.corps.crie(1.4); vue.secoue(1.0); create_tween().tween_property(j, "machoire", 1.0, .25); await attends(d - 1.4); create_tween().tween_property(j, "machoire", 0.0, .3); await attends(.6)

func le_village() -> void:
	await _etape_ville({"k": .1, "h": 21.8, "ou": "arrivee", "cap": 0.0, "de": 1.2, "a": 4.0, "besoin": 95.0, "titre": "La ville", "sous": "Elle commence par un village.", "dit": "Ils dînent. Toi aussi.", "objectif": "Avale le village", "son": {"a_village": .9, "m_ville": .6}, "alertes": [[.7, 1]],
		"radio": [["Une femme", "Maurice. Y a une poule dans la rue."], ["Maurice", "Et alors ?"], ["Une femme", "Elle est à hauteur de fenêtre."], ["La radio", "On nous signale une volaille. Une seule."]]})
	await _rugit_plan(); await noir(1.0, .6)
func les_faubourgs() -> void:
	await _etape_ville({"k": .35, "h": 23.0, "ou": "sortie_village", "cap": 0.0, "de": 4.0, "a": 14.0, "besoin": 230.0, "titre": "Les faubourgs", "sous": "Les maisons ont un goût de tuile et de sommeil.", "dit": "Tu dépasses les toits. Ils ont appelé quelqu’un.", "objectif": "Avale les faubourgs", "son": {"a_panique": .8, "sirene": .4, "m_ville": .9}, "alertes": [[0.0, 1], [.45, 2]],
		"radio": [["La radio", "Restez chez vous."], ["La radio", "Ne restez pas chez vous."], ["Haut-parleur", "Volatile ! Posez cette voiture !"], ["La radio", "L’armée demande si quelqu’un a du grain."]]})
	await _rugit_plan(); await noir(1.0, .6)
func la_capitale() -> void:
	await _etape_ville({"k": .65, "h": 2.4, "ou": "capitale", "cap": 0.0, "de": 14.0, "a": 45.0, "besoin": 1400.0, "titre": "La capitale", "sous": "Huit siècles de pierre. Une bouchée après l’autre.", "dit": "Les cloches sonnent pour toi.", "objectif": "Avale la capitale", "son": {"a_panique": .6, "chars": .5, "helico": .4, "m_armee": 1.0}, "alertes": [[0.0, 2], [.35, 3]],
		"radio": [["La radio", "Le ministre a déclaré que c’était une poule."], ["La radio", "Le ministre ne déclare plus rien."], ["Haut-parleur", "Feu à volonté !"], ["La radio", "Il fait nuit. Il va faire nuit longtemps."]]})
	await _rugit_plan(); await noir(1.0, .6)
var _guette: Array = []
func la_tour() -> void:
	jeu.ciel.rouge = .6; var chute := []; var fin := func():
		if jeu.ville and chute.is_empty() and not _guette.has(jeu.ville): _guette.append(jeu.ville); jeu.ville.tombe.connect(func(p: Vector3, h: float): if h > 100.0: chute.append(p))
		return not chute.is_empty()
	var vise := func():      # la jambe debout la plus proche, puis le fût
		var b = jeu.ville.bati; var m = null; var d := 1e9
		for i: int in b.tour_pieds: if b.etat[i] == b.DEBOUT: var x: float = j.global_position.distance_to(b.centre[i]); if x < d: d = x; m = b.centre[i]
		return m if m != null else (b.centre[b.tour_corps] if b.tour_corps >= 0 and b.etat[b.tour_corps] == b.DEBOUT else null)
	await _etape_ville({"k": 1.0, "h": 5.2, "ou": "jardin", "cap": 0.0, "de": 45.0, "a": 90.0, "besoin": 420.0, "titre": "La tour", "sous": "Le plus haut perchoir du monde.", "dit": "Tout ce qui vole est là-haut. Avec toi.", "objectif": "Abats la tour", "son": {"a_ruines": .7, "helico": .7, "m_armee": 1.0}, "alertes": [[0.0, 3]], "fin": fin, "vise": vise, "large": .42,
		"radio": [["La radio", "S’il reste quelqu’un, éteignez la radio."]]})
	# Elle tombe : on la regarde tomber.
	if not chute.is_empty():
		cinema(true); jeu.ville.alerte(0); var t: Vector3 = jeu.au_sol(chute[0]); var es := j.get_world_3d().direct_space_state; var o := t + Vector3(210, 70, 0); var n0 := -1
		for i in 16:
			var q: Vector3 = jeu.au_sol(t + Vector3(210, 0, 0).rotated(Vector3.UP, i * TAU / 16.0)) + Vector3.UP * 62.0; var n := 0
			for h: float in [12.0, 50.0, 110.0, 165.0]: var r := es.intersect_ray(PhysicsRayQueryParameters3D.create(q, t + Vector3.UP * h, 1)); if not r or r.position.distance_to(t) < 60.0 or r.position.y > t.y + 60.0: n += 1
			if absf(sin(i * TAU / 16.0 + PI * .5)) < .5: n += 1
			if n > n0: n0 = n; o = q
		vue.near = 1.0; vue.far = 3000.0; vue.plan(o, o + Vector3.UP * 14.0 + (t - o).normalized() * 18.0, t + Vector3.UP * 72.0, 8.0, 56.0); await attends(4.6); vue.secoue(1.0); await attends(2.6)
	await _rugit_plan(4.2); jeu.ville.alerte(0); Son.ambiance({"a_ruines": 1.0}); vue.plan(j.global_position + Vector3(-140, 60, 170), j.global_position + Vector3(-170, 95, 220), j, 9.0, 50.0, Vector3.UP * 40.0); await attends(2.0); await pense("Plus une voix. Le vent dans les fenêtres."); await pense("Tu as encore faim."); await noir(1.0, 1.4); jeu.ciel.rouge = 0.0

# ================================================================ 7. La Terre
func _astral(monde: String, mode: String, h: float) -> Node:
	jeu.gloutonne = false; j.ailes = 0.0; j.pose_toi()
	if jeu.ici != monde: await noir(1.0, .4); await jeu.va_au(monde)
	j.devient("poule"); j.visible = true; var a := preload("res://scripts/astrale.gd").new(); a.jeu = jeu; a.j = j; a.monde = jeu.cosmos; a.hud = hud; a.vue = vue; a.mode = mode; a.h = h; _n.append(a); boutons(true); return a
func _entre(a: Node) -> void: jeu.add_child(a); vue.far = 1800.0 if jeu.ici == "terre" else 9000.0; jeu.cosmos.eclaire(j)
func la_coquille() -> void:
	var a := await _astral("terre", "globe", 34.0); _monstre(1.0, Color(1.0, .30, .22), 5.0); _entre(a); var t = jeu.cosmos; hud.taille = 9e6; Son.ambiance({"a_orbite": .8, "m_terre": .8}); hud.bouton("gratte", "gratte", "Gratter"); hud.bouton("saut", "aile", "", false); await hud.carton("La Terre", "Ronde. Tiède. Fermée.", 2.6); jeu.chantier = a; a.icone = "bec"; a.mot = "Toquer"; noir(0.0, 1.4)
	hud.dit("", "C’est une coquille. Tu sais t’y prendre."); var fissure := func(d: Vector3):
		var av: float = t.avancement; var v: float = t.coup(d, 1.0); var bon: bool = v - av > .06; Son.joue("coquille_terre" if not bon else "croute_craque", null, 3.0); vue.secoue(.5 if not bon else 1.0); if Etat.reglages["vibre"]: Input.vibrate_handheld(40 if not bon else 160)
	a.mord.connect(fissure); var tombe := [false]; a.terrassee.connect(func(): tombe[0] = true); t.explose.connect(func(_p, _r): Son.joue("missile_explose", null, -4.0)); var ts := 5.0; var dit_ := 0; tache = {"globe": a}
	while t.avancement < 1.0:
		await image(); ts -= get_process_delta_time(); a.but = t.faible() * 101.0; hud.croit = t.avancement; hud.objectif("Brise la coquille là où elle cède")
		if ts < 0.0: ts = lerpf(7.0, 3.6, t.avancement); t.salve(2 + int(t.avancement * 4.0)); Son.joue("missile_part", null, -6.0); if dit_ == 0: dit_ = 1; hud.dit("", "Ils ont encore des missiles. Marche, ils visent mal.")
		if dit_ == 1 and t.avancement > .5: dit_ = 2; hud.dit("", "Dessous, c’est chaud. Et ça bouge.")
		if tombe[0]: tombe[0] = false; tache = {}; cinema(true); await noir(1.0, .3); await pense("Une plume tombe pendant neuf jours."); a.releve(); cinema(false); noir(0.0, .8); tache = {"globe": a}
	tache = {}; a.but = null; hud.objectif(""); jeu.chantier = null; await attends(.8); cinema(true); await noir(1.0, 1.0)
func le_jaune() -> void:
	var a := await _astral("terre", "vol", 40.0); _monstre(1.0, Color(1.0, .55, .45), 6.0); var t = jeu.cosmos; a.pos = Vector3(0, 118, 128); a.b = Basis.looking_at(Vector3(0, -.62, -1).normalized(), Vector3.UP); _entre(a); a.fige = true; hud.taille = 9e6; hud.croit = 0.0; cinema(true); t.ouvre(0.0); Son.ambiance({"a_orbite": .6, "m_terre": 1.0})
	vue.plan(Vector3(-250, 30, 330), Vector3(-215, 70, 315), Vector3(0, 46, 36), 8.0, 46.0); noir(0.0, 1.2); await attends(1.4); Son.joue("coquille_ouvre", null, 5.0); vue.secoue(1.0); create_tween().tween_method(t.ouvre, 0.0, 1.0, 5.0).set_trans(Tween.TRANS_SINE); await attends(5.2); await pense("Dedans, il y a un jaune."); cinema(false); a._cadre(1.0); boutons(false); hud.bouton("action", "machoire", "Boire")
	hud.croit = 0.0; j.bloquee = false; var w := create_tween(); w.tween_property(j, "machoire", .9, .8); var ok := [false]; hud.objectif("Garde le doigt appuyé et bois"); jeu.action_tient("machoire", "Boire", 6.0, func(): ok[0] = true); hud.pulse("action"); tache = {"tient": true}; var bu := 0.0; var son := 0.0
	while not ok[0]:
		await image(); var x: float = jeu.tenu / 6.0; son -= get_process_delta_time(); if x > bu: bu = x; if son < 0.0: son = 1.1; Son.joue("jaune_boit", null, 0.0)
		t.boit(bu); hud.croit = bu; if jeu._tient: vue.secoue(.25); a.pos = a.pos.lerp(Vector3(0, 78, 84), 1.0 - exp(-.5 * get_process_delta_time())); a.cote = lerpf(a.cote, 1.05, 1.0 - exp(-.8 * get_process_delta_time()))
	t.boit(1.0); tache = {}; jeu.contexte = {}; hud.objectif(""); boutons(false); create_tween().tween_property(j, "machoire", 0.0, .4); Son.joue("engloutit", null, 3.0, .5); vue.secoue(1.0); cinema(true); await attends(1.4); await pense("Il était encore tiède."); Son.joue("gloussement_geant", null, 0.0); await noir(1.0, 1.4)

# ================================================================ 8. La fin de tout
func les_grains() -> void:
	var a := await _astral("espace", "vol", 26.0); _monstre(1.0, Color(1.0, .75, .65), 7.0); _entre(a); var e = jeu.cosmos; a.centre = e.P_SOLEIL; a.bord = 1500.0; a.evite = [[e.P_SOLEIL, 250.0]]; hud.taille = 9e6; hud.bouton("gratte", "gratte", "", false); hud.bouton("saut", "aile", "Accélérer"); Son.ambiance({"a_vide": .7, "m_espace": .9}); await hud.carton("La fin de tout", "Le ciel est plein de grains.", 2.6); jeu.chantier = a; noir(0.0, 1.4); hud.dit("", "Le premier grain est gris.")
	var mots := {"Lune": "La Lune croque. Les marées s’arrêtent.", "Mars": "Un goût de rouille.", "Ceinture": "Du gravier. C’est bon pour le gésier.", "Jupiter": "Celui-là, il a fallu ouvrir grand.", "Saturne": "L’anneau est resté coincé une seconde.", "Uranus": "Froid.", "Neptune": "Plus froid.", "Vénus": "Bouillante. Tu ne recraches pas.", "Mercure": "Une miette, tout près du feu."}
	var n: int = e.astres.size(); var pris := [0]; var occupe := [false]
	var croque := func(_p: Vector3):
		var i := _prochain(e.astres, a.pos); if i < 0 or occupe[0]: return
		var s: Dictionary = e.astres[i]; if a.bouche().distance_to(s.noeud.global_position) > s.rayon + a.h * 2.2: return
		occupe[0] = true; Son.joue("astre_avale", null, 3.0, clampf(1.3 - s.rayon * .006, .6, 1.2)); vue.secoue(.9); create_tween().tween_property(j, "machoire", 1.15, .12); var w := create_tween(); w.tween_method(func(x: float): e.avale(i, x), 0.0, 1.0, 1.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); await w.finished; e.avale(i, 1.0); s.avale = true; Son.joue("machoire_claque", null, 3.0, .5); vue.secoue(1.0); if Etat.reglages["vibre"]: Input.vibrate_handheld(120)
		create_tween().tween_property(j, "machoire", 0.0, .3); pris[0] += 1; a.grandit(lerpf(26.0, 70.0, float(pris[0]) / n)); hud.dit("", mots.get(s.nom, "")); occupe[0] = false
	a.mord.connect(croque); tache = {"astre": a}
	while pris[0] < n: await image(); var i := _prochain(e.astres, a.pos); a.but = e.astres[i].noeud.global_position if i >= 0 else null; tache["r"] = e.astres[i].rayon + a.h * 1.7 if i >= 0 else 0.0; hud.objectif("Picore les planètes  %d / %d" % [pris[0], n]); hud.croit = float(pris[0]) / n
	tache = {}; a.but = null; hud.objectif(""); await attends(3.0); await noir(1.0, 1.2)
func _prochain(l: Array, _p: Vector3) -> int:
	for i in l.size(): if not l[i].avale: return i
	return -1
func le_soleil() -> void:
	var a := await _astral("espace", "vol", 74.0); _monstre(1.0, Color(1.0, .9, .85), 8.0); var e = jeu.cosmos; for i in e.astres.size(): e.avale(i, 1.0); e.astres[i].avale = true
	a.pos = e.P_SOLEIL + Vector3(330, 60, 1150); a.b = Basis.looking_at((e.P_SOLEIL - a.pos).normalized(), Vector3.UP); a.centre = e.P_SOLEIL; a.bord = 1500.0; a.evite = [[e.P_SOLEIL, 285.0]]; _entre(a); hud.taille = 9e6; hud.bouton("gratte", "gratte", "", false); hud.bouton("saut", "aile", "Accélérer"); jeu.chantier = a; Son.ambiance({"a_soleil": .9, "m_soleil": 1.0}); noir(0.0, 1.6); hud.dit("", "Le jaune du ciel."); var tombe := [false]; a.terrassee.connect(func(): tombe[0] = true); e.annonce.connect(func(_d): Son.joue("eruption", null, 0.0); vue.secoue(.4))
	var te := 3.0; var ok := [false]; tache = {"astre": a, "r": 470.0}
	while not ok[0]:
		await image(); te -= get_process_delta_time(); a.but = e.P_SOLEIL; var d: float = a.pos.distance_to(e.P_SOLEIL); hud.croit = clampf(1.0 - (d - 440.0) / 760.0, 0, 1)
		if te < 0.0 and d > 500.0: te = 4.2; e.eruption()
		if d < 500.0 and jeu.contexte.is_empty(): jeu.action_tient("machoire", "Ouvrir grand", 1.6, func(): ok[0] = true); hud.pulse("action"); tache = {"tient": true}
		elif d > 560.0 and not jeu.contexte.is_empty(): jeu.contexte = {}; tache = {"astre": a, "r": 470.0}
		hud.objectif("Traverse les éruptions" if d > 500.0 else "Ouvre la gueule assez grand"); if jeu._tient: j.machoire = lerpf(j.machoire, 1.2, .05)
		if tombe[0]: tombe[0] = false; cinema(true); tache = {}; await noir(1.0, .3, ); await pense("Les plumes repoussent. Elles repoussent toujours."); a.releve(); a.pos = e.P_SOLEIL + Vector3(330, 60, 1150); cinema(false); noir(0.0, .8); tache = {"astre": a, "r": 470.0}
	tache = {}; jeu.contexte = {}; a.but = null; hud.objectif(""); jeu.chantier = null; a.fige = true; cinema(true); var dir: Vector3 = (e.P_SOLEIL - a.pos).normalized(); var cote := dir.cross(Vector3.UP).normalized(); vue.far = 9000.0; vue.plan(a.pos + cote * 620.0 - dir * 60.0, a.pos + cote * 560.0 + dir * 60.0, a.pos + dir * 210.0, 7.0, 55.0); j.corps.gueule_ouvre = 1.2; create_tween().tween_property(j, "machoire", 1.4, 1.2); create_tween().tween_property(a, "h", 190.0, 2.2); await attends(1.2); Son.joue("soleil_avale", null, 5.0); vue.secoue(1.0)
	var w := create_tween(); w.tween_method(e.avale_soleil, 0.0, 1.0, 3.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); await w.finished; Son.joue("machoire_claque", null, 6.0, .5); create_tween().tween_property(j, "machoire", 0.0, .25); j.corps.gueule_ouvre = 1.0; Son.ambiance({}); await attends(1.2); await pense("Il fait noir."); await pense("Il ne fera plus jamais autre chose."); await noir(1.0, 1.4)
func les_etoiles() -> void:
	var a := await _astral("vide", "vol", 34.0); _monstre(1.0, Color(1, 1, 1), 9.0); var v = jeu.cosmos; v.eteint(0.0); v.oeil(0.0); v.naissance(0.0); _entre(a); a.bord = 1200.0; hud.taille = 9e6; hud.bouton("gratte", "gratte", "", false); hud.bouton("saut", "aile", "Accélérer"); jeu.chantier = a; Son.ambiance({"a_vide": .9, "m_vide": .8}); noir(0.0, 1.6); hud.dit("", "Il restait les lumières du plafond.")
	var n: int = mini(12, v.galaxies.size()); var pris := [0]; var occupe := [false]; var vis := [-1]
	a.mord.connect(func(_p: Vector3):
		var i: int = vis[0]; if i < 0 or occupe[0]: return
		var s: Dictionary = v.galaxies[i]; if a.bouche().distance_to(s.noeud.global_position) > s.rayon + a.h * 2.4: return
		occupe[0] = true; Son.joue("galaxie_avale", null, 2.0); vue.secoue(.7); create_tween().tween_property(j, "machoire", 1.1, .12); var w := create_tween(); w.tween_method(func(x: float): v.avale(i, x), 0.0, 1.0, .9).set_ease(Tween.EASE_IN); await w.finished; v.avale(i, 1.0); s.avale = true; pris[0] += 1; Son.joue("etoile_eteint", null, 0.0); create_tween().tween_property(j, "machoire", 0.0, .25); var p: int = pris[0]; create_tween().tween_method(v.eteint, (p - 1.0) / n * .9, float(p) / n * .9, 1.0); a.grandit(34.0 + 2.5 * p); occupe[0] = false
		if p == 3: hud.dit("", "Celle-là avait des gens, sûrement.")
		elif p == 7: hud.dit("", "Elles ne crient pas. C’est presque dommage.")
		elif p == 10: hud.dit("", "Tu commences à voir le fond."))
	tache = {"astre": a}
	while pris[0] < n:
		await image(); if vis[0] < 0 or v.galaxies[vis[0]].avale: vis[0] = _voisine(v.galaxies, a)
		if vis[0] >= 0: a.but = v.galaxies[vis[0]].noeud.global_position; tache["r"] = v.galaxies[vis[0]].rayon + a.h * 1.8
		hud.objectif("Éteins les galaxies  %d / %d" % [pris[0], n]); hud.croit = float(pris[0]) / n
	tache = {}; hud.dit("", "Les autres ont compris. Elles s’éteignent seules."); create_tween().tween_method(v.eteint, .9, 1.0, 3.0); Son.ambiance({"a_vide": .7, "coeur_lent": .5}); await attends(3.0); hud.croit = 1.0; hud.objectif("La dernière étoile"); var ok := [false]; tache = {"astre": a, "r": a.h * 2.2}
	while not ok[0]:
		await image(); a.but = v.derniere.global_position; var d: float = a.bouche().distance_to(a.but)
		if d < a.h * 2.6 and jeu.contexte.is_empty(): jeu.action_tient("etoile" if hud._ic.has("etoile") else "bec", "Picorer", 0.0, func(): ok[0] = true); hud.pulse("action"); tache = {"tient": true}
		elif d > a.h * 3.6 and not jeu.contexte.is_empty(): jeu.contexte = {}; tache = {"astre": a, "r": a.h * 2.2}
	tache = {}; jeu.contexte = {}; a.but = null; a.fige = true; jeu.chantier = null; hud.objectif(""); cinema(true); create_tween().tween_property(j, "machoire", .35, .2); await attends(.4); v.derniere.visible = false; Son.joue("etoile_eteint", null, 3.0, .7); create_tween().tween_property(j, "machoire", 0.0, .2); Son.ambiance({}); await noir(1.0, .15); await attends(1.6); await pense("Zéro."); await attends(.6)
func _voisine(l: Array, a: Node) -> int:
	var k := -1; var m := 1e12
	for i in l.size(): if not l[i].avale: var o: Vector3 = l[i].noeud.global_position - a.pos; var d: float = o.length() * (1.0 + .8 * (1.0 - (-a.b.z).dot(o.normalized()))); if d < m: m = d; k = i
	return k
## Assise sur son œuf dans le vide, rien ne cache ses pattes repliées : elles rentrent dans les plumes.
func _pattes(k: float) -> void: for c: String in ["cuisse_d", "cuisse_g"]: j.corps.sk.set_bone_pose_scale(j.corps._b[c], Vector3.ONE * k)
func qui_etait_la() -> void:
	var a := await _astral("vide", "vol", 34.0); _monstre(1.0, Color(1, 1, 1), 9.0); var v = jeu.cosmos; v.eteint(1.0); v.derniere.visible = false; v.oeil(0.0); v.naissance(0.0); a.pos = Vector3(0, 10, 60); _entre(a); a.fige = true; cinema(true); hud.geante = false; Son.ambiance({"a_vide": .6, "coeur_lent": .8}); noir(0.0, 2.0)
	vue.far = 9000.0; vue.plan(Vector3(46, 40, 250), Vector3(20, 34, 215), Vector3(0, 60, -600), 16.0, 58.0); await attends(2.0); await pense("Plus rien à manger. Plus rien pour voir."); await attends(.8); Son.joue("oeil_ouvre", null, 4.0); vue.secoue(.8); var w := create_tween(); w.tween_method(v.oeil, 0.0, 1.0, 5.0).set_trans(Tween.TRANS_SINE); await attends(3.0); await pense("Quelque chose te regardait."); 
	if w.is_running(): await w.finished
	await attends(1.0); await pense("Tu connais cet œil."); await pense("C’est le tien.")
	if Etat.partie["bulle"] == "laissee": await dit("Bulle", "Je t’avais dit que je te garderais une place.")
	create_tween().tween_method(v.oeil, 1.0, 0.0, 3.5).set_trans(Tween.TRANS_SINE); await attends(3.6); await pense("Il fait froid. Tu fais ce que font les poules.")
	# Couver, pondre
	a.pos = Vector3(0, 15.0, 0); a.b = Basis.IDENTITY; a.h = 34.0; a._pose(0.0); await noir(1.0, .8); a.mode = "couve"; a.set_process(false); j.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 3.6, 0)); j.corps.etat = "couve"; j.corps.en_air = 0.0; j.corps.gueule = 0.0; _pattes(.02); var bat := [true]; (func(): while bat[0] and is_instance_valid(a) and a.is_inside_tree(): j.corps.anime(get_process_delta_time() * .6); await image()).call()
	vue.plan(Vector3(46, 4, -58), Vector3(38, 5, -48), Vector3(0, 9, 0), 9.0, 46.0); Son.ambiance({"a_vide": .3, "coeur_lent": 1.0, "m_fin": .6}); noir(0.0, 1.6); await attends(1.0); cinema(false); vue.film = true; boutons(false); hud.bouton("action", "nid", "Couver"); var ok := [false]; hud.objectif("Couve"); jeu.action_tient("nid", "Couver", 5.0, func(): ok[0] = true); hud.pulse("action"); tache = {"tient": true}
	while not ok[0]: await image(); var x: float = jeu.tenu / 5.0; v.naissance(x * .5); j.corps.mats[0].set_shader_parameter("braise", 1.0 - x)
	tache = {}; jeu.contexte = {}; hud.objectif(""); boutons(false); cinema(true); vue.film = true; Son.joue("pond_univers", null, 4.0); vue.secoue(.6); create_tween().tween_method(v.naissance, .5, 1.0, 5.0); create_tween().tween_property(j, "global_position", Vector3(0, 34, 30), 4.0).set_trans(Tween.TRANS_SINE); vue.plan(Vector3(34, 14, -44), Vector3(9, 5, -20), v.oeuf, 8.0, 40.0); await attends(3.4); await pense("L’univers est encore tiède."); await pense("Quelqu’un devrait rester à côté."); bat[0] = false; await noir(1.0, 2.0); _pattes(1.0)
const GENERIQUE := [["Avant l’œuf", "Super Essence Studio"], ["Une idée du développeur", "Poule, mâchoire, renards, fermier, univers"], ["Et maintenant", "Il fait rouge. Il fait chaud."]]
func avant_l_oeuf() -> void:
	await noir(1.0, 0.0); if jeu.ici != "ferme": await jeu.va_au("ferme"); await noir(1.0, 0.0)
	hud.jauges = false; hud.geante = false; boutons(false); cinema(true); j.visible = false; jeu.heure = 6.4; var o := preload("res://scripts/oeuf.gd").new(); o.jeu = jeu; _n.append(o); jeu.add_child(o); Son.filtre(1.0); Son.ambiance({"dans_oeuf": 1.0, "coeur": .9, "m_fin": 1.0}); hud.voile(0.0, .1); o.eveille(6.0); await attends(2.0)
	for g in GENERIQUE: await attends(1.2); await hud.carton(g[0], g[1], 3.4)
	var p: Dictionary = Etat.partie["ville"]; await pense("Renards : %d.  Oies : %d.  Fermier : 1." % [int(Etat.partie["devores"]), int(Etat.partie["oies"])]); await pense("Voitures : %d.  Maisons : %d.  Immeubles : %d." % [int(p.voitures), int(p.maisons), int(p.immeubles)]); await pense("Univers : 1.")
	o.passe_ombre(7.0); Son.joue("contente", null, -4.0, .8); await attends(1.0); await pense("Dehors, quelqu’un respire au-dessus de toi."); await pense("Tu sais qui c’est, maintenant."); await attends(1.0); Etat.partie["fini"] = int(Etat.partie["fini"]) + 1; Etat.partie["atteint"] = ETAPES.size() - 1; Etat.sauve(); Etat.nouvelle(); Etat.sauve(); await noir(1.0, 2.0); Son.filtre(0.0); fini = true; tache = {"fin": true}; jeu.fin_atteinte.emit()
