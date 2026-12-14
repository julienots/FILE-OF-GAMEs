class_name Sailor
extends Node3D
## Mara at the helm. Procedural body made of smooth segments, driven every frame:
## two-bone IK arms on the wheel grips, IK legs with knees absorbing heave, torso balancing
## against roll/pitch with lag, head looking into turns, breathing, idle glances.

var boat: Node3D
var _segs := {} # name -> MeshInstance3D (unit segment along +Y)
var _hips: Node3D
var _chest: Node3D
var _head: Node3D
var _t := 0.0
var _bal := Vector2.ZERO # balancing lean (x = pitch-ish, y = roll-ish)
var _bal_v := Vector2.ZERO
var _crouch := 0.0
var _crouch_v := 0.0
var _look := 0.0
var _glance := 0.0
var _glance_timer := 4.0
var _glance_target := 0.0
var _mat: StandardMaterial3D

var SKIN := Color(0.78, 0.58, 0.46)
var COAT := Color(0.86, 0.62, 0.12)
var COAT_DARK := Color(0.6, 0.42, 0.08)
var PANTS := Color(0.12, 0.14, 0.17)
var BOOT := Color(0.08, 0.08, 0.08)
var HAT := Color(0.42, 0.13, 0.11)
var HAIR := Color(0.12, 0.08, 0.06)
var SCARF := Color(0.2, 0.3, 0.42)
var elder := false

const UPPER_ARM := 0.29
const FOREARM := 0.27
const THIGH := 0.43
const SHIN := 0.42

