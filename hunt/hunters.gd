extends Node3D
## Les chasseurs de l'Ordre de Saint-Gral (Claude Inter, demande de Julien du 2026-12-06 : « des méchants »).
## Trois fanatiques envoyés par l'évêché, campés au nord-est. L'an dernier ils ont brûlé deux fermes « pour
## un loup ». Le jour ils restent au camp ; la nuit ils battent la forêt à la torche. Quand le village a peur
## (alerte forte, cri, tocsin), ils marchent sur le bourg. S'ils voient la créature, ils épaulent et tirent :
## chaque balle la blesse. On peut les tuer, mais un chasseur qui te fait face tire à bout portant.
## Même forme de dictionnaire que les veilleurs (watch.gd) : corps, traîne, carte et sauvegarde communs.

signal shot(id: int, hit: bool)

const Avatar = preload("res://models.gd")
const GORE = preload("res://hunt/gore.gd")
const R = preload("res://hunt/rigmesh.gd")
const WORLD = preload("res://world.gd")
const NAMES := ["Frère Anselme", "Odile la Traqueuse", "Gaspard le Muet"]
const FIRST_ID := 200
const WALK := 1.5
const RUN := 3.6
const EYE := 1.55
const STEP := 0.15
const SIGHT := 22.0
const AIM := 1.1
const DAMAGE := 18.0
const POINT_BLANK := 25.0
const HUNT_ALERT := 45.0
const CAMP: Vector3 = WORLD.ZONES["Camp de l'Ordre"][0]
## Battues nocturnes : la lisière de la forêt et les lieux hors du bourg.
const BEATS := [
	[Vector3(80, 0, 20), Vector3(80, 0, 2), Vector3(60, 0, 2), Vector3(60, 0, -30), Vector3(78, 0, -48), Vector3(96, 0, -20), Vector3(96, 0, 20)],
	[Vector3(80, 0, 2), Vector3(30, 0, -2), Vector3(2, 0, -2), Vector3(2, 0, -60), Vector3(-30, 0, -78), Vector3(2, 0, -80), Vector3(2, 0, -30), Vector3(30, 0, 2)],
	[Vector3(80, 0, 2), Vector3(40, 0, 2), Vector3(40, 0, 60), Vector3(26, 0, 84), Vector3(2, 0, 90), Vector3(2, 0, 62), Vector3(60, 0, 62)],
]

var village: Node3D
var hunt: Node
var list: Array = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 4410
	for i in NAMES.size():
		var m = Avatar.new()
		m.variant = 60 + i * 3
		m.role = ["anselme", "chasseuse", "chasseur"][i]
		add_child(m)
		_dress(m)
		var torch := Node3D.new()      # lanterne à la ceinture : les deux mains restent au fusil
		m.human.hold(torch, "belt")
		torch.add_child(Avatar.Human.prop("lantern"))
		var light := OmniLight3D.new()
		light.position = Vector3(0, -0.1, -0.1)
		light.light_color = Color("ff9a40")
		light.light_energy = 1.7
		light.omni_range = 9.0
		torch.add_child(light)
		var flash := OmniLight3D.new()
		flash.position = Vector3(0.3, 1.35, -1.0)
		flash.light_color = Color("fff0c0")
		flash.light_energy = 0.0
		flash.omni_range = 10.0
		m.add_child(flash)
		list.append({"id": FIRST_ID + i, "name": NAMES[i], "model": m, "lantern": torch, "light": light, "flash": flash,
			"state": "camp", "pos": CAMP, "yaw": 0.0, "path": [], "speed": WALK, "wait": 0.0, "sus": 0.0,
			"found": false, "blood": null, "carried": false, "leg": 0, "target": Vector3.ZERO, "lost": 0.0, "aim": 0.0, "reload": 0.0})
	reset()

func _dress(m: Node3D) -> void:
	## Le corps porte déjà chapeau, écharpe rouge et manteau (kit/human) ; il ne manque que le fusil.
	m.human.hold(Avatar.Human.prop("rifle"), "rifle")

func reset() -> void:
	for w in list:
		if w["blood"] != null and is_instance_valid(w["blood"]):
			w["blood"].queue_free()
		w["blood"] = null
		w["found"] = false
		w["carried"] = false
		w["sus"] = 0.0
		w["aim"] = 0.0
		w["model"].set_process(true)
		w["model"].bloody(0.0)
		w["lantern"].visible = true
		var i: int = w["id"] - FIRST_ID
		w["state"] = "camp"
		w["path"] = []
		w["leg"] = 0
		var a := TAU * i / 3.0 + 0.4
		_put(w, CAMP + Vector3(cos(a) * 2.2, 0, sin(a) * 2.2), atan2(cos(a), sin(a)))

