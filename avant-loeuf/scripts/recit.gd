extends Node
## L’histoire, étape par étape. Chaque étape remet le monde en place elle-même : on peut reprendre n’importe où.
signal mange(quoi: String)
signal gratte(p: Vector3)
signal devoree
const ETAPES := ["ouverture", "eclosion", "premiers_grains", "buse", "grandir", "rang", "bain", "ponte", "seau_bleu", "perchoir", "sous_le_plancher", "graine_noire", "rien_n_a_de_gout", "nuit_du_renard", "fais_la_poule", "les_trois_ombres", "libre_ferme"]
var jeu: Node3D
var libre := false
var tache := {}                       # ce qu’on attend du joueur : lu par le robot de test
var j: CharacterBody3D
var hud: CanvasLayer
var vue: Camera3D
var _n: Array = []                    # objets à retirer en fin d’étape
var fini := false

func lance() -> void:
	j = jeu.joueuse; hud = jeu.hud; vue = jeu.vue
	if int(Etat.partie["etape"]) >= ETAPES.size(): Etat.partie["etape"] = ETAPES.size() - 1
	while true:
		var i := int(Etat.partie["etape"]); Etat.partie["chapitre"] = [1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 3, 3, 4, 4, 4, 4, 5][i]; cinema(false); hud.jauges = i >= 4; jeu.gloutonne = i >= 13
		if i >= 9: jeu.parti("Rousse")
		if i > 0: Etat.sauve()
		hud.bouton("gratte", "gratte", "Gratter", i >= 4); hud.bouton("saut", "aile", "Battre", i >= 2); hud.bouton("cri", "cri", "", i >= 2)
		await call(ETAPES[i]); nettoie()
		if i + 1 >= ETAPES.size(): return
		Etat.partie["etape"] = i + 1

func nettoie() -> void:
	for n in _n: if is_instance_valid(n): n.queue_free()
	_n.clear(); jeu.contexte = {}; hud.avance = 0.0; hud.but = null; hud.objectif(""); tache = {}
func image() -> void: await get_tree().process_frame
func attends(t: float) -> void: await jeu.pause(t)
func dit(n: String, t: String) -> void: hud.dit(n, t); await attends(hud.duree(t))
func pense(t: String) -> void: await dit("", t)
func cinema(o: bool) -> void:
	hud.bandes = o; j.bloquee = o; if o: hud.relache_tout()
	if not o: vue.rend()
func noir(a: float, t := .6) -> void: await hud.voile(a, t)
func boutons(o: bool) -> void: for b in hud._boutons: if b != "pause": hud._boutons[b].vis = o

## Attend que le joueur soit au point p.
func rejoins(p: Vector3, r: float, texte: String) -> void:
	hud.objectif(texte); hud.but = p; tache = {"va": p, "r": r}
	while Vector2(j.global_position.x - p.x, j.global_position.z - p.z).length() > r or absf(j.global_position.y - p.y) > 1.4: await image()
	hud.but = null; tache = {}
## Attend une action tenue (ou simple si t = 0).
func tient(icone: String, label: String, t: float, texte: String, ou = null, r := 1.0, pose := "") -> void:
	var ok := [false]; hud.objectif(texte); hud.but = ou; jeu.action_tient(icone, label, t, func(): ok[0] = true, ou, r); if pose != "": jeu.contexte["pose"] = pose
	tache = {"va": ou, "r": r * .7, "tient": true} if ou != null else {"tient": true}
	while not ok[0]: await image()
	jeu.contexte = {}; hud.but = null; hud.avance = 0.0; tache = {}
func place(a: String, p: Vector3, c := 0.0) -> void: j.devient(a); jeu.aspect(); j.visible = true; j.place(p + Vector3.UP * .02, c); vue.derriere(c); vue.rend()

# ================================================================ 1. L’oeuf
func ouverture() -> void:
	hud.jauges = false; boutons(false); cinema(true); j.visible = false; jeu.heure = 23.4; Son.ambiance({"a_nuit": 1.0}); await noir(1.0, 0.0)
	var o := preload("res://scripts/oeuf.gd").new(); o.jeu = jeu; _n.append(o)
	# La nuit où c’est tombé
	var c: Vector3 = jeu.au_sol(Vector3(16, 0, 30)); vue.plan(c + Vector3.UP * 2.2, c + Vector3(-3, 1.4, -5), jeu.au_sol(Vector3.ZERO) + Vector3.UP * 7.0, 11.0, 50.0); noir(0.0, 2.2)
	await attends(1.6); await pense("Quelque chose a pondu l’univers.")
	await pense("Il revient parfois voir s’il est mûr. Il en tombe des miettes.")
	var t := Accessoires.trainee(); jeu.add_child(t); _n.append(t); var a := Vector3(-46, 78, -120); var b: Vector3 = jeu.lieu("graine"); t.global_position = a; t.quaternion = Quaternion(Vector3.UP, (a - b).normalized()); Son.joue("graine_mange", null, -8.0, .6)
	var w := create_tween(); w.tween_property(t, "global_position", b, 1.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); await w.finished; t.visible = false; Son.joue("coquille_cede", b, 4.0, .45); vue.secoue(1.3); jeu.ciel.eclair(); jeu.fx.bouffee(b + Vector3(0, .2, 1.5), 5.0); jeu.fx.braise(b + Vector3(0, .5, 1.8), 4.0); await attends(.7); Son.joue("chien_loin", c + Vector3(20, 0, -10)); await attends(1.5); await noir(1.0, 1.0)
	# Dedans
	jeu.heure = 6.4; add_child(o); Son.filtre(1.0); Son.ambiance({"dans_oeuf": 1.0, "coeur": 1.0, "m_film": .7}); hud.voile(0.0, .1); o.eveille(4.5); await attends(3.5)
	await pense("Il fait rouge. Il fait chaud."); o.passe_ombre(6.0); Son.joue("contente", null, -4.0, .8); await pense("Dehors, quelqu’un respire au-dessus de toi."); await attends(.6); Son.joue("contente", null, -2.0, .85)
	o.actif = true; tache = {"oeuf": o}; await o.fini; tache = {}; Son.ambiance({"a_poulailler": .8, "a_aube": .4, "m_film": .8}); hud.avance = 0.0
	await _naissance(o)

