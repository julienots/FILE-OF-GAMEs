extends Node3D
## Builds the archipelago: island meshes, vegetation, rocks, lighthouses, docks, village, bottles.

const LIGHTHOUSE_ISLANDS := [
	{"island": "sterne", "name": "Phare de la Sterne", "stripe": Color(0.62, 0.1, 0.08), "dock_angle": 0.6},
	{"island": "corbeaux", "name": "Phare des Corbeaux", "stripe": Color(0.1, 0.1, 0.12), "dock_angle": 0.9},
	{"island": "kerhaven", "name": "Phare de Kerhaven", "stripe": Color(0.15, 0.25, 0.5), "dock_angle": 1.6},
	{"island": "recif", "name": "Phare du Récif", "stripe": Color(0.7, 0.55, 0.1), "dock_angle": 3.3},
	{"island": "veuve", "name": "Phare de la Veuve", "stripe": Color(0.12, 0.35, 0.2), "dock_angle": 3.9},
]

# Message-in-a-bottle positions (open water between islands)
const BOTTLES := [
	Vector2(-60, 760), Vector2(-430, 560), Vector2(-1010, -40), Vector2(-560, -760),
	Vector2(-180, -560), Vector2(420, -1000), Vector2(700, -560), Vector2(1180, 120),
	Vector2(500, 920), Vector2(260, 420),
]

var lighthouses := {} # id -> Lighthouse
var exclusions: Array[Vector3] = [] # x, radius, z: no trees/rocks here
var docks := {} # id -> {pos: Vector3, yaw: float}
var bottle_nodes: Array = []
var quality := 1
var terrain_mat: ShaderMaterial

func build(q: int) -> void:
	quality = q
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = preload("res://shaders/terrain.gdshader")
	terrain_mat.set_shader_parameter("rock_tex", preload("res://textures/rock_cliff.png"))
	terrain_mat.set_shader_parameter("rock_nrm", preload("res://textures/rock_cliff_n.png"))
	terrain_mat.set_shader_parameter("grass_tex", preload("res://textures/grass_detail.png"))
	var pine := [Conifer.build(true, 1), Conifer.build(false, 1), Conifer.build(true, 2)]
	var boulder := _boulder_mesh()
	var rock_mat := StandardMaterial3D.new()
	rock_mat.vertex_color_use_as_albedo = true
	rock_mat.vertex_color_is_srgb = true
	rock_mat.albedo_texture = preload("res://textures/rock_cliff.png")
	rock_mat.uv1_triplanar = true
	rock_mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	rock_mat.roughness = 0.95
	for i in LIGHTHOUSE_ISLANDS.size():
		var d: Dictionary = LIGHTHOUSE_ISLANDS[i]
		_place_lighthouse(d["island"], d["name"], d["stripe"], float(d["dock_angle"]), false)
	_place_lighthouse("oeil", "L'Œil", Color(0.55, 0.5, 0.35), 1.2, true)
	_build_home_port()
	for isl in Terrain.ISLANDS:
		_build_island(isl, pine, boulder, rock_mat)
	_build_bottles()
	_build_sea_stacks(boulder, rock_mat)

func _grid_spacing(r: float) -> float:
	var base: float = [5.0, 3.5, 2.5][clampi(quality, 0, 2)]
	return base * (1.0 if r > 100.0 else 0.75)

