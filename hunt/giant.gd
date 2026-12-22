extends Node3D
## Le Grand Noyé (Claude Inter, demande de Julien du 2026-12-06 : « un géant ultra horrifique »).
## Tous les noyés de Cendres-le-Bas, soudés en un seul corps de neuf mètres. Le jour il dort dans sa
## fosse, au sud-ouest. La nuit il marche dans la forêt et longe le bourg ; la terre tremble à chaque pas,
## ses deux yeux verts éclairent les troncs. S'il voit la créature, il la poursuit et l'écrase. Il ne peut
## pas entrer dans les maisons : s'y réfugier le fait renoncer. On ne peut pas le tuer.

const R = preload("res://hunt/rigmesh.gd")
const WORLD = preload("res://world.gd")
const SKIN := Color("7f8a7e")
const DEEP := Color("525b50")
const BONE := Color("d4c7ab")
const ROT := Color("3e2a2a")
const NET := Color("3e3e32")
const WEED := Color("2c3a28")
const RAG := Color("55504a")
const WALK := 1.7
const CHASE := 3.7
const SIGHT := 30.0
const SMELL := 9.0
const REACH := 5.0
const GRAB := 40.0
## Ronde nocturne : forêt, lieux hors du bourg, et parfois le bord des allées.
const ROUTE := [Vector3(-74, 0, 82), Vector3(-95, 0, 40), Vector3(-82, 0, -24), Vector3(-60, 0, -64),
	Vector3(-30, 0, -96), Vector3(20, 0, -95), Vector3(78, 0, -82), Vector3(98, 0, -20), Vector3(96, 0, 30),
	Vector3(60, 0, 75), Vector3(26, 0, 104), Vector3(0, 0, 70), Vector3(-30, 0, 98)]

var hunt: Node
var state := "sleep"            # sleep, roam, hunt, peer
var pos := Vector3(-74, 0, 82)
var yaw := 0.0
var leg := 0
var target := Vector3.ZERO
var lost := 0.0
var cooldown := 0.0
var aware := 0.0
var _phase := 0.0
var _last_step := 0
var _roar_t := 0.0
var hips: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var torso: Node3D
var head: Node3D
var jaw: Node3D
var eye_light: OmniLight3D
var voice := AudioStreamPlayer3D.new()
var steps := AudioStreamPlayer3D.new()

## Corps sculpté (kit/beasts/grand_noye) ; absent, l'ancien corps assemblé reste en place.
const BODY := "res://kit/beasts/grand_noye"
var beast: Node3D

func _ready() -> void:
	if ResourceLoader.exists(BODY + ".gd") and ResourceLoader.exists(BODY + ".glb"): _embody()
	else: _build()
	for p in [voice, steps]:
		p.unit_size = 14.0
		p.max_distance = 90.0
		add_child(p)
	_place()

## Le corps sculpté porte l'image ; hips, torso, head et jaw restent les repères que lit et écrit le comportement.
func _embody() -> void:
	beast = load(BODY + ".gd").new()
	add_child(beast)
	hips = Node3D.new()
	hips.position = Vector3(0, 4.6, 0)
	add_child(hips)
	torso = Node3D.new()
	hips.add_child(torso)
	head = Node3D.new()
	head.position = Vector3(0, 3.1, -1.7)
	torso.add_child(head)
	jaw = Node3D.new()
	head.add_child(jaw)
	_eye_light()

