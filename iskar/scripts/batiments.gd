class_name Batiments
## Architecture calculée : contours arrondis, retraits, flèches, combles mansardés, tours torsadées. Aucune simple boîte.

static func rond(w: float, d: float, r: float, seg := 5) -> PackedVector2Array:
	var p := PackedVector2Array()
	for c in [[1, 1, 0.0], [-1, 1, PI / 2], [-1, -1, PI], [1, -1, 3 * PI / 2]]:
		for i in seg + 1:
			var a: float = c[2] + PI / 2 * i / seg
			p.append(Vector2(c[0] * (w / 2 - r) + cos(a) * r, c[1] * (d / 2 - r) + sin(a) * r))
	return p
static func poly(n: int, r: float, a0 := 0.0, sx := 1.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n: p.append(Vector2(cos(a0 + TAU * i / n) * r * sx, sin(a0 + TAU * i / n) * r))
	return p
static func feuille(l: float, w: float, n := 14) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1: var t := float(i) / n; p.append(Vector2(sin(t * PI) * w / 2, lerpf(-l / 2, l / 2, t)))
	for i in range(1, n): var t := float(i) / n; p.append(Vector2(-sin(t * PI) * w / 2, lerpf(l / 2, -l / 2, t)))
	return p
static func arc(r0: float, r1: float, a: float, n := 12) -> PackedVector2Array:
	var p := PackedVector2Array()
	var c := (r0 + r1) / 2
	for i in n + 1: var t := lerpf(-a, a, float(i) / n); p.append(Vector2(cos(t) * r1 - c, sin(t) * r1))
	for i in n + 1: var t := lerpf(a, -a, float(i) / n); p.append(Vector2(cos(t) * r0 - c, sin(t) * r0))
	return p
static func ell(w: float, d: float, e: float, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q in [[w / 2, -d / 2, -PI / 2], [w / 2, -d / 2 + e, 0.0], [-w / 2 + e, d / 2, 0.0], [-w / 2, d / 2, PI / 2], [-w / 2, -d / 2, PI]]:
		if q[0] == -w / 2 + e: p.append(Vector2(-w / 2 + e, -d / 2 + e))
		for i in 5:
			var a: float = q[2] + PI / 2 * i / 4
			p.append(Vector2(q[0] - signf(q[0] if q[0] != -w / 2 + e else 1.0) * r + cos(a) * r, q[1] - (signf(q[1]) if q[0] != w / 2 or q[1] == -d / 2 else 1.0) * r + sin(a) * r))
	return p
static func ech(p: PackedVector2Array, k: float, rot := 0.0) -> PackedVector2Array:
	var o := PackedVector2Array()
	for v in p: o.append((v * k).rotated(rot))
	return o
static func marge(p: PackedVector2Array, m: float) -> PackedVector2Array:
	var o := PackedVector2Array(); var r := 0.0
	for v in p: r = maxf(r, v.length())
	for v in p: o.append(v * (1.0 + m / r))
	return o

class B:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	## Relie deux contours de même taille ; kind : 0 façade, 0.5 corniche, 1 toiture.
	func mur(a: PackedVector2Array, z0: float, b: PackedVector2Array, z1: float, kind := 0.0, lum := 0.0) -> void:
		var k := a.size(); var s := 0.0; var en := []
		for i in k:
			var d := a[(i + 1) % k] - a[i]; var pente := (b[i].length() - a[i].length())
			en.append(Vector3(d.y, -pente / maxf(z1 - z0, 0.01) * d.length(), -d.x).normalized())
		for i in k:
			var j := (i + 1) % k; var l := a[i].distance_to(a[j]); var base := v.size()
			var n0: Vector3 = en[i]; var n1: Vector3 = en[i]
			var p: Vector3 = en[(i + k - 1) % k]; var q: Vector3 = en[j]
			if p.dot(n0) > 0.8: n0 = (n0 + p).normalized()
			if q.dot(n1) > 0.8: n1 = (n1 + q).normalized()
			for e in [[a[i], z0, n0, s], [a[j], z0, n1, s + l], [b[j], z1, n1, s + l], [b[i], z1, n0, s]]:
				v.append(Vector3(e[0].x, e[1], e[0].y)); n.append(e[2]); u.append(Vector2(e[3], e[1])); c.append(Color(kind, lum, clampf(0.45 + e[1] / 9.0, 0, 1)))
			ix.append_array([base, base + 1, base + 2, base, base + 2, base + 3]); s += l
	func toit(p: PackedVector2Array, z: float) -> void:
		var t := Geometry2D.triangulate_polygon(p); var base := v.size()
		for q in p: v.append(Vector3(q.x, z, q.y)); n.append(Vector3.UP); u.append(q); c.append(Color(1, 0, 1))
		for i in range(0, t.size(), 3):
			var a := p[t[i]]; var b := p[t[i + 1]]; var d := p[t[i + 2]]
			if (b - a).cross(d - a) > 0: ix.append_array([base + t[i], base + t[i + 1], base + t[i + 2]])
			else: ix.append_array([base + t[i], base + t[i + 2], base + t[i + 1]])
	func etage(p: PackedVector2Array, z0: float, z1: float, bord := 0.5) -> void:
		mur(p, z0, p, z1); var g := Batiments.marge(p, bord); mur(p, z1 - 0.01, g, z1 + 0.05, 0.5); mur(g, z1, g, z1 + 1.1, 0.5); var i := Batiments.marge(p, bord - 0.9); mur(g, z1 + 1.1, i, z1 + 1.12, 0.5); toit(i, z1 + 0.9)
	func machin(x: float, y: float, z: float, w: float, d: float, h: float) -> void:
		var p := Batiments.rond(w, d, 0.5, 2)
		for i in p.size(): p[i] += Vector2(x, y)
		mur(p, z, p, z + h, 0.5); toit(p, z + h)
	func fleche(z: float, h: float, r: float) -> void:
		var p := Batiments.poly(10, r); mur(p, z, Batiments.ech(p, 0.08), z + h, 0.5)
	func mesh() -> ArrayMesh:
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_COLOR] = c
		# Godot attend l'ordre horaire
		for i in range(0, ix.size(), 3):
			var f := (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]])
			if f.dot(n[ix[i]] + n[ix[i + 1]] + n[ix[i + 2]]) > 0: var t := ix[i + 1]; ix[i + 1] = ix[i + 2]; ix[i + 2] = t
		a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

