class_name Boat
extends Node3D
## "La Sterne": small wooden motor launch. Custom deterministic simulation (no physics engine):
## 4-point buoyancy with spring-dampers, thrust/drag, rudder, wave slope surfing, terrain collision.

signal bumped(strength: float)
signal slammed(strength: float)

const MAX_THRUST := 3400.0
const MASS := 620.0
const HULL_LEN := 5.1
const STERN_Z := -2.45
const BOW_Z := 2.65
const HULL_PROBES := [Vector3(0, 0, 2.6), Vector3(0.55, 0, 1.8), Vector3(-0.55, 0, 1.8), Vector3(0.95, 0, 0.2), Vector3(-0.95, 0, 0.2),
	Vector3(0.8, 0, -2.3), Vector3(-0.8, 0, -2.3), Vector3(0, 0, -2.45)]

var throttle := 0.0 # -1..1 (reverse limited)
var steer := 0.0 # -1..1, positive = starboard (right)
var throttle_input := 0.0
var steer_input := 0.0
var controls_enabled := true
var elder_skipper := false

var vel := Vector3.ZERO # world, horizontal
var yaw := 0.0
var yaw_rate := 0.0
var heave := 0.0
var heave_v := 0.0
var pitch := 0.0
var pitch_v := 0.0
var roll := 0.0
var roll_v := 0.0
var heave_acc := 0.0
var speed := 0.0
var world: Node3D # world.gd (sea stacks + docks)
var _collision_cooldown := 0.0
var _slam_cooldown := 0.0
var _prev_pitch_v := 0.0

var wheel: Node3D
var engine_pivot: Node3D
var prop: Node3D
var lantern_light: OmniLight3D
var lantern_glow: ShaderMaterial
var sailor: Node3D
var spray: GPUParticles3D
var exhaust: GPUParticles3D
var wash: GPUParticles3D
var _wash_mat: ParticleProcessMaterial

# hull outline (must match water.gdshader hull_half_width)
static func half_width(z: float) -> float:
	if z > 0.2:
		var t := clampf((z - 0.2) / 2.5, 0.0, 1.0)
		return 0.95 * pow(maxf(1.0 - t * t, 0.0), 0.6)
	var t2 := clampf((0.2 - z) / 2.7, 0.0, 1.0)
	return 0.95 - 0.2 * t2 * t2

static func keel_y(z: float) -> float:
	return -0.55 + 0.62 * smoothstep(1.3, 2.65, z) + 0.1 * smoothstep(-1.5, -2.45, z)

static func sheer_y(z: float) -> float:
	var b := smoothstep(0.4, 2.65, z)
	return 0.5 + 0.2 * b * b + 0.04 * smoothstep(-1.6, -2.45, z)

func _ready() -> void:
	_build_hull()
	_build_fittings()
	_build_particles()

# ------------------------------------------------------------------ geometry
func _section_point(z: float, t: float, inset: float) -> Vector3:
	var w := maxf(half_width(z) - inset, 0.0)
	var k := keel_y(z) + inset
	var s := sheer_y(z)
	var x := w * sin(t * PI * 0.5)
	var y := k + (s - k) * pow(1.0 - cos(t * PI * 0.5), 1.15)
	return Vector3(x, y, z)