func _build() -> void:
	hips = Node3D.new()
	hips.position = Vector3(0, 4.6, 0)
	add_child(hips)
	for s in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0.95 * s, 0, 0)
		hips.add_child(pivot)
		var st := R.begin()
		R.rod(st, Vector3.ZERO, Vector3(0.1 * s, -2.3, -0.5), 0.55, 0.38, SKIN, 8)
		R.rod(st, Vector3(0.1 * s, -2.3, -0.5), Vector3(0.05 * s, -4.4, 0.25), 0.38, 0.26, DEEP, 8)
		R.rod(st, Vector3(0.05 * s, -4.4, 0.25), Vector3(0.05 * s, -4.55, -0.7), 0.3, 0.18, DEEP, 7, 0.6)
		for j in 4:
			R.rod(st, Vector3(0.05 * s + (j - 1.5) * 0.14, -4.5, -0.6), Vector3(0.05 * s + (j - 1.5) * 0.2, -4.58, -1.2), 0.06, 0.01, BONE, 4)
		# Algues et filets qui pendent des cuisses.
		for j in 5:
			var top := Vector3((0.3 - 0.15 * j) * s, -0.6 - 0.3 * j, 0.3)
			R.rod(st, top, top + Vector3(0.05 * s, -1.4, 0.1), 0.06, 0.01, WEED if j % 2 else NET, 3, 0.4)
		R.part(pivot, st)
		legs.append(pivot)
	torso = Node3D.new()
	hips.add_child(torso)
	var bt := R.begin()
	# Torse voûté vers l'avant, ventre gonflé, échine en arête.
	R.rod(bt, Vector3(0, -0.2, 0.2), Vector3(0, 1.4, -0.4), 1.25, 1.45, SKIN, 10, 0.8)
	R.rod(bt, Vector3(0, 1.4, -0.4), Vector3(0, 3.0, -1.4), 1.45, 0.9, SKIN, 10, 0.8)
	for j in 9:
		var q := Vector3(0, 0.3 + 0.35 * j, 0.95 - 0.28 * j)
		R.rod(bt, q, q + Vector3(0, 0.25, 0.45), 0.14, 0.02, BONE, 4)
	# Cage thoracique ouverte : côtes écartées, des corps pendent dedans.
	for j in 6:
		var y := 1.0 + 0.32 * j
		var z := -0.9 - 0.15 * j
		for s in [-1.0, 1.0]:
			R.rod(bt, Vector3(0.35 * s, y, z), Vector3(1.05 * s, y - 0.25, z - 0.65), 0.08, 0.05, BONE, 5)
			R.rod(bt, Vector3(1.05 * s, y - 0.25, z - 0.65), Vector3(0.75 * s, y - 0.7, z - 0.9), 0.05, 0.02, BONE, 4)
	R.rod(bt, Vector3(0, 0.9, -1.15), Vector3(0, 2.8, -1.85), 0.55, 0.45, ROT, 8)
	for k in 3:
		var hang := Vector3(-0.35 + 0.35 * k, 2.5 - 0.2 * k, -1.8)
		R.rod(bt, hang, hang + Vector3(0, -0.5, 0), 0.03, 0.03, NET, 3)
		R.rod(bt, hang + Vector3(0, -0.5, 0), hang + Vector3(0, -1.25, -0.05), 0.13, 0.1, RAG, 6)
		R.rod(bt, hang + Vector3(0, -0.45, 0), hang + Vector3(0, -0.6, 0), 0.1, 0.1, Color("b8a898"), 6)
	# Visages noyés qui poussent sous la peau du dos et des flancs.
	for k in 7:
		var a := -1.6 + k * 0.55
		var c := Vector3(sin(a) * 1.35, 0.9 + 0.25 * (k % 3), 0.4 + cos(a) * 0.5)
		var out := Vector3(sin(a), 0.1, cos(a) * 0.6).normalized()
		R.rod(bt, c, c + out * 0.12, 0.2, 0.17, Color("a8a090"), 7)
		var right := out.cross(Vector3.UP).normalized()
		for s in [-1.0, 1.0]:
			R.rod(bt, c + out * 0.11 + right * 0.07 * s + Vector3.UP * 0.05, c + out * 0.15 + right * 0.07 * s + Vector3.UP * 0.05, 0.045, 0.04, Color("0c0a0c"), 5)
		R.rod(bt, c + out * 0.11 - Vector3.UP * 0.07, c + out * 0.14 - Vector3.UP * 0.16, 0.05, 0.03, Color("0c0a0c"), 5)
	# Filets de pêche et chaînes en travers du corps.
	for k in 6:
		var a := Vector3(-1.3 + 0.5 * k, 2.6, 0.2)
		R.rod(bt, a, a + Vector3(0.6, -2.4, -0.4), 0.025, 0.025, NET, 3)
	R.part(torso, bt)
	for s in [-1.0, 1.0]:
		var sh := Node3D.new()
		sh.position = Vector3(1.4 * s, 2.7, -1.2)
		torso.add_child(sh)
		var at := R.begin()
		var elbow := Vector3(0.35 * s, -2.6, -0.4)
		var wrist := Vector3(0.3 * s, -5.2, -0.2)
		R.rod(at, Vector3.ZERO, elbow, 0.42, 0.28, SKIN, 8)
		R.rod(at, elbow, wrist, 0.28, 0.2, DEEP, 7)
		R.rod(at, wrist, wrist + Vector3(0, -0.45, -0.3), 0.32, 0.25, DEEP, 7, 0.6)
		for j in 5:
			var base := wrist + Vector3((j - 2) * 0.12, -0.4, -0.35)
			R.rod(at, base, base + Vector3((j - 2) * 0.1, -0.7, -0.35), 0.06, 0.03, DEEP, 4)
			R.rod(at, base + Vector3((j - 2) * 0.1, -0.7, -0.35), base + Vector3((j - 2) * 0.12, -0.95, -0.25), 0.03, 0.005, BONE, 4)
		for j in 3:
			R.rod(at, elbow + Vector3(0, 0.2 * j, 0), elbow + Vector3(0.1 * s, -1.3 - 0.3 * j, 0.15), 0.05, 0.01, WEED, 3, 0.4)
		R.part(sh, at)
		arms.append(sh)
	head = Node3D.new()
	head.position = Vector3(0, 3.1, -1.7)
	torso.add_child(head)
	var ht := R.begin()
	R.rod(ht, Vector3(0, -0.2, 0.2), Vector3(0, 0.2, -0.3), 0.35, 0.3, DEEP, 7)
	# Crâne de noyé, peau tirée, front énorme, bois flotté en guise de couronne.
	R.rod(ht, Vector3(0, 0.15, -0.2), Vector3(0, 0.75, -0.75), 0.62, 0.55, Color("c2bba8"), 10, 0.9)
	R.rod(ht, Vector3(0, 0.75, -0.75), Vector3(0, 0.25, -1.15), 0.55, 0.25, Color("c2bba8"), 10, 0.85)
	for s in [-1.0, 1.0]:
		R.rod(ht, Vector3(0.24 * s, 0.6, -1.05), Vector3(0.26 * s, 0.6, -1.18), 0.17, 0.15, Color("0b0a0c"), 7)
		var fork := Vector3(0.6 * s, 1.6, -0.6)
		R.rod(ht, Vector3(0.3 * s, 1.0, -0.6), fork, 0.09, 0.06, Color("4a3a2e"), 5)
		R.rod(ht, fork, fork + Vector3(0.5 * s, 0.9, 0.3), 0.06, 0.01, Color("4a3a2e"), 5)
		R.rod(ht, fork, fork + Vector3(0.1 * s, 0.8, -0.4), 0.05, 0.01, Color("4a3a2e"), 4)
	for j in 10:
		var x := -0.28 + 0.062 * j
		R.rod(ht, Vector3(x, 0.22, -1.08), Vector3(x * 0.95, 0.02, -1.12), 0.035, 0.004, BONE, 4)
	R.part(head, ht)
	var et := R.begin()
	for s in [-1.0, 1.0]:
		R.rod(et, Vector3(0.25 * s, 0.6, -1.12), Vector3(0.26 * s, 0.6, -1.2), 0.07, 0.06, Color.WHITE, 6)
	var eyes := R.part(head, et, Vector3.ZERO, R.glow(Color("a8ffcf"), 5.0))
	eyes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jaw = Node3D.new()
	jaw.position = Vector3(0, 0.1, -0.4)
	head.add_child(jaw)
	var jt := R.begin()
	R.rod(jt, Vector3(0, 0, 0), Vector3(0, -0.55, -0.7), 0.42, 0.22, Color("b0a894"), 8, 0.7)
	R.rod(jt, Vector3(0, -0.05, -0.2), Vector3(0, -0.45, -0.6), 0.3, 0.12, Color("1a0c0e"), 7, 0.6)
	for j in 9:
		var x := -0.24 + 0.06 * j
		R.rod(jt, Vector3(x, -0.38, -0.62), Vector3(x, -0.18, -0.66), 0.03, 0.004, BONE, 4)
	R.rod(jt, Vector3(0, -0.4, -0.5), Vector3(0.05, -1.5, -0.6), 0.06, 0.02, Color("6a1a22"), 5)
	R.part(jaw, jt)
	_eye_light()

