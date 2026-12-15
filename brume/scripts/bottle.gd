class_name Bottle
extends Node3D
## Floating message in a bottle. Bobs on the waves and glints so it can be spotted.

var index := 0
var rest := Vector3.ZERO
var collected := false
var _body: Node3D
var _glint_mat: ShaderMaterial
var _phase := 0.0

func build() -> void:
	_phase = float(index) * 1.37
	_body = Node3D.new()
	add_child(_body)
	var st := Geo.begin()
	Geo.lathe(st, [Vector2(0.0, 0.0), Vector2(0.11, 0.01), Vector2(0.12, 0.05), Vector2(0.12, 0.26), Vector2(0.09, 0.32), Vector2(0.04, 0.37), Vector2(0.035, 0.45)], 12, Color(0.3, 0.55, 0.4))
	var glass := MeshInstance3D.new()
	glass.mesh = st.commit()
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.vertex_color_is_srgb = true
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(1, 1, 1, 0.65)
	gm.roughness = 0.05
	gm.metallic_specular = 0.9
	glass.material_override = gm
	_body.add_child(glass)
	var cst := Geo.begin()
	Geo.cylinder(cst, 0.04, 0.045, 0.07, 8, Color(0.45, 0.32, 0.2), Transform3D(Basis(), Vector3(0, 0.44, 0)))
	# rolled letter inside
	Geo.cylinder(cst, 0.06, 0.06, 0.2, 8, Color(0.85, 0.8, 0.65), Transform3D(Basis(), Vector3(0, 0.05, 0)))
	var cork := MeshInstance3D.new()
	cork.mesh = cst.commit()
	cork.material_override = Geo.vc_material()
	_body.add_child(cork)
	_body.rotation = Vector3(PI * 0.5 - 0.25, 0, 0)
	var glint := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.9
	sm.height = 1.8
	sm.radial_segments = 12
	sm.rings = 6
	glint.mesh = sm
	_glint_mat = ShaderMaterial.new()
	_glint_mat.shader = preload("res://shaders/glow.gdshader")
	_glint_mat.set_shader_parameter("glow_color", Color(0.6, 0.9, 0.8))
	glint.material_override = _glint_mat
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glint)
	global_position = rest
	visible = not collected

func _process(_delta: float) -> void:
	if collected:
		return
	var t := Ocean.time
	# skip the costly wave sampling when nobody can see the bottle
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(rest) > 420.0 * 420.0:
		return
	var p := Vector3(rest.x, Ocean.height(rest.x, rest.z) + 0.05, rest.z)
	position = p
	var n := Ocean.normal(rest.x, rest.z)
	_body.rotation = Vector3(PI * 0.5 - 0.25 + n.z * 0.8, t * 0.2 + _phase, n.x * 0.8)
	_glint_mat.set_shader_parameter("intensity", 0.35 + 0.3 * sin(t * 2.4 + _phase))

func set_collected(v: bool) -> void:
	collected = v
	visible = not v
	set_process(not v)
