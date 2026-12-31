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
const SKIFF_SCENE := preload("res://models/skiff.glb")
const HULL_PROBES := [Vector3(0, 0, 2.6), Vector3(0.55, 0, 1.8), Vector3(-0.55, 0, 1.8), Vector3(0.95, 0, 0.2), Vector3(-0.95, 0, 0.2),
	Vector3(0.8, 0, -2.3), Vector3(-0.8, 0, -2.3), Vector3(0, 0, -2.45)]

var throttle := 0.0 # -1..1 (reverse limited)
var steer := 0.0 # -1..1, positive = starboard (right)
var throttle_input := 0.0
var steer_input := 0.0
var controls_enabled := true
var elder_skipper := false
## fleet (1.1): which boat this is, and its hull envelope scale (width, height, length) over the skiff lines
var boat_id := "sterne"
var hs := Vector3.ONE
var mass := MASS
var thrust_k := 1.0
var turn_k := 1.0
var gun: Node3D # yaw pivot (null if unarmed)
var gun_barrel: Node3D # pitch pivot
var muzzle: Node3D
var helm_stand := Vector3(0, -0.32, -0.86)
var _model: Node3D
var _fleet := false
var _rudder_base := Basis()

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
## external pushes for one step (creature hits, tentacle grip, cannon recoil); cleared each step
var ext_force := Vector3.ZERO
var heave_offset := 0.0 # squid grip pulls the hull down
var roll_offset := 0.0
var drag_extra := 0.0 # 0..1 grip slows the boat

var wheel: Node3D
var engine_pivot: Node3D
var prop: Node3D
var lantern_light: OmniLight3D
var lantern_glow: ShaderMaterial
var _skiff: Node3D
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
	var def: Dictionary = Game.boat_def(boat_id)
	hs = def["scale"]
	apply_stats()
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

## Mass, thrust and turning from the boat type and its upgrades (called again after a shop upgrade).
func apply_stats() -> void:
	var vol := hs.x * hs.y * hs.z
	# heavier boats: more mass, and thrust grows with it so the top speed comes from the type
	mass = MASS * sqrt(vol)
	thrust_k = Game.thrust_mul(boat_id) * sqrt(vol)
	turn_k = float(Game.boat_def(boat_id)["turn"])

func _build_hull() -> void:
	# Clinker skiff modelled and baked in Blender (tools/build_skiff.py -> models/skiff.glb).
	# Its outer skin follows half_width / keel_y / sheer_y, so buoyancy, the water-body mask
	# and the hull foam still match the visible hull. Fleet boats (tools/build_fleet.py) use the
	# same lines scaled by hs.
	var path := "res://models/fleet/%s.glb" % boat_id
	if boat_id != "sterne" and ResourceLoader.exists(path):
		_model = (load(path) as PackedScene).instantiate() as Node3D
		_fleet = true
	else:
		_model = SKIFF_SCENE.instantiate() as Node3D
		if boat_id != "sterne":
			# placeholder until the fleet model exists: the skiff stretched to the type's lines
			_model.scale = hs
	_skiff = _model
	_model.name = "Model"
	add_child(_model)

	# the lantern head is part of the glb; glow and light sit in its glass globe
	var lpos := Vector3(0, sheer_y(2.3) + 0.95, 2.3) * hs
	var ln := _model.find_child("LanternLight", true, false) as Node3D
	if _fleet and ln:
		lpos = _model.transform * _node_pos(ln) - Vector3(0, 0.12, 0)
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

var _wet := -1.0
var _wet_mats: Array = [] # [material, base roughness, base albedo]

## Rain and spray: the deck darkens and turns glossy.
func set_wetness(w: float) -> void:
	if absf(w - _wet) < 0.03:
		return
	_wet = w
	if _wet_mats.is_empty():
		for n in _model.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i) as BaseMaterial3D
				if m == null:
					continue
				var d := m.duplicate() as BaseMaterial3D
				mi.set_surface_override_material(i, d)
				_wet_mats.append([d, d.roughness, d.albedo_color])
	for e: Array in _wet_mats:
		var m2: BaseMaterial3D = e[0]
		m2.roughness = float(e[1]) * lerpf(1.0, 0.5, w)
		var c: Color = e[2]
		m2.albedo_color = Color(c.r, c.g, c.b, c.a) * Color(1, 1, 1).lerp(Color(0.72, 0.73, 0.75), w)

