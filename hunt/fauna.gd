extends Node3D
## Faune du monde sauvage (Claude Inter, demande de Julien du 2026-12-07 : « un monde nature avec des animaux,
## je veux chasser »). Hardes de cerfs et de biches dans les prairies du nord, sangliers des bois profonds,
## lapins partout, deux meutes de loups, vols de corbeaux. Chaque bête broute, erre dans son territoire,
## flaire la créature et s'enfuit ; les sangliers acculés chargent ; la nuit, les loups chassent la créature.
## Une bête tuée peut être dévorée (hunt.gd : faim et vie). Les bêtes mortes repartent vivantes au matin.
## Pas de sauvegarde : la forêt se repeuple.

const BEAST = preload("res://kit/beasts/faune.gd")
const GORE = preload("res://hunt/gore.gd")
const WORLD = preload("res://world.gd")
const FIRST_ID := 1000
const ACTIVE := 110.0
const VISIBLE := 75.0
const STEP := 0.2
## Demi-largeur du corps (m) : hauteur de la carcasse couchée sur le flanc.
const LAY := {"cerf": 0.17, "biche": 0.15, "sanglier": 0.20, "lapin": 0.05, "loup": 0.11, "corbeau": 0.05}
## nom, couleur, échelle, marche, fuite, flair (m), nourriture, vie rendue, agressif
const KINDS := {
	"cerf": ["Cerf", "6b4a32", 1.0, 1.1, 8.0, 24.0, 45.0, 30.0, false],
	"biche": ["Biche", "7a5a3e", 0.85, 1.1, 8.5, 26.0, 40.0, 26.0, false],
	"sanglier": ["Sanglier", "3a2e28", 0.75, 0.9, 6.0, 16.0, 40.0, 26.0, true],
	"lapin": ["Lapin", "7a6a58", 0.28, 0.8, 6.5, 10.0, 12.0, 8.0, false],
	"loup": ["Loup", "5a5a5e", 0.8, 1.3, 6.8, 30.0, 30.0, 20.0, true],
	"corbeau": ["Corbeau", "141218", 0.2, 0.6, 7.0, 9.0, 0.0, 0.0, false],
}
## [espèce(s), centre du territoire, rayon, nombre]
const HERDS := [
	[["cerf", "biche", "biche", "biche"], Vector3(-60, 0, -175), 26.0],
	[["cerf", "biche", "biche"], Vector3(40, 0, -195), 24.0],
	[["cerf", "biche", "biche", "biche"], Vector3(130, 0, -170), 26.0],
	[["biche", "biche", "cerf"], Vector3(-140, 0, -120), 20.0],
	[["cerf", "biche"], Vector3(-200, 0, 40), 22.0],
	[["sanglier", "sanglier", "sanglier"], Vector3(-40, 0, 175), 22.0],
	[["sanglier", "sanglier"], Vector3(110, 0, 170), 20.0],
	[["sanglier", "sanglier"], Vector3(-150, 0, 160), 18.0],
	[["lapin", "lapin", "lapin"], Vector3(-95, 0, -60), 14.0],
	[["lapin", "lapin", "lapin"], Vector3(95, 0, -100), 14.0],
	[["lapin", "lapin"], Vector3(-20, 0, 130), 12.0],
	[["lapin", "lapin", "lapin"], Vector3(150, 0, 80), 14.0],
	[["loup", "loup", "loup", "loup"], Vector3(-185, 0, -40), 30.0],
	[["loup", "loup", "loup"], Vector3(60, 0, 200), 28.0],
	[["corbeau", "corbeau", "corbeau", "corbeau", "corbeau"], Vector3(-30, 0, -95), 6.0],
	[["corbeau", "corbeau", "corbeau", "corbeau", "corbeau"], Vector3(-74, 0, 100), 6.0],
	[["corbeau", "corbeau", "corbeau", "corbeau"], Vector3(150, 0, 30), 5.0],
]
const BITE := 5.0
const BITE_EVERY := 1.8
const CHARGE_EVERY := 8.0
const CHARGE := 11.0

signal slain(id: int, kind: String)