func _eye_light() -> void:
	eye_light = OmniLight3D.new()
	eye_light.position = Vector3(0, 0.6, -1.6)
	eye_light.light_color = Color("9fffc8")
	eye_light.light_energy = 2.2
	eye_light.omni_range = 14.0
	eye_light.shadow_enabled = false
	head.add_child(eye_light)

# --- Comportement -----------------------------------------------------------------------------------

func _night() -> bool:
	return hunt != null and hunt.village.phase() in ["evening", "night"]

func _place() -> void:
	transform = Transform3D(Basis(Vector3.UP, yaw), pos)

func reset() -> void:
	state = "sleep"
	pos = ROUTE[0]
	leg = 0
	aware = 0.0
	cooldown = 0.0
	_place()

func _process(dt: float) -> void:
	if hunt == null or hunt.player == null or not hunt.ready_to_save:
		return
	cooldown = maxf(0.0, cooldown - dt)
	_roar_t = maxf(0.0, _roar_t - dt)
	tick(dt)

func tick(dt: float) -> void:
	var player: Node3D = hunt.player
	var me := Vector3(player.global_position.x, 0, player.global_position.z)
	var d := me.distance_to(pos)
	var sheltered: bool = hunt.village.inside(player.global_position) >= 0
	if not _night():
		if state != "sleep":
			state = "sleep" if pos.distance_to(ROUTE[0]) < 2.0 else "roam"
			if state == "roam":
				leg = 0
	elif state == "sleep":
		state = "roam"
		leg = 1
		_roar(0.6)
	var speed := 0.0
	match state:
		"sleep":
			eye_light.light_energy = 0.3
			hips.position.y = lerpf(hips.position.y, 3.2, dt)
			if d < 7.0 and player.monster:
				_turn_to(me, dt)
				if _roar_t <= 0.0:
					_roar(0.8)
		"roam":
			eye_light.light_energy = 2.2
			var goal: Vector3 = ROUTE[leg]
			if not _night():
				goal = ROUTE[0]
			if pos.distance_to(goal) < 2.0:
				if _night():
					leg = (leg + 1) % ROUTE.size()
				else:
					state = "sleep"
			speed = WALK
			_walk_to(goal, speed, dt)
			if _sees(player, d):
				aware += dt * (2.0 if d < 15.0 else 1.0)
				if aware > 0.8:
					state = "hunt"
					lost = 0.0
					_roar(1.0)
					hunt.giant_seen()
			else:
				aware = maxf(0.0, aware - dt * 0.4)
		"hunt", "peer":
			eye_light.light_energy = 3.2
			if _sees(player, d) and not sheltered:
				lost = 0.0
				target = me
			else:
				lost += dt
			if sheltered:
				state = "peer"
				_turn_to(me, dt)
				if _roar_t <= 0.0:
					_roar(0.7)
				if lost > 6.0:
					state = "roam"
					aware = 0.0
			else:
				state = "hunt"
				speed = CHASE
				_walk_to(target, speed, dt, REACH * 0.7)
				if d < REACH and cooldown <= 0.0 and player.monster and absf(player.global_position.y) < 3.0:
					_grab(player)
			if lost > 8.0:
				state = "roam"
				aware = 0.0
	_animate(speed, dt)

