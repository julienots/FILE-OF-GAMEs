extends RefCounted
## Allures de quadrupède par cinématique inverse, communes aux monstres et aux animaux.
## Pieds : chaque pied posé garde son point du monde jusqu'au lever (rien ne glisse) ; en vol il vise le point
## d'atterrissage prévu. Pattes avant : omoplate, bras, avant-bras + canon verrouillés à l'appui, carpe plié en vol.
## Pattes arrière : fémur et métatarse restent parallèles (appareil réciproque du grasset et du jarret).
## Le squelette n'a aucune rotation au repos : une rotation de pose est directement une rotation du corps.

class Leg:
	var up: int; var lo: int; var ca: int; var ft: int; var sc: int = -1
	var front := false
	var parent_off: Vector3          # attache dans le repère de l'os parent (thorax ou bassin)
	var sc_off: Vector3              # omoplate -> bras
	var v0: Vector3; var v1: Vector3; var v2: Vector3   # segments au repos
	var w0: Vector3                  # arrière : fémur + métatarse
	var ft_off: Vector3              # appui -> boulet au repos
	var home: Vector3                # appui neutre, repère du corps
	var side := 1.0
	var n0 := Vector3.RIGHT           # normale du plan de la patte au repos
	var a := 1.0; var b := 1.0
	var e0: Basis; var e1: Basis     # repères de repos transposés
	var plant: Vector3; var lift: Vector3; var aim: Vector3
	var s := -1.0                    # -1 posé, sinon avance du vol 0..1
	var st := 0.0                    # avance de l'appui 0..1
	var foot: Vector3                # appui courant (monde)
	var pitch := 0.0
	var over := 0.0                  # 0 = allure ; 1 = pied tenu par 'hold' (coup de patte)
	var hold: Vector3
	var reach := 0.0
	var rel := 0.0                   # phase du lever (avancée si la patte est à bout)
	var hip: Vector3                 # hanche ou épaule, dernière image, repère du corps

var sk: Skeleton3D
var legs: Array[Leg] = []
var ids := {}
var rest := {}
var cyc := 0.0
var gait := 0.0                      # 0 pas, 1 trot, 2 galop (continu)
var speed := 0.0
var vel := Vector3.ZERO
var ready := false
var _prev := Vector3.ZERO
var _roll := Vector3.ZERO            # avance simulée quand le corps est animé sur place
var _air := 0.0
var _turn := 0
# réglages : [pas, trot, galop]
var top := [1.5, 3.2, 8.0]           # vitesse de référence (m/s)
var stride := [1.35, 2.1, 4.2]
var duty := [0.64, 0.46, 0.30]
var lift := [0.10, 0.14, 0.22]
var bob := [0.012, 0.03, 0.06]
var offs := [[0.25, 0.75, 0.0, 0.5], [0.5, 1.0, 0.0, 0.5], [0.52, 0.64, 0.0, 0.12]]   # AvG AvD ArG ArD
var up_trot := 2.1
var up_gallop := 4.6
var toe := -0.05
var scale_len := 1.0
var spine_flex := 0.22
var crouch := 0.0                    # abaissement général (m)
var flex := 1.15                     # pli du carpe en vol
var idle_step := 0.13
# décalages demandés par le comportement
var shift := Vector3.ZERO            # déplacement du tronc (repère du corps)
var tilt := Vector3.ZERO             # tangage, lacet, roulis ajoutés au bassin
var chest_rot := Vector3.ZERO
var gait_lock := -1.0                # impose une allure
var stiff := 0.0                     # 0 souple, 1 cassé (monstres)
# sorties
var q_chest := Quaternion.IDENTITY
var q_hips := Quaternion.IDENTITY
var p_chest := Vector3.ZERO
var p_hips := Vector3.ZERO
var bounce := 0.0
var _hips: int; var _spine: int; var _chest: int
var _o_hips: Vector3; var _o_spine: Vector3; var _o_chest: Vector3

