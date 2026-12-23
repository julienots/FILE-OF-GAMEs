extends SceneTree
## Architecture : façades et ornements calculés, enregistrés dans models/bat. usage : godot --headless --path . -s tools/batir.gd [-- genres…]
## Chaque genre donne deux maillages : f<n> (volumes et façades, visibles de loin) et d<n> (encadrements, balcons, garde-corps, lucarnes… de près).
## Étages : rez-de-chaussée 4,6 m puis 3,6 m ; travées de 3 m (pierre, brique, béton) ou 1,6 m (verre), calées sur le shader de façade.
const RDC := 4.6
const ET := 3.6
const STYLES := [0, 1, 2, 3, 4, 2, 0, 4, 4, 1, 5, 2, 1, 5, 3, 0, 2, 5]
static func hau(n: int) -> float: return RDC + ET * n

# ---------- Contours (x, z), sens direct ----------
static func rond(w: float, d: float, r: float, seg := 5) -> PackedVector2Array:
	var p := PackedVector2Array()
	for c in [[1, 1, 0.0], [-1, 1, PI / 2], [-1, -1, PI], [1, -1, 3 * PI / 2]]:
		for i in seg + 1: var a: float = c[2] + PI / 2 * i / seg; p.append(Vector2(c[0] * (w / 2 - r) + cos(a) * r, c[1] * (d / 2 - r) + sin(a) * r))
	return p
static func poly(n: int, r: float, a0 := 0.0, sx := 1.0) -> PackedVector2Array:
	var p := PackedVector2Array(); for i in n: p.append(Vector2(cos(a0 + TAU * i / n) * r * sx, sin(a0 + TAU * i / n) * r))
	return p
static func rect(w: float, d: float, c := 0.0) -> PackedVector2Array:
	if c <= 0: return PackedVector2Array([Vector2(w / 2, -d / 2), Vector2(w / 2, d / 2), Vector2(-w / 2, d / 2), Vector2(-w / 2, -d / 2)])
	return PackedVector2Array([Vector2(w / 2, -d / 2 + c), Vector2(w / 2, d / 2 - c), Vector2(w / 2 - c, d / 2), Vector2(-w / 2 + c, d / 2), Vector2(-w / 2, d / 2 - c), Vector2(-w / 2, -d / 2 + c), Vector2(-w / 2 + c, -d / 2), Vector2(w / 2 - c, -d / 2)])
static func feuille(l: float, w: float, n := 12) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1: var t := float(i) / n; p.append(Vector2(sin(t * PI) * w / 2, lerpf(-l / 2, l / 2, t)))
	for i in range(1, n): var t := float(i) / n; p.append(Vector2(-sin(t * PI) * w / 2, lerpf(l / 2, -l / 2, t)))
	return p
static func arc(r0: float, r1: float, a: float, n := 10) -> PackedVector2Array:
	var p := PackedVector2Array(); var c := (r0 + r1) / 2
	for i in n + 1: var t := lerpf(-a, a, float(i) / n); p.append(Vector2(cos(t) * r1 - c, sin(t) * r1))
	for i in n + 1: var t := lerpf(a, -a, float(i) / n); p.append(Vector2(cos(t) * r0 - c, sin(t) * r0))
	return p
static func ell(w: float, d: float, e: float) -> PackedVector2Array: return PackedVector2Array([Vector2(w / 2, -d / 2), Vector2(w / 2, -d / 2 + e), Vector2(-w / 2 + e, -d / 2 + e), Vector2(-w / 2 + e, d / 2), Vector2(-w / 2, d / 2), Vector2(-w / 2, -d / 2)])
## Immeuble d'angle : une rotonde remplace un ou plusieurs coins.
static func rotonde(w: float, d: float, R: float, inset: float, coins: Array) -> PackedVector2Array:
	var p := PackedVector2Array(); var e := sqrt(R * R - inset * inset); var a0 := atan2(-e, inset)
	for q in 4:
		var sx: float = [1, -1, -1, 1][q]; var sz: float = [1, 1, -1, -1][q]; var ba := PI / 2 * q; var c := Vector2(sx * (w / 2 - inset), sz * (d / 2 - inset))
		if q in coins: for i in 11: var a := ba + lerpf(a0, PI / 2 - a0, i / 10.0); p.append(c + Vector2(cos(a), sin(a)) * R)
		else: var k := 1.1; var A := Vector2(sx * w / 2, sz * (d / 2 - k)); var B_ := Vector2(sx * (w / 2 - k), sz * d / 2); p.append(A if q % 2 == 0 else B_); p.append(B_ if q % 2 == 0 else A)
	return p
static func ech(p: PackedVector2Array, k: float, rot := 0.0) -> PackedVector2Array:
	var o := PackedVector2Array(); for v in p: o.append((v * k).rotated(rot))
	return o
static func depl(p: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var o := PackedVector2Array(); for v in p: o.append(v + d)
	return o
static func nor(p: PackedVector2Array, i: int) -> Vector2: var t := (p[(i + 1) % p.size()] - p[i]).normalized(); return Vector2(t.y, -t.x)
## Contour décalé vers l'extérieur de m mètres.
static func dec(p: PackedVector2Array, m: float) -> PackedVector2Array:
	var o := PackedVector2Array(); var k := p.size()
	for i in k: var a := nor(p, (i + k - 1) % k); var b := nor(p, i); var s := (a + b).normalized(); o.append(p[i] + s * m / maxf(0.35, s.dot(b)))
	return o
## Suites d'arêtes sans angle vif : [indices de sommets…]
static func suites(p: PackedVector2Array) -> Array:
	var k := p.size(); var c := []; for i in k: if nor(p, (i + k - 1) % k).dot(nor(p, i)) < 0.80: c.append(i)
	if c.is_empty(): var l := range(k); l.append(0); return [l]
	var o := []
	for q in c.size():
		var a: int = c[q]; var b: int = c[(q + 1) % c.size()]; var l := [a]; var i := a
		while true:
			i = (i + 1) % k; l.append(i)
			if i == b: break
		o.append(l)
	return o

class M: # maillage en construction
	var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, N: Vector3, ua: Vector2, ub: Vector2, ud: Vector2, ue: Vector2, col: Color, N2 := Vector3.ZERO) -> void:
		var k := v.size(); v.append_array([a, b, d, e]); var m := N2 if N2 != Vector3.ZERO else N; n.append_array([N, m, m, N]); u.append_array([ua, ub, ud, ue]); c.append_array([col, col, col, col]); ix.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	func tri(a: Vector3, b: Vector3, d: Vector3, N: Vector3, ua: Vector2, ub: Vector2, ud: Vector2, col: Color) -> void: var k := v.size(); v.append_array([a, b, d]); n.append_array([N, N, N]); u.append_array([ua, ub, ud]); c.append_array([col, col, col]); ix.append_array([k, k + 1, k + 2])
	func mesh() -> ArrayMesh:
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_COLOR] = c
		for i in range(0, ix.size(), 3): # Godot attend l'ordre horaire
			var f := (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]); if f.dot(n[ix[i]] + n[ix[i + 1]] + n[ix[i + 2]]) > 0: var t := ix[i + 1]; ix[i + 1] = ix[i + 2]; ix[i + 2] = t
		a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); if v.size() > 0: m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m

