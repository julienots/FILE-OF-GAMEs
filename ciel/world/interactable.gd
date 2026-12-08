extends Node3D
## Quelque chose qu'on peut examiner, actionner, pousser ou à qui parler.
## Zone généreuse : on choisit l'objet le plus proche dans un cône devant le regard,
## jamais un appui sur quelques pixels.
const Tuning = preload("res://ciel/core/tuning.gd")

@export var label := "Examiner"
@export var radius := Tuning.INTERACT_RANGE
@export var height := 1.2               # hauteur du point visé
var enabled := true
var action: Callable                     # action(player)
var label_fn: Callable                   # optionnel : libellé dynamique

func target() -> Vector3:
	return global_position + Vector3.UP * height

func current_label() -> String:
	return label_fn.call() if label_fn.is_valid() else label

func use(player: Node3D) -> void:
	if action.is_valid():
		action.call(player)

## Score de sélection (plus petit = meilleur), ou -1 si hors de portée.
func score(eye: Vector3, look: Vector3, feet: Vector3) -> float:
	if not enabled or not is_visible_in_tree():
		return -1.0
	var flat := Vector2(feet.x - global_position.x, feet.z - global_position.z).length()
	if flat > radius or absf(feet.y - global_position.y) > 2.4:
		return -1.0
	var to := target() - eye
	var ang := rad_to_deg(look.angle_to(to.normalized()))
	if ang > Tuning.INTERACT_ANGLE and flat > 0.9:
		return -1.0
	return flat + ang * 0.05

static func find_best(tree: SceneTree, player: Node3D) -> Node3D:
	var best: Node3D = null
	var best_s := INF
	for n in tree.get_nodes_in_group("interactable"):
		var s: float = n.score(player.eye(), player.looking_at_dir(), player.global_position)
		if s >= 0.0 and s < best_s:
			best_s = s
			best = n
	return best
