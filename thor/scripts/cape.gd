class_name Cape extends MeshInstance3D
## Étoffe simulée (Verlet) accrochée aux épaules : elle suit le corps, traîne au vent de la course, claque en vol. Le shader la lisse et la plisse.
const C := 9
const R := 11
var p: Perso
var th: Thor
var long := 1.18
var large := 0.40
var _x := PackedVector3Array()
var _o := PackedVector3Array()
var _t := 0.0
var _mt: ShaderMaterial
static var _grille: ArrayMesh
var _lx := PackedFloat32Array()
var _ly := 0.1
var _pret := false
var _ouv := 0.75
var _tv := 3.3                 # vent maximal ressenti : pesante à pied, pleine voile en vol
func preparer(h: Thor) -> void:
	th = h; p = h.corps; long = 1.42; large = 0.50; top_level = true; _mt = ShaderMaterial.new(); _mt.shader = load("res://shaders/cape.gdshader"); _mt.set_shader_parameter("bruit", h.mo.bruit); _mt.set_shader_parameter("mats", h.mo.mats); material_override = _mt; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; _naitre()
const TEINTES := [[], [Vector3(0.20, 0.022, 0.020), 0.0, 0.0], [Vector3(0.05, 0.075, 0.13), 1.0, 0.0], [Vector3(0.24, 0.14, 0.035), 0.35, 0.0], [Vector3(0.035, 0.08, 0.06), 0.9, 0.0], [Vector3(0.02, 0.01, 0.03), 1.0, 0.92], [Vector3(0.34, 0.31, 0.26), 1.0, 0.25]]
func habiller(f: int) -> void:
	var q: Array = TEINTES[f]; _mt.set_shader_parameter("dehors", q[0]); _mt.set_shader_parameter("dedans", q[0] * 0.35 + Vector3.ONE * 0.02); _mt.set_shader_parameter("bord", q[1]); _mt.set_shader_parameter("cosmos", q[2]); _mt.set_shader_parameter("lueur", Fx.v3(Etat.COUL_F[f]))
func _naitre() -> void:
	if _grille == null: _grille = _fab()
	mesh = _grille; custom_aabb = AABB(Vector3.ONE * -4, Vector3.ONE * 8); _ly = long / (R - 1); _x.resize(C * R); _o.resize(C * R)
	for j in R: _lx.append(large * (1.0 + 1.15 * pow(float(j) / (R - 1), 0.8)) / (C - 1))
static func _fab() -> ArrayMesh:
	var nx := 40; var ny := 30; var v := PackedVector3Array(); var u := PackedVector2Array(); var n := PackedVector3Array(); var ix := PackedInt32Array()
	for j in ny + 1: for i in nx + 1: v.append(Vector3(float(i) / nx, -float(j) / ny, 0)); u.append(Vector2(float(i) / nx, float(j) / ny)); n.append(Vector3.BACK)
	for j in ny: for i in nx: var a := j * (nx + 1) + i; ix.append_array([a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1])
	var r := []; r.resize(Mesh.ARRAY_MAX); r[Mesh.ARRAY_VERTEX] = v; r[Mesh.ARRAY_NORMAL] = n; r[Mesh.ARRAY_TEX_UV] = u; r[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r); return m
func replacer() -> void: _pret = false
func _attache(i: int) -> Vector3:
	# Arc d'une épaule à l'autre, passant derrière la nuque.
	var u := float(i) / (C - 1) * 2.0 - 1.0; var l := p.sk.get_bone_global_pose(p.os("upperarm_l")).origin; var r := p.sk.get_bone_global_pose(p.os("upperarm_r")).origin; var n := p.sk.get_bone_global_pose(p.os("neck_01")); var s3 := p.sk.get_bone_global_pose(p.os("spine_03")).basis; var m := l.lerp(r, u * 0.36 * large / 0.40 + 0.5); return p.sk.global_transform * (m + s3 * Vector3(0, 0.055 + 0.035 * (1.0 - u * u), -0.085 - 0.045 * (1.0 - u * u)))