func setup(b: Node3D) -> void:
	boat = b
	if elder:
		SKIN = Color(0.72, 0.55, 0.45)
		COAT = Color(0.16, 0.2, 0.26)
		COAT_DARK = Color(0.1, 0.12, 0.16)
		HAT = Color(0.25, 0.25, 0.27)
		HAIR = Color(0.75, 0.74, 0.72)
		SCARF = Color(0.5, 0.15, 0.12)
	_mat = Geo.vc_material(0.75)
	_hips = Node3D.new()
	add_child(_hips)
	_chest = Node3D.new()
	_hips.add_child(_chest)
	_head = Node3D.new()
	_chest.add_child(_head)
	# torso / coat (static meshes parented to bones)
	var st := Geo.begin()
	# pelvis & coat skirt
	Geo.lathe(st, [Vector2(0.17, -0.2), Vector2(0.18, -0.05), Vector2(0.16, 0.08)], 14, COAT_DARK, Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.75)), Vector3.ZERO))
	_add_mesh(_hips, st)
	st = Geo.begin()
	# chest: tapered oval, jacket with zip line and collar
	Geo.lathe(st, [Vector2(0.155, 0.0), Vector2(0.17, 0.12), Vector2(0.19, 0.3), Vector2(0.17, 0.42), Vector2(0.09, 0.48)], 16, COAT, Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.7)), Vector3.ZERO))
	Geo.box(st, Vector3(0.012, 0.42, 0.01), COAT_DARK, Transform3D(Basis(), Vector3(0, 0.22, 0.135)))
	# scarf / collar
	Geo.lathe(st, [Vector2(0.085, 0.43), Vector2(0.11, 0.47), Vector2(0.09, 0.53), Vector2(0.065, 0.55)], 12, SCARF)
	# shoulders
	for sx: float in [-1.0, 1.0]:
		Geo.sphere(st, Vector3(0.075, 0.07, 0.075), 6, 8, COAT, Transform3D(Basis(), Vector3(sx * 0.17, 0.41, 0)))
	_add_mesh(_chest, st)
	_chest.position = Vector3(0, 0.08, 0)
	st = Geo.begin()
	# head: skull, jaw, nose, ears, eyes, beanie, hair
	Geo.lathe(st, [Vector2(0.0, -0.11), Vector2(0.055, -0.1), Vector2(0.085, -0.05), Vector2(0.095, 0.02), Vector2(0.092, 0.08), Vector2(0.07, 0.13), Vector2(0.0, 0.155)], 14, SKIN, Transform3D(Basis().scaled(Vector3(0.88, 1.0, 1.0)), Vector3.ZERO))
	Geo.lathe(st, [Vector2(0.04, -0.2), Vector2(0.045, -0.1)], 8, SKIN) # neck
	Geo.sphere(st, Vector3(0.016, 0.03, 0.022), 4, 6, SKIN * 0.95, Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, 0.0, 0.092)))
	for sx: float in [-1.0, 1.0]:
		Geo.sphere(st, Vector3(0.012, 0.009, 0.006), 4, 6, Color(0.05, 0.05, 0.06), Transform3D(Basis(), Vector3(sx * 0.033, 0.035, 0.083)))
		Geo.box(st, Vector3(0.03, 0.006, 0.008), HAIR, Transform3D(Basis(Vector3.BACK, sx * -0.15), Vector3(sx * 0.034, 0.055, 0.084)))
		Geo.sphere(st, Vector3(0.012, 0.025, 0.018), 4, 6, SKIN * 0.9, Transform3D(Basis(), Vector3(sx * 0.083, 0.02, 0.0)))
	Geo.box(st, Vector3(0.04, 0.006, 0.006), Color(0.45, 0.25, 0.22), Transform3D(Basis(), Vector3(0, -0.045, 0.084)))
	Geo.lathe(st, [Vector2(0.1, 0.045), Vector2(0.104, 0.09), Vector2(0.095, 0.15), Vector2(0.06, 0.2), Vector2(0.0, 0.215)], 14, HAT, Transform3D(Basis().scaled(Vector3(0.92, 1.0, 1.02)), Vector3(0, 0.01, -0.006)))
	Geo.lathe(st, [Vector2(0.106, 0.035), Vector2(0.108, 0.075)], 14, HAT * 0.8, Transform3D(Basis().scaled(Vector3(0.92, 1.0, 1.02)), Vector3(0, 0.0, -0.006)))
	Geo.sphere(st, Vector3(0.09, 0.07, 0.05), 5, 8, HAIR, Transform3D(Basis(), Vector3(0, -0.02, -0.06)))
	Geo.limb(st, Vector3(0, -0.02, -0.1), Vector3(0, -0.2, -0.13), 0.035, 0.018, 6, HAIR) # ponytail
	_add_mesh(_head, st)
	_head.position = Vector3(0, 0.66, 0.01)
	for n in ["ua_l", "ua_r", "fa_l", "fa_r", "th_l", "th_r", "sh_l", "sh_r"]:
		var seg := MeshInstance3D.new()
		var sst := Geo.begin()
		var is_arm: bool = n.begins_with("ua") or n.begins_with("fa")
		var col := COAT if is_arm else PANTS
		var r0 := 0.058 if n.begins_with("ua") else (0.05 if n.begins_with("fa") else (0.085 if n.begins_with("th") else 0.06))
		var r1 := r0 * 0.82
		Geo.lathe(sst, [Vector2(r0 * 0.6, -0.02), Vector2(r0, 0.06), Vector2(r1, 0.85), Vector2(r1 * 0.7, 1.02)], 10, col)
		if n.begins_with("fa"):
			# cuff
			Geo.lathe(sst, [Vector2(r1 * 1.15, 0.86), Vector2(r1 * 1.15, 1.0)], 10, COAT_DARK)
		if n.begins_with("sh"):
			Geo.lathe(sst, [Vector2(r1 * 1.25, 0.55), Vector2(r1 * 1.3, 1.0)], 10, BOOT)
		seg.mesh = sst.commit()
		seg.material_override = _mat
		add_child(seg)
		_segs[n] = seg
	for n in ["hand_l", "hand_r", "foot_l", "foot_r"]:
		var m := MeshInstance3D.new()
		var hst := Geo.begin()
		if n.begins_with("hand"):
			Geo.sphere(hst, Vector3(0.042, 0.05, 0.03), 5, 8, Color(0.25, 0.2, 0.15)) # gloves
		else:
			Geo.sphere(hst, Vector3(0.055, 0.05, 0.13), 5, 8, BOOT, Transform3D(Basis(), Vector3(0, 0.03, 0.04)))
		m.mesh = hst.commit()
		m.material_override = _mat
		add_child(m)
		_segs[n] = m
	_update_pose(0.0)

func _add_mesh(parent: Node3D, st: SurfaceTool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat
	parent.add_child(mi)

func _place_seg(n: String, a: Vector3, b: Vector3) -> void:
	var seg: MeshInstance3D = _segs[n]
	var d := b - a
	var l := d.length()
	if l < 0.0001:
		return
	var y := d / l
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y)
	seg.transform = Transform3D(Basis(x, y * l, z), a)

func _ik(root: Vector3, target: Vector3, la: float, lb: float, pole: Vector3) -> Vector3:
	var d := target - root
	var dist := clampf(d.length(), 0.05, la + lb - 0.002)
	var dir := d.normalized()
	var along := (la * la - lb * lb + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(la * la - along * along, 0.0))
	var pole_dir := (pole - dir * pole.dot(dir))
	if pole_dir.length() < 0.001:
		pole_dir = Vector3.UP
	return root + dir * along + pole_dir.normalized() * h

func _process(delta: float) -> void:
	_update_pose(delta)

