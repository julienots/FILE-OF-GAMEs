extends Node3D
## Effet de transformation (Claude) : éclat d'éclats d'encre en spirale, onde au sol, flash de lumière.
## Posé par models.gd au moment de la mue, en `top_level` : il reste sur place si le corps bouge.
## Ne dépend que de lui-même ; se libère seul après LIFETIME secondes.

const LIFETIME := 1.9
## Couleurs des bords : vers la créature (encre turquoise) / vers l'humain (ambre de lanterne).
const TO_BEAST := Color("6fd6c2")
const TO_HUMAN := Color("ffc06a")

var color := TO_BEAST
## Décalage du pic de l'effet dans la séquence de mue (s).
var delay := 0.26
var _t := 0.0
var _burst: CPUParticles3D
var _motes: CPUParticles3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _light: OmniLight3D
var _fired := false

static var _shard_mesh: Mesh
static var _mote_mesh: Mesh
static var _ring_mesh: Mesh


func _ready() -> void:
	top_level = true
	name = "TransformFX"
	_build_meshes()
	_burst = _particles(_shard_mesh, 46, 0.95, 0.92)
	_burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_burst.emission_sphere_radius = 0.45
	_burst.position = Vector3(0, 1.0, 0)
	_burst.direction = Vector3.UP
	_burst.spread = 75.0
	_burst.initial_velocity_min = 2.6
	_burst.initial_velocity_max = 5.4
	_burst.gravity = Vector3(0, -3.2, 0)
	_burst.tangential_accel_min = 5.0
	_burst.tangential_accel_max = 9.0
	_burst.damping_min = 1.5
	_burst.damping_max = 2.5
	_burst.angular_velocity_min = -540.0
	_burst.angular_velocity_max = 540.0
	_burst.angle_min = 0.0
	_burst.angle_max = 360.0
	_burst.scale_amount_min = 0.6
	_burst.scale_amount_max = 1.4
	_burst.scale_amount_curve = _fall_curve()
	_burst.color_ramp = _ramp(_deep(color), Color("10213a"))
	# Poussière lumineuse qui monte lentement après l'éclat.
	_motes = _particles(_mote_mesh, 26, 1.5, 0.55)
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_motes.emission_ring_axis = Vector3.UP
	_motes.emission_ring_radius = 0.85
	_motes.emission_ring_inner_radius = 0.2
	_motes.emission_ring_height = 0.1
	_motes.position = Vector3(0, 0.15, 0)
	_motes.direction = Vector3.UP
	_motes.spread = 12.0
	_motes.initial_velocity_min = 0.8
	_motes.initial_velocity_max = 1.9
	_motes.gravity = Vector3.ZERO
	_motes.orbit_velocity_min = 0.25
	_motes.orbit_velocity_max = 0.5
	_motes.scale_amount_curve = _fall_curve()
	_motes.color_ramp = _ramp(color.lightened(0.35), Color(color, 0.0))
	# Onde au sol.
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(color, 0.0)
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring = MeshInstance3D.new()
	_ring.mesh = _ring_mesh
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position = Vector3(0, 0.06, 0)
	_ring.scale = Vector3(0.3, 1.0, 0.3)
	_ring.visible = false
	add_child(_ring)
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.light_energy = 0.0
	_light.omni_range = 7.5
	_light.position = Vector3(0, 1.3, 0)
	add_child(_light)


func _process(dt: float) -> void:
	_t += dt
	var k := _t - delay
	if k >= 0.0 and not _fired:
		_fired = true
		_burst.emitting = true
		_motes.emitting = true
		_ring.visible = true
	if k >= 0.0:
		# Onde : s'élargit vite puis ralentit, s'efface.
		var r := clampf(k / 0.7, 0.0, 1.0)
		var grow := 1.0 - pow(1.0 - r, 3.0)
		_ring.scale = Vector3(0.3 + 4.6 * grow, 1.0, 0.3 + 4.6 * grow)
		_ring_mat.albedo_color = Color(color, 0.85 * (1.0 - r))
		_ring.visible = r < 1.0
		# Flash bref puis lueur qui retombe.
		_light.light_energy = 5.0 * exp(-k * 6.0) + 0.6 * exp(-k * 2.0)
	else:
		# Montée de la lueur pendant l'anticipation.
		_light.light_energy = 1.2 * clampf(_t / maxf(delay, 0.01), 0.0, 1.0)
	if _t > LIFETIME:
		queue_free()


func fired() -> bool:
	return _fired


func _particles(mesh: Mesh, amount: int, life: float, explosive: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = explosive
	p.emitting = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


static func _fall_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 1.0))
	c.add_point(Vector2(0.6, 0.75))
	c.add_point(Vector2(1.0, 0.0))
	return c


## Teinte plus profonde pour les éclats : la couleur claire des bords se perd en plein jour.
static func _deep(c: Color) -> Color:
	return Color.from_hsv(c.h, minf(1.0, c.s * 1.6), c.v * 0.72)


static func _ramp(a: Color, b: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	return g


static func _build_meshes() -> void:
	if _shard_mesh != null:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Éclat : petit losange plat (deux triangles), comme une écaille d'encre.
	var shard := PrismMesh.new()
	shard.size = Vector3(0.09, 0.16, 0.012)
	shard.material = mat
	_shard_mesh = shard
	var mote := SphereMesh.new()
	mote.radius = 0.03
	mote.height = 0.06
	mote.radial_segments = 6
	mote.rings = 3
	mote.material = mat
	_mote_mesh = mote
	var ring := TorusMesh.new()
	ring.inner_radius = 0.92
	ring.outer_radius = 1.0
	ring.rings = 40
	ring.ring_segments = 4
	_ring_mesh = ring
