extends Node3D
## Socle des êtres « humanoïdes » (Tisseuse, Pendu, Gorge, Mariée, Sans-Visage, Grand Noyé).
## Le GLB donne un corps et des os au repos en translation pure ; ici on écrit chaque image les poses globales :
## appuis plantés au sol dans le monde (aucun glissement), cinématique inverse à deux os, échine en chaîne,
## tête à retard, spasmes et gestes irréguliers, attaque avec anticipation, gueule.
## Interface (collaboration/EQUIPE_REALISME.md) : animate(), strike(), cry(), set_fx().

const SKIN := preload("res://kit/skin.gdshader")
const CLOTH := preload("res://kit/beasts/loques.gdshader")

## Une patte : trois os (haut, bas, pied) et ses doigts.
class Leg:
	var a := -1
	var b := -1
	var c := -1
	var a0: Vector3              # repos : hanche, genou, cheville
	var b0: Vector3
	var c0: Vector3
	var foot0: Vector3           # repos : point d'appui au sol
	var l1 := 0.0
	var l2 := 0.0
	var pole: Vector3            # côté du genou
	var hub := 0                 # os qui porte la hanche
	var walk := 0.0              # décalage dans le cycle, au pas puis en course
	var run := 0.0
	var lift := 0.25             # hauteur du pas
	var side := 1.0
	var front := true
	var toes: PackedInt32Array   # os des doigts : premières phalanges puis secondes
	var toes0: Array[Vector3]
	var tips: PackedInt32Array
	var tips0: Array[Vector3]
	# état
	var plant: Vector3           # monde
	var from: Vector3
	var pyaw := 0.0
	var fyaw := 0.0
	var swing := false
	var s := 1.0                 # avancement du balancé (1 = posé)
	var local: Vector3           # point d'appui, repère de l'être
	var lyaw := 0.0
	var pitch := 0.0
	var free := 0.0              # 1 = membre arraché au sol (attaque) : suit goal
	var goal: Vector3
	var up := 0.0
	var grip := 0.0

## Ressort amorti (échine, tête, poids).
class Spring:
	var x := Vector3.ZERO
	var v := Vector3.ZERO
	func step(goal: Vector3, k: float, damp: float, dt: float) -> Vector3:
		var n := 1 + int(dt * 45.0)
		var h := dt / n
		for i in n:
			v += ((goal - x) * k - v * damp) * h
			x += v * h
		return x

var nom := ""
var skel: Skeleton3D
var parts: Array[MeshInstance3D] = []
var mats: Array[ShaderMaterial] = []
var ix := {}
var rest: Array[Vector3] = []
var par := PackedInt32Array()
var pose: Array[Transform3D] = []
var legs: Array[Leg] = []
## Chaîne centrale : bassin d'abord ; rot[i] = rotation locale demandée (degrés de liberté en radians).
var spine := PackedInt32Array()
var rot: Array[Vector3] = []

# Réglages d'allure, propres à chaque être.
var duty_walk := 0.68
var duty_run := 0.40
var stride_max := 0.62           # demi-foulée maximale au sol (m)
var run_at := 4.2
var slack := 0.16                # écart toléré à l'arrêt avant de replacer un appui
var weight := 1.0                # inertie du corps

# État commun
var t := 0.0
var spd := 0.0
var vel := Vector3.ZERO          # monde
var lvel := Vector3.ZERO         # repère de l'être
var yaw_rate := 0.0
var cyc := 0.0
var run_k := 0.0                 # 0 au pas, 1 en course
var mov := 0.0                   # 0 immobile, 1 en marche
var fear := 0.0
var in_air := 0.0
var strike_t := -1.0
var cry_t := -1.0
var jaw := 0.0
var spasm := 0.0
var spasm_axis := Vector3.ZERO
var gest := ""
var gest_t := 0.0
var gest_d := 1.0
var gest_s := 1.0
var breath := 0.0
var body := Spring.new()
var tilt := Spring.new()
var nape := Spring.new()
var _prev := Vector3.ZERO
var _prev_yaw := 0.0
var _vy := 0.0
var _fall := 0.0
var _seen := false
var _next_spasm := 1.5
var _next_gest := 2.0
var _fx := Vector4(-1, -1, -1, -1)
var _rng := RandomNumberGenerator.new()
var _inv := Transform3D.IDENTITY
var _yaw := 0.0
var _drag := Vector3.ZERO