func _sees(player: Node3D, d: float) -> bool:
	if not player.monster or not _night() or hunt.village.inside(player.global_position) >= 0:
		return false
	if d < SMELL:
		return true
	if d > SIGHT:
		return false
	var face := Vector3(-sin(yaw), 0, -cos(yaw))
	var to := (Vector3(player.global_position.x, 0, player.global_position.z) - pos).normalized()
	if face.dot(to) < cos(deg_to_rad(75)):
		return false
	return hunt.village.line_of_sight(pos + Vector3.UP * 8.0, player.global_position + Vector3.UP)

func _turn_to(goal: Vector3, dt: float) -> void:
	var to := goal - pos
	if to.length() > 0.1:
		yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1.0 - exp(-2.0 * dt))
		_place()

func _walk_to(goal: Vector3, speed: float, dt: float, stop := 0.5) -> void:
	var to := Vector3(goal.x - pos.x, 0, goal.z - pos.z)
	_turn_to(goal, dt)
	if to.length() > stop:
		var step := minf(speed * dt, to.length() - stop)
		pos += to.normalized() * step
		pos.x = clampf(pos.x, -WORLD.WIDE_EDGE + 4.0, WORLD.WIDE_EDGE - 4.0)
		pos.z = clampf(pos.z, -WORLD.WIDE_EDGE + 4.0, WORLD.WIDE_EDGE - 4.0)
		_place()

