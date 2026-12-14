class_name Geo
extends RefCounted
## Small procedural geometry toolkit (vertex coloured, smooth normals).

static func lathe(st: SurfaceTool, profile: Array, segments: int, col: Color, xf: Transform3D = Transform3D.IDENTITY, cap_top := false) -> void:
	# profile: Array of Vector2(radius, y) from bottom to top
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		for s in segments:
			var t0 := TAU * s / segments
			var t1 := TAU * (s + 1) / segments
			var p00 := Vector3(cos(t0) * a.x, a.y, sin(t0) * a.x)
			var p01 := Vector3(cos(t1) * a.x, a.y, sin(t1) * a.x)
			var p10 := Vector3(cos(t0) * b.x, b.y, sin(t0) * b.x)
			var p11 := Vector3(cos(t1) * b.x, b.y, sin(t1) * b.x)
			var slope := (a.x - b.x) / maxf(absf(b.y - a.y), 0.0001)
			var n0 := Vector3(cos(t0), slope, sin(t0)).normalized()
			var n1 := Vector3(cos(t1), slope, sin(t1)).normalized()
			if absf(b.y - a.y) < 0.0001:
				n0 = Vector3.UP if a.x > b.x else Vector3.DOWN
				n1 = n0
			_tri(st, xf, [p00, p10, p11], [n0, n0, n1], col)
			_tri(st, xf, [p00, p11, p01], [n0, n1, n1], col)
	if cap_top:
		var top: Vector2 = profile[profile.size() - 1]
		for s in segments:
			var t0 := TAU * s / segments
			var t1 := TAU * (s + 1) / segments
			_tri(st, xf, [Vector3(0, top.y, 0), Vector3(cos(t1) * top.x, top.y, sin(t1) * top.x), Vector3(cos(t0) * top.x, top.y, sin(t0) * top.x)], [Vector3.UP, Vector3.UP, Vector3.UP], col)

static func _tri(st: SurfaceTool, xf: Transform3D, p: Array, n: Array, col: Color) -> void:
	# Godot front faces are clockwise: make the winding agree with the supplied normals.
	var a: Vector3 = p[0]
	var b: Vector3 = p[1]
	var c: Vector3 = p[2]
	var avg: Vector3 = (n[0] as Vector3) + (n[1] as Vector3) + (n[2] as Vector3)
	if (b - a).cross(c - a).dot(avg) > 0.0:
		p = [p[0], p[2], p[1]]
		n = [n[0], n[2], n[1]]
	for k in 3:
		st.set_color(col)
		st.set_normal((xf.basis * (n[k] as Vector3)).normalized())
		st.add_vertex(xf * (p[k] as Vector3))

## Flat triangle; `outward` tells which side is the front (zero = use counter-clockwise authoring).
static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, outward := Vector3.ZERO) -> void:
	var n := (b - a).cross(c - a).normalized()
	if outward != Vector3.ZERO and n.dot(outward) < 0.0:
		n = -n
	_tri(st, Transform3D.IDENTITY, [a, b, c], [n, n, n], col)

static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, outward := Vector3.ZERO) -> void:
	tri(st, a, b, c, col, outward)
	tri(st, a, c, d, col, outward)

static func box(st: SurfaceTool, size: Vector3, col: Color, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var h := size * 0.5
	var c := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var faces := [[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5], [3, 7, 6, 2], [0, 1, 5, 4]]
	for f in faces:
		var p: Array = []
		var cen := Vector3.ZERO
		for i in f:
			p.append(xf * (c[i] as Vector3))
			cen += c[i]
		var out := xf.basis * (cen / 4.0)
		quad(st, p[0], p[1], p[2], p[3], col, out)

static func cylinder(st: SurfaceTool, r_bottom: float, r_top: float, height: float, segs: int, col: Color, xf: Transform3D = Transform3D.IDENTITY, caps := true) -> void:
	lathe(st, [Vector2(r_bottom, 0.0), Vector2(r_top, height)], segs, col, xf, caps)
	if caps:
		for s in segs:
			var t0 := TAU * s / segs
			var t1 := TAU * (s + 1) / segs
			_tri(st, xf, [Vector3(0, 0, 0), Vector3(cos(t0) * r_bottom, 0, sin(t0) * r_bottom), Vector3(cos(t1) * r_bottom, 0, sin(t1) * r_bottom)], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN], col)

## Cylinder between two points.
static func limb(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, segs: int, col: Color) -> void:
	var dir := b - a
	var len := dir.length()
	if len < 0.0001:
		return
	var y := dir / len
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var xf := Transform3D(Basis(x, y, z), a)
	lathe(st, [Vector2(ra, 0.0), Vector2(rb, len)], segs, col, xf, false)

static func sphere(st: SurfaceTool, radius: Vector3, rings: int, segs: int, col: Color, xf: Transform3D = Transform3D.IDENTITY) -> void:
	for r in rings:
		var v0 := PI * r / rings - PI * 0.5
		var v1 := PI * (r + 1) / rings - PI * 0.5
		for s in segs:
			var u0 := TAU * s / segs
			var u1 := TAU * (s + 1) / segs
			var pts := [Vector3(cos(v0) * cos(u0), sin(v0), cos(v0) * sin(u0)), Vector3(cos(v1) * cos(u0), sin(v1), cos(v1) * sin(u0)),
				Vector3(cos(v1) * cos(u1), sin(v1), cos(v1) * sin(u1)), Vector3(cos(v0) * cos(u1), sin(v0), cos(v0) * sin(u1))]
			var ps := []
			var ns := []
			for p in pts:
				ps.append(p * radius)
				ns.append((p / radius).normalized() if radius.x > 0.0 else p)
			_tri(st, xf, [ps[0], ps[1], ps[2]], [ns[0], ns[1], ns[2]], col)
			_tri(st, xf, [ps[0], ps[2], ps[3]], [ns[0], ns[2], ns[3]], col)

static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func vc_material(rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.metallic = metal
	return m
