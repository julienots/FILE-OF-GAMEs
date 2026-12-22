extends Node3D
## Veilleurs à lanterne (Claude Inter, demande de Julien du 2026-12-06 : « des IA plus intelligentes »).
## Deux hommes du guet font leur ronde dans les allées le soir et la nuit. Leur lanterne porte loin.
## Ils accourent quand quelqu'un crie, fouillent les environs, suivent la créature à distance quand ils
## la voient, sonnent le tocsin, et découvrent les corps. On peut les tuer ; leur lanterne s'éteint.

signal tocsin(id: int, pos: Vector3)

const Avatar = preload("res://models.gd")
const GORE = preload("res://hunt/gore.gd")
const WORLD = preload("res://world.gd")
const NAMES := ["Hector", "Mélanie"]
const FIRST_ID := 100
const WALK := 1.35
const RUN := 3.4
const EYE := 1.55
const STEP := 0.15
## Rondes : l'allée nord-sud (de l'église au manoir) et l'allée est-ouest.
const ROUTES := [
	[Vector3(0.8, 0, -36), Vector3(0.8, 0, -18), Vector3(0.8, 0, 0), Vector3(0.8, 0, 18), Vector3(0.8, 0, 33), Vector3(-0.8, 0, 18), Vector3(-0.8, 0, 0), Vector3(-0.8, 0, -18)],
	[Vector3(-1, 0, 1), Vector3(-20, 0, 1), Vector3(-44, 0, 1), Vector3(-20, 0, -1), Vector3(0, 0, -1), Vector3(20, 0, -1), Vector3(44, 0, -1), Vector3(20, 0, 1)],
]
const REST := [Vector3(-2.4, 0, -37.2), Vector3(2.4, 0, -37.2)]

var village: Node3D
var list: Array = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _bell_wait := 0.0

func _ready() -> void:
	_rng.seed = 9091
	for i in NAMES.size():
		var m = Avatar.new()
		m.variant = 40 + i
		m.role = ["veilleur", "veilleuse"][i % 2]
		add_child(m)
		var lantern := Node3D.new()
		m.human.hold(lantern, "lantern")
		lantern.add_child(Avatar.Human.prop("lantern"))
		var glow := MeshInstance3D.new()
		var flame := SphereMesh.new()
		flame.radius = 0.022
		flame.height = 0.07
		flame.radial_segments = 8
		flame.rings = 4
		glow.mesh = flame
		glow.position.y = -0.19
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("ffd79a")
		glow.material_override = mat
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lantern.add_child(glow)
		var light := OmniLight3D.new()
		light.light_color = Color("ffb060")
		light.light_energy = 1.5
		light.omni_range = 7.5
		light.position = Vector3(0, -0.12, 0)
		lantern.add_child(light)
		list.append({"id": FIRST_ID + i, "name": NAMES[i], "model": m, "lantern": lantern, "light": light,
			"state": "rest", "pos": REST[i], "yaw": 0.0, "path": [], "speed": WALK, "wait": 0.0, "sus": 0.0,
			"found": false, "blood": null, "carried": false, "leg": 0, "target": Vector3.ZERO, "search": 0.0, "lost": 0.0})
	reset()

func _night() -> bool:
	return village != null and village.phase() in ["evening", "night"]

func reset() -> void:
	for w in list:
		if w["blood"] != null and is_instance_valid(w["blood"]):
			w["blood"].queue_free()
		w["blood"] = null
		w["found"] = false
		w["carried"] = false
		w["sus"] = 0.0
		w["model"].set_process(true)
		w["model"].bloody(0.0)
		w["lantern"].visible = true
		var i: int = w["id"] - FIRST_ID
		w["state"] = "patrol" if _night() else "rest"
		w["pos"] = (ROUTES[i][0] as Vector3) if _night() else (REST[i] as Vector3)
		w["path"] = []
		w["leg"] = 0
		_put(w, w["pos"], PI)

func _put(w: Dictionary, pos: Vector3, yaw: float) -> void:
	w["pos"] = pos
	w["yaw"] = yaw
	w["model"].pose = "auto"
	w["model"].transform = Transform3D(Basis(Vector3.UP, yaw), pos)

func alive() -> int:
	var n := 0
	for w in list:
		if w["state"] != "dead":
			n += 1
	return n

# --- Déplacements -------------------------------------------------------------------------------

static func lane_of(p: Vector3) -> Vector3:
	## Point de l'allée la plus proche (nord-sud en x = 0, est-ouest en z = 0).
	return Vector3(0, 0, p.z) if absf(p.x) < absf(p.z) else Vector3(p.x, 0, 0)