func _build_hull() -> void:
	var stations := 28
	var girth := 10
	var outer := _hull_surface(stations, girth, 0.0, false)
	var inner := _hull_surface(stations, girth, 0.045, true)
	var mat_out := ShaderMaterial.new()
	mat_out.shader = preload("res://shaders/hull.gdshader")
	mat_out.set_shader_parameter("wood_tex", preload("res://textures/wood.png"))
	var mat_in := mat_out.duplicate() as ShaderMaterial
	mat_in.set_shader_parameter("is_inside", 1.0)
	var mo := MeshInstance3D.new()
	mo.mesh = outer
	mo.material_override = mat_out
	add_child(mo)
	var mi := MeshInstance3D.new()
	mi.mesh = inner
	mi.material_override = mat_in
	add_child(mi)

	# gunwale cap, transom, floor, thwarts, console
	var st := Geo.begin()
	var trim := Color(0.5, 0.36, 0.22)
	var dark_wood := Color(0.3, 0.2, 0.12)
	for side: float in [-1.0, 1.0]:
		for i in stations:
			var z0 := lerpf(STERN_Z, BOW_Z, float(i) / stations)
			var z1 := lerpf(STERN_Z, BOW_Z, float(i + 1) / stations)
			var a := _section_point(z0, 1.0, 0.0)
			var b := _section_point(z1, 1.0, 0.0)
			var ai := _section_point(z0, 1.0, 0.07)
			var bi := _section_point(z1, 1.0, 0.07)
			a.x *= side; b.x *= side; ai.x *= side; bi.x *= side
			var up := Vector3(0, 0.05, 0)
			Geo.quad(st, a + up, b + up, bi + up, ai + up, trim, Vector3.UP)
			Geo.quad(st, a + up, b + up, b - Vector3(0, 0.03, 0), a - Vector3(0, 0.03, 0), trim, Vector3(side, 0, 0))
	# transom board
	var tz := STERN_Z
	var tw := half_width(tz)
	var tk := keel_y(tz)
	var ts := sheer_y(tz)
	var tpts := []
	for i in 11:
		var t := float(i) / 10.0
		tpts.append(_section_point(tz, t, 0.0))
	for i in 10:
		var p0: Vector3 = tpts[i]
		var p1: Vector3 = tpts[i + 1]
		var m0 := Vector3(-p0.x, p0.y, p0.z)
		var m1 := Vector3(-p1.x, p1.y, p1.z)
		Geo.quad(st, p0, p1, m1, m0, Color(0.09, 0.2, 0.23), Vector3.BACK)
		Geo.quad(st, p0 + Vector3(0, 0, 0.04), p1 + Vector3(0, 0, 0.04), m1 + Vector3(0, 0, 0.04), m0 + Vector3(0, 0, 0.04), trim, Vector3.FORWARD)
	Geo.box(st, Vector3(tw * 2.0 + 0.04, 0.07, 0.09), trim, Transform3D(Basis(), Vector3(0, ts + 0.04, tz + 0.02)))
	# floorboards
	for i in 9:
		var x := (i - 4) * 0.13
		Geo.box(st, Vector3(0.115, 0.03, 3.4 - absf(x) * 1.2), Color(0.48, 0.34, 0.2) * (0.9 + 0.1 * (i % 3)), Transform3D(Basis(), Vector3(x, -0.34, -0.2)))
	# thwarts (benches)
	for z in [1.25, -1.95]:
		var hw := half_width(z) - 0.04
		Geo.box(st, Vector3(hw * 2.0, 0.05, 0.3), trim, Transform3D(Basis(), Vector3(0, 0.2, z)))
		Geo.box(st, Vector3(0.08, 0.5, 0.08), dark_wood, Transform3D(Basis(), Vector3(0, -0.07, z)))
	# steering console
	var cz := -0.15
	Geo.box(st, Vector3(0.62, 0.95, 0.42), Color(0.12, 0.25, 0.28), Transform3D(Basis(), Vector3(0, 0.12, cz)))
	Geo.box(st, Vector3(0.66, 0.05, 0.5), trim, Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 0.64, cz - 0.04)))
	Geo.box(st, Vector3(0.5, 0.36, 0.03), Color(0.75, 0.82, 0.86) * 0.6, Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, 0.88, cz + 0.17)))
	# compass binnacle
	Geo.cylinder(st, 0.07, 0.06, 0.06, 10, Color(0.6, 0.45, 0.2), Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0.18, 0.67, cz - 0.04)))
	# coiled rope + fenders + oars
	for k in 3:
		Geo.lathe(st, [Vector2(0.16 - k * 0.025, -0.3 + k * 0.035), Vector2(0.18 - k * 0.025, -0.28 + k * 0.035), Vector2(0.16 - k * 0.025, -0.26 + k * 0.035)], 14, Color(0.7, 0.62, 0.45), Transform3D(Basis(), Vector3(0.35, 0.0, 1.9)))
	for side: float in [-1.0, 1.0]:
		Geo.cylinder(st, 0.09, 0.09, 0.4, 10, Color(0.85, 0.85, 0.82), Transform3D(Basis(), Vector3(side * (half_width(0.6) + 0.07), 0.0, 0.6)))
		Geo.limb(st, Vector3(side * 0.55, -0.22, -1.6), Vector3(side * 0.42, -0.2, 1.3), 0.025, 0.025, 6, trim)
		Geo.box(st, Vector3(0.12, 0.012, 0.5), trim, Transform3D(Basis(Vector3.UP, side * 0.04), Vector3(side * 0.41, -0.2, 1.5)))
	# lantern mast at bow
	Geo.cylinder(st, 0.03, 0.025, 0.95, 6, dark_wood, Transform3D(Basis(), Vector3(0, sheer_y(2.3) - 0.1, 2.3)))
	var lm := MeshInstance3D.new()
	lm.mesh = st.commit()
	lm.material_override = Geo.vc_material(0.8)
	add_child(lm)

	# lantern head
	var lst := Geo.begin()
	var lpos := Vector3(0, sheer_y(2.3) + 0.95, 2.3)
	Geo.cylinder(lst, 0.08, 0.06, 0.04, 8, Color(0.12, 0.12, 0.12), Transform3D(Basis(), lpos))
	Geo.cylinder(lst, 0.03, 0.07, 0.06, 8, Color(0.12, 0.12, 0.12), Transform3D(Basis(), lpos + Vector3(0, 0.2, 0)))
	var lantern := MeshInstance3D.new()
	lantern.mesh = lst.commit()
	lantern.material_override = Geo.vc_material(0.5, 0.6)
	add_child(lantern)
	var glow := MeshInstance3D.new()
	var gs := SphereMesh.new()
	gs.radius = 0.16
	gs.height = 0.32
	gs.radial_segments = 10
	gs.rings = 6
	glow.mesh = gs
	lantern_glow = ShaderMaterial.new()
	lantern_glow.shader = preload("res://shaders/glow.gdshader")
	lantern_glow.set_shader_parameter("intensity", 0.0)
	glow.material_override = lantern_glow
	glow.position = lpos + Vector3(0, 0.12, 0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	lantern_light = OmniLight3D.new()
	lantern_light.light_color = Color(1.0, 0.75, 0.45)
	lantern_light.omni_range = 14.0
	lantern_light.light_energy = 0.0
	lantern_light.position = lpos + Vector3(0, 0.12, 0)
	add_child(lantern_light)

func _hull_surface(stations: int, girth: int, inset: float, inside: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var cols := girth * 2 + 1 # from starboard gunwale through keel to port gunwale
	for i in stations + 1:
		var z := lerpf(STERN_Z, BOW_Z - 0.02, float(i) / stations)
		# cumulative girth from the keel, used as plank coordinate
		var cum := PackedFloat32Array([0.0])
		var prevp := _section_point(z, 0.0, inset)
		for k in range(1, girth + 1):
			var pk := _section_point(z, float(k) / girth, inset)
			cum.append(cum[k - 1] + pk.distance_to(prevp))
			prevp = pk
		for j in cols:
			var gi := absi(j - girth)
			var p := _section_point(z, float(gi) / girth, inset)
			if j < girth:
				p.x = -p.x
			verts.append(p)
			uvs.append(Vector2(z, cum[gi]))
	# normals by finite differences on the grid
	norms.resize(verts.size())
	for i in stations + 1:
		for j in cols:
			var a := verts[i * cols + mini(j + 1, cols - 1)] - verts[i * cols + maxi(j - 1, 0)]
			var b := verts[mini(i + 1, stations) * cols + j] - verts[maxi(i - 1, 0) * cols + j]
			var n := a.cross(b).normalized()
			# outward = away from the hull centre line
			var p := verts[i * cols + j]
			var outward := Vector3(p.x, minf(p.y - 0.3, 0.0), 0.0)
			if n.dot(outward) < 0.0:
				n = -n
			if inside:
				n = -n
			norms[i * cols + j] = n
	for i in stations:
		for j in cols - 1:
			var a := i * cols + j
			var b := a + 1
			var c := a + cols
			var d := c + 1
			for tri in [[a, b, c], [b, d, c]]:
				var pa := verts[tri[0]]
				var pb := verts[tri[1]]
				var pc := verts[tri[2]]
				var avg := norms[tri[0]] + norms[tri[1]] + norms[tri[2]]
				if (pb - pa).cross(pc - pa).dot(avg) > 0.0:
					idx.append_array([tri[0], tri[2], tri[1]])
				else:
					idx.append_array([tri[0], tri[1], tri[2]])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _build_fittings() -> void:
	# steering wheel on the console's sloped face
	wheel = Node3D.new()
	wheel.position = Vector3(0, 0.86, -0.4)
	wheel.rotation.x = -0.5
	add_child(wheel)
	var wheel_spin := Node3D.new()
	wheel_spin.name = "Spin"
	wheel.add_child(wheel_spin)
	var st := Geo.begin()
	var wood := Color(0.45, 0.28, 0.15)
	var segs := 20
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		Geo.limb(st, Vector3(cos(a0) * 0.22, sin(a0) * 0.22, 0), Vector3(cos(a1) * 0.22, sin(a1) * 0.22, 0), 0.018, 0.018, 6, wood)
	for k in 6:
		var a := TAU * k / 6.0
		Geo.limb(st, Vector3.ZERO, Vector3(cos(a) * 0.3, sin(a) * 0.3, 0), 0.012, 0.016, 5, wood)
		Geo.sphere(st, Vector3(0.022, 0.022, 0.022), 4, 6, wood * 0.8, Transform3D(Basis(), Vector3(cos(a) * 0.31, sin(a) * 0.31, 0)))
	Geo.cylinder(st, 0.045, 0.045, 0.06, 10, Color(0.55, 0.45, 0.2), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.03)))
	var wm := MeshInstance3D.new()
	wm.mesh = st.commit()
	wm.material_override = Geo.vc_material(0.55, 0.1)
	wheel_spin.add_child(wm)

	# outboard engine on the transom, pivots with the rudder
	engine_pivot = Node3D.new()
	engine_pivot.position = Vector3(0, sheer_y(STERN_Z) - 0.05, STERN_Z - 0.12)
	add_child(engine_pivot)
	var est := Geo.begin()
	var body := Color(0.16, 0.17, 0.18)
	Geo.lathe(est, [Vector2(0.01, 0.15), Vector2(0.2, 0.18), Vector2(0.24, 0.35), Vector2(0.23, 0.55), Vector2(0.15, 0.66), Vector2(0.01, 0.68)], 12, body, Transform3D(Basis().scaled(Vector3(0.85, 1, 1.25)), Vector3(0, 0, -0.08)))
	Geo.box(est, Vector3(0.1, 0.75, 0.16), body, Transform3D(Basis(), Vector3(0, -0.2, -0.08)))
	Geo.box(est, Vector3(0.22, 0.12, 0.3), Color(0.2, 0.2, 0.2), Transform3D(Basis(), Vector3(0, -0.6, -0.12)))
	Geo.limb(est, Vector3(0, 0.35, -0.02), Vector3(0, 0.38, 0.45), 0.02, 0.025, 6, Color(0.1, 0.1, 0.1))
	Geo.box(est, Vector3(0.2, 0.05, 0.12), Color(0.75, 0.6, 0.15), Transform3D(Basis(), Vector3(0, 0.45, -0.25)))
	var em := MeshInstance3D.new()
	em.mesh = est.commit()
	em.material_override = Geo.vc_material(0.45, 0.3)
	engine_pivot.add_child(em)
	prop = Node3D.new()
	prop.position = Vector3(0, -0.62, -0.3)
	engine_pivot.add_child(prop)
	var pst := Geo.begin()
	for k in 3:
		var a := TAU * k / 3.0
		Geo.box(pst, Vector3(0.05, 0.16, 0.012), Color(0.6, 0.55, 0.4), Transform3D(Basis(Vector3.FORWARD, a).rotated(Vector3.UP, 0.4), Basis(Vector3.FORWARD, a) * Vector3(0, 0.08, 0)))
	var pm := MeshInstance3D.new()
	pm.mesh = pst.commit()
	pm.material_override = Geo.vc_material(0.3, 0.8)
	prop.add_child(pm)

	sailor = Sailor.new()
	sailor.elder = elder_skipper
	sailor.name = "Skipper"
	sailor.position = Vector3(0, -0.32, -0.86)
	add_child(sailor)
	sailor.setup(self)