func _build_island(isl: Dictionary, pine: Array, boulder: Mesh, rock_mat: Material) -> void:
	var c: Vector2 = isl["pos"]
	var r: float = isl["r"]
	var s := _grid_spacing(r) * (0.72 if float(isl["cliff"]) > 0.6 else 1.0) # sheer walls need more columns
	var ext := r * 1.5
	var n := int(ceil(ext * 2.0 / s)) + 1
	var x0 := c.x - ext
	var z0 := c.y - ext
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for j in n:
		for i in n:
			hs[j * n + i] = Terrain.island_height(isl, x0 + i * s, z0 + j * s)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(n * n)
	norms.resize(n * n)
	for j in n:
		for i in n:
			var h := hs[j * n + i]
			var hl := hs[j * n + maxi(i - 1, 0)]
			var hr := hs[j * n + mini(i + 1, n - 1)]
			var hd := hs[maxi(j - 1, 0) * n + i]
			var hu := hs[mini(j + 1, n - 1) * n + i]
			verts[j * n + i] = Vector3(x0 + i * s - c.x, h, z0 + j * s - c.y)
			norms[j * n + i] = Vector3(hl - hr, 2.0 * s, hd - hu).normalized()
	var idx := PackedInt32Array()
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			var b := a + 1
			var cc := a + n
			var d := cc + 1
			if hs[a] < -19.0 and hs[b] < -19.0 and hs[cc] < -19.0 and hs[d] < -19.0:
				continue
			idx.append_array([a, b, cc, b, d, cc])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = terrain_mat
	mi.position = Vector3(c.x, 0, c.y)
	mi.name = "Island_" + String(isl["id"])
	add_child(mi)

	# vegetation + boulders
	var rng := RandomNumberGenerator.new()
	rng.seed = int(isl["seed"]) * 7919
	var tree_xf: Array[Transform3D] = []
	var tree_col: Array[Color] = []
	var rock_xf: Array[Transform3D] = []
	var density: float = [0.35, 0.7, 1.0][clampi(quality, 0, 2)]
	var tries := int(r * r * 0.03 * density)
	for t in tries:
		var a := rng.randf() * TAU
		var dd := sqrt(rng.randf()) * r * 1.05
		var px := c.x + cos(a) * dd
		var pz := c.y + sin(a) * dd
		var h := Terrain.island_height(isl, px, pz)
		if h < 3.2:
			continue
		var nrm := _grid_normal(isl, px, pz)
		if nrm.y < 0.82 or _excluded(px, pz):
			continue
		var sc := rng.randf_range(0.7, 1.35) * (1.0 - smoothstep(float(isl["h"]) * 0.7, float(isl["h"]), h) * 0.5)
		var bas := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.25), sc))
		tree_xf.append(Transform3D(bas, Vector3(px - c.x, h - 0.3, pz - c.y)))
		tree_col.append(Color(rng.randf_range(0.8, 1.1), rng.randf_range(0.85, 1.1), rng.randf_range(0.8, 1.0)))
	var rtries := int(r * 2.2 * density)
	for t in rtries:
		var a := rng.randf() * TAU
		var dd := r * rng.randf_range(0.6, 1.25)
		var px := c.x + cos(a) * dd
		var pz := c.y + sin(a) * dd
		var h := Terrain.island_height(isl, px, pz)
		if h < -2.0 or h > 5.0 or _excluded(px, pz):
			continue
		var sc := rng.randf_range(0.6, 2.6)
		var bas := Basis(Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(), rng.randf() * TAU).scaled(Vector3(sc * rng.randf_range(0.8, 1.6), sc * rng.randf_range(0.5, 1.0), sc))
		rock_xf.append(Transform3D(bas, Vector3(px - c.x, h - sc * 0.3, pz - c.y)))
	if tree_xf.size() > 0:
		_add_forest(c, tree_xf, tree_col, pine)
	if rock_xf.size() > 0:
		var rmi := _multimesh(boulder, rock_xf, [])
		rmi.material_override = rock_mat
		rmi.position = Vector3(c.x, 0, c.y)
		rmi.visibility_range_end = 700.0
		add_child(rmi)

## Trees in 60 m chunks; each chunk has a detailed spruce MultiMesh near the camera and a light
## one beyond (visibility ranges are per node, so chunking gives a per-area LOD on big islands).
func _add_forest(c: Vector2, xfs: Array[Transform3D], cols: Array[Color], pine: Array) -> void:
	const CHUNK := 60.0
	var near_end: float = [120.0, 170.0, 230.0][clampi(quality, 0, 2)]
	var cells := {}
	for i in xfs.size():
		var o := xfs[i].origin
		var key := Vector2i(floori(o.x / CHUNK), floori(o.z / CHUNK))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(i)
	for key: Vector2i in cells:
		var idx: Array = cells[key]
		var centre := Vector3((key.x + 0.5) * CHUNK, 0.0, (key.y + 0.5) * CHUNK)
		# two tree shapes alternate in the near forest so neighbours do not look cloned
		for variant in 2:
			var sx: Array[Transform3D] = []
			var sc: Array[Color] = []
			for n in idx.size():
				if n % 2 == variant:
					var xf: Transform3D = xfs[idx[n]]
					xf.origin -= centre
					sx.append(xf)
					sc.append(cols[idx[n]])
			if sx.is_empty():
				continue
			var hi := _multimesh(pine[0] if variant == 0 else pine[2], sx, sc)
			hi.position = Vector3(c.x, 0, c.y) + centre
			hi.visibility_range_end = near_end
			hi.visibility_range_end_margin = 15.0
			hi.layers = 2
			add_child(hi)
			var lo := _multimesh(pine[1], sx, sc)
			lo.position = hi.position
			lo.visibility_range_begin = near_end
			lo.visibility_range_begin_margin = 15.0
			lo.visibility_range_end = 900.0
			lo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lo.layers = 2
			add_child(lo)

