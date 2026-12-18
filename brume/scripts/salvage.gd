class_name Salvage
extends Node3D
## Ways to earn crowns at sea: cargo adrift (crates and barrels), fish shoals under circling gulls,
## and four wrecks to search once each.

signal reward(kind: String, amount: int, pos: Vector3)

const CRATE_COUNT := 16
const SHOAL_COUNT := 5
const CRATE_RESPAWN := 200.0
const FISH_TIME := 4.0
const WRECK_TIME := 3.0

var boat: Boat
var crates: Array = [] # {node, pos, alive, timer, phase, barrel}
var shoals: Array = [] # {node, pos, birds:[], timer, progress}
var wrecks := {} # id -> {node, pos}
var progress := -1.0 # 0..1 while fishing / searching, -1 otherwise
var progress_label := ""
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _wreck_timer := 0.0
var _wood_mat: StandardMaterial3D
var _bird_mat: StandardMaterial3D

func build() -> void:
	_rng.seed = 2024
	_wood_mat = Geo.vc_material(0.8)
	_wood_mat.albedo_texture = preload("res://textures/wood.png")
	_wood_mat.uv1_triplanar = true
	_wood_mat.uv1_scale = Vector3(1.6, 1.6, 1.6)
	_bird_mat = StandardMaterial3D.new()
	_bird_mat.vertex_color_use_as_albedo = true
	_bird_mat.roughness = 0.9
	_bird_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var crate_mesh := _crate_mesh()
	var barrel_mesh := _barrel_mesh()
	for i in CRATE_COUNT:
		var barrel := i % 3 == 2
		var mi := MeshInstance3D.new()
		mi.mesh = barrel_mesh if barrel else crate_mesh
		mi.material_override = _wood_mat
		mi.visibility_range_end = 320.0
		add_child(mi)
		var c := {"node": mi, "pos": _open_water(120.0, 1e9), "alive": true, "timer": 0.0, "phase": _rng.randf() * TAU, "barrel": barrel}
		crates.append(c)
	for i in SHOAL_COUNT:
		shoals.append(_make_shoal())
	for id in Game.WRECKS:
		_build_wreck(id)
	refresh_wrecks()

## A point of open sea at least min_shore from any island and at most max_shore.
func _open_water(min_shore: float, max_shore: float) -> Vector3:
	for _i in 60:
		var p := Vector2(_rng.randf_range(-1350, 1350), _rng.randf_range(-1350, 1350))
		var sd := CreatureDirector.shore_dist(p)
		if sd > min_shore and sd < max_shore and Terrain.height(p.x, p.y) < -6.0:
			return Vector3(p.x, 0, p.y)
	return Vector3(0, 0, 600)

# ------------------------------------------------------------------ meshes
func _crate_mesh() -> Mesh:
	var st := Geo.begin()
	var s := 0.8
	# six walls of planks with a frame
	for i in 4:
		var y := -s * 0.5 + s * (i + 0.5) / 4.0
		var c := Color(0.56, 0.42, 0.28).darkened(_rng.randf() * 0.2)
		Geo.box(st, Vector3(s, s / 4.0 - 0.012, 0.03), c, Transform3D(Basis(), Vector3(0, y, s * 0.5)))
		Geo.box(st, Vector3(s, s / 4.0 - 0.012, 0.03), c.darkened(0.05), Transform3D(Basis(), Vector3(0, y, -s * 0.5)))
		Geo.box(st, Vector3(0.03, s / 4.0 - 0.012, s), c.lightened(0.04), Transform3D(Basis(), Vector3(s * 0.5, y, 0)))
		Geo.box(st, Vector3(0.03, s / 4.0 - 0.012, s), c, Transform3D(Basis(), Vector3(-s * 0.5, y, 0)))
	Geo.box(st, Vector3(s, 0.03, s), Color(0.5, 0.38, 0.25), Transform3D(Basis(), Vector3(0, s * 0.5, 0)))
	Geo.box(st, Vector3(s, 0.03, s), Color(0.4, 0.3, 0.2), Transform3D(Basis(), Vector3(0, -s * 0.5, 0)))
	var fc := Color(0.36, 0.26, 0.17)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Geo.box(st, Vector3(0.07, s + 0.02, 0.07), fc, Transform3D(Basis(), Vector3(sx * s * 0.47, 0, sz * s * 0.47)))
	# diagonal braces and a rope
	Geo.box(st, Vector3(s * 1.3, 0.07, 0.035), fc, Transform3D(Basis(Vector3.BACK, 0.78), Vector3(0, 0, s * 0.52)))
	Geo.box(st, Vector3(s * 1.3, 0.07, 0.035), fc, Transform3D(Basis(Vector3.BACK, -0.78), Vector3(0, 0, -s * 0.52)))
	Geo.box(st, Vector3(s + 0.06, 0.035, 0.035), Color(0.62, 0.55, 0.4), Transform3D(Basis(), Vector3(0, s * 0.52, 0)))
	st.generate_normals()
	return st.commit()

