extends Node
## En rendu Compatibility, un maillage ne reçoit que huit lumières, et celles déjà fondues par la distance comptent encore :
## selon la maison, c'est sa propre lampe qui sautait. Les lumières lointaines sont donc retirées du rendu
## (l'état `visible` du nœud, lu par le jeu, ne change pas), puis rendues dès que la caméra revient.
const STEP := .15
const MOST := 7            # la huitième place reste à une torche ou à une hantise
var _list: Array = []      # [lumière, distance d'extinction]
var _t := 0.0

func gather(root: Node) -> void:
	for l: OmniLight3D in root.find_children("*", "OmniLight3D", true, false):
		if l.distance_fade_enabled:
			_list.append([l, l.distance_fade_begin + l.distance_fade_length + 1.0])
	update()

func keep(eye: Vector3) -> Array:
	## Les lumières gardées au rendu pour cet œil : à portée, les plus proches d'abord, jamais plus que MOST.
	var l := []
	for e in _list:
		if is_instance_valid(e[0]) and e[0].is_visible_in_tree():
			var d: float = eye.distance_to(e[0].global_position)
			if d < e[1]:
				l.append([d, e[0]])
	l.sort_custom(func(x, y): return x[0] < y[0])
	return l.slice(0, MOST).map(func(x): return x[1])

func update() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var kept := keep(cam.global_position)
	for e in _list:
		if is_instance_valid(e[0]):
			RenderingServer.instance_set_visible(e[0].get_instance(), e[0] in kept)

func _process(dt: float) -> void:
	_t += dt
	if _t >= STEP:
		_t = 0.0
		update()