func _excluded(x: float, z: float) -> bool:
	for e in exclusions:
		if Vector2(x - e.x, z - e.z).length() < e.y:
			return true
	return false

func _grid_normal(isl: Dictionary, x: float, z: float) -> Vector3:
	var e := 1.5
	return Vector3(Terrain.island_height(isl, x - e, z) - Terrain.island_height(isl, x + e, z), 2.0 * e,
		Terrain.island_height(isl, x, z - e) - Terrain.island_height(isl, x, z + e)).normalized()

func _multimesh(mesh: Mesh, xfs: Array[Transform3D], cols: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = cols.size() > 0
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		if mm.use_colors:
			mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi

func _boulder_mesh() -> Mesh:
	var st := Geo.begin()
	var noise := FastNoiseLite.new()
	noise.frequency = 1.4
	noise.seed = 5
	var rings := 7
	var segs := 10
	var pts := []
	for r in rings + 1:
		var row := []
		var v := PI * r / rings - PI * 0.5
		for s in segs + 1:
			var u := TAU * (s % segs) / segs
			var p := Vector3(cos(v) * cos(u), sin(v), cos(v) * sin(u))
			var k := 1.0 + noise.get_noise_3dv(p * 1.3) * 0.35
			row.append(p * k)
		pts.append(row)
	for r in rings:
		for s in segs:
			var a: Vector3 = pts[r][s]
			var b: Vector3 = pts[r + 1][s]
			var c: Vector3 = pts[r + 1][s + 1]
			var d: Vector3 = pts[r][s + 1]
			var cen := (a + b + c + d) * 0.25
			var col := Color(0.4, 0.39, 0.37).lerp(Color(0.2, 0.22, 0.2), clampf(-cen.y + 0.3, 0.0, 1.0))
			Geo.quad(st, a, b, c, d, col, cen)
	return st.commit()

func _place_lighthouse(island_id: String, lname: String, stripe: Color, dock_angle: float, big: bool) -> void:
	var isl := Terrain.island_by_id(island_id)
	var c: Vector2 = isl["pos"]
	var r: float = isl["r"]
	# put the tower on high ground facing the dock side, near the coast
	var best := Vector2(c.x, c.y)
	var best_score := -1e9
	for k in 48:
		var a := dock_angle + (k % 8 - 3.5) * 0.1
		var dd := r * (0.5 + 0.06 * float(k / 8))
		var p := c + Vector2(cos(a), sin(a)) * dd
		var h := Terrain.height(p.x, p.y)
		var flat := Terrain.normal(p.x, p.y).y
		var score := h * 0.25 + flat * 30.0 - absf(dd - r * 0.7) * 0.08
		if h > 3.0 and score > best_score:
			best_score = score
			best = p
	var lh := Lighthouse.new()
	lh.name = "Lighthouse_" + island_id
	add_child(lh)
	lh.build(island_id, lname, big, stripe)
	var base_h := Terrain.height(best.x, best.y)
	lh.position = Vector3(best.x, base_h - 0.4, best.y)
	lh.rotation.y = -dock_angle
	lighthouses[island_id] = lh
	exclusions.append(Vector3(best.x, 26.0, best.y))
	_build_dock(island_id, isl, dock_angle)

func _build_dock(id: String, isl: Dictionary, angle: float) -> void:
	var d := Terrain.find_dock(isl, angle)
	if d.is_empty():
		push_warning("No dock site for " + id)
		return
	var shore: Vector2 = d["shore"]
	var end: Vector2 = d["end"]
	var dir: Vector2 = d["dir"]
	var start := shore - dir * 6.0
	var length := (end - start).length() + 4.0
	var st := Geo.begin()
	var plank := Color(0.42, 0.31, 0.2)
	var post := Color(0.22, 0.17, 0.12)
	var deck_y := 1.25
	var yaw := atan2(dir.x, dir.y)
	var basis := Basis(Vector3.UP, yaw)
	var n := int(length / 0.55)
	for i in n:
		var z := i * 0.55
		var shade := 0.85 + 0.3 * fmod(float(i) * 0.618, 1.0)
		Geo.box(st, Vector3(2.4, 0.09, 0.48), plank * shade, Transform3D(basis, Vector3(start.x, deck_y, start.y) + basis * Vector3(0, 0, z)))
	for z in range(0, int(length) + 1, 3):
		for side: float in [-1.15, 1.15]:
			var wp := Vector3(start.x, 0, start.y) + basis * Vector3(side, 0, z)
			var ground := Terrain.height(wp.x, wp.z)
			var h := deck_y - ground + 0.4
			Geo.cylinder(st, 0.13, 0.12, h, 7, post, Transform3D(basis, Vector3(wp.x, ground - 0.2, wp.z)))
	# mooring bollards
	for side: float in [-1.0, 1.0]:
		var bp := Vector3(start.x, deck_y, start.y) + basis * Vector3(side * 0.95, 0, length - 1.0)
		Geo.cylinder(st, 0.14, 0.17, 0.45, 8, post, Transform3D(basis, bp))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Geo.vc_material(0.95)
	mi.name = "Dock_" + id
	add_child(mi)
	# berth: beside the dock end, boat parallel to the dock
	for k in 6:
		var ep := start + dir * (length * k / 5.0)
		exclusions.append(Vector3(ep.x, 9.0, ep.y))
	var side_off := basis * Vector3(3.0, 0, length - 4.0)
	var berth := Vector3(start.x, 0, start.y) + side_off
	docks[id] = {"pos": berth, "yaw": yaw, "lamp": Vector3(start.x, deck_y, start.y) + basis * Vector3(0, 0, length),
		"seg_a": Vector3(start.x, 0, start.y), "seg_b": Vector3(start.x, 0, start.y) + basis * Vector3(0, 0, length)}
	# small lantern on dock end (always lit, helps find the berth at night)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.7, 0.4)
	lamp.light_cull_mask = 0xFFFFF & ~2
	lamp.light_energy = 1.2
	lamp.omni_range = 9.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 140.0
	lamp.distance_fade_length = 40.0
	lamp.position = Vector3(start.x, deck_y + 1.6, start.y) + basis * Vector3(1.0, 0, length - 0.5)
	add_child(lamp)
	var lp := MeshInstance3D.new()
	var lst := Geo.begin()
	Geo.cylinder(lst, 0.06, 0.05, 1.5, 6, post, Transform3D(Basis(), Vector3(0, -1.6, 0)))
	Geo.box(lst, Vector3(0.22, 0.3, 0.22), Color(0.1, 0.1, 0.1), Transform3D(Basis(), Vector3(0, 0, 0)))
	lp.mesh = lst.commit()
	lp.material_override = Geo.vc_material()
	lp.position = lamp.position
	add_child(lp)
	var glow := MeshInstance3D.new()
	var gs := SphereMesh.new()
	gs.radius = 0.45
	gs.height = 0.9
	glow.mesh = gs
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://shaders/glow.gdshader")
	gm.set_shader_parameter("intensity", 1.2)
	glow.material_override = gm
	glow.position = lamp.position
	add_child(glow)

func _build_home_port() -> void:
	var isl := Terrain.island_by_id("vesper")
	_build_dock("vesper", isl, -0.9)
	var c: Vector2 = isl["pos"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var st := Geo.begin()
	var placed := 0
	var lights_parent := Node3D.new()
	add_child(lights_parent)
	var dock_dir := Vector2(cos(-0.9), sin(-0.9))
	for k in 120:
		if placed >= 14:
			break
		var a := -0.9 + rng.randf_range(-0.9, 0.9)
		var dd := float(isl["r"]) * rng.randf_range(0.45, 0.85)
		var p := c + Vector2(cos(a), sin(a)) * dd
		var h := Terrain.height(p.x, p.y)
		if h < 3.0 or h > 16.0 or Terrain.normal(p.x, p.y).y < 0.9 or _excluded(p.x, p.y):
			continue
		var yaw := atan2(dock_dir.x, dock_dir.y) + rng.randf_range(-0.3, 0.3)
		var w := rng.randf_range(5.0, 8.0)
		var dpt := rng.randf_range(4.0, 5.5)
		var wh := rng.randf_range(2.8, 4.2)
		var wall: Color = [Color(0.82, 0.8, 0.74), Color(0.7, 0.68, 0.62), Color(0.62, 0.66, 0.68), Color(0.78, 0.72, 0.6)][rng.randi() % 4]
		var roof: Color = [Color(0.2, 0.22, 0.26), Color(0.32, 0.2, 0.16)][rng.randi() % 2]
		var b := Basis(Vector3.UP, yaw)
		var base := Vector3(p.x, h - 0.5, p.y)
		exclusions.append(Vector3(p.x, 9.0, p.y))
		Geo.box(st, Vector3(w, wh + 0.5, dpt), wall, Transform3D(b, base + Vector3(0, (wh + 0.5) * 0.5, 0)))
		var ry := wh + 0.5
		var hw := w * 0.5 + 0.3
		var hd := dpt * 0.5 + 0.35
		Geo.quad(st, base + b * Vector3(-hw, ry, -hd), base + b * Vector3(hw, ry, -hd), base + b * Vector3(hw, ry + 2.0, 0), base + b * Vector3(-hw, ry + 2.0, 0), roof, b * Vector3(0, 1, -1))
		Geo.quad(st, base + b * Vector3(-hw, ry, hd), base + b * Vector3(hw, ry, hd), base + b * Vector3(hw, ry + 2.0, 0), base + b * Vector3(-hw, ry + 2.0, 0), roof, b * Vector3(0, 1, 1))
		Geo.tri(st, base + b * Vector3(-w * 0.5, ry, -dpt * 0.5), base + b * Vector3(-w * 0.5, ry, dpt * 0.5), base + b * Vector3(-w * 0.5, ry + 1.8, 0), wall, b * Vector3.LEFT)
		Geo.tri(st, base + b * Vector3(w * 0.5, ry, -dpt * 0.5), base + b * Vector3(w * 0.5, ry, dpt * 0.5), base + b * Vector3(w * 0.5, ry + 1.8, 0), wall, b * Vector3.RIGHT)
		Geo.box(st, Vector3(0.9, 1.8, 0.1), Color(0.3, 0.2, 0.12), Transform3D(b, base + b * Vector3(0, 1.4, dpt * 0.5 + 0.03)))
		var lit_window := rng.randf() < 0.6
		for wx: float in [-w * 0.3, w * 0.3]:
			Geo.box(st, Vector3(0.8, 0.8, 0.1), Color(0.1, 0.12, 0.14), Transform3D(b, base + b * Vector3(wx, 2.2, dpt * 0.5 + 0.03)))
		if lit_window:
			var wl := OmniLight3D.new()
			wl.light_cull_mask = 0xFFFFF & ~2
			wl.light_color = Color(1.0, 0.72, 0.42)
			wl.light_energy = 0.9
			wl.omni_range = 7.0
			wl.distance_fade_enabled = true
			wl.distance_fade_begin = 90.0
			wl.distance_fade_length = 30.0
			wl.position = base + b * Vector3(w * 0.3, 2.2, dpt * 0.5 + 1.0)
			lights_parent.add_child(wl)
		placed += 1
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Geo.vc_material(0.9)
	mi.name = "Village"
	add_child(mi)
	village_lights = lights_parent

var village_lights: Node3D

func _build_bottles() -> void:
	for i in BOTTLES.size():
		var b := Bottle.new()
		b.index = i
		var p: Vector2 = BOTTLES[i]
		b.rest = Vector3(p.x, 0, p.y)
		b.name = "Bottle_%d" % i
		add_child(b)
		b.build()
		bottle_nodes.append(b)

func _build_sea_stacks(boulder: Mesh, mat: Material) -> void:
	# a few lone rocks in open water as landmarks (also hazards)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var xfs: Array[Transform3D] = []
	for k in 40:
		var p := Vector2(rng.randf_range(-1300, 1300), rng.randf_range(-1300, 1300))
		if Terrain.height(p.x, p.y) > -12.0:
			continue
		var near_bottle := false
		for bp in BOTTLES:
			if (bp as Vector2).distance_to(p) < 60.0:
				near_bottle = true
		if near_bottle or p.length() < 180.0:
			continue
		var sc := rng.randf_range(2.0, 4.5)
		xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(1.5, 3.0), sc * 1.1)), Vector3(p.x, -sc * 0.6, p.y)))
		sea_stacks.append(Vector3(p.x, sc * 1.15, p.y))
	if xfs.size() > 0:
		var mmi := _multimesh(boulder, xfs, [])
		mmi.material_override = mat
		add_child(mmi)

var sea_stacks: Array[Vector3] = [] # x, radius, z

## Extra collision radius check for sea stacks (terrain covers islands).
func stack_push(p: Vector3, boat_r: float) -> Vector3:
	for s in sea_stacks:
		var d := Vector2(p.x - s.x, p.z - s.z)
		var rr := s.y + boat_r
		if d.length_squared() < rr * rr and d.length_squared() > 0.0001:
			return Vector3(d.x, 0, d.y).normalized() * (rr - d.length())
	return Vector3.ZERO

func set_night_lights(on: bool) -> void:
	if village_lights:
		village_lights.visible = on
