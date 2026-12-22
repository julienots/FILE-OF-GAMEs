extends "res://kit/beasts/limb.gd"
## La Gorge : une masse portée par quatre membres trop courts ; le ventre suit avec retard, la fente bâille et se referme.

var sac := Spring.new()
var _open := 0.0
var _gulp := 0.0

func _ready() -> void:
	if skel:
		return
	mount("gorge")
	backbone(["bassin", "ventre", "torse", "epaules", "cou", "cou2", "tete"])
	for s in ["D", "G"]:
		var k := 0.0 if s == "D" else 0.5
		human_arm(s, "epaules", k + 0.25, k * 0.45 + 0.02, 0.17)
	for s in ["D", "G"]:
		var k := 0.0 if s == "D" else 0.5
		human_leg(s, "bassin", k + 0.5, 0.50 + k * 0.45, 0.15)
	duty_walk = 0.74
	duty_run = 0.50
	stride_max = 0.40
	run_at = 3.9

func _shape(dt: float) -> void:
	var h := hit_curve()
	var c := cry_curve()
	var w := load_shift()
	var br := sin(breath * 0.7)
	var sag := env("sag", 0.3, 0.5)
	# Lourd : chaque appui enfonce la masse, elle roule d'un côté sur l'autre.
	var drop := absf(sin(cyc * TAU * (2.0 - run_k) + 0.5))
	var goal := Vector3(w.x * 0.50, -0.075 * mov * drop - 0.05 * run_k + 0.02 * br - 0.13 * sag, w.z * 0.2)
	goal += Vector3(0, -0.12 * h.x + 0.12 * h.y, 0.26 * h.x - 0.48 * h.y)
	goal.y += -0.10 * fear - 0.06 * in_air + 0.08 * c
	body.step(goal, 60.0, 9.5, dt)
	var gal := sin(cyc * TAU + 0.9) * run_k * mov
	tilt.step(Vector3(0.11 * gal + 0.16 * h.x - 0.12 * h.y + 0.12 * c, 0.05 * sin(cyc * TAU) * mov, -w.x * 0.34 + 0.05 * sin(cyc * TAU) * mov), 50.0, 8.5, dt)
	var jolt := spasm * spasm * sin(t * 52.0)
	rot[1] = Vector3(0.02 * br - 0.05 * gal, 0, 0)
	rot[2] = Vector3(0.02 * br, 0, 0.02 * jolt)
	rot[3] = Vector3(0.03 * gal, 0, 0)
	# Petite tête morte au bout de son cou : elle dodeline, sans volonté, puis se lève quand la gueule s'ouvre.
	var snap := env("snap", 0.05, 0.45) * gest_s
	var tl := env("tilt", 0.35, 0.3) * gest_s
	var n := Vector3(0.12 * sin(t * 0.9) - body.v.y * 0.5 - 0.15, 0.25 * sin(t * 0.37), 0.20 * sin(t * 0.61) + 0.6 * tl)
	n += Vector3(0.5 * _open - 0.35 * h.x, 0.6 * snap - clampf(yaw_rate * 0.12, -0.5, 0.5), 0.6 * snap) + spasm_axis * jolt * 0.6
	nape.step(n, 34.0, 4.5, dt)
	var q := nape.x
	rot[4] = Vector3(q.x * 0.35, q.y * 0.3, q.z * 0.25)
	rot[5] = Vector3(q.x * 0.35, q.y * 0.3, q.z * 0.35)
	rot[6] = Vector3(q.x * 0.40, q.y * 0.4, q.z * 0.50)

func _reach(l: Leg, _k: float) -> void:
	# Il se cabre, les deux bras s'écartent puis rabattent la proie dans la fente.
	if not l.front:
		return
	var h := hit_curve()
	l.free = clampf(h.x + h.y, 0.0, 1.0)
	if l.free > 0.0:
		var arc := smoothstep(0.14, 0.26, strike_t)
		l.goal = Vector3(l.side * lerpf(1.45, 0.34, arc), lerpf(1.35, 1.0, arc), lerpf(-1.25, -1.72, arc))
		l.pitch = 0.5 * l.free

func _extra(dt: float) -> void:
	var h := hit_curve()
	# Le sac a son propre poids : ballottement amorti, souffle, déglutition qui remonte.
	var a := Vector3(-body.v.x * 0.10 - yaw_rate * 0.03, -body.v.y * 0.14, -body.v.z * 0.10)
	sac.step(a, 70.0, 5.5, dt)
	_gulp = maxf(0.0, sin(t * 0.55 + 1.7 * sin(t * 0.21)) - 0.72) * 3.0
	var p := pose[spine[1]]
	var b: int = ix["sac"]
	var puff := 0.018 * sin(breath * 0.7) + 0.03 * _gulp * sin(t * 9.0) + 0.03 * spasm * sin(t * 47.0) - 0.05 * h.x + 0.04 * h.y
	pose[b] = Transform3D(p.basis * Basis.from_euler(Vector3(sac.x.z, 0, -sac.x.x) * 0.6).scaled(Vector3(1.0 + puff, 1.0 - puff * 0.5, 1.0 + puff)), p * (rest[b] - rest[spine[1]]) + sac.x)
	# Fente : elle respire, bâille pour frapper, claque.
	var want := clampf(0.10 + 0.09 * sin(breath * 0.7) + 0.35 * env("sniff", 0.3, 0.4) + 0.3 * fear + 0.15 * run_k + spasm * 0.2 + h.x * 1.0 + h.y * 0.25 + cry_curve() * 1.2, 0.0, 1.3)
	_open = lerpf(_open, want, 1.0 - exp(-(16.0 if want > _open else 22.0) * dt))
	jaw = _open
	for s in ["D", "G"]:
		var k := 1.0 if s == "D" else -1.0
		var l: int = ix["levre" + s]
		var o := pose[b]
		var r := Vector3(0.05 * sin(t * 2.1 + k), -k * (0.42 * _open - 0.10) + 0.04 * sin(t * 37.0 + k) * cry_curve(), 0)
		pose[l] = Transform3D(o.basis * Basis.from_euler(r), o * (rest[l] - rest[b] + Vector3(k * (0.10 * _open - 0.05), 0, 0)))
	hang_on(ix["machoire"], spine[6], Vector3(-0.10 - 0.45 * _open - 0.1 * spasm, 0, 0))