func _naissance(o: Node) -> void:
	var nid: Vector3 = jeu.lieu("nid_2"); nid.y = jeu.hauteur_sol(nid + Vector3.UP * .15, .25); var bas := Accessoires.oeuf(1); var haut := Accessoires.oeuf(2); jeu.add_child(bas); jeu.add_child(haut); _n.append_array([bas, haut]); bas.global_position = nid + Vector3(0, .03, 0); bas.rotation = Vector3(.12, 0, .20); haut.global_position = nid + Vector3(.055, .022, .045); haut.rotation = Vector3(2.3, .4, .5)
	for i in 3: var e := Accessoires.oeuf(); jeu.add_child(e); _n.append(e); e.global_position = nid + Vector3([-.07, -.045, .02][i], .022, [.0, -.06, -.075][i]); e.rotation = Vector3(1.4, i * 1.9, .1)
	var l := OmniLight3D.new(); l.light_color = Color(1, .82, .6); l.light_energy = .8; l.omni_range = 1.8; jeu.add_child(l); _n.append(l); l.global_position = nid + Vector3(.35, .55, .6)
	j.devient("poussin"); j.visible = true; j.place(nid + Vector3(0, .01, .008), PI); j.corps.mats[0].set_shader_parameter("boue", .5); j.fait("dort", 60.0); jeu.cache(jeu.poules[0]); var m = jeu.poules[0]; jeu.montre(m, nid + Vector3(-.22, .0, .16), -PI * .75); m.libre = false; m.dirigee = true; m.corps.etat = "couve"; m.corps.regard = nid + Vector3(0, .05, 0)
	vue.plan(nid + Vector3(.17, .16, .36), nid + Vector3(.10, .10, .25), nid + Vector3(0, .045, 0), 9.0, 34.0); o.visible = false; hud.voile(1.0, 0.0, Color(1, .95, .86)); hud.voile(0.0, 2.6, Color(1, .95, .86))
	await attends(2.4); j.fait("couve", 60.0); Son.joue("pepie", j.global_position, 2.0); j.corps.crie(.3); await attends(1.2); m.corps.crie(.4); Son.joue("contente", m.global_position, 3.0); await attends(1.0); j.lache(); j.corps.regard = m.tete_m(); Son.joue("pepie_content", j.global_position, 2.0); j.corps.crie(.4)
	vue.plan(nid + Vector3(.05, .05, .17), nid + Vector3(.13, .07, .24), m, 6.5, 48.0, Vector3(.04, .24, .0)); await attends(1.0); await dit("Rousse", "Te voilà. Dix-huit."); await dit("Rousse", "Reste sous mon aile. Et ne gratte jamais sous le plancher."); await hud.carton("Avant l’œuf", "Chapitre 1 : la basse-cour", 2.6); await noir(1.0, .8); j.corps.regard = null

# ================================================================ 2. La basse-cour
func _famille() -> void:
	var m = jeu.poules[0]; jeu.troupeau(); jeu.montre(m, jeu.pose(Vector3(1.5, 0, 5.2)), 2.4)
	for i in 3: jeu.montre(jeu.poussins[i], jeu.pose(Vector3(1.2 + i * .25, 0, 4.7)), 1.0); jeu.poussins[i].suit = m; jeu.poussins[i].ecart = .28 + .1 * i
func eclosion() -> void:
	jeu.heure = 8.2; await noir(1.0, 0.0); _famille(); var m = jeu.poules[0]; m.dirigee = true; place("poussin", jeu.pose(Vector3(3.2, 0, 4.6)), -1.0); j.corps.mats[0].set_shader_parameter("boue", 0.0); boutons(false); Son.ambiance({"a_jour": .8, "m_ferme": .8}); noir(0.0, 1.2); await attends(.8); hud.dit("", "Le monde est immense. Elle, elle est chaude.")
	m.corps.etat = "picore"; await rejoins_m(m, .55, "Rejoins ta mère : pousse le manche à gauche, tourne la vue à droite")
	Son.joue("contente", m.global_position); m.corps.crie(.4)
	for p in [Vector3(5.6, 0, 7.4), Vector3(7.6, 0, 4.6)]: m.corps.etat = "auto"; m.va(jeu.pose(p), .55); Son.joue("contente", m.global_position); hud.objectif("Suis-la"); await m.arrive; m.corps.etat = "alerte"; await rejoins_m(m, .6, "Suis-la")
func rejoins_m(m: Node3D, r: float, t: String) -> void:
	hud.objectif(t); tache = {"va": m, "r": r * .8}
	while m.plat(j.global_position) > r: hud.but = m.global_position + Vector3.UP * .1; await image()
	hud.but = null; tache = {}
func premiers_grains() -> void:
	jeu.heure = 9.5; if j.age != "poussin" or not jeu.poules[0].visible: _famille(); place("poussin", jeu.pose(Vector3(7.0, 0, 5.4)), 0.0); noir(0.0, .8)
	var m = jeu.poules[0]; m.dirigee = true; if m.plat(Vector3(7.6, 0, 4.6)) > 2.0: m.place(jeu.pose(Vector3(7.6, 0, 4.6)), 1.0)
	boutons(false); hud.bouton("action", "bec", "Picorer"); hud.pulse("action"); m.corps.etat = "gratte"; Son.ambiance({"a_jour": .8, "m_ferme": .8}); await attends(1.1); var c: Vector3 = m.global_position + Vector3(.4, 0, .5); jeu.fx.seme(c, 14, .38, func(q): return jeu.hauteur_sol(q, .3)); Son.joue("contente", m.global_position); m.corps.crie(.4); await dit("Rousse", "Tuk, tuk. C’est là. Mange.")
	await mange_grains(6, "Picore les grains"); m.corps.etat = "alerte"; await dit("Rousse", "Bien. Tu as le coup de bec de ta grand-mère.")
func mange_grains(n: int, t: String) -> void:
	tache = {"grain": true}
	for i in n:
		hud.objectif("%s  %d / %d" % [t, i, n]); if jeu.fx.grains.size() < 3: jeu.fx.seme(j.global_position, 6, .5, func(q): return jeu.hauteur_sol(q, .3))
		var k: int = jeu.fx.proche(j.global_position, 9.0); hud.but = jeu.fx.grains[k] if k >= 0 else null; await mange
	hud.objectif(""); hud.but = null; tache = {}
func buse() -> void:
	jeu.heure = 11.0; if j.age != "poussin" or not jeu.poules[0].visible: _famille(); place("poussin", jeu.pose(Vector3(3.0, 0, 7.8)), 0.0); noir(0.0, .8)
	boutons(true); hud.bouton("gratte", "gratte", "", false); var m = jeu.poules[0]; m.dirigee = true; m.corps.etat = "picore"; Son.ambiance({"a_jour": .7, "a_vent_ble": .4}); if m.plat(j.global_position) < 4.0: m.va(jeu.pose(Vector3(j.global_position.x - signf(j.global_position.x) * 5.5, 0, 6.0)), 1.6); await m.arrive
	while true:
		var b := preload("res://scripts/buse.gd").new(); b.jeu = jeu; jeu.add_child(b); _n.append(b); await attends(1.0); Son.joue("alerte_ciel", m.global_position, 3.0); m.corps.etat = "alerte"; m.corps.crie(1.0); for p in jeu.poules.slice(1): p.panique(j.global_position, 3.0)
		hud.dit("Rousse", "La buse ! Sous moi, vite !"); m.fait("couve"); Son.ambiance({"m_renard": .8, "a_vent_ble": .4}); hud.objectif("Cache-toi sous ta mère"); tache = {"va": m, "r": .22}; var t := 0.0; var ok := false
		while t < 11.0:
			t += get_process_delta_time(); b.serre = t / 11.0; hud.but = m.global_position + Vector3.UP * .2
			if m.plat(j.global_position) < .42: ok = true; break
			await image()
		hud.but = null; tache = {}
		if ok: Son.joue("contente", m.global_position); b.queue_free(); break
		Son.joue("alerte_ciel", j.global_position, 5.0); Son.joue("aile", j.global_position, 5.0, .6); vue.secoue(1.0); await noir(1.0, .15); b.queue_free(); await pense("Les serres se sont refermées. Dix-sept."); place("poussin", jeu.pose(Vector3(3.0, 0, 7.8)), 0.0); m.place(jeu.pose(Vector3(-2.5, 0, 6.0)), 0.0); await noir(0.0, .8)
	j.bloquee = true; j.fait("couve", 99.0); var c: Vector3 = j.global_position + (j.global_position - m.global_position).normalized() * .9; vue.film = true; vue.plan(c + Vector3.UP * .16, c + Vector3(0, .24, 0), m, 5.0, 40.0, Vector3(0, .13, 0)); await attends(1.4); await dit("Rousse", "Tout le monde a faim, ici-bas. Retiens ça."); await noir(1.0, .9); j.lache(); vue.rend(); j.bloquee = false

