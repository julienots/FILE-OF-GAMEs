class_name GiantSquid
extends Node3D
## "La Mère-Encre": giant squid. Follows the boat deep down (bubbles, rumble), surfaces behind it,
## chases arms-first, slams tentacles on the hull or grabs the boat; retreats in a cloud of ink when
## hurt, scared by a flare, out-run for long enough, or when the boat reaches light / the port.

enum S { APPROACH, SURFACE, CHASE, SLAM, GRAB, RETREAT }

signal state_changed(s: int)

const MODEL_PATH := "res://models/creatures/squid.glb"
const MAX_HP := 600.0
const RETREAT_DAMAGE := 210.0 # damage taken in one encounter that makes her give up
const PATIENCE := 80.0
const MAX_ATTACKS := 4 # then she tires and sinks back (an unarmed boat survives one encounter)

var director: Node
var boat: Boat
var state := S.APPROACH
var hp := MAX_HP
var done := false
var heading := 0.0
var speed := 0.0
var depth := 12.0
var grip_escape := 0.0
var _t := 0.0
var _state_t := 0.0
var _enc_damage := 0.0
var _grip_damage := 0.0
var _attack_cd := 3.0
var _scared := 0.0
var _rng := RandomNumberGenerator.new()
var _slam_chain := 0
var _slam_hit := false
var _grab_side := 1.0
var _bubbles: GPUParticles3D
var _seen := false
var _attacks := 0

var _model: Node3D
var _skel: Skeleton3D
var _chains: Array = [] # [{bones:[], axis:[], rest:[], dir_model:Vector3, kind:"arm"|"tent"}]
var _mantle: Array[int] = []
var _mantle_axis: Array[Vector3] = []
var _fins: Array[int] = []
var _rest: Dictionary = {}
## the model's arms point towards -Z (mantle tip +Z); she hunts arms-first, so the node faces its
## heading with the arms leading
var arms_axis := Vector3.BACK
var _model_yaw := 0.0 # 0 = mantle leads (model arms point -Z), PI = arms lead

func spawn(p: Vector3) -> void:
	_rng.randomize()
	_build_model()
	_build_bubbles()
	heading = boat.yaw
	global_position = Vector3(p.x, Ocean.height(p.x, p.z) - depth, p.z)
	visible = true