func _barrel_mesh() -> Mesh:
	var st := Geo.begin()
	var staves := 14
	for i in staves:
		var a := TAU * i / staves
		var c := Color(0.5, 0.36, 0.22).darkened(_rng.randf() * 0.18)
		for k in 3:
			var y := -0.42 + k * 0.28
			var bulge := 0.3 + 0.04 * sin((k + 0.5) / 3.0 * PI)
			Geo.box(st, Vector3(0.13, 0.29, 0.03), c, Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * bulge, y + 0.14, sin(a) * bulge)))
	for y in [-0.33, 0.0, 0.33]:
		Geo.cylinder(st, 0.335, 0.335, 0.05, 16, Color(0.22, 0.2, 0.19), Transform3D(Basis(), Vector3(0, y - 0.025, 0)))
	Geo.cylinder(st, 0.29, 0.29, 0.84, 14, Color(0.45, 0.33, 0.2), Transform3D(Basis(), Vector3(0, -0.42, 0)))
	st.generate_normals()
	return st.commit()

func _bird() -> Node3D:
	var root := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color(0.93, 0.93, 0.92)
	var grey := Color(0.55, 0.57, 0.6)
	# body (a little diamond) + head
	var body := [Vector3(0, 0, 0.32), Vector3(0.07, 0, 0), Vector3(0, 0.06, -0.02), Vector3(-0.07, 0, 0), Vector3(0, -0.05, 0), Vector3(0, 0, -0.3)]
	var tris := [[0, 1, 2], [0, 2, 3], [0, 4, 1], [0, 3, 4], [5, 2, 1], [5, 3, 2], [5, 1, 4], [5, 4, 3]]
	for t in tris:
		for k in t:
			st.set_color(white)
			st.add_vertex(body[k])
	var bm := st.commit()
	var mb := MeshInstance3D.new()
	mb.mesh = bm
	mb.material_override = _bird_mat
	root.add_child(mb)
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.name = "WingL" if side < 0 else "WingR"
		pivot.position = Vector3(0.05 * side, 0.02, 0.04)
		root.add_child(pivot)
		var ws := SurfaceTool.new()
		ws.begin(Mesh.PRIMITIVE_TRIANGLES)
		var w := [Vector3(0, 0, 0.1), Vector3(0.45 * side, 0, 0.02), Vector3(0.62 * side, 0, -0.08), Vector3(0, 0, -0.12)]
		for k in [0, 1, 3, 1, 2, 3]:
			ws.set_color(grey if absf(w[k].x) > 0.4 else white)
			ws.add_vertex(w[k])
		ws.generate_normals()
		var wm := MeshInstance3D.new()
		wm.mesh = ws.commit()
		wm.material_override = _bird_mat
		pivot.add_child(wm)
	root.scale = Vector3.ONE * 1.6
	return root

func _make_shoal() -> Dictionary:
	var pos := _open_water(30.0, 170.0)
	var node := Node3D.new()
	add_child(node)
	var birds: Array = []
	for i in 6:
		var b := _bird()
		node.add_child(b)
		birds.append({"node": b, "r": _rng.randf_range(7.0, 14.0), "h": _rng.randf_range(6.0, 12.0), "a": _rng.randf() * TAU, "w": _rng.randf_range(0.5, 0.9) * (1.0 if i % 2 == 0 else -1.0)})
	# little fish jumps on the surface
	var jumps := GPUParticles3D.new()
	jumps.amount = 14
	jumps.lifetime = 0.9
	jumps.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(7, 0.05, 7)
	pm.direction = Vector3.UP
	pm.spread = 20.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, -9.8, 0)
	jumps.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = preload("res://textures/droplets.png")
	m.albedo_color = Color(0.92, 0.96, 1.0, 0.75)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	q.material = m
	jumps.draw_pass_1 = q
	jumps.visibility_aabb = AABB(Vector3(-10, -2, -10), Vector3(20, 6, 20))
	jumps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(jumps)
	node.set_meta("jumps", jumps)
	return {"node": node, "pos": pos, "birds": birds, "timer": 0.0, "progress": 0.0, "alive": true}

