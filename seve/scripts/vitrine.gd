class_name Vitrine extends Node3D
## Décor des menus : une arène vue de près, le héros choisi au premier plan.
var arene: Arene
var faune: Faune
var cam: Camera3D
var corps: Corps
var actuel := ""
var t := 0.0
var cote := 0.0 ## décalage du héros à l'écran
var cote_but := 0.0
var zoom := 1.0
var zoom_but := 1.0
var pied := Vector3.ZERO
var tourne := 0.0
var _anneau: MeshInstance3D

func monter(id_arene: String) -> void:
	arene = Arene.creer(id_arene)
	add_child(arene)
	arene.qualite(mini(Sauve.p.reglages.qualite, 1))
	arene.pousse(0, 4, 1.0)
	if arene.arbres.size() > 1: arene.pousse(1, 3, 0.5)
	pied = _place_libre()
	_fauche()
	cam = Camera3D.new()
	cam.fov = 27.0
	cam.far = 90.0
	add_child(cam)
	cam.make_current()
	_place(1.0)
	if Sauve.p.reglages.qualite > 0:
		faune = Faune.creer(id_arene, arene)
		faune.calme = true
		add_child(faune)

func montre(id: String, h: int, anim := "menu") -> void:
	var k := id + str(h)
	if k == actuel: return
	actuel = k
	if corps: corps.queue_free()
	corps = Corps.creer(id, h)
	add_child(corps)
	corps.position = pied
	corps.contour(Donnees.couleur(id))
	corps.allure(Vector3.ZERO, tourne)
	corps.jouer(anim)
	t_anim = 0.0

# ------------------------------------------------------------ les copains autour

var amis: Array = [] ## {id, corps, pos, t}
var bulles: Array = [] ## {id, txt, t, d}
var _t_mot := 4.0

func compagnie(l: Array) -> void:
	bulles.clear()
	if l.is_empty():
		for a in amis: a.corps.visible = false
		return
	if amis.size():
		var ok := true
		for a in amis: ok = ok and l.has(a.id)
		if ok:
			for a in amis: a.corps.visible = true
			return
		for a in amis: a.corps.queue_free()
		amis.clear()
	var q := l.duplicate()
	q.shuffle()
	for sens in [-1.0, 1.0]:
		if q.is_empty(): break
		# la place la plus dégagée jusqu'à la caméra
		var lieu := Vector3.INF
		var note := 0.0
		for ix in 4:
			for iz in 9:
				var w := pied + Vector3(sens * (1.55 + ix * 0.2), 0, -2.0 + iz * 0.3)
				var w2 := Vector2(w.x, w.z)
				if arene.mur(w2) < 0.4 or arene.eau(w2) < 0.4: continue
				var n := 1.0 - 0.12 * absf(iz - 2) - 0.1 * ix
				for k in range(1, 12):
					var v := Vector2(w.x, w.z).lerp(Vector2(pied.x, pied.z + 7.7), k / 14.0)
					n -= maxf(0.0, 0.45 - arene.mur(v)) * 0.8
				if n > note: note = n; lieu = w
		if lieu == Vector3.INF: continue
		var id: String = q.pop_back()
		var c := Corps.creer(id, Sauve.porte(id))
		add_child(c)
		c.position = lieu
		c.contour(Donnees.couleur(id))
		c.jouer("menu")
		amis.append({"id": id, "corps": c, "pos": lieu, "t": randf_range(3.0, 9.0), "cap": -sens * 0.45})

func dit(id: String, txt: String) -> void:
	bulles = bulles.filter(func(b): return b.id != id)
	bulles.append({"id": id, "txt": txt, "t": 0.0, "d": 2.6})
	Son.jouer(id + "_voix_choix", null, -4.0)
	var c := _corps_de(id)
	if c: c.jouer("emote" if randf() < 0.6 else "victoire")
	if c == corps: t_anim = 5.5
	for a in amis:
		if a.id == id: a.t = 3.0

func _corps_de(id: String) -> Corps:
	for a in amis:
		if a.id == id and a.corps.visible: return a.corps
	return corps if actuel.begins_with(id) else null

func sur_ecran(id: String) -> Vector2:
	var c := _corps_de(id)
	return cam.unproject_position(c.global_position + Vector3(0, c.hauteur + 0.12, 0)) if c else Vector2.INF

