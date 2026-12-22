extends Node3D
## Chasse libre (Claude Inter) : les habitants des 16 maisons de Val-des-Cendres.
## Routine jour / soir / nuit, portes, lampes, perception (vue + ouïe), frayeur, mise à mort, alerte.
## Aucune interface ici : hunt.gd lit l'état et affiche.

signal alarm(id: int, pos: Vector3)    # un habitant a vu la créature et crie
signal killed(id: int)
signal changed
signal discovered(id: int, body: int)   # un habitant tombe sur un corps encore caché et donne l'alerte

const WORLD = preload("res://world.gd")
const Avatar = preload("res://models.gd")
const GORE = preload("res://hunt/gore.gd")
## Vie des chaumières (Claude Inter, HUNT-001) : [position locale, cap local, activité affichée].
const HOME_SPOTS = [[Vector3(2.5, 0, -0.75), 0.0, "range la vaisselle"], [Vector3(1.15, 0, -2.0), -PI * 0.5, "mange un morceau"],
	[Vector3(-2.6, 0, 3.35), PI, "regarde dehors"], [Vector3(2.6, 0, 3.35), PI, "regarde dehors"],
	[Vector3(0.2, 0, 1.2), 2.4, "fait les cent pas"], [Vector3(-1.3, 0, -0.55), PI * 0.5, "prépare son lit"],
	[Vector3(0.0, 0, 3.0), PI, "vérifie la porte"]]
## Geste de l'habitant pour chaque occupation (animations de kit/human).
const ACTS = {"range la vaisselle": "shelf", "mange un morceau": "stir", "prépare son lit": "wash", "vérifie la porte": "look",
	"regarde dehors": "look", "guette par la fenêtre": "look", "cherche d'où vient le bruit": "look", "se terre au fond de la pièce": "cower"}
const HUB = Vector3(0.3, 0, 0.6)
const FOLK_WALK = 1.2
const FOLK_RUN = 3.3
## Refuge de Sainte-Cendre : on y court quand la créature est dans la maison ou tout près.
const CHURCH_DOOR = Vector3(0, 0, -38.5)
const CHURCH_SPOTS = [Vector3(-1.6, 0, -44.5), Vector3(1.6, 0, -44.5), Vector3(-1.0, 0, -46.5), Vector3(1.0, 0, -46.5), Vector3(0, 0, -45.5)]
## Habitants par maison (28 au total), dans l'ordre de WORLD.NAMES.
const HOUSE_SIZES = [2, 2, 1, 2, 2, 2, 1, 2, 2, 1, 2, 2, 2, 1, 2, 2]
const FIRST = ["Agathe", "Bastien", "Céleste", "Damien", "Edmée", "Firmin", "Gisèle", "Honoré",
	"Irène", "Jules", "Lise", "Marius", "Ninon", "Octave", "Paule", "Quentin", "Rosalie", "Sylvain",
	"Thérèse", "Ulysse", "Victorine", "Aimé", "Blanche", "Cyprien", "Delphine", "Eugène", "Fanny", "Gaspard"]
## Repères locaux d'une maison (avant = +Z, porte en z = 4).
const BED_Z = [-2.1, 1.0]
## [position locale, cap local] ; les modèles regardent vers -Z (cap 0), PI = vers la porte.
const SPOTS = [[Vector3(2.5, 0, -0.75), 0.0], [Vector3(1.15, 0, -2.0), -PI * 0.5]]
const WINDOW_SPOTS = [[Vector3(-2.6, 0, 3.35), PI], [Vector3(2.6, 0, 3.35), PI]]
const OUT_SPOTS = [Vector3(-1.7, 0, 6.3), Vector3(1.7, 0, 6.6)]
const HINGE = Vector3(-0.65, 0, 4.0)
const DOOR_OPEN = 1.7
const EYE = 1.55
const REACH = 1.9            # portée de l'attaque par défaut
var reach := REACH           # selon la créature choisie (hunt.gd)
const COWER_TIME = 14.0
const STEP = 0.15            # pas de la perception

var player: Node3D
var manor: Node3D            # hunt/manor.gd, maison 16 (facultatif : sans lui, 16 maisons et 28 habitants)
var air: Node3D
var alert := 0.0             # 0..100, tenu par hunt.gd
var residents: Array = []    # voir _resident()
var doors: Array = []        # [{pivot, body, open, locked, broken, angle}]
var lamps: Array = []        # OmniLight3D par maison
var glows: Array = []        # lueur chaude derrière les deux vitres, visible de loin quand la lampe brûle
var frames: Array = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _blood: StandardMaterial3D
## Veilleurs à lanterne (hunt/watch.gd), créés par hunt.gd ; facultatifs.
var watch: Node3D
## Chasseurs de l'Ordre (hunt/hunters.gd), créés par hunt.gd ; facultatifs. Même forme que les veilleurs.
var hunters: Node3D
## Autres groupes d'humains (v9 : citadins et gardes de Saint-Gral, hunt/town.gd). Même interface que les
## chasseurs : list, tick, alarm, attack, victim, doing, watched, role, key, serialize, restore, reset.
var groups: Array = []
## Corps que la créature traîne (dictionnaire d'habitant ou de veilleur), sinon {}.
var carried: Dictionary = {}
## Secondes pendant lesquelles les pattes de la créature laissent des empreintes de sang.
var bloody_steps := 0.0
var _marks: Array = []
var _last_mark := Vector3.INF
var _left := false

