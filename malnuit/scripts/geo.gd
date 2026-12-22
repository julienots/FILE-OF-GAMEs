class_name Geo extends RefCounted
## Constructeur de maillages : pans subdivisés avec trous et occlusion, poutres biseautées qui se tordent, profils tournés.
const S = preload("res://kit/surface.gd")

var v := PackedVector3Array()
var n := PackedVector3Array()
var t := PackedFloat32Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var c := PackedColorArray()
var ix := PackedInt32Array()
## Déformation d'ensemble : une maison n'est jamais d'aplomb.
var warp := 0.0
var mir := false
var rng := RandomNumberGenerator.new()
static var _mat := {}
static var _noise: FastNoiseLite

func _init(graine := 1, gauchi := 0.0) -> void:
	rng.seed = graine
	warp = gauchi
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.frequency = 0.12
		_noise.seed = 1911

func bend(p: Vector3) -> Vector3:
	if warp <= 0.0: return p
	var s := float(rng.seed % 97) * 13.0
	var k := smoothstep(0.0, 2.2, p.y) * warp
	return p + Vector3(_noise.get_noise_3d(p.x + s, p.y, p.z), 0.35 * _noise.get_noise_3d(p.x, p.y + s, p.z) * smoothstep(5.0, 7.0, p.y) * 4.0, _noise.get_noise_3d(p.x, p.y, p.z + s)) * k

func _add(p: Vector3, nn: Vector3, tan: Vector3, tex: Vector2, layer: int, col: Color) -> int:
	if mir:
		p.x = -p.x; nn.x = -nn.x; tan.x = -tan.x
	v.append(bend(p)); n.append(nn)
	t.append_array([tan.x, tan.y, tan.z, -1.0 if mir else 1.0])
	uv.append(tex); uv2.append(Vector2(layer, 0)); c.append(col)
	return v.size() - 1

## Pan rectangulaire : origine o, axes u et w (unitaires), normale u x w. trous : Rect2 en mètres dans (u, w).
## ao : [bas, haut, début, fin], largeur d'assombrissement au bord (0 : aucun).
func pan(o: Vector3, u: Vector3, w: Vector3, lu: float, lw: float, layer: int, tint: Color, trous: Array = [], ao := [0.5, 0.5, 0.5, 0.5], pas := 0.6, tourne := false, forme := Callable()) -> void:
	var nn := u.cross(w).normalized()
	var xs := _coupes(lu, pas, trous, true)
	var ys := _coupes(lw, pas, trous, false)
	var tile: float = S.TILE[layer]
	var start := v.size()
	var wx := xs.size()
	var off := Vector2(o.dot(u), -o.dot(w))
	for y: float in ys:
		for x: float in xs:
			var k := 1.0
			if ao[0] > 0.0: k *= lerpf(0.42, 1.0, smoothstep(0.0, ao[0], y))
			if ao[1] > 0.0: k *= lerpf(0.42, 1.0, smoothstep(0.0, ao[1], lw - y))
			if ao[2] > 0.0: k *= lerpf(0.42, 1.0, smoothstep(0.0, ao[2], x))
			if ao[3] > 0.0: k *= lerpf(0.42, 1.0, smoothstep(0.0, ao[3], lu - x))
			var p := o + u * x + w * y
			if forme.is_valid(): p = forme.call(p, x, y)
			var q := Vector2(off.x + x, off.y - y) / tile
			_add(p, nn, u if not tourne else w, Vector2(q.y, q.x) if tourne else q, layer, Color(tint.r, tint.g, tint.b, k))
	for j in ys.size() - 1:
		for i in wx - 1:
			var m := Vector2((xs[i] + xs[i + 1]) * 0.5, (ys[j] + ys[j + 1]) * 0.5)
			var dedans := false
			for r: Rect2 in trous:
				if r.has_point(m): dedans = true
			if dedans: continue
			var a := start + j * wx + i
			ix.append_array([a, a + wx + 1, a + 1, a, a + wx, a + wx + 1])
	if forme.is_valid(): _renorm(start, wx, ys.size(), Vector3(-nn.x, nn.y, nn.z) if mir else nn)

