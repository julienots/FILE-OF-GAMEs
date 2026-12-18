class_name Conifer
extends RefCounted
## Procedural spruce for the islands: a tapering bark trunk and whorls of drooping branches, each
## branch a folded frond card textured with real needles (textures/pine_frond.png, alpha scissor).
## Two levels of detail share the same materials: build(true) ~1500 tris for the near forest,
## build(false) ~350 tris for distant islands.
## Vertex COLOR (grey) = ambient occlusion, multiplied by the MultiMesh instance tint (dark inside the crown and low down), UV2.x = position along
## the branch (0 trunk .. 1 tip, drives the flutter), UV2.y = per-branch phase.

const HEIGHT := 9.6
const CROWN_BASE := 1.3

static var _mats: Array[Material] = []

static func materials() -> Array[Material]:
	if _mats.is_empty():
		var bark := StandardMaterial3D.new()
		bark.albedo_texture = preload("res://textures/bark.png")
		bark.uv1_scale = Vector3(1.0, 1.0, 1.0)
		bark.roughness = 0.95
		bark.vertex_color_use_as_albedo = true
		var leaf := ShaderMaterial.new()
		leaf.shader = preload("res://shaders/foliage.gdshader")
		leaf.set_shader_parameter("frond_tex", preload("res://textures/pine_frond.png"))
		_mats = [bark, leaf]
	return _mats