func _ready() -> void:
	_rng.seed = 4417
	frames = WORLD.house_frames()
	var sizes: Array = HOUSE_SIZES.duplicate()
	if manor:
		manor.village = self
		frames.append(manor.FRAME)
		sizes.append(manor.FAMILY.size())
	_blood = StandardMaterial3D.new()
	_blood.albedo_color = Color("4a0505")
	_blood.roughness = 0.25
	_blood.metallic_specular = 0.7
	var door_mat := StandardMaterial3D.new()
	door_mat.albedo_color = Color("3b2a26")
	door_mat.roughness = 0.9
	var warm := StandardMaterial3D.new()
	warm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	warm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	warm.albedo_color = Color(1.0, 0.74, 0.40, 0.72)
	warm.disable_fog = true   # sinon la brume du soir avale la lueur dès 10 m
	# De près, la lueur s'efface pour laisser voir les habitants derrière la vitre.
	warm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	warm.distance_fade_min_distance = 3.5
	warm.distance_fade_max_distance = 9.0
	warm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var id := 0
	for h in frames.size():
		_door(h, door_mat)
		var lamp := OmniLight3D.new()
		lamp.transform = frames[h] * Transform3D(Basis.IDENTITY, Vector3(0.8, 2.4, -1.0))
		lamp.light_color = Color("ffbf73")
		lamp.light_energy = 1.4
		lamp.omni_range = 5.5
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 30
		lamp.distance_fade_length = 12
		add_child(lamp)
		lamps.append(lamp)
		if manor and h == frames.size() - 1:
			glows.append(manor.glow)
			for k in sizes[h]:
				residents.append(_resident(id, h, k))
				id += 1
			continue
		var glow := Node3D.new()
		for side in [-1, 1]:
			var q := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(WORLD.WIN_W - 0.04, WORLD.WIN_H - 0.04)
			q.mesh = quad
			q.material_override = warm
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			q.transform = frames[h] * Transform3D(Basis.IDENTITY, Vector3(side * 2.6, 1.85, 3.86))
			glow.add_child(q)
		add_child(glow)
		glows.append(glow)
		for k in sizes[h]:
			residents.append(_resident(id, h, k))
			id += 1
	update_routine(true)

func _resident(id: int, h: int, k: int) -> Dictionary:
	var m = Avatar.new()
	m.variant = id + 1
	m.role = manor.FAMILY[k] if is_manor(h) else ("f" if id % 2 == 0 else "m")
	add_child(m)
	var r := {"id": id, "name": FIRST[id] if id < FIRST.size() else "", "house": h, "slot": k, "model": m, "state": "home",
		"fear": 0.0, "sus": 0.0, "cower": 0.0, "insomniac": false, "found": false,
		"pos": Vector3.ZERO, "yaw": 0.0, "blood": null, "path": [], "speed": FOLK_WALK, "wait": 0.0, "act": "",
		"fled": false, "carried": false}
	if is_manor(h):
		r["manor"] = true
		r["name"] = manor.FAMILY[k]
		r["lp"] = null
	return r

func is_manor(h: int) -> bool:
	return manor != null and h == WORLD.NAMES.size()

func house_name(h: int) -> String:
	return manor.NAME if is_manor(h) else WORLD.NAMES[h]

func _door(h: int, mat: Material) -> void:
	var pivot := Node3D.new()
	pivot.transform = frames[h] * Transform3D(Basis.IDENTITY, HINGE)
	add_child(pivot)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(WORLD.DOOR_W, WORLD.DOOR_H, 0.07)
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = Vector3(WORLD.DOOR_W * 0.5, WORLD.DOOR_H * 0.5, 0)
	pivot.add_child(mesh)
	var knob := MeshInstance3D.new()
	var kb := BoxMesh.new()
	kb.size = Vector3(0.07, 0.07, 0.14)
	knob.mesh = kb
	knob.position = Vector3(WORLD.DOOR_W - 0.14, 1.05, 0)
	pivot.add_child(knob)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	col.position = mesh.position
	body.add_child(col)
	pivot.add_child(body)
	doors.append({"pivot": pivot, "col": col, "open": false, "locked": false, "broken": false, "angle": 0.0, "base": pivot.rotation.y})

# --- Horloge -----------------------------------------------------------------

static func phase_of(clock: float) -> String:
	## 0 = 18 h ; 10 s = 1 h. Soir 18 h-21 h 36, nuit jusqu'à 4 h 48, aube jusqu'à 6 h, puis jour.
	var c := fposmod(clock, 240.0)
	if c < 36.0: return "evening"
	if c < 108.0: return "night"
	if c < 120.0: return "dawn"
	return "day"

func phase() -> String:
	return phase_of(air.clock if air else 0.0)

func update_routine(force := false) -> void:
	## Place chaque habitant selon l'heure, sauf s'il est mort, alerté ou paralysé.
	var ph := phase()
	for r in residents:
		if r["state"] == "dead":
			if force:
				_lay_dead(r)
			continue
		if r["state"] in ["alert", "cower"] and not force:
			continue
		var want := "home"
		if ph == "night":
			want = "home" if r["insomniac"] else "sleep"
		elif ph == "day":
			want = "home" if r.has("manor") else "out"
		if r["state"] != want or force:
			r["state"] = want
			r["sus"] = 0.0
		_place(r)
	for h in frames.size():
		var d: Dictionary = doors[h]
		if d["broken"]:
			d["open"] = true
		elif ph == "day":
			d["open"] = true
			d["locked"] = false
		elif not _house_alerted(h):
			d["open"] = false
			d["locked"] = alert >= 30.0
	_lamps()