var hunt: Node
var village: Node3D
var list: Array = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 6620
	var id := FIRST_ID
	for h in HERDS.size():
		var herd: Array = HERDS[h]
		for kind in herd[0]:
			list.append(_spawn(id, kind, h))
			id += 1
	reset()

func _spawn(id: int, kind: String, herd: int) -> Dictionary:
	var k: Array = KINDS[kind]
	var root := Node3D.new()
	root.name = "%s_%d" % [k[0], id]
	add_child(root)
	# Corps sculpté et allures : kit/beasts/faune.gd (taille réelle, un maillage et une matière par espèce).
	var beast := BEAST.new()
	beast.kind = kind
	root.add_child(beast)
	return {"id": id, "kind": kind, "name": k[0], "herd": herd, "node": root, "body": beast.body, "beast": beast,
		"state": "graze", "pos": Vector3.ZERO, "yaw": 0.0, "target": Vector3.ZERO, "speed": 0.0, "wait": 0.0,
		"phase": 0.0, "fly": 0.0, "bite": 0.0, "blood": null, "eaten": false, "found": false, "carried": false}

static func fur(kind := "cerf") -> ShaderMaterial:
	## Pelage partagé d'une espèce.
	return BEAST.fur(kind)

# --- Comportement --------------------------------------------------------------------------------------------

func _home(a: Dictionary) -> Vector3:
	return HERDS[a["herd"]][1]

func _range(a: Dictionary) -> float:
	return HERDS[a["herd"]][2]

func reset() -> void:
	for a in list:
		_revive(a)

func _revive(a: Dictionary) -> void:
	if a["blood"] != null and is_instance_valid(a["blood"]):
		a["blood"].queue_free()
	a["blood"] = null
	a["eaten"] = false
	a["found"] = false
	a["state"] = "graze"
	a["fly"] = 0.0
	a["node"].rotation = Vector3.ZERO
	a["body"].material_override = fur(a["kind"])
	a["beast"].state = "graze"
	var spot := _free_spot(_home(a), _range(a))
	_put(a, spot, _rng.randf() * TAU)
	a["target"] = spot
	a["wait"] = _rng.randf_range(0.0, 4.0)

func _free_spot(c: Vector3, r: float) -> Vector3:
	for i in 12:
		var ang := _rng.randf() * TAU
		var p := c + Vector3(cos(ang), 0, sin(ang)) * _rng.randf_range(0.0, r)
		if not WORLD.in_town(p, 6.0) and not WORLD.in_river(p, 1.0) and maxf(absf(p.x), absf(p.z)) < WORLD.WIDE_EDGE - 4.0:
			return p
	return c

func _put(a: Dictionary, pos: Vector3, yaw: float) -> void:
	a["pos"] = pos
	a["yaw"] = yaw
	a["node"].position = pos
	a["node"].rotation.y = yaw

func alive(kind := "") -> int:
	var n := 0
	for a in list:
		if a["state"] != "dead" and (kind == "" or a["kind"] == kind):
			n += 1
	return n

func _night() -> bool:
	return village != null and village.phase() in ["evening", "night"]

func _process(dt: float) -> void:
	tick(dt)

func tick(dt: float) -> void:
	if hunt == null or hunt.player == null:
		return
	var here: Vector3 = hunt.player.global_position
	_t += dt
	var think := _t >= STEP
	if think:
		_t = 0.0
	for a in list:
		var d: float = (a["pos"] as Vector3).distance_to(here)
		a["node"].visible = d < VISIBLE
		if d > ACTIVE or a["state"] == "dead":
			continue
		if think:
			_decide(a, here, d)
		_step(a, dt, here)
		if a["node"].visible:
			var b: Node3D = a["beast"]
			b.far = d
			b.state = a["state"]
			b.animate(dt, a["speed"])

