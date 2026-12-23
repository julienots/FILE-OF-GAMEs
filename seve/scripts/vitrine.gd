class_name Vitrine extends Node3D
## Décor des menus : une arène vue de près, le héros choisi au premier plan.
var arene: Arene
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