func _adulte(p: Vector3, c := 0.0, h := 9.0) -> void:
	jeu.heure = h; for q in jeu.poussins: jeu.cache(q)
	jeu.troupeau(); place("poule", jeu.pose(p), c); Son.ambiance({"a_jour": .8, "m_ferme": .7}); boutons(true)
func grandir() -> void:
	await noir(1.0, .3); _adulte(Vector3(-3.0, 0, 7.0), -.6, 9.0); await hud.carton("Vingt semaines plus tard", "Le duvet est parti. Les plumes sont là.", 2.0); noir(0.0, 1.0); cinema(true); var c: Vector3 = j.global_position; vue.plan(c + Vector3(-.9, .22, -1.1), c + Vector3(-.7, .5, -.85), j, 4.2, 40.0, Vector3.UP * .27); await attends(1.2); j.fait("chante", 1.4); Son.joue("caquet", c); await attends(3.0); j.lache(); cinema(false)
	hud.pulse("gratte"); hud.dit("", "Une poule gratte. C’est toute sa philosophie."); tache = {"ver": true}
	for i in 3:
		while true:
			hud.objectif("Gratte la terre, puis picore les vers  %d / 3" % i); hud.but = jeu._vers[0][1] if not jeu._vers.is_empty() else null; var q = await mange
			if q == "ver": break
	tache = {}; hud.but = null
func rang() -> void:
	if not jeu.poules[2].visible or j.age != "poule": _adulte(Vector3(-2.0, 0, 6.5), 0.0, 10.5); noir(0.0, .6)
	var g = jeu.poules[2]; g.dirigee = true; var c: Vector3 = jeu.pose(jeu.lieu("mangeoire") + Vector3(0, 0, .9)); g.va(c, 1.4); await rejoins(c, 1.7, "Va manger à la mangeoire"); cinema(true); j.lache(); g.stop(); g.vers(j.global_position); j.cap = atan2(-(g.global_position.x - j.global_position.x), -(g.global_position.z - j.global_position.z)); g.corps.etat = "alerte"; g.corps.regard = j.tete(); var m: Vector3 = (g.global_position + j.global_position) * .5; var face: Vector3 = g.global_position - j.global_position; face.y = 0.0; face = face.normalized(); var cote: Vector3 = face.rotated(Vector3.UP, PI / 2)
	if (m - jeu.lieu("mangeoire")).dot(cote) < 0.0: cote = -cote
	g.place(jeu.pose(m + face * .36), atan2(face.x, face.z)); j.place(jeu.pose(m - face * .36) + Vector3.UP * .01, atan2(-face.x, -face.z)); g.dirigee = true; g.corps.etat = "alerte"; m = jeu.pose(m); vue.plan(m + cote * 1.75 + Vector3.UP * .38, m + cote * 1.35 + Vector3.UP * .30, m + Vector3.UP * .27, 4.0, 46.0); Son.joue("alerte_sol", g.global_position); await dit("Griffue", "La mangeoire, c’est par ordre. Et toi, tu es la dernière."); await pense("Frappe quand l’anneau est presque plein.")
	hud.bandes = false; boutons(false); hud.bouton("action", "bec", "Frapper"); var a := 0; var b := 0
	while a < 3 and b < 3:
		var d := randf_range(.75, 1.15); var t := 0.0; var ok := [0]; var pc := [0.0]; hud.objectif("Duel  %d à %d" % [a, b]); await attends(randf_range(.35, .9)); g.corps.etat = "alerte"; j.bloquee = false; jeu.action_tient("bec", "Frapper", 0.0, func(): ok[0] = 1 if pc[0] > .70 else -1); tache = {"duel": true}
		while t < d * 1.05 and ok[0] == 0:
			t += get_process_delta_time(); hud.avance = t / d; pc[0] = t / d; tache["pret"] = t / d > .80; j.commande = Vector2.ZERO; if t / d > .70: hud._boutons.action.pulse = maxf(hud._boutons.action.pulse, .25)
			await image()
		j.bloquee = true; hud.avance = 0.0; tache = {}
		if ok[0] == 0 and t >= d: ok[0] = -1
		if ok[0] > 0: a += 1; j.fait("picore", .4); await attends(.13); Son.joue("panique", g.global_position, -2.0); jeu.fx.plumes(g.tete_m(), jeu.couleur("noire"), .5); g.vy = 1.5; vue.secoue(.35)
		else: b += 1; g.corps.etat = "picore"; await attends(.16); Son.joue("alerte_sol", j.global_position, 0.0, 1.1); jeu.fx.plumes(j.tete(), jeu.couleur("rousse"), .5); j.corps.crie(.4); vue.secoue(.5)
		await attends(.35)
		g.corps.etat = "alerte"
	jeu.contexte = {}; cinema(false); boutons(true)
	if a >= 3: Etat.partie["rang"] = 2; g.dirigee = false; g.panique(j.global_position, 3.0); await dit("Griffue", "Ça va, ça va. Passe devant."); Etat.partie["vu"]["duel"] = 1
	else: g.corps.etat = "auto"; g.dirigee = false; await dit("Griffue", "Mange les miettes."); Etat.partie["vu"]["duel"] = 0
	jeu.fx.seme(c, 12, .4, func(q): return jeu.hauteur_sol(q, .3)); await mange_grains(4, "Mange à ta faim")
func bain() -> void:
	if j.age != "poule" or not jeu.poules[1].visible: _adulte(Vector3(0, 0, 6.5), 0.0, 14.0); noir(0.0, .6)
	jeu.heure = 14.0; var p: Vector3 = jeu.pose(jeu.lieu("poussiere")); var d = jeu.poules[5]; d.dirigee = true; d.place(jeu.pose(p + Vector3(.75, 0, .3)), 1.0); d.corps.etat = "poussiere"; hud.dit("Bulle", "Viens, la terre est tiède."); var k := [true]; _poudre(k); await tient("poussiere", "Se rouler", 4.0, "Prends un bain de poussière : garde le bouton appuyé", p, .8, "poussiere"); k[0] = false; Son.joue("secoue", j.global_position); jeu.fx.bouffee(j.global_position + Vector3.UP * .2, 1.6); await dit("Bulle", "On dit que ça enlève les poux. Moi, c’est pour la joie."); d.dirigee = false; Etat.partie["forme"] = 1.0