func route(from: Vector3, to: Vector3) -> Array:
	## Par les allées : rejoindre son allée, passer le carrefour si besoin, puis aller au but.
	var a := lane_of(from)
	var b := lane_of(to)
	var pts := [a]
	var same := (absf(a.x) < 0.01 and absf(b.x) < 0.01) or (absf(a.z) < 0.01 and absf(b.z) < 0.01)
	if not same:
		pts.append(Vector3.ZERO)
	pts.append(b)
	pts.append(Vector3(to.x, 0, to.z))
	return pts

func tick(dt: float) -> void:
	if village == null or village.player == null:
		return
	var night := _night()
	_bell_wait = maxf(0.0, _bell_wait - dt)
	for w in list:
		if w["state"] == "dead" or w["carried"]:
			continue
		w["light"].visible = night
		if not night and w["state"] != "rest":
			w["state"] = "rest"
			w["sus"] = 0.0
			w["path"] = route(w["pos"], REST[w["id"] - FIRST_ID])
			w["speed"] = WALK
		elif night and w["state"] == "rest":
			w["state"] = "patrol"
			w["path"] = []
		_move(w, dt)
	_t += dt
	while _t >= STEP:
		_t -= STEP
		_perceive(STEP)

func _move(w: Dictionary, dt: float) -> void:
	var path: Array = w["path"]
	if path.is_empty():
		w["wait"] -= dt
		if w["wait"] > 0.0:
			return
		var i: int = w["id"] - FIRST_ID
		match w["state"]:
			"patrol":
				w["leg"] = (w["leg"] + 1) % ROUTES[i].size()
				w["path"] = [ROUTES[i][w["leg"]]]
				w["speed"] = WALK
				# Il s'arrête parfois, lève sa lanterne et écoute.
				w["wait"] = _rng.randf_range(1.5, 4.0) if _rng.randf() < 0.35 else 0.0
			"search":
				w["search"] -= 2.5
				if w["search"] <= 0.0:
					w["state"] = "patrol"
					w["path"] = route(w["pos"], ROUTES[i][w["leg"]])
				else:
					var a := _rng.randf() * TAU
					w["path"] = [w["target"] + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(1.5, 5.0)]
					w["speed"] = WALK * 1.2
					w["wait"] = _rng.randf_range(1.0, 2.5)
			"track":
				w["path"] = [w["target"]]
				w["speed"] = WALK * 1.4
			_:
				w["wait"] = 2.0
		return
	var target: Vector3 = path[0]
	var d: Vector3 = target - w["pos"]
	d.y = 0.0
	var step: float = w["speed"] * dt
	# Il suit la créature mais garde ses distances (6 m) : il éclaire, il ne se bat pas.
	if w["state"] == "track" and village.player.global_position.distance_to(w["pos"]) < 6.0:
		path.clear()
		var to: Vector3 = village.player.global_position - w["pos"]
		_put(w, w["pos"], lerp_angle(w["yaw"], atan2(-to.x, -to.z), 1.0 - exp(-8.0 * dt)))
		return
	if d.length() <= step:
		_put(w, Vector3(target.x, w["pos"].y, target.z), w["yaw"])
		path.pop_front()
	else:
		_put(w, w["pos"] + d / d.length() * step, lerp_angle(w["yaw"], atan2(-d.x, -d.z), 1.0 - exp(-9.0 * dt)))

# --- Perception -----------------------------------------------------------------------------------

func sight(w: Dictionary) -> float:
	if not _night():
		return 20.0
	return 15.0 if w["light"].visible else 7.0

func _perceive(step: float) -> void:
	var player: Node3D = village.player
	for w in list:
		if w["state"] in ["dead", "rest"] or w["carried"]:
			continue
		var head: Vector3 = w["pos"] + Vector3.UP * EYE
		var target: Vector3 = player.global_position + Vector3.UP
		var d := head.distance_to(target)
		var seen := false
		if player.monster and d < sight(w):
			var face := Vector3(-sin(w["yaw"]), 0, -cos(w["yaw"]))
			var flat := Vector3(target.x - head.x, 0, target.z - head.z).normalized()
			if (d < 2.0 or face.dot(flat) > cos(deg_to_rad(65))) and village.line_of_sight(head, target):
				seen = true
		if seen:
			w["sus"] += step * (2.2 if d < 7.0 else 1.1)
			w["lost"] = 0.0
			w["target"] = Vector3(player.global_position.x, 0, player.global_position.z)
			if w["state"] != "track":
				w["state"] = "track"
				w["path"] = []
			if w["sus"] >= 1.0:
				ring(w, player.global_position)
		else:
			w["sus"] = maxf(0.0, w["sus"] - step * 0.25)
			if w["state"] == "track":
				w["lost"] += step
				if w["lost"] > 5.0:
					search(w, w["target"])
			var o: Dictionary = village.seen_body(w, head, sight(w) * 0.8)
			if not o.is_empty():
				o["found"] = true
				village.discovered.emit(w["id"], o["id"])
				ring(w, o["pos"])
				search(w, o["pos"])