## Volumes du corps et de l'armure, mesurés sur le maillage. Dernier champ : premier et dernier rang de la nappe concernés.
const VOL := [["neck_01", "spine_02", 0.185, 1, 5], ["spine_02", "pelvis", 0.192, 2, 8], ["upperarm_l", "lowerarm_l", 0.128, 1, 6], ["upperarm_r", "lowerarm_r", 0.150, 1, 6], ["lowerarm_l", "hand_l", 0.082, 2, 8], ["lowerarm_r", "hand_r", 0.082, 2, 8], ["hand_l", "middle_02_l", 0.085, 2, 9], ["hand_r", "middle_02_r", 0.085, 2, 9], ["thigh_l", "calf_l", 0.120, 4, 10], ["thigh_r", "calf_r", 0.120, 4, 10], ["calf_l", "foot_l", 0.118, 6, 10], ["calf_r", "foot_r", 0.118, 6, 10], ["foot_l", "ball_l", 0.112, 7, 10], ["foot_r", "ball_r", 0.112, 7, 10]]
var _hp := 0.016
var _ks := PackedVector3Array()
var _kd := PackedVector3Array()
var _ar := Vector3.BACK
func simuler(dt: float) -> void:
	if not visible: return
	_t += dt; var vole := th.etat == Thor.VOL; _ouv = lerpf(_ouv, 0.95 if vole else 0.80, 1 - exp(-3 * dt)); var h := clampf(dt, 0.006, 0.033); var att := PackedVector3Array(); for i in C: att.append(_attache(i))
	var sk := p.sk; var G := sk.global_transform; var ms := 1.08; _ar = (G.basis * (sk.get_bone_global_pose(p.os("spine_02")).basis * Vector3.FORWARD)).normalized(); var dr := p.global_basis.x.normalized()
	if not _pret or att[4].distance_to(_x[4]) > 4.0:
		for j in R: for i in C: var q := att[i] + Vector3.DOWN * _ly * j + _ar * (0.05 + 0.022 * j) + (att[i] - att[4]) * (0.09 * j); _x[j * C + i] = q; _o[j * C + i] = q
		_pret = true
		for k in 36: simuler(0.033) # elle est déjà tombée quand on la voit
	var v := (att[4] - _x[4]) / h; var vm := v.length(); var vraie := vm; _tv = lerpf(_tv, 7.0 if vole else 3.6, 1 - exp(-2.5 * dt)); if vm > _tv:
		var tr := v * h * (1.0 - _tv / vm); for a in C * R: _x[a] += tr; _o[a] += tr # grande vitesse : la nappe est emportée, seul le vent relatif reste
		v = v / vm * (_tv + minf(vm - _tv, 60.0) * 0.12)
	_vr = lerpf(_vr, vraie, 1 - exp(-4 * dt))
	_ks.clear(); _kd.clear()
	for q in VOL: var a: Vector3 = G * sk.get_bone_global_pose(p.os(q[0])).origin; _ks.append(a); _kd.append(G * sk.get_bone_global_pose(p.os(q[1])).origin - a)
	var am := exp(-2.2 * h) * h / _hp; _hp = h; var frein := 1.0 - exp(-(1.1 + 0.05 * v.length()) * h); var calme := 1.0 - smoothstep(2.0, 9.0, _vr)
	# En suspension, le champ magnétique la gonfle : elle s'écarte du corps et ondule au ralenti.
	var souf := Vector3(sin(_t * 0.7), 0, cos(_t * 0.53)) * 1.1 + _ar * (0.7 + 0.5 * sin(_t * 0.9)); var porte := (_ar * 5.2 + Vector3.UP * 2.6) * calme if vole else _ar * 0.9 * calme
	var nv := v.cross(dr); nv = nv.normalized() if nv.length() > 0.2 else _ar; if nv.dot(_ar) < 0: nv = -nv
	var om := 3.2 + 0.42 * minf(_vr, 22.0); var amp := (2.0 + (0.72 if vole else 1.5) * minf(_vr, 26.0))
	var ref := v * h * (1.0 - smoothstep(3.0, 7.5, _vr)) * (0.0 if vole else 1.0) # au pas, l'étoffe s'amortit par rapport au corps : elle pend au lieu de se dresser
	for j in range(1, R):
		var w := float(j) / (R - 1)
		for i in C:
			var a := j * C + i; var x := _x[a]; var d := ref + (x - _o[a] - ref) * minf(am, 1.15); _o[a] = x; var on := sin(_t * om - j * 0.62 + i * 0.45) + 0.5 * sin(_t * om * 1.63 - j * 0.95 - i * 0.8)
			_x[a] = x + d + (Vector3(0, -9.5, 0) + porte * w + nv * (on * amp * w)) * (h * h) + (souf * w - d / h) * (frein * h)
	for i in C: _o[i] = _x[i]; _x[i] = att[i]
	for it in 3:
		for j in range(1, R): # chaînes verticales
			for i in C: var a := j * C + i; var b := a - C; var d := _x[a] - _x[b]; var l := d.length() + 1e-5; var e := d * ((l - _ly) / l); var k := 1.0 if j == 1 else 0.5; _x[a] -= e * k; if j > 1: _x[b] += e * (1.0 - k)
		for j in range(1, R):
			var lx := _lx[j]
			for i in C - 1: var a := j * C + i; var d := _x[a + 1] - _x[a]; var l := d.length() + 1e-5; var e := d * ((l - lx) / l * 0.42); _x[a] += e; _x[a + 1] -= e
		for j in range(2, R):
			for q in [[0, 8, 0.82], [0, 2, 0.80], [2, 4, 0.80], [4, 6, 0.80], [6, 8, 0.80], [1, 3, 0.74], [3, 5, 0.74], [5, 7, 0.74]]: var a: int = j * C + q[0]; var b: int = j * C + q[1]; var d := _x[b] - _x[a]; var l := d.length() + 1e-5; var mi: float = _lx[j] * (q[1] - q[0]) * q[2] * _ouv; if l < mi: var e := (d if l > 0.05 else dr) * ((mi - l) / l * 0.32); _x[a] -= e; _x[b] += e
		var bu := -_kd[0].normalized() # jamais retournée par-dessus les épaules
		for j in range(2, R):
			var pl := _ly * j * 0.26
			for i in C: var a := j * C + i; var d := _x[a] - _x[i]; var e := d.dot(bu) - pl; if e > 0: _x[a] += (_ar * 0.8 - bu) * e
			if not vole: for i in C: var a := j * C + i; var e := _x[a].y - _x[i].y - pl * 0.5; if e > 0: _x[a] += (_ar * 0.8 + Vector3.DOWN) * e
		if it == 2: for j in range(2, R): # jamais plus longue que l'étoffe
			var lm := _ly * j * 1.03; for i in C: var a := j * C + i; var d := _x[a] - _x[i]; var l := d.length(); if l > lm: _x[a] = _x[i] + d * (lm / l)
		_collisions(ms)
	_collisions(ms); _dessiner()