func _poudre(k: Array) -> void:
	while k[0]: await attends(.22); if j.geste == "poussiere": jeu.fx.bouffee(j.global_position + Vector3(randf_range(-.2, .2), .05, randf_range(-.2, .2)), 1.1); Son.joue("aile", j.global_position, -14.0, .8)
func ponte() -> void:
	if j.age != "poule" or not jeu.poules[1].visible: _adulte(Vector3(0, 0, 5.5), 0.0, 15.0); noir(0.0, .6)
	jeu.heure = 15.5; await pense("Quelque chose de rond et d’urgent. Le nid."); var n: Vector3 = jeu.lieu("nid_2"); n.y = jeu.hauteur_sol(n + Vector3.UP * .15, .25); await rejoins(n, .75, "Monte la rampe et rejoins ton nid"); cinema(true); await noir(1.0, .3); j.place(n + Vector3.UP * .01, PI); j.fait("couve", 99.0); vue.plan(n + Vector3(.5, .42, .95), n + Vector3(.32, .34, .8), j, 9.0, 40.0, Vector3.UP * .16); await noir(0.0, .5)
	hud.bandes = false; j.bloquee = false; boutons(false); await tient("nid", "Pousser", 4.5, "Ponds ton œuf : garde le bouton appuyé"); j.bloquee = true; j.fait("alerte", 99.0); Son.joue("pond", j.global_position); var e := Accessoires.oeuf(); jeu.add_child(e); _n.append(e); e.global_position = n + Vector3(.0, .025, .10); e.rotation.x = 1.45; await attends(.5); j.fait("chante", 3.0); Son.joue("caquet", j.global_position, 2.0); Etat.partie["oeufs"] += 1; vue.plan(n + Vector3(.18, .18, .55), n + Vector3(.12, .12, .42), e, 4.5, 38.0, Vector3(0, .05, 0)); await attends(3.2); await pense("Il est tiède. Il est à toi."); await attends(.4)
	jeu.monde.ouvre("porte", true); Son.joue("porte_bois", jeu.lieu("porte")); var f = jeu.fermier; jeu.montre(f, jeu.pose(n + Vector3(.15, 0, 1.9), .8), 0.0); f.libre = false; f.porte(false); Son.joue("pas_homme", f.global_position); vue.plan(n + Vector3(-.45, .25, .5), n + Vector3(-.4, .28, .55), f, 6.0, 62.0, Vector3.UP * 1.25); j.lache(); j.corps.regard = f.global_position + Vector3.UP * 1.5; await dit("Le fermier", "Dix-huit poules, dix-sept œufs."); Son.joue("homme_marmonne", f.global_position); e.visible = false; await dit("Le fermier", "Y en a une qui ne pond plus."); await noir(1.0, .8); jeu.cache(f); jeu.monde.ouvre("porte", false); j.corps.regard = null; cinema(false)
func seau_bleu() -> void:
	await noir(1.0, 0.0); _adulte(Vector3(2.4, 0, 6.0), .6, 18.4); cinema(true); Son.ambiance({"a_soir": .9, "m_nuit": .5}); var m = jeu.poules[0]; m.dirigee = true; jeu.montre(m, jeu.pose(Vector3(1.2, 0, 5.4)), -1.2); m.dirigee = true; var f = jeu.fermier; jeu.montre(f, jeu.pose(Vector3(5.5, 0, 9.0)), 0.0); f.libre = true; jeu.monde.ouvre("portail", true); noir(0.0, 1.0); m.corps.regard = j.tete(); j.cap = atan2(-(m.global_position.x - j.global_position.x), -(m.global_position.z - j.global_position.z)); var c: Vector3 = (m.global_position + j.global_position) * .5; vue.plan(c + Vector3(-.5, .3, 1.7), c + Vector3(-.3, .3, 1.4), c + Vector3.UP * .28, 7.0, 40.0); await attends(1.0); await dit("Rousse", "Je ne ponds plus depuis la lune dernière."); f.va(m.global_position + Vector3(.5, 0, .3), 1.1, .35); await dit("Rousse", "Écoute. Quoi qu’il arrive, ne gratte pas sous le plancher.")
	vue.plan(c + Vector3(-1.9, .28, 1.2), c + Vector3(-2.3, .34, 1.6), m, 8.0, 52.0, Vector3.UP * .5); if f.but != null: await f.arrive
	Son.joue("panique", m.global_position, 2.0); f.prend(m); jeu.fx.plumes(m.global_position, jeu.couleur("rousse"), .8); for p in jeu.poules.slice(1): p.panique(f.global_position, 2.0)
	await attends(.8); f.va(jeu.pose(jeu.lieu("portail")), 1.15, .6); await dit("Le fermier", "Allez, viens ma vieille."); vue.plan(j.global_position + Vector3(-.4, .55, .7), j.global_position + Vector3(-.3, .5, .6), f, 7.0, 34.0, Vector3.UP * .8); if f.but != null: await f.arrive
	Son.joue("verrou", jeu.lieu("portail")); f.va(jeu.au_sol(jeu.lieu("maison_porte")), 1.3, 1.0); await attends(2.6); await noir(1.0, 1.4); f.proie = null; jeu.cache(m); jeu.cache(f); jeu.parti("Rousse"); jeu.monde.ouvre("portail", false); await pense("Dix-sept."); cinema(false)
func perchoir() -> void:
	await noir(1.0, 0.0); _adulte(Vector3(1.0, 0, 7.0), 0.0, 20.2); Son.ambiance({"a_soir": 1.0, "m_nuit": .4}); noir(0.0, 1.2); await pense("La nuit tombe vite quand on compte une place vide."); var t: Vector3 = jeu.lieu("perchoir") if not (jeu.monde.LIEUX.get("perchoir") is Array) else jeu.perchoir(1); t.y = jeu.hauteur_sol(Vector3(t.x, jeu.lieu("nid_2").y, t.z), .4); jeu.va_heure(20.9, 30.0); await rejoins(t, 1.5, "Rentre au poulailler avant la nuit"); cinema(true); await noir(1.0, .6)
	jeu.heure = 22.3; jeu.troupeau(false); jeu.monde.ouvre("trappe", false); var p: Vector3 = jeu.perchoir(0); j.place(p, PI); j.fait("couve", 999.0); j.corps.sol = Callable(); Son.ambiance({"a_poulailler": 1.0, "a_nuit": .4}); vue.plan(p + Vector3(.9, .35, 1.6), p + Vector3(.6, .3, 1.35), p + Vector3(.35, .14, 0), 14.0, 42.0); await noir(0.0, 1.4); Son.joue("roucoule_nuit", p); await dit("Duchesse", "Elle avait douze ans. C’est vieux, douze ans."); await dit("Griffue", "Elle savait, pour ce qui est tombé."); await dit("Duchesse", "Tais-toi. On ne parle pas de la chose sous le plancher."); await dit("Bulle", "Des fois, je l’entends."); await noir(1.0, 1.5); j.corps.sol = j._sol; j.lache(); cinema(false); Etat.partie["jour"] += 1

