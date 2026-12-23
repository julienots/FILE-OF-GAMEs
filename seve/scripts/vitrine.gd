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
	arene.pousse(0, 4, 1.0)
	if arene.arbres.size() > 1: arene.pousse(1, 3, 0.5)
	pied = arene.arbres[0] + Vector3(3.2, 0, 2.4)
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
	var d := 8.6 / zoom
	var k := pied + Vector3(cote + 0.06 * sin(t * 0.5), 1.18, 0)
	cam.position = k + Vector3(0.5 * sin(t * 0.21), 1.35 + 0.05 * sin(t * 0.4), d)
	cam.look_at(k + Vector3(0, 0.12, 0))
