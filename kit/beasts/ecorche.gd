extends "res://kit/beasts/monster.gd"
## L'Écorché (espèce 4) : loup géant sans peau, mâchoire décrochée. Le plus rapide, le plus nerveux.
func model() -> PackedScene: return preload("res://kit/beasts/ecorche.glb")
func sheets() -> Array: return [preload("res://kit/beasts/ecorche_albedo.png"), preload("res://kit/beasts/ecorche_normal.png"), preload("res://kit/beasts/ecorche_orm.png")]
func tune() -> void:
	gait.top = [1.7, 3.6, 8.4]; gait.stride = [1.45, 2.2, 4.4]; gait.duty = [0.62, 0.44, 0.27]; gait.lift = [0.14, 0.20, 0.30]; gait.bob = [0.02, 0.045, 0.10]
	gait.toe = -0.09; gait.idle_step = 0.16; gait.scale_len = 1.3; gait.crouch = 0.10; gait.spine_flex = 0.34; gait.up_trot = 2.5; gait.up_gallop = 4.6
	gait.setup_toe()
	idle_neck = [-0.34, -0.10, 0.30]; run_neck = [-0.36, -0.08, 0.40]; low_neck = [-0.75, -0.45, 0.35]
	jaw_rest = 0.42; jaw_max = 1.05; jaw_side = 0.10
	lunge = Vector3(0, -0.02, -0.75); windup = Vector3(0, -0.20, 0.30); mouth_off = Vector3(0, -0.12, -0.40)
	strike_neck = [[0.30, 0.10, -0.35], [0.05, -0.10, 0.10]]
	tail_curve = 0.02; glow_base = 1.6