# ================================================================ 3. La graine noire
func sous_le_plancher() -> void:
	await noir(1.0, 0.0); await hud.carton("Chapitre 2", "La graine noire", 2.0); jeu.heure = 1.5; jeu.troupeau(false); place("poule", jeu.pose(jeu.lieu("nid_2") + Vector3(.2, .0, 1.3), .5), PI); boutons(true); jeu.monde.ouvre("trappe", true); Son.ambiance({"a_nuit": .8, "graine_pulse": .35, "m_nuit": .5}); await noir(0.0, 2.0); await pense("Un battement. Il ne vient pas de toi."); await dit("", "Il vient d’en dessous.")
	var f = jeu.fermier; jeu.montre(f, jeu.pose(Vector3(8.5, 0, 5.5)), 0.0); f.porte(true); _ronde(f); hud.dit("", "Quelqu’un marche dehors, avec une lanterne."); var s: Vector3 = jeu.lieu("sous_poulailler"); s.y = jeu.hauteur_sol(s + Vector3.UP * .1, .3); var vu := 0.0; hud.objectif("Sors par la trappe et glisse-toi sous le poulailler, hors de la lumière"); hud.but = s; tache = {"va": s, "r": 1.1}
	while Vector2(j.global_position.x - s.x, j.global_position.z - s.z).length() > 1.5 or j.global_position.y > s.y + .35:
		await image(); var d := j.global_position.distance_to(s); Son.ambiance({"a_nuit": .7, "graine_pulse": clampf(1.1 - d * .11, .25, 1.0), "m_nuit": .5})
		if f.voit(j.tete()): vu += get_process_delta_time(); f.stop(); f.vers(j.global_position); hud.avance = vu / 1.6
		else: vu = maxf(0.0, vu - get_process_delta_time() * .6); hud.avance = vu / 1.6 if vu > 0.0 else 0.0
		if vu > 1.6: vu = 0.0; hud.avance = 0.0; cinema(true); vue.plan(j.global_position + Vector3(.3, .3, .9), j.global_position + Vector3(.2, .3, .8), f, 3.0, 50.0, Vector3.UP * 1.2); await dit("Le fermier", "Qu’est-ce que tu fiches dehors, toi ? Au lit."); await noir(1.0, .4); place("poule", jeu.pose(jeu.lieu("nid_2") + Vector3(.2, .0, 1.3), .5), PI); f.place(jeu.pose(Vector3(8.5, 0, 5.5))); cinema(false); hud.objectif("Glisse-toi sous le poulailler sans te faire voir"); await noir(0.0, .6)
	hud.but = null; hud.avance = 0.0; tache = {}
func _ronde(f: Node3D) -> void:
	var l := [Vector3(8.5, 0, 5.5), Vector3(-1.0, 0, 8.2), Vector3(-9.0, 0, 5.0), Vector3(-1.0, 0, 8.6)]; var i := 0
	while is_instance_valid(f) and f.visible and Etat.partie["etape"] == 10:
		if f.but == null: i = (i + 1) % 4; await attends(randf_range(1.2, 2.6)); f.va(jeu.pose(l[i]), .85, .5); if randf() < .4: Son.joue("siffle", f.global_position, -4.0)
		await attends(.3)
func graine_noire() -> void:
	var g: Vector3 = jeu.lieu("graine"); g.y = jeu.hauteur_sol(g + Vector3.UP * .1, .3)
	if j.global_position.distance_to(g) > 5.0: jeu.heure = 1.7; jeu.troupeau(false); place("poule", jeu.pose(g + Vector3(1.2, .1, .9), .3), .8); boutons(true); noir(0.0, .8)
	jeu.cache(jeu.fermier); Son.ambiance({"graine_pulse": 1.0, "m_graine": .8, "a_nuit": .25}); var s := Accessoires.graine(); jeu.add_child(s); _n.append(s); s.global_position = g + Vector3(0, -.05, 0); s.rotation = Vector3(.5, 0, .35); var bat := [true]; _pouls(s, bat); await rejoins(g, .75, "Approche"); hud.pulse("gratte"); tache = {"gratte": g}; var mots := ["Plus bas.", "Tu y es presque.", "Elle t’attendait."]
	for i in 6: hud.objectif("Gratte  %d / 6" % i); await gratte; s.global_position.y = g.y - .05 + .012 * (i + 1); if i % 2 == 1: hud.dit("", mots[i / 2]); Son.joue("roucoule_nuit", g, -6.0, .5)
	tache = {}; j.lache(); await tient("graine", "Avaler", 0.0, "C’est interdit", g, .9)
	cinema(true); j.lache(); j.place(g + Vector3(0, .01, .30), 0.0); vue.plan(_vers_face(g, .62, .16), _vers_face(g, .46, .13), g + Vector3(0, .13, .10), 4.0, 44.0); await attends(.9); j.fait("picore", .6, g); await attends(.18); bat[0] = false; s.visible = false; Son.joue("graine_mange", null, 2.0); Son.ambiance({"m_graine": 1.0}); await attends(.7); j.fait("alerte", 99.0); await attends(1.3)
	# La mue
	var rouge := OmniLight3D.new(); rouge.light_color = Color(1, .10, .04); rouge.omni_range = 1.6; rouge.light_energy = 0.0; jeu.add_child(rouge); _n.append(rouge); rouge.global_position = g + Vector3(.22, .05, -.18); create_tween().tween_property(rouge, "light_energy", .55, 1.6)
	Etat.partie["graines"] = 1; var mc: ShaderMaterial = j.corps.mats[1]; var mp: ShaderMaterial = j.corps.mats[0]; vue.plan(j.tete() + Vector3(.17, .02, -.12), j.tete() + Vector3(.115, .015, -.07), j.tete() + Vector3(0, .012, .0), 5.0, 30.0); mc.set_shader_parameter("lueur", Color(1, .05, .02)); mc.set_shader_parameter("iris", Color(.004, .002, .003)); create_tween().tween_method(func(x: float): mc.set_shader_parameter("lueur_force", x), 0.0, 1.6, 1.8); Son.joue("mue", null, 2.0); await attends(1.7)
	for k in 5:
		vue.secoue(.7); j.fait(["porte", "alerte"][k % 2], 9.0); j.corps.mats[0].set_shader_parameter("gonfle", .3); jeu.fx.braise(j.global_position + Vector3.UP * .2, 1.0); jeu.fx.plumes(j.global_position + Vector3.UP * .25, jeu.couleur("rousse"), .5); if Etat.reglages["vibre"]: Input.vibrate_handheld(90)
		await attends(.32)
	mp.set_shader_parameter("braise", .8); j.fait("alerte", 99.0); vue.plan(_vers_face(j.global_position, 1.15, .16), _vers_face(j.global_position, .80, .20), j, 1.6, 50.0, Vector3.UP * .27); create_tween().tween_property(rouge, "light_energy", 1.1, .15); create_tween().tween_property(j, "machoire", .55, .10); Son.joue("machoire_ouvre", null, 2.0); vue.secoue(1.2); await attends(.55); create_tween().tween_property(j, "machoire", 0.0, .15); Son.joue("machoire_claque", null, 2.0); await attends(.25); await noir(1.0, .1); Son.coupe_tout(.4); await attends(1.6); await pense("Tu as mangé ce qu’il ne fallait pas."); await pense("Tu as encore faim."); mp.set_shader_parameter("braise", 0.0); j.lache(); cinema(false); Etat.partie["jour"] += 1