## Quel héros est sous ce doigt ?
func touche(p: Vector2) -> String:
	var l: Array = [[actuel.left(actuel.length() - 1), corps]]
	for a in amis: l.append([a.id, a.corps])
	for x: Array in l:
		var c: Corps = x[1]
		if c == null or not c.visible: continue
		var h := cam.unproject_position(c.global_position + Vector3(0, c.hauteur, 0))
		var b := cam.unproject_position(c.global_position)
		var r := Rect2(minf(h.x, b.x) - (b.y - h.y) * 0.4, h.y - 20, (b.y - h.y) * 0.8, b.y - h.y + 40)
		if r.has_point(p): return x[0]
	return ""

func _vivent(dt: float) -> void:
	for b in bulles: b.t += dt
	bulles = bulles.filter(func(b): return b.t < b.d)
	for a in amis:
		if not a.corps.visible: continue
		a.corps.allure(Vector3.ZERO, a.cap + 0.12 * sin(t * 0.6 + a.pos.x))
		a.t -= dt
		if a.t <= 0.0:
			a.t = randf_range(5.0, 11.0)
			a.corps.jouer(["menu", "menu", "emote", "victoire"].pick_random())
	_t_mot -= dt
	if _t_mot <= 0.0 and amis.size() and amis[0].corps.visible:
		_t_mot = randf_range(9.0, 18.0)
		var a: Dictionary = amis.pick_random()
		bulles.append({"id": a.id, "txt": ["Tu viens ?", "Il paraît qu'on a ouvert le canyon.", "Je connais un raccourci.", "J'ai battu mon record hier.", "Tu as nourri l'escargot ?", "On s'ennuie sans toi.", "J'ai rêvé d'une cosse royale.", "Chut, écoute la musique."].pick_random(), "t": 0.0, "d": 3.4})

var t_anim := 0.0
func fete() -> void:
	if corps:
		corps.jouer("victoire")
		t_anim = -2.0

func _process(dt: float) -> void:
	t += dt
	t_anim += dt
	cote = lerpf(cote, cote_but, 1.0 - exp(-6.0 * dt))
	zoom = lerpf(zoom, zoom_but, 1.0 - exp(-6.0 * dt))
	if corps:
		tourne = lerp_angle(tourne, 0.12 + 0.05 * sin(t * 0.7), 1.0 - exp(-3.0 * dt))
		corps.allure(Vector3.ZERO, tourne)
		if t_anim > 9.0:
			t_anim = 0.0
			corps.jouer("menu")
	_vivent(dt)
	if faune: faune.bouge(dt, PackedVector3Array())
	_place(dt)

func _place(_dt: float) -> void:
	var d := 7.7 / zoom
	var k := pied + Vector3(cote + 0.06 * sin(t * 0.5), 1.02, 0)
	cam.position = k + Vector3(0.5 * sin(t * 0.21), 1.35 + 0.05 * sin(t * 0.4), d)
	cam.look_at(k + Vector3(0, 0.12, 0))

## Un coin près de l'arbre, avec la vue dégagée jusqu'à la caméra.
func _place_libre() -> Vector3:
	var a := arene.arbres[0]
	var mieux := a + Vector3(3.2, 0, 2.4)
	var note := -1e9
	for x in range(0, 15):
		for z in range(-6, 12):
			var p := Vector2(a.x + 2.2 + x * 0.5, a.z + z * 0.5)
			var m := arene.mur(p) - 0.8
			if m < 0.0: continue
			var n := minf(m, 1.0)
			for k in range(1, 18):
				for l in [-0.9, 0.0, 0.9]:
					var q := p + Vector2(l, k * 0.5)
					if absf(q.y) < arene.taille.y / 2 - 0.3: n += clampf(arene.mur(q), -0.6, 0.35) * 0.4
					if arene.herbe(q): n -= 0.5
			if arene.eau(p) < 1.0: n -= 3.0
			n -= absf(p.x - a.x - 3.6) * 0.35 + absf(p.y - a.z - 1.0) * 0.12
			if n > note:
				note = n
				mieux = Vector3(p.x, 0, p.y)
	return mieux

## Fauche l'herbe haute entre le héros et la caméra.
func _fauche() -> void:
	for o in arene.get_children():
		if not (o is MultiMeshInstance3D and o.material_override in arene._couche): continue
		var m: MultiMesh = o.multimesh
		for i in m.instance_count:
			var x := m.get_instance_transform(i)
			var p := x.origin - pied
			var l := 1.5 + maxf(p.z, 0.0) * 0.22
			if p.z > -0.9 and p.z < 9.0 and absf(p.x) < l: m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(x.origin.x, -3, x.origin.z)))