const STRIKE := 0.72
const CRY := 1.5

# --- Montage ----------------------------------------------------------------------------------------

func mount(name_: String, cloth_tint := Color.WHITE) -> void:
	nom = name_
	_rng.randomize()
	t = _rng.randf() * 100.0
	var root: Node = load("res://kit/beasts/%s.glb" % nom).instantiate()
	add_child(root)
	skel = root.find_children("*", "Skeleton3D", true, false)[0]
	for m in root.find_children("*", "MeshInstance3D", true, false):
		parts.append(m)
		m.extra_cull_margin = 1.0
		var mat := ShaderMaterial.new()
		var cloth: bool = m.name.begins_with("Loques")
		mat.shader = CLOTH if cloth else SKIN
		var base := "res://kit/beasts/" + ("loques" if cloth else nom)
		for k in [["albedo_tex", "_diff"], ["normal_tex", "_nor"], ["orm_tex", "_orm"]]:
			mat.set_shader_parameter(k[0], load(base + k[1] + ".png"))
		if cloth:
			mat.set_shader_parameter("tint", cloth_tint)
		m.material_override = mat
		mats.append(mat)
	for i in skel.get_bone_count():
		ix[skel.get_bone_name(i)] = i
		par.append(skel.get_bone_parent(i))
		rest.append(skel.get_bone_global_rest(i).origin)
		pose.append(Transform3D(Basis.IDENTITY, rest[i]))
	# Les poses sont calculées ici en global : plus de hiérarchie à recomposer côté moteur.
	for i in skel.get_bone_count():
		skel.set_bone_parent(i, -1)
		skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, rest[i]))
	set_fx(0.0, 0.0, 0.0, 0.0)

func backbone(names: Array) -> void:
	for n in names:
		spine.append(ix[n])
		rot.append(Vector3.ZERO)

func leg(names: Array, hub_name: String, walk_: float, run_: float, lift_: float, fingers := [], tips_ := []) -> Leg:
	var l := Leg.new()
	l.a = ix[names[0]]
	l.b = ix[names[1]]
	l.c = ix[names[2]]
	l.a0 = rest[l.a]
	l.b0 = rest[l.b]
	l.c0 = rest[l.c]
	l.foot0 = Vector3(l.c0.x, 0, l.c0.z)
	l.l1 = l.a0.distance_to(l.b0)
	l.l2 = l.b0.distance_to(l.c0)
	l.pole = l.b0 - (l.a0 + l.c0) * 0.5
	l.hub = ix[hub_name]
	l.walk = walk_
	l.run = run_
	l.lift = lift_
	l.side = signf(l.c0.x)
	l.front = l.c0.z < 0.0
	for f in fingers:
		l.toes.append(ix[f])
		l.toes0.append(rest[ix[f]])
	for f in tips_:
		l.tips.append(ix[f])
		l.tips0.append(rest[ix[f]])
	l.local = l.foot0
	legs.append(l)
	return l

# --- Interface --------------------------------------------------------------------------------------

func animate(delta: float, speed: float, phase: float, _clock: float, fright := 0.0, lean := 0.0, bank := 0.0) -> void:
	var dt := clampf(delta, 0.0005, 0.1)
	t += dt
	fear = lerpf(fear, clampf(fright, 0.0, 1.0), 1.0 - exp(-6.0 * dt))
	_measure(dt, speed)
	_moods(dt)
	cyc = phase / TAU
	_gait(dt, speed)
	_core(dt, lean, bank)
	for l in legs:
		_limb(l, dt)
	_extra(dt)
	for i in pose.size():
		skel.set_bone_pose(i, pose[i])

func strike() -> void:
	if strike_t < 0.0 or strike_t > STRIKE * 0.6:
		strike_t = 0.0
		cry_t = maxf(cry_t, -1.0)

func cry() -> void:
	cry_t = 0.0

func set_fx(gore: float, dissolve: float, wet: float, glow: float) -> void:
	var f := Vector4(gore, dissolve, wet, glow)
	if f.is_equal_approx(_fx):
		return
	_fx = f
	for m in mats:
		m.set_shader_parameter("gore", gore)
		m.set_shader_parameter("dissolve", dissolve)
		m.set_shader_parameter("wet", wet)
		m.set_shader_parameter("glow", glow)

func set_edge(c: Color) -> void:
	for m in mats:
		m.set_shader_parameter("edge_color", c)

