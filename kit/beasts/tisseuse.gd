extends "res://kit/beasts/limb.gd"
## La Tisseuse : quatre pattes d'araignée très rapides, un buste de noyée qui se balance dessus sans les suivre,
## des bras qui tâtonnent le vide, un abdomen lourd qui traîne son inertie.

var belly := Spring.new()
var bust := Spring.new()

func _ready() -> void:
	if skel:
		return
	mount("tisseuse")
	backbone(["bassin", "ventre", "torse", "epaules", "cou", "cou2", "tete"])
	# Diagonales presque ensemble au pas ; onde arrière → avant en course.
	var plan := {"AD": [0.0, 0.0], "BG": [0.09, 0.18], "AG": [0.5, 0.5], "BD": [0.59, 0.68]}
	for n in plan:
		leg(["hanche" + n, "tige" + n, "crochet" + n], "bassin", plan[n][0], plan[n][1], 0.38)
	for s in ["D", "G"]:
		human_arm(s, "epaules", 0.0, 0.0, 0.0).arm = true
	duty_walk = 0.60
	duty_run = 0.48
	stride_max = 0.80
	run_at = 4.4
	slack = 0.12

func _shape(dt: float) -> void:
	var h := hit_curve()
	var c := cry_curve()
	var w := load_shift()
	var step := sin(cyc * TAU * 2.0 + 0.6)
	var br := sin(breath)
	var sag := env("sag", 0.3, 0.5)
	# Le châssis reste bas et presque stable : tout le désordre passe dans le buste.
	var goal := Vector3(w.x * 0.30, -0.030 * mov * step - 0.10 * run_k + 0.014 * br - 0.22 * sag, w.z * 0.15)
	goal += Vector3(0, -0.22 * h.x + 0.16 * h.y, 0.26 * h.x - 0.48 * h.y)
	goal.y += -0.18 * fear - 0.10 * in_air + 0.10 * c
	body.step(goal, 130.0, 16.0, dt)
	tilt.step(Vector3(0.05 * step * mov + 0.14 * h.x - 0.10 * h.y + 0.10 * c, 0.06 * sin(cyc * TAU) * mov, -w.x * 0.16), 100.0, 14.0, dt)
	var jolt := spasm * spasm * sin(t * 59.0)
	# Buste : pendule inversé, il part en arrière quand la bête s'élance, plonge quand elle s'arrête.
	var acc := (-lvel * 0.035).limit_length(0.30)
	var sway := Vector3(-acc.z * 0.6 - 0.16 * run_k - 0.12 * mov, 0.30 * sin(t * 0.37 + sin(t * 0.21)) * (1.0 - run_k) - yaw_rate * 0.05, -acc.x + 0.10 * sin(t * 0.51) + 0.07 * sin(cyc * TAU) * mov)
	sway += Vector3(0.34 * h.x - 0.62 * h.y + 0.30 * c + 0.18 * sag, 0.0, 0.25 * env("tilt", 0.35, 0.3) * gest_s)
	bust.step(sway, 48.0, 6.5, dt)
	var q := bust.x
	rot[1] = Vector3(q.x * 0.40 + 0.02 * br, q.y * 0.3, q.z * 0.40)
	rot[2] = Vector3(q.x * 0.35 + 0.03 * br, q.y * 0.4 + 0.08 * jolt * spasm_axis.y, q.z * 0.35 + 0.08 * jolt * spasm_axis.z)
	rot[3] = Vector3(q.x * 0.25 - 0.03 * br, q.y * 0.3, q.z * 0.25)
	# Tête : contre-balance le buste, penche jusqu'à l'épaule, puis casse.
	var snap := env("snap", 0.04, 0.4) * gest_s
	var tl := env("tilt", 0.3, 0.25) * gest_s
	var sn := env("sniff", 0.2, 0.3)
	var n := Vector3(-q.x * 0.55 + 0.10 * sin(t * 0.47) + 0.30 * sn * sin(t * 5.0), 0.28 * sin(t * 0.29 + 2.0 * sin(t * 0.16)) + 0.5 * snap, 0.75 * snap + 0.85 * tl - q.z * 0.5)
	n += Vector3(0.40 * c + 0.12 * run_k - 0.2 * h.x + 0.35 * h.y, 0, 0) + spasm_axis * jolt * 0.5
	nape.step(n, 62.0, 8.0, dt)
	var a := nape.x
	rot[4] = Vector3(a.x * 0.30, a.y * 0.3, a.z * 0.25)
	rot[5] = Vector3(a.x * 0.30, a.y * 0.3, a.z * 0.30)
	rot[6] = Vector3(a.x * 0.40 + 0.05 * h.z, a.y * 0.4 + 0.10 * h.z, a.z * 0.45)