func gather() -> void:
	## Tous les vivants autour du feu (prologue).
	for i in list.size():
		var w: Dictionary = list[i]
		if w["state"] == "dead" or w["carried"]:
			continue
		w["state"] = "camp"
		w["path"] = []
		var a := TAU * i / 3.0 + .4
		_put(w, CAMP + Vector3(cos(a), 0, sin(a)) * 2.2, atan2(cos(a), sin(a)))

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

func _night() -> bool:
	return village != null and village.phase() in ["evening", "night"]

func _alert() -> float:
	return float(hunt.alert) if hunt else float(village.alert)

static func route(from: Vector3, to: Vector3) -> Array:
	## Par les allées et le sentier du camp : rejoindre l'allée, passer le carrefour si besoin, puis le but.
	var pts := []
	if from.distance_to(CAMP) < 16.0:
		pts.append(Vector3(80, 0, 2))
		from = Vector3(80, 0, 2)
	var a := Vector3(0, 0, from.z) if absf(from.x) < absf(from.z) else Vector3(from.x, 0, 0)
	var b := Vector3(0, 0, to.z) if absf(to.x) < absf(to.z) else Vector3(to.x, 0, 0)
	pts.append(a)
	if not ((absf(a.x) < 0.01 and absf(b.x) < 0.01) or (absf(a.z) < 0.01 and absf(b.z) < 0.01)):
		pts.append(Vector3.ZERO)
	pts.append(b)
	pts.append(Vector3(to.x, 0, to.z))
	return pts

func tick(dt: float) -> void:
	if village == null or village.player == null:
		return
	var night := _night()
	for w in list:
		if w["state"] == "dead" or w["carried"]:
			continue
		w["light"].visible = night
		w["flash"].light_energy = move_toward(w["flash"].light_energy, 0.0, dt * 30.0)
		w["model"].human.aiming = w["aim"] > 0.0
		w["reload"] = maxf(0.0, w["reload"] - dt)
		if not night and w["state"] in ["beat", "hunt"]:
			w["state"] = "home"
			w["path"] = route(w["pos"], CAMP)
			w["speed"] = WALK
		elif night and w["state"] == "camp":
			w["state"] = "beat"
			w["path"] = []
			w["leg"] = 0
		if night and _alert() >= HUNT_ALERT and w["state"] == "beat":
			march(w, village.player.global_position)
		_move(w, dt)
	_t += dt
	while _t >= STEP:
		_t -= STEP
		_perceive(STEP)

func march(w: Dictionary, at: Vector3) -> void:
	if w["state"] == "dead":
		return
	w["state"] = "hunt"
	w["target"] = Vector3(at.x, 0, at.z)
	w["path"] = route(w["pos"], w["target"])
	w["speed"] = RUN
	w["lost"] = 0.0

func alarm(at: Vector3) -> void:
	## Un cri ou le tocsin : les chasseurs éveillés marchent sur le bourg.
	if not _night():
		return
	for w in list:
		if w["state"] in ["beat", "camp"]:
			march(w, at)

func _move(w: Dictionary, dt: float) -> void:
	if w["aim"] > 0.0:
		return
	var path: Array = w["path"]
	if path.is_empty():
		w["wait"] -= dt
		if w["wait"] > 0.0:
			return
		var i: int = w["id"] - FIRST_ID
		match w["state"]:
			"beat":
				w["leg"] = (w["leg"] + 1) % BEATS[i].size()
				w["path"] = route(w["pos"], BEATS[i][w["leg"]]) if w["pos"].distance_to(BEATS[i][w["leg"]]) > 30.0 else [BEATS[i][w["leg"]]]
				w["speed"] = WALK
				w["wait"] = _rng.randf_range(1.0, 3.0) if _rng.randf() < 0.3 else 0.0
			"hunt":
				w["lost"] += 2.5
				if w["lost"] > 25.0:
					w["state"] = "beat"
				else:
					var a := _rng.randf() * TAU
					w["path"] = [w["target"] + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.0, 7.0)]
					w["speed"] = WALK * 1.3
					w["wait"] = _rng.randf_range(0.8, 2.0)
			"home":
				w["state"] = "camp"
			_:
				w["wait"] = 3.0
		return
	var target: Vector3 = path[0]
	var d: Vector3 = target - w["pos"]
	d.y = 0.0
	var step: float = w["speed"] * dt
	if d.length() <= step:
		_put(w, Vector3(target.x, w["pos"].y, target.z), w["yaw"])
		path.pop_front()
	else:
		_put(w, w["pos"] + d / d.length() * step, lerp_angle(w["yaw"], atan2(-d.x, -d.z), 1.0 - exp(-9.0 * dt)))