# --- À préciser par chaque être ------------------------------------------------------------------------

## Pose du bassin et rotations de l'échine (rot) ; appelée après _gait.
func _shape(_dt: float) -> void:
	pass

## Mâchoire, lèvres, queue, abdomen, cheveux.
func _extra(_dt: float) -> void:
	pass

## Cible d'un membre pendant l'attaque (repère de l'être) ; ne rien faire = il reste au sol.
func _reach(_l: Leg, _k: float) -> void:
	pass

# --- Mesure du mouvement --------------------------------------------------------------------------------

func _measure(dt: float, speed: float) -> void:
	var g := global_transform
	_inv = g.affine_inverse()
	_yaw = atan2(-g.basis.z.x, -g.basis.z.z) + PI
	var p := g.origin
	if not _seen or p.distance_to(_prev) > 1.5 + speed * dt * 3.0:
		_seen = true
		_prev = p
		_prev_yaw = _yaw
		vel = Vector3.ZERO
		_vy = 0.0
		for l in legs:
			l.plant = g * l.foot0
			l.pyaw = _yaw
			l.swing = false
			l.s = 1.0
	var d := (p - _prev) / dt
	_prev = p
	var vy := d.y
	d.y = 0.0
	vel = vel.lerp(d, 1.0 - exp(-14.0 * dt))
	spd = vel.length()
	lvel = _inv.basis * vel
	yaw_rate = lerpf(yaw_rate, wrapf(_yaw - _prev_yaw, -PI, PI) / dt, 1.0 - exp(-10.0 * dt))
	_prev_yaw = _yaw
	# Chute libre : la vitesse verticale perd ~19 m/s² ; un escalier, non.
	var ay := (vy - _vy) / dt
	_vy = vy
	if absf(ay + 19.0) < 7.0 and absf(vy) > 0.4:
		_fall += dt
	elif absf(vy) < 0.4 or absf(ay) > 60.0:
		_fall = 0.0
	in_air = move_toward(in_air, 1.0 if _fall > 0.04 else 0.0, dt * 7.0)
	mov = move_toward(mov, 1.0 if spd > 0.25 else 0.0, dt * 5.0)
	run_k = lerpf(run_k, smoothstep(run_at * 0.55, run_at * 1.15, spd), 1.0 - exp(-6.0 * dt))
	_drag = _drag.lerp((-lvel * 0.10).limit_length(0.7) + Vector3(yaw_rate * 0.05, 0, 0), 1.0 - exp(-5.0 * dt))

# --- Humeurs : souffle, spasmes, gestes ------------------------------------------------------------------

func _moods(dt: float) -> void:
	breath += dt * (1.5 + 2.6 * run_k + 2.0 * fear)
	if strike_t >= 0.0:
		strike_t += dt
		if strike_t > STRIKE:
			strike_t = -1.0
	if cry_t >= 0.0:
		cry_t += dt
		if cry_t > CRY:
			cry_t = -1.0
	spasm = move_toward(spasm, 0.0, dt * 3.4)
	_next_spasm -= dt * (1.0 + 2.5 * fear)
	if _next_spasm <= 0.0:
		# Rafales : souvent une secousse isolée, parfois trois coup sur coup.
		_next_spasm = _rng.randf_range(0.07, 0.2) if _rng.randf() < 0.38 else _rng.randf_range(1.1, 6.5)
		spasm = _rng.randf_range(0.35, 1.0)
		spasm_axis = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
	if gest != "":
		gest_t += dt / gest_d
		if gest_t >= 1.0:
			gest = ""
	else:
		_next_gest -= dt * (1.0 - 0.7 * run_k)
		if _next_gest <= 0.0:
			_next_gest = _rng.randf_range(0.6, 4.6)
			var o: Array = ["snap", "tilt", "sniff", "sag", "paw", "shudder"] if mov < 0.5 else ["snap", "tilt"]
			gest = o[_rng.randi() % o.size()]
			gest_t = 0.0
			gest_s = -1.0 if _rng.randf() < 0.5 else 1.0
			gest_d = {"snap": 0.9, "tilt": 2.6, "sniff": 2.2, "sag": 1.8, "paw": 1.6, "shudder": 0.8}[gest] * _rng.randf_range(0.8, 1.3)
			if gest == "paw" and legs.size():
				var l: Leg = legs[_rng.randi() % legs.size()]
				if not l.swing and strike_t < 0.0:
					_lift_off(l)

