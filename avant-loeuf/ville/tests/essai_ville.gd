extends Node
## Essai sans rendu : godot --headless --path . -s tests/lance.gd -- ../ville/tests/essai_ville
## Toute l'API, puis chaque zone rasée à force croissante. Finit par « ESSAI VILLE : n erreur(s) ».
var v: Node3D
var err := 0
var compte := {}
func verifie(ok: bool, quoi: String) -> void: if not ok: err += 1; printerr("ÉCHEC : ", quoi)
func attend(k: int) -> void: for i in k: await get_tree().process_frame
func _ready() -> void:
	seed(5); var ciel: Node3D = load("res://monde/ciel.gd").new(); add_child(ciel); ciel.heure = 21.8; var cam := Camera3D.new(); cam.far = 3000; add_child(cam); cam.make_current(); var po := Node3D.new(); add_child(po)
	v = load("res://ville/ville.gd").new(); v.cible = po; v.taille = 1.2; add_child(v)
	for s: String in ["avale", "tombe", "tir", "touche", "explose", "klaxon", "vitres"]:
		compte[s] = 0; var f := func(_a = 0, _b = 0, _c = 0): compte[s] += 1
		v.connect(s, f)
	var t0 := Time.get_ticks_msec()
	while not v.pret: await get_tree().process_frame
	print("prête en %d ms" % (Time.get_ticks_msec() - t0)); verifie(v.progres == 1.0, "progres")
	for n: String in v.LIEUX:
		var p: Vector3 = v.lieu(n); verifie(absf(p.x) < 440 and p.z > -590 and p.z < 600, "lieu hors grille " + n); verifie(v.sol(p.x, p.z) != "", "sol")
	for n: Array in [["arrivee", 3.0], ["sortie_village", 5.0], ["capitale", 9.0], ["jardin", 45.0]]:
		var p: Vector3 = v.lieu(n[0]); var l := 1e9
		for i in v.bati.n: if v.bati.etat[i] == 0: var b: Vector3 = v.bati._bord(i, p); l = minf(l, Vector2(b.x - p.x, b.z - p.z).length() if not Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), v.bati.contour[i]) else 0.0)
		print("place libre à %s : %.1f m" % [n[0], l]); verifie(l >= n[1], "pose encombrée " + n[0])
	verifie(v.hauteur(5000, -5000) < 100, "hors carte"); verifie(v.sol(-4000, 9000) != "", "hors carte")
	var bouche := func(): return po.position + Vector3(0, v.taille, 0)
	# On commence petite : de quoi manger tout de suite
	po.position = v.lieu("arrivee"); cam.position = po.position + Vector3(0, 2, 6); await attend(5); var q = v.proche(po.position, 1.2); verifie(q != null, "rien à manger à l'arrivée")
	if q != null: print("premier morceau à %.1f m" % po.position.distance_to(q)); verifie(po.position.distance_to(q) < 40, "premier morceau trop loin")
	var parcours := {"gens": 0, "voitures": 0, "arbres": 0, "maisons": 0, "immeubles": 0, "armee": 0}; var etapes := [["village", 1.2, 4.0], ["faubourgs", 4.0, 14.0], ["capitale", 14.0, 45.0], ["tour", 45.0, 90.0]]; var tmax := 0.0
	for z in 4:
		var e: Array = etapes[z]; v.taille = e[1]; v.alerte(z); verifie(is_equal_approx(v.reste(e[0]), 1.0) or v.reste(e[0]) > .8 or z == 3, "zone entamée " + e[0]); var pts := {"gens": 0, "voitures": 0, "arbres": 0, "maisons": 0, "immeubles": 0}; var k := 0
		while v.reste(e[0]) > 0.0 and k < 5200:
			k += 1; var c := Vector3.ZERO; var tr := false
			if k % 3 == 0:       # la zone d'abord
				for i in v.bati.n: if v.bati.etat[i] == 0 and v.ZONES[v.bati.zone_de[i]] == e[0]: c = v.bati._bord(i, po.position); tr = true; break
			if not tr:
				var m = v.proche(po.position, v.taille)
				if m == null: continue
				c = m; verifie(absf(c.y - v.hauteur(c.x, c.z)) < 3.0, "proche en l'air")
			po.position = Vector3(c.x, v.hauteur(c.x, c.z), c.z); cam.position = po.position + Vector3(0, v.taille * 1.4 + 1, v.taille * 2 + 3); v.taille = minf(v.taille + (e[2] - e[1]) * .004, e[2]); var t := Time.get_ticks_usec()
			var d: Dictionary = v.mange(po.position + Vector3.UP * v.taille * .4, v.taille * .9 + 1, v.taille * (1.0 if v.taille < e[2] else 3.0), bouche)
			if k % 7 == 0: d = v.ecrase(po.position, v.taille * .5, v.taille); 
			if k % 60 == 0: v.cri(po.position, 30 + v.taille * 2); v.souffle(po.position, Vector3(1, 0, .3), 20 + v.taille * 2, v.taille)
			if z > 0 and k % 5 == 0: parcours.armee += int(v.frappe(po.position + Vector3.UP * v.taille, v.taille).get("n", 0))
			tmax = maxf(tmax, (Time.get_ticks_usec() - t) / 1000.0)
			for g in pts: pts[g] += int(d.get(g, 0))
			await get_tree().process_frame
		for i in 420: await get_tree().process_frame
		var so := 0; var de := 0
		for i in v.bati.n: if v.ZONES[v.bati.zone_de[i]] == e[0]: if is_instance_valid(v.bati.corps[i]): so += 1
		for i in v.bati.n: if v.ZONES[v.bati.zone_de[i]] == e[0] and v.bati.etat[i] == 0: de += 1
		print("%s : %d coups, taille %.1f, reste %.3f, %s, points %d" % [e[0], k, v.taille, v.reste(e[0]), pts, pts.gens + pts.voitures * 3 + pts.arbres * 2 + pts.maisons * 8 + pts.immeubles * 25]); verifie(v.reste(e[0]) == 0.0, "reste " + e[0]); verifie(so == 0, "%d collisions survivantes à %s" % [so, e[0]]); verifie(de == 0, "bâtiments debout")
		for g in pts: parcours[g] += pts[g]
	verifie(v.proche(po.position, 200, "maisons") == null, "proche rend une maison disparue"); verifie(v.proche(po.position, 200, "immeubles") == null, "proche rend un immeuble disparu")
	print("total ", parcours, " signaux ", compte, " coup le plus long %.1f ms" % tmax)
	if v.armee: verifie(compte.tir > 0, "l'armée n'a pas tiré"); verifie(parcours.armee > 0, "l'armée n'a pas été touchée"); v.alerte(0)
	for s in ["avale", "tombe"]: verifie(compte[s] > 0, "signal muet " + s)
	print("ESSAI VILLE : %d erreur(s)" % err); get_tree().quit(1 if err > 0 else 0)
