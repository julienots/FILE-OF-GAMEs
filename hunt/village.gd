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
	add_child(m)
	var r := {"id": id, "name": FIRST[id] if id < FIRST.size() else "", "house": h, "slot": k, "model": m, "state": "home",
		"fear": 0.0, "sus": 0.0, "cower": 0.0, "insomniac": false, "found": false,
		"pos": Vector3.ZERO, "yaw": 0.0, "blood": null}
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
			var feet := Vector3(-2.55, 1.02, BED_Z[k] + 0.85)
			m.transform = f * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), feet)
		"out":
			_stand(r, f * OUT_SPOTS[k], f.basis.get_euler().y + PI)
		_:
			var spot: Array = WINDOW_SPOTS[k] if r["insomniac"] and phase() == "night" else SPOTS[k]
			_stand(r, f * (spot[0] as Vector3), f.basis.get_euler().y + float(spot[1]))
	r["pos"] = m.global_position if m.is_inside_tree() else m.position

func _stand(r: Dictionary, pos: Vector3, yaw: float) -> void:
	var m: Node3D = r["model"]
	m.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	r["yaw"] = yaw

func _lay_dead(r: Dictionary) -> void:
	var m: Node3D = r["model"]
	m.transform = Transform3D(Basis(Vector3.UP, r["yaw"]) * Basis(Vector3.RIGHT, -PI * 0.5), r["pos"] + Vector3.UP * 0.14)
	m.fright = 0.0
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
		else:
			r["sus"] = maxf(0.0, r["sus"] - step * 0.3)
			_spot_bodies(r, head)

func _spot_bodies(r: Dictionary, head: Vector3) -> void:
	## Logique (Claude Inter) : un corps laissé en vue finit par être trouvé. Le témoin hurle, la maison s'éveille.
	if r["state"] == "alert" and r.has("manor") and not r["path"].is_empty():
		return
	var face := Vector3(-sin(r["yaw"]), 0, -cos(r["yaw"]))
	for o in residents:
		if o["state"] != "dead" or o["found"]:
			continue
		var spot: Vector3 = o["pos"] + Vector3.UP * 0.35
		var d := head.distance_to(spot)
		if d > sight_range(r) * 0.8 or absf(spot.y - head.y) > 2.6:
			continue
		var flat := Vector3(spot.x - head.x, 0, spot.z - head.z).normalized()
		if (d < 1.6 or face.dot(flat) > cos(deg_to_rad(60))) and line_of_sight(head, spot):
			o["found"] = true
			scream(r)
			discovered.emit(r["id"], o["id"])
			return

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
	if r.has("manor"):
		manor.place(r)
	# Toute la maisonnée et les voisins proches se réveillent, allument et verrouillent.
	for o in residents:
		if o["state"] in ["dead", "alert"] or o == r:
			continue
		if o["house"] == r["house"] or o["pos"].distance_to(r["pos"]) < 16.0:
			o["state"] = "alert"
			o["fear"] = maxf(o["fear"], 60.0)
			_place(o)
	for h in frames.size():
		if _house_alerted(h) and not doors[h]["broken"] and phase() != "day":
			doors[h]["open"] = false
			doors[h]["locked"] = true
	_lamps()
	changed.emit()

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
			else:
				_stand(r, r["pos"], atan2(-to.x, -to.z))
			r["sus"] = minf(0.9, r["sus"] + 0.25)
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
		return {}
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
	var pool := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.85
	disc.bottom_radius = 0.85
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

func dawn() -> Array:
	## Au lever du jour, les corps encore cachés sont découverts. Renvoie leurs identifiants.
	var found := []
	for r in residents:
		if r["state"] == "dead" and not r["found"]:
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
	return m

func prompt_at(pos: Vector3, monster: bool) -> String:
	var id := victim_near(pos)
	if id >= 0 and monster:
		var r: Dictionary = residents[id]
		var how: String = {"sleep": "endormi", "cower": "paralysé de peur", "alert": "sur ses gardes", "home": "éveillé", "out": "éveillé"}[r["state"]]
		if r.has("manor") and r["state"] == "home":
			how = manor.doing(r)
		return "%s · %s · Attaquer" % [r["name"], how]
	var h := door_near(pos)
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
	return {"v": 1, "r": rs, "d": ds}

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
		if not int(e[0]) in [0, 1] or not int(e[1]) in [0, 1] or absf(e[2]) > 60 or e[3] < -3.2 or e[3] > 8.0 or absf(e[4]) > 60 or absf(e[5]) > 10:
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
	update_routine(true)
	changed.emit()
	return true

func reset() -> void:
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
		if r.has("manor"):
			r["lp"] = null
	for d in doors:
		d["broken"] = false
		d["locked"] = false
		d["open"] = false
	update_routine(true)
