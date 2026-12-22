extends "res://kit/beasts/limb.gd"
## Le Pendu : il se hale sur ses deux longs bras ; le bassin racle, les jambes mortes et la corde traînent,
## la tête pend à l'envers au bout du cou brisé et ballotte à contretemps.

var _head := Spring.new()
var _pv := Vector3.ZERO

func _ready() -> void:
	if skel:
		return
	mount("pendu")
	backbone(["bassin", "ventre", "torse", "epaules", "cou", "cou2", "tete"])
	human_arm("D", "epaules", 0.0, 0.0, 0.34)
	human_arm("G", "epaules", 0.5, 0.16, 0.34)
	for s in ["D", "G"]:
		var foot := rest[ix["orteils" + s]]
		var ankle := rest[ix["pied" + s]]
		trail(["cuisse" + s, "tibia" + s, "pied" + s], "bassin", foot + (foot - ankle) * 0.3, 0.9, 0.07)
	trail(["corde1", "corde2", "corde3", "corde4", "corde5"], "bassin", rest[ix["corde5"]] + Vector3(0, 0, 0.30), 0.15, 0.02)
	duty_walk = 0.62
	duty_run = 0.46
	stride_max = 0.86
	run_at = 4.0

func _shape(dt: float) -> void:
	var h := hit_curve()
	var c := cry_curve()
	var w := load_shift()
	var br := sin(breath)
	var sag := env("sag", 0.3, 0.5)
	var lift := maxf(legs[0].up, legs[1].up)
	# Traction : le corps monte sur le bras planté puis retombe de tout son poids.
	var pull := sin(cyc * TAU * lerpf(2.0, 1.0, run_k) + 0.8) * mov
	var goal := Vector3(w.x * 0.42, 0.05 * pull - 0.06 * run_k + 0.012 * br - 0.12 * sag, 0.07 * pull)
	goal += Vector3(0, 0.05 * h.x - 0.06 * h.y, 0.22 * h.x - 0.40 * h.y)
	goal.y += -0.08 * fear - 0.10 * in_air + 0.05 * c
	body.step(goal, 85.0, 12.0, dt)
	body.x.y = maxf(body.x.y, -0.26)
	tilt.step(Vector3(0.10 * pull * (1.0 + run_k) + 0.22 * h.x - 0.16 * h.y + 0.10 * c + 0.05 * in_air, 0.12 * sin(cyc * TAU) * mov * (1.0 - 0.6 * run_k), -w.x * 0.36), 75.0, 11.0, dt)
	var tw := sin(cyc * TAU + 0.4) * mov * (1.0 - 0.5 * run_k)
	var jolt := spasm * spasm * sin(t * 61.0)
	rot[1] = Vector3(0.05 * pull + 0.02 * br, 0.10 * tw, 0.10 * tw)
	rot[2] = Vector3(0.08 * pull + 0.03 * br + 0.10 * h.x, -0.12 * tw, -0.08 * tw + 0.07 * jolt * spasm_axis.z)
	rot[3] = Vector3(-0.06 * pull + 0.12 * h.x - 0.12 * h.y, -0.12 * tw + 0.08 * jolt * spasm_axis.y, 0.06 * tw)
	# La tête est un pendule : elle subit l'accélération du corps, puis se redresse seule, d'un coup, pour regarder.
	var acc := (lvel + body.v - _pv) / maxf(dt, 0.004)
	_pv = lvel + body.v
	acc = acc.limit_length(30.0)
	var snap := env("snap", 0.04, 0.4) * gest_s
	var tl := env("tilt", 0.3, 0.3) * gest_s
	var look := env("sniff", 0.2, 0.3)
	var n := Vector3(-acc.z * 0.022 + 0.16 * sin(t * 0.7) - 0.30 * run_k, 0.7 * snap + 0.35 * tl, acc.x * 0.022 + 0.10 * sin(t * 0.53) + 0.5 * tl - yaw_rate * 0.12)
	n += Vector3(0.45 * look + 0.65 * c - 0.5 * h.x + 0.85 * h.y, 0.0, 0.0) + spasm_axis * jolt * 0.7
	_head.step(n.clampf(-1.1, 1.1), 42.0, 3.6, dt)
	var q := _head.x
	rot[4] = Vector3(q.x * 0.25, q.y * 0.2, q.z * 0.30)
	rot[5] = Vector3(q.x * 0.35, q.y * 0.3, q.z * 0.35)
	rot[6] = Vector3(q.x * 0.40 + 0.05 * h.z, q.y * 0.6 + 0.10 * h.z, q.z * 0.40)

func _reach(l: Leg, _k: float) -> void:
	# Il se dresse sur un bras et abat l'autre.
	var h := hit_curve()
	var on := clampf(h.x + h.y, 0.0, 1.0) * (1.0 if l.side > 0.0 else 0.55)
	l.free = on
	if on > 0.0:
		var arc := smoothstep(0.13, 0.24, strike_t)
		l.goal = Vector3(l.side * lerpf(0.85, 0.16, arc), lerpf(1.75, 0.30, arc), lerpf(-0.80, -1.75, arc))
		l.pitch = lerpf(1.0, -0.4, arc) * on

func _extra(dt: float) -> void:
	for s in ["D", "G"]:
		hang_on(ix["orteils" + s], ix["pied" + s], Vector3(0.12 * spasm, 0, 0))
	var h := hit_curve()
	# Tête à l'envers : la mâchoire tombe vers le haut du monde, par secousses, comme s'il cherchait l'air.
	var gasp := pow(maxf(0.0, sin(breath * 0.5)), 6.0) * 0.45
	var want := clampf(0.05 + gasp + spasm * 0.3 + 0.35 * fear + h.y * 1.1 + cry_curve() * 1.15 - h.x * 0.3, 0.0, 1.2)
	jaw = lerpf(jaw, want, 1.0 - exp(-(24.0 if want > jaw else 8.0) * dt))
	hang_on(ix["machoire"], spine[6], Vector3(-0.12 + jaw * 0.62 + 0.05 * sin(t * 39.0) * cry_curve(), 0.10 * spasm, 0))