func _place(r: Dictionary) -> void:
	if r.has("manor"):
		manor.place(r)
		return
	var f: Transform3D = frames[r["house"]]
	var k: int = r["slot"]
	var m: Node3D = r["model"]
	match r["state"]:
		"sleep":
			var feet := Vector3(-2.55, 0.90, BED_Z[k] + 0.85)
			m.pose = "sleep"
			m.transform = f * Transform3D(Basis.IDENTITY, feet)
		"out":
			r["path"] = []
			r["fled"] = false
			_stand(r, f * OUT_SPOTS[k], f.basis.get_euler().y + PI)
		"alert":
			# Déjà en fuite ou à l'abri : on ne le replace pas d'un coup.
			if r["path"].is_empty() and not r["fled"]:
				_hide(r)
		_:
			r["path"] = []
			r["fled"] = false
			var spot: Array = WINDOW_SPOTS[k] if r["insomniac"] and phase() == "night" else SPOTS[k]
			_stand(r, f * (spot[0] as Vector3), f.basis.get_euler().y + float(spot[1]))
			r["act"] = ""
			r["wait"] = _rng.randf_range(3.0, 14.0)
	r["pos"] = m.global_position if m.is_inside_tree() else m.position

func _stand(r: Dictionary, pos: Vector3, yaw: float) -> void:
	var m: Node3D = r["model"]
	m.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	if m.pose != "auto":
		m.pose = "auto"
	var act: String = ACTS.get(r["act"], "") if (r["path"] as Array).is_empty() else ""
	if m.act != act:
		m.act = act
	r["yaw"] = yaw
	r["pos"] = pos

# --- Vie des chaumières : marcher, enquêter, se cacher, fuir à l'église ---------------------

func _walk(r: Dictionary, pts: Array, speed: float, end_yaw: float, act: String, wait: float) -> void:
	r["path"] = pts
	r["speed"] = speed
	r["end_yaw"] = end_yaw
	r["act"] = act
	r["wait"] = wait

func _walk_home(r: Dictionary, spot: Array, speed := FOLK_WALK, wait := -1.0) -> void:
	## Va à un repère de sa maison en passant par le milieu de la pièce (évite lits et table).
	var f: Transform3D = frames[r["house"]]
	var pts := []
	var target: Vector3 = f * (spot[0] as Vector3)
	if (r["pos"] as Vector3).distance_to(target) > 1.2:
		pts.append(f * HUB)
	pts.append(target)
	_walk(r, pts, speed, f.basis.get_euler().y + float(spot[1]), spot[2], _rng.randf_range(6.0, 16.0) if wait < 0.0 else wait)

func _hide(r: Dictionary) -> void:
	## Alerté, créature dehors : on recule au fond de la pièce, loin des fenêtres, et on tremble.
	_walk_home(r, [Vector3(-0.6, 0, -2.9 if r["slot"] == 0 else -2.4), 0.0, "se terre au fond de la pièce"], FOLK_RUN, 9999.0)

func _flee(r: Dictionary) -> void:
	## La créature est dans la maison ou à deux pas : on sort en courant et on file à l'église.
	var h: int = r["house"]
	var f: Transform3D = frames[h]
	var out: Vector3 = f * Vector3(0, 0, 6.5)
	var lane := Vector3(0, 0, out.z) if absf(out.x) < absf(out.z) else Vector3(out.x, 0, 0)
	var pts := [f * HUB, f * Vector3(0, 0, 3.2), out, lane]
	if absf(lane.z) < 0.5:
		pts.append(Vector3.ZERO)
	pts.append(CHURCH_DOOR)
	pts.append(CHURCH_SPOTS[r["id"] % CHURCH_SPOTS.size()])
	doors[h]["open"] = true
	doors[h]["locked"] = false
	r["fled"] = true
	_walk(r, pts, FOLK_RUN, 0.0, "fuit vers l'église", 9999.0)

func _folk(r: Dictionary, dt: float) -> void:
	## Pas d'un habitant de chaumière : suit son chemin, puis choisit une autre occupation.
	if not r["state"] in ["home", "alert", "out"] or r["carried"]:
		return
	var path: Array = r["path"]
	if path.is_empty():
		r["wait"] -= dt
		if r["wait"] <= 0.0:
			if r["state"] == "home":
				var spot: Array = HOME_SPOTS[_rng.randi() % HOME_SPOTS.size()]
				if phase() == "night":
					spot = HOME_SPOTS[[2, 3, 4, 6][_rng.randi() % 4]]
				_walk_home(r, spot)
			elif r["state"] == "out":
				var f: Transform3D = frames[r["house"]]
				var k := _rng.randi() % 3
				var p: Vector3 = f * (OUT_SPOTS[k] if k < 2 else Vector3(_rng.randf_range(-2.5, 2.5), 0, 8.2))
				_walk(r, [p], FOLK_WALK, f.basis.get_euler().y + PI, "prend l'air", _rng.randf_range(5.0, 14.0))
		return
	var pos: Vector3 = r["pos"]
	var target: Vector3 = path[0]
	var d := target - pos
	d.y = 0.0
	var step: float = r["speed"] * dt
	var yaw: float = r["yaw"]
	if d.length() <= step:
		pos = Vector3(target.x, pos.y, target.z)
		path.pop_front()
		if path.is_empty():
			yaw = r.get("end_yaw", yaw)
	else:
		pos += d / d.length() * step
		yaw = lerp_angle(yaw, atan2(-d.x, -d.z), 1.0 - exp(-10.0 * dt))
	_stand(r, pos, yaw)