static func build(hi: bool, seed_i: int = 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i * 977 + (13 if hi else 7)
	var mesh := ArrayMesh.new()
	_add_trunk(mesh, 7 if hi else 5)
	_add_crown(mesh, rng, hi)
	var mats := materials()
	mesh.surface_set_material(0, mats[0])
	mesh.surface_set_material(1, mats[1])
	return mesh

static func _add_trunk(mesh: ArrayMesh, sides: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 5
	for r in rings:
		for s in sides:
			for k in 6:
				var ri := r + (1 if k in [1, 2, 4] else 0)
				var si := s + (1 if k in [2, 4, 5] else 0)
				var t := float(ri) / rings
				var y := lerpf(-0.4, HEIGHT * 0.97, t)
				var rad := lerpf(0.26, 0.03, pow(t, 0.8)) * (1.0 + 0.25 * maxf(0.0, 0.15 - t) / 0.15)
				var a := TAU * float(si) / sides
				var n := Vector3(cos(a), 0.15, sin(a)).normalized()
				st.set_normal(n)
				st.set_uv(Vector2(float(si) / sides * 1.0, y * 0.45))
				var ta := lerpf(0.45, 0.8, t)
				st.set_color(Color(ta, ta, ta))
				st.set_uv2(Vector2(0, 0))
				st.add_vertex(Vector3(cos(a) * rad, y, sin(a) * rad))
	st.commit(mesh)

static func _add_crown(mesh: ArrayMesh, rng: RandomNumberGenerator, hi: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var whorls := 16 if hi else 9
	var segs := 3 if hi else 1
	for w in whorls:
		var t := float(w) / (whorls - 1) # 0 bottom .. 1 top
		# whorls get closer toward the top, like a real spruce
		var y := CROWN_BASE + (HEIGHT - 0.7 - CROWN_BASE) * (1.0 - pow(1.0 - t, 1.3))
		var length := lerpf(3.0, 0.5, pow(t, 0.8)) * rng.randf_range(0.88, 1.1)
		var count := int(round(lerpf(7.0, 4.0, t))) if hi else int(round(lerpf(7.0, 4.0, t)))
		var a0 := rng.randf() * TAU
		for b in count:
			var ang := a0 + TAU * float(b) / count + rng.randf_range(-0.22, 0.22)
			var ln := length * rng.randf_range(0.85, 1.12)
			var droop := lerpf(0.4, 0.12, t) * rng.randf_range(0.8, 1.2)
			var yb := y + rng.randf_range(-0.12, 0.12)
			var ao := lerpf(0.4, 0.95, pow(t, 0.7))
			_frond(st, ang, yb, ln, droop, ao, rng.randf(), segs, hi)
	# leader: two crossed fronds standing up at the top
	for k in 2:
		_leader(st, HEIGHT - 1.0, 1.35, float(k) * PI * 0.5)
	st.commit(mesh)

## One branch: a card along a drooping curve with an upturned tip, folded like a roof (seen from
## above), plus a curtain of pendant twigs hanging under it (what a spruce shows from the side).
static func _frond(st: SurfaceTool, ang: float, y: float, ln: float, droop: float, ao: float, phase: float, segs: int, hi: bool) -> void:
	var dir := Vector3(cos(ang), 0.0, sin(ang))
	var side := Vector3(-dir.z, 0.0, dir.x)
	var hw := ln * (0.36 if hi else 0.56)
	var fold := 0.3
	var centres: Array[Vector3] = []
	var ss: PackedFloat32Array = []
	for i in segs + 1:
		var s := float(i) / segs
		var r0 := 0.1 + s * ln
		var yy := y - droop * ln * pow(s, 1.6) + droop * 0.55 * ln * pow(s, 4.0)
		centres.append(dir * r0 + Vector3(0, yy, 0))
		ss.append(s)
	var drop := Vector3(0, -hw * fold, 0)
	# top card, two halves of the roof
	_strip(st, centres, ss, -side * hw + drop, 0.0, 0.5, ao, phase)
	_strip(st, centres, ss, side * hw + drop, 1.0, 0.5, ao, phase)
	# curtain: hangs below the branch, slightly flared outward; lower half of the frond texture
	var hang := (Vector3(0, -1.0, 0) + dir * 0.25).normalized() * hw * 1.1
	var cs: Array[Vector3] = []
	var cu: PackedFloat32Array = []
	for i in centres.size():
		if ss[i] >= 0.25 or i == centres.size() - 1:
			cs.append(centres[i] + Vector3(0, -0.04, 0))
			cu.append(ss[i])
	if cs.size() < 2:
		cs = [centres[0], centres[centres.size() - 1]]
		cu = PackedFloat32Array([0.0, 1.0])
	_strip(st, cs, cu, hang, 1.0, 0.5, ao * 0.85, phase)

## Emits a strip of quads between the centre line (v = v_c) and centre + edge (v = v_e).
static func _strip(st: SurfaceTool, centres: Array[Vector3], ss: PackedFloat32Array, edge: Vector3, v_e: float, v_c: float, ao: float, phase: float) -> void:
	for i in centres.size() - 1:
		var q := [[centres[i] + edge * lerpf(0.55, 1.0, ss[i]), ss[i], v_e], [centres[i], ss[i], v_c],
			[centres[i + 1], ss[i + 1], v_c], [centres[i + 1] + edge * lerpf(0.55, 1.0, ss[i + 1]), ss[i + 1], v_e]]
		for k in [0, 1, 2, 0, 2, 3]:
			var p: Vector3 = q[k][0]
			var s: float = q[k][1]
			# "volumetric" normal: outward from the trunk and up, so the crown shades like a mass
			var radial := Vector3(p.x, 0.0, p.z).normalized()
			var n := (radial * 0.8 + Vector3(0, 0.65, 0)).normalized()
			st.set_normal(n)
			st.set_uv(Vector2(s, q[k][2]))
			var a := lerpf(ao * 0.5, ao, s) # darker toward the trunk
			st.set_color(Color(a, a, a))
			st.set_uv2(Vector2(s, phase))
			st.add_vertex(p)

static func _leader(st: SurfaceTool, y: float, h: float, ang: float) -> void:
	var side := Vector3(cos(ang), 0, sin(ang)) * 0.28
	var p0 := Vector3(0, y, 0)
	var p1 := Vector3(0, y + h, 0)
	var verts := [[p0 - side, Vector2(0, 0)], [p0 + side, Vector2(0, 1)], [p1 + side, Vector2(1, 1)], [p1 - side, Vector2(1, 0)]]
	for k in [0, 1, 2, 0, 2, 3]:
		var v: Array = verts[k]
		st.set_normal(Vector3(0, 1, 0))
		st.set_uv(v[1])
		st.set_color(Color(0.95, 0.95, 0.95))
		st.set_uv2(Vector2((v[1] as Vector2).x, 0.3))
		st.add_vertex(v[0])
