extends Node
## Essai de la riposte, sans rendu : la poule attend (ou court) au milieu du boulevard, une minute par niveau d'alerte. Mesure ce qu'elle prend et vérifie que tout s'atteint.
func _ready() -> void:
	seed(7); var ciel: Node3D = load("res://monde/ciel.gd").new(); add_child(ciel); ciel.heure = 2.4; var cam := Camera3D.new(); cam.far = 3000; add_child(cam); cam.make_current(); var po := Node3D.new(); add_child(po)
	var v = load("res://ville/ville.gd").new(); v.cible = po; add_child(v); var err := 0; var degats := [0.0]; var nt := {}; var ex := [0]
	while not v.pret: await get_tree().process_frame
	v.touche.connect(func(f): degats[0] += f); v.tir.connect(func(_a, _b, g): nt[g] = nt.get(g, 0) + 1); v.explose.connect(func(_p, _r): ex[0] += 1)
	for c: Array in [[1, 3.0, "sortie_village", 0], [2, 8.0, "faubourgs", 0], [2, 14.0, "boulevard", 1], [3, 20.0, "boulevard", 0], [3, 40.0, "boulevard", 1], [3, 60.0, "jardin", 0]]:
		v.taille = c[1]; var o: Vector3 = v.lieu(c[2]); po.position = o; v.alerte(0)
		for k in 400: await get_tree().process_frame
		v.armee.engins.clear(); v.armee.hommes.clear(); degats[0] = 0.0; nt.clear(); ex[0] = 0; v.alerte(c[0]); var lourd := 0; var pres := 1e9; var pris := 0; var g := {}; var nh := 0; var deg := 0.0
		for k in 1800:
			if c[3] == 1: var a := k * .02; po.position = o + Vector3(cos(a), 0, sin(a)) * c[1] * 1.2; po.position.y = v.hauteur(po.position.x, po.position.z)      # elle esquive en tournant
			await get_tree().process_frame; lourd = maxi(lourd, v.armee.coups.size()); nh = maxi(nh, v.armee.hommes.size()); deg = degats[0]
			for e in v.armee.engins: if e.g == 11 and e.etat <= 1: pres = minf(pres, e.p.distance_to(po.position + Vector3.UP * c[1] * .6))
			if k > 1200 and k % 25 == 0: var d := -po.global_basis.z; var q: Dictionary = v.frappe(po.position + d * c[1] * .55 + Vector3.UP * c[1] * .4, (c[1] * .72 + .5) * 1.2); pris += q.n
			po.rotation.y += .01
		for e in v.armee.engins: g[e.g] = g.get(e.g, 0) + 1
		print("alerte %d, %4.0f m, %s : dégâts %.2f en 60 s, tirs %s, explosions %d, menaces lourdes max %d, soldats max %d, hélico au plus près %.0f m, abattus au bec %d, engins %s" % [c[0], c[1], "en mouvement" if c[3] else "immobile", deg, nt, ex[0], lourd, nh, pres, pris, g])
		if nt.is_empty(): err += 1; printerr("ÉCHEC : aucun tir")
		if lourd > 3: err += 1; printerr("ÉCHEC : trop de menaces")
		var m = v.armee.proche(po.position, 60.0, ""); if m != null: po.position = m; var co: Dictionary = v._compte(); v.armee.mange(m + Vector3.UP * 2.0, 12.0, 60.0, func(): return Vector3.ZERO, co); print("   à la bouche : ", co)
	v.alerte(3)
	for k in 500: await get_tree().process_frame
	v.alerte(0); nt.clear()
	for k in 32: await get_tree().process_frame
	if v.armee._feux > 0.0 or not nt.is_empty() or not v.armee.coups.is_empty() or not v.armee._balles.is_empty(): err += 1; printerr("ÉCHEC : la troupe tire ou éclaire encore une seconde après la fin d'alerte")
	for k in 900: await get_tree().process_frame
	print("après la fin d'alerte : %d engins, %d hommes" % [v.armee.engins.size(), v.armee.hommes.size()]); print("ESSAI ARMÉE : %d erreur(s)" % err); get_tree().quit(1 if err else 0)