class B: # bâtiment : f façade, d détails
	var f := M.new(); var d := M.new(); var bay := 3.0; var st := 0; var ug := 0; var id := 0.0
	static func v3(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)
	func col(m: int) -> Color: id = fposmod(id + 0.618034, 1.0); return Color(m / 15.0, id, 1.0)
	# --- Façades -------------------------------------------------------------------------------------------------
	## Mur entre deux contours ; renvoie les travées [{c, t, n, w, s}] au niveau du bas. kind : 0 façade, 0.5 corniche, 1 toiture.
	func mur(a: PackedVector2Array, z0: float, b: PackedVector2Array, z1: float, kind := 0.0, lum := 0.0) -> Array:
		var o := []; var verre := bay < 2.0; var gp := 4 if verre else 2
		for r in load("res://tools/batir.gd").suites(a):
			var L := 0.0; var ls := []; for q in r.size() - 1: var l := a[r[q]].distance_to(a[r[q + 1]]); ls.append(l); L += l
			var mg := 0.12 if verre else 0.62; var nb := 0
			if kind == 0.0: nb = int(round((L - 2 * mg) / bay / gp)) * gp; if nb == 0 and L > gp * bay * 0.62: nb = gp
			var k := nb * bay / maxf(L - 2 * mg, 0.1) if nb > 0 else 1.0; var u0 := ug * bay - mg * k if nb > 0 else ug * bay - minf(L, 1.4) * 0.5; var ku := k if nb > 0 else minf(L, 1.4) / L; var s := 0.0
			for q in r.size() - 1:
				var i: int = r[q]; var j: int = r[q + 1]; var pe := b[i].length() - a[i].length(); var t := (a[j] - a[i]).normalized(); var N := Vector3(t.y, -pe / maxf(z1 - z0, 0.01), -t.x).normalized(); var N0 := N; var N1 := N
				if r.size() > 2:
					if q > 0: var tp := (a[i] - a[r[q - 1]]).normalized(); N0 = (N + Vector3(tp.y, N.y, -tp.x)).normalized()
					if q < r.size() - 2: var tn := (a[r[q + 2]] - a[j]).normalized(); N1 = (N + Vector3(tn.y, N.y, -tn.x)).normalized()
				var ua := u0 + s * ku; var ub: float = u0 + (s + ls[q]) * ku; var kb := f.v.size(); f.v.append_array([v3(a[i], z0), v3(a[j], z0), v3(b[j], z1), v3(b[i], z1)]); f.n.append_array([N0, N1, N1, N0]); f.u.append_array([Vector2(ua, z0), Vector2(ub, z0), Vector2(ub, z1), Vector2(ua, z1)]); for e in [z0, z0, z1, z1]: f.c.append(Color(kind, lum, clampf(0.45 + e / 9.0, 0, 1)))
				f.ix.append_array([kb, kb + 1, kb + 2, kb, kb + 2, kb + 3]); s += ls[q]
			for q in nb: # centre de chaque travée
				var but := mg + (q + 0.5) * bay / k; var s2 := 0.0
				for e in ls.size():
					if but <= s2 + ls[e] or e == ls.size() - 1:
						var t: Vector2 = (a[r[e + 1]] - a[r[e]]).normalized(); o.append({"c": a[r[e]] + t * (but - s2), "t": t, "n": Vector2(t.y, -t.x), "w": bay / k, "q": q, "nb": nb, "L": ls[e], "g": s2 + ls[e] >= but + bay / k * 0.5 and but - s2 >= bay / k * 0.5}); break
					s2 += ls[e]
			ug += nb + (gp if nb == 0 else 0)
		return o
	func toit(p: PackedVector2Array, z: float, zinc := 0.0) -> void:
		var t := Geometry2D.triangulate_polygon(p); var k := f.v.size()
		for q in p: f.v.append(v3(q, z)); f.n.append(Vector3.UP); f.u.append(q); f.c.append(Color(1, zinc, 1))
		for i in t: f.ix.append(k + i)
	## Moulure tirée le long du contour. prof : [(saillie, hauteur)…] de bas en haut.
	func moulure(p: PackedVector2Array, y: float, prof: Array, kind := 0.5, lum := 0.0) -> void:
		var G = load("res://tools/batir.gd"); var k := p.size()
		for q in prof.size() - 1:
			var a: PackedVector2Array = G.dec(p, prof[q].x); var b: PackedVector2Array = G.dec(p, prof[q + 1].x); var dz: float = prof[q + 1].y - prof[q].y; var de: float = prof[q + 1].x - prof[q].x
			for i in k: var j := (i + 1) % k; var m: Vector2 = G.nor(p, i); var N := Vector3(m.x * dz, -de, m.y * dz).normalized(); var l := p[i].distance_to(p[j]); f.quad(v3(a[i], y + prof[q].y), v3(a[j], y + prof[q].y), v3(b[j], y + prof[q + 1].y), v3(b[i], y + prof[q + 1].y), N, Vector2(0, y + prof[q].x + prof[q].y), Vector2(l, y + prof[q].x + prof[q].y), Vector2(l, y + prof[q + 1].x + prof[q + 1].y), Vector2(0, y + prof[q + 1].x + prof[q + 1].y), Color(kind, lum, 0.8 if N.y < -0.3 else 1.0))
	func acrotere(p: PackedVector2Array, y: float, s := 0.35, h := 1.0) -> void: moulure(p, y, [Vector2(0, -0.45), Vector2(s * 0.5, -0.4), Vector2(s, -0.05), Vector2(s, 0.2), Vector2(0.06, 0.28), Vector2(0.06, h), Vector2(-0.35, h), Vector2(-0.35, 0.05)]); toit(load("res://tools/batir.gd").dec(p, -0.3), y + 0.08)
	func corniche(p: PackedVector2Array, y: float, s := 0.7) -> void: moulure(p, y, [Vector2(0, -0.95), Vector2(0.10, -0.95), Vector2(0.10, -0.70), Vector2(0.22, -0.60), Vector2(0.24, -0.42), Vector2(s * 0.8, -0.26), Vector2(s, -0.05), Vector2(s, 0.10), Vector2(0.0, 0.2)])
	func bandeau(p: PackedVector2Array, y: float, s := 0.16, h := 0.34) -> void: moulure(p, y, [Vector2(0, -h * 0.5), Vector2(s, -h * 0.3), Vector2(s, h * 0.35), Vector2(0, h * 0.5)])
	## Volume de révolution (coupoles, réservoirs, flèches). prof : (rayon, hauteur)
	func tour(c: Vector2, y: float, prof: Array, seg := 14, kind := 1.0, lum := 1.0, det := false, m := 2) -> void:
		var X := d if det else f
		for q in prof.size() - 1:
			var dz: float = prof[q + 1].y - prof[q].y; var dr: float = prof[q + 1].x - prof[q].x
			for i in seg: var a := TAU * i / seg; var b := TAU * (i + 1) / seg; var A := Vector2(cos(a), sin(a)); var C_ := Vector2(cos(b), sin(b)); var Na := Vector3(A.x * dz, -dr, A.y * dz).normalized(); var Nb := Vector3(C_.x * dz, -dr, C_.y * dz).normalized(); var r0: float = prof[q].x; var r1: float = prof[q + 1].x; X.quad(v3(c + A * r0, y + prof[q].y), v3(c + C_ * r0, y + prof[q].y), v3(c + C_ * r1, y + prof[q + 1].y), v3(c + A * r1, y + prof[q + 1].y), Na, Vector2(a * maxf(r0, 1), y + prof[q].y), Vector2(b * maxf(r0, 1), y + prof[q].y), Vector2(b * maxf(r0, 1), y + prof[q + 1].y), Vector2(a * maxf(r0, 1), y + prof[q + 1].y), Color(m / 15.0, 0.9, 1) if det else Color(kind, lum, 1), Nb)
	# --- Pièces -------------------------------------------------------------------------------------------------------
	## Boîte dans le repère d'une façade : x le long, y du sol, z vers la rue. faces : f devant, c côtés, h dessus, b dessous
	func bo(o: Vector2, t: Vector2, x: float, y: float, z: float, w: float, h: float, p: float, m: int, faces := "fchb", X: M = null, cc := Color(-1, 0, 0)) -> void:
		var T := Vector3(t.x, 0, t.y); var N := Vector3(t.y, 0, -t.x); var U := Vector3.UP; var O := v3(o, y) + T * x + N * z; var a := T * w / 2; var e := N * p; var H := U * h; var C_ := cc if cc.r >= 0 else col(m); if X == null: X = d
		if "f" in faces: X.quad(O - a + e, O + a + e, O + a + e + H, O - a + e + H, N, Vector2(x - w / 2, y), Vector2(x + w / 2, y), Vector2(x + w / 2, y + h), Vector2(x - w / 2, y + h), C_)
		if "c" in faces: X.quad(O + a, O + a + e, O + a + e + H, O + a + H, T, Vector2(0, y), Vector2(p, y), Vector2(p, y + h), Vector2(0, y + h), C_); X.quad(O - a, O - a + e, O - a + e + H, O - a + H, -T, Vector2(0, y), Vector2(p, y), Vector2(p, y + h), Vector2(0, y + h), C_)
		if "h" in faces: X.quad(O - a + H, O + a + H, O + a + e + H, O - a + e + H, U, Vector2(-w / 2, 0), Vector2(w / 2, 0), Vector2(w / 2, p), Vector2(-w / 2, p), C_)
		var S_ := C_; S_.b = 0.55; if "b" in faces: X.quad(O - a, O + a, O + a + e, O - a + e, -U, Vector2(-w / 2, 0), Vector2(w / 2, 0), Vector2(w / 2, p), Vector2(-w / 2, p), S_)
	func panneau(o: Vector2, t: Vector2, x: float, y: float, z: float, w: float, h: float, m: int, de := 0.0) -> void: var T := Vector3(t.x, 0, t.y); var N := Vector3(t.y, 0, -t.x); var O := v3(o, y) + T * x + N * z; d.quad(O - T * w / 2, O + T * w / 2, O + T * w / 2 + Vector3.UP * h, O - T * w / 2 + Vector3.UP * h, N, Vector2(de, 0), Vector2(de + w, 0), Vector2(de + w, h), Vector2(de, h), col(m))
	func fronton(o: Vector2, t: Vector2, y: float, w: float, h: float, p: float, m: int) -> void:
		var T := Vector3(t.x, 0, t.y); var N := Vector3(t.y, 0, -t.x); var O := v3(o, y); var a := O - T * w / 2; var b := O + T * w / 2; var s := O + Vector3.UP * h; var e := N * p; var C_ := col(m); d.tri(a + e, b + e, s + e, N, Vector2(0, 0), Vector2(w, 0), Vector2(w / 2, h), C_); var n1 := (Vector3.UP * w / 2 - T * h).normalized(); var n2 := (Vector3.UP * w / 2 + T * h).normalized(); d.quad(a, s, s + e, a + e, n1, Vector2(0, 0), Vector2(w / 2, 0), Vector2(w / 2, p), Vector2(0, p), C_); d.quad(b, s, s + e, b + e, n2, Vector2(0, 0), Vector2(w / 2, 0), Vector2(w / 2, p), Vector2(0, p), C_)
		var S_ := C_; S_.b = 0.55; d.quad(a, b, b + e, a + e, Vector3.DOWN, Vector2.ZERO, Vector2(w, 0), Vector2(w, p), Vector2(0, p), S_)
	## Fenêtre encadrée. riche : 0 simple, 1 fronton triangulaire, 2 corniche sur consoles
	func fenetre(b: Dictionary, y: float, riche := 0, m := 0, garde := true) -> void:
		if y > 34.0 and riche == 0: var q: float = b["w"] / 3.0; bo(b["c"], b["t"], 0, y + 3.02, 0.0, q * 1.84, 0.26, 0.15, m, "fb"); bo(b["c"], b["t"], 0, y + 0.57, 0.0, q * 1.90, 0.15, 0.24, m, "fh"); return
		var k: float = b["w"] / 3.0; var o: Vector2 = b["c"]; var t: Vector2 = b["t"]; var l := 0.69 * k; var y0 := y + 0.72; var H := 2.30
		for s in [-1, 1]: bo(o, t, s * (l + 0.10), y0, 0.0, 0.20, H, 0.11, m, "fc")
		bo(o, t, 0, y0 + H, 0.0, l * 2 + 0.46, 0.26, 0.15, m, "fchb"); bo(o, t, 0, y0 - 0.15, 0.0, l * 2 + 0.52, 0.15, 0.24, m, "fchb")
		if riche == 1: fronton(o, t, y0 + H + 0.30, l * 2 + 0.86, 0.48, 0.30, m); bo(o, t, 0, y0 + H + 0.22, 0.0, l * 2 + 0.92, 0.10, 0.32, m, "fcb")
		elif riche == 2: bo(o, t, 0, y0 + H + 0.24, 0.0, l * 2 + 0.80, 0.13, 0.34, m, "fchb")
		if riche > 0: for s in [-1, 1]: bo(o, t, s * (l + 0.14), y0 + H - 0.22, 0.0, 0.15, 0.46, 0.22, m, "fcb")
		if garde: panneau(o, t, 0, y0, 0.20, l * 2 + 0.16, 0.92, 7); bo(o, t, 0, y0 + 0.90, 0.16, l * 2 + 0.2, 0.05, 0.07, 1, "fh")
	## Balcon filant le long des arêtes d'un contour (indices i de p). verre : garde-corps vitré
	func filant(p: PackedVector2Array, y: float, s := 0.80, m := 0, gc := 7, ep := 0.20, consoles: Array = []) -> void:
		var G = load("res://tools/batir.gd"); var a: PackedVector2Array = G.dec(p, s); var g: PackedVector2Array = G.dec(p, s - 0.06); var k := p.size(); var cu := 0.0
		for i in k:
			var j := (i + 1) % k; var n2: Vector2 = G.nor(p, i); var N := Vector3(n2.x, 0, n2.y); var l := a[i].distance_to(a[j]); var C_ := col(m); var S_ := C_; S_.b = 0.5
			d.quad(v3(a[i], y - ep), v3(a[j], y - ep), v3(a[j], y), v3(a[i], y), N, Vector2(cu, y - ep), Vector2(cu + l, y - ep), Vector2(cu + l, y), Vector2(cu, y), C_); d.quad(v3(p[i], y), v3(p[j], y), v3(a[j], y), v3(a[i], y), Vector3.UP, Vector2(cu, 0), Vector2(cu + l, 0), Vector2(cu + l, s), Vector2(cu, s), C_); d.quad(v3(p[i], y - ep), v3(p[j], y - ep), v3(a[j], y - ep), v3(a[i], y - ep), Vector3.DOWN, Vector2(cu, 0), Vector2(cu + l, 0), Vector2(cu + l, s), Vector2(cu, s), S_)
			if gc >= 0: d.quad(v3(g[i], y), v3(g[j], y), v3(g[j], y + 0.98), v3(g[i], y + 0.98), N, Vector2(cu, 0), Vector2(cu + l, 0), Vector2(cu + l, 0.98), Vector2(cu, 0.98), col(gc)); var t := (g[j] - g[i]).normalized(); bo((g[i] + g[j]) / 2, t, 0, y + 0.96, -0.03, g[i].distance_to(g[j]), 0.06, 0.08, 1 if gc == 7 else 9, "fh")
			cu += l
		for b in consoles: for q in [-0.5, 0.5]: if q < 0 or b["q"] == b["nb"] - 1: bo(b["c"], b["t"], q * b["w"], y - ep - 0.42, 0.0, 0.22, 0.42, s * 0.62, m, "fcb"); bo(b["c"], b["t"], q * b["w"], y - ep - 0.16, 0.0, 0.26, 0.16, s * 0.92, m, "fcb")
	func modillons(p: PackedVector2Array, y: float, s: float, pas := 0.9, m := 0) -> void:
		var G = load("res://tools/batir.gd"); for i in p.size(): var j := (i + 1) % p.size(); var l := p[i].distance_to(p[j]); var n := int(l / pas); var t := (p[j] - p[i]).normalized(); for q in n: bo(p[i], t, (q + 0.5) * l / n, y, 0.18, 0.26, 0.26, s, m, "fcb")
	func pilastre(b: Dictionary, x: float, y0: float, y1: float, w: float, p: float, m := 0, base := true) -> void: bo(b["c"], b["t"], x * b["w"], y0, 0.0, w, y1 - y0, p, m, "fch", f if base else null, Color(0.5, 0, 1) if base else Color(-1, 0, 0))
	func store(b: Dictionary) -> void: # toile de boutique, sur deux travées
		var t: Vector2 = b["t"]; var T := Vector3(t.x, 0, t.y); var N := Vector3(t.y, 0, -t.x); var w: float = b["w"] * 2 * 0.86; var O: Vector3 = v3(b["c"], 0) + T * b["w"] * 0.5; var a: Vector3 = O - T * w / 2; var e: Vector3 = O + T * w / 2; var h1 := Vector3.UP * 3.42; var h2 := Vector3.UP * 2.62 + N * 1.35; var C_ := col(5); var n1 := (N * 0.8 + Vector3.UP * 1.35).normalized(); d.quad(a + h2, e + h2, e + h1 + N * 0.05, a + h1 + N * 0.05, n1, Vector2(0, 0), Vector2(w, 0), Vector2(w, 1.5), Vector2(0, 1.5), C_); var S_ := C_; S_.b = 0.6
		d.quad(a + h2 - Vector3.UP * 0.02, e + h2 - Vector3.UP * 0.02, e + h1 + N * 0.05 - Vector3.UP * 0.02, a + h1 + N * 0.05 - Vector3.UP * 0.02, -n1, Vector2(0, 0), Vector2(w, 0), Vector2(w, 1.5), Vector2(0, 1.5), S_); d.quad(a + h2 - Vector3.UP * 0.26, e + h2 - Vector3.UP * 0.26, e + h2, a + h2, N, Vector2(0, 1.5), Vector2(w, 1.5), Vector2(w, 1.76), Vector2(0, 1.76), C_)
		for q in [[a, -T], [e, T]]: d.tri(q[0] + h2, q[0] + h1 + N * 0.05, q[0] + Vector3.UP * 2.62 + N * 0.05, q[1], Vector2(0, 0), Vector2(0, 1.5), Vector2(1.3, 0), S_)
	func clim(b: Dictionary, y: float) -> void: bo(b["c"], b["t"], 0.55 * b["w"] / 3.0, y + 0.05, 0.06, 0.82, 0.56, 0.32, 11, "fchb")
	func lucarne(b: Dictionary, y: float, z := -0.55, w := 1.45, h := 1.9, m := 0) -> void:
		var o: Vector2 = b["c"]; var t: Vector2 = b["t"]; bo(o, t, 0, y, z - 2.4, w, h, 2.4, 2, "c"); for s in [-1, 1]: bo(o, t, s * (w / 2 - 0.09), y, z, 0.20, h, 0.14, m, "fc")
		bo(o, t, 0, y, z, w, 0.18, 0.18, m, "fch"); bo(o, t, 0, y + h - 0.16, z, w + 0.16, 0.18, 0.20, m, "fchb"); panneau(o, t, 0, y + 0.16, z + 0.02, w - 0.36, h - 0.3, 3); bo(o, t, 0, y + 0.16, z + 0.02, 0.06, h - 0.3, 0.04, 4, "f"); bo(o, t, 0, y + h * 0.62, z + 0.02, w - 0.36, 0.05, 0.04, 4, "f")
		var N := Vector2(t.y, -t.x); fronton(o + N * (z - 2.4), t, y + h + 0.02, w + 0.42, 0.62, 2.68, 2); fronton(o + N * (z + 0.18), t, y + h + 0.02, w + 0.30, 0.54, 0.14, m)
	func cheminee(c: Vector2, y: float, h := 2.8, a := 0.0) -> void:
		var t := Vector2(cos(a), sin(a)); var n := Vector2(t.y, -t.x); for q in [[t, n, 2.6, 0.95], [-t, -n, 2.6, 0.95]]: bo(c + q[1] * -0.475, q[0], 0, y, 0.0, q[2], h, q[3], 0, "fch", f, Color(0.5, 0, 1))
		bo(c - n * 0.6, t, 0, y + h, 0.0, 2.9, 0.22, 1.2, 0, "fchb"); bo(c + n * 0.6, -t, 0, y + h, 0.0, 2.9, 0.22, 1.2, 0, "f"); for q in 5: tour(c + t * (q - 2) * 0.5, y + h + 0.2, [Vector2(0.15, 0), Vector2(0.12, 0.62), Vector2(0.16, 0.66), Vector2(0.10, 0.70)], 6, 0, 0, true, 12)
	func reservoir(c: Vector2, y: float) -> void:
		for q in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]: tour(c + q * 1.15, y, [Vector2(0.11, 0), Vector2(0.11, 2.6)], 5, 1.0, 1.0)
		tour(c, y + 2.6, [Vector2(0.0, 0), Vector2(1.9, 0.0), Vector2(1.85, 3.3), Vector2(2.05, 3.32), Vector2(0.0, 4.7)], 14, 0.5, 0.0)
	func machin(x: float, y: float, z: float, w: float, p: float, h: float) -> void:
		var c := Vector2(x, y); bo(c - Vector2(0, -p / 2), Vector2(1, 0), 0, z, 0.0, w, h, p, 0, "fch", f, Color(1, 1, 1)); bo(c + Vector2(0, -p / 2), Vector2(-1, 0), 0, z, 0.0, w, h, p, 0, "f", f, Color(1, 1, 1)); bo(c + Vector2(0, p / 2), Vector2(1, 0), 0, z + h, -p * 0.8, w * 0.7, 0.35, p * 0.6, 11, "fch")
	func fleche(z: float, h: float, r: float, c := Vector2.ZERO) -> void: tour(c, z, [Vector2(r, 0), Vector2(r * 0.7, h * 0.3), Vector2(r * 0.75, h * 0.32), Vector2(r * 0.35, h * 0.7), Vector2(0.03, h)], 8, 0.5, 0.0)
	func secours(b: Array, y0: int, y1: int) -> void: # escalier de secours sur trois travées
		if b.size() < 3: return
		var m: Dictionary = b[1]; var o: Vector2 = m["c"]; var t: Vector2 = m["t"]; var T := Vector3(t.x, 0, t.y); var N := Vector3(t.y, 0, -t.x)
		for k in range(y0, y1 + 1):
			var y: float = load("res://tools/batir.gd").hau(k) + 0.55; bo(o, t, 0, y, 0.0, 6.4, 0.09, 1.25, 8, "fchb"); panneau(o, t, 0, y + 0.08, 1.23, 6.4, 0.95, 8); bo(o, t, 0, y + 1.0, 1.19, 6.4, 0.05, 0.06, 1, "fhb"); for s in [-1, 1]: bo(o, t, s * 3.15, y + 0.08, 0.0, 0.05, 0.95, 1.24, 8, "c"); bo(o, t, s * 3.15, y - 0.9, 0.0, 0.07, 0.9, 0.9, 1, "c")
			if k < y1:
				var g := 1.0 if k % 2 else -1.0; var A := v3(o, y + 0.08) - T * g * 2.2 + N * 0.35; var E := v3(o, y + 3.68) + T * g * 2.0 + N * 0.35; var C_ := col(8); for w in [0.0, 0.62]: d.quad(A + N * w, E + N * w, E + N * w + Vector3.UP * 0.22, A + N * w + Vector3.UP * 0.22, N, Vector2(0, 0), Vector2(5, 0), Vector2(5, 0.2), Vector2(0, 0.2), col(1))
				d.quad(A, E, E + N * 0.62, A + N * 0.62, Vector3.UP, Vector2(0, 0), Vector2(5.4, 0), Vector2(5.4, 0.62), Vector2(0, 0.62), C_)
	func boutiques(b: Array) -> void: for q in b: if q["q"] % 2 == 0 and q["g"]: store(q)
	func socle(p: PackedVector2Array) -> void: moulure(p, 0.0, [Vector2(0.14, -0.6), Vector2(0.14, 0.55), Vector2(0.0, 0.68)])
	## Immeuble de pierre : balcons filants à l'étage noble et sous le toit, fenêtres encadrées, corniche à modillons.
	func pierre(p: PackedVector2Array, n: int, m := 0) -> Array:
		var G = load("res://tools/batir.gd"); var h: float = G.hau(n); var b := mur(p, 0, p, h); socle(p); bandeau(p, 4.55, 0.24, 0.42); boutiques(b); corniche(p, h + 0.1); modillons(p, h - 0.62, 0.38)
		for q in b: if q["q"] == 0 or q["q"] % 2 == 0: pilastre(q, -0.5, 0.0, 4.35, 0.62, 0.20, m); if q["q"] == q["nb"] - 1: pilastre(q, 0.5, 0.0, 4.35, 0.62, 0.20, m)
		for k in n: for q in b: fenetre(q, G.hau(k), 1 if k == 1 else (2 if k == 0 or k == 2 else 0), m, k != 1 and k != n - 1)
		filant(p, G.hau(1) + 0.66, 0.78, m, 7, 0.18, b); filant(p, G.hau(n - 1) + 0.66, 0.62, m, 7, 0.16, []); return b
	func mansarde(p: PackedVector2Array, b: Array, y: float, m := 0, dd := 3.5) -> void: # brisis raide, terrasson, lucarnes
		var G = load("res://tools/batir.gd"); var q1: PackedVector2Array = G.dec(p, -1.25); var q2: PackedVector2Array = G.dec(p, -5.2); mur(G.dec(p, 0.05), y, q1, y + dd, 1.0, 1.0); moulure(q1, y + dd, [Vector2(0.0, -0.05), Vector2(0.18, 0.0), Vector2(0.18, 0.16), Vector2(0.0, 0.22)], 1.0, 1.0); mur(q1, y + dd + 0.15, q2, y + dd + 1.5, 1.0, 1.0); toit(q2, y + dd + 1.5, 1.0)
		for q in b: if q["g"]: lucarne(q, y + 0.5, -0.32, 1.45, 1.95, m)