func investigate(r: Dictionary, at: Vector3) -> void:
	## Un bruit : on va voir. Dans la maison, vers le bruit ; dehors, à la fenêtre la plus proche.
	if r["state"] != "home" or r["carried"]:
		return
	if r.has("manor"):
		manor.investigate(r, at)
		return
	var f: Transform3D = frames[r["house"]]
	var l := f.affine_inverse() * at
	if absf(l.x) < 3.7 and absf(l.z) < 3.7:
		var to := Vector3(clampf(l.x, -1.0, 3.2), 0, clampf(l.z, -0.4, 3.0))
		_walk_home(r, [to, atan2(-(l.x - to.x), -(l.z - to.z)), "cherche d'où vient le bruit"], FOLK_WALK * 1.3, 6.0)
	else:
		var side := -1.0 if l.x < 0.0 else 1.0
		_walk_home(r, [Vector3(side * 2.6, 0, 3.35), PI, "guette par la fenêtre"], FOLK_WALK * 1.3, 8.0)

func _lay_dead(r: Dictionary) -> void:
	var m: Node3D = r["model"]
	# Allongé : pieds à r.pos, tête vers l'avant (cap r.yaw). Au-dessus du sol = dans son lit, il garde la pose du sommeil.
	var level: float = manor.level_of(r["pos"].y) if manor else 0.0
	var turned: bool = m.is_inside_tree() and (-m.global_basis.z).dot(Basis(Vector3.UP, r["yaw"]) * Vector3.FORWARD) > 0.2
	r["from_behind"] = turned
	m.transform = Transform3D(Basis(Vector3.UP, r["yaw"]), r["pos"])
	m.pose = "bed" if r["pos"].y - level > 0.35 else "dead"
	m.fright = 0.0
	m.bloody(1.0)
	m.set_process(false)

func _house_alerted(h: int) -> bool:
	for r in residents:
		if r["house"] == h and r["state"] == "alert":
			return true
	return false

func _lamps() -> void:
	var ph := phase()
	for h in frames.size():
		var lit := false
		for r in residents:
			if r["house"] == h and r["state"] in ["home", "alert", "cower"] and not (ph == "night" and r["state"] == "home" and r["insomniac"]):
				lit = true
		lamps[h].visible = lit and ph != "day"
		glows[h].visible = lamps[h].visible
	if manor:
		manor.set_lit(lamps[frames.size() - 1].visible)

# --- Boucle ------------------------------------------------------------------

func _process(dt: float) -> void:
	if player == null:
		return
	Avatar.Human.focus = player
	_t += dt
	for d in doors:
		var target := DOOR_OPEN if d["open"] else 0.0
		d["angle"] = move_toward(d["angle"], target, dt * 3.2)
		d["pivot"].rotation.y = d["base"] + d["angle"]
		d["col"].disabled = d["angle"] > 0.25
	for r in residents:
		if r["state"] == "cower":
			r["cower"] -= dt
			r["model"].fright = 1.0
			if r["cower"] <= 0.0:
				r["state"] = "alert"
				r["model"].fright = 0.4
				_lamps()
		elif r["state"] != "dead":
			r["fear"] = maxf(0.0, r["fear"] - dt * 0.8)
			r["model"].fright = r["fear"] * 0.01
		if r.has("manor"):
			manor.tick(r, dt)
		else:
			_folk(r, dt)
		if r["carried"]:
			_carry_step(r)
	if watch:
		watch.tick(dt)
	if hunters:
		hunters.tick(dt)
	for g in groups:
		g.tick(dt)
	_trail(dt)
	while _t >= STEP:
		_t -= STEP
		perceive(STEP)

func perceive(step: float) -> void:
	## Vue : cône de 120°, ligne de vue dégagée, portée selon la lumière. Le soupçon monte, puis l'habitant crie.
	for r in residents:
		if not r["state"] in ["home", "alert", "out"]:
			continue
		var head: Vector3 = r["pos"] + Vector3.UP * EYE
		var target: Vector3 = player.global_position + Vector3.UP * 1.0
		var d := head.distance_to(target)
		var seen := false
		if d < sight_range(r) and threatening(r):
			var to := target - head
			var face := Vector3(-sin(r["yaw"]), 0, -cos(r["yaw"]))
			var flat := Vector3(to.x, 0, to.z).normalized()
			if d < 1.6 or face.dot(flat) > cos(deg_to_rad(60)):
				seen = line_of_sight(head, target)
		if seen:
			var fast: bool = Vector3(player.velocity.x, 0, player.velocity.z).length() > 3.0
			r["sus"] += step * (1.8 if d < 4.0 else 0.85) * (1.4 if fast else 1.0) * (1.6 if r["state"] == "alert" else 1.0)
			if r["sus"] >= 1.0:
				scream(r)
			elif r["state"] == "alert" and not r.has("manor") and not r["fled"] and d < 7.0:
				_flee(r)
		else:
			r["sus"] = maxf(0.0, r["sus"] - step * 0.3)
			_spot_bodies(r, head)

func _spot_bodies(r: Dictionary, head: Vector3) -> void:
	## Logique (Claude Inter) : un corps laissé en vue finit par être trouvé. Le témoin hurle, la maison s'éveille.
	if r["state"] == "alert" and r.has("manor") and not r["path"].is_empty():
		return
	var o := seen_body(r, head, sight_range(r) * 0.8)
	if not o.is_empty():
		o["found"] = true
		scream(r)
		discovered.emit(r["id"], o["id"])

func seen_body(r: Dictionary, head: Vector3, sight: float) -> Dictionary:
	## Premier corps encore caché visible depuis head (cône de 120°, ligne de vue dégagée).
	var face := Vector3(-sin(r["yaw"]), 0, -cos(r["yaw"]))
	for o in bodies():
		if o["found"] or o["carried"] or o == r:
			continue
		var spot: Vector3 = o["pos"] + Vector3.UP * 0.35
		var d := head.distance_to(spot)
		if d > sight or absf(spot.y - head.y) > 2.6:
			continue
		var flat := Vector3(spot.x - head.x, 0, spot.z - head.z).normalized()
		if (d < 1.6 or face.dot(flat) > cos(deg_to_rad(60))) and line_of_sight(head, spot):
			return o
	return {}