func _build_fittings() -> void:
	if _fleet:
		_build_fleet_fittings()
		return
	# steering wheel on the console's sloped face
	wheel = Node3D.new()
	helm_stand = Vector3(0, -0.32 * hs.y, -0.86 * hs.z)
	wheel.position = helm_stand + Vector3(0, 1.18, 0.46)
	wheel.rotation.x = -0.5
	add_child(wheel)
	var wheel_spin := Node3D.new()
	wheel_spin.name = "Spin"
	wheel.add_child(wheel_spin)
	_adopt_part(_skiff, "WheelSpin", wheel_spin)
	if boat_id != "sterne":
		wheel_spin.get_child(0).scale = Vector3.ONE

	# outboard engine on the transom, pivots with the rudder
	engine_pivot = Node3D.new()
	engine_pivot.position = Vector3(0, sheer_y(STERN_Z) - 0.05, STERN_Z - 0.12) * hs
	add_child(engine_pivot)
	_adopt_part(_skiff, "Outboard", engine_pivot)
	if boat_id != "sterne":
		engine_pivot.scale = hs
	prop = Node3D.new()
	prop.position = Vector3(0, -0.62, -0.3)
	engine_pivot.add_child(prop)
	_adopt_part(engine_pivot, "Prop", prop)
	_rudder_base = engine_pivot.basis
	_add_sailor()

func _add_sailor() -> void:
	sailor = SailorReal.new()
	sailor.elder = elder_skipper
	sailor.name = "Skipper"
	sailor.position = helm_stand
	add_child(sailor)
	sailor.setup(self)

## Position of a glb node relative to the model root.
func _node_pos(n: Node3D) -> Vector3:
	return _node_xform(n).origin