func _decide(a: Dictionary, here: Vector3, d: float) -> void:
	var k: Array = KINDS[a["kind"]]
	var monster: bool = hunt.player.monster
	var speed: float = Vector3(hunt.player.velocity.x, 0, hunt.player.velocity.z).length()
	# Flair : la créature se sent de plus loin quand elle court, de moins loin quand elle avance doucement.
	var nose: float = float(k[5]) * (1.25 if speed > 4.6 else (0.55 if speed < 1.5 else 0.9))
	if not monster:
		nose *= 0.35
	match a["kind"]:
		"loup":
			if monster and _night() and d < float(k[5]) and a["state"] != "flee":
				a["state"] = "hunt"
			elif a["state"] == "hunt" and (d > 45.0 or not _night()):
				a["state"] = "graze"
				a["target"] = _home(a)
		"sanglier":
			if d < 3.2 and monster and a["state"] != "charge" and a["bite"] <= 0.0:
				a["state"] = "charge"
				a["wait"] = 1.2
			elif d < nose and a["state"] == "graze":
				a["state"] = "flee"
				a["wait"] = 6.0
		"corbeau":
			if a["state"] != "fly" and d < nose:
				a["state"] = "fly"
				a["fly"] = 0.0
				a["yaw"] = atan2(-(a["pos"].x - here.x), -(a["pos"].z - here.z)) + PI + _rng.randf_range(-0.7, 0.7)
				if hunt.dread:
					hunt.dread.play_at("crow", a["pos"], -2.0)
		_:
			if d < nose and a["state"] != "flee":
				a["state"] = "flee"
				a["wait"] = 7.0
				_alarm_herd(a)
	if a["state"] == "flee":
		a["wait"] -= STEP
		if a["wait"] <= 0.0 and d > nose:
			a["state"] = "graze"
			a["target"] = _free_spot(_home(a), _range(a))

func _alarm_herd(a: Dictionary) -> void:
	## Une bête qui détale entraîne toute sa harde.
	for o in list:
		if o["herd"] == a["herd"] and o["state"] == "graze":
			o["state"] = "flee"
			o["wait"] = 6.0

func _step(a: Dictionary, dt: float, here: Vector3) -> void:
	var k: Array = KINDS[a["kind"]]
	var pos: Vector3 = a["pos"]
	var want := Vector3.ZERO
	var speed := 0.0
	a["speed"] = 7.0 if a["state"] == "fly" else 0.0
	if a["state"] != "hunt":
		a["bite"] = maxf(0.0, a["bite"] - dt)
	match a["state"]:
		"graze":
			var to: Vector3 = a["target"] - pos
			to.y = 0
			if to.length() < 0.6:
				a["wait"] -= dt
				if a["wait"] <= 0.0:
					a["target"] = _free_spot(_home(a), _range(a))
					a["wait"] = _rng.randf_range(3.0, 9.0)
			else:
				want = to.normalized()
				speed = float(k[3])
		"flee":
			var away: Vector3 = pos - here
			away.y = 0
			want = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
			# Ne pas fuir hors du monde, ni dans la ville : on longe le mur.
			var ahead := pos + want * 6.0
			if maxf(absf(ahead.x), absf(ahead.z)) > WORLD.WIDE_EDGE - 6.0 or WORLD.in_town(ahead, 4.0):
				want = Vector3(-want.z, 0, want.x)
			speed = float(k[4])
		"hunt":
			var to: Vector3 = here - pos
			to.y = 0
			a["bite"] = maxf(0.0, a["bite"] - dt)
			if to.length() > 1.6:
				want = to.normalized()
				speed = float(k[4])
			else:
				want = to.normalized()
				if a["bite"] <= 0.0:
					a["bite"] = BITE_EVERY
					a["beast"].bite()
					hunt.hurt(BITE, "%s te mord au flanc." % a["name"])
					hunt.air.effect("strike", pos)
		"charge":
			var to: Vector3 = here - pos
			to.y = 0
			want = to.normalized() if to.length() > 0.01 else Vector3.FORWARD
			speed = 7.0
			a["wait"] -= dt
			if to.length() < 1.5:
				a["beast"].bite()
				hunt.hurt(CHARGE, "Le sanglier te charge et t'éventre de ses défenses.")
				a["bite"] = CHARGE_EVERY
				a["state"] = "flee"
				a["wait"] = 5.0
			elif a["wait"] <= 0.0:
				a["bite"] = CHARGE_EVERY
				a["state"] = "flee"
				a["wait"] = 4.0
		"fly":
			a["fly"] += dt
			var up := Vector3(-sin(a["yaw"]), 0, -cos(a["yaw"]))
			pos += up * 7.0 * dt + Vector3.UP * 3.0 * dt
			a["pos"] = pos
			a["node"].position = pos
			a["node"].rotation.y = a["yaw"]
			if a["fly"] > 9.0:
				a["state"] = "graze"
				_put(a, _free_spot(_home(a) + Vector3(_rng.randf_range(-40, 40), 0, _rng.randf_range(-40, 40)), 4.0), _rng.randf() * TAU)
			return
	if speed > 0.0:
		var yaw := lerp_angle(a["yaw"], atan2(-want.x, -want.z), 1.0 - exp(-6.0 * dt))
		var next := pos + want * speed * dt
		next.x = clampf(next.x, -WORLD.WIDE_EDGE + 3.0, WORLD.WIDE_EDGE - 3.0)
		next.z = clampf(next.z, -WORLD.WIDE_EDGE + 3.0, WORLD.WIDE_EDGE - 3.0)
		_put(a, next, yaw)
		a["speed"] = speed

