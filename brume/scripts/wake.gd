extends MeshInstance3D
## Foam wake ribbon behind the boat: a trail of samples that spreads out, rides the waves and fades.

const MAX_POINTS := 90
const SAMPLE_DIST := 0.9
const LIFETIME := 14.0

var boat: Node3D
var _pts: Array = [] # {p: Vector3 (xz), dir: Vector3, t: float, w: float, s: float}
var _im: ImmediateMesh

func _ready() -> void:
	_im = ImmediateMesh.new()
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/wake.gdshader")
	m.set_shader_parameter("foam_cells", preload("res://textures/foam_cells.png"))
	m.render_priority = 1
	material_override = m
	top_level = true
	global_transform = Transform3D.IDENTITY
	custom_aabb = AABB(Vector3(-5000, -50, -5000), Vector3(10000, 100, 10000))

func reset() -> void:
	_pts.clear()

func _process(delta: float) -> void:
	if not boat:
		return
	var dt := clampf(delta, 0.0, 0.1)
	var spd: float = boat.get("speed")
	var hsc: Vector3 = boat.get("hs") if boat.get("hs") != null else Vector3.ONE
	var stern: Vector3 = boat.to_global(Vector3(0, 0, -2.5 * hsc.z))
	for p in _pts:
		p["t"] += dt
		p["w"] += dt * (0.3 + p["s"] * 0.08)
	while _pts.size() > 0 and _pts[0]["t"] > LIFETIME:
		_pts.pop_front()
	var last: Vector3 = _pts.back()["p"] if _pts.size() > 0 else Vector3(1e9, 0, 0)
	if Vector2(stern.x - last.x, stern.z - last.z).length() > SAMPLE_DIST:
		var f: Vector3 = boat.call("forward")
		_pts.append({"p": stern, "dir": f, "t": 0.0, "w": 0.45 * hsc.x, "s": spd})
		if _pts.size() > MAX_POINTS:
			_pts.pop_front()
	_rebuild(stern, spd)

func _rebuild(stern: Vector3, spd: float) -> void:
	_im.clear_surfaces()
	if _pts.size() < 2:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := _pts.size()
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var prev_a := 0.0
	var prev_v := 0.0
	for i in range(n - 1, -1, -1):
		var p: Dictionary = _pts[i]
		var pos: Vector3 = p["p"]
		if i == n - 1:
			pos = stern
		var d: Vector3 = p["dir"]
		var side := Vector3(d.z, 0, -d.x)
		var w: float = p["w"]
		var age: float = p["t"]
		var strength := clampf(float(p["s"]) / 8.0, 0.0, 1.0)
		var a := (1.0 - age / LIFETIME) * strength
		a = clampf(a, 0.0, 1.0)
		var l := pos + side * w
		var r := pos - side * w
		# one wave sample per point; the slope across the ribbon comes from the surface normal
		var hc := Ocean.height(pos.x, pos.z)
		var slope := side * w
		var nrm := Ocean.normal(pos.x, pos.z) if i > n - 6 else Vector3.UP
		var dh := -(nrm.x * slope.x + nrm.z * slope.z) / maxf(nrm.y, 0.3)
		l.y = hc + dh + 0.05
		r.y = hc - dh + 0.05
		var v := float(i) * 0.35
		if i < n - 1:
			_vert(prev_l, Vector2(0, prev_v), prev_a)
			_vert(prev_r, Vector2(1, prev_v), prev_a)
			_vert(l, Vector2(0, v), a)
			_vert(prev_r, Vector2(1, prev_v), prev_a)
			_vert(r, Vector2(1, v), a)
			_vert(l, Vector2(0, v), a)
		prev_l = l
		prev_r = r
		prev_a = a
		prev_v = v
	_im.surface_end()

func _vert(p: Vector3, uv: Vector2, a: float) -> void:
	_im.surface_set_color(Color(1, 1, 1, a))
	_im.surface_set_uv(uv)
	_im.surface_set_normal(Vector3.UP)
	_im.surface_add_vertex(p)