func ring(w: Dictionary, at: Vector3) -> void:
	## Le tocsin : tout le village s'éveille, verrouille et allume. Au plus une fois toutes les 25 s.
	w["sus"] = 0.0
	if _bell_wait > 0.0:
		return
	_bell_wait = 25.0
	tocsin.emit(w["id"], at)
	village.noise(at, 24.0)
	for h in village.doors.size():
		var door: Dictionary = village.doors[h]
		if not door["broken"] and village.phase() != "day":
			door["open"] = false
			door["locked"] = true
	for o in list:
		if o != w and not (o["state"] in ["dead", "track"]):
			search(o, at)
	village.changed.emit()

func search(w: Dictionary, at: Vector3) -> void:
	if w["state"] == "dead":
		return
	w["state"] = "search"
	w["target"] = Vector3(at.x, 0, at.z)
	w["search"] = 22.0
	w["path"] = route(w["pos"], w["target"])
	w["speed"] = RUN
	w["wait"] = 0.0

func raise_search(at: Vector3) -> void:
	## Un cri dans le village : le veilleur libre le plus proche accourt (devant la porte si c'est dans une maison).
	if not _night():
		return
	var h: int = village.inside(at)
	var goal: Vector3 = village.frames[h] * Vector3(0, 0, 6.2) if h >= 0 else at
	var best := {}
	var bd := INF
	for w in list:
		if w["state"] in ["dead", "track"]:
			continue
		var d: float = (w["pos"] as Vector3).distance_to(goal)
		if d < bd:
			bd = d
			best = w
	if not best.is_empty():
		search(best, goal)

func watched() -> float:
	var m := 0.0
	for w in list:
		if w["state"] != "dead":
			m = maxf(m, w["sus"])
	return minf(m, 1.0)

func doing(w: Dictionary) -> String:
	return {"patrol": "fait sa ronde", "search": "fouille les environs", "track": "te suit à la lanterne", "rest": "se repose"}.get(w["state"], "")

# --- Mise à mort, sauvegarde -------------------------------------------------------------------------

func victim(pos: Vector3) -> Dictionary:
	for w in list:
		if w["state"] == "dead":
			continue
		var p: Vector3 = w["pos"]
		if Vector2(p.x - pos.x, p.z - pos.z).length() < village.reach and absf(p.y - pos.y) < 1.6:
			return w
	return {}

func attack(pos: Vector3) -> Dictionary:
	var w := victim(pos)
	if w.is_empty():
		return {}
	var to: Vector3 = pos - w["pos"]
	var face := Vector3(-sin(w["yaw"]), 0, -cos(w["yaw"]))
	var screamed: bool = face.dot(Vector3(to.x, 0, to.z).normalized()) > 0.2
	if screamed:
		ring(w, w["pos"])
	w["state"] = "dead"
	w["path"] = []
	w["sus"] = 0.0
	w["yaw"] = atan2(-to.x, -to.z) + PI + _rng.randf_range(-0.5, 0.5)
	w["pos"] = Vector3(w["pos"].x, 0.0, w["pos"].z)
	_die(w, true)
	GORE.burst(village, w["pos"] + Vector3.UP * 0.9, w["pos"] - pos)
	village.bloody_steps = 25.0
	if village.air:
		village.air.effect("strike", w["pos"])
	village.killed.emit(w["id"])
	village.changed.emit()
	return {"id": w["id"], "name": w["name"], "screamed": screamed}

func _die(w: Dictionary, fresh: bool) -> void:
	w["lantern"].visible = false
	village._lay_dead(w)
	village._bleed(w, fresh)

func serialize() -> Array:
	var out := []
	for w in list:
		var dead: bool = w["state"] == "dead"
		var at: Vector3 = w["pos"] if dead else Vector3.ZERO
		out.append([1 if dead else 0, 1 if w["found"] else 0, snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01), snappedf(w["yaw"], 0.01) if dead else 0.0])
	return out

func restore(data) -> bool:
	if not data is Array or data.size() != list.size():
		return false
	for e in data:
		if not e is Array or e.size() != 6:
			return false
		for x in e:
			if not (x is float or x is int) or not is_finite(float(x)):
				return false
		if absf(e[2]) > WORLD.WIDE_EDGE or e[3] < -3.2 or e[3] > 8.0 or absf(e[4]) > WORLD.WIDE_EDGE:
			return false
	for i in list.size():
		var e: Array = data[i]
		if int(e[0]) == 1:
			var w: Dictionary = list[i]
			w["state"] = "dead"
			w["found"] = int(e[1]) == 1
			w["pos"] = Vector3(e[2], e[3], e[4])
			w["yaw"] = float(e[5])
			_die(w, false)
	return true
