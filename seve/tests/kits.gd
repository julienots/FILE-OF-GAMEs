extends Node
## Mesure des tirs et supers sans image : kits héros1,héros2… Un adversaire immobile à 3 m, puis tout le monde.
func _ready() -> void:
	Sauve.jetable = true
	var a := OS.get_cmdline_user_args()
	for id in a[0].split(","):
		var eq := [[], []]
		for k in 6: eq[k % 2].append({"id": id if k == 0 else ["mousse", "braise"][k % 2], "nom": "k%d" % k, "humain": k == 0})
		var c := Combat.new()
		add_child(c)
		c.prepare({"mode": "floraison", "arene": "clairiere", "equipes": eq, "visuel": false, "difficulte": 0.6, "graine": 3, "duree": 900.0})
		c.set_process(false)
		c.phase = "jeu"
		c.joueur = c.acteurs.filter(func(x): return x.id == id)[0]
		var j := c.joueur
		var li: Array = []
		for d: float in [2.2, 4.5, 6.5]:
			li.append(_essai(c, j, false, d))
		var su: Array = []
		for d: float in [2.2, 4.5, 6.5]:
			su.append(_essai(c, j, true, d))
		print("%-9s tir 2,2/4,5/6,5 m : %s   super : %s" % [id, li, su])
		c.queue_free()
		await get_tree().process_frame
	get_tree().quit()

func _essai(c: Combat, j: Acteur, sup: bool, d: float) -> String:
	c.phase = "jeu"
	c.zones.clear(); c.tirs.clear()
	var o := _couloir(c)
	var ad: Array = []
	for x in c.acteurs:
		x.ia = null
		x.actes = {}; x.plus = {}; x.file.clear(); x.vivant = true
		x.pv = x.pv_max * (0.5 if x == j else 20.0)
		x.etourdi = 0.0; x.lent = 0.0; x.enracine = 0.0; x.brule = {}; x.pousse = Vector2.ZERO; x.invuln = 0.0; x.veut = Vector2.ZERO
		x.pos = c.arene.taille * 0.45 * (1 if x.equipe else -1)
		if x.equipe == 1: ad.append(x)
	j.pos = o
	j.munitions = 3.0
	j.charge = 1.0
	j.delai = 0.0
	var b: Acteur = ad[0]
	b.pos = o + Vector2(d, 0)
	b.regard = -PI / 2
	var pv := b.pv
	var pj := j.pv
	var ok := c.lance_super(j, Vector2.RIGHT, minf(d, j.s.super_portee)) if sup else c.attaque(j, Vector2.RIGHT, d)
	var et := 0.0
	for k in 220:
		c.avancer(1.0 / 30.0)
		et += 1.0 / 30.0 if b.etourdi > 0.0 else 0.0
	return "%s%d%s%s" % ["" if ok != false else "REFUS ", pv - b.pv, " soin %d" % (j.pv - pj) if j.pv > pj + 1 and false else "", " ét %.1f" % et if et > 0.05 else ""]

## Un point d'où l'on voit neuf mètres de terrain vide vers la droite, loin des arbres.
func _couloir(c: Combat) -> Vector2:
	var m := Vector2.ZERO
	var best := -9.0
	for y in range(-9, 10):
		for x in range(-14, 6):
			var p := Vector2(x, y)
			var l := 9.0
			for k in 20: l = minf(l, c.arene.mur(p + Vector2(k * 0.5, 0)))
			for e in 2: l = minf(l, Geometry2D.get_closest_point_to_segment(c.arbre2(e), p, p + Vector2(9, 0)).distance_to(c.arbre2(e)) - 4.0)
			for o in c.cosses: l = minf(l, Geometry2D.get_closest_point_to_segment(o.pos, p, p + Vector2(9, 0)).distance_to(o.pos) - 1.0)
			if l > best: best = l; m = p
	return m
