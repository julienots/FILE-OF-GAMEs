class_name SailorReal
extends Node3D
## Mara (or old Aurel) at the helm: a skinned, textured human (MakeHuman CC0 base, built with
## tools/sailor) posed procedurally every frame on its Skeleton3D:
## two-bone IK arms with hands closed on the wheel grips, IK legs with feet planted on the deck
## and knees absorbing the heave, torso balancing against roll/pitch with lag, breathing,
## head following the turns and idle glances.

const MODEL := preload("res://models/sailor.glb")

var boat: Node3D
var elder := false
var skel: Skeleton3D
var B := {}
var _t := 0.0
var _bal := Vector2.ZERO
var _bal_v := Vector2.ZERO
var _crouch := 0.0
var _crouch_v := 0.0
var _look := 0.0
var _glance := 0.0
var _glance_timer := 4.0
var _glance_target := 0.0
var _foot_target := {}
var _foot_basis := {}
var _root_rest: Transform3D

func setup(b: Node3D) -> void:
	boat = b
	setup_static()

## Builds the model and materials without a boat (rest pose; used by the debug turntable).
func setup_static() -> void:
	var model := MODEL.instantiate() as Node3D
	add_child(model)
	for n in model.find_children("*", "Skeleton3D", true, false):
		skel = n as Skeleton3D
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.name.begins_with("Clothes"):
			# Aurel: an old faded oilskin (olive) instead of Mara's yellow one
			mi.material_override = _make_mat("clothes", Color(0.5, 0.56, 0.42) if elder else Color.WHITE)
			if OS.get_environment("BRUME_SAILOR_DBG") == "1":
				var dbg := ShaderMaterial.new()
				dbg.shader = Shader.new()
				dbg.shader.code = "shader_type spatial; render_mode cull_disabled; void fragment(){ ALBEDO = FRONT_FACING ? vec3(0.8,0.8,0.2) : vec3(1.0,0.0,1.0); }"
				mi.material_override = dbg
		elif mi.name.begins_with("Body"):
			mi.material_override = _make_mat("skin", Color(1.0, 0.96, 0.94) if elder else Color.WHITE)
		elif mi.name.begins_with("Eyes"):
			mi.mesh = _strip_cornea(mi.mesh)
			var e := StandardMaterial3D.new()
			e.albedo_texture = load("res://models/sailor/eye_albedo.jpg")
			e.roughness = 0.3
			e.albedo_color = Color(0.78, 0.76, 0.74)
			e.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
			mi.material_override = e
	for i in skel.get_bone_count():
		B[skel.get_bone_name(i)] = i
	_root_rest = skel.get_bone_global_rest(B["root"])
	for s: String in ["L", "R"]:
		var side := 1.0 if s == "L" else -1.0
		var fr := skel.get_bone_global_rest(B["foot." + s])
		# helmsman stance: feet a little wider apart, left foot slightly forward
		_foot_target[s] = fr.origin + Vector3(side * 0.07, 0.0, 0.06 if s == "L" else -0.04)
		_foot_basis[s] = fr.basis.rotated(Vector3.UP, side * 0.25)

## The MakeHuman eye proxy has a cornea shell (UV island = the blue disk in the eye texture
## corner) meant to be transparent; drop those faces so the iris shows.
func _strip_cornea(mesh: Mesh) -> ArrayMesh:
	var a := mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for f in range(0, idx.size(), 3):
		var c := 0
		for k in 3:
			var t := uv[idx[f + k]]
			if t.x > 0.85 and t.y > 0.85:
				c += 1
		if c < 3:
			keep.append_array([idx[f], idx[f + 1], idx[f + 2]])
	a[Mesh.ARRAY_INDEX] = keep
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out