func _build_model() -> void:
	if ResourceLoader.exists(MODEL_PATH):
		_model = (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
		add_child(_model)
		for n in _model.find_children("*", "Skeleton3D", true, false):
			_skel = n as Skeleton3D
		for n in _model.find_children("*", "MeshInstance3D", true, false):
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		CreatureMats.apply(_model, "squid")
	else:
		_model = _placeholder()
		add_child(_model)
	# she swims mantle-first (arms trailing) and turns arms-first to strike: _model_yaw blends
	_model.rotation.y = 0.0
	_tint(_model)
	if _skel == null:
		return
	for i in 8:
		_add_chain("arm_%d_" % i, 8, "arm")
	_add_chain("tent_L_", 12, "tent")
	_add_chain("tent_R_", 12, "tent")
	for i in 3:
		var b := _skel.find_bone("mantle_%d" % i)
		if b >= 0:
			_mantle.append(b)
			_mantle_axis.append(_local_axis(b, Vector3.RIGHT))
			_rest[b] = _skel.get_bone_rest(b).basis.get_rotation_quaternion()
	for nm in ["fin_L", "fin_R"]:
		var fb := _skel.find_bone(nm)
		if fb >= 0:
			_fins.append(fb)
			_rest[fb] = _skel.get_bone_rest(fb).basis.get_rotation_quaternion()

## Wet, deep maroon skin under the cold northern light (the baked albedo reads too pink here).
func _tint(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for si in mi.mesh.get_surface_count():
			var m := mi.get_active_material(si)
			if m is StandardMaterial3D:
				var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				d.albedo_color = Color(0.52, 0.37, 0.39)
				d.rim_enabled = true
				d.rim = 0.25
				d.rim_tint = 0.7
				d.metallic_specular = 0.6
				mi.set_surface_override_material(si, d)

func _add_chain(prefix: String, n: int, kind: String) -> void:
	var bones: Array[int] = []
	for i in n:
		var b := _skel.find_bone(prefix + str(i))
		if b < 0:
			break
		bones.append(b)
	if bones.size() < 2:
		return
	var up_axes: Array[Vector3] = []
	var side_axes: Array[Vector3] = []
	var rests: Array[Quaternion] = []
	var p0 := _skel.get_bone_global_rest(bones[0]).origin
	var p1 := _skel.get_bone_global_rest(bones[bones.size() - 1]).origin
	var dir_skel := (p1 - p0).normalized()
	# bend so the chain curls upward (out of the water) and sideways (around the hull)
	var up_skel := _model_to_skel(Vector3.UP)
	var side_skel := dir_skel.cross(up_skel).normalized()
	if side_skel.length() < 0.1:
		side_skel = _model_to_skel(Vector3.RIGHT)
	for b in bones:
		var gr := _skel.get_bone_global_rest(b).basis.orthonormalized()
		up_axes.append((gr.inverse() * side_skel).normalized()) # rotating about the side axis lifts the chain
		side_axes.append((gr.inverse() * up_skel).normalized()) # rotating about up swings it sideways
		rests.append(_skel.get_bone_rest(b).basis.get_rotation_quaternion())
	_chains.append({"bones": bones, "lift": up_axes, "swing": side_axes, "rest": rests, "kind": kind,
		"phase": _rng.randf() * TAU, "angle0": atan2(p0.x, p0.y)})

func _model_to_skel(v: Vector3) -> Vector3:
	var sk := _skel.global_transform.basis.orthonormalized()
	var mb := _model.global_transform.basis.orthonormalized()
	return ((sk.inverse() * mb) * v).normalized()

func _local_axis(b: int, model_axis: Vector3) -> Vector3:
	var gr := _skel.get_bone_global_rest(b).basis.orthonormalized()
	return (gr.inverse() * _model_to_skel(model_axis)).normalized()

func _placeholder() -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.12, 0.1)
	mat.roughness = 0.35
	var mantle := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.1
	cm.bottom_radius = 0.9
	cm.height = 5.0
	mantle.mesh = cm
	mantle.rotation.x = PI * 0.5
	mantle.position = Vector3(0, 0, 2.6)
	mantle.material_override = mat
	root.add_child(mantle)
	for i in 10:
		var arm := MeshInstance3D.new()
		var am := CylinderMesh.new()
		var long := i >= 8
		am.top_radius = 0.16
		am.bottom_radius = 0.03
		am.height = 10.0 if long else 3.5
		arm.mesh = am
		var a := TAU * i / 10.0
		arm.rotation.x = -PI * 0.5
		arm.position = Vector3(cos(a) * 0.35, sin(a) * 0.35, -am.height * 0.5)
		arm.material_override = mat
		root.add_child(arm)
	return root

func _build_bubbles() -> void:
	_bubbles = GPUParticles3D.new()
	_bubbles.amount = 60
	_bubbles.lifetime = 1.6
	_bubbles.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 4.0
	pm.direction = Vector3.UP
	pm.spread = 30.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 1.2
	pm.gravity = Vector3(0, -1.0, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.2
	_bubbles.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.6)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = preload("res://textures/droplets.png")
	m.albedo_color = Color(0.9, 0.95, 0.97, 0.55)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	q.material = m
	_bubbles.draw_pass_1 = q
	_bubbles.visibility_aabb = AABB(Vector3(-10, -4, -10), Vector3(20, 10, 20))
	_bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubbles.top_level = true
	_bubbles.emitting = false
	add_child(_bubbles)

# ------------------------------------------------------------------ queries
func targetable() -> bool:
	return state == S.CHASE or state == S.SLAM or state == S.GRAB or (state == S.SURFACE and _state_t > 0.8)

func hunting() -> bool:
	return state != S.RETREAT

func aim_point() -> Vector3:
	# the head / eyes, between mantle and arms
	return global_position + Vector3(0, 0.6, 0)

func hit_radius() -> float:
	return 3.2

func gripping() -> bool:
	return state == S.GRAB

# ------------------------------------------------------------------ AI
func _set_state(s: int) -> void:
	if state == S.GRAB and s != S.GRAB:
		_release()
	state = s
	_state_t = 0.0
	state_changed.emit(s)

func scare(t: float) -> void:
	_scared = t
	if state == S.GRAB or state == S.SLAM:
		_set_state(S.CHASE)
		_attack_cd = t
	elif state == S.APPROACH:
		_attack_cd = t

func take_damage(d: float, from: Vector3) -> void:
	if state == S.RETREAT:
		return
	hp -= d
	_enc_damage += d
	if state == S.GRAB:
		_grip_damage += d
		if _grip_damage >= 60.0:
			_set_state(S.CHASE)
			_attack_cd = 4.0
	if _enc_damage >= RETREAT_DAMAGE or hp <= 0.0:
		_retreat(true)

func _retreat(beaten: bool) -> void:
	_set_state(S.RETREAT)
	Fx.ink(get_parent(), global_position)
	Fx.splash(get_parent(), global_position, 3.0)
	if beaten and director:
		director.squid_repelled.emit()

func _release() -> void:
	boat.drag_extra = 0.0
	boat.heave_offset = 0.0
	boat.roll_offset = 0.0
	if director:
		director.grip_changed.emit(false)

func _process(delta: float) -> void:
	if boat == null or done:
		return
	var dt := clampf(delta, 0.0, 0.05)
	_t += dt
	_state_t += dt
	_attack_cd = maxf(_attack_cd - dt, 0.0)
	_scared = maxf(_scared - dt, 0.0)
	var pos := global_position
	var bpos := boat.global_position
	var to_boat := Vector3(bpos.x - pos.x, 0, bpos.z - pos.z)
	var dist := to_boat.length()
	var safe: bool = director != null and director.is_safe(Vector2(bpos.x, bpos.z))
	var reach := 9.0 + 2.5 * boat.hs.z
	var boat_top := 8.4 * Game.boat_speed_mul(boat.boat_id)
	var want_dir := to_boat
	var want_speed := 0.0
	var want_depth := depth
	if state != S.RETREAT and (safe or _t > PATIENCE + 30.0):
		_retreat(false)
	match state:
		S.APPROACH:
			# shadow in the deep: tail the boat, then come up behind it
			var behind := bpos - boat.forward() * (18.0 + boat.speed)
			want_dir = Vector3(behind.x - pos.x, 0, behind.z - pos.z)
			want_speed = boat.speed + 4.0
			want_depth = 11.0
			_bubbles.emitting = true
			_bubbles.global_position = Vector3(pos.x, Ocean.height(pos.x, pos.z) + 0.1, pos.z)
			if _state_t > 6.0 and want_dir.length() < 14.0 and _attack_cd <= 0.0:
				_set_state(S.SURFACE)
				Fx.splash(get_parent(), pos + Vector3(0, depth, 0), 4.0)
				if director and not _seen:
					_seen = true
					director.creature_seen.emit("squid")
		S.SURFACE:
			want_speed = boat.speed
			want_depth = 0.45
			_bubbles.emitting = false
			if _state_t > 1.8:
				_set_state(S.CHASE)
				_attack_cd = 1.5
		S.CHASE:
			want_speed = minf(boat_top * 0.86, 9.0) if dist > reach * 0.7 else boat.speed
			want_depth = 0.45
			if (_t > PATIENCE and dist > reach * 2.5) or (_attacks >= MAX_ATTACKS and _attack_cd <= 0.0):
				_retreat(false)
			elif dist < reach and _attack_cd <= 0.0 and _scared <= 0.0:
				if _rng.randf() < 0.4 and boat.speed < boat_top * 0.75:
					_grab_side = 1.0 if boat.to_local(pos).x > 0.0 else -1.0
					grip_escape = 0.0
					_grip_damage = 0.0
					_attacks += 1
					_set_state(S.GRAB)
					if director:
						director.grip_changed.emit(true)
				else:
					_slam_chain = _rng.randi() % maxi(_chains.size(), 1)
					_slam_hit = false
					_attacks += 1
					_set_state(S.SLAM)
		S.SLAM:
			want_speed = boat.speed * 0.9
			want_depth = 0.35
			# raise for 0.9 s, strike at 1.1 s
			if not _slam_hit and _state_t > 1.1:
				_slam_hit = true
				var hit_p := bpos - to_boat.normalized() * 1.0
				Fx.splash(get_parent(), hit_p, 2.0)
				if dist < reach + 2.0:
					boat.apply_impulse(to_boat.normalized() * 2200.0 * sqrt(boat.mass / Boat.MASS), _rng.randf_range(-0.6, 0.6))
					if director:
						director.boat_hit.emit(_rng.randf_range(14.0, 22.0), "squid")
			if _state_t > 1.8:
				_set_state(S.CHASE)
				_attack_cd = _rng.randf_range(2.5, 4.0)
		S.GRAB:
			# hang on the boat's side; the boat slows, lists and settles
			var side := boat.global_transform.basis.x.normalized() * _grab_side
			var hold := bpos + side * (Boat.half_width(0.0) * boat.hs.x + 2.6) - boat.forward() * 1.0
			global_position = global_position.lerp(Vector3(hold.x, pos.y, hold.z), clampf(dt * 4.0, 0.0, 1.0))
			pos = global_position
			heading = rotate_toward(heading, atan2(-side.x, -side.z), dt * 2.0)
			want_speed = 0.0
			want_depth = 0.5
			boat.drag_extra = 0.85
			boat.heave_offset = -0.12 * boat.hs.y
			boat.roll_offset = 0.16 * _grab_side
			if director:
				director.boat_hit.emit(3.5 * dt, "grip")
			# escape: full throttle and hard steering tear the arms loose
			var effort := (1.0 if boat.throttle_input > 0.7 else 0.25) * (1.6 if absf(boat.steer_input) > 0.4 else 0.7)
			grip_escape += effort * dt
			if grip_escape >= 3.2 or _state_t > 8.0:
				_set_state(S.CHASE)
				_attack_cd = 5.0
				boat.apply_impulse(boat.forward() * 1500.0 * sqrt(boat.mass / Boat.MASS))
		S.RETREAT:
			want_dir = -to_boat
			want_speed = 10.0
			want_depth = lerpf(0.5, 16.0, clampf(_state_t / 3.0, 0.0, 1.0))
			_bubbles.emitting = false
			if _state_t > 7.0:
				done = true
	# avoid land
	var ahead := pos + Vector3(sin(heading), 0, cos(heading)) * 14.0
	if Terrain.height(ahead.x, ahead.z) > -6.0 and state != S.GRAB:
		var tn := Terrain.normal(ahead.x, ahead.z)
		want_dir = Vector3(tn.x, 0, tn.z).normalized() * 2.0 + want_dir.normalized()
	if state != S.GRAB:
		if want_dir.length() > 0.01:
			heading = rotate_toward(heading, atan2(want_dir.x, want_dir.z), 1.2 * dt)
		speed = move_toward(speed, want_speed, dt * 4.0)
		pos += Vector3(sin(heading), 0, cos(heading)) * speed * dt
	depth = move_toward(depth, want_depth, dt * (5.0 if state == S.SURFACE else 2.0))
	var wy := Ocean.height(pos.x, pos.z)
	global_position = Vector3(pos.x, wy - depth, pos.z)
	basis = Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, sin(_t * 0.7) * 0.04)
	var arms_first := state == S.SLAM or state == S.GRAB
	_model_yaw = rotate_toward(_model_yaw, PI if arms_first else 0.0, dt * 2.2)
	if _model:
		_model.rotation.y = _model_yaw
	_animate(dt, dist)

