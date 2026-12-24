extends Node3D
## Planches de contrôle : godot -s tests/lance.gd -- ../ville/tests/vue_ville [vues séparées par des virgules | tout | mesure] [dossier] [q=0..3] [h=heure] [rouge=0..1] [rase=zone] [mange=1] [alerte=n] [t=secondes]
## Vue : heure, oeil (y au-dessus du sol), cible (idem), champ.
const VUES := {
	"village_rue": [16.5, Vector3(16, 1.6, 385), Vector3(-6, 4, 425), 62], "place": [10.0, Vector3(0, 1.7, 497), Vector3(-42, 5, 450), 64], "place_soir": [19.4, Vector3(0, 1.7, 497), Vector3(-42, 5, 450), 64], "place_nuit": [22.5, Vector3(0, 1.7, 497), Vector3(-42, 5, 450), 64], "gens": [10.0, Vector3(-14, 1.6, 482), Vector3(-26, 1.2, 474), 60], "arrivee": [21.8, Vector3(47, 2.0, 592), Vector3(30, 2, 560), 62], "parc": [15.0, Vector3(-62, 1.7, -112), Vector3(-60, 0.4, -130), 66], "eglise": [16.5, Vector3(-22, 3.0, 474), Vector3(-37, 14, 428), 62], "mairie": [10.0, Vector3(-32, 3.0, 480), Vector3(-66, 8, 470), 52], "gare": [15.0, Vector3(160, 6, 190), Vector3(210, 7, 212), 62], "quais": [9.5, Vector3(272, 8, 206), Vector3(222, 6, 226), 60], "silo": [16.0, Vector3(214, 6, 140), Vector3(262, 14, 176), 62], "ferme": [10.0, Vector3(140, 5, 452), Vector3(166, 3, 490), 66],
	"cathedrale": [17.5, Vector3(-172, 5, -222), Vector3(-104, 24, -240), 70], "chevet": [10.0, Vector3(-20, 34, -190), Vector3(-66, 18, -240), 62], "tour": [16.5, Vector3(40, 16, -400), Vector3(48, 80, -520), 70], "pied_tour": [15.0, Vector3(28, 6, -462), Vector3(52, 34, -520), 78], "tour_aube": [5.2, Vector3(-20, 60, -330), Vector3(48, 88, -520), 66], "ponts": [16.0, Vector3(-10, 9, -58), Vector3(-66, 0, -34), 62], "magasins": [15.0, Vector3(6, 22, -160), Vector3(40, 22, -200), 70], "nuit_gens": [23.0, Vector3(-4, 2.2, 262), Vector3(-9, 1.5, 240), 62], "tour_chute": [17.0, Vector3(20, 40, -330), Vector3(0, 60, -520), 74], "combat": [2.4, Vector3(-62, 11, -88), Vector3(-52, 9, -150), 62], "combat_jour": [17.6, Vector3(40, 34, -330), Vector3(30, 30, -405), 64], "chute": [16.0, Vector3(-62, 14, -100), Vector3(-34, 8, -165), 66], "mur": [11.0, Vector3(-3, 1.3, 432), Vector3(5, 1.8, 420), 62], "faubourg": [16.0, Vector3(-3, 2.2, 262), Vector3(-26, 6, 190), 62], "pavillons": [10.0, Vector3(-222, 2.2, 206), Vector3(-262, 4, 232), 62], "ateliers": [18.8, Vector3(-206, 2.5, 113), Vector3(-240, 5, 70), 62], "faubourg_haut": [16.5, Vector3(40, 60, 380), Vector3(-30, 0, 180), 60], "quai": [18.9, Vector3(20, 3, 24), Vector3(-40, 8, -80), 64], "pont": [17.0, Vector3(-48, 2.2, 30), Vector3(-64, 6, -90), 62], "boulevard": [15.5, Vector3(-60, 3, -112), Vector3(-44, 12, -200), 64], "facade": [11.0, Vector3(-46, 2.0, -140), Vector3(-34, 7, -165), 64], "facade_nuit": [22.5, Vector3(-46, 2.0, -140), Vector3(-34, 7, -165), 64], "etoile": [18.9, Vector3(20, 9, -262), Vector3(80, 10, -310), 66], "parvis": [17.5, Vector3(-168, 2.6, -236), Vector3(-90, 22, -238), 70], "abside": [10.0, Vector3(20, 14, -262), Vector3(-50, 14, -236), 64], "magasin": [16.0, Vector3(76, 3, -146), Vector3(48, 9, -178), 64],
	"toits": [18.6, Vector3(-150, 34, -120), Vector3(40, 10, -300), 60], "haut": [16.5, Vector3(-20, 120, 40), Vector3(30, 0, -260), 60], "haut_soir": [19.5, Vector3(-200, 95, -60), Vector3(60, 0, -300), 60], "haut_nuit": [22.5, Vector3(-20, 120, 40), Vector3(30, 0, -260), 60], "tour_loin": [19.2, Vector3(200, 60, -200), Vector3(48, 70, -520), 60], "horizon": [18.9, Vector3(60, 3, 600), Vector3(0, 12, 300), 62], "tout": [12.5, Vector3(0, 420, 480), Vector3(0, 0, 0), 60]}