func _renorm(start: int, wx: int, wy: int, ref: Vector3) -> void:
	for j in wy:
		for i in wx:
			var a := v[start + j * wx + mini(i + 1, wx - 1)] - v[start + j * wx + maxi(i - 1, 0)]
			var b := v[start + mini(j + 1, wy - 1) * wx + i] - v[start + maxi(j - 1, 0) * wx + i]
			var nn := a.cross(b).normalized()
			n[start + j * wx + i] = nn if nn.dot(ref) > 0.0 else -nn

func _coupes(l: float, pas: float, trous: Array, en_u: bool) -> Array:
	var out := []
	var k := maxi(1, ceili(l / pas))
	for i in k + 1: out.append(l * i / k)
	for r: Rect2 in trous:
		for e in ([r.position.x, r.end.x] if en_u else [r.position.y, r.end.y]):
			if e > 0.01 and e < l - 0.01: out.append(e)
	# Bandes d'ombre près des bords.
	for e in [0.14, 0.38, l - 0.14, l - 0.38]:
		if e > 0.05 and e < l - 0.05 and l > 1.2: out.append(e)
	out.sort()
	var net := [out[0]]
	for i in range(1, out.size()):
		var garde := false
		for r: Rect2 in trous:
			for e in ([r.position.x, r.end.x] if en_u else [r.position.y, r.end.y]):
				if is_equal_approx(e, out[i]): garde = true
		if out[i] - net[-1] > 0.05 or (garde and out[i] - net[-1] > 0.001) or i == out.size() - 1: net.append(out[i])
	return net

## Poutre de a vers b, section larg x haut, arêtes abattues, légère torsion.
func poutre(a: Vector3, b: Vector3, larg: float, haut: float, layer := 0, tint := Color("4a3626"), tors := 0.02, up := Vector3.UP, ombre := 1.0) -> void:
	var d := (b - a)
	var l := d.length()
	if l < 0.01: return
	d /= l
	var side := d.cross(up).normalized()
	if side.length() < 0.1: side = d.cross(Vector3.RIGHT).normalized()
	var top := side.cross(d).normalized()
	var ch := minf(larg, haut) * 0.17
	var sec := [Vector2(-larg/2+ch, -haut/2), Vector2(larg/2-ch, -haut/2), Vector2(larg/2, -haut/2+ch), Vector2(larg/2, haut/2-ch), Vector2(larg/2-ch, haut/2), Vector2(-larg/2+ch, haut/2), Vector2(-larg/2, haut/2-ch), Vector2(-larg/2, -haut/2+ch)]
	var seg := clampi(ceili(l / 0.9), 1, 8)
	var tile: float = S.TILE[layer]
	var phase := Vector2(rng.randf() * 5.0, rng.randf() * 5.0)
	var amp := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * tors
	var f := rng.randf_range(2.0, 4.0)
	var pts := []
	for s in seg + 1:
		var k := float(s) / seg
		var o := a + d * l * k + (side * amp.x + top * amp.y) * sin(k * f + phase.x)
		var gros := 1.0 + 0.05 * sin(k * 7.0 + phase.y)
		var r := []
		for q: Vector2 in sec: r.append(o + side * q.x * gros + top * q.y * gros)
		pts.append(r)
	var per := 0.0
	for e in 8:
		var q0: Vector2 = sec[e]
		var q1: Vector2 = sec[(e + 1) % 8]
		var w := q0.distance_to(q1)
		var m := (q1 - q0).normalized()
		var nn := (side * m.y - top * m.x).normalized()
		var tg := (side * m.x + top * m.y).normalized()
		var st := v.size()
		var col := Color(tint.r, tint.g, tint.b, ombre * (0.8 if e % 2 == 0 else 1.0))
		for s in seg + 1:
			var y := l * s / seg / tile + phase.x
			_add(pts[s][e], nn, tg, Vector2(per / tile + phase.y, y), layer, col)
			_add(pts[s][(e + 1) % 8], nn, tg, Vector2((per + w) / tile + phase.y, y), layer, col)
		for s in seg:
			var i := st + s * 2
			ix.append_array([i, i + 1, i + 3, i, i + 3, i + 2])
		per += w
	for bout in 2:
		var r: Array = pts[0 if bout == 0 else seg]
		var nn := -d if bout == 0 else d
		var st := v.size()
		for q in 8: _add(r[q], nn, side, sec[q] / tile + phase, layer, Color(tint.r * .8, tint.g * .8, tint.b * .8, ombre))
		for q in range(1, 7): ix.append_array([st, st + q, st + q + 1] if bout == 1 else [st, st + q + 1, st + q])

