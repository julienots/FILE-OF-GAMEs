extends "res://kit/beasts/monster.gd"
## La Mère-Corbeau (espèce 5) : marche sur ses poignets d'aile, coudes plus hauts que le dos.
func model() -> PackedScene: return preload("res://kit/beasts/corbeau_mere.glb")
func sheets() -> Array: return [preload("res://kit/beasts/corbeau_mere_albedo.png"), preload("res://kit/beasts/corbeau_mere_normal.png"), preload("res://kit/beasts/corbeau_mere_orm.png")]
func tune() -> void:
	gait.top = [1.5, 3.4, 6.6]; gait.stride = [1.5, 2.3, 3.6]; gait.duty = [0.64, 0.48, 0.34]; gait.lift = [0.20, 0.26, 0.34]; gait.bob = [0.03, 0.05, 0.10]
	gait.toe = -0.05; gait.idle_step = 0.18; gait.scale_len = 1.3; gait.crouch = 0.07; gait.flex = 0.8; gait.spine_flex = 0.12
	gait.setup_toe()
	idle_neck = [-0.15, 0.05, -0.05]; run_neck = [-0.30, -0.05, 0.15]; low_neck = [-0.65, -0.55, -0.30]
	jaw_rest = 0.10; jaw_max = 0.70; glow_base = 1.8
	lunge = Vector3(0, -0.12, -0.50); windup = Vector3(0, 0.06, 0.24); mouth_off = Vector3(0, -0.06, -0.55)
	strike_neck = [[0.45, 0.35, -0.55], [-0.45, -0.30, 0.10]]
	tail_curve = 0.0; tail_amp = 0.06