func sight_range(r: Dictionary) -> float:
	if phase() == "day":
		return 18.0
	return 9.5 if lamps[r["house"]].visible and r["state"] != "out" else 5.0

func threatening(r: Dictionary) -> bool:
	## La créature est toujours une menace ; un humain la nuit n'inquiète que chez soi.
	if player.monster:
		return true
	if phase() == "day":
		return false
	return inside(player.global_position) == r["house"]

func line_of_sight(a: Vector3, b: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)  # les vitres (couche 4) laissent passer le regard
	q.exclude = [player.get_rid()] if player is CollisionObject3D else []
	return space.intersect_ray(q).is_empty()

func scream(r: Dictionary) -> void:
	if r["state"] == "dead":
		return
	r["state"] = "alert"
	r["sus"] = 0.0
	r["fear"] = 100.0
	if air:
		air.effect("scream", r["pos"])
	alarm.emit(r["id"], r["pos"])
	if watch:
		watch.raise_search(r["pos"])
	if hunters:
		hunters.alarm(r["pos"])
	for g in groups:
		g.alarm(r["pos"])
	if r.has("manor"):
		manor.place(r)
	else:
		_react(r)
	# Toute la maisonnée et les voisins proches se réveillent, allument et verrouillent.
	for o in residents:
		if o["state"] in ["dead", "alert"] or o == r:
			continue
		if o["house"] == r["house"] or o["pos"].distance_to(r["pos"]) < 16.0:
			o["state"] = "alert"
			o["fear"] = maxf(o["fear"], 60.0)
			if o.has("manor"):
				_place(o)
			else:
				_react(o)
	for h in frames.size():
		if _house_alerted(h) and not doors[h]["broken"] and phase() != "day" and not _house_fled(h):
			doors[h]["open"] = false
			doors[h]["locked"] = true
	_lamps()
	changed.emit()

func _house_fled(h: int) -> bool:
	## Quelqu'un a fui cette maison : la porte reste ouverte derrière lui.
	for r in residents:
		if r["house"] == h and r["fled"] and r["state"] != "dead":
			return true
	return false

func _react(r: Dictionary) -> void:
	## Alerté : fuir si la créature est dans la maison ou tout près, sinon se terrer.
	if r["fled"] or r["state"] != "alert":
		return
	var near: bool = player != null and (inside(player.global_position) == r["house"] or player.global_position.distance_to(r["pos"]) < 6.0)
	if near:
		_flee(r)
	else:
		_hide(r)

func noise(pos: Vector3, radius: float) -> int:
	## Bruit de la créature : réveille les dormeurs à portée, attire le regard des autres.
	var woke := 0
	for r in residents:
		if r["state"] == "dead" or r["pos"].distance_to(pos) > radius:
			continue
		if r["state"] == "sleep":
			r["state"] = "home"
			r["insomniac"] = true
			_place(r)
			woke += 1
		if r["state"] in ["home", "alert", "out"]:
			var to: Vector3 = pos - r["pos"]
			if r.has("manor"):
				manor.look(r, atan2(-to.x, -to.z))
			elif r["path"].is_empty():
				_stand(r, r["pos"], atan2(-to.x, -to.z))
			r["sus"] = minf(0.9, r["sus"] + 0.25)
			# IA : au deuxième bruit (ou à un gros bruit), on va voir ce qui se passe.
			if r["state"] == "home" and (r["sus"] >= 0.45 or radius >= 6.0):
				investigate(r, pos)
	if woke:
		_lamps()
		changed.emit()
	return woke

# --- Actions du joueur -------------------------------------------------------

func inside(pos: Vector3) -> int:
	for h in frames.size():
		var l: Vector3 = frames[h].affine_inverse() * pos
		if is_manor(h):
			if manor.inside_local(l):
				return h
		elif absf(l.x) < 3.9 and absf(l.z) < 3.95:
			return h
	return -1

func door_near(pos: Vector3) -> int:
	for h in frames.size():
		var c: Vector3 = frames[h] * Vector3(0, 0, 4.0)
		if Vector2(c.x - pos.x, c.z - pos.z).length() < 2.1:
			return h
	return -1

func use_door(pos: Vector3, monster: bool) -> String:
	var h := door_near(pos)
	if h < 0:
		return ""
	var d: Dictionary = doors[h]
	if d["broken"]:
		return "La porte est enfoncée."
	if d["locked"] and not d["open"]:
		if not monster:
			return "La porte est verrouillée."
		d["broken"] = true
		d["open"] = true
		d["locked"] = false
		if air:
			air.effect("strike", frames[h] * Vector3(0, 1.2, 4.0))
		noise(frames[h] * Vector3(0, 1, 4.0), 11.0)
		changed.emit()
		return "Tu enfonces la porte. Tout le quartier l'a entendu."
	d["open"] = not d["open"]
	if air:
		air.effect("creak", frames[h] * Vector3(0, 1.2, 4.0))
	# Une porte qui grince peut réveiller la maison.
	for r in residents:
		if r["house"] == h and r["state"] == "sleep" and _rng.randf() < 0.15:
			noise(r["pos"], 0.5)
	return "Porte ouverte." if d["open"] else "Porte refermée."