func _reach(l: Leg, _k: float) -> void:
	var h := hit_curve()
	if l.arm:
		# Bras ballants qui cherchent, tissent l'air du bout des doigts ; ils se jettent en avant pour saisir.
		var s := l.side
		var u := t * 0.9 + (1.7 if s > 0.0 else 0.0)
		var weave := Vector3(0.10 * sin(u * 1.3), 0.09 * sin(u * 1.7 + 0.6), 0.12 * sin(u))
		var fast := env("paw", 0.2, 0.3) + 0.6 * fear
		weave += Vector3(0.05 * sin(t * 13.0 + s), 0.07 * sin(t * 11.0 + s * 2.0), 0.05 * cos(t * 12.0)) * fast
		var arc := smoothstep(0.13, 0.22, strike_t) if strike_t >= 0.0 else 0.0
		var base := pose[l.hub].basis * (l.c0 - rest[l.hub]) + pose[l.hub].origin
		var g := base + weave + Vector3(0, 0.05 * sin(cyc * TAU * 2.0 + s) * mov, 0.16 * run_k)
		g = g.lerp(Vector3(s * lerpf(0.95, 0.10, arc), lerpf(2.55, 1.35, arc), lerpf(-0.55, -2.05, arc)), clampf(h.x + h.y, 0.0, 1.0))
		g = g.lerp(Vector3(s * 0.95, 2.1, -0.75), cry_curve() * 0.7)
		l.goal = l.goal.lerp(g + (l.foot0 - l.c0), 0.35) if l.goal != Vector3.ZERO else g + (l.foot0 - l.c0)
		l.pitch = 0.5 * (h.x - h.y) + 0.15 * sin(u * 1.1)
		l.lyaw = 0.15 * sin(u * 0.8)
	elif l.front:
		# Les pattes avant se dressent, puis poignardent.
		l.free = clampf(h.x + h.y, 0.0, 1.0)
		if l.free > 0.0:
			var arc := smoothstep(0.12, 0.22, strike_t)
			l.goal = Vector3(l.side * lerpf(1.05, 0.45, arc), lerpf(1.95, 0.25, arc), lerpf(-1.35, -2.15, arc))

func _extra(dt: float) -> void:
	var h := hit_curve()
	var c := cry_curve()
	# Abdomen : masse suspendue, pulsation veineuse irrégulière.
	belly.step(Vector3(-body.v.y * 0.10 - tilt.x.x * 0.6 + 0.10 * run_k + 0.20 * h.x - 0.30 * h.y - 0.16 * c + 0.12 * fear, -yaw_rate * 0.10 + 0.05 * sin(cyc * TAU) * mov, -body.v.x * 0.10 + 0.05 * sin(t * 0.6)), 46.0, 5.0, dt)
	var b: int = ix["abdomen"]
	hang_on(b, spine[0], belly.x)
	var beat := pow(maxf(0.0, sin(breath * 1.1)), 3.0) * 0.022 + 0.02 * spasm * sin(t * 45.0)
	pose[b].basis = pose[b].basis.scaled_local(Vector3(1.0 + beat, 1.0 + beat, 1.0 - beat * 0.4))
	hang_on(ix["filiere"], b, Vector3(0.20 * sin(t * 1.9) * (0.4 + fear) + belly.x.x * 0.4, 0.15 * sin(t * 1.3), 0))
	# Mâchoire décrochée qui pend et tremble.
	var want := clampf(0.22 + 0.10 * sin(t * 0.8) + spasm * 0.35 + 0.4 * fear + h.y * 1.1 + c * 1.1, 0.0, 1.2)
	jaw = lerpf(jaw, want, 1.0 - exp(-(24.0 if want > jaw else 7.0) * dt))
	hang_on(ix["machoire"], spine[6], Vector3(0.16 - jaw * 0.50 + 0.06 * sin(t * 41.0) * c, 0.10 * sin(t * 0.7), 0.08 * spasm))