func _build_wreck(id: String) -> void:
	var w: Dictionary = Game.WRECKS[id]
	var p2: Vector2 = w["pos"]
	var node := Node3D.new()
	add_child(node)
	node.position = Vector3(p2.x, -0.6, p2.y)
	node.rotation.y = _rng.randf() * TAU
	var st := Geo.begin()
	var hull := Color(0.18, 0.16, 0.15)
	var wood := Color(0.36, 0.29, 0.22)
	# bow section rearing out of the water, a broken mast, ribs
	var tilt := Basis(Vector3.RIGHT, -0.55) * Basis(Vector3.BACK, 0.2)
	Geo.box(st, Vector3(2.6, 1.8, 6.0), hull, Transform3D(tilt, Vector3(0, 0.6, 0)))
	Geo.box(st, Vector3(2.3, 0.12, 5.6), wood, Transform3D(tilt, Vector3(0, 1.45, 0.15)))
	for i in 5:
		Geo.box(st, Vector3(0.18, 2.6, 0.18), wood.darkened(0.2), Transform3D(Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.BACK, 0.4 + i * 0.08), Vector3(1.4, 0.8, -3.0 - i * 0.9)))
		Geo.box(st, Vector3(0.18, 2.4, 0.18), wood.darkened(0.25), Transform3D(Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.BACK, -0.45 - i * 0.07), Vector3(-1.4, 0.7, -3.0 - i * 0.9)))
	Geo.cylinder(st, 0.16, 0.11, 7.0, 10, wood.darkened(0.1), Transform3D(Basis(Vector3.BACK, 0.35) * Basis(Vector3.RIGHT, -0.2), Vector3(0.2, 1.4, 0.8)))
	Geo.box(st, Vector3(3.2, 0.12, 0.12), wood.darkened(0.1), Transform3D(Basis(Vector3.BACK, 0.35), Vector3(-0.6, 5.6, 1.4)))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _wood_mat
	mi.visibility_range_end = 700.0
	node.add_child(mi)
	# a rusty marker buoy with a small light
	var buoy := MeshInstance3D.new()
	var bst := Geo.begin()
	Geo.cylinder(bst, 0.4, 0.5, 1.0, 12, Color(0.6, 0.22, 0.1))
	Geo.cylinder(bst, 0.05, 0.05, 1.4, 6, Color(0.2, 0.2, 0.2), Transform3D(Basis(), Vector3(0, 1.0, 0)))
	bst.generate_normals()
	buoy.mesh = bst.commit()
	buoy.material_override = Geo.vc_material(0.6)
	buoy.position = Vector3(5.0, 0.6, 3.0)
	node.add_child(buoy)
	wrecks[id] = {"node": node, "pos": Vector3(p2.x, 0, p2.y), "buoy": buoy}

func refresh_wrecks() -> void:
	for id in wrecks:
		var searched := (Game.state["wrecks"] as Array).has(id)
		(wrecks[id]["buoy"] as Node3D).visible = not searched

# ------------------------------------------------------------------ update
func _process(delta: float) -> void:
	if boat == null:
		return
	var dt := clampf(delta, 0.0, 0.1)
	_t += dt
	var bp := boat.global_position
	var bp2 := Vector2(bp.x, bp.z)
	progress = -1.0
	var pick_r := 3.4 * boat.hs.z
	for c in crates:
		var n: MeshInstance3D = c["node"]
		if not c["alive"]:
			c["timer"] -= dt
			if c["timer"] <= 0.0:
				var np := _open_water(120.0, 1e9)
				if Vector2(np.x, np.z).distance_to(bp2) > 200.0:
					c["pos"] = np
					c["alive"] = true
					n.visible = true
			continue
		var p: Vector3 = c["pos"]
		# drift slowly with the wind
		p += Vector3(0.6, 0, 0.8) * dt * (0.05 + 0.3 * Ocean.storm)
		c["pos"] = p
		if p.distance_squared_to(bp) > 330.0 * 330.0:
			continue
		var y := Ocean.height(p.x, p.z)
		var nrm := Ocean.normal(p.x, p.z)
		var ph: float = c["phase"]
		var b := Basis(Vector3.UP, ph + _t * 0.05)
		var tilt := Basis(Vector3.UP.cross(nrm).normalized(), Vector3.UP.angle_to(nrm)) if nrm.distance_to(Vector3.UP) > 0.001 else Basis()
		n.global_transform = Transform3D(tilt * b * (Basis(Vector3.RIGHT, PI * 0.5) if c["barrel"] else Basis()), Vector3(p.x, y - 0.12, p.z))
		if Vector2(p.x, p.z).distance_to(bp2) < pick_r:
			c["alive"] = false
			c["timer"] = CRATE_RESPAWN
			n.visible = false
			Game.state["stats"]["crates"] = int(Game.state["stats"]["crates"]) + 1
			reward.emit("crate", Game.REWARDS["crate"] + _rng.randi_range(-12, 20), p)
	for s in shoals:
		_update_shoal(s, dt, bp, bp2)
	# wrecks: stop beside one for a few seconds to search it
	var near_wreck := ""
	for id in wrecks:
		if (Game.state["wrecks"] as Array).has(id):
			continue
		if Vector2(wrecks[id]["pos"].x, wrecks[id]["pos"].z).distance_to(bp2) < 14.0 + 3.0 * boat.hs.z:
			near_wreck = id
	if near_wreck != "" and boat.speed < 1.6:
		_wreck_timer += dt
		progress = clampf(_wreck_timer / WRECK_TIME, 0.0, 1.0)
		progress_label = "Fouille de l'épave"
		if _wreck_timer >= WRECK_TIME:
			_wreck_timer = 0.0
			(Game.state["wrecks"] as Array).append(near_wreck)
			refresh_wrecks()
			reward.emit("wreck", Game.REWARDS["wreck"], wrecks[near_wreck]["pos"])
	else:
		_wreck_timer = 0.0