func _animate(dt: float, dist: float) -> void:
	if _skel == null:
		return
	var swim := 1.0 + speed * 0.25
	for ci in _chains.size():
		var c: Dictionary = _chains[ci]
		var bones: Array = c["bones"]
		var n := bones.size()
		var is_tent: bool = c["kind"] == "tent"
		# per-chain pose as a lift profile: base bones rise, tip bones curl back down
		var base_lift := 0.0
		var tip_curl := 0.0
		var swing := 0.0
		if state == S.SLAM and ci == _slam_chain:
			var k := _state_t
			var up := smoothstep(0.0, 0.9, k) - smoothstep(0.9, 1.2, k) * 1.25
			base_lift = up * (0.9 if is_tent else 1.3)
			tip_curl = up * 0.4
		elif state == S.GRAB and not is_tent:
			# arms reach over the gunwale and hook down onto the deck edge
			base_lift = 0.9 + 0.08 * sin(_t * 3.0 + ci)
			tip_curl = -1.5
			swing = (float(ci % 4) - 1.5) * 0.12
		elif state == S.SURFACE:
			base_lift = 0.5 * sin(clampf(_state_t / 1.8, 0.0, 1.0) * PI)
		var nb := maxi(int(n * 0.4), 1)
		for i in n:
			var t := float(i) / maxf(n - 1, 1)
			# small per-bone undulation (it accumulates along the chain)
			var wave := sin(_t * swim * (2.0 if is_tent else 2.6) - t * 4.0 + float(c["phase"])) * (0.025 + 0.045 * t)
			var a_lift := (base_lift / nb if i < nb else tip_curl / maxf(n - nb, 1)) + wave * 0.6
			var a_swing := swing / n + wave * 0.4
			var q: Quaternion = (c["rest"][i] as Quaternion) * Quaternion(c["lift"][i], a_lift) * Quaternion(c["swing"][i], a_swing)
			_skel.set_bone_pose_rotation(bones[i], q)
	# mantle pulse (jet) and fin ripple
	for i in _mantle.size():
		var b: int = _mantle[i]
		var a := sin(_t * 1.6 - i * 0.8) * 0.05
		_skel.set_bone_pose_rotation(b, (_rest[b] as Quaternion) * Quaternion(_mantle_axis[i], a))
	for k in _fins.size():
		var fb: int = _fins[k]
		_skel.set_bone_pose_rotation(fb, (_rest[fb] as Quaternion) * Quaternion(Vector3.RIGHT, sin(_t * 2.4) * 0.35 * (1.0 if k == 0 else -1.0)))