func setup(s: Skeleton3D) -> void:
	sk = s
	for i in s.get_bone_count():
		var n := s.get_bone_name(i)
		ids[n] = i
		rest[n] = s.get_bone_global_rest(i).origin
	_hips = ids["hips"]; _spine = ids["spine"]; _chest = ids["chest"]
	_o_hips = rest["hips"]; _o_spine = rest["spine"] - rest["hips"]; _o_chest = rest["chest"] - rest["spine"]
	for k in [["scap", "hum", "rad", "can", "fpaw", "l"], ["scap", "hum", "rad", "can", "fpaw", "r"], ["", "fem", "tib", "met", "hpaw", "l"], ["", "fem", "tib", "met", "hpaw", "r"]]:
		var l := Leg.new()
		var e: String = "_" + k[5]
		l.front = k[0] != ""
		l.up = ids[k[1] + e]; l.lo = ids[k[2] + e]; l.ca = ids[k[3] + e]; l.ft = ids[k[4] + e]
		var h: Vector3 = rest[k[1] + e]; var p1: Vector3 = rest[k[2] + e]; var p2: Vector3 = rest[k[3] + e]; var p3: Vector3 = rest[k[4] + e]
		if l.front:
			l.sc = ids["scap" + e]
			l.parent_off = rest["scap" + e] - rest["chest"]
			l.sc_off = h - rest["scap" + e]
		else:
			l.parent_off = h - rest["hips"]
		l.v0 = p1 - h; l.v1 = p2 - p1; l.v2 = p3 - p2
		l.home = Vector3(p3.x, 0.0, p3.z + toe)
		l.ft_off = p3 - l.home
		var w := l.v0 if l.front else l.v0 + l.v2
		l.n0 = (p3 - h).cross(w).normalized()
		if l.n0.x < 0.0:
			l.n0 = -l.n0
			l.side = -1.0
		l.a = w.length()
		l.e0 = _frame(l.n0, w / l.a).transposed()
		if l.front:
			l.b = (l.v1 + l.v2).length()
		else:
			l.w0 = w
			l.b = l.v1.length()
			l.e1 = _frame(l.n0, l.v1 / l.b).transposed()
		legs.append(l)

static func _frame(n: Vector3, u: Vector3) -> Basis:
	var m := (n - u * n.dot(u)).normalized()
	return Basis(m, u, m.cross(u))

func _mix(t: Array) -> float:
	return lerpf(t[0], t[1], gait) if gait < 1.0 else lerpf(t[1], t[2], gait - 1.0)

func reset(xf: Transform3D) -> void:
	_prev = xf.origin
	_roll = Vector3.ZERO
	vel = Vector3.ZERO
	for l in legs:
		l.plant = xf * l.home
		l.foot = l.plant
		l.s = -1.0
	ready = true