func _update_shoal(s: Dictionary, dt: float, bp: Vector3, bp2: Vector2) -> void:
	var node: Node3D = s["node"]
	var p: Vector3 = s["pos"]
	if not s["alive"]:
		s["timer"] -= dt
		if s["timer"] <= 0.0:
			var np := _open_water(30.0, 170.0)
			if Vector2(np.x, np.z).distance_to(bp2) > 180.0:
				s["pos"] = np
				s["alive"] = true
				node.visible = true
		return
	var far := p.distance_squared_to(bp) > 400.0 * 400.0
	node.visible = not far
	if far:
		return
	var y := Ocean.height(p.x, p.z)
	node.global_position = Vector3(p.x, y, p.z)
	for b in s["birds"]:
		b["a"] += float(b["w"]) * dt
		var a: float = b["a"]
		var bn: Node3D = b["node"]
		bn.position = Vector3(cos(a) * float(b["r"]), float(b["h"]) - y + sin(_t * 0.7 + a) * 0.6, sin(a) * float(b["r"]))
		var tangent := Vector3(-sin(a), 0, cos(a)) * signf(float(b["w"]))
		bn.basis = Basis.looking_at(-tangent, Vector3.UP) * Basis(Vector3.BACK, -0.35 * signf(float(b["w"])))
		var flap := sin(_t * 9.0 + a * 3.0) * 0.6 if fmod(_t + a, 3.0) < 1.6 else 0.12
		(bn.get_node("WingL") as Node3D).rotation.z = flap
		(bn.get_node("WingR") as Node3D).rotation.z = -flap
	var d := Vector2(p.x, p.z).distance_to(bp2)
	if d < 15.0 + 2.0 * boat.hs.z and boat.speed < 2.6:
		s["progress"] = float(s["progress"]) + dt
		progress = clampf(float(s["progress"]) / FISH_TIME, 0.0, 1.0)
		progress_label = "Pêche en cours"
		if float(s["progress"]) >= FISH_TIME:
			s["progress"] = 0.0
			s["alive"] = false
			s["timer"] = 150.0
			node.visible = false
			Game.state["stats"]["fish"] = int(Game.state["stats"]["fish"]) + 1
			reward.emit("fish", Game.REWARDS["fish"] + _rng.randi_range(-8, 15), p)
	else:
		s["progress"] = maxf(float(s["progress"]) - dt * 0.5, 0.0)

## Nearest uncollected crate / active shoal / unsearched wreck, for the compass.
func nearest_markers(bp: Vector3, max_d: float) -> Array:
	var out: Array = []
	var best_c := max_d
	var bc := Vector3.ZERO
	for c in crates:
		if c["alive"]:
			var d: float = (c["pos"] as Vector3).distance_to(bp)
			if d < best_c:
				best_c = d
				bc = c["pos"]
	if best_c < max_d:
		out.append({"pos": bc, "kind": "crate", "dist": best_c})
	for s in shoals:
		if s["alive"]:
			var d2: float = (s["pos"] as Vector3).distance_to(bp)
			if d2 < max_d:
				out.append({"pos": s["pos"], "kind": "fish", "dist": d2})
	for id in wrecks:
		if not (Game.state["wrecks"] as Array).has(id):
			var d3: float = (wrecks[id]["pos"] as Vector3).distance_to(bp)
			if d3 < max_d * 2.0:
				out.append({"pos": wrecks[id]["pos"], "kind": "wreck", "dist": d3})
	return out