# --- Chasse ----------------------------------------------------------------------------------------------------

func victim(pos: Vector3, reach: float) -> Dictionary:
	var best := {}
	var bd := reach + 0.6
	for a in list:
		if a["state"] in ["dead", "fly"] or a["kind"] == "corbeau":
			continue
		var p: Vector3 = a["pos"]
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		if d < bd:
			best = a
			bd = d
	return best

func doing(a: Dictionary) -> String:
	return {"graze": "broute" if a["kind"] != "loup" else "rôde", "flee": "détale", "hunt": "te chasse", "charge": "charge"}.get(a["state"], "")

func attack(pos: Vector3, reach: float) -> Dictionary:
	## Mise à mort d'une bête : elle s'abat sur le flanc dans une gerbe de sang.
	var a := victim(pos, reach)
	if a.is_empty():
		return {}
	var to: Vector3 = pos - a["pos"]
	a["state"] = "dead"
	a["node"].visible = true
	a["node"].position.y = 0.0
	a["node"].rotation = Vector3(0, a["yaw"], PI * 0.5 * (1.0 if _rng.randf() < 0.5 else -1.0))
	a["node"].position.y = LAY[a["kind"]]
	a["beast"].die()
	var blood := Node3D.new()
	add_child(blood)
	blood.position = Vector3(a["pos"].x, 0.0, a["pos"].z)
	var pool := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	var s: float = 0.4 + float(KINDS[a["kind"]][2]) * 0.7
	disc.top_radius = s
	disc.bottom_radius = s
	disc.height = 0.012
	disc.radial_segments = 12
	disc.rings = 1
	pool.mesh = disc
	pool.material_override = GORE.mat(GORE.DARK)
	pool.position.y = 0.03
	pool.scale = Vector3(0.2, 1, 0.2)
	blood.add_child(pool)
	create_tween().tween_property(pool, "scale", Vector3(1, 1, 1.2), 3.0)
	GORE.chunks(blood, blood.position, a["id"] * 13)
	a["blood"] = blood
	GORE.burst(self, a["pos"] + Vector3.UP * 0.6, a["pos"] - pos)
	if hunt and hunt.air:
		hunt.air.effect("strike", a["pos"])
	# La harde s'enfuit.
	_alarm_herd(a)
	slain.emit(a["id"], a["kind"])
	return {"id": a["id"], "name": a["name"], "kind": a["kind"], "screamed": false}

func carcass_near(pos: Vector3) -> Dictionary:
	for a in list:
		if a["state"] == "dead" and not a["eaten"] and Vector2(a["pos"].x - pos.x, a["pos"].z - pos.z).length() < 2.4:
			return a
	return {}

func food(a: Dictionary) -> Array:
	return [float(KINDS[a["kind"]][6]), float(KINDS[a["kind"]][7])]

func dawn() -> void:
	## Au matin, la forêt se repeuple : les carcasses disparaissent, les bêtes reviennent.
	for a in list:
		if a["state"] == "dead":
			_revive(a)