func genre(i: int) -> Array:
	var b := B.new(); b.st = STYLES[i]; b.bay = 1.6 if b.st in [1, 5] else 3.0
	match i:
		0: # tour Art déco à gradins, nervures de pierre
			var p := rond(27, 27, 6, 3); var y := 0.0; var c := [[1.0, 0, 7], [0.80, 7, 16], [0.60, 16, 22], [0.40, 22, 25]]
			for q in c:
				var e := ech(p, q[0]); var y1 := hau(q[2]); var s := b.mur(e, y, e, y1); if y == 0: b.socle(e); b.boutiques(s)
				for g in s: b.pilastre(g, -0.5, 0.0 if y == 0 else y - 0.6, y1 + 1.3 + (0.9 if g["q"] % 2 == 0 else 0.0), 0.55, 0.42); if g["q"] == g["nb"] - 1: b.pilastre(g, 0.5, 0.0 if y == 0 else y - 0.6, y1 + 1.3, 0.55, 0.42)
				for k in range(q[1], q[2]): for g in s: b.bo(g["c"], g["t"], 0, hau(k) - 0.02, 0.0, g["w"] - 0.6, 0.62, 0.16, 0, "fh"); b.bo(g["c"], g["t"], 0, hau(k) + 0.6, 0.0, 1.5, 0.12, 0.26, 0, "fhb")
				if y == 0: b.bandeau(e, 4.55, 0.55, 0.5)
				b.acrotere(e, y1, 0.3); y = y1 + 0.05
			b.tour(Vector2.ZERO, hau(25) + 0.8, [Vector2(4.6, 0), Vector2(4.4, 2.6), Vector2(3.2, 3.0), Vector2(3.0, 5.2), Vector2(1.6, 6.4), Vector2(0.5, 8.0)], 12, 1.0, 1.0); b.fleche(hau(25) + 8.5, 14, 0.5); return [b, 27, 27, hau(25)]
		1: # obélisque de verre, résille d'acier
			var p := poly(8, 15, PI / 8); b.mur(p, 0, p, hau(3)); b.acrotere(p, hau(3), 0.7, 0.6); var A := ech(p, 0.92); var C_ := ech(p, 0.62); var y0 := hau(3); var y1 := hau(33); b.mur(A, y0, C_, y1); b.mur(C_, y1, ech(p, 0.70), y1 + 1.5, 0.5); b.mur(ech(p, 0.70), y1 + 1.5, ech(p, 0.34), y1 + 13, 0.5, 1.0); b.toit(ech(p, 0.34), y1 + 13); b.fleche(y1 + 13, 24, 0.7)
			var nz := 6; for f in 8:
				for z in nz: for s in [0, 1]: var a := float(z) / nz; var e := float(z + 1) / nz; var g: int = f + (s if z % 2 == 0 else 1 - s); var P0 := A[g % 8].lerp(C_[g % 8], a); var g2 := f + (0.5); var M0 := (A[f].lerp(A[(f + 1) % 8], 0.5)).lerp(C_[f].lerp(C_[(f + 1) % 8], 0.5), e if z % 2 == 0 else e); var Q := P0; _barre(b, B.v3(Q, lerpf(y0, y1, a)), B.v3(M0, lerpf(y0, y1, e)), 0.42, B.v3(nor(p, f), 0))
				for z in nz: var e := float(z) / nz; _barre(b, B.v3(A[f].lerp(C_[f], e), lerpf(y0, y1, e)), B.v3(A[(f + 1) % 8].lerp(C_[(f + 1) % 8], e), lerpf(y0, y1, e)), 0.34, B.v3(nor(p, f), 0))
			_plateaux(b, A, C_, 3, 33, 0.14); return [b, 27, 27, y1 + 2]
		2: # tour ronde, balcons annulaires
			var p := poly(20, 12.6); var q := poly(20, 14.6); var s := b.mur(q, 0, q, hau(1)); b.acrotere(q, hau(1), 0.6); b.boutiques(s); b.mur(p, hau(1), p, hau(17)); for k in range(2, 17): b.filant(ech(p, 1.0), hau(k), 1.35 + 0.35 * sin(k * 0.9), 6, 13, 0.22)
			b.acrotere(p, hau(17), 1.4); var t := poly(20, 9.2); b.mur(t, hau(17), t, hau(19)); b.acrotere(t, hau(19), 0.9); b.tour(Vector2.ZERO, hau(19) + 0.6, [Vector2(4, 0), Vector2(3.8, 2.6), Vector2(1.0, 3.6)], 14); b.fleche(hau(19) + 4, 9, 0.3); return [b, 28, 28, hau(17)]
		3: # gratte-ciel de brique à retraits
			var p := rect(28, 28, 2.4); var y := 0.0
			for q in [[1.0, 0, 7], [0.82, 7, 15], [0.62, 15, 23], [0.42, 23, 28]]:
				var e := ech(p, q[0]); var y1 := hau(q[2]); var s := b.mur(e, y, e, y1); if y == 0: b.socle(e); b.boutiques(s); b.bandeau(e, 4.55, 0.35, 0.6)
				for g in s: if g["q"] % 2 == 0: b.pilastre(g, -0.5, 0.0 if y == 0 else y - 0.4, y1 + 0.4, 0.80, 0.34); if g["q"] == g["nb"] - 1: b.pilastre(g, 0.5, 0.0 if y == 0 else y - 0.4, y1 + 0.4, 0.80, 0.34)
				for k in range(q[1], q[2]): for g in s: b.fenetre(g, hau(k), 2 if k == q[2] - 1 else 0, 10, false)
				b.corniche(e, y1, 0.6); b.modillons(e, y1 - 0.62, 0.32, 1.2, 10); b.acrotere(e, y1 + 0.2, 0.2, 1.1); y = y1
			b.reservoir(Vector2(-9, 9), hau(7) + 0.3); b.mur(ech(p, 0.38), y + 1, ech(p, 0.12), y + 13, 1.0, 1.0); b.fleche(y + 12.5, 22, 0.7); return [b, 28, 28, y + 3]
		4: # résidence en L, loggias profondes
			var p := ell(29, 29, 13.5); var s := b.mur(p, 0, p, hau(7)); b.socle(p); b.bandeau(p, 4.55, 0.3, 0.4); b.boutiques(s); b.acrotere(p, hau(7), 0.35)
			for k in 7:
				for g in s:
					if not g["g"]: continue
					var pl: bool = (int(g["q"]) / 2 + k / 3) % 2 == 0 and int(g["q"]) / 2 * 2 + 1 < g["nb"]
					if pl:
						if g["q"] % 2 == 1: continue
						var x: float = 0.5 * g["w"]; var y := hau(k) + 0.62; b.bo(g["c"], g["t"], x, y - 0.2, 0.0, 5.4, 0.2, 1.5, 6, "fchb"); b.panneau(g["c"], g["t"], x, y, 1.44, 5.3, 1.0, 13); b.bo(g["c"], g["t"], x, y + 1.0, 1.40, 5.4, 0.05, 0.08, 9, "fh")
						for e in [-1, 1]: b.bo(g["c"], g["t"], x + e * 2.68, y, 0.0, 0.10, 2.6 if e > 0 else 1.0, 1.48, 6, "fc")
					else:
						b.fenetre(g, hau(k), 0, 6, false)
						if (g["q"] * 7 + k * 3) % 5 == 0: b.clim(g, hau(k))
			b.machin(-8, 6, hau(7) + 0.1, 5, 6, 2.6); b.machin(6, -8, hau(7) + 0.1, 6, 4, 2.0); b.reservoir(Vector2(-8, -7), hau(7)); return [b, 29, 29, hau(7)]
		5: # immeuble d'angle à rotonde et coupole
			var p := rotonde(27, 27, 4.3, 3.0, [0]); var s := b.pierre(p, 5); var y := hau(5) + 0.15; var q := rect(26.6, 26.6, 1.2); var bb := s.filter(func(g): return g["L"] > 5); b.mansarde(q, bb, y); var c := Vector2(10.5, 10.5)
			b.tour(c, y, [Vector2(4.35, 0), Vector2(4.35, 1.5), Vector2(4.6, 1.6), Vector2(4.6, 1.85), Vector2(4.25, 2.0), Vector2(4.15, 3.6), Vector2(3.7, 5.2), Vector2(2.7, 6.6), Vector2(1.3, 7.5), Vector2(0.9, 7.6), Vector2(0.9, 9.0), Vector2(1.15, 9.1), Vector2(0.3, 10.2), Vector2(0.06, 13.0)], 18); for g in s: if g["L"] < 5: b.lucarne(g, y + 1.9, -0.12, 1.2, 1.7)
			b.cheminee(Vector2(-8, 0), y + 3.4, 3.0, PI / 2); b.cheminee(Vector2(2, -8), y + 3.4, 3.0); b.cheminee(Vector2(-3, 8), y + 3.4, 2.6); return [b, 27, 27, y + 4]
		6: # hôtel de ville bourgeois : pavillon central, quatre pentes
			var p := rect(27, 27, 1.1); var s := b.pierre(p, 5); var y := hau(5) + 0.15; b.mansarde(p, s, y); for q in 4: var a := PI / 2 * q; var c := Vector2(cos(a), sin(a)) * 12.6; var t := Vector2(-sin(a), cos(a)); b.bo(c, t, 0, y - 0.2, 0.0, 6.4, 5.0, 1.35, 0, "fch", b.f, Color(0.5, 0, 1)); b.fronton(c, t, y + 4.8, 7.2, 2.1, 1.7, 0); b.panneau(c, t, 0, y + 0.9, 1.38, 1.9, 2.7, 3); b.bo(c, t, 0, y + 3.7, 1.34, 5.6, 0.3, 0.34, 0, "fchb"); b.panneau(c, t, 0, y + 0.8, 1.62, 2.4, 0.95, 7); for e in [-1, 1]: b.bo(c, t, e * 1.15, y + 0.7, 1.34, 0.32, 3.1, 0.22, 0, "fc"); b.panneau(c, t, e * 2.3, y + 1.2, 1.38, 0.8, 2.0, 3)
			b.cheminee(Vector2(-8, 4), y + 3.4, 3.0, PI / 2); b.cheminee(Vector2(8, -4), y + 3.4, 3.0, PI / 2); b.cheminee(Vector2(4, 8), y + 3.4); b.cheminee(Vector2(-4, -8), y + 3.4); return [b, 27, 27, y + 4]
		7: # barre courbe, brise-soleil
			var p := arc(22, 36, 0.72); var s := b.mur(p, 0, p, hau(12)); b.socle(p); b.boutiques(s); for k in range(1, 12): b.filant(p, hau(k) + 0.05, 1.15 if k % 3 else 1.7, 6, 13 if k % 3 else 7, 0.20)
			b.acrotere(p, hau(12), 1.0); for g in s: if g["q"] % 4 == 0: b.pilastre(g, -0.5, 0, hau(12) + 1.0, 0.35, 1.25)
			b.machin(0, -8, hau(12), 5, 6, 3); b.machin(1, 7, hau(12), 5, 5, 2.4); return [b, 18, 46, hau(12)]
		8: # terrasses hexagonales plantées
			var p := poly(6, 15); var y := 0.0; var q := [[1.0, 0, 3], [0.90, 3, 6], [0.80, 6, 9], [0.70, 9, 12], [0.58, 12, 15]]
			for e in q:
				var c := ech(p, e[0], 0.10 * e[1] / 3.0); var y1 := hau(e[2]); var s := b.mur(c, y, c, y1); if y == 0: b.socle(c); b.boutiques(s)
				for k in range(maxi(1, e[1]), e[2]): b.filant(c, hau(k) + 0.05, 0.95, 6, 13, 0.18)
				b.filant(c, y1, 0.5, 6, 14, 0.3); b.toit(dec(c, 0.0), y1); y = y1
			b.machin(0, 0, y, 5, 4, 2.6); return [b, 28, 26, y]
		9: # tours jumelles reliées
			var ba := rond(34, 26, 4, 3); b.mur(ba, 0, ba, hau(2)); b.acrotere(ba, hau(2), 0.8, 0.7)
			for s in [-1, 1]:
				var p := depl(rond(12, 20, 5.0, 4), Vector2(s * 9.5, 0)); var n: int = 20 + s * 2; var w := b.mur(p, hau(2), p, hau(n)); b.moulure(p, hau(n), [Vector2(0, 0), Vector2(0.4, 0.2), Vector2(0.4, 2.4), Vector2(-0.3, 2.4), Vector2(-0.3, 0.2)]); b.toit(p, hau(n) + 0.2); for g in w: if g["q"] % 2 == 0: b.pilastre(g, -0.5, hau(2), hau(n) + 1.8, 0.16, 0.42)
				_plateaux(b, p, p, 3, n, 0.16); b.fleche(hau(n) + 1, 14 + s * 4, 0.35, Vector2(s * 9.5, 0))
			for y in [hau(12), hau(17)]: var p := rect(9, 6); b.mur(p, y, p, y + 7.2); b.mur(p, y, dec(p, -1.5), y - 1.6, 0.5); b.toit(p, y + 7.2); b.bandeau(p, y, 0.25, 0.5); b.bandeau(p, y + 7.2, 0.25, 0.5)
			return [b, 32, 24, hau(20)]
		10: # la Voile
			var p := feuille(34, 21); var q := ech(p, 1.1); b.mur(q, 0, q, hau(1)); b.acrotere(q, hau(1), 0.8, 0.5); var y := hau(1); var pr := p; var np := 9
			for k in np: var t := float(k + 1) / np; var c := PackedVector2Array(); c = _voile(p, t); var y1 := hau(1 + (k + 1) * 3); b.mur(pr, y, c, y1); _plateaux(b, pr, c, 1 + k * 3, 1 + (k + 1) * 3, 0.42); pr = c; y = y1
			b.mur(pr, y, dec(pr, -0.6), y + 3.0, 0.5, 1.0); b.toit(dec(pr, -0.6), y + 2.6); var s0 := Vector3(0, hau(1), -18.0); var s1 := Vector3(0, y + 12, -13.0); _barre(b, s0, s1, 0.7, Vector3(0, 0, -1)); b.fleche(y + 2, 12, 0.3, Vector2(0, -6)); return [b, 20, 34, y]
		11: # halle à verrière
			var p := rect(32, 24, 2); var s := b.mur(p, 0, p, hau(1)); b.socle(p); b.corniche(p, hau(1), 0.8); b.modillons(p, hau(1) - 0.6, 0.4); b.boutiques(s); for g in s: b.pilastre(g, -0.5, 0, hau(1) - 0.9, 0.5, 0.34); b.fenetre(g, hau(0), 1, 0, false)
			b.toit(p, hau(1) + 0.2); b.moulure(dec(p, -0.2), hau(1) + 0.2, [Vector2(0, 0), Vector2(0, 0.9), Vector2(-0.3, 0.9), Vector2(-0.3, 0)]); var n := 9
			for k in n: var a := PI * k / n; var e := PI * (k + 1) / n; var A := Vector2(cos(a) * 8.5, sin(a) * 6.5); var E := Vector2(cos(e) * 8.5, sin(e) * 6.5); var N := Vector3(0, sin((a + e) / 2), cos((a + e) / 2)).normalized(); b.f.quad(Vector3(-14, hau(1) + A.y, A.x), Vector3(14, hau(1) + A.y, A.x), Vector3(14, hau(1) + E.y, E.x), Vector3(-14, hau(1) + E.y, E.x), N, Vector2(0, a * 8), Vector2(28, a * 8), Vector2(28, e * 8), Vector2(0, e * 8), Color(1, 1, 1)); for q in 8: _barre(b, Vector3(-14 + q * 4.0, hau(1) + A.y, A.x), Vector3(-14 + q * 4.0, hau(1) + E.y, E.x), 0.28, N)
			for q in [-14.0, 14.0]: for k in n: var a := PI * k / n; var e := PI * (k + 1) / n; b.d.tri(Vector3(q, hau(1), 0), Vector3(q, hau(1) + sin(a) * 6.5, cos(a) * 8.5), Vector3(q, hau(1) + sin(e) * 6.5, cos(e) * 8.5), Vector3(signf(q), 0, 0), Vector2.ZERO, Vector2(cos(a), sin(a)) * 8, Vector2(cos(e), sin(e)) * 8, b.col(3))
			return [b, 32, 24, hau(1) + 5]
		12: # la Vrille : chaque plancher tourne
			var p := rond(23, 23, 6, 3); var q := ech(p, 1.18); b.mur(q, 0, q, hau(1)); b.acrotere(q, hau(1), 0.8, 0.5); var n := 34; var y := hau(1)
			for k in n: var a := ech(p, 1.0 - 0.0085 * k, 0.042 * k); var y1 := hau(k + 2); b.mur(a, y, a, y1); b.moulure(a, y1, [Vector2(-0.4, -0.14), Vector2(0.62, -0.14), Vector2(0.62, 0.10), Vector2(-0.4, 0.10)]); y = y1
			var t := ech(p, 1.0 - 0.0085 * n, 0.042 * n); b.mur(t, y, dec(t, 0.4), y + 4, 0.5, 1.0); b.toit(t, y + 3.2); b.fleche(y + 3, 16, 0.4); return [b, 23, 23, y]
		13: # Tour Concorde, siège de la Directive
			var p := poly(6, 26, PI / 6); var q := ech(p, 1.35); var s := b.mur(q, 0, q, hau(2)); b.acrotere(q, hau(2), 1.5, 1.2); for g in s: if g["q"] % 4 == 0: b.pilastre(g, -0.5, 0, hau(2), 0.5, 1.1)
			var y0 := hau(2); var y1 := hau(24); var A := p; var C_ := ech(p, 0.70); b.mur(A, y0, C_, y1); _plateaux(b, A, C_, 3, 24, 0.22); var m := ech(p, 0.86); b.mur(C_, y1, m, y1 + 1.6, 0.5); b.mur(m, y1 + 1.6, m, y1 + 6, 0.0); b.acrotere(m, y1 + 6, 0.9); var D := ech(p, 0.66); var E := ech(p, 0.40); var y2 := y1 + 7; var y3 := y2 + 72; b.mur(D, y2, E, y3); _plateaux(b, D, E, 27, 46, 0.2)
			b.mur(E, y3, ech(p, 0.62), y3 + 8, 0.5, 1.0); b.mur(ech(p, 0.62), y3 + 8, ech(p, 0.62), y3 + 15.2); b.bandeau(ech(p, 0.62), y3 + 8, 0.5, 0.7); b.bandeau(ech(p, 0.62), y3 + 15.2, 0.7, 0.9); b.mur(ech(p, 0.62), y3 + 15.2, ech(p, 0.12), y3 + 30, 1.0, 1.0); b.fleche(y3 + 29, 46, 2.4)
			for k in 6:
				var a := TAU * k / 6 + PI / 6; var r := Vector2(cos(a), sin(a)); var z0 := depl(ech(poly(8, 2.6), 1.0), r * 28.5); var z1 := depl(poly(8, 0.9), r * 12.6); b.mur(z0, 0, depl(poly(8, 1.7), r * 21.5), 70, 0.5); b.mur(depl(poly(8, 1.7), r * 21.5), 70, z1, y3 - 6, 0.5); b.moulure(depl(poly(8, 1.75), r * 21.5), 70, [Vector2(0, -1), Vector2(0.5, -0.6), Vector2(0.5, 0.6), Vector2(0, 1)]); for e in 9: _barre(b, B.v3(r * lerpf(28.5, 12.8, e / 9.0), lerpf(0, y3 - 6, e / 9.0)), B.v3(r * 26 * lerpf(1.0, 0.45, (e + 1) / 9.0) * 0.98, lerpf(y0, y3 - 6, (e + 1) / 9.0)), 0.5, B.v3(Vector2(-r.y, r.x), 0))
			return [b, 48, 48, y3 + 28]
		14: # atelier de brique, escaliers de secours
			var p := rect(27, 27, 0.0); var s := b.mur(p, 0, p, hau(6)); b.socle(p); b.bandeau(p, 4.55, 0.3, 0.5); b.boutiques(s); b.corniche(p, hau(6), 0.9); b.modillons(p, hau(6) - 0.75, 0.6, 1.1, 10); b.acrotere(p, hau(6) + 0.2, 0.15, 1.3)
			for k in 6: for g in s: b.fenetre(g, hau(k), 2 if k == 5 else 0, 10, false); if (g["q"] * 5 + k * 3) % 7 == 0: b.clim(g, hau(k))
			for g in s: if g["q"] % 2 == 0: b.pilastre(g, -0.5, 0, hau(6) - 1.0, 0.7, 0.24)
			for q in 4: var fa := s.filter(func(g): return g["n"].dot(Vector2(cos(PI / 2 * q), sin(PI / 2 * q))) > 0.9); if q % 2 == 0 and fa.size() > 5: b.secours(fa.slice(fa.size() / 2 - 2, fa.size() / 2 + 1), 0, 5)
			b.reservoir(Vector2(7, 6), hau(6) + 0.3); b.reservoir(Vector2(-8, -5), hau(6) + 0.3); b.machin(-6, 7, hau(6), 5, 4, 2.6); b.cheminee(Vector2(9, -8), hau(6), 5.0); return [b, 27, 27, hau(6) + 1]
		15: # palais à deux tourelles
			var p := rotonde(27, 27, 3.7, 2.4, [0, 1]); var s := b.pierre(p, 6); var y := hau(6) + 0.15; b.mansarde(rect(26.4, 26.4, 1.2), s.filter(func(g): return g["L"] > 5), y, 0, 4.4)
			for c in [Vector2(11.1, 11.1), Vector2(-11.1, 11.1)]: b.tour(c, y, [Vector2(3.75, 0), Vector2(3.75, 2.6), Vector2(4.1, 2.8), Vector2(4.1, 3.1), Vector2(3.6, 3.2), Vector2(2.2, 7.5), Vector2(1.0, 12.0), Vector2(0.12, 16.0), Vector2(0.05, 18.5)], 14)
			for g in s: if g["L"] < 5: b.bo(g["c"], g["t"], 0, y + 0.5, 0.0, 1.0, 1.7, 0.10, 0, "fch"); b.panneau(g["c"], g["t"], 0, y + 0.65, 0.12, 0.7, 1.4, 3)
			b.cheminee(Vector2(-7, -3), y + 4.2, 3.2, PI / 2); b.cheminee(Vector2(7, -3), y + 4.2, 3.2, PI / 2); b.cheminee(Vector2(0, -9), y + 4.2, 2.8); return [b, 27, 27, y + 4.5]
		16: # opéra : colonnade, fronton, coupole
			var p := rect(28, 26, 0.0); var s := b.mur(p, 0, p, hau(3)); b.socle(p); b.corniche(p, hau(3), 0.9); b.modillons(p, hau(3) - 0.62, 0.5); b.bandeau(p, 4.55, 0.3, 0.5); b.acrotere(p, hau(3) + 0.2, 0.1, 1.2); for k in 3: for g in s: b.fenetre(g, hau(k), 1 if k == 1 else 2, 0, k > 0)
			var o := Vector2(14.0, 0); var t := Vector2(0, 1); b.bo(o, t, 0, 0, 0.0, 20, 1.1, 5.4, 0, "fch", b.f, Color(0.5, 0, 1)); for q in 4: b.bo(o, t, 0, 0, 5.4, 20.0, 1.1 - 0.27 * (q + 1), 0.42 * (q + 1), 0, "fch")
			for q in 8: b.tour(Vector2(18.3, -8.4 + q * 2.4), 1.1, [Vector2(0.72, 0), Vector2(0.72, 0.3), Vector2(0.56, 0.45), Vector2(0.58, 4.0), Vector2(0.47, 9.6), Vector2(0.66, 9.9), Vector2(0.72, 10.3)], 12, 0.5, 0.0)
			b.bo(o, t, 0, 11.4, 0.0, 19.6, 1.7, 5.2, 0, "fchb", b.f, Color(0.5, 0, 1)); b.bo(o, t, 0, 12.9, 0.0, 20.6, 0.35, 5.7, 0, "fchb"); b.fronton(o, t, 13.25, 20.6, 3.6, 5.6, 0); b.fronton(o, t, 13.6, 16.4, 2.7, 5.66, 6)
			b.tour(Vector2(-1, 0), hau(3) + 0.3, [Vector2(8.6, 0), Vector2(8.6, 1.0), Vector2(7.6, 1.2), Vector2(7.6, 4.6), Vector2(8.3, 4.9), Vector2(8.3, 5.4)], 20, 0.5, 0.0); b.tour(Vector2(-1, 0), hau(3) + 5.7, [Vector2(7.9, 0), Vector2(7.7, 2.2), Vector2(6.6, 4.6), Vector2(4.6, 6.6), Vector2(2.0, 7.7), Vector2(1.4, 7.8), Vector2(1.4, 9.6), Vector2(1.7, 9.8), Vector2(0.2, 11.4), Vector2(0.05, 14)], 20); for q in 12: b.tour(Vector2(-1, 0) + Vector2(cos(TAU * q / 12), sin(TAU * q / 12)) * 7.9, hau(3) + 1.5, [Vector2(0.34, 0), Vector2(0.30, 3.2)], 7, 0.5, 0.0, true, 0)
			return [b, 28, 26, hau(3) + 6]
		_: # faisceau de prismes de verre
			for q in [[Vector2(-5, -4), 14.0, 15.0, 25, 0.0], [Vector2(5, 3), 13.0, 14.0, 18, 0.35], [Vector2(-3, 8), 12.0, 9.0, 11, -0.25], [Vector2(6, -7), 11.0, 10.0, 8, 0.12]]:
				var p := depl(ech(rect(q[1], q[2], 2.2), 1.0, q[4]), q[0]); var h: float = hau(q[3]); var w := b.mur(p, 0, p, h); var hi := PackedVector2Array(); b.moulure(p, h, [Vector2(0, 0), Vector2(0.2, 0.1), Vector2(0.2, 1.4), Vector2(-0.3, 1.4), Vector2(-0.3, 0.1)]); b.toit(p, h + 0.1); for g in w: if g["q"] % 2 == 0: b.pilastre(g, -0.5, hau(0), h + 1.2, 0.12, 0.36)
				_plateaux(b, p, p, 1, q[3], 0.10); b.machin(q[0].x, q[0].y, h, 4, 4, 2.2)
			b.fleche(hau(25), 20, 0.4, Vector2(-5, -4)); return [b, 28, 28, hau(18)]
	return []