func scare(pos: Vector3, radius := 7.0) -> Array:
	## Murmure à travers les murs : la peur monte ; au-delà de 60, l'habitant se fige, terrorisé.
	var hit := []
	for r in residents:
		if r["state"] == "dead" or r["pos"].distance_to(pos) > radius:
			continue
		r["fear"] = minf(100.0, r["fear"] + 45.0)
		if r["state"] == "sleep":
			r["state"] = "home"
			r["insomniac"] = true
			_place(r)
		if r["fear"] >= 60.0:
			r["state"] = "cower"
			r["cower"] = COWER_TIME
			r["sus"] = 0.0
		hit.append(r["id"])
	_lamps()
	if not hit.is_empty():
		changed.emit()
	return hit

func victim_near(pos: Vector3) -> int:
	var best := -1
	var best_d := reach
	for r in residents:
		if r["state"] == "dead":
			continue
		var p: Vector3 = r["model"].global_position if r["model"].is_inside_tree() else r["pos"]
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		if absf(p.y - pos.y) < 1.6 and d < best_d:
			best = r["id"]
			best_d = d
	return best

func attack(pos: Vector3) -> Dictionary:
	## Mise à mort. Un habitant éveillé qui fait face à la créature a le temps de crier.
	var id := victim_near(pos)
	if id < 0:
		var hit: Dictionary = watch.attack(pos) if watch else {}
		if hit.is_empty() and hunters:
			hit = hunters.attack(pos)
		for g in groups:
			if hit.is_empty():
				hit = g.attack(pos)
		return hit
	var r: Dictionary = residents[id]
	var to := pos - (r["pos"] as Vector3)
	var face := Vector3(-sin(r["yaw"]), 0, -cos(r["yaw"]))
	var screamed: bool = r["state"] in ["home", "alert", "out"] and face.dot(Vector3(to.x, 0, to.z).normalized()) > 0.2
	if screamed:
		scream(r)
	var was: Vector3 = r["pos"]
	var in_bed: bool = r["state"] == "sleep"
	# Tué dans son lit : le corps reste sur le matelas, la tête sur l'oreiller ; sinon il tombe au sol.
	if r.has("manor"):
		var lay: Array = manor.corpse(r, in_bed)
		r["pos"] = lay[0]
		r["yaw"] = lay[1] if in_bed else atan2(-to.x, -to.z) + PI + _rng.randf_range(-0.5, 0.5)
		r["model"].sitting = 0.0
	elif in_bed:
		r["yaw"] = frames[r["house"]].basis.get_euler().y
		r["pos"] = Vector3(was.x, 0.88, was.z)
	else:
		r["yaw"] = atan2(-to.x, -to.z) + PI + _rng.randf_range(-0.5, 0.5)
		r["pos"] = Vector3(was.x, 0.0, was.z)
	r["state"] = "dead"
	r["fear"] = 0.0
	r["sus"] = 0.0
	_lay_dead(r)
	_bleed(r, true)
	GORE.burst(self, r["pos"] + Vector3.UP * 0.9, r["pos"] - pos)
	bloody_steps = 25.0
	r["path"] = []
	if air:
		air.effect("strike", r["pos"])
	# Les autres dormeurs de la maison peuvent entendre.
	for o in residents:
		if o["house"] == r["house"] and o["state"] == "sleep" and _rng.randf() < 0.4:
			noise(o["pos"], 0.5)
	_lamps()
	killed.emit(id)
	changed.emit()
	return {"id": id, "name": r["name"], "screamed": screamed}

func _bleed(r: Dictionary, fresh: bool) -> void:
	## Mare de sang sous le corps et éclaboussures autour (violence graphique voulue par Julien).
	if r["blood"] != null and is_instance_valid(r["blood"]):
		r["blood"].queue_free()
	var root := Node3D.new()
	root.position = Vector3(r["pos"].x, 0.0, r["pos"].z)
	var lift: float = r["pos"].y
	# Sol de l'étage du corps : cave, rez-de-chaussée, étage ou grenier du manoir.
	var ground: float = manor.level_of(lift) if manor else 0.0
	add_child(root)
	if fresh:
		r["model"].fall(r.get("from_behind", false))
	var pool := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.05
	disc.bottom_radius = 1.05
	disc.height = 0.012
	disc.radial_segments = 14
	disc.rings = 1
	pool.mesh = disc
	pool.material_override = _blood
	pool.position = Vector3(0, lift + 0.035, 0)
	pool.scale = Vector3(0.15, 1, 0.15) if fresh else Vector3.ONE
	root.add_child(pool)
	if fresh:
		var t := create_tween()
		t.tween_property(pool, "scale", Vector3(1.0, 1, 1.25), 3.5).set_ease(Tween.EASE_OUT)
	var spray := RandomNumberGenerator.new()
	spray.seed = 900 + r["id"]
	for i in 7:
		var drop := MeshInstance3D.new()
		var q := CylinderMesh.new()
		var s := spray.randf_range(0.06, 0.2)
		q.top_radius = s
		q.bottom_radius = s
		q.height = 0.01
		q.radial_segments = 7
		q.rings = 1
		drop.mesh = q
		drop.material_override = _blood
		var a := spray.randf() * TAU
		var dist := spray.randf_range(0.9, 1.9)
		drop.position = Vector3(cos(a) * dist, ground + 0.03, sin(a) * dist)
		root.add_child(drop)
	r["blood"] = root
	GORE.chunks(root, Vector3(r["pos"].x, ground, r["pos"].z), 1300 + r["id"])
	# Éclaboussures sur les murs : un instant plus tard, quand les collisions du monde sont prêtes.
	var at := Vector3(r["pos"].x, ground, r["pos"].z)
	var salt: int = 1700 + r["id"]
	var ref: WeakRef = weakref(root)
	var skip: Array = [player.get_rid()] if player is CollisionObject3D else []
	get_tree().create_timer(0.15).timeout.connect(func():
		var node: Object = ref.get_ref()
		if node != null and node.is_inside_tree():
			GORE.walls(node, at, salt, skip))