## Un point de caméra devant la poule, du côté où rien ne la cache.
func _vers_face(p: Vector3, d: float, h: float) -> Vector3:
	var c := p + Vector3.UP * .22; var mieux := p + Vector3(d * .5, h, -d * .85); var note := -1.0
	for a in [30.0, -30.0, 12.0, -12.0, 52.0, -52.0, 78.0, -78.0]:
		var q: Vector3 = p + Vector3(0, h, -d).rotated(Vector3.UP, deg_to_rad(a)); var r := get_viewport().get_camera_3d().get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + (q - c) * 1.15, 1)); var l: float = 1.0 if r.is_empty() else c.distance_to(r.position) / (c.distance_to(q) * 1.15)
		if l > note + .02: note = l; mieux = q if r.is_empty() else c.lerp(q, l * .85)
	return mieux
func _pouls(s: MeshInstance3D, k: Array) -> void:
	var t := 0.0
	while k[0] and is_instance_valid(s): t = fmod(t + get_process_delta_time(), 1.05); var p := exp(-t * 6.0) + .6 * exp(-absf(t - .28) * 13.0); s.material_override.set_shader_parameter("pouls", p); (s.get_node("lueur") as OmniLight3D).light_energy = .25 + 1.4 * p; await image()

# ================================================================ 4. La nuit du renard
func rien_n_a_de_gout() -> void:
	await noir(1.0, 0.0); await hud.carton("Chapitre 3", "La nuit du renard", 2.0); _adulte(Vector3(-1.5, 0, 6.5), 0.0, 8.0); jeu.aspect(); Son.ambiance({"a_jour": .7, "m_nuit": .5}); noir(0.0, 1.2); jeu.fx.seme(jeu.pose(Vector3(-1.5, 0, 5.4)), 16, .7, func(q): return jeu.hauteur_sol(q, .3)); await mange_grains(3, "Mange"); await pense("Le grain n’a plus de goût. La terre non plus."); for p in jeu.poules: if p.visible: p.corps.regard = j.tete()
	await dit("Bulle", "Pourquoi tes yeux sont noirs ?")
	var f = jeu.fermier; jeu.montre(f, jeu.pose(Vector3(5.0, 0, 9.0)), 0.0); f.porte(false); f.va(j.global_position + (f.global_position - j.global_position).normalized() * 1.5, 1.2, .3); hud.objectif("Laisse venir le fermier"); await f.arrive; f.vers(j.global_position); Son.joue("grain_jete", f.global_position); jeu.fx.seme(j.global_position, 12, .6, func(q): return jeu.hauteur_sol(q, .3)); await dit("Le fermier", "Dix-sept. Toi, tu as bonne mine."); await pense("Il ne sait pas."); f.va(jeu.pose(Vector3(9.0, 0, 8.5)), 1.2); hud.objectif(""); await jeu.va_heure(21.4, 9.0); jeu.cache(f)
func nuit_du_renard() -> void:
	if j.age != "poule" or not jeu.poules[1].visible: await noir(1.0, 0.0); _adulte(Vector3(0, 0, 6.5), 0.0, 21.4); noir(0.0, 1.0)
	jeu.cache(jeu.fermier); jeu.heure = 22.2; jeu.gloutonne = true; jeu.aspect(); Son.ambiance({"a_nuit": 1.0, "m_nuit": .7}); hud.dit("", "Il a oublié de fermer. Les autres dorment dehors, serrées."); var gens: Array = jeu.poules.filter(func(p): return p.visible); for i in gens.size(): gens[i].place(jeu.pose(Vector3(3.6 + .38 * i, 0, 5.0 + .22 * (i % 2))), .4 * i); gens[i].dirigee = true; gens[i].fait("couve")
	await attends(4.0); var trou: Vector3 = jeu.pose(jeu.lieu("trou")); Son.joue("bois_brise", trou, 2.0); Son.joue("renard_souffle", trou, 4.0); jeu.monde.trou_ouvert(true); var dehors: Vector3 = jeu.au_sol(trou + Vector3(-1.6, 0, -2.2)); var r = jeu.renard(dehors, 0.0); r.vers(trou); r.rotation.y = r.cap; r.corps.etat = "guet"; cinema(true); var n := Vector3(-trou.x, 0, -trou.z).normalized(); vue.plan(trou + n * 2.4 + n.rotated(Vector3.UP, PI / 2) * .35 + Vector3.UP * .42, trou + n * 1.9 + n.rotated(Vector3.UP, PI / 2) * .2 + Vector3.UP * .34, r, 4.0, 38.0, Vector3.UP * .3); r.va(jeu.pose(trou + n * 1.2), .7, .3); await dit("Duchesse", "Ne bougez plus."); r.corps.etat = "guet"; await attends(.8); cinema(false)
	Son.ambiance({"a_nuit": .6, "m_renard": 1.0}); var victimes: Array = gens.filter(func(p): return p.nom != "Bulle"); var suivant := 0; hud.objectif("Le renard ! Rattrape-le"); tache = {"proie": r}
	while true:
		var v = victimes[suivant % victimes.size()]; r.corps.etat = "auto"; r.va(v.global_position, 2.4, .55); hud.but = r.global_position
		while r.but != null and not r.avale and not jeu.devore_en_cours: hud.but = r.global_position; await image()
		if r.avale or jeu.devore_en_cours: break
		r.corps.etat = "bond"; Son.joue("renard_grogne", r.global_position, 3.0); await attends(.35)
		if r.avale or jeu.devore_en_cours: break
		r.prend(v); v.peur = 0.0; for p in gens: if p != v and p.visible: p.dirigee = false; p.panique(r.global_position, 6.0)
		hud.dit(v.nom, "Il m’a ! Il m’a !"); hud.objectif("Il emporte %s ! Rattrape-le" % v.nom); await attends(.5)
		for p in [Vector3(-4.0, 0, 7.0), Vector3(-9.5, 0, 3.0), trou, dehors]:
			if r.avale: break
			r.va(jeu.pose(p) if p != dehors else dehors, 2.05, .6)
			while r.but != null and not r.avale and not jeu.devore_en_cours: hud.but = r.global_position; await image()
			if jeu.devore_en_cours: break
		if jeu.devore_en_cours or r.avale: break
		# Il s’est enfui avec elle.
		Etat.partie["perdues"] += 1; jeu.parti(v.nom); r.proie = null; jeu.cache(v); victimes.erase(v); Son.joue("renard_cri", dehors); await pense("%s ne reviendra pas." % v.nom)
		if victimes.size() <= 1: Etat.partie["vu"]["partis"] = ["Rousse"]; await noir(1.0, .5); tache = {}; await nuit_du_renard(); return
		await attends(1.5); hud.dit("", "Il revient."); hud.objectif("Il revient. Place-toi entre lui et les autres"); r.place(dehors, 0.0); r.corps.etat = "auto"
	hud.objectif(""); hud.but = null; tache = {}; if jeu.devore_en_cours: await devoree
	Son.ambiance({"a_nuit": .8, "graine_pulse": .5}); await attends(.6); cinema(true); for p in gens: if p.visible and p.libre: p.peur = 0.0; p.dirigee = true; p.stop(); p.vers(j.global_position); p.corps.etat = "alerte"; p.corps.regard = j.tete()
	var c: Vector3 = j.global_position; vue.plan(c + Vector3(1.6, .35, 1.3), c + Vector3(1.0, .4, 1.0), j, 7.0, 42.0, Vector3.UP * .27); await attends(1.5); await dit("Bulle", "Il est où, le renard ?"); j.corps.crie(.2); Son.joue("gloussement", c); await attends(1.0); await dit("Duchesse", "On n’a rien vu. Personne n’a rien vu."); cinema(false)