func _grab(player: Node3D) -> void:
	cooldown = 3.5
	_roar(1.0)
	jaw.rotation.x = 0.9
	var away := (player.global_position - pos)
	away.y = 0.0
	if player is CharacterBody3D:
		player.velocity += away.normalized() * 9.0 + Vector3.UP * 5.0
	if beast: beast.strike()
	hunt.hurt(GRAB, "Le Grand Noyé t'écrase dans sa main.")

func _roar(level: float) -> void:
	_roar_t = 7.0
	jaw.rotation.x = 0.8
	if beast: beast.cry()
	if hunt.dread.bank.has("roar"):
		voice.stream = (hunt.dread.SON.pick("roar") if hunt.dread.SON.pick("roar") else hunt.dread.bank["roar"])
		voice.volume_db = linear_to_db(level) + 2.0
		voice.pitch_scale = randf_range(0.85, 1.0)
		voice.play()
	var d: float = hunt.player.global_position.distance_to(pos)
	hunt.player.shake = maxf(hunt.player.shake, 0.3 * level * clampf(1.0 - d / 45.0, 0.0, 1.0))

func _animate(speed: float, dt: float) -> void:
	_phase += dt * speed * (beast.RATE if beast else 0.75)
	if not beast:
		var swing := sin(_phase) * minf(1.0, speed / WALK)
		legs[0].rotation.x = 0.42 * swing
		legs[1].rotation.x = -0.42 * swing
		arms[0].rotation.x = -0.3 * swing + 0.08 * sin(_phase * 0.5)
		arms[1].rotation.x = 0.3 * swing
	if state != "sleep":
		hips.position.y = 4.6 - 0.18 * absf(cos(_phase)) * minf(1.0, speed / WALK)
	torso.rotation.x = 0.12 + 0.04 * sin(_phase * 2.0) + (0.25 if state == "sleep" else 0.0)
	head.rotation.z = 0.12 * sin(Time.get_ticks_msec() * 0.0007) + (0.35 if state == "peer" else 0.0)
	jaw.rotation.x = move_toward(jaw.rotation.x, 0.12 + 0.05 * sin(_phase * 3.0), dt * 0.8)
	if beast:
		beast.crouch = maxf(0.0, 4.4 - hips.position.y)
		beast.gape = jaw.rotation.x
		beast.peer = 1.0 if state == "peer" else 0.0
		beast.sleep = 1.0 if state == "sleep" else 0.0
		beast.set_fx(0.0, 0.0, 0.55, eye_light.light_energy * 1.6)
		beast.animate(dt, speed, _phase, 0.0)
		# La lueur suit les orbites.
		head.global_transform = beast.global_transform * beast.pose[beast.ix["tete"]]
	# Un pas lourd à chaque demi-foulée : la terre tremble, on l'entend de loin.
	var step := int(floor(_phase / PI))
	if step != _last_step and speed > 0.0:
		_last_step = step
		var d: float = hunt.player.global_position.distance_to(pos)
		hunt.player.shake = maxf(hunt.player.shake, 0.22 * clampf(1.0 - d / 40.0, 0.0, 1.0))
		if hunt.dread.bank.has("stomp"):
			steps.stream = (hunt.dread.SON.pick("stomp") if hunt.dread.SON.pick("stomp") else hunt.dread.bank["stomp"])
			steps.pitch_scale = randf_range(0.85, 1.05)
			steps.play()

func distance_to_player() -> float:
	return hunt.player.global_position.distance_to(pos)
