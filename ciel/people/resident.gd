extends Node3D
## Un habitant : un corps qui marche, s'arrête, se tourne, fait signe, s'assoit.
## Les décisions (où aller, quoi dire, à qui transmettre) sont prises par le jeu (people/town.gd)
## à partir de la mémoire (people/memory.gd). Ici, seulement le corps.
const Tuning = preload("res://ciel/core/tuning.gd")
const Interactable = preload("res://ciel/world/interactable.gd")

signal arrived(id: String)

@export var person_id := "habitant"
@export var display_name := "Habitant"
var speed := 1.35
var path := PackedVector3Array()
var goal_name := ""
var talk := Interactable.new()
var body := AnimatableBody3D.new()
var rig := Node3D.new()
var arm_r := Node3D.new()
var arm_l := Node3D.new()
var head := Node3D.new()
var _phase := 0.0
var _wave := 0.0
var sitting := false
var look_target := Vector3.INF
var nav: RefCounted

const LOOKS := {
	# silhouette : hauteur, carrure, couleur du haut, du bas, tête, accessoire
	"nora": {"h": 1.62, "w": 0.36, "top": Color("d8a733"), "bottom": Color("2e3340"), "hair": Color("2a2420"), "acc": "capuche"},
	"malik": {"h": 1.84, "w": 0.42, "top": Color("f3efe6"), "bottom": Color("4b4c52"), "hair": Color("1e1a17"), "acc": "calot"},
	"elise": {"h": 1.66, "w": 0.38, "top": Color("bfa98a"), "bottom": Color("6d5a47"), "hair": Color("b9b4ac"), "acc": "chignon"},
	"bernard": {"h": 1.78, "w": 0.5, "top": Color("5d6b7a"), "bottom": Color("3c3d42"), "hair": Color("9a948a"), "acc": "casquette"},
	"gisele": {"h": 1.58, "w": 0.4, "top": Color("d79a9a"), "bottom": Color("7a5a6a"), "hair": Color("8a5a3a"), "acc": "boucles"},
	"pujol": {"h": 1.7, "w": 0.4, "top": Color("6f8a5a"), "bottom": Color("5a5550"), "hair": Color("e6e2da"), "acc": "chauve"},
	"double": {"h": 1.72, "w": 0.4, "top": Color("4d6a8a"), "bottom": Color("3a3f46"), "hair": Color("3a2c22"), "acc": "chaussures"},
	"chauffeur": {"h": 1.7, "w": 0.4, "top": Color("8a8d91"), "bottom": Color("3a3f46"), "hair": Color("3a2c22"), "acc": ""},
}

func _ready() -> void:
	add_to_group("residents")
	add_to_group("door_blockers")
	add_child(rig)
	_build_body()
	body.collision_layer = Tuning.LAYER_PEOPLE
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.85
	body.add_child(cs)
	add_child(body)
	talk.label = "Parler à " + display_name
	talk.height = 1.4
	talk.radius = 2.8
	talk.add_to_group("interactable")
	add_child(talk)