func dawn() -> Array:
	## Au lever du jour, les corps encore cachés sont découverts. Renvoie leurs identifiants.
	var found := []
	for r in residents:
		if r["state"] == "dead" and not r["found"]:
			if hidden_spot(r["pos"]):
				continue
			r["found"] = true
			found.append(r["id"])
		elif r["state"] in ["alert", "cower"]:
			r["state"] = "home"
		r["insomniac"] = false
	for r in residents:
		if r["state"] != "dead":
			r["insomniac"] = _rng.randf() < 0.1 + alert * 0.006
	update_routine(true)
	if not found.is_empty():
		changed.emit()
	return found

# --- Corps : traîner, cacher, traces --------------------------------------------------------

func name_of(id: int) -> String:
	if id >= 0 and id < residents.size():
		return residents[id]["name"]
	for g in [watch, hunters] + groups:
		if g:
			for w in g.list:
				if w["id"] == id:
					return w["name"]
	return "?"

func bodies() -> Array:
	var out := []
	for r in residents:
		if r["state"] == "dead":
			out.append(r)
	for g in [watch, hunters] + groups:
		if g:
			for w in g.list:
				if w["state"] == "dead":
					out.append(w)
	return out

func body_near(pos: Vector3) -> Dictionary:
	var best := {}
	var bd := 1.9
	for r in bodies():
		if r["carried"]:
			continue
		var p: Vector3 = r["pos"]
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		if d < bd and absf(p.y - pos.y) < 1.7:
			best = r
			bd = d
	return best

func carry(r: Dictionary) -> void:
	## La créature saisit le corps dans sa gueule ; il pend sous elle et goutte.
	if r.is_empty() or r["state"] != "dead":
		return
	carried = r
	r["carried"] = true

func drop() -> Dictionary:
	## Pose le corps devant la créature, sur le sol le plus proche sous elle.
	if carried.is_empty():
		return {}
	var r := carried
	carried = {}
	r["carried"] = false
	var fwd: Vector3 = -player.model.global_transform.basis.z
	fwd.y = 0.0
	var at: Vector3 = player.global_position + (fwd.normalized() * 0.7 if fwd.length() > 0.01 else Vector3.ZERO)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at + Vector3.DOWN * 4.0, 1)
	q.exclude = [player.get_rid()] if player is CollisionObject3D else []
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	r["pos"] = Vector3(at.x, hit.position.y if not hit.is_empty() else player.global_position.y, at.z)
	r["yaw"] = player.model.global_rotation.y + PI * 0.5
	_lay_dead(r)
	changed.emit()
	return r

func _carry_step(r: Dictionary) -> void:
	var t: Transform3D = player.model.global_transform
	var hold := t * Vector3(0, 0.55, -0.85)
	var m: Node3D = r["model"]
	m.pose = "carried"
	m.global_transform = Transform3D(t.basis.orthonormalized(), hold)
	r["pos"] = Vector3(hold.x, player.global_position.y, hold.z)

static func hidden_spot(pos: Vector3) -> bool:
	## Un corps caché (cave du manoir, ou dans les bois derrière les maisons) n'est pas découvert à l'aube.
	if pos.y < -1.0:
		return true
	if absf(pos.x) < 6.0 or absf(pos.z) < 6.0:
		return false
	if pos.distance_to(Vector3(0, 0, -45)) < 10.0:
		return false
	for f in WORLD.house_frames():
		if (f.origin as Vector3).distance_to(Vector3(pos.x, 0, pos.z)) < 9.0:
			return false
	return pos.distance_to(Vector3(0, 0, 44)) > 13.0

func _trail(dt: float) -> void:
	## Empreintes de sang après une mise à mort, gouttes quand on traîne un corps.
	bloody_steps = maxf(0.0, bloody_steps - dt)
	if player == null or (bloody_steps <= 0.0 and carried.is_empty()):
		_last_mark = Vector3.INF
		return
	var at: Vector3 = player.global_position
	if _last_mark != Vector3.INF and at.distance_to(_last_mark) < (0.75 if carried.is_empty() else 1.1):
		return
	if player is CharacterBody3D and not player.is_on_floor():
		return
	_last_mark = at
	var mark: Node3D
	if carried.is_empty():
		_left = not _left
		mark = GORE.footprint(self, at, player.model.global_rotation.y, _left, clampf(bloody_steps / 25.0, 0.2, 1.0))
	else:
		mark = MeshInstance3D.new()
		var disc := CylinderMesh.new()
		var rr := _rng.randf_range(0.08, 0.2)
		disc.top_radius = rr
		disc.bottom_radius = rr
		disc.height = 0.006
		disc.radial_segments = 8
		disc.rings = 1
		mark.mesh = disc
		mark.material_override = _blood
		add_child(mark)
		mark.global_position = at + Vector3(_rng.randf_range(-0.2, 0.2), 0.025, _rng.randf_range(-0.2, 0.2))
	_marks.append(mark)
	if _marks.size() > 90:
		_marks.pop_front().queue_free()

func alive() -> int:
	var n := 0
	for r in residents:
		if r["state"] != "dead":
			n += 1
	return n

func house_alive(h: int) -> int:
	var n := 0
	for r in residents:
		if r["house"] == h and r["state"] != "dead":
			n += 1
	return n