func _build_particles() -> void:
	spray = GPUParticles3D.new()
	spray.amount = 90
	spray.lifetime = 1.1
	spray.emitting = false
	spray.local_coords = false
	spray.position = Vector3(0, 0.1, 2.3)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.5, 0.05, 0.2)
	pm.direction = Vector3(0, 1, 0.3)
	pm.spread = 55.0
	pm.initial_velocity_min = 2.5
	pm.initial_velocity_max = 5.5
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	var curve := CurveTexture.new()
	var c := Curve.new()
	c.add_point(Vector2(0, 0.4))
	c.add_point(Vector2(0.3, 1.0))
	c.add_point(Vector2(1, 0.0))
	curve.curve = c
	pm.scale_curve = curve
	spray.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = preload("res://textures/droplets.png")
	m.albedo_color = Color(0.92, 0.96, 1.0, 0.8)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	q.material = m
	spray.draw_pass_1 = q
	spray.visibility_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 8, 12))
	add_child(spray)

	# propeller wash: spray thrown up and aft by the outboard, scales with throttle
	wash = GPUParticles3D.new()
	wash.amount = 30
	wash.lifetime = 0.75
	wash.local_coords = false
	_wash_mat = ParticleProcessMaterial.new()
	_wash_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_wash_mat.emission_sphere_radius = 0.18
	_wash_mat.direction = Vector3(0, 0.55, -1)
	_wash_mat.spread = 34.0
	_wash_mat.initial_velocity_min = 1.0
	_wash_mat.initial_velocity_max = 2.5
	_wash_mat.gravity = Vector3(0, -9.8, 0)
	_wash_mat.damping_min = 0.5
	_wash_mat.damping_max = 1.5
	_wash_mat.scale_min = 0.5
	_wash_mat.scale_max = 1.4
	_wash_mat.scale_curve = curve
	wash.process_material = _wash_mat
	var wq := QuadMesh.new()
	wq.size = Vector2(0.34, 0.34)
	var wm := StandardMaterial3D.new()
	wm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_texture = preload("res://textures/droplets.png")
	wm.albedo_color = Color(0.9, 0.95, 0.97, 0.6)
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	wq.material = wm
	wash.draw_pass_1 = wq
	wash.visibility_aabb = AABB(Vector3(-6, -3, -10), Vector3(12, 8, 14))
	wash.position = Vector3(0, -0.45, -0.25)
	wash.emitting = false
	engine_pivot.add_child(wash)

	exhaust = GPUParticles3D.new()
	exhaust.amount = 24
	exhaust.lifetime = 1.6
	exhaust.local_coords = false
	var em := ParticleProcessMaterial.new()
	em.direction = Vector3(0, 1, -1)
	em.spread = 20.0
	em.initial_velocity_min = 0.4
	em.initial_velocity_max = 0.9
	em.gravity = Vector3(0, 0.3, 0)
	em.scale_min = 0.5
	em.scale_max = 1.2
	em.scale_curve = curve
	exhaust.process_material = em
	var eq := QuadMesh.new()
	eq.size = Vector2(0.25, 0.25)
	var emat := StandardMaterial3D.new()
	emat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	emat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	emat.albedo_texture = preload("res://textures/spray.png")
	emat.albedo_color = Color(0.5, 0.52, 0.55, 0.18)
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eq.material = emat
	exhaust.draw_pass_1 = eq
	exhaust.position = Vector3(0, 0.25, -0.3)
	exhaust.visibility_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 6, 8))
	engine_pivot.add_child(exhaust)