## Enveloppe d'un geste : montée brusque ou lente, tenue, retour.
func env(name_: String, attack := 0.15, release := 0.35) -> float:
	if gest != name_:
		return 0.0
	return smoothstep(0.0, attack, gest_t) * (1.0 - smoothstep(1.0 - release, 1.0, gest_t))

## Attaque : x = recul d'anticipation, y = coup, z = secousse de tenue.
func hit_curve() -> Vector3:
	if strike_t < 0.0:
		return Vector3.ZERO
	var k := strike_t
	var wind := smoothstep(0.0, 0.13, k) * (1.0 - smoothstep(0.13, 0.20, k))
	var blow := smoothstep(0.14, 0.22, k) * (1.0 - smoothstep(0.36, STRIKE, k))
	return Vector3(wind, blow, blow * sin(k * 74.0) * (1.0 - smoothstep(0.22, 0.45, k)))

func cry_curve() -> float:
	if cry_t < 0.0:
		return 0.0
	return smoothstep(0.0, 0.16, cry_t) * (1.0 - smoothstep(0.95, CRY, cry_t))

# --- Allure ------------------------------------------------------------------------------------------------

func _lift_off(l: Leg) -> void:
	l.swing = true
	l.s = 0.0
	l.from = global_transform * l.local
	l.from.y = l.plant.y
	l.fyaw = l.pyaw

func _gait(dt: float, speed: float) -> void:
	var g := global_transform
	var omega := 3.0 + speed * 1.9
	var period := TAU / omega
	var duty := lerpf(duty_walk, duty_run, run_k)
	if spd > 0.4:
		duty = minf(duty, 2.0 * stride_max / (spd * period))
	var half := vel * duty * period * 0.5
	var hk := hit_curve()
	for l in legs:
		var f := fposmod(cyc + lerpf(l.walk, l.run, run_k), 1.0)
		var home := l.foot0.rotated(Vector3.UP, clampf(yaw_rate * 0.10, -0.35, 0.35))
		if l.swing:
			var go := maxf((f - duty) / (1.0 - duty), 0.0) if f >= duty else 1.0
			# À l'arrêt le cycle est lent : le pas se termine à son propre rythme.
			l.s = maxf(l.s + dt / maxf((1.0 - duty) * period, 0.16) * (0.9 if mov > 0.5 else 1.5), go if mov > 0.5 and go < 1.0 else 0.0)
			if mov > 0.5 and f < duty and l.s > 0.55:
				l.s = 1.0
			if l.s >= 1.0:
				l.s = 1.0
				l.swing = false
				l.plant = g * home + half
				l.plant.y = g.origin.y
				l.pyaw = _yaw
				l.grip = 1.0
		elif in_air < 0.5:
			var off := (_inv * l.plant - home)
			off.y = 0.0
			var far := off.length()
			if (mov > 0.5 and f >= duty and f < duty + (1.0 - duty) * 0.6) or (mov <= 0.5 and far > slack and f >= duty) or far > stride_max * 1.45 + 0.1 \
					or (far > slack * 0.6 and absf(wrapf(_yaw - l.pyaw, -PI, PI)) > 0.5 and f >= duty):
				_lift_off(l)
		if l.swing:
			var remain := (1.0 - l.s) * (1.0 - duty) * period
			var goal := g * home + vel * remain + half
			goal.y = g.origin.y
			var e := l.s * l.s * (3.0 - 2.0 * l.s)
			var w := l.from.lerp(goal, e)
			l.up = sin(PI * pow(l.s, 0.8))
			w.y += l.lift * l.up * (0.75 + 0.6 * run_k)
			l.local = _inv * w
			l.lyaw = lerp_angle(l.fyaw, _yaw, e) - _yaw
			l.pitch = lerpf(-0.75, 0.30, smoothstep(0.0, 0.8, l.s)) * l.up
		else:
			l.up = 0.0
			l.local = _inv * l.plant
			l.lyaw = wrapf(l.pyaw - _yaw, -PI, PI)
			l.pitch = 0.0
		l.grip = move_toward(l.grip, 0.0, dt * 2.0)
		if in_air > 0.0:
			var hang := l.foot0 * Vector3(0.9, 1, 1.12) + Vector3(0, 0.22 + 0.05 * sin(t * 9.0 + l.walk * 6.0), 0.25 if not l.front else -0.1)
			l.local = l.local.lerp(hang, in_air)
			l.plant = g * l.foot0
			l.plant.y = g.origin.y
			l.pyaw = _yaw
			l.swing = false
		_reach(l, hk.y)
		if l.free > 0.001:
			l.local = l.local.lerp(l.goal, l.free)
			if l.free > 0.5:
				l.plant = g * l.foot0
				l.plant.y = g.origin.y
				l.pyaw = _yaw
				l.swing = false

