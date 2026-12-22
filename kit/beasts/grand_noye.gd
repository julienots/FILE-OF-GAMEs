extends "res://kit/beasts/limb.gd"
## Le Grand Noyé : neuf mètres, deux jambes gorgées d'eau. Tout arrive en retard : le bassin tombe sur l'appui,
## le ventre suit, les épaules répondent, les bras balancent une demi-seconde plus tard.
## hunt/giant.gd écrit crouch (affaissement, m), gape (mâchoire, rad) et peer (il se penche pour regarder).

const RATE := 1.0                # phase (rad/s) par m/s de marche : cycle de 6,3 m
var crouch := 0.0
var gape := 0.0
var peer := 0.0
var sleep := 0.0
var _low := 0.0
var _peer := 0.0
var _nap := 0.0
var swing_l := Spring.new()
var swing_r := Spring.new()

func _ready() -> void:
	if skel:
		return
	mount("grand_noye")
	backbone(["bassin", "ventre", "torse", "epaules", "cou", "cou2", "tete"])
	# Le pied droit se pose quand la phase franchit 0, le gauche à PI : c'est là que giant.gd fait trembler la terre.
	human_leg("D", "bassin", 0.0, 0.0, 0.95)
	human_leg("G", "bassin", 0.5, 0.5, 0.95)
	for s in ["D", "G"]:
		human_arm(s, "epaules", 0.0, 0.0, 0.0).arm = true
	duty_walk = 0.64
	duty_run = 0.58
	stride_max = 1.95
	run_at = 3.4
	slack = 0.55
	tempo = 0.5
	for m in mats:
		m.set_shader_parameter("glow_color", Vector3(0.45, 1.0, 0.68))
		m.set_shader_parameter("sway", 0.10)
	set_fx(0.0, 0.0, 0.55, 5.0)

func _omega(speed: float) -> float:
	return maxf(speed * RATE, 0.9)

func _shape(dt: float) -> void:
	var h := hit_curve()
	var c := cry_curve()
	var w := load_shift()
	_low = lerpf(_low, crouch, 1.0 - exp(-3.0 * dt))
	_peer = lerpf(_peer, peer, 1.0 - exp(-1.5 * dt))
	_nap = lerpf(_nap, sleep, 1.0 - exp(-0.8 * dt))
	var br := sin(breath * 0.35)
	# Chute sur chaque appui juste après la pose, remontée au passage de la jambe.
	var fall := pow(maxf(0.0, cos(cyc * TAU * 2.0 - 0.7)), 2.0)
	var goal := Vector3(w.x * 0.55, -0.16 - 0.34 * mov * fall - 0.18 * run_k + 0.05 * br - 0.25 * env("sag", 0.3, 0.5), w.z * 0.25)
	goal.y += -_low - 0.35 * h.y - 0.25 * fear - 0.55 * _peer
	goal.z += 0.35 * h.x - 0.9 * h.y - 0.35 * _peer
	body.step(goal, 26.0, 7.0, dt)
	var sw := sin(cyc * TAU)
	tilt.step(Vector3(-0.05 * mov - 0.05 * run_k - 0.10 * _low + 0.08 * h.x - 0.16 * h.y - 0.10 * _peer, 0.13 * cos(cyc * TAU) * mov, -w.x * 0.07 + 0.05 * sw * mov), 22.0, 6.0, dt)
	var late := sin(cyc * TAU - 0.9) * mov
	var turn := cos(cyc * TAU - 0.5) * mov
	var jolt := spasm * spasm * sin(t * 21.0) * 0.6
	rot[1] = Vector3(0.02 * br - 0.05 * fall * mov - 0.10 * _nap, -0.07 * turn, -0.05 * late)
	rot[2] = Vector3(0.03 * br - 0.06 * fall * mov + 0.14 * h.x - 0.22 * h.y + 0.12 * c - 0.16 * _nap - 0.16 * _peer, -0.10 * turn + 0.05 * jolt * spasm_axis.y, -0.05 * late + 0.04 * jolt * spasm_axis.z)
	rot[3] = Vector3(-0.02 * br + 0.10 * h.x - 0.16 * h.y + 0.10 * c - 0.12 * _nap - 0.12 * _peer, -0.09 * turn, -0.03 * late)
	# Tête : trop lourde, elle roule d'une épaule à l'autre et se redresse par à-coups.
	var snap := env("snap", 0.12, 0.45) * gest_s
	var tl := env("tilt", 0.35, 0.3) * gest_s
	var n := Vector3(0.10 * sin(t * 0.31) - 0.10 * fall * mov - 0.35 * _nap + 0.35 * c - 0.2 * h.y, 0.30 * sin(t * 0.23 + 1.6 * sin(t * 0.11)) * (1.0 - 0.7 * run_k) + 0.35 * snap - clampf(yaw_rate * 0.3, -0.4, 0.4), 0.12 * sin(t * 0.7) + 0.35 * _peer + 0.45 * tl + 0.25 * snap)
	n += spasm_axis * jolt * 0.35
	nape.step(n, 16.0, 4.0, dt)
	var q := nape.x
	rot[4] = Vector3(q.x * 0.3, q.y * 0.3, q.z * 0.25)
	rot[5] = Vector3(q.x * 0.3, q.y * 0.3, q.z * 0.30)
	rot[6] = Vector3(q.x * 0.4, q.y * 0.4, q.z * 0.45)

func _reach(l: Leg, _k: float) -> void:
	if not l.arm:
		return
	var h := hit_curve()
	var hub := pose[l.hub]
	var sh := hub * (l.a0 - rest[l.hub])
	# Bras morts : pendules à l'aplomb de l'épaule, entraînés par le pas opposé.
	var spring := swing_l if l.side < 0.0 else swing_r
	var push := l.side * cos(cyc * TAU - 0.35) * mov
	spring.step(Vector3(0.05 * l.side * sin(t * 0.4), 0.0, 1.15 * push * (0.6 + 0.4 * run_k)), 9.0, 2.4, 1.0 / 60.0)
	var d0 := l.c0 - l.a0
	var g := sh + Vector3(d0.x, d0.y, d0.z) + spring.x
	g.y += 0.10 * absf(spring.x.z) + 0.4 * _low
	g = g.lerp(Vector3(l.side * 1.5, maxf(0.75, sh.y - 5.0), -2.6), _nap * 0.8)
	# La main droite se lève au-dessus de la tête puis s'abat ; la gauche accompagne.
	var arc := smoothstep(0.13, 0.24, strike_t) if strike_t >= 0.0 else 0.0
	var on := clampf(h.x + h.y, 0.0, 1.0) * (1.0 if l.side > 0.0 else 0.6)
	g = g.lerp(Vector3(l.side * lerpf(2.6, 0.5, arc), lerpf(8.6, 0.9, arc), lerpf(-2.2, -5.0, arc)), on)
	g = g.lerp(Vector3(l.side * 3.3, 5.2, -2.6), cry_curve() * 0.55 * (1.0 - on))
	var want := g + (l.foot0 - l.c0)
	l.goal = l.goal.lerp(want, 0.30) if l.goal != Vector3.ZERO else want
	l.pitch = 0.25 * spring.x.z * 0.3 + 0.9 * h.x - 0.5 * h.y
	l.lyaw = 0.0

func _extra(_dt: float) -> void:
	jaw = clampf(gape / 0.75 + cry_curve() * 0.9 + 0.25 * spasm, 0.0, 1.3)
	hang_on(ix["machoire"], spine[6], Vector3(0.10 - 0.42 * jaw + 0.03 * sin(t * 17.0) * cry_curve(), 0, 0.03 * sin(t * 0.9)))