func _node_xform(n: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != null and p != _model:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t

## Fleet boats: wheel, rudder, prop and gun pivots come from the glb's authored origins.
func _build_fleet_fittings() -> void:
	var hsn := _model.find_child("HelmStand", true, false) as Node3D
	if hsn:
		helm_stand = _node_pos(hsn)
	wheel = Node3D.new()
	add_child(wheel)
	var wheel_spin := Node3D.new()
	wheel_spin.name = "Spin"
	wheel.add_child(wheel_spin)
	var ws := _model.find_child("WheelSpin", true, false) as Node3D
	if ws:
		wheel.transform = _node_xform(ws)
		_adopt_part(_model, "WheelSpin", wheel_spin)
	else:
		wheel.position = helm_stand + Vector3(0, 1.18, 0.46)
		wheel.rotation.x = -0.5
	engine_pivot = _pivot_from("Rudder")
	if engine_pivot == null:
		engine_pivot = Node3D.new()
		engine_pivot.position = Vector3(0, keel_y(STERN_Z) * hs.y + 0.2, STERN_Z * hs.z)
		add_child(engine_pivot)
	_rudder_base = engine_pivot.basis
	prop = _pivot_from("Prop")
	gun = _pivot_from("Gun")
	if gun:
		gun_barrel = gun.find_child("GunBarrel", true, false) as Node3D
		muzzle = gun.find_child("Muzzle", true, false) as Node3D
	_add_sailor()

## Re-parents a glb node under a pivot placed at its origin (keeps its look, lets us animate it).
func _pivot_from(part: String) -> Node3D:
	var n := _model.find_child(part, true, false) as Node3D
	if n == null:
		return null
	var pv := Node3D.new()
	pv.name = part + "Pivot"
	pv.transform = _node_xform(n)
	add_child(pv)
	n.get_parent().remove_child(n)
	pv.add_child(n)
	n.transform = Transform3D.IDENTITY
	return pv

## Moves a node of the skiff glb under an animated pivot, keeping its authored origin
## (the glb places the WheelSpin / Outboard / Prop origins exactly on these pivots).
func _adopt_part(root: Node, part: String, new_parent: Node3D) -> void:
	var n := root.find_child(part, true, false) as Node3D
	if n == null:
		push_warning("skiff.glb: missing node " + part)
		return
	n.get_parent().remove_child(n)
	new_parent.add_child(n)
	n.transform = Transform3D.IDENTITY

func _build_particles() -> void:
	spray = GPUParticles3D.new()
	spray.amount = 90
	spray.lifetime = 1.1
	spray.emitting = false
	spray.local_coords = false
	spray.position = Vector3(0, 0.1, 2.3) * hs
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
	if _fleet:
		wash.position = (prop.position if prop else engine_pivot.position) + Vector3(0, 0.1, -0.3)
		add_child(wash)
	else:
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
	exhaust.position = Vector3(0, 0.08, -0.27)
	exhaust.visibility_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 6, 8))
	var exn := _model.find_child("Exhaust", true, false) as Node3D if _fleet else null
	if exn:
		exhaust.position = _node_pos(exn)
		add_child(exhaust)
	else:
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
	var thrust := throttle * MAX_THRUST * thrust_k * (1.0 if throttle >= 0.0 else 0.45)
	# propeller loses grip when the stern is lifted out of the water
	var stern_world := to_global(Vector3(0, -0.5 * hs.y, STERN_Z * hs.z))
	var stern_depth := Ocean.height(stern_world.x, stern_world.z) - stern_world.y
	thrust *= clampf(0.35 + stern_depth * 1.6, 0.2, 1.0)
	var dk := mass / MASS
	var drag_long := (70.0 * v_long + 40.0 * v_long * absf(v_long)) * dk
	var drag_lat := (900.0 * v_lat + 420.0 * v_lat * absf(v_lat)) * dk
	var force := f * (thrust - drag_long) - r * drag_lat
	# wave slope makes the boat surf/drift downhill; storm wind pushes
	var n := Ocean.normal(global_position.x, global_position.z)
	force += Vector3(n.x, 0.0, n.z) * mass * 9.81 * 0.32 / hs.z
	var wind := Vector3(0.6, 0, 0.8) * 160.0 * Ocean.storm
	force += wind
	vel += (force + ext_force) / mass * delta
	ext_force = Vector3.ZERO
	vel.y = 0.0
	if drag_extra > 0.0:
		vel *= 1.0 - clampf(drag_extra, 0.0, 1.0) * delta * 2.0

	# rudder: effective with flow over it (boat speed + prop wash)
	var flow := v_long + throttle * 2.2
	var yaw_acc := -steer * (0.085 * flow) * turn_k / hs.z - yaw_rate * 1.7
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
	var bow := new_pos + b * Vector3(0, 0, 2.1 * hs.z)
	var stern := new_pos + b * Vector3(0, 0, -2.0 * hs.z)
	var port := new_pos + b * Vector3(0.85 * hs.x, 0, -0.1)
	var stbd := new_pos + b * Vector3(-0.85 * hs.x, 0, -0.1)
	var hb := Ocean.height(bow.x, bow.z)
	var hst := Ocean.height(stern.x, stern.z)
	var hp := Ocean.height(port.x, port.z)
	var hsb := Ocean.height(stbd.x, stbd.z)
	var hc := Ocean.height(new_pos.x, new_pos.z)
	var target_heave := (hb + hst + hp + hsb + hc * 2.0) / 6.0 + (hs.y - 1.0) * 0.12 + heave_offset - 0.02 + speed * 0.012
	var target_pitch := -atan2(hb - hst, 4.1 * hs.z) - clampf(v_long, -3.0, 11.0) * 0.007 - throttle * 0.02
	var target_roll := atan2(hp - hsb, 1.7 * hs.x) + roll_offset + clampf(yaw_rate * v_long * 0.045, -0.2, 0.2)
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
		engine_pivot.basis = _rudder_base * Basis(Vector3.UP, -steer * 0.45)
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
		var wp: Vector3 = p + b * ((lp as Vector3) * hs)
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
		push += world.stack_push(p, 1.4 * hs.z)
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
		var rr := 1.35 * hs.x
		if diff.length() < rr:
			var dn := diff.normalized() if diff.length() > 0.001 else Vector2(1, 0)
			return Vector3(dn.x, 0, dn.y) * (rr - diff.length())
	return Vector3.ZERO

func set_lantern(on: float) -> void:
	lantern_light.omni_range = Game.light_range(boat_id)
	lantern_light.light_energy = on * 1.6 * (1.0 + 0.15 * Game.upgrade_level(boat_id, "light"))
	lantern_glow.set_shader_parameter("intensity", on * 1.3)

func save_state() -> Dictionary:
	return {"x": global_position.x, "z": global_position.z, "yaw": yaw}

## Boat transform with the hull scale: its inverse maps world points into the skiff's unit lines
## (the water shader's cut-out mask and hull foam use the skiff envelope).
func hull_xform() -> Transform3D:
	return global_transform * Transform3D(Basis.from_scale(hs), Vector3.ZERO)

## Instant push (creature ram etc.): impulse in N·s, applied to the velocity.
func apply_impulse(imp: Vector3, spin := 0.0) -> void:
	imp.y = 0.0
	vel += imp / mass
	yaw_rate += spin
	roll_v += (imp.dot(right()) / mass) * 0.8
	pitch_v -= 0.15 * imp.length() / mass