func sight(w: Dictionary) -> float:
	return SIGHT if (not _night() or w["light"].visible) else 9.0

func _perceive(step: float) -> void:
	var player: Node3D = village.player
	for w in list:
		if w["state"] in ["dead", "camp", "home"] or w["carried"]:
			continue
		var head: Vector3 = w["pos"] + Vector3.UP * EYE
		var target: Vector3 = player.global_position + Vector3.UP
		var d := head.distance_to(target)
		var seen := false
		if player.monster and d < sight(w):
			var face := Vector3(-sin(w["yaw"]), 0, -cos(w["yaw"]))
			var flat := Vector3(target.x - head.x, 0, target.z - head.z).normalized()
			if (d < 2.5 or face.dot(flat) > cos(deg_to_rad(70))) and village.line_of_sight(head, target):
				seen = true
		if seen:
			if w["state"] != "hunt":
				march(w, player.global_position)
			w["target"] = Vector3(player.global_position.x, 0, player.global_position.z)
			w["path"] = []
			w["lost"] = 0.0
			var to := target - head
			_put(w, w["pos"], lerp_angle(w["yaw"], atan2(-to.x, -to.z), 0.6))
			w["sus"] = minf(1.0, w["sus"] + step * 1.5)
			if w["reload"] <= 0.0:
				w["aim"] += step
				if w["aim"] >= AIM:
					fire(w, d)
		else:
			w["aim"] = 0.0
			w["sus"] = maxf(0.0, w["sus"] - step * 0.3)
			var o: Dictionary = village.seen_body(w, head, sight(w) * 0.8)
			if not o.is_empty():
				o["found"] = true
				village.discovered.emit(w["id"], o["id"])
				march(w, o["pos"])

func fire(w: Dictionary, d: float, point_blank := false) -> void:
	## Un coup de fusil : éclair, détonation qui porte dans tout le bourg, la balle touche souvent de près.
	w["aim"] = 0.0
	w["reload"] = 2.6
	w["flash"].light_energy = 6.0
	w["model"].human.shoot()
	var chance := 1.0 if point_blank else clampf(1.05 - d / SIGHT * 0.65, 0.25, 0.95)
	var hit := _rng.randf() < chance
	if hunt:
		hunt.gunshot(w["pos"] + Vector3.UP * 1.4)
		if hit:
			hunt.hurt(POINT_BLANK if point_blank else DAMAGE, "%s te tire dessus." % w["name"])
	village.noise(w["pos"], 30.0)
	shot.emit(w["id"], hit)

func watched() -> float:
	var m := 0.0
	for w in list:
		if w["state"] != "dead":
			m = maxf(m, w["sus"])
	return minf(m, 1.0)

func doing(w: Dictionary) -> String:
	if w["aim"] > 0.0:
		return "te met en joue"
	return {"camp": "veille au camp", "beat": "bat la forêt à la torche", "hunt": "te traque", "home": "rentre au camp"}.get(w["state"], "")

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
	var facing: bool = face.dot(Vector3(to.x, 0, to.z).normalized()) > 0.2
	if facing and w["reload"] <= 0.0:
		fire(w, 1.0, true)
	w["state"] = "dead"
	w["path"] = []
	w["sus"] = 0.0
	w["aim"] = 0.0
	w["yaw"] = atan2(-to.x, -to.z) + PI + _rng.randf_range(-0.5, 0.5)
	w["pos"] = Vector3(w["pos"].x, 0.0, w["pos"].z)
	w["flash"].light_energy = 0.0
	w["lantern"].visible = false
	village._lay_dead(w)
	village._bleed(w, true)
	GORE.burst(village, w["pos"] + Vector3.UP * 0.9, w["pos"] - pos)
	village.bloody_steps = 25.0
	if village.air:
		village.air.effect("strike", w["pos"])
	village.killed.emit(w["id"])
	village.changed.emit()
	return {"id": w["id"], "name": w["name"], "screamed": facing}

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
			w["lantern"].visible = false
			village._lay_dead(w)
			village._bleed(w, false)
	return true
