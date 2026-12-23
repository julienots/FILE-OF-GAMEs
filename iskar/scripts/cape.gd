class_name Cape extends MeshInstance3D
## Étoffe simulée (Verlet) accrochée aux épaules : elle suit le corps, traîne au vent de la course, claque en vol.
const C := 9
const R := 11
var p: Perso
var long := 1.18
var large := 0.40
var _x := PackedVector3Array()
var _o := PackedVector3Array()
var _uv := PackedVector2Array()
var _ix := PackedInt32Array()
var _t := 0.0
var _am := ArrayMesh.new()
var _lx := PackedFloat32Array()
var _ly := 0.1
var _pret := false
static func poser(q: Perso, col: Color, dos: Color, lg := 1.18, la := 0.40, ourlet := Color(0.45, 0.26, 0.14)) -> Cape:
	var c := Cape.new(); c.p = q; c.long = lg; c.large = la; c.top_level = true; var m := ShaderMaterial.new(); m.shader = load("res://shaders/cape.gdshader"); m.set_shader_parameter("dehors", col); m.set_shader_parameter("dedans", dos); m.set_shader_parameter("ourlet", ourlet); c.material_override = m; q.add_child(c); return c
func _ready() -> void:
	mesh = _am; custom_aabb = AABB(Vector3.ONE * -4, Vector3.ONE * 8); _ly = long / (R - 1); _x.resize(C * R); _o.resize(C * R)
	for j in R: for i in C: _uv.append(Vector2(float(i) / (C - 1), float(j) / (R - 1)))
	for j in R: _lx.append(large * (1.0 + 1.15 * pow(float(j) / (R - 1), 0.8)) / (C - 1))
	for j in R - 1: for i in C - 1: var a := j * C + i; _ix.append_array([a, a + 1, a + C, a + 1, a + C + 1, a + C])
func replacer() -> void: _pret = false
func _attache(i: int) -> Vector3:
	# Arc d'une épaule à l'autre, passant derrière la nuque.
	var u := float(i) / (C - 1) * 2.0 - 1.0; var l := p.sk.get_bone_global_pose(p._b["upperarm_l"]).origin; var r := p.sk.get_bone_global_pose(p._b["upperarm_r"]).origin; var n := p.sk.get_bone_global_pose(p._b["neck_01"]); var s3 := p.sk.get_bone_global_pose(p._b["spine_03"]).basis; var m := l.lerp(r, u * 0.36 * large / 0.40 + 0.5); return p.sk.global_transform * (m + s3 * Vector3(0, 0.055 + 0.035 * (1.0 - u * u), 0.085 + 0.045 * (1.0 - u * u)))
func simuler(dt: float) -> void:
	if not visible: return
	_t += dt; var h := clampf(dt, 0.004, 0.033); var att := PackedVector3Array(); for i in C: att.append(_attache(i))
	if not _pret or att[4].distance_to(_x[4]) > 4.0:
		var ar := p.global_basis.z.normalized(); for j in R: for i in C: var q := att[i] + Vector3.DOWN * _ly * j + ar * (0.02 + 0.015 * j) + (att[i] - att[4]) * (0.09 * j); _x[j * C + i] = q; _o[j * C + i] = q
		_pret = true
	var v := (att[4] - _x[4]) / h; var g := Vector3(0, -9.5, 0) * h * h; var inv := p.sk.global_transform; var cap := [["neck_01", "pelvis", 0.150], ["pelvis", "pelvis", 0.165], ["thigh_l", "calf_l", 0.105], ["thigh_r", "calf_r", 0.105], ["calf_l", "foot_l", 0.085], ["calf_r", "foot_r", 0.085]]; var K := []
	for q in cap: K.append([inv * p.sk.get_bone_global_pose(p._b[q[0]]).origin, inv * p.sk.get_bone_global_pose(p._b[q[1]]).origin, q[2] * p.sk.motion_scale])
	var sol := p.global_position.y + 0.03 if p.mode != "vol" else -1e9; var ve := Vector3(sin(_t * 0.7), 0, cos(_t * 0.53)) * 1.2 - v * 0.0; var am := exp(-1.9 * h); var frein := 1.0 - exp(-(1.1 + 0.05 * v.length()) * h)
	for j in range(1, R):
		var w := float(j) / (R - 1)
		for i in C:
			var a := j * C + i; var x := _x[a]; var d := (x - _o[a]) * am; _o[a] = x; var raf := sin(_t * 7.0 + i * 0.9 - j * 0.8) * (0.6 + 0.16 * minf(v.length(), 30.0)); x += d + g + ((ve * w - d / h) * frein * h + p.global_basis.y.cross(v).normalized() * raf * h * h * 2.0 * w + Vector3(0, raf * 0.5 * w * h * h * minf(v.length() * 0.25, 4.0), 0)); _x[a] = x
	for i in C: _o[i] = _x[i]; _x[i] = att[i]
	for it in 3:
		for j in range(1, R): # chaînes verticales
			for i in C: var a := j * C + i; var b := a - C; var d := _x[a] - _x[b]; var l := d.length() + 1e-5; var e := d * ((l - _ly) / l); var k := 1.0 if j == 1 else 0.5; _x[a] -= e * k; _x[b] += e * (1.0 - k)
		for j in range(1, R):
			var lx := _lx[j]
			for i in C - 1: var a := j * C + i; var d := _x[a + 1] - _x[a]; var l := d.length() + 1e-5; var e := d * ((l - lx) / l * 0.42); _x[a] += e; _x[a + 1] -= e
		for a in range(C, C * R):
			var x := _x[a]
			for k in K: var s: Vector3 = k[0]; var u: Vector3 = k[1] - s; var t := clampf((x - s).dot(u) / maxf(u.length_squared(), 1e-5), 0, 1); var d := x - s - u * t; var l := d.length(); if l < k[2]: x = s + u * t + (d / l if l > 0.001 else p.global_basis.z) * k[2]
			if x.y < sol: x.y = sol; _o[a] = _o[a].lerp(x, 0.4)
			_x[a] = x
	_dessiner()
func _dessiner() -> void:
	var o := p.global_position; global_transform = Transform3D(Basis(), o); var V := PackedVector3Array(); var N := PackedVector3Array(); V.resize(C * R); N.resize(C * R)
	for j in R: for i in C: var a := j * C + i; V[a] = _x[a] - o; var dx := _x[a + (1 if i < C - 1 else 0)] - _x[a - (1 if i > 0 else 0)]; var dy := _x[a + (C if j < R - 1 else 0)] - _x[a - (C if j > 0 else 0)]; N[a] = dx.cross(dy).normalized() * -1.0
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_TEX_UV] = _uv; arr[Mesh.ARRAY_INDEX] = _ix; _am.clear_surfaces(); _am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