static func _voile(p: PackedVector2Array, t: float) -> PackedVector2Array:
	var c := PackedVector2Array(); for v in p: c.append(Vector2(v.x * (1.0 - 0.45 * t * t), v.y * (1.0 - 0.62 * t * t) - 5.5 * t * t))
	return c
## Barre d'acier entre deux points, posée sur la façade.
func _barre(b: B, a: Vector3, e: Vector3, w: float, N: Vector3) -> void:
	var t := (e - a).normalized(); N = (N - t * N.dot(t)).normalized(); var s := N.cross(t).normalized() * w / 2; var o := N * w * 0.7; var l := a.distance_to(e); var C_ := Color(0.5, 0, 1); b.f.quad(a - s + o, e - s + o, e + s + o, a + s + o, N, Vector2(0, 0), Vector2(0, l), Vector2(w, l), Vector2(w, 0), C_); for q in [-1, 1]: b.f.quad(a + s * q, e + s * q, e + s * q + o, a + s * q + o, (s * q).normalized(), Vector2(0, 0), Vector2(0, l), Vector2(w, l), Vector2(w, 0), C_)
## Nez de plancher saillant à chaque étage (n0 à n1) d'un mur éventuellement incliné.
func _plateaux(b: B, a: PackedVector2Array, c: PackedVector2Array, n0: int, n1: int, s: float) -> void:
	var y0 := hau(n0 if a != c else 0); var y1 := hau(n1); for k in range(n0, n1):
		var t := 0.0 if a == c else inverse_lerp(hau(n0) , y1, hau(k)); var p := PackedVector2Array(); for i in a.size(): p.append(a[i].lerp(c[i], t))
		var o := dec(p, s); for i in p.size(): var j := (i + 1) % p.size(); var m := nor(p, i); var N := Vector3(m.x, 0, m.y); var l := p[i].distance_to(p[j]); var y := hau(k); var C_ := b.col(9); b.d.quad(B.v3(o[i], y - 0.12), B.v3(o[j], y - 0.12), B.v3(o[j], y + 0.12), B.v3(o[i], y + 0.12), N, Vector2(0, y), Vector2(l, y), Vector2(l, y + 0.24), Vector2(0, y + 0.24), C_); b.d.quad(B.v3(p[i], y + 0.12), B.v3(p[j], y + 0.12), B.v3(o[j], y + 0.12), B.v3(o[i], y + 0.12), Vector3.UP, Vector2(0, 0), Vector2(l, 0), Vector2(l, s), Vector2(0, s), C_); C_.b = 0.5; b.d.quad(B.v3(p[i], y - 0.12), B.v3(p[j], y - 0.12), B.v3(o[j], y - 0.12), B.v3(o[i], y - 0.12), Vector3.DOWN, Vector2(0, 0), Vector2(l, 0), Vector2(l, s), Vector2(0, s), C_)
func _init() -> void:
	var l := Array(OS.get_cmdline_user_args()).map(func(x): return int(x)); if l.is_empty(): l = range(STYLES.size())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://models/bat"))
	for i in l:
		var r := genre(i); var b: B = r[0]; for q in [["f", b.f], ["d", b.d]]:
			var m: ArrayMesh = q[1].mesh(); m.set_meta("dim", [r[1], r[2], r[3], STYLES[i]]); ResourceSaver.save(m, "res://models/bat/%s%d.res" % [q[0], i], ResourceSaver.FLAG_COMPRESS)
		print("%d : façade %d, détails %d triangles, %d × %d × %d m" % [i, b.f.ix.size() / 3, b.d.ix.size() / 3, r[1], r[2], r[3]])
	quit()