func fais_la_poule() -> void:
	if j.age != "poule" or not jeu.poules[1].visible: await noir(1.0, 0.0); _adulte(Vector3(0, 0, 6.5), 0.0, 22.6); noir(0.0, 1.0)
	jeu.heure = 22.7; Son.ambiance({"a_nuit": .8, "m_nuit": .9}); jeu.monde.fenetres(true); for p in jeu.poules: if p.visible: p.dirigee = false
	Son.joue("porte_bois", jeu.lieu("maison_porte"), 6.0); await attends(.8); var f = jeu.fermier
	while true:
		jeu.montre(f, jeu.pose(Vector3(8.0, 0, 8.4)), 0.0); f.porte(true, true); f.va(j.global_position + (f.global_position - j.global_position).normalized() * 2.6, 1.7, .4); hud.dit("Le fermier", "Où il est ? Où il est, ce bestiau ?"); hud.objectif("Le fermier arrive avec son fusil")
		if f.but != null: await f.arrive
		f.vers(j.global_position); await dit("Le fermier", "Y a du sang partout."); hud.objectif("Fais la poule : picore, gratte, glousse. Ne reste pas figée"); hud.pulse("action"); var soup := .35; var t := 0.0; tache = {"poule": true}; var g0: int = 0
		while t < 11.0 and soup < 1.0:
			var dt := get_process_delta_time(); t += dt; f.vers(j.global_position); var naturel: bool = j.geste != "" or j.corps._crie > 0.0 or (j._v() > .1 and j._v() < 1.0); soup = clampf(soup + dt * (-.10 if naturel else .13) + (dt * .4 if j._v() > 1.6 or j.machoire > .1 else 0.0), 0, 1); hud.avance = soup; await image()
		tache = {}; hud.avance = 0.0
		if soup < 1.0: break
		cinema(true); await dit("Le fermier", "Toi. Regarde-moi. Qu’est-ce que t’as sur le bec ?"); f.h.aiming = true; await attends(.8); f.h.shoot(); Son.joue("fusil", f.global_position, 4.0); await noir(1.0, .05); await pense("On n’est pas encore assez grande pour ça."); place("poule", jeu.pose(Vector3(0, 0, 6.5))); cinema(false); noir(0.0, .8)
	await dit("Le fermier", "Une touffe rousse. Une patte. Et rien d’autre."); Son.joue("homme_effroi", f.global_position); await dit("Le fermier", "Y a quelque chose de plus gros, dehors."); hud.objectif(""); f.va(jeu.pose(Vector3(9.0, 0, 8.8)), 1.8); await pense("Il cherche dehors. Il cherchera longtemps."); await noir(1.0, 1.0); jeu.cache(f); jeu.monde.fenetres(false); Etat.partie["jour"] += 1
func les_trois_ombres() -> void:
	await noir(1.0, 0.0); _adulte(Vector3(-3.0, 0, 5.0), .9, 23.0); jeu.aspect(); jeu.gloutonne = true; Son.ambiance({"a_nuit": .9, "m_renard": .5}); jeu.monde.trou_ouvert(true); for p in jeu.poules: if p.visible: p.dirigee = true; p.fait("couve")
	var trou: Vector3 = jeu.pose(jeu.lieu("trou")); var n := Vector3(-trou.x, 0, -trou.z).normalized(); var l := []
	for i in 3: var r = jeu.renard(jeu.pose(trou + n * (1.6 + .5 * i) + n.rotated(Vector3.UP, PI / 2) * (i - 1) * .9), 0.0); r.vers(j.global_position); r.rotation.y = r.cap; r.corps.etat = "guet"; l.append(r)
	noir(0.0, 1.0); hud.dit("", "Ils sont trois, cette fois."); hud.objectif("Avance vers eux"); tache = {"va": l[1], "r": 2.0}
	while l[1].plat(j.global_position) > 3.4:
		hud.but = l[1].global_position
		for r in l: r.vers(j.global_position); r.corps.regard = j.tete(); r.corps.etat = "guet" if r.plat(j.global_position) > 5.0 else "peur"
		await image()
	hud.but = null; tache = {}; cinema(true); Son.ambiance({"a_nuit": .8, "graine_pulse": .8}); vue.plan(l[1].global_position + n * -.9 + Vector3.UP * .5, l[1].global_position + n * -1.2 + Vector3.UP * .55, j, 4.0, 46.0, Vector3.UP * .3); j.fait("alerte", 3.0); j.corps.mats[1].set_shader_parameter("lueur_force", 3.5); await attends(1.0); Son.joue("rugit", j.global_position, 2.0); j.corps.crie(1.2); vue.secoue(.8); create_tween().tween_property(j, "machoire", .4, .2); await attends(.9); create_tween().tween_property(j, "machoire", 0.0, .3); vue.plan(j.global_position - n * -.7 + Vector3.UP * .5, j.global_position + n * 1.2 + Vector3.UP * .7, trou + Vector3.UP * .2, 5.0, 48.0); Son.joue("renard_gemit", trou, 3.0)
	for r in l: r.corps.etat = "auto"; r.va(trou, 3.2, .7); r.arrive.connect(func(): if is_instance_valid(r): r.va(jeu.au_sol(trou + Vector3(-9, 0, -12)), 4.5, .6), CONNECT_ONE_SHOT)
	await attends(3.2); await pense("Maintenant, ce sont eux qui dorment mal."); cinema(false); jeu.aspect(); await noir(1.0, .8)
	for r in l: if is_instance_valid(r): jeu.renards.erase(r); r.queue_free()

