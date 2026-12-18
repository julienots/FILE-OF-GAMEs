class_name Fx
extends RefCounted
## One-shot effects: water splashes, ink clouds, muzzle smoke, flares. Each frees itself.

static var _drop_mat: StandardMaterial3D
static var _smoke_mat: StandardMaterial3D
static var _ink_mat: StandardMaterial3D
static var _curve: CurveTexture

static func _init_mats() -> void:
	if _drop_mat:
		return
	_drop_mat = StandardMaterial3D.new()
	_drop_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drop_mat.albedo_texture = preload("res://textures/droplets.png")
	_drop_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.85)
	_drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_drop_mat.vertex_color_use_as_albedo = true
	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.albedo_texture = preload("res://textures/spray.png")
	_smoke_mat.albedo_color = Color(0.55, 0.55, 0.56, 0.45)
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_smoke_mat.vertex_color_use_as_albedo = true
	_ink_mat = StandardMaterial3D.new()
	_ink_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_ink_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ink_mat.albedo_texture = preload("res://textures/spray.png")
	_ink_mat.albedo_color = Color(0.02, 0.015, 0.03, 0.8)
	_ink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_curve = CurveTexture.new()
	var c := Curve.new()
	c.add_point(Vector2(0, 0.3))
	c.add_point(Vector2(0.25, 1.0))
	c.add_point(Vector2(1, 0.0))
	_curve.curve = c

static func _burst(parent: Node, pos: Vector3, mat: Material, amount: int, life: float, size: float,
		dir: Vector3, spread: float, vmin: float, vmax: float, grav: float, extents: Vector3) -> GPUParticles3D:
	_init_mats()
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.92
	p.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = dir
	pm.spread = spread
	pm.initial_velocity_min = vmin
	pm.initial_velocity_max = vmax
	pm.gravity = Vector3(0, -grav, 0)
	pm.damping_min = 0.3
	pm.damping_max = 1.2
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	pm.scale_curve = _curve
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(Vector3(-20, -8, -20), Vector3(40, 30, 40))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)
	return p

## Water thrown up by an impact; size 1 = a shark hitting the hull, 3 = a cannon shell, 4 = the squid surfacing.
static func splash(parent: Node, pos: Vector3, size := 1.0) -> void:
	var y := Ocean.height(pos.x, pos.z)
	var at := Vector3(pos.x, y + 0.1, pos.z)
	_burst(parent, at, _drop_mat, int(40 + 50 * size), 1.1 + 0.35 * size, 0.45 + 0.35 * size,
		Vector3.UP, 28.0 + 6.0 * size, 2.5 + size * 1.6, 5.0 + size * 3.2, 9.8, Vector3(0.4, 0.05, 0.4) * size)
	# low white skirt
	_burst(parent, at, _drop_mat, int(20 + 20 * size), 0.8, 0.7 + 0.4 * size,
		Vector3.UP, 80.0, 1.0 + size, 2.0 + size * 1.5, 6.0, Vector3(0.6, 0.02, 0.6) * size)

static func smoke(parent: Node, pos: Vector3, dir: Vector3, size := 1.0) -> void:
	_burst(parent, pos, _smoke_mat, int(18 * size), 2.2, 0.9 * size, dir, 25.0, 1.5, 4.0 * size, -0.4, Vector3(0.1, 0.1, 0.1))

static func ink(parent: Node, pos: Vector3) -> void:
	var y := Ocean.height(pos.x, pos.z)
	_burst(parent, Vector3(pos.x, y + 0.2, pos.z), _ink_mat, 70, 5.0, 4.5, Vector3.UP, 85.0, 0.6, 2.4, -0.05, Vector3(3.0, 0.2, 3.0))

static func blood(parent: Node, pos: Vector3) -> void:
	_init_mats()
	var m := _ink_mat.duplicate() as StandardMaterial3D
	m.albedo_color = Color(0.35, 0.04, 0.03, 0.55)
	var y := Ocean.height(pos.x, pos.z)
	_burst(parent, Vector3(pos.x, y + 0.15, pos.z), m, 26, 3.5, 2.2, Vector3.UP, 85.0, 0.3, 1.2, 0.0, Vector3(1.0, 0.1, 1.0))