# ------------------------------------------------------------------ simulation
func forward() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))

func right() -> Vector3:
	# starboard side (boat local -X)
	return Vector3(-cos(yaw), 0.0, sin(yaw))

func place(p: Vector3, y: float) -> void:
	yaw = y
	vel = Vector3.ZERO
	yaw_rate = 0.0
	global_position = Vector3(p.x, Ocean.height(p.x, p.z), p.z)
	heave = global_position.y
	heave_v = 0.0
	pitch = 0.0
	roll = 0.0
	pitch_v = 0.0
	roll_v = 0.0
	_apply_transform()

func simulate(delta: float) -> void:
	delta = clampf(delta, 0.0, 1.0 / 20.0)
	_collision_cooldown = maxf(_collision_cooldown - delta, 0.0)
	_slam_cooldown = maxf(_slam_cooldown - delta, 0.0)
	var t_in := throttle_input if controls_enabled else 0.0
	var s_in := steer_input if controls_enabled else 0.0
	throttle = move_toward(throttle, clampf(t_in, -1.0, 1.0), delta * 1.2)
	steer = move_toward(steer, clampf(s_in, -1.0, 1.0), delta * 2.6)

	var f := forward()
	var r := right()
	var v_long := vel.dot(f)
	var v_lat := vel.dot(r)
	var thrust := throttle * MAX_THRUST * (1.0 if throttle >= 0.0 else 0.45)
	# propeller loses grip when the stern is lifted out of the water
	var stern_world := to_global(Vector3(0, -0.5, STERN_Z))
	var stern_depth := Ocean.height(stern_world.x, stern_world.z) - stern_world.y
	thrust *= clampf(0.35 + stern_depth * 1.6, 0.2, 1.0)
	var drag_long := 70.0 * v_long + 40.0 * v_long * absf(v_long)
	var drag_lat := 900.0 * v_lat + 420.0 * v_lat * absf(v_lat)
	var force := f * (thrust - drag_long) - r * drag_lat
	# wave slope makes the boat surf/drift downhill; storm wind pushes
	var n := Ocean.normal(global_position.x, global_position.z)
	force += Vector3(n.x, 0.0, n.z) * MASS * 9.81 * 0.32
	var wind := Vector3(0.6, 0, 0.8) * 160.0 * Ocean.storm
	force += wind
	vel += force / MASS * delta
	vel.y = 0.0

	# rudder: effective with flow over it (boat speed + prop wash)
	var flow := v_long + throttle * 2.2
	var yaw_acc := -steer * (0.085 * flow) - yaw_rate * 1.7
	yaw_acc += -v_lat * 0.02 # weather-vaning
	yaw_rate += yaw_acc * delta

	var old_pos := global_position
	var old_yaw := yaw
	var new_pos := old_pos + vel * delta
	var new_yaw := wrapf(yaw + yaw_rate * delta, -PI, PI)
	var hit := _hull_contact(new_pos, new_yaw)
	if hit.length() > 0.0:
		# try sliding: drop the velocity component into the obstacle
		var push := hit.normalized()
		var into := vel.dot(-push)
		var strength := maxf(into, 0.0)
		if into > 0.0:
			vel += push * into * 1.2
		vel *= 0.86
		yaw_rate *= 0.5
		new_pos = old_pos + vel * delta + push * 0.02
		if _hull_contact(new_pos, new_yaw).length() > 0.0:
			new_yaw = old_yaw
			if _hull_contact(new_pos, new_yaw).length() > 0.0:
				new_pos = old_pos + push * 0.05
				if _hull_contact(old_pos, old_yaw).length() == 0.0 and _hull_contact(new_pos, new_yaw).length() > 0.0:
					new_pos = old_pos
				vel = push * 0.3
				yaw_rate = 0.0
		if strength > 0.6 and _collision_cooldown <= 0.0:
			_collision_cooldown = 0.6
			bumped.emit(strength)
	yaw = new_yaw
	speed = vel.length()

	# buoyancy: 4 probes
	var b := Basis(Vector3.UP, yaw)
	var bow := new_pos + b * Vector3(0, 0, 2.1)
	var stern := new_pos + b * Vector3(0, 0, -2.0)
	var port := new_pos + b * Vector3(0.85, 0, -0.1)
	var stbd := new_pos + b * Vector3(-0.85, 0, -0.1)
	var hb := Ocean.height(bow.x, bow.z)
	var hs := Ocean.height(stern.x, stern.z)
	var hp := Ocean.height(port.x, port.z)
	var hsb := Ocean.height(stbd.x, stbd.z)
	var hc := Ocean.height(new_pos.x, new_pos.z)
	var target_heave := (hb + hs + hp + hsb + hc * 2.0) / 6.0 - 0.02 + speed * 0.012
	var target_pitch := -atan2(hb - hs, 4.1) - clampf(v_long, -3.0, 11.0) * 0.007 - throttle * 0.02
	var target_roll := atan2(hp - hsb, 1.7) + clampf(yaw_rate * v_long * 0.045, -0.2, 0.2)
	var prev_hv := heave_v
	heave_v += ((target_heave - heave) * 46.0 - heave_v * 8.0) * delta
	heave += heave_v * delta
	heave_acc = (heave_v - prev_hv) / maxf(delta, 0.0001)
	pitch_v += ((target_pitch - pitch) * 26.0 - pitch_v * 5.0) * delta
	pitch += pitch_v * delta
	roll_v += ((target_roll - roll) * 20.0 - roll_v * 3.2) * delta
	roll += roll_v * delta
	pitch = clampf(pitch, -0.6, 0.6)
	roll = clampf(roll, -0.6, 0.6)
	if not is_finite(heave) or not is_finite(pitch) or not is_finite(roll):
		heave = Ocean.height(new_pos.x, new_pos.z)
		heave_v = 0.0; pitch = 0.0; pitch_v = 0.0; roll = 0.0; roll_v = 0.0
	# bow slam: pitch velocity reversal while fast
	if _slam_cooldown <= 0.0 and speed > 4.0 and pitch_v > 0.45 and _prev_pitch_v <= 0.45:
		_slam_cooldown = 0.7
		slammed.emit(clampf(pitch_v * speed * 0.12, 0.0, 1.0))
		spray.restart()
		spray.emitting = true
	_prev_pitch_v = pitch_v
	global_position = Vector3(new_pos.x, heave, new_pos.z)
	_apply_transform()
	_animate_parts(delta)