func _update_pose(delta: float) -> void:
	if not boat:
		return
	_t += delta
	var dt := clampf(delta, 0.0, 0.05)
	# world up expressed in boat-local space -> how much the deck is tilted
	var up_local := (boat.global_transform.basis.inverse() * Vector3.UP).normalized()
	var tilt := Vector2(up_local.z, up_local.x) # lean needed to stay vertical
	var target_bal := tilt * 0.75
	_bal_v += ((target_bal - _bal) * 40.0 - _bal_v * 9.0) * dt
	_bal += _bal_v * dt
	var hacc: float = boat.get("heave_acc") if boat.get("heave_acc") != null else 0.0
	var target_crouch := clampf(0.02 + hacc * 0.012, -0.01, 0.09)
	_crouch_v += ((target_crouch - _crouch) * 60.0 - _crouch_v * 11.0) * dt
	_crouch += _crouch_v * dt
	_crouch = clampf(_crouch, -0.01, 0.1)
	var steer: float = boat.get("steer")
	var spd: float = boat.get("speed")
	_glance_timer -= dt
	if _glance_timer <= 0.0:
		_glance_timer = randf_range(4.0, 9.0)
		_glance_target = randf_range(-0.9, 0.9) if spd < 3.0 else randf_range(-0.35, 0.35)
	if _glance_timer < 1.6:
		_glance_target = 0.0
	_glance = lerpf(_glance, _glance_target, clampf(dt * 2.0, 0.0, 1.0))
	_look = lerpf(_look, -steer * 0.5 + _glance, clampf(dt * 3.0, 0.0, 1.0))
	var breath := sin(_t * 1.6) * 0.5 + 0.5

	var hip_h := 0.95 - _crouch
	var lean := Vector3(_bal.y * 0.35, 0.0, _bal.x * 0.35)
	_hips.position = Vector3(0, hip_h, -0.02) + lean * 0.4
	_hips.rotation = Vector3(-_bal.x * 0.4 + 0.06, -steer * 0.12, _bal.y * 0.4)
	_chest.rotation = Vector3(0.12 + _crouch * 1.2 - _bal.x * 0.25, -steer * 0.1 + _look * 0.25, _bal.y * 0.3)
	_chest.scale = Vector3(1.0 + breath * 0.015, 1.0, 1.0 + breath * 0.025)
	_head.rotation = Vector3(-0.12 - _chest.rotation.x * 0.6, _look * 0.8, -_chest.rotation.z * 0.5 - _bal.y * 0.3)

	# arms -> wheel grips (wheel local positions transformed into sailor space)
	var wheel: Node3D = boat.get("wheel")
	var spin := wheel.get_node("Spin") as Node3D
	var grip_angle := spin.rotation.z
	var to_local := global_transform.affine_inverse()
	for side: float in [-1.0, 1.0]:
		var name_s := "l" if side > 0.0 else "r"
		var a: float = PI * 0.5 + side * 1.15 + grip_angle
		var grip_w := wheel.global_transform * Vector3(cos(a) * 0.22, sin(a) * 0.22, 0.0)
		var grip := to_local * grip_w
		var shoulder := _chest.global_transform * Vector3(side * 0.18, 0.4, 0.0)
		shoulder = to_local * shoulder
		var elbow := _ik(shoulder, grip, UPPER_ARM, FOREARM, Vector3(side * 0.9, -0.8, -0.3))
		_place_seg("ua_" + name_s, shoulder, elbow)
		var dhand := grip - elbow
		var hand_pos := elbow + dhand.normalized() * minf(dhand.length(), FOREARM)
		_place_seg("fa_" + name_s, elbow, hand_pos)
		(_segs["hand_" + name_s] as Node3D).position = hand_pos
		(_segs["hand_" + name_s] as Node3D).rotation = Vector3(0.4, 0, side * 0.3 + grip_angle)
	# legs: feet planted on the floorboards, hips move
	for side: float in [-1.0, 1.0]:
		var name_s := "l" if side > 0.0 else "r"
		var hip := _hips.transform * Vector3(side * 0.1, -0.06, 0.0)
		var foot := Vector3(side * 0.17, 0.09, -0.02 + side * 0.06)
		var knee := _ik(hip, foot, THIGH, SHIN, Vector3(side * 0.15, 0.0, 1.0))
		_place_seg("th_" + name_s, hip, knee)
		var dfoot := foot - knee
		var fpos := knee + dfoot.normalized() * minf(dfoot.length(), SHIN)
		_place_seg("sh_" + name_s, knee, fpos)
		(_segs["foot_" + name_s] as Node3D).position = Vector3(foot.x, 0.02, foot.z)
		(_segs["foot_" + name_s] as Node3D).rotation = Vector3(0, side * 0.15, 0)