# --- Corps ---------------------------------------------------------------------------------------------------

## Charge portée par chaque côté et chaque train : le corps tombe vers les appuis posés.
func load_shift() -> Vector3:
	var c := Vector3.ZERO
	var n := 0.0
	for l in legs:
		var w := 1.0 - l.up * 0.85
		c += (l.local - l.foot0 * 0.0) * w
		n += w
	var h := Vector3.ZERO
	for l in legs:
		h += l.foot0
	return c / maxf(n, 0.01) - h / legs.size()

func _core(dt: float, lean: float, bank: float) -> void:
	_shape(dt)
	var root := spine[0]
	var off := body.x
	var r := tilt.x + Vector3(lean, 0, bank)
	pose[root] = Transform3D(Basis.from_euler(r), rest[root] + off)
	for i in range(1, spine.size()):
		var b := spine[i]
		var p := pose[spine[i - 1]]
		pose[b] = Transform3D(p.basis * Basis.from_euler(rot[i]), p * (rest[b] - rest[spine[i - 1]]))
	pose[root].basis = pose[root].basis * Basis.from_euler(rot[0])

## Os attaché à un autre avec une rotation propre.
func hang_on(b: int, parent: int, r: Vector3) -> void:
	var p := pose[parent]
	pose[b] = Transform3D(p.basis * Basis.from_euler(r), p * (rest[b] - rest[parent]))

func _limb(l: Leg, _dt: float) -> void:
	var hub := pose[l.hub]
	var a := hub * (l.a0 - rest[l.hub])
	var fb := Basis(Vector3.UP, l.lyaw) * Basis(Vector3.RIGHT, l.pitch)
	var c := l.local + fb * (l.c0 - l.foot0)
	var to := c - a
	var d := to.length()
	var most := (l.l1 + l.l2) * 0.998
	if d > most:
		to *= most / d
		c = a + to
		d = most
	var dir := to / maxf(d, 0.001)
	var x := clampf((l.l1 * l.l1 + d * d - l.l2 * l.l2) / (2.0 * d), -l.l1, l.l1)
	var h := sqrt(maxf(l.l1 * l.l1 - x * x, 0.0))
	var pole := hub.basis * l.pole
	pole = (pole - dir * pole.dot(dir)).normalized()
	var b := a + dir * x + pole * h
	pose[l.a] = Transform3D(_aim(hub.basis, l.b0 - l.a0, b - a), a)
	pose[l.b] = Transform3D(_aim(pose[l.a].basis, l.c0 - l.b0, c - b), b)
	pose[l.c] = Transform3D(fb, c)
	# Doigts : ramassés en l'air, écrasés puis crispés au sol.
	var curl := l.up * 0.75 - l.grip * 0.18 + l.free * 0.25 + 0.05 * sin(t * 2.3 + l.walk * 9.0)
	if l.toes.size():
		var q := Basis(Vector3.RIGHT, -curl)
		var q2 := Basis(Vector3.RIGHT, -curl * 1.2)
		var twitch := spasm * 0.5
		for i in l.toes.size():
			var p := pose[l.c]
			var o := p * (l.toes0[i] - l.c0)
			var bb := p.basis * q
			if twitch > 0.05 and i % 2 == 0:
				bb = bb * Basis(Vector3.RIGHT, twitch * sin(t * 50.0 + i * 2.0))
			pose[l.toes[i]] = Transform3D(bb, o)
			if i < l.tips.size():
				pose[l.tips[i]] = Transform3D(bb * q2, o + bb * (l.tips0[i] - l.toes0[i]))

static func _aim(base: Basis, d0: Vector3, d1: Vector3) -> Basis:
	var a := (base * d0).normalized()
	var b := d1.normalized()
	if a.dot(b) < -0.9999:
		return base
	return Basis(Quaternion(a, b)) * base