func _apply_transform() -> void:
	basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)

func _animate_parts(delta: float) -> void:
	if wheel:
		var spin := wheel.get_node("Spin") as Node3D
		spin.rotation.z = steer * 2.4
	if engine_pivot:
		engine_pivot.rotation.y = -steer * 0.45
	if prop:
		prop.rotate_z(delta * throttle * 60.0)
	if exhaust:
		exhaust.amount_ratio = clampf(0.3 + absf(throttle), 0.0, 1.0)
	if wash:
		var at := absf(throttle)
		var p := wash.global_position
		var submerged := Ocean.height(p.x, p.z) > p.y - 0.25
		wash.emitting = at > 0.12 and submerged and controls_enabled
		wash.amount_ratio = clampf(at, 0.0, 1.0)
		_wash_mat.initial_velocity_min = 1.0 + at * 2.0 + speed * 0.15
		_wash_mat.initial_velocity_max = 2.5 + at * 3.5 + speed * 0.25
		# a low rooster tail of droplets kicked up and aft (forward when reversing)
		_wash_mat.direction = Vector3(0, 0.85, -1.0 if throttle >= 0.0 else 1.0)

## Returns a push-out vector if the hull at (p, y) intersects land, rocks or docks.
func _hull_contact(p: Vector3, y: float) -> Vector3:
	var b := Basis(Vector3.UP, y)
	var push := Vector3.ZERO
	for lp in HULL_PROBES:
		var wp: Vector3 = p + b * (lp as Vector3)
		var h := Terrain.height(wp.x, wp.z)
		if h > -0.55:
			var away := Vector3(p.x - wp.x, 0, p.z - wp.z)
			var tn := Terrain.normal(wp.x, wp.z)
			var downhill := Vector3(tn.x, 0, tn.z)
			var dir := (away.normalized() * 0.4 + downhill.normalized() * 0.6)
			if dir.length() < 0.01:
				dir = away
			push += dir.normalized() * (h + 0.55 + 0.1)
		if world:
			push += _dock_push(wp)
	if world and world.has_method("stack_push"):
		push += world.stack_push(p, 1.4)
	return push

func _dock_push(p: Vector3) -> Vector3:
	var docks: Dictionary = world.get("docks")
	if docks == null:
		return Vector3.ZERO
	for k in docks:
		var d: Dictionary = docks[k]
		if not d.has("seg_a"):
			continue
		var a: Vector3 = d["seg_a"]
		var c: Vector3 = d["seg_b"]
		var ab := Vector2(c.x - a.x, c.z - a.z)
		var ap := Vector2(p.x - a.x, p.z - a.z)
		var t := clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var closest := Vector2(a.x, a.z) + ab * t
		var diff := Vector2(p.x, p.z) - closest
		var rr := 1.35
		if diff.length() < rr:
			var dn := diff.normalized() if diff.length() > 0.001 else Vector2(1, 0)
			return Vector3(dn.x, 0, dn.y) * (rr - diff.length())
	return Vector3.ZERO

func set_lantern(on: float) -> void:
	lantern_light.light_energy = on * 1.6
	lantern_glow.set_shader_parameter("intensity", on * 1.3)

func save_state() -> Dictionary:
	return {"x": global_position.x, "z": global_position.z, "yaw": yaw}