var v: Node3D
var cam: Camera3D
var ciel: Node3D
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var noms := (a[1].split(",") if a.size() > 1 and not a[1] in ["tout", "mesure"] else PackedStringArray(VUES.keys())); var dos := a[2] if a.size() > 2 else "user://"; var op := {}
	for x in a: if "=" in x: op[x.split("=")[0]] = x.split("=")[1]
	ciel = load("res://monde/ciel.gd").new(); add_child(ciel); ciel.heure = 12.0; cam = Camera3D.new(); cam.near = .15; cam.far = 4000; add_child(cam); cam.make_current(); cam.position = Vector3(0, 60, 560)
	for i in 4: await get_tree().process_frame
	var m0 := [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0]
	var t0 := Time.get_ticks_msec(); v = load("res://ville/ville.gd").new(); v.cible = null; add_child(v); while not v.pret: await get_tree().process_frame
	print("mémoire de la ville : textures %.0f Mo, tampons %.0f Mo" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0 - m0[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0 - m0[1]])
	print("construit en %d ms" % (Time.get_ticks_msec() - t0)); get_viewport().msaa_3d = Viewport.MSAA_2X
	if op.has("q"): v.qualite(op.q.to_int()); ciel.qualite(op.q.to_int())
	ciel.rouge = op.get("rouge", "0").to_float()
	if op.has("rase"): for i in v.bati.n: if v.ZONES[v.bati.zone_de[i]] == op.rase and randf() < op.get("part", "1").to_float(): v.bati.effondre(i, randf() * TAU)
	if op.has("poule"):       # une silhouette noire à l'échelle, pour juger de la taille et de la lumière qui l'attrape
		var po := Node3D.new(); add_child(po); var mn := StandardMaterial3D.new(); mn.albedo_color = Color(.03, .028, .03); mn.roughness = .55; var ec: float = op.poule.to_float()
		for z: Array in [[Vector3(0, .50, .05), Vector3(.34, .32, .46)], [Vector3(0, .74, -.18), Vector3(.13, .26, .14)], [Vector3(0, .92, -.24), Vector3(.10, .10, .13)], [Vector3(0, .66, .42), Vector3(.12, .28, .20)], [Vector3(.10, .12, .02), Vector3(.04, .16, .04)], [Vector3(-.10, .12, .02), Vector3(.04, .16, .04)]]: var sm := MeshInstance3D.new(); sm.mesh = SphereMesh.new(); sm.material_override = mn; sm.position = z[0] * ec; sm.scale = z[1] * ec * 2.0; po.add_child(sm)
		v.cible = po; v.taille = op.poule.to_float()
	if op.has("alerte"): v.alerte(op.alerte.to_int())
	for n in noms:
		var q: Array = VUES[n]; ciel.heure = op.get("h", str(q[0])).to_float(); var p: Vector3 = q[1]; var c: Vector3 = q[2]; cam.position = Vector3(p.x, v.hauteur(p.x, p.z) + p.y, p.z); cam.look_at(Vector3(c.x, v.hauteur(c.x, c.z) + c.y, c.z)); cam.fov = q[3]
		if op.has("poule"): v.cible.position = Vector3(c.x, v.hauteur(c.x, c.z), c.z)
		if n == "parc":       # un exemplaire de chaque modèle, en épi
			for i in v.trafic.n: v.trafic.etat[i] = 0
			for g in 10: v.trafic.etat[g] = 1; v.trafic.genre[g] = g; v.trafic._teinte[g] = v.trafic.PEINTURES[[0, 2, 3, 6, 0, 5, 4, 3, 4, 4][g]]; var pp := Vector3(-67.5 + (g % 5) * 3.1 + (g / 5) * 1.0, 0, -121 - (g / 5) * 9.5); pp.y = v.hauteur(pp.x, pp.z); v.trafic.pos[g] = pp; v.trafic.cap[g] = PI + .55; v.trafic._min[g] = 1e9; v.trafic._penche[g] = 0.0
		if n == "tour_chute":      # le fût est parti vers l'ouest, les jambes cèdent
			for i: int in v.bati.tour_pieds: if absf(v.bati.tour_pieds[i] - 3.0) < 1.8: v.bati.effondre(i, 0.0)
			v.bati.effondre(v.bati.tour_corps, 2.9)
		if n == "chute":      # un immeuble en train de tomber, un autre éventré
			for i in v.bati.autour(v.lieu("boulevard"), 60.0): if v.bati.centre[i].x > -40 and v.bati.etat[i] == 0: v.bati.blesse(i, v.bati._bord(i, cam.position) + Vector3(0, 0, 0), 5.0, .4); break
			v.bati.effondre(v.bati.autour(Vector3(-72, 5, -165), 16.0)[0], .5)
		if op.has("mange"): v.mange(Vector3(c.x, v.hauteur(c.x, c.z) + c.y, c.z), op.get("r", "8").to_float(), op.mange.to_float(), func(): return cam.position + Vector3(0, 2, 0))
		if a[1] == "mesure":
			for i in 5: await get_tree().process_frame
			await RenderingServer.frame_post_draw; print("%-14s %7d triangles %4d appels" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]); continue
		if op.has("avant"):       # temps simulé sans dessiner
			RenderingServer.render_loop_enabled = false
			for z in int(op.avant.to_float() * 30.0): await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
		if op.has("g") and v.armee:       # au plus près d'un engin de l'armée (g = genre), la poule au fond
			for e in v.armee.engins:
				if e.g == op.g.to_int() and e.etat <= 1: var u: Vector3 = (e.p - v.cible.position); u.y = 0.0; u = u.normalized(); var l: float = op.get("d", "11").to_float(); cam.position = e.p + u * l + Vector3(-u.z, 0, u.x) * l * .55 + Vector3.UP * l * .28; cam.position.y = maxf(cam.position.y, v.hauteur(cam.position.x, cam.position.z) + 1.2); cam.look_at(e.p + Vector3.UP * 1.2 - u * 4.0); break
		if op.has("mire"):       # attend un obus en l'air, et cadre le cercle avec la poule
			RenderingServer.render_loop_enabled = false
			for z in 900:
				await get_tree().process_frame
				if v.armee.coups.any(func(x): return x.t > op.mire.to_float()): break
			RenderingServer.render_loop_enabled = true
			for x in v.armee.coups: if x.t > op.mire.to_float(): var w: Vector3 = (x.a - x.b) * Vector3(1, 0, 1); w = w.normalized(); cam.position = x.p - w * 9.0 + Vector3(-w.z, 0, w.x) * 5.0; cam.position.y = maxf(x.p.y + .5, v.hauteur(cam.position.x, cam.position.z) + 1.5); cam.look_at(x.p + w * 1.5)
		var tt: float = op.get("t", "0").to_float(); var d := 0.0; var k := 0
		while d < tt or k < (2 if op.has("mire") else 12): await get_tree().process_frame; d += get_process_delta_time(); k += 1
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dos, n], .9); print(n, " ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	print("vidéo : %.0f Mo" % (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0)); get_tree().quit()