func update(dt: float, xform: Transform3D, wish: float) -> void:
	if not ready or xform.origin.distance_squared_to(_prev) > 9.0:
		reset(xform)
	var step := xform.origin - _prev
	_prev = xform.origin
	var vy := step.y / maxf(dt, 0.001)
	step.y = 0.0
	var real := step.length() / maxf(dt, 0.001)
	var fwd := -xform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	if wish > 0.3 and real < wish * 0.12:         # animé sur place : le sol défile
		_roll += fwd * wish * dt
		step = fwd * wish * dt
		real = wish
	var xf := Transform3D(xform.basis, xform.origin + _roll)
	var inv := xf.affine_inverse()
	vel = vel.lerp(step / maxf(dt, 0.001), 1.0 - exp(-14.0 * dt))
	speed = vel.length()
	_air = move_toward(_air, 1.0 if absf(vy) > 1.6 else 0.0, dt * 7.0)
	# allure, avec hystérésis
	var want := gait_lock
	if want < 0.0:
		want = 0.0
		if speed > (up_trot if gait < 0.5 else up_trot * 0.82): want = 1.0
		if speed > (up_gallop if gait < 1.5 else up_gallop * 0.85): want = 2.0
	gait = move_toward(gait, want, dt * 3.2)
	var ref := _mix(top)
	var sl: float = _mix(stride) * clampf(pow(speed / ref, 0.55), 0.45, 1.35)
	var dy := _mix(duty)
	var moving := speed > 0.22
	var freq := speed / sl
	if moving:
		cyc = fposmod(cyc + freq * dt, 1.0)
	var tst := dy / maxf(freq, 0.05)
	var hgt := _mix(lift)
	var ground := xf.origin.y
	# --- tronc
	var w := clampf(speed / maxf(top[0], 0.1), 0.0, 1.0)
	var c1 := TAU * cyc
	var gal := clampf(gait - 1.0, 0.0, 1.0)
	var flexion := sin(c1 + 0.6) * spine_flex * gal * w
	bounce = _mix(bob) * w * (lerpf(cos(c1 * 2.0 + 0.8), sin(c1 - 1.9), gal))
	var sway := sin(c1) * 0.018 * w * scale_len * (1.0 - gal)
	var o := shift
	o.y += bounce - crouch
	o.x += sway
	q_hips = Quaternion.from_euler(Vector3(tilt.x + flexion * 0.75 - 0.05 * gal * sin(c1 - 0.5), tilt.y + 0.05 * sin(c1 + 0.7) * w * (1.0 - gal), tilt.z + 0.045 * sin(c1 - 0.4) * w * (1.0 - gal)))
	var ls := Quaternion.from_euler(Vector3(-flexion * 0.9, -0.03 * sin(c1 + 0.7) * w, -0.04 * sin(c1 - 0.4) * w))
	var lc := Quaternion.from_euler(Vector3(-flexion * 0.55 + chest_rot.x, chest_rot.y - 0.04 * sin(c1 + 0.7) * w * (1.0 - gal), chest_rot.z - 0.03 * sin(c1 + 1.2) * w))
	var ph := _o_hips + o
	p_hips = ph
	sk.set_bone_pose_position(_hips, ph)
	sk.set_bone_pose_rotation(_hips, q_hips)
	sk.set_bone_pose_rotation(_spine, ls)
	sk.set_bone_pose_rotation(_chest, lc)
	var qs := q_hips * ls
	q_chest = qs * lc
	p_chest = ph + q_hips * _o_spine + qs * _o_chest
	# --- pieds
	var o0: Array = offs[0] if gait < 1.0 else offs[1]
	var o1: Array = offs[1] if gait < 1.0 else offs[2]
	var gf := gait if gait < 1.0 else gait - 1.0
	var flat := Vector3(o.x, 0.0, o.z)
	var flying := 0
	for l in legs:
		if l.s >= 0.0: flying += 1
	for i in 4:
		var l := legs[i]
		var ph_i := fposmod(cyc + lerpf(o0[i], o1[i], gf), 1.0)
		if moving:
			if l.s < 0.0 and ph_i >= dy:
				_lift_off(l, dy)
			if l.s >= 0.0 and (ph_i >= dy or ph_i >= l.rel):
				l.s = clampf((ph_i - l.rel) / maxf(1.0 - l.rel, 0.05), l.s, 1.0)
				var at := l.home + flat * 0.6 + inv.basis * vel * (tst * 0.5)
				var room := l.a + l.b
				var hh := l.hip.y - l.ft_off.y
				room = sqrt(maxf(room * room * 0.96 - hh * hh, 0.0)) if hh > 0.0 else 9.0
				at.z = maxf(at.z, l.hip.z - l.ft_off.z - room)
				l.aim = xf * at + vel * ((1.0 - ph_i) / freq)
				l.aim.y = ground
			elif l.s >= 0.0:
				l.s = -1.0
				l.plant = Vector3(l.foot.x, ground, l.foot.z)
			l.st = ph_i / dy
		else:
			l.st = 0.0
			var tgt := xf * (l.home + flat * 0.8)
			tgt.y = ground
			if l.s < 0.0:
				if flying < 2 and l.plant.distance_to(tgt) > idle_step * (1.0 if i == _turn else 1.5):
					l.lift = l.foot
					l.s = 0.0
					flying += 1
					_turn = [3, 2, 0, 1][i]
			else:
				l.s += dt / 0.34
				l.aim = tgt
				if l.s >= 1.0:
					l.s = -1.0
					l.plant = Vector3(l.foot.x, ground, l.foot.z)
		var pit := 0.0
		var bend := 0.0
		if l.s >= 0.0:
			var u := l.s
			var e := u * u * (3.0 - 2.0 * u)
			var to := l.lift.lerp(l.aim, e) - l.foot
			to.y = 0.0
			l.foot += to.limit_length((speed * 3.4 + 2.6 * scale_len + 0.6) * dt)      # aucun à-coup, même à l'arrêt net
			var arc := sin(PI * pow(u, 0.8))
			l.foot.y = ground + arc * hgt * (0.45 if not moving else 1.0)
			pit = -(0.95 * sin(PI * minf(u * 1.35, 1.0)) + 0.45 * (1.0 - u) * (1.0 - u)) * (0.35 if not moving else 1.0) + 0.22 * smoothstep(0.7, 0.95, u) * (1.0 - smoothstep(0.95, 1.0, u))
			bend = sin(PI * minf(u * 1.15, 1.0)) * flex * (0.35 if not moving else lerpf(0.75, 1.2, gait * 0.5))
		else:
			l.foot = l.plant
			pit = -0.45 * smoothstep(0.72, 1.0, l.st) if moving else 0.0
		var tip := inv * l.foot
		if _air > 0.0:
			tip = tip.lerp(l.home + Vector3(0.0, 0.16 * scale_len, 0.16 if l.front else -0.10), _air)
			bend = lerpf(bend, 0.8, _air); pit = lerpf(pit, -0.7, _air)
		if l.over > 0.0:
			tip = tip.lerp(l.hold, l.over)
			bend = lerpf(bend, 0.25, l.over); pit = lerpf(pit, 0.35, l.over)
		l.pitch = pit
		_solve(l, tip, bend)
		if moving and l.s < 0.0 and l.reach > 1.0 and (l.st > 0.3 or tip.z > l.hip.z):      # patte à bout : elle se lève au lieu de traîner
			_lift_off(l, ph_i)

