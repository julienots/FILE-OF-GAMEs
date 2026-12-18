class_name Shark
extends Node3D
## Northern porbeagle shark: patrols with its dorsal fin cutting the surface, circles the boat,
## charges the hull, flees when hurt or scared. Body animated by bending its spine bones.

enum S { PATROL, STALK, CHARGE, RETREAT, FLEE, DEAD }

const MODEL_PATH := "res://models/creatures/shark.glb"
const LENGTH := 3.6
const MAX_HP := 60.0

var director: Node
var boat: Boat
var state := S.PATROL
var hp := MAX_HP
var done := false
var heading := 0.0
var speed := 2.0
var depth := 0.35 # below the local wave surface (fin breaks the water at ~0.35)
var home := Vector3.ZERO
var _t := 0.0
var _state_t := 0.0
var _attacks := 0
var _circle_dir := 1.0
var _circle_r := 16.0
var _scared := 0.0
var _phase := 0.0
var _jaw := 0.0
var _roll := 0.0
var _rng := RandomNumberGenerator.new()
var _wp := Vector3.ZERO
var _seen := false

var _model: Node3D
var _skel: Skeleton3D
var _spine: Array[int] = []
var _spine_axis: Array[Vector3] = [] # model-space up axis expressed in each bone's local frame
var _jaw_bone := -1
var _jaw_axis := Vector3.RIGHT
var _pec: Array[int] = []
var _rest: Dictionary = {}

func spawn(p: Vector3, seed_v: int) -> void:
	_rng.seed = seed_v
	home = p
	heading = _rng.randf() * TAU
	_circle_dir = 1.0 if _rng.randf() < 0.5 else -1.0
	_wp = _pick_wp()
	_build_model()
	global_position = Vector3(p.x, Ocean.height(p.x, p.z) - depth, p.z)