## Bloc aux arêtes abattues (pierre, marche, caisson). Centre, taille.
func bloc(o: Vector3, s: Vector3, layer: int, tint: Color, base := Basis.IDENTITY, ombre := 1.0) -> void:
	poutre(o - base.z * s.z / 2, o + base.z * s.z / 2, s.x, s.y, layer, tint, 0.0, base.y, ombre)

## Solide de révolution : profil [[rayon, hauteur], ...].
func tour(o: Vector3, profil: Array, layer: int, tint: Color, cotes := 20, bosse := 0.0) -> void:
	var st := v.size()
	var tile: float = S.TILE[layer]
	var acc := 0.0
	for j in profil.size():
		var r: float = profil[j][0]
		if j > 0: acc += Vector2(profil[j][0], profil[j][1]).distance_to(Vector2(profil[j - 1][0], profil[j - 1][1]))
		var d0 := Vector2(profil[mini(j + 1, profil.size() - 1)][0] - profil[maxi(j - 1, 0)][0], profil[mini(j + 1, profil.size() - 1)][1] - profil[maxi(j - 1, 0)][1]).normalized()
		for i in cotes + 1:
			var a := TAU * i / cotes
			var k := 1.0 + bosse * sin(a * 3.0 + j) * cos(a * 5.0 + j * 2.0)
			var e := Vector3(cos(a), 0, sin(a))
			_add(o + e * r * k + Vector3.UP * profil[j][1], (e * d0.y - Vector3.UP * d0.x).normalized(), Vector3(-sin(a), 0, cos(a)), Vector2(a * maxf(r, .2) , -acc) / tile, layer, Color(tint.r, tint.g, tint.b, 1.0))
	for j in profil.size() - 1:
		for i in cotes:
			var a := st + j * (cotes + 1) + i
			ix.append_array([a, a + 1, a + cotes + 2, a, a + cotes + 2, a + cotes + 1])

func tri(a: Vector3, b: Vector3, d: Vector3, nn: Vector3, tan: Vector3, layer: int, tint: Color) -> void:
	var tile: float = S.TILE[layer]
	var bi := nn.cross(tan)
	var st := v.size()
	for p in [a, b, d]: _add(p, nn, tan, Vector2(p.dot(tan), -p.dot(bi)) / tile, layer, Color(tint.r, tint.g, tint.b, 1))
	ix.append_array([st, st + 2, st + 1])
	if (b - a).cross(d - a).dot(nn) < 0.0:
		ix[-1] = st + 2; ix[-2] = st + 1

func vide() -> bool: return ix.is_empty()

func maillage() -> ArrayMesh:
	if mir:
		for i in range(0, ix.size(), 3):
			var k := ix[i + 1]
			ix[i + 1] = ix[i + 2]
			ix[i + 2] = k
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TANGENT] = t
	a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func pose(parent: Node3D, dehors: bool, couche := 1, nom := "Mur") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = maillage()
	mi.material_override = matiere(dehors)
	mi.layers = couche
	parent.add_child(mi)
	return mi

static func matiere(dehors: bool) -> ShaderMaterial:
	if not _mat.has(dehors):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/mur.gdshader")
		m.set_shader_parameter("couleur", S.COULEUR)
		m.set_shader_parameter("relief", S.RELIEF)
		m.set_shader_parameter("mean", PackedVector3Array(S.MEAN))
		m.set_shader_parameter("hold", PackedFloat32Array(S.HOLD))
		m.set_shader_parameter("dehors", 1.0 if dehors else 0.0)
		_mat[dehors] = m
	return _mat[dehors]