func _mi(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func _build_body() -> void:
	var L: Dictionary = LOOKS.get(person_id, LOOKS["chauffeur"])
	var h: float = L["h"]
	var w: float = L["w"]
	var leg_h := h * 0.46
	for s in [-1, 1]:
		var leg := CapsuleMesh.new()
		leg.radius = w * 0.2
		leg.height = leg_h
		_mi(rig, leg, L["bottom"], Vector3(s * w * 0.24, leg_h * 0.5, 0))
		var shoe := BoxMesh.new()
		shoe.size = Vector3(w * 0.32, 0.09, 0.27)
		_mi(rig, shoe, Color("2f4a6d") if L["acc"] == "chaussures" else Color("2a2a2a"), Vector3(s * w * 0.24, 0.045, -0.05))
	var torso := CapsuleMesh.new()
	torso.radius = w * 0.5
	torso.height = h * 0.42
	_mi(rig, torso, L["top"], Vector3(0, leg_h + h * 0.17, 0))
	if person_id == "malik":
		var apron := BoxMesh.new()
		apron.size = Vector3(w * 0.8, h * 0.4, 0.04)
		_mi(rig, apron, Color("ffffff"), Vector3(0, leg_h + 0.12, -w * 0.48))
	if person_id == "bernard":
		var band := BoxMesh.new()
		band.size = Vector3(0.12, 0.08, 0.16)
		_mi(rig, band, Color("c46a4a"), Vector3(w * 0.55, leg_h + h * 0.26, 0))
	if person_id == "nora":
		var pack := BoxMesh.new()
		pack.size = Vector3(w * 0.8, h * 0.24, 0.18)
		_mi(rig, pack, Color("3e5a4a"), Vector3(0, leg_h + h * 0.2, w * 0.55))
		var ant := CylinderMesh.new()
		ant.top_radius = 0.008
		ant.bottom_radius = 0.012
		ant.height = 0.3
		_mi(rig, ant, Color("1c1c1c"), Vector3(w * 0.3, leg_h + h * 0.4, w * 0.6))
	if person_id == "elise":
		var bag := BoxMesh.new()
		bag.size = Vector3(0.08, 0.24, 0.3)
		_mi(rig, bag, Color("5a3a2a"), Vector3(-w * 0.62, leg_h - 0.05, 0))
	# bras
	for s in [-1, 1]:
		var arm := arm_r if s > 0 else arm_l
		arm.position = Vector3(s * w * 0.62, leg_h + h * 0.34, 0)
		rig.add_child(arm)
		var am := CapsuleMesh.new()
		am.radius = w * 0.14
		am.height = h * 0.36
		_mi(arm, am, L["top"].darkened(0.08), Vector3(0, -h * 0.16, 0))
	# tête
	head.position = Vector3(0, leg_h + h * 0.42 + 0.13, 0)
	rig.add_child(head)
	var hs := SphereMesh.new()
	hs.radius = 0.13
	hs.height = 0.27
	_mi(head, hs, Color("e6c4a6") if person_id != "malik" else Color("b98760"), Vector3.ZERO)
	var nose := BoxMesh.new()
	nose.size = Vector3(0.03, 0.05, 0.05)
	_mi(head, nose, Color("d9b293"), Vector3(0, -0.01, -0.13))
	match L["acc"]:
		"capuche":
			var hood := SphereMesh.new()
			hood.radius = 0.16
			hood.height = 0.26
			_mi(head, hood, L["top"].darkened(0.05), Vector3(0, 0.03, 0.03))
		"calot":
			var cap := CylinderMesh.new()
			cap.top_radius = 0.12
			cap.bottom_radius = 0.135
			cap.height = 0.12
			_mi(head, cap, Color("ffffff"), Vector3(0, 0.13, 0))
		"chignon":
			var bun := SphereMesh.new()
			bun.radius = 0.07
			bun.height = 0.14
			_mi(head, bun, L["hair"], Vector3(0, 0.08, 0.13))
			_mi(head, hs, L["hair"], Vector3(0, 0.02, 0.015)).scale = Vector3(1.04, 0.9, 1.0)
		"casquette":
			var c := CylinderMesh.new()
			c.top_radius = 0.135
			c.bottom_radius = 0.14
			c.height = 0.08
			_mi(head, c, Color("2f3f55"), Vector3(0, 0.1, 0))
			var visor := BoxMesh.new()
			visor.size = Vector3(0.2, 0.02, 0.12)
			_mi(head, visor, Color("2f3f55"), Vector3(0, 0.07, -0.16))
		"boucles":
			for i in 6:
				var cl := SphereMesh.new()
				cl.radius = 0.06
				cl.height = 0.12
				_mi(head, cl, L["hair"], Vector3(cos(i) * 0.11, 0.07, sin(i) * 0.11 + 0.03))
		"chauve":
			var fringe := SphereMesh.new()
			fringe.radius = 0.135
			fringe.height = 0.14
			_mi(head, fringe, L["hair"], Vector3(0, -0.02, 0.02))
		_:
			_mi(head, hs, L["hair"], Vector3(0, 0.03, 0.02)).scale = Vector3(1.03, 0.85, 1.0)

func place_at(p: Vector3, yaw := 0.0) -> void:
	path = PackedVector3Array()
	position = p
	rotation.y = yaw
	goal_name = ""

## Marche jusqu'à un repère, par le graphe.
func go_to(target: Vector3, name := "") -> void:
	if nav == null:
		path = PackedVector3Array([target])
	else:
		path = nav.path(position, target)
	goal_name = name
	sitting = false

func is_walking() -> bool:
	return path.size() > 0

func face(p: Vector3) -> void:
	var d := p - position
	if Vector2(d.x, d.z).length() > 0.05:
		rotation.y = atan2(-d.x, -d.z)

func wave(duration := 1.6) -> void:
	_wave = duration

func _physics_process(delta: float) -> void:
	if path.size() > 0:
		var t := path[0]
		var d := t - position
		var flat := Vector2(d.x, d.z)
		var step := speed * delta
		if flat.length() <= step or (path.size() > 1 and flat.length() < 0.25):
			position = Vector3(t.x, t.y, t.z) if path.size() == 1 else Vector3(t.x, position.y, t.z)
			path.remove_at(0)
			if path.size() == 0:
				arrived.emit(goal_name)
		else:
			var dir := Vector3(d.x, 0, d.z).normalized()
			position += dir * step
			position.y = lerpf(position.y, t.y, clampf(step / maxf(flat.length(), 0.01), 0.0, 1.0))
			rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 10.0 * delta)
		_phase += delta * speed * 4.2
	else:
		_phase = lerpf(_phase, 0.0, 0.1) if fmod(_phase, PI) < 0.2 else _phase + delta * 3.0
		if look_target != Vector3.INF:
			var lt := look_target - position
			rotation.y = lerp_angle(rotation.y, atan2(-lt.x, -lt.z), 4.0 * delta)
	body.global_transform = global_transform
	_animate(delta)

func _animate(delta: float) -> void:
	var walking := path.size() > 0
	var s := sin(_phase) * (0.55 if walking else 0.0)
	arm_l.rotation.x = s
	rig.position.y = absf(sin(_phase)) * 0.04 if walking else 0.0
	if _wave > 0.0:
		_wave -= delta
		arm_r.rotation = Vector3(0, 0, 2.6 + sin(_wave * 12.0) * 0.35)
	else:
		arm_r.rotation = Vector3(-s, 0, 0)
	rig.scale.y = 0.82 if sitting else 1.0
	rig.position.y -= 0.0
