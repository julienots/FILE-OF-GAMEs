extends Node3D
## Une caméra de surveillance du quartier.
## Elle voit un point s'il est dans sa portée, dans son champ (horizontal et vertical)
## et si aucun obstacle de la couche OCCLUDER ne coupe la ligne de vue.
## Le balayage est déterministe : même phase, mêmes angles, à chaque partie.
const Tuning = preload("res://ciel/core/tuning.gd")

signal turning(moving: bool)

@export var cam_id := "cam"
@export var label := "la caméra"        # nom utilisé par Nora et le carnet
@export var yaw_center := 0.0            # degrés, 0 = regarde vers -Z
@export var sweep := 0.0                 # demi-amplitude en degrés, 0 = fixe
@export var pitch := -18.0
@export var range_m := Tuning.CAM_RANGE
@export var fov := Tuning.CAM_FOV
@export var vfov := Tuning.CAM_VFOV
@export var speed := Tuning.CAM_SWEEP_SPEED
@export var dwell := Tuning.CAM_DWELL
@export var phase := 0.0                 # décalage de départ dans le cycle (s)
var active := true:
	set(v):
		active = v
		if is_instance_valid(head):
			head.rotation_degrees.x = pitch if v else -55.0

var head := Node3D.new()                 # pivote ; -Z = axe optique
var yaw := 0.0                           # angle courant (degrés)
var _t := 0.0
var _moving := false

func _ready() -> void:
	head.name = "Head"
	add_child(head)
	_t = phase
	_apply(0.0)

## Durée d'un cycle complet de balayage (aller, pause, retour, pause).
func cycle() -> float:
	if sweep <= 0.0:
		return 0.0
	return 2.0 * (2.0 * sweep / speed) + 2.0 * dwell

## Angle de balayage à l'instant t du cycle (fonction pure, testable).
func yaw_at(t: float) -> float:
	if sweep <= 0.0:
		return yaw_center
	var travel := 2.0 * sweep / speed
	var c := cycle()
	var u := fposmod(t, c)
	if u < travel:
		return yaw_center - sweep + 2.0 * sweep * (u / travel)
	u -= travel
	if u < dwell:
		return yaw_center + sweep
	u -= dwell
	if u < travel:
		return yaw_center + sweep - 2.0 * sweep * (u / travel)
	return yaw_center - sweep

func _physics_process(delta: float) -> void:
	if not active:
		return
	_apply(delta)

func _apply(delta: float) -> void:
	_t += delta
	var before := yaw
	yaw = yaw_at(_t)
	head.rotation_degrees = Vector3(pitch if active else -55.0, yaw, 0.0)
	var moving := absf(yaw - before) > 0.0001
	if moving != _moving:
		_moving = moving
		turning.emit(moving)

func is_moving() -> bool:
	return _moving

func eye() -> Vector3:
	return head.global_position

func forward() -> Vector3:
	return -head.global_transform.basis.z

## 0 visible · 1 hors de portée · 2 hors champ · 3 masqué · 4 éteinte
enum { SEES, TOO_FAR, OUT_OF_VIEW, BLOCKED, OFF }

## Géométrie seule (sans rayon) : portée et champ.
func in_cone(p: Vector3) -> int:
	if not active:
		return OFF
	var d := p - eye()
	var dist := d.length()
	if dist > range_m:
		return TOO_FAR
	var local := head.global_transform.basis.inverse() * d
	if -local.z <= 0.01:
		return OUT_OF_VIEW
	var h := rad_to_deg(atan2(local.x, -local.z))
	var v := rad_to_deg(atan2(local.y, Vector2(local.x, local.z).length()))
	if absf(h) > fov * 0.5 or absf(v) > vfov * 0.5:
		return OUT_OF_VIEW
	return SEES

## Test complet avec ligne de vue. `hit` reçoit le point d'impact si masqué.
func sees(p: Vector3, space: PhysicsDirectSpaceState3D, hit := {}) -> int:
	var c := in_cone(p)
	if c != SEES:
		return c
	var q := PhysicsRayQueryParameters3D.create(eye(), p, Tuning.LAYER_OCCLUDER)
	q.hit_from_inside = false
	var r := space.intersect_ray(q)
	if r.is_empty():
		return SEES
	if eye().distance_to(r.position) >= eye().distance_to(p) - 0.06:
		return SEES
	hit["position"] = r.position
	hit["collider"] = r.collider
	return BLOCKED

func serialize_state() -> Dictionary:
	return {"t": _t, "active": active}

func restore_state(d: Dictionary) -> void:
	_t = float(d.get("t", phase))
	active = bool(d.get("active", true))
	_apply(0.0)