var _vr := 0.0
## Rien n'entre dans le corps : un point passé devant un membre est ramené derrière, puis repoussé hors du volume.
func _collisions(ms: float) -> void:
	var sol := th.global_position.y + 0.03 if not th.en_air() else -1e9
	for n in VOL.size():
		var q: Array = VOL[n]; var s := _ks[n]; var u := _kd[n]; var ul := maxf(u.length_squared(), 1e-5); var r: float = q[2] * ms; var rm := maxf(r * 1.45, 0.22 * ms) if n > 3 and n < 8 else r * 1.45 # une main lancée ne saute pas à travers
		for a in range(int(q[3]) * C, (int(q[4]) + 1) * C):
			var x := _x[a]; var c := s + u * clampf((x - s).dot(u) / ul, 0.0, 1.0); var d := x - c; var l := d.length(); if l > rm: continue
			var z := d.dot(_ar); if z < 0.0: d -= _ar * (2.0 * z)
			elif l >= r: continue
			if l < r: d = d * (r / l) if l > 0.004 else _ar * r
			_x[a] = c + d; _o[a] = _o[a].lerp(c + d, 0.35)
	if sol > -1e8: for a in range(C, C * R): if _x[a].y < sol: _x[a].y = sol; _o[a] = _o[a].lerp(_x[a], 0.4)
func _dessiner() -> void:
	var o := p.global_position; global_transform = Transform3D(Basis(), o); var V := PackedVector3Array(); V.resize(C * R); for a in C * R: V[a] = _x[a] - o
	_mt.set_shader_parameter("pts", V)
