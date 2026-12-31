class_name Lighthouse
extends Node3D
## Procedural lighthouse with keeper's cottage, rotating twin beams and a lantern light.

var id := ""
var display_name := ""
var lit := false
var big := false
var stripe_color := Color(0.62, 0.1, 0.08)
var _beam_pivot: Node3D
var _beam_mats: Array[ShaderMaterial] = []
var _lamp: OmniLight3D
var _glass_mat: StandardMaterial3D
var _halo_mat: ShaderMaterial
var _intensity := 0.0
var _target := 0.0
var tower_height := 19.0
var beam_speed := 0.55

func build(p_id: String, p_name: String, p_big: bool, stripe: Color) -> void:
	id = p_id
	display_name = p_name
	big = p_big
	stripe_color = stripe
	tower_height = 27.0 if big else 19.0
	var st := Geo.begin()
	var white := Color(0.86, 0.85, 0.8)
	var stone := Color(0.42, 0.4, 0.37)
	var dark := Color(0.12, 0.12, 0.13)
	var r0 := 3.4 if big else 2.6
	var r1 := 2.1 if big else 1.6
	# granite plinth
	Geo.cylinder(st, r0 + 1.4, r0 + 1.1, 1.6, 20, stone)
	# tower: banded stripes
	var bands := 7 if big else 5
	var bh := tower_height / bands
	for b in bands:
		var y0 := 1.6 + b * bh
		var ra := lerpf(r0, r1, float(b) / bands)
		var rb := lerpf(r0, r1, float(b + 1) / bands)
		Geo.cylinder(st, ra, rb, bh, 22, white if b % 2 == 0 else stripe, Transform3D(Basis(), Vector3(0, y0, 0)), false)
	var top := 1.6 + tower_height
	# windows (dark slits) up the tower
	for w in 4:
		var wy := 4.0 + w * tower_height / 4.6
		var wr := lerpf(r0, r1, (wy - 1.6) / tower_height) + 0.02
		var a := w * 1.9
		Geo.box(st, Vector3(0.5, 0.9, 0.12), dark, Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a) * wr, wy, sin(a) * wr)))
	# gallery deck + railing
	Geo.cylinder(st, r1 + 1.2, r1 + 1.2, 0.35, 24, dark, Transform3D(Basis(), Vector3(0, top, 0)))
	for i in 24:
		var a := TAU * i / 24.0
		Geo.box(st, Vector3(0.06, 1.0, 0.06), dark, Transform3D(Basis(), Vector3(cos(a) * (r1 + 1.1), top + 0.85, sin(a) * (r1 + 1.1))))
	Geo.lathe(st, [Vector2(r1 + 1.12, top + 1.33), Vector2(r1 + 1.12, top + 1.4)], 24, dark)
	Geo.lathe(st, [Vector2(r1 + 1.08, top + 1.4), Vector2(r1 + 1.08, top + 1.33)], 24, dark)
	# lantern room frame + dome roof
	for i in 8:
		var a := TAU * i / 8.0
		Geo.box(st, Vector3(0.1, 2.4, 0.1), dark, Transform3D(Basis(), Vector3(cos(a) * r1 * 0.85, top + 1.55, sin(a) * r1 * 0.85)))
	Geo.lathe(st, [Vector2(r1 + 0.25, top + 2.75), Vector2(r1 * 0.9, top + 3.3), Vector2(r1 * 0.55, top + 3.8), Vector2(0.18, top + 4.15), Vector2(0.05, top + 4.8)], 16, dark)
	Geo.lathe(st, [Vector2(0.05, top + 4.8), Vector2(0.0, top + 4.82)], 6, dark)
	var mi := MeshInstance3D.new()
	var mat := Geo.vc_material(0.75)
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)

	# glass lantern (emissive when lit)
	var glass := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r1 * 0.82
	cm.bottom_radius = r1 * 0.82
	cm.height = 2.3
	cm.radial_segments = 16
	glass.mesh = cm
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(0.15, 0.17, 0.16)
	_glass_mat.roughness = 0.1
	_glass_mat.metallic = 0.3
	_glass_mat.emission_enabled = true
	_glass_mat.emission = Color(1.0, 0.8, 0.45)
	_glass_mat.emission_energy_multiplier = 0.0
	glass.material_override = _glass_mat
	glass.position = Vector3(0, top + 1.55, 0)
	add_child(glass)

	# halo sprite around the lamp (visible from far away in the fog)
	var halo := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 3.0 if big else 2.2
	sm.height = sm.radius * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	halo.mesh = sm
	_halo_mat = ShaderMaterial.new()
	_halo_mat.shader = preload("res://shaders/glow.gdshader")
	_halo_mat.set_shader_parameter("intensity", 0.0)
	halo.material_override = _halo_mat
	halo.position = glass.position
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)

	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.82, 0.55)
	_lamp.omni_range = 45.0
	_lamp.light_energy = 0.0
	_lamp.position = glass.position
	_lamp.shadow_enabled = false
	_lamp.light_cull_mask = 0xFFFFF & ~2 # not the trees (layer 2): NaN-black needles, and cheaper
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 260.0
	_lamp.distance_fade_length = 60.0
	add_child(_lamp)

	_beam_pivot = Node3D.new()
	_beam_pivot.position = glass.position
	add_child(_beam_pivot)
	for k in 2:
		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.35
		bm.bottom_radius = 9.0 if big else 6.5
		bm.height = 140.0
		bm.radial_segments = 20
		bm.rings = 1
		bm.cap_top = false
		bm.cap_bottom = false
		beam.mesh = bm
		var smat := ShaderMaterial.new()
		smat.shader = preload("res://shaders/beam.gdshader")
		smat.set_shader_parameter("intensity", 0.0)
		smat.render_priority = 2
		beam.material_override = smat
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# cylinder axis is Y; lay it horizontally, narrow end at the lamp
		var dir := 1.0 if k == 0 else -1.0
		# +Y of the cylinder (narrow end) must point back at the lamp; tilt slightly downwards.
		beam.basis = Basis(Vector3.RIGHT, -PI * 0.5 * dir + 0.035 * dir)
		beam.position = beam.basis * Vector3(0, -70.0, 0)
		_beam_pivot.add_child(beam)
		_beam_mats.append(smat)

	# keeper's cottage
	var cst := Geo.begin()
	var wall := Color(0.78, 0.76, 0.7)
	var roof := Color(0.22, 0.24, 0.27)
	var cx := r0 + 5.5
	Geo.box(cst, Vector3(7, 3.4, 5), wall, Transform3D(Basis(), Vector3(cx, 1.7, 0)))
	var ry := 3.4
	Geo.quad(cst, Vector3(cx - 3.8, ry, -2.9), Vector3(cx + 3.8, ry, -2.9), Vector3(cx + 3.8, ry + 2.3, 0), Vector3(cx - 3.8, ry + 2.3, 0), roof, Vector3(0, 1, -1))
	Geo.quad(cst, Vector3(cx - 3.8, ry, 2.9), Vector3(cx + 3.8, ry, 2.9), Vector3(cx + 3.8, ry + 2.3, 0), Vector3(cx - 3.8, ry + 2.3, 0), roof, Vector3(0, 1, 1))
	Geo.tri(cst, Vector3(cx - 3.5, ry, -2.5), Vector3(cx - 3.5, ry, 2.5), Vector3(cx - 3.5, ry + 2.1, 0), wall, Vector3.LEFT)
	Geo.tri(cst, Vector3(cx + 3.5, ry, -2.5), Vector3(cx + 3.5, ry, 2.5), Vector3(cx + 3.5, ry + 2.1, 0), wall, Vector3.RIGHT)
	Geo.box(cst, Vector3(0.7, 1.6, 0.7), Color(0.35, 0.3, 0.28), Transform3D(Basis(), Vector3(cx + 2.0, ry + 2.2, 0.8)))
	Geo.box(cst, Vector3(1.0, 1.9, 0.1), Color(0.25, 0.16, 0.1), Transform3D(Basis(), Vector3(cx, 0.95, 2.52)))
	for wx: float in [-2.0, 2.0]:
		Geo.box(cst, Vector3(0.9, 0.9, 0.1), Color(0.1, 0.12, 0.14), Transform3D(Basis(), Vector3(cx + wx, 2.0, 2.52)))
	var cottage := MeshInstance3D.new()
	cottage.mesh = cst.commit()
	cottage.material_override = Geo.vc_material(0.9)
	add_child(cottage)

func set_lit(v: bool, instant := false) -> void:
	lit = v
	_target = 1.0 if v else 0.0
	if instant:
		_intensity = _target
		_apply()

func _process(delta: float) -> void:
	if _intensity != _target:
		_intensity = move_toward(_intensity, _target, delta * 0.35)
		_apply()
	if _intensity > 0.0 and _beam_pivot:
		_beam_pivot.rotate_y(delta * beam_speed)

func _apply() -> void:
	var flick := _intensity
	for m in _beam_mats:
		m.set_shader_parameter("intensity", flick * (1.4 if big else 1.0))
	_lamp.light_energy = flick * 3.0
	_glass_mat.emission_energy_multiplier = flick * 6.0
	_halo_mat.set_shader_parameter("intensity", flick * 1.6)

func lamp_world_position() -> Vector3:
	return _lamp.global_position if _lamp else global_position