## Renvoie [mesh, largeur, profondeur, hauteur]
static func genre(i: int) -> Array:
	var b := B.new()
	match i:
		0:
			var p := rond(26, 26, 8); b.etage(p, 0, 30); b.etage(ech(p, 0.82), 31, 68); b.etage(ech(p, 0.62), 69, 88); b.machin(0, 0, 89, 7, 6, 3.5); b.fleche(92, 12, 0.5); return [b.mesh(), 26, 26, 92]
		1:
			var p := poly(8, 15, PI / 8); b.mur(p, 0, p, 14); b.mur(p, 14, ech(p, 0.74), 112); b.mur(ech(p, 0.74), 112, ech(p, 0.80), 114, 0.5); b.mur(ech(p, 0.80), 114, ech(p, 0.45), 124, 0.5, 1.0); b.toit(ech(p, 0.45), 124); b.fleche(124, 20, 0.6); return [b.mesh(), 27, 27, 124]
		2:
			var p := poly(28, 13); b.etage(poly(28, 16), 0, 9); b.etage(p, 10, 66); b.etage(ech(p, 0.72), 67, 74, 1.4); b.fleche(75, 9, 0.4); return [b.mesh(), 28, 28, 75]
		3:
			var p := rond(28, 28, 3, 2); b.etage(p, 0, 26); b.etage(ech(p, 0.84), 27, 58); b.etage(ech(p, 0.66), 59, 88); b.etage(ech(p, 0.46), 89, 102); b.mur(ech(p, 0.40), 103, ech(p, 0.10), 118, 0.5, 1.0); b.fleche(117, 24, 0.8); return [b.mesh(), 28, 28, 112]
		4:
			var p := ell(30, 30, 13, 2.5); b.etage(p, 0, 29); b.machin(-8, 6, 30, 5, 8, 2.6); b.machin(6, -8, 30, 6, 4, 2.2); return [b.mesh(), 30, 30, 30]
		5, 6:
			var h := 18.6 if i == 5 else 22.2; var p := rond(27, 27, 2.4, 3); b.mur(p, 0, p, h); var g := marge(p, 0.8); b.mur(p, h - 0.4, g, h, 0.5); b.mur(g, h, g, h + 0.5, 0.5); b.mur(g, h + 0.5, ech(p, 0.80), h + 5.2, 1.0, 1.0); b.toit(ech(p, 0.80), h + 5.2)
			for q in [[-8, -7], [8, -5], [7, 8], [-7, 7]]: b.machin(q[0], q[1], h + 4, 1.6, 3.2, 3.4)
			return [b.mesh(), 27, 27, h + 5]
		7:
			var p := arc(22, 36, 0.72); b.etage(p, 0, 46); b.etage(ech(p, 0.8), 47, 51); return [b.mesh(), 18, 46, 48]
		8:
			var p := poly(6, 15); b.etage(p, 0, 12); b.etage(ech(p, 0.86, 0.0), 13, 60, 0.8); b.etage(ech(p, 0.5), 61, 66); return [b.mesh(), 28, 26, 62]
		9:
			b.etage(rond(34, 26, 4), 0, 11)
			for s in [-1, 1]:
				var p := rond(12, 20, 5.5); for k in p.size(): p[k] += Vector2(s * 9.5, 0)
				b.mur(p, 12, p, 76 + s * 6); b.toit(p, 76 + s * 6)
			b.machin(0, 0, 50, 9, 5, 4); return [b.mesh(), 32, 24, 80]
		10:
			var p := feuille(36, 22); b.etage(ech(p, 1.12), 0, 8); b.mur(p, 9, p, 84); b.mur(p, 84, ech(p, 0.72), 98); b.mur(ech(p, 0.72), 98, ech(p, 0.70), 99, 0.5, 1.0); b.toit(ech(p, 0.70), 99); return [b.mesh(), 20, 34, 98]
		11:
			var p := rond(36, 30, 9); b.etage(p, 0, 9, 1.8); b.etage(ech(p, 0.7), 10, 14, 1.2); b.machin(6, 3, 15, 5, 4, 2); return [b.mesh(), 34, 28, 14]
		12:
			var p := rond(24, 24, 6, 3); b.etage(ech(p, 1.2), 0, 8); var n := 14
			for k in n: b.mur(ech(p, 1.0 - 0.02 * k, 0.075 * k), 9 + k * 8.5, ech(p, 0.98 - 0.02 * k, 0.075 * (k + 1)), 9 + (k + 1) * 8.5)
			var t := ech(p, 1.0 - 0.02 * n, 0.075 * n); b.mur(t, 128, marge(t, 0.6), 130, 0.5, 1.0); b.toit(t, 129.8); return [b.mesh(), 24, 24, 130]
		_:   # Tour Concorde, siège de la Directive
			var p := poly(6, 26, PI / 6); b.etage(ech(p, 1.35), 0, 12, 1.5); b.mur(p, 13, ech(p, 0.70), 90); b.etage(ech(p, 0.86), 90, 96, 1.2); b.mur(ech(p, 0.66), 97, ech(p, 0.40), 168); b.mur(ech(p, 0.40), 168, ech(p, 0.62), 176, 0.5, 1.0); b.mur(ech(p, 0.62), 176, ech(p, 0.62), 184); b.mur(ech(p, 0.62), 184, ech(p, 0.12), 200, 0.5); b.fleche(198, 46, 2.4)
			for k in 6:
				var a := TAU * k / 6 + PI / 6; var q := PackedVector2Array(); for z in poly(8, 2.6): q.append(z + Vector2(cos(a), sin(a)) * 27)
				var q2 := PackedVector2Array(); for z in poly(8, 0.8): q2.append(z + Vector2(cos(a), sin(a)) * 13)
				b.mur(q, 0, q2, 140, 0.5)
			return [b.mesh(), 48, 48, 200]
	return [b.mesh(), 10, 10, 10]