# ------------------------------------------------------------------ model
func _build_model() -> void:
	if ResourceLoader.exists(MODEL_PATH):
		_model = (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
		add_child(_model)
		for n in _model.find_children("*", "Skeleton3D", true, false):
			_skel = n as Skeleton3D
		for n in _model.find_children("*", "MeshInstance3D", true, false):
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		CreatureMats.apply(_model, "shark")
	else:
		_model = _placeholder()
		add_child(_model)
	if _skel:
		for i in 8:
			var b := _skel.find_bone("spine_%d" % i)
			if b >= 0:
				_spine.append(b)
		var cb := _skel.find_bone("caudal")
		if cb >= 0:
			_spine.append(cb)
		for b in _spine:
			_spine_axis.append(_local_axis(b, Vector3.UP))
			_rest[b] = _skel.get_bone_rest(b).basis.get_rotation_quaternion()
		_jaw_bone = _skel.find_bone("jaw")
		if _jaw_bone >= 0:
			_jaw_axis = Vector3.RIGHT # build_creatures.py: jaw opens with a positive rotation about local X
			_rest[_jaw_bone] = _skel.get_bone_rest(_jaw_bone).basis.get_rotation_quaternion()
		for nm in ["pec_L", "pec_R"]:
			var pb := _skel.find_bone(nm)
			if pb >= 0:
				_pec.append(pb)
				_rest[pb] = _skel.get_bone_rest(pb).basis.get_rotation_quaternion()

## A model-space axis (shark faces +Z) expressed in a bone's local frame, so the bend works
## whatever the bone roll exported from Blender.
func _local_axis(b: int, model_axis: Vector3) -> Vector3:
	var gr := _skel.get_bone_global_rest(b).basis.orthonormalized()
	var sk := _skel.global_transform.basis.orthonormalized()
	var mb := _model.global_transform.basis.orthonormalized()
	var axis_skel := (sk.inverse() * mb) * model_axis
	return (gr.inverse() * axis_skel).normalized()

func _placeholder() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 14
	var sides := 10
	var prof := func(t: float) -> float: return 0.36 * pow(sin(PI * clampf(t * 0.92 + 0.04, 0.0, 1.0)), 0.8)
	for i in rings:
		for j in sides:
			var t0 := float(i) / rings
			var t1 := float(i + 1) / rings
			var a0 := TAU * j / sides
			var a1 := TAU * (j + 1) / sides
			var r0: float = prof.call(t0)
			var r1: float = prof.call(t1)
			var z0 := LENGTH * (0.5 - t0)
			var z1 := LENGTH * (0.5 - t1)
			var p00 := Vector3(cos(a0) * r0, sin(a0) * r0 * 0.8, z0)
			var p01 := Vector3(cos(a1) * r0, sin(a1) * r0 * 0.8, z0)
			var p10 := Vector3(cos(a0) * r1, sin(a0) * r1 * 0.8, z1)
			var p11 := Vector3(cos(a1) * r1, sin(a1) * r1 * 0.8, z1)
			for v in [p00, p10, p11, p00, p11, p01]:
				st.set_color(Color(0.85, 0.85, 0.83) if (v as Vector3).y < -0.05 else Color(0.2, 0.23, 0.26))
				st.add_vertex(v)
	# dorsal fin and tail
	for tri in [[Vector3(0, 0.25, 0.4), Vector3(0, 0.95, -0.05), Vector3(0, 0.25, -0.35)],
			[Vector3(0, 0, -1.65), Vector3(0, 0.85, -2.1), Vector3(0, -0.5, -2.0)]]:
		for v in tri:
			st.set_color(Color(0.2, 0.23, 0.26))
			st.add_vertex(v)
		for v in [tri[0], tri[2], tri[1]]:
			st.set_color(Color(0.2, 0.23, 0.26))
			st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.45
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# ------------------------------------------------------------------ queries
func targetable() -> bool:
	return state != S.DEAD and state != S.FLEE and depth < 2.0

func hunting() -> bool:
	return state == S.STALK or state == S.CHARGE

func aim_point() -> Vector3:
	return global_position + Vector3(0, 0.15, 0)

func hit_radius() -> float:
	return 1.6

# ------------------------------------------------------------------ AI
func _set_state(s: int) -> void:
	state = s
	_state_t = 0.0

func scare(t: float) -> void:
	if state == S.DEAD:
		return
	_scared = t
	_set_state(S.FLEE)

func take_damage(d: float, from: Vector3) -> void:
	if state == S.DEAD:
		return
	hp -= d
	Fx.blood(get_parent(), global_position)
	if hp <= 0.0:
		_set_state(S.DEAD)
		if director:
			director.creature_killed.emit("shark")
		return
	_scared = 25.0
	_set_state(S.FLEE)

func _pick_wp() -> Vector3:
	for _i in 10:
		var a := _rng.randf() * TAU
		var p := home + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(20.0, 70.0)
		if Terrain.height(p.x, p.z) < -5.0:
			return p
	return home

func _process(delta: float) -> void:
	if boat == null or done:
		return
	var dt := clampf(delta, 0.0, 0.05)
	_t += dt
	_state_t += dt
	_scared = maxf(_scared - dt, 0.0)
	var pos := global_position
	var to_boat := boat.global_position - pos
	to_boat.y = 0.0
	var dist := to_boat.length()
	var safe: bool = director != null and director.is_safe(Vector2(boat.global_position.x, boat.global_position.z))
	var want_dir := Vector3(sin(heading), 0, cos(heading))
	var want_speed := 2.2
	var want_depth := 0.35
	match state:
		S.PATROL:
			if Vector2(_wp.x - pos.x, _wp.z - pos.z).length() < 6.0:
				_wp = _pick_wp()
			want_dir = (_wp - pos)
			want_speed = 2.0
			if dist < 60.0 and not safe and _scared <= 0.0:
				_set_state(S.STALK)
				_circle_r = _rng.randf_range(13.0, 18.0) * boat.hs.z
				if not _seen and director:
					_seen = true
					director.creature_seen.emit("shark")
		S.STALK:
			# circle the boat, tightening; then charge from the side
			var radial := -to_boat.normalized()
			var tangent := Vector3(-radial.z, 0, radial.x) * _circle_dir
			_circle_r = maxf(_circle_r - dt * 0.9, 8.0 * boat.hs.z)
			var target := boat.global_position + radial.rotated(Vector3.UP, 0.35 * _circle_dir) * _circle_r
			want_dir = (target - pos).normalized() + tangent * 0.6
			want_speed = 4.6 + boat.speed * 0.9
			if _state_t > _rng.randf_range(6.0, 9.0) or (_state_t > 3.0 and dist < 11.0 * boat.hs.z):
				_set_state(S.CHARGE)
			if dist > 110.0 or safe:
				_set_state(S.PATROL)
		S.CHARGE:
			var aim := boat.global_position + boat.vel * 0.45
			want_dir = aim - pos
			want_speed = 9.5
			want_depth = 0.55
			if _contact():
				_bite()
			elif _state_t > 6.0:
				_set_state(S.RETREAT)
		S.RETREAT:
			want_dir = -to_boat
			want_speed = 5.0
			if _state_t > 3.5:
				if _attacks >= 3 or safe:
					_scared = 30.0
					_set_state(S.FLEE)
				else:
					_set_state(S.STALK)
					_circle_r = _rng.randf_range(13.0, 17.0) * boat.hs.z
		S.FLEE:
			want_dir = -to_boat if dist > 0.1 else want_dir
			want_speed = 7.5
			want_depth = lerpf(0.4, 5.0, clampf(_state_t / 3.0, 0.0, 1.0))
			if _scared <= 0.0 and dist > 70.0:
				home = pos
				_set_state(S.PATROL)
			if _state_t > 25.0 and dist > 120.0:
				done = true
		S.DEAD:
			want_speed = 0.0
			want_depth = lerpf(0.2, 8.0, clampf((_state_t - 4.0) / 8.0, 0.0, 1.0))
			_roll = lerpf(_roll, PI, dt * 1.5)
			if _state_t > 14.0:
				done = true
	# avoid land ahead
	var ahead := pos + Vector3(sin(heading), 0, cos(heading)) * 10.0
	if Terrain.height(ahead.x, ahead.z) > -4.0:
		var tn := Terrain.normal(ahead.x, ahead.z)
		want_dir = Vector3(tn.x, 0, tn.z).normalized() * 2.0 + want_dir.normalized()
	# steer
	if want_dir.length() > 0.01 and state != S.DEAD:
		var target_h := atan2(want_dir.x, want_dir.z)
		var turn_rate := 1.6 if state != S.CHARGE else 1.1
		heading = rotate_toward(heading, target_h, turn_rate * dt)
	speed = move_toward(speed, want_speed, dt * (6.0 if state == S.CHARGE else 2.5))
	depth = move_toward(depth, want_depth, dt * 1.2)
	var fwd := Vector3(sin(heading), 0, cos(heading))
	pos += fwd * speed * dt
	var wy := Ocean.height(pos.x, pos.z)
	global_position = Vector3(pos.x, wy - depth, pos.z)
	var turn := wrapf(atan2(want_dir.x, want_dir.z) - heading, -PI, PI)
	var bank := clampf(-turn * 0.6, -0.5, 0.5) if state != S.DEAD else 0.0
	basis = Basis(Vector3.UP, heading) * Basis(Vector3.BACK, bank + _roll)
	_jaw = move_toward(_jaw, 1.0 if (state == S.CHARGE and dist < 8.0) else 0.0, dt * 4.0)
	_animate(dt)

## Head touching the hull (in the hull's unit lines).
func _contact() -> bool:
	var head := global_position + Vector3(sin(heading), 0, cos(heading)) * LENGTH * 0.45
	var lp := boat.to_local(head) / boat.hs
	if lp.z < Boat.STERN_Z - 0.3 or lp.z > Boat.BOW_Z + 0.3:
		return false
	return absf(lp.x) < Boat.half_width(clampf(lp.z, Boat.STERN_Z, Boat.BOW_Z)) + 0.45 / boat.hs.x

func _bite() -> void:
	_attacks += 1
	var dmg := _rng.randf_range(8.0, 14.0)
	var dir := boat.global_position - global_position
	dir.y = 0.0
	dir = dir.normalized()
	boat.apply_impulse(dir * 900.0 * sqrt(boat.mass / Boat.MASS), _rng.randf_range(-0.25, 0.25))
	Fx.splash(get_parent(), global_position + dir * 1.2, 1.0)
	if director:
		director.boat_hit.emit(dmg, "shark")
	_set_state(S.RETREAT)

func _animate(dt: float) -> void:
	if _skel == null:
		return
	_phase += dt * (2.2 + speed * 0.9)
	var amp := 0.06 + speed * 0.018
	var n := _spine.size()
	for i in n:
		var b: int = _spine[i]
		var t := float(i) / maxf(n - 1, 1)
		# amplitude grows towards the tail; a travelling wave head -> tail
		var a := sin(_phase - t * 2.6) * amp * (0.15 + t * t * 1.6)
		_skel.set_bone_pose_rotation(b, (_rest[b] as Quaternion) * Quaternion(_spine_axis[i], a))
	if _jaw_bone >= 0:
		_skel.set_bone_pose_rotation(_jaw_bone, (_rest[_jaw_bone] as Quaternion) * Quaternion(_jaw_axis, _jaw * 0.55))
	for k in _pec.size():
		var pb: int = _pec[k]
		_skel.set_bone_pose_rotation(pb, (_rest[pb] as Quaternion) * Quaternion(Vector3.RIGHT, sin(_phase * 0.5) * 0.08 * (1.0 if k == 0 else -1.0)))