func _lift_off(l: Leg, at: float) -> void:
	l.lift = l.foot
	l.s = 0.0
	l.rel = at

func _solve(l: Leg, tip: Vector3, bend: float) -> void:
	var qf := Quaternion(Vector3.RIGHT, l.pitch)
	var A := tip + qf * l.ft_off
	var pq := q_chest if l.front else q_hips
	var H: Vector3
	var qp := pq
	if l.front:
		var root := p_chest + pq * l.parent_off
		var ang := clampf((A.z - root.z - (l.home.z + l.ft_off.z - (_o_hips.z + _o_spine.z + _o_chest.z + l.parent_off.z))) * -0.42 / scale_len, -0.42, 0.42)
		var qs := Quaternion(Vector3.RIGHT, ang)
		qp = pq * qs
		sk.set_bone_pose_rotation(l.sc, qs)
		H = root + qp * l.sc_off
	else:
		H = p_hips + pq * l.parent_off
	var d := A - H
	var D := d.length()
	var dir := d / maxf(D, 0.001)
	var a := l.a
	var b := l.b
	var c0 := l.v2
	if l.front:
		c0 = c0.rotated(Vector3.RIGHT, -bend)
		b = (l.v1 + c0).length()
	l.hip = H
	l.reach = D / ((a + b) * 0.9995)
	D = clampf(D, absf(a - b) + 0.01, (a + b) * 0.9995)
	var n := pq * l.n0
	n = (n - dir * n.dot(dir)).normalized()
	var c := clampf((a * a + D * D - b * b) / (2.0 * a * D), -1.0, 1.0)
	var s := sqrt(1.0 - c * c) * l.side
	var u := dir * c + n.cross(dir) * s
	var v := (dir * D - u * a) / b
	var ru := (Basis(n, u, n.cross(u)) * l.e0).get_rotation_quaternion()
	var rl: Quaternion
	if l.front:
		var w := (l.v1 + c0) / b
		rl = (Basis(n, v, n.cross(v)) * _frame(l.n0, w).transposed()).get_rotation_quaternion()
		var qc := Quaternion(Vector3.RIGHT, -bend)
		sk.set_bone_pose_rotation(l.ca, qc)
		sk.set_bone_pose_rotation(l.ft, (rl * qc).inverse() * qf)
	else:
		rl = (Basis(n, v, n.cross(v)) * l.e1).get_rotation_quaternion()
		sk.set_bone_pose_rotation(l.ca, rl.inverse() * ru)
		sk.set_bone_pose_rotation(l.ft, ru.inverse() * qf)
	sk.set_bone_pose_rotation(l.up, qp.inverse() * ru)
	sk.set_bone_pose_rotation(l.lo, ru.inverse() * rl)

func setup_toe() -> void:
	## À rappeler si 'toe' change après setup().
	for l in legs:
		var p3 := l.home + l.ft_off
		l.home = Vector3(p3.x, 0.0, p3.z + toe)
		l.ft_off = p3 - l.home