## PBR material from the baked maps of tools/sailor (albedo with AO baked in, OpenGL normal map,
## ORM = occlusion / roughness / metallic).
func _make_mat(part: String, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var dir := "res://models/sailor/" + part
	m.albedo_texture = load(dir + "_albedo.jpg")
	# the textures are authored for a neutral studio light; the game's sun + bright sea sky
	# burns light skin to white on surfaces facing up (hands on the wheel): calibrate down
	m.albedo_color = tint * (Color(0.9, 0.86, 0.84) if part == "skin" else Color(0.9, 0.9, 0.9))
	m.normal_enabled = true
	m.normal_texture = load(dir + "_normal.png")
	m.normal_scale = 1.0
	var orm: Texture2D = load(dir + "_orm.jpg")
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = 1.0
	# no metallic map: ETC2/ASTC block compression bleeds the ORM channels into each other and a
	# few % of metal turned the hands grey-chrome under the sky; skin and cloth are dielectric
	m.metallic = 0.0
	m.metallic_specular = 0.5
	if part == "clothes":
		# solidified garments: push the outer shell out and the inner shell in along their normals
		m.grow = true
		m.grow_amount = 0.003
	if part == "skin":
		# the baked roughness (0.4-0.55) reads as wet plastic under the bright sea sky: skin uses a
		# constant matte value, the clothes keep their map (glossy oilskin / rubber vs knit)
		m.roughness_texture = null
		m.roughness = 0.68
		# fake light bleed through thin skin (ears, nose) - SSS is not available on Mobile
		m.rim_enabled = true
		m.rim = 0.08
		m.metallic_specular = 0.35
		m.rim_tint = 0.8
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _process(delta: float) -> void:
	if not boat or not skel:
		return
	_update_pose(delta)

func _gpos(i: int) -> Vector3:
	return skel.get_bone_global_pose(i).origin

func _rot_global(i: int, q: Quaternion) -> void:
	var gp := skel.get_bone_global_pose(i)
	_set_global_basis(i, Basis(q) * gp.basis)

func _set_global_basis(i: int, nb: Basis) -> void:
	var parent := skel.get_bone_parent(i)
	var pb := skel.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
	skel.set_bone_pose_rotation(i, (pb.orthonormalized().inverse() * nb.orthonormalized()).get_rotation_quaternion())

func _aim(i: int, child: int, target: Vector3) -> void:
	var o := _gpos(i)
	var cur := _gpos(child) - o
	var want := target - o
	if cur.length() < 1e-5 or want.length() < 1e-5:
		return
	var a := cur.normalized()
	var b := want.normalized()
	if a.dot(b) > 0.99999:
		return
	_rot_global(i, Quaternion(a, b))

func _ik(root: Vector3, target: Vector3, la: float, lb: float, pole: Vector3) -> Vector3:
	var d := target - root
	var dist := clampf(d.length(), 0.05, la + lb - 0.002)
	var dir := d.normalized()
	var along := (la * la - lb * lb + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(la * la - along * along, 0.0))
	var pole_dir := pole - dir * pole.dot(dir)
	if pole_dir.length() < 0.001:
		pole_dir = Vector3.UP
	return root + dir * along + pole_dir.normalized() * h

func _two_bone(a: int, b: int, c: int, target: Vector3, pole: Vector3) -> void:
	var pa := _gpos(a)
	var la := pa.distance_to(_gpos(b))
	var lb := _gpos(b).distance_to(_gpos(c))
	var mid := _ik(pa, target, la, lb, pole)
	_aim(a, b, mid)
	var reach := pa + (target - pa).limit_length(la + lb - 0.002)
	_aim(b, c, reach)

func _update_pose(delta: float) -> void:
	_t += delta
	var dt := clampf(delta, 0.0, 0.05)
	var up_local := (boat.global_transform.basis.inverse() * Vector3.UP).normalized()
	var tilt := Vector2(up_local.z, up_local.x)
	var target_bal := tilt * 0.75
	_bal_v += ((target_bal - _bal) * 40.0 - _bal_v * 9.0) * dt
	_bal += _bal_v * dt
	var hacc: float = boat.get("heave_acc") if boat.get("heave_acc") != null else 0.0
	var target_crouch := clampf(0.035 + hacc * 0.012, 0.0, 0.11)
	_crouch_v += ((target_crouch - _crouch) * 60.0 - _crouch_v * 11.0) * dt
	_crouch += _crouch_v * dt
	_crouch = clampf(_crouch, 0.0, 0.12)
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
	var breath := sin(_t * 1.6)

	skel.reset_bone_poses()
	# hips: crouch with the heave, lean against the deck tilt, slight twist into the turn
	var root := B["root"] as int
	var lean := Vector3(_bal.y * 0.12, 0.0, -_bal.x * 0.12)
	skel.set_bone_pose_position(root, skel.get_bone_rest(root).origin + Vector3(lean.x, -_crouch, lean.z + 0.02))
	_rot_global(root, Quaternion.from_euler(Vector3(-_bal.x * 0.35, -steer * 0.1, _bal.y * 0.35)))
	# spine: lean forward over the wheel, counter-balance, breathing
	for sname: String in ["spine04", "spine03", "spine02", "spine01"]:
		var k := B[sname] as int
		_rot_global(k, Quaternion.from_euler(Vector3(0.07 - _bal.x * 0.08 + breath * 0.008, -steer * 0.03 + _look * 0.06, _bal.y * 0.08)))
	# head and neck
	_rot_global(B["neck01"], Quaternion.from_euler(Vector3(-0.15, _look * 0.3, -_bal.y * 0.15)))
	_rot_global(B["head"], Quaternion.from_euler(Vector3(-0.17, _look * 0.5, -_bal.y * 0.1)))

	# legs: feet stay planted on the deck, knees take the heave
	for s: String in ["L", "R"]:
		var side := 1.0 if s == "L" else -1.0
		var pole := Vector3(side * 0.15, 0.0, 1.0)
		_two_bone(B["upperleg01." + s], B["lowerleg01." + s], B["foot." + s], _foot_target[s], pole)
		_set_global_basis(B["foot." + s], _foot_basis[s])

	# arms: hands on the wheel grips (wheel space -> skeleton space)
	var wheel: Node3D = boat.get("wheel")
	if wheel == null:
		return
	var spin := wheel.get_node("Spin") as Node3D
	var grip_angle := spin.rotation.z
	var to_skel := skel.global_transform.affine_inverse()
	var wheel_n := (to_skel.basis * (wheel.global_transform.basis * Vector3.BACK)).normalized()
	var hub := to_skel * wheel.global_position
	for s: String in ["L", "R"]:
		var side := 1.0 if s == "L" else -1.0
		var a: float = PI * 0.5 - side * 1.1 + grip_angle
		var grip := to_skel * (wheel.global_transform * Vector3(cos(a) * 0.22, sin(a) * 0.22, 0.0))
		var radial := (grip - hub).normalized()
		# wrist sits just behind and outside the rim so the palm wraps it
		var wrist_t := grip - wheel_n * 0.045 + radial * 0.035
		_two_bone(B["upperarm01." + s], B["lowerarm01." + s], B["wrist." + s], wrist_t, Vector3(side * 1.0, -0.9, -0.4))
		# hand points across the rim, fingers then curl around it
		_aim(B["wrist." + s], B["finger3-1." + s], grip + radial * 0.02 + wheel_n * 0.02)
		var across := (_gpos(B["metacarpal4." + s]) - _gpos(B["metacarpal1." + s])).normalized()
		var axis := across * side
		for f in range(2, 6):
			for k in range(1, 4):
				var bn := "finger%d-%d.%s" % [f, k, s]
				if B.has(bn):
					_rot_global(B[bn], Quaternion(axis, [0.0, 0.9, 1.1, 0.7][k]))
		for k in range(2, 4):
			var tb := "finger1-%d.%s" % [k, s]
			if B.has(tb):
				_rot_global(B[tb], Quaternion(axis, 0.4))
