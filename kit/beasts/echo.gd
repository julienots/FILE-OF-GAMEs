extends "res://kit/beasts/monster.gd"
## L'Écho du déversoir (espèce 0) : cerf noyé, six yeux, bois chargés d'algues.
func model() -> PackedScene: return preload("res://kit/beasts/echo.glb")
func sheets() -> Array: return [preload("res://kit/beasts/echo_albedo.png"), preload("res://kit/beasts/echo_normal.png"), preload("res://kit/beasts/echo_orm.png")]
func tune() -> void:
	gait.top = [1.6, 3.4, 6.4]; gait.stride = [1.65, 2.5, 3.9]; gait.duty = [0.64, 0.46, 0.31]; gait.lift = [0.15, 0.20, 0.28]; gait.bob = [0.02, 0.04, 0.085]
	gait.toe = -0.07; gait.idle_step = 0.17; gait.scale_len = 1.24; gait.crouch = 0.05; gait.up_trot = 2.3; gait.up_gallop = 4.4
	gait.setup_toe()
	idle_neck = [0.10, 0.05, 0.0]; run_neck = [0.05, 0.08, 0.12]; low_neck = [-0.42, -0.38, 0.10]
	jaw_rest = 0.16; jaw_max = 0.85
	lunge = Vector3(0, -0.10, -0.60); mouth_off = Vector3(0, -0.24, -0.42)
	tail_curve = 0.04