func watched() -> float:
	## Soupçon le plus fort porté sur la créature (0..1), pour l'indicateur de discrétion.
	var m := 0.0
	for r in residents:
		if r["state"] in ["home", "alert", "out"]:
			m = maxf(m, r["sus"])
	if watch:
		m = maxf(m, watch.watched())
	if hunters:
		m = maxf(m, hunters.watched())
	for g in groups:
		m = maxf(m, g.watched())
	return m

func prompt_at(pos: Vector3, monster: bool) -> String:
	if not carried.is_empty():
		return "Tu traînes le corps de %s · Agir pour le poser" % carried["name"]
	var id := victim_near(pos)
	if id >= 0 and monster:
		var r: Dictionary = residents[id]
		var how: String = {"sleep": "endormi", "cower": "paralysé de peur", "alert": "sur ses gardes", "home": "éveillé", "out": "éveillé"}[r["state"]]
		if r.has("manor") and r["state"] == "home":
			how = manor.doing(r)
		return "%s · %s · Attaquer" % [r["name"], how]
	if watch and monster:
		var w: Dictionary = watch.victim(pos)
		if not w.is_empty():
			return "%s, veilleur · %s · Attaquer" % [w["name"], watch.doing(w)]
	if hunters and monster:
		var hh: Dictionary = hunters.victim(pos)
		if not hh.is_empty():
			return "%s, chasseur de l'Ordre · %s · Attaquer" % [hh["name"], hunters.doing(hh)]
	if monster:
		for g in groups:
			var gw: Dictionary = g.victim(pos)
			if not gw.is_empty():
				return "%s, %s · %s · Attaquer" % [gw["name"], g.role(gw), g.doing(gw)]
	var h := door_near(pos)
	if h < 0 and monster:
		var b := body_near(pos)
		if not b.is_empty():
			var feast: String = "" if b.get("eaten", false) else " · Attaquer pour dévorer"
			return "Corps de %s%s · Agir pour le traîner%s" % [b["name"], feast, "" if b["found"] else " à l'abri des regards"]
	if h >= 0:
		var d: Dictionary = doors[h]
		if d["broken"]:
			return house_name(h) + " · porte enfoncée"
		if d["locked"] and not d["open"]:
			return house_name(h) + (" · verrouillée · Porte pour enfoncer (bruyant)" if monster else " · verrouillée")
		return house_name(h) + (" · Porte pour refermer" if d["open"] else " · Porte pour ouvrir")
	return ""

# --- Sauvegarde --------------------------------------------------------------

func serialize_state() -> Dictionary:
	var rs := []
	for r in residents:
		var dead: bool = r["state"] == "dead"
		var at: Vector3 = r["pos"] if dead else Vector3.ZERO
		rs.append([1 if dead else 0, 1 if r["found"] else 0, snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01), snappedf(r["yaw"], 0.01) if dead else 0.0])
	var ds := []
	for d in doors:
		ds.append(1 if d["broken"] else 0)
	var out := {"v": 1, "r": rs, "d": ds}
	if watch:
		out["w"] = watch.serialize()
	if hunters:
		out["h"] = hunters.serialize()
	for g in groups:
		out[g.key] = g.serialize()
	return out

func restore_state(data) -> bool:
	## Refus complet si une seule valeur est hors bornes : l'état courant est conservé.
	if not data is Dictionary or data.get("v") != 1:
		return false
	var rs = data.get("r")
	var ds = data.get("d")
	if not rs is Array or rs.size() != residents.size() or not ds is Array or ds.size() != doors.size():
		return false
	for e in rs:
		if not e is Array or e.size() != 6:
			return false
		for x in e:
			if not (x is float or x is int) or not is_finite(float(x)):
				return false
		if not int(e[0]) in [0, 1] or not int(e[1]) in [0, 1] or absf(e[2]) > WORLD.WIDE_EDGE or e[3] < -3.2 or e[3] > 8.0 or absf(e[4]) > WORLD.WIDE_EDGE or absf(e[5]) > 10:
			return false
	for x in ds:
		if not (x is float or x is int) or not int(x) in [0, 1]:
			return false
	reset()
	for i in residents.size():
		var r: Dictionary = residents[i]
		var e: Array = rs[i]
		if int(e[0]) == 1:
			r["state"] = "dead"
			r["found"] = int(e[1]) == 1
			r["pos"] = Vector3(e[2], e[3], e[4])
			r["yaw"] = float(e[5])
			_lay_dead(r)
			_bleed(r, false)
	for h in doors.size():
		doors[h]["broken"] = int(ds[h]) == 1
	if watch and data.has("w"):
		watch.restore(data["w"])
	if hunters and data.has("h"):
		hunters.restore(data["h"])
	for g in groups:
		if data.has(g.key):
			g.restore(data[g.key])
	update_routine(true)
	changed.emit()
	return true

func reset() -> void:
	carried = {}
	bloody_steps = 0.0
	for mk in _marks:
		if is_instance_valid(mk):
			mk.queue_free()
	_marks.clear()
	if watch:
		watch.reset()
	if hunters:
		hunters.reset()
	for g in groups:
		g.reset()
	for r in residents:
		if r["blood"] != null and is_instance_valid(r["blood"]):
			r["blood"].queue_free()
		r["blood"] = null
		r["state"] = "home"
		r["fear"] = 0.0
		r["sus"] = 0.0
		r["cower"] = 0.0
		r["found"] = false
		r["insomniac"] = false
		r["model"].set_process(true)
		r["model"].sitting = 0.0
		r["model"].pose = "auto"
		r["model"].bloody(0.0)
		r["path"] = []
		r["fled"] = false
		r["carried"] = false
		if r.has("manor"):
			r["lp"] = null
	for d in doors:
		d["broken"] = false
		d["locked"] = false
		d["open"] = false
	update_routine(true)