# ================================================================ Promenade libre
const CACHES := ["etang", "foret", "ble", "grange", "puits", "pommier"]
const TERRIERS := [Vector3(-60, 0, 20), Vector3(30, 0, -95), Vector3(70, 0, 45), Vector3(-45, 0, -60)]
func libre_ferme() -> void:
	await noir(1.0, 0.0); var p: Array = Etat.partie["pos"]; var ici := Vector3(p[0], p[1], p[2]); var reprend: bool = Etat.partie["vu"].has("dehors")
	if not reprend: await hud.carton("Les grands champs", "Le portail est ouvert. La faim aussi.", 2.4); _adulte(Vector3(0, 0, 7.5), PI, 7.0)
	else: var h: float = jeu.heure; _adulte(Vector3(0, 0, 7.5), PI, h); if ici.length() > .5: j.place(jeu.pose(ici, 2.0) + Vector3.UP * .05, 0.0); vue.rend()
	Etat.partie["graines"] = maxf(1.0, float(Etat.partie["graines"])); Etat.partie["vu"]["dehors"] = 1; jeu.aspect(); jeu.gloutonne = true; jeu.monde.ouvre("portail", true); jeu.monde.trou_ouvert(true); jeu.coule = true; libre = true; noir(0.0, 1.2)
	for c in CACHES: if not Etat.partie["vu"].has("graine_" + c): _cache_graine(c)
	for i in TERRIERS.size(): jeu.renard(jeu.au_sol(TERRIERS[i])).dirige = false
	_garde_fermier(); if not reprend: await pense("Il en est tombé d’autres. Tu les sens.")
	var amb := ""; var t := 0.0; var fin := false; tache = {"libre": true}
	while true:
		await image(); t += get_process_delta_time(); var n := int(Etat.partie["graines"]) - 1; var h: float = jeu.heure; var lieu_: String = jeu.sol_nom(j.global_position); var a := "nuit" if h > 21.0 or h < 5.5 else ("aube" if h < 8.0 else ("soir" if h > 18.5 else "jour")); if lieu_ == "chaume": a = "ble"
		elif j.global_position.z < -75.0: a = "foret"
		if a != amb: amb = a; Son.ambiance({"nuit": {"a_nuit": 1.0, "m_nuit": .5}, "aube": {"a_aube": .9, "m_ferme": .4}, "soir": {"a_soir": .9, "m_ferme": .35}, "jour": {"a_jour": .9, "m_ferme": .5}, "ble": {"a_vent_ble": 1.0, "a_jour": .4, "m_ferme": .4}, "foret": {"a_foret": 1.0, "m_nuit": .35}}[a]); jeu.monde.fenetres(a == "nuit")
		hud.objectif("Graines noires  %d / 6     Renards  %d" % [n, int(Etat.partie["devores"])] if not fin else "Tu as mangé la campagne. Continue si tu veux.")
		if t > .5:
			t = 0.0; var m := 1e9; hud.but = null; for g in jeu.graines: var d: float = g.p.distance_to(j.global_position); if d < m: m = d; hud.but = g.p; if d < .95 * maxf(1.0, j.ech) and jeu.contexte.is_empty(): jeu.action_tient("graine", "Avaler", 0.0, _avale.bind(g), g.p, 1.0 * maxf(1.0, j.ech))
			if hud.but != null: hud.but = jeu.passage(hud.but)
			if m > 1.6 and not jeu.contexte.is_empty(): jeu.contexte = {}
		if jeu.renards.size() < 3: await attends(1.0); jeu.renard(jeu.au_sol(TERRIERS.filter(func(q): return q.distance_to(j.global_position) > 40.0).pick_random())).dirige = false
		if n >= 6 and not fin and not jeu.devore_en_cours: fin = true; await _suspendu()
func _cache_graine(c: String) -> void:
	var p: Vector3 = jeu.lieu(c); p = jeu.au_sol(p + Vector3(1.4 if c in ["puits", "pommier"] else (3.0 if c == "grange" else (5.5 if c == "etang" else 0.0)), 0, 1.4 if c in ["puits", "pommier"] else 2.0)); var s := Accessoires.graine(); jeu.add_child(s); s.global_position = p + Vector3.UP * .035; s.scale = Vector3.ONE * 1.6; jeu.graines.append({"n": s, "p": p, "c": c}); _pouls(s, [true])
func _avale(g: Dictionary) -> void:
	jeu.contexte = {}; if not is_instance_valid(g.n): return
	j.bloquee = true; j.fait("picore", .5, g.p); await attends(.2); g.n.queue_free(); jeu.graines.erase(g); Son.joue("graine_mange", null, 0.0); Etat.partie["graines"] += 1; Etat.partie["faim"] = 1.0; Etat.partie["vu"]["graine_" + g.c] = 1; jeu.fx.braise(g.p + Vector3.UP * .1, 1.2); await attends(.4); Son.joue("mue", null, -3.0); vue.secoue(.8); j.fait("alerte", 1.4); jeu.aspect(); jeu.fx.plumes(j.global_position + Vector3.UP * .3, Color(.12, .09, .09), 1.0); await attends(1.0); j.bloquee = false; jeu.sauve(); hud.dit("", ["Elle est tiède.", "Tes os ont craqué.", "Le ciel s’est rapproché.", "Quelque chose, là-haut, a tourné la tête.", "Tu entends les villes.", "Il n’en reste plus."][clampi(int(Etat.partie["graines"]) - 2, 0, 5)])
func _garde_fermier() -> void:
	var f = jeu.fermier; await attends(3.0); var ronde = jeu.monde.LIEUX.get("ronde", [])
	if not (ronde is Array) or ronde.is_empty(): return
	jeu.montre(f, jeu.au_sol(ronde[0])); f.dirige = false; var i := 0
	while is_instance_valid(f):
		if f.but == null: i = (i + 1) % ronde.size(); await attends(randf_range(2.0, 6.0)); f.porte(jeu.nuit() > .3); f.va(jeu.au_sol(ronde[i]), 1.2, .8); if randf() < .3: Son.joue("siffle", f.global_position, -4.0)
		if f.plat(j.global_position) < 4.0 and randf() < .08: hud.dit("Le fermier", ["T’es sortie toute seule, toi ?", "Rentre, y a une bête qui rôde.", "T’as grossi, non ?", "Faut que je compte. Faut que je recompte."].pick_random()); Son.joue("homme_marmonne", f.global_position); f.stop(); f.vers(j.global_position); await attends(3.0)
		await attends(.5)
func _suspendu() -> void:
	cinema(true); await noir(1.0, 1.0); jeu.heure = 23.6; jeu.monde.fenetres(true); var m: Vector3 = jeu.au_sol(jeu.lieu("maison_porte")); var d := (m - Vector3(0, m.y, 0)).normalized(); j.place(jeu.pose(m - Vector3(d.x, 0, d.z) * 6.0), atan2(-d.x, -d.z)); Son.ambiance({"a_nuit": .7, "graine_pulse": .9}); vue.plan(j.global_position - Vector3(d.x, 0, d.z) * 1.6 + Vector3.UP * .4, j.global_position - Vector3(d.x, 0, d.z) * 1.1 + Vector3.UP * .5, m + Vector3.UP * 1.6, 8.0, 46.0); await noir(0.0, 1.5); j.corps.mats[1].set_shader_parameter("lueur_force", 3.5); await attends(1.5); await dit("Le fermier", "Dix-huit poules. Dix-sept. Seize."); await dit("Le fermier", "Laquelle c’est ?"); await noir(1.0, 1.2); await hud.carton("À suivre", "Chapitre 4 : le fermier", 3.4); cinema(false); boutons(true); noir(0.0, 1.0); hud.jauges = true
