extends "res://kit/beasts/limb.gd"
## La Mariée : renversée, le ventre au ciel ; elle avance comme un crabe, par saccades, la tête à l'envers qui sourit.

var _look := Vector3.ZERO

func _ready() -> void:
	if skel:
		return
	mount("mariee")
	backbone(["bassin", "ventre", "torse", "epaules", "cou", "cou2", "tete"])
	# Le corps est retourné : D et G sont échangés, seul le côté réel compte.
	for s in ["D", "G"]:
		var k := 0.0 if rest[ix["main" + s]].x > 0.0 else 0.5
		human_arm(s, "epaules", k + 0.22, k * 0.7 + 0.05, 0.26)
	for s in ["D", "G"]:
		var k := 0.0 if rest[ix["pied" + s]].x > 0.0 else 0.5
		human_leg(s, "bassin", k + 0.5, 0.45 + k * 0.7, 0.24)
	trail(["traine1", "traine2", "traine3", "traine4"], "bassin", rest[ix["traine4"]] + Vector3(0, 0, 0.4), 0.5, 0.03)
	trail(["voile1", "voile2", "voile3"], "tete", rest[ix["voile3"]] + Vector3(0, 0, 0.35), 0.8, 0.03)
	stride_max = 0.66
	run_at = 4.4

func _shape(dt: float) -> void:
	var h := hit_curve()
	var c := cry_curve()
	var w := load_shift()
	var step := sin(cyc * TAU * 2.0 + 0.6)
	var br := sin(breath)
	var sag := env("sag", 0.3, 0.5)
	# Saccades : le corps avance par crans, jamais tout à fait en rythme.
	var tic := signf(step) * pow(absf(step), 0.35)
	var goal := Vector3(w.x * 0.36, -0.035 * mov * tic - 0.07 * run_k + 0.022 * br - 0.16 * sag, w.z * 0.2 + 0.03 * tic * mov)
	goal += Vector3(0, 0.10 * h.x + 0.10 * h.y, 0.20 * h.x - 0.42 * h.y)
	goal.y += -0.10 * fear - 0.10 * in_air + 0.12 * c
	body.step(goal, 120.0, 14.0, dt)
	var gal := sin(cyc * TAU + 0.9) * run_k * mov
	tilt.step(Vector3(0.09 * gal + 0.12 * h.x - 0.14 * h.y + 0.10 * c, 0.09 * sin(cyc * TAU) * mov, -w.x * 0.30), 95.0, 13.0, dt)
	var tw := sin(cyc * TAU + 0.4) * mov
	var jolt := spasm * spasm * sin(t * 63.0)
	# Le ventre se cambre avec le souffle ; la cage craque pendant les spasmes.
	rot[1] = Vector3(0.05 * br - 0.12 * gal + 0.10 * c, -0.09 * tw, 0.07 * tw)
	rot[2] = Vector3(-0.04 * br - 0.08 * gal, -0.10 * tw + 0.10 * jolt * spasm_axis.y, 0.06 * tw + 0.08 * jolt * spasm_axis.z)
	rot[3] = Vector3(-0.05 * br + 0.14 * gal + 0.12 * h.x - 0.10 * h.y, -0.08 * tw, 0.05 * tw)
	# Tête : elle fixe droit devant, puis pivote d'un quart de tour, sec, et reste là.
	var snap := env("snap", 0.03, 0.12) * gest_s
	var tl := env("tilt", 0.06, 0.1) * gest_s
	var sn := env("sniff", 0.2, 0.3)
	_look = Vector3(0.10 * sin(t * 0.41), 0.30 * sin(t * 0.29 + 2.0 * sin(t * 0.19)), 0.08 * sin(t * 0.33)) * (1.0 - 0.6 * run_k)
	var n := _look + Vector3(0.30 * sn + 0.15 * sn * sin(t * 7.0), 0.9 * snap, 1.05 * tl + 0.4 * snap)
	n += Vector3(0.20 * run_k + 0.50 * c - 0.45 * h.x + 0.75 * h.y, clampf(yaw_rate * 0.10, -0.5, 0.5), 0.0) + spasm_axis * jolt * 0.5
	nape.step(n, 110.0, 12.0, dt)
	var q := nape.x
	rot[4] = Vector3(q.x * 0.35, q.y * 0.25, q.z * 0.15)
	rot[5] = Vector3(q.x * 0.35, q.y * 0.30, q.z * 0.25)
	rot[6] = Vector3(q.x * 0.30 + 0.05 * h.z, q.y * 0.45 + 0.10 * h.z, q.z * 0.60)

func _reach(l: Leg, _k: float) -> void:
	if not l.front:
		return
	var h := hit_curve()
	l.free = clampf(h.x + h.y, 0.0, 1.0)
	if l.free > 0.0:
		var arc := smoothstep(0.13, 0.24, strike_t)
		l.goal = Vector3(l.side * lerpf(1.0, 0.12, arc), lerpf(1.55, 0.55, arc), lerpf(-0.85, -1.75, arc))
		l.pitch = lerpf(1.0, -0.5, arc) * l.free

func _extra(dt: float) -> void:
	var h := hit_curve()
	# Le sourire ne se ferme jamais ; les dents claquent par rafales.
	var chat := maxf(0.0, sin(t * 0.61) * sin(t * 0.23 + 2.0) - 0.35) * absf(sin(t * 23.0)) * 0.5
	var want := clampf(0.10 + chat + spasm * 0.25 + 0.4 * fear + h.y * 1.1 + cry_curve() * 1.15 - h.x * 0.2, 0.0, 1.2)
	jaw = lerpf(jaw, want, 1.0 - exp(-(30.0 if want > jaw else 12.0) * dt))
	hang_on(ix["machoire"], spine[6], Vector3(jaw * 0.70 + 0.05 * sin(t * 43.0) * cry_curve(), 0, 0.08 * spasm))
