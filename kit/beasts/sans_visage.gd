extends "res://kit/beasts/limb.gd"
## Le Sans-Visage : interminable, voûté, la tête lisse qui se fend en quatre lèvres dentées.

var lips := PackedInt32Array()
var lip_axis: Array[Vector3] = []
var _open := 0.0
var _shut := 0.0
var _scan := Vector3.ZERO

func _ready() -> void:
	if skel:
		return
	mount("sans_visage")
	backbone(["bassin", "ventre", "torse", "epaules", "cou", "cou2", "tete"])
	for s in ["D", "G"]:
		var f := []
		var g := []
		for i in 5:
			f.append("doigt%d%s" % [i + 1, s])
			g.append("griffe%d%s" % [i + 1, s])
		var k := 0.0 if s == "D" else 0.5
		leg(["bras" + s, "avantbras" + s, "main" + s], "epaules", k + 0.25, k * 0.36, 0.34, f, g)
	for s in ["D", "G"]:
		var k := 0.0 if s == "D" else 0.5
		leg(["cuisse" + s, "tibia" + s, "pied" + s], "bassin", k + 0.5, 0.52 + k * 0.30, 0.26, ["orteils" + s])
	for i in 4:
		lips.append(ix["levre%d" % i])
		var a := PI * 0.25 + i * PI * 0.5
		lip_axis.append(Vector3(cos(a), sin(a), 0).cross(Vector3.BACK).normalized())
	stride_max = 0.78
	run_at = 4.6

func _shape(dt: float) -> void:
	var h := hit_curve()
	var c := cry_curve()
	var w := load_shift()
	var step := sin(cyc * TAU * 2.0 + 0.6)
	var br := sin(breath)
	var sag := env("sag", 0.3, 0.5)
	# Le poids tombe sur l'appui, le corps se tasse à chaque pose ; en course il s'allonge et se ramasse.
	var goal := Vector3(w.x * 0.38, -0.045 * mov * absf(step) - 0.10 * run_k + 0.016 * br - 0.13 * sag, w.z * 0.18)
	goal += Vector3(0, -0.16 * h.x + 0.13 * h.y, 0.24 * h.x - 0.46 * h.y)
	goal.y -= 0.14 * fear + 0.08 * in_air
	goal.y += 0.10 * c
	body.step(goal, 95.0, 15.0, dt)
	var gal := sin(cyc * TAU + 0.9) * run_k * mov
	tilt.step(Vector3(0.10 * gal - 0.10 * h.x + 0.05 * h.y, 0.10 * sin(cyc * TAU) * mov * (1.0 - run_k), -w.x * 0.28), 80.0, 14.0, dt)
	var tw := sin(cyc * TAU + 0.4) * mov
	var jolt := spasm * spasm * sin(t * 58.0)
	# Échine : ondulation qui remonte du bassin, dos rond au galop.
	rot[1] = Vector3(-0.16 * gal + 0.02 * br - 0.10 * h.x, -0.10 * tw, 0.06 * tw)
	rot[2] = Vector3(-0.14 * gal + 0.03 * br + 0.10 * h.y, -0.10 * tw, 0.05 * tw + 0.05 * jolt * spasm_axis.z)
	rot[3] = Vector3(0.18 * gal - 0.02 * br - 0.12 * h.x + 0.05 * c, -0.08 * tw + 0.08 * jolt * spasm_axis.y, 0.05 * tw)
	# Tête : en retard sur les virages, balaie lentement, puis casse d'un coup.
	var snap := env("snap", 0.05, 0.45) * gest_s
	var tl := env("tilt", 0.35, 0.3) * gest_s
	var sn := env("sniff", 0.2, 0.3)
	_scan = Vector3(0.10 * sin(t * 0.43) + 0.06 * sin(t * 1.13), 0.34 * sin(t * 0.31 + 2.0 * sin(t * 0.17)), 0.10 * sin(t * 0.27)) * (1.0 - 0.6 * run_k)
	var n := _scan + Vector3(0.24 * sn * sin(t * 6.0) * 0.3 - 0.35 * sn, 0.55 * snap, 0.95 * snap + 0.75 * tl)
	n += Vector3(0.30 * run_k + 0.20 * c - 0.30 * h.x + 0.28 * h.y, -clampf(yaw_rate * 0.10, -0.5, 0.5), 0)
	n += spasm_axis * jolt * 0.35
	nape.step(n, 60.0, 9.0, dt)
	var q := nape.x
	rot[4] = Vector3(q.x * 0.30 - 0.05 * step * mov, q.y * 0.35, q.z * 0.15)
	rot[5] = Vector3(q.x * 0.30, q.y * 0.30, q.z * 0.25)
	rot[6] = Vector3(q.x * 0.40 + 0.04 * h.z, q.y * 0.35 + 0.08 * h.z, q.z * 0.60)

func _reach(l: Leg, k: float) -> void:
	# Les deux longs bras fauchent et se referment devant la gueule.
	if not l.front:
		return
	var h := hit_curve()
	l.free = clampf(h.x * 0.9 + h.y, 0.0, 1.0)
	if l.free > 0.0:
		var arc := smoothstep(0.13, 0.24, strike_t)
		l.goal = Vector3(l.side * lerpf(1.05, 0.10, arc), lerpf(1.95, 0.85, arc), lerpf(-0.75, -1.95, arc))
		l.pitch = lerpf(0.9, -0.7, arc) * l.free

func _extra(dt: float) -> void:
	var h := hit_curve()
	# Fermée, la tête est un œuf lisse ; elle s'entrouvre par à-coups, comme on respire.
	var peek := maxf(0.0, sin(t * 0.7) * sin(t * 0.37 + 1.0)) * 0.30 + env("sniff", 0.2, 0.4) * 0.35 + spasm * 0.22
	var want := clampf(peek * (1.0 - run_k) + 0.35 * run_k + 0.12 * sin(breath) + 0.4 * fear + maxf(h.y * 1.5, cry_curve() * 1.45) - h.x, 0.0, 1.5)
	_open = lerpf(_open, want, 1.0 - exp(-(26.0 if want > _open else 9.0) * dt))
	jaw = _open
	for i in 4:
		var lag := 0.10 * sin(t * 3.1 + i * 1.9) * _open + 0.05 * sin(t * 41.0 + i) * cry_curve()
		var a := lerpf(-0.60, 0.95, _open / 1.5) + lag
		hang_on(lips[i], spine[6], lip_axis[i] * a)
