class_name FXPlus extends Node3D
## L'image des héros de la 3.0 : formes de leurs tirs, coups instantanés, zones, et ce qui dure (œuf, nuée, toupie, oiseau de feu).

const TIRS := {"clapet": ["scie"], "musette": ["note"], "melie": ["abeille", "ruche"], "bricole": ["rivet", "aimant"], "rocaille": ["galet"], "argus": ["ocelle"], "ignis": ["remige"]}
const LUEURS := {"scie": Color("ffd9a0", 0.5), "note": Color("ff9a6a", 0.7), "abeille": Color("ffd23c", 0.5), "ruche": Color("ffc93a", 0.6), "rivet": Color("ff8a3a", 0.75), "aimant": Color("ff5a5a", 0.5), "galet": Color("a8d07a", 0.3), "ocelle": Color("4ff0d8", 0.55), "remige": Color("ff7a1f", 0.95)}
const TAILLES := {"scie": 1.3, "note": 1.9, "galet": 1.6, "ruche": 1.6, "remige": 1.15, "abeille": 0.8}
const ZONES := ["barrage", "bal", "miel", "rivet", "aimant", "maelstrom"]
var fx: FX
var c: Combat
var _l: Array = [] ## effets brefs : {n, t, d, f}
var _etats := {} ## acteur -> {nom: noeud}
var _zones := {}
var _formes := {}
var _onde: MultiMeshInstance3D

func prepare(f: FX) -> void:
	fx = f
	c = f.c
	var g := {}
	for e: Array in c.regle.equipes:
		for x: Dictionary in e: g[x.id] = true
	for id: String in TIRS:
		if not g.has(id): continue
		for n: String in TIRS[id]:
			var m := _maille(n)
			fx._tirs[n] = fx._multi(m[0], m[1], {"abeille": 40, "remige": 40, "ocelle": 40}.get(n, 10))
	if g.has("musette"): _onde = fx._multi(_vagues(), _franc(), 16)

# ------------------------------------------------------------ matières et formes

func _additif() -> StandardMaterial3D:
	var m := fx._mat_vent()
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

## Couleur franche, qui tient sur le sable comme dans la nuit.
func _franc() -> StandardMaterial3D:
	var m := fx._mat_vent()
	m.vertex_color_is_srgb = true
	return m

func _peint(rug := 0.55, eclat := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rug
	m.metallic_specular = 0.6
	m.rim_enabled = true
	m.rim = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if eclat > 0.0:
		m.emission_enabled = true
		m.emission = Color(1, 1, 1)
		m.emission_energy_multiplier = eclat
	return m

func _vif() -> StandardMaterial3D:
	var m := fx._mat_vent()
	m.vertex_color_is_srgb = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	return m

func forme(n: String) -> Array:
	if not _formes.has(n): _formes[n] = _maille(n)
	return _formes[n]

func _maille(n: String) -> Array:
	match n:
		"scie": return [_scie(0.46), _peint(0.4)]
		"note": return [_croche(0.62), _peint(0.35, 0.12)]
		"rivet": return [_boulon(0.17, 0.62), _peint(0.3, 0.1)]
		"galet":
			var g := _peint(1.0)
			g.rim_enabled = false
			g.metallic_specular = 0.15
			return [_rocher(0.64), g]
		"ocelle": return [_plume(1.1, 0.33, [Color("0d6a50"), Color("20b088"), Color("f0c840"), Color("2a4fe0"), Color("0a1038")], 1.9), _peint(0.4, 0.15)]
		"remige": return [_plume(1.2, 0.26, [Color("ff3a08"), Color("ff7a12"), Color("ffd23c"), Color("fff6c0"), Color("ffffff")]), _vif()]
		"aimant": return [_fer(0.42), _peint(0.3)]
		"abeille", "ruche": return _du_glb(n)
	return [fx._boule(0.3), fx._mat_vif(Color.WHITE)]

## Forme et matière d'un petit modèle, sans son squelette.
func _du_glb(n: String) -> Array:
	var ch := "res://persos/%s.glb" % n
	if ResourceLoader.exists(ch):
		var s: Node3D = load(ch).instantiate()
		for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			var me := m.mesh
			var mat: Material = m.material_override if m.material_override else me.surface_get_material(0)
			s.queue_free()
			return [me, mat if mat else _peint()]
		s.queue_free()
	return [fx._boule(0.2 if n == "abeille" else 0.45), fx._mat_vif(Color("ffc93a"), 0.3)]

func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, d: Vector3, e: Vector3, ca: Color, cb: Color, n := Vector3.ZERO) -> void:
	if n == Vector3.ZERO: n = (b - a).cross(e - a).normalized() * -1.0
	for q: Array in [[a, ca], [b, ca], [d, cb], [a, ca], [d, cb], [e, cb]]:
		st.set_color(q[1])
		st.set_normal(n)
		st.add_vertex(q[0])

## Lame circulaire : dents d'acier recourbées, cœur de bois cerclé.
func _scie(r: float) -> ArrayMesh:
	var st := _st()
	var nb := 14
	for i in nb:
		var a0 := TAU * i / nb
		var a1 := TAU * (i + 1) / nb
		var am := lerpf(a0, a1, 0.12)
		var p := func(an: float, ra: float, y: float) -> Vector3: return Vector3(cos(an) * ra, y, sin(an) * ra)
		for y: float in [0.045, -0.045]:
			var n := Vector3(0, signf(y), 0)
			# dent
			for q: Array in [[p.call(a0, r * 0.74, y), "8d9aa3"], [p.call(am, r * 1.12, 0.0), "ffffff"], [p.call(a1, r * 0.74, y), "b9c4cb"]]:
				st.set_color(Color(q[1]))
				st.set_normal((n + Vector3(0, 0, 0)).normalized())
				st.add_vertex(q[0])
			_quad(st, p.call(a0, r * 0.74, y), p.call(a1, r * 0.74, y), p.call(a1, r * 0.6, y * 1.3), p.call(a0, r * 0.6, y * 1.3), Color("aab6bd"), Color("7f8c94"), n)
			_quad(st, p.call(a0, r * 0.6, y * 1.5), p.call(a1, r * 0.6, y * 1.5), p.call(a1, r * 0.2, y * 1.9), p.call(a0, r * 0.2, y * 1.9), Color("8a5a30") if i % 2 else Color("a26c3c"), Color("d49a5c"), n)
			_quad(st, p.call(a0, r * 0.2, y * 2.4), p.call(a1, r * 0.2, y * 2.4), p.call(a1, 0.0, y * 2.8), p.call(a0, 0.0, y * 2.8), Color("4a5560"), Color("e8c56a"), n)
	return st.commit()

## Croche bien ronde, tenue debout.
func _croche(t: float) -> ArrayMesh:
	var st := _st()
	for k in 2:
		var o := Vector3((k - 0.5) * t * 0.95, -t * 0.5 + k * t * 0.12, 0)
		var n := 10
		for i in 6:
			for j in n:
				var f := func(u: int, v: int) -> Vector3:
					var la := PI * u / 6.0
					var lo := TAU * v / n
					return Vector3(sin(la) * cos(lo) * 0.3, cos(la) * 0.21, sin(la) * sin(lo) * 0.2).rotated(Vector3.BACK, 0.45) * t
				var a: Vector3 = f.call(i, j)
				var b: Vector3 = f.call(i, j + 1)
				var d: Vector3 = f.call(i + 1, j + 1)
				var e: Vector3 = f.call(i + 1, j)
				for q: Vector3 in [a, b, d, a, d, e]:
					st.set_color(Color("ff8a4a").lerp(Color("ffd87a"), clampf(q.y / t * 2.0 + 0.5, 0, 1)))
					st.set_normal(q.normalized())
					st.add_vertex(q + o)
		_barreau(st, o + Vector3(t * 0.26, 0, 0), o + Vector3(t * 0.26, t * 1.15, 0), 0.05 * t, Color("ffb45a"))
	_barreau(st, Vector3(-t * 0.215, t * 0.6, 0), Vector3(t * 0.735, t * 0.76, 0), 0.105 * t, Color("ff7a3a"))
	return st.commit()

func _barreau(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color, col2 := Color(0, 0, 0, 0)) -> void:
	if col2.a == 0.0: col2 = col
	var d := (b - a).normalized()
	var u := d.cross(Vector3(0.31, 0.27, 0.9)).normalized()
	var v := d.cross(u)
	for i in 8:
		var a0 := TAU * i / 8
		var a1 := TAU * (i + 1) / 8
		var n0 := u * cos(a0) + v * sin(a0)
		var n1 := u * cos(a1) + v * sin(a1)
		for q: Array in [[a + n0 * r, n0, col], [a + n1 * r, n1, col], [b + n1 * r, n1, col2], [a + n0 * r, n0, col], [b + n1 * r, n1, col2], [b + n0 * r, n0, col2],
				[a + n1 * r, -d, col], [a + n0 * r, -d, col], [a, -d, col], [b + n0 * r, d, col2], [b + n1 * r, d, col2], [b, d, col2]]:
			st.set_color(q[2])
			st.set_normal(q[1])
			st.add_vertex(q[0])

## Boulon, tête à six pans derrière, pointe rougie devant (+Z).
func _boulon(r: float, l: float) -> ArrayMesh:
	var st := _st()
	_barreau(st, Vector3(0, 0, -l * 0.4), Vector3(0, 0, l * 0.32), r * 0.52, Color("c4ced4"), Color("ffb066"))
	for i in 5:
		var z := -l * 0.25 + i * l * 0.12
		_barreau(st, Vector3(0, 0, z), Vector3(0, 0, z + l * 0.05), r * 0.66, Color("93a0a8"), Color("dfe8ec"))
	_barreau(st, Vector3(0, 0, l * 0.32), Vector3(0, 0, l * 0.46), r * 0.36, Color("ff7a2a"), Color("fff0a0"))
	for i in 6:
		var a0 := TAU * i / 6
		var a1 := TAU * (i + 1) / 6
		var p0 := Vector3(cos(a0), sin(a0), 0) * r * 1.15
		var p1 := Vector3(cos(a1), sin(a1), 0) * r * 1.15
		var n := (p0 + p1).normalized()
		var z0 := Vector3(0, 0, -l * 0.62)
		var z1 := Vector3(0, 0, -l * 0.38)
		_quad(st, p0 + z0, p1 + z0, p1 + z1, p0 + z1, Color("e8a23a"), Color("c47a20"), n)
		for z: Vector3 in [z0, z1]:
			for q: Vector3 in [p0 + z, p1 + z, z]:
				st.set_color(Color("ffd37a"))
				st.set_normal(Vector3(0, 0, signf(z.z + l * 0.5)))
				st.add_vertex(q)
	return st.commit()

## Rocher rond, cabossé, moussu sur un côté.
func _rocher(r: float) -> ArrayMesh:
	var st := _st()
	var br := FastNoiseLite.new()
	br.seed = 5
	br.frequency = 1.1
	var n := 16
	var m := 11
	var pt := func(i: int, j: int) -> Vector3:
		var la := PI * i / m
		var lo := TAU * (j % n) / n
		var d := Vector3(sin(la) * cos(lo), cos(la), sin(la) * sin(lo))
		return d * r * (1.0 + 0.24 * br.get_noise_3dv(d * 1.3) + 0.08 * br.get_noise_3dv(d * 4.0))
	for i in m:
		for j in n:
			var a: Vector3 = pt.call(i, j)
			var b: Vector3 = pt.call(i, j + 1)
			var d: Vector3 = pt.call(i + 1, j + 1)
			var e: Vector3 = pt.call(i + 1, j)
			for q: Vector3 in [a, b, d, a, d, e]:
				var k := br.get_noise_3dv(q * 1.7 + Vector3(3, 1, 7))
				var col := Color("4f4a42").lerp(Color("8f8672"), clampf(k * 1.6 + 0.4, 0, 1))
				if q.normalized().dot(Vector3(0.5, 0.75, 0.2).normalized()) + k * 0.9 > 0.52: col = Color("3f6f22").lerp(Color("78ad38"), clampf(k + 0.5, 0, 1))
				st.set_color(col)
				st.set_normal(q.normalized().lerp((e - a).cross(b - a).normalized(), 0.0))
				st.add_vertex(q)
	return st.commit()

## Plume couchée, pointe vers +Z : bords, barbes, œil. Cinq couleurs du bord au cœur.
func _plume(l: float, large: float, co: Array, bout := 0.62) -> ArrayMesh:
	var st := _st()
	var n := 24
	var lar := func(k: float) -> float: return large * pow(sin(clampf(pow(k, bout), 0.0, 1.0) * PI), 0.7)
	for i in n:
		var k0 := float(i) / n
		var k1 := float(i + 1) / n
		for s: float in [-1.0, 1.0]:
			for q in 6:
				var e0 := q / 6.0
				var e1 := (q + 1) / 6.0
				var p := func(k: float, e: float) -> Vector3:
					var w: float = lar.call(k) * e * (1.0 + (0.1 if e > 0.9 and i % 2 else 0.0))
					return Vector3(s * w, 0.09 * large * 4.0 * (1.0 - e * e), (k - 0.5) * l - w * 0.35 * e)
				var col := func(k: float, e: float) -> Color:
					var o := Vector2((k - 0.7) * (5.2 if bout < 1.0 else 4.2), e * 1.15).length()
					if o < 0.35: return co[4]
					if o < 0.62: return co[3]
					if o < 0.9: return co[2]
					return (co[1] as Color).lerp(co[0], e)
				for v: Array in [[k0, e0], [k1, e0], [k1, e1], [k0, e0], [k1, e1], [k0, e1]]:
					st.set_color(col.call(v[0], v[1]))
					st.set_normal(Vector3(s * v[1] * 0.6, 1, 0).normalized())
					st.add_vertex(p.call(v[0], v[1]))
	_barreau(st, Vector3(0, 0.1 * large * 4.0, -l * 0.62), Vector3(0, 0.1 * large * 4.0, l * (0.4 if bout < 1.0 else 0.08)), 0.014, (co[2] as Color).lightened(0.4))
	return st.commit()

## Aimant en fer à cheval, bouts blancs.
func _fer(r: float) -> ArrayMesh:
	var st := _st()
	var l := PackedVector3Array()
	l.append(Vector3(-r, -r * 1.05, 0))
	l.append(Vector3(-r, -r * 0.55, 0))
	for i in 11:
		var a := PI - PI * i / 10.0
		l.append(Vector3(cos(a) * r, sin(a) * r, 0))
	l.append(Vector3(r, -r * 0.55, 0))
	l.append(Vector3(r, -r * 1.05, 0))
	# les pointes blanches ont leur propre bout, le corps est un seul tube
	var pt := PackedVector3Array([l[0], l[0].lerp(l[1], 0.85), l[1]])
	for i in range(2, l.size() - 1): pt.append(l[i])
	pt.append(l[-2].lerp(l[-1], 0.15))
	pt.append(l[-1])
	var gr := r * 0.36
	var an := func(i: int, k: int) -> Array:
		var d := ((pt[mini(i + 1, pt.size() - 1)] - pt[maxi(i - 1, 0)]) as Vector3).normalized()
		var u := d.cross(Vector3.BACK).normalized()
		var w := u * cos(TAU * k / 10.0) + Vector3.BACK * sin(TAU * k / 10.0)
		return [pt[i] + w * gr, w]
	for i in pt.size() - 1:
		var blanc := i == 0 or i == pt.size() - 2
		for k in 10:
			for q: Array in [an.call(i, k), an.call(i, k + 1), an.call(i + 1, k + 1), an.call(i, k), an.call(i + 1, k + 1), an.call(i + 1, k)]:
				st.set_color(Color("f7f4ea") if blanc else Color("d81f2e").lerp(Color("ff5a4a"), clampf((q[1] as Vector3).z * 0.5 + 0.5, 0, 1)))
				st.set_normal(q[1])
				st.add_vertex(q[0])
	for i: int in [0, pt.size() - 1]:
		for k in 10:
			for q: Vector3 in [an.call(i, k)[0], an.call(i, k + 1)[0], pt[i]]:
				st.set_color(Color("d6dce0"))
				st.set_normal(Vector3.DOWN)
				st.add_vertex(q)
	return st.commit()

## Trois rides de son, la plus grande devant.
func _vagues() -> ArrayMesh:
	var st := _st()
	for e in 3:
		var ra := 1.0 - e * 0.24
		var n := 16
		for i in n:
			var f := func(k: float) -> Vector3: return Vector3(sin(lerpf(-0.95, 0.95, k)) * ra, 0, cos(lerpf(-0.95, 0.95, k)) * ra - 0.55)
			var k0 := float(i) / n
			var k1 := float(i + 1) / n
			for h in 2:
				var y0 := -0.32 + h * 0.32
				var al := func(k: float, y: float) -> Color: return Color(Color("ff8a3a").lerp(Color("ff3f7a"), e / 2.0), sin(k * PI) * (1.0 - absf(y) / 0.33) * (0.85 - 0.2 * e))
				for v: Array in [[k0, y0], [k1, y0], [k1, y0 + 0.32], [k0, y0], [k1, y0 + 0.32], [k0, y0 + 0.32]]:
					st.set_color(al.call(v[0], v[1]))
					st.set_normal(Vector3.UP)
					st.add_vertex((f.call(v[0]) as Vector3) + Vector3(0, v[1], 0))
	return st.commit()

func _pose_forme(n: String, p: Node3D, t := 1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = forme(n)[0]
	m.material_override = forme(n)[1]
	m.scale = Vector3.ONE * t
	p.add_child(m)
	return m

# ------------------------------------------------------------ tirs en vol

func base(t: Combat.Tir, b: Basis) -> Basis:
	match t.genre:
		"scie": return Basis(Vector3.UP, -fx.temps * 26.0 + t.tour) * Basis(Vector3.RIGHT, 0.12)
		"note": return Basis(Vector3.UP, 0.35 * sin(fx.temps * 9.0 + t.tour)).scaled(Vector3.ONE * (0.75 + t.r * 0.55))
		"abeille": return b * Basis(Vector3.BACK, 0.3 * sin(fx.temps * 22.0 + t.tour))
		"rivet": return b * Basis(Vector3.BACK, fx.temps * 18.0)
		"galet": return b * Basis(Vector3.RIGHT, (t.portee - t.reste) * 1.7)
		"ocelle", "remige": return b * Basis(Vector3.BACK, 0.5 * sin(fx.temps * 11.0 + t.tour))
		"ruche", "aimant": return b * Basis(Vector3.RIGHT, t.age * 9.0)
	return b

func suite_tirs() -> void:
	if _onde == null: return
	var i := 0
	for t in c.tirs:
		if t.genre != "note" or i >= 16: continue
		var b := Basis.looking_at(Vector3(-t.dir.x, 0, -t.dir.y)).scaled(Vector3.ONE * (0.7 + t.r) * (1.0 + 0.08 * sin(fx.temps * 24.0)))
		_onde.multimesh.set_instance_transform(i, Transform3D(b, Vector3(t.pos.x, 0.75, t.pos.y)))
		_onde.multimesh.set_instance_color(i, Color(1, 1, 1, minf(1.0, t.reste * 0.5)))
		i += 1
	_onde.multimesh.visible_instance_count = i

func impact(t: Combat.Tir, p: Vector3, r: Vector3) -> void:
	match t.genre:
		"scie": fx._particules("bois", p, Color("e8c48a"), r, 1.0)
		"note": fx._particules("etincelle", p, Color("ffb27a"), r, 1.1)
		"abeille": fx._particules("bouffee", p, Color("ffe08a"), r, 0.45)
		"rivet": fx._particules("etincelle", p, Color("ffc27a"), r, 0.9)
		"galet": fx._particules("terre", p, Color("9a927e"), r, 1.3)
		"ocelle": fx._particules("etincelle", p, Color("7affe6"), r, 1.0)
		"remige": fx._particules("etincelle", p, Color("ffb03a"), r, 1.3)

# ------------------------------------------------------------ coups brefs

func _bref(n: Node3D, d: float, f: Callable, retard := 0.0) -> void:
	if n.get_parent() == null: add_child(n)
	n.visible = retard <= 0.0
	_l.append({"n": n, "t": -retard, "d": d, "f": f})
	f.call(n, 0.0)

func _maillage(m: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func _teinte(n: MeshInstance3D, col: Color) -> void: (n.material_override as StandardMaterial3D).albedo_color = col

## Trait effilé entre deux points, tourné vers la caméra : cœur blanc, bord coloré.
func lame(a: Vector3, b: Vector3, w: float, col: Color, d: float, retard := 0.0, plein := false) -> void:
	var st := _st()
	var dir := b - a
	if dir.length() < 0.05: return
	var s := dir.normalized().cross((fx.cam.global_position - (a + b) / 2).normalized()).normalized()
	var n := 12
	# de travers : bord fondu, couleur pleine, cœur blanc
	var co := [[-1.0, Color(col, 0.0)], [-0.62, Color(col, 0.85)], [-0.3, Color(col.lightened(0.45), 1.0)], [-0.16, Color(1, 1, 1, 1)], [0.16, Color(1, 1, 1, 1)], [0.3, Color(col.lightened(0.45), 1.0)], [0.62, Color(col, 0.85)], [1.0, Color(col, 0.0)]]
	for i in n:
		var k0 := float(i) / n
		var k1 := float(i + 1) / n
		var g := func(k: float) -> float: return w * (pow(sin(clampf(k * 0.94 + 0.03, 0, 1) * PI), 0.6) if not plein else minf(1.0, sqrt(minf(k, (1.0 - k) * 4.0) * 5.0) + 0.12)) * 0.65
		var p0 := dir * (k0 - 0.5)
		var p1 := dir * (k1 - 0.5)
		var w0: float = g.call(k0)
		var w1: float = g.call(k1)
		for e in co.size() - 1:
			var u: float = co[e][0]
			var v: float = co[e + 1][0]
			for q: Array in [[p0 + s * w0 * u, e], [p0 + s * w0 * v, e + 1], [p1 + s * w1 * v, e + 1], [p0 + s * w0 * u, e], [p1 + s * w1 * v, e + 1], [p1 + s * w1 * u, e]]:
				st.set_color(co[q[1]][1])
				st.add_vertex(q[0])
	var m := _maillage(st.commit(), _franc())
	m.position = (a + b) / 2
	_bref(m, d, func(x: MeshInstance3D, k: float): _teinte(x, Color(1, 1, 1, 1.0 - k * k)), retard)

func _balafre(a: Acteur, dir: Vector2, r: float, ouv: float, h: float, large: float, col: Color, penche: float, d := 0.22, retard := 0.0) -> void:
	for e in 2:
		var m := _maillage(fx._arc(r * (1.0 - 0.1 * e), large * (1.0 - 0.6 * e), ouv), _franc())
		m.position = a.p3(h)
		m.basis = Basis(Vector3.UP, atan2(dir.x, dir.y)) * Basis(Vector3.BACK, penche)
		var co := col if e == 0 else Color.WHITE
		var b := m.basis
		_bref(m, d, func(x: MeshInstance3D, k: float):
			_teinte(x, Color(co, (1.0 - k * k) * (0.95 if e == 0 else 0.8)))
			x.basis = b * Basis(Vector3.UP, 0.35 * (k - 0.5) * signf(penche + 0.001)) * Basis().scaled(Vector3.ONE * (0.82 + 0.22 * sqrt(k))), retard)

func ruade(a: Acteur, dir: Vector2, portee: float) -> void:
	_balafre(a, dir, portee * 0.8, 1.5, 0.75, 0.5, Color("ff9a2a"), 0.12)
	fx._particules("bouffee", a.p3(0.2) - Vector3(dir.x, 0, dir.y) * 0.5, Color("fff0d8"), Vector3(-dir.x, 0.5, -dir.y), 0.8)

func notes(p: Vector3, dir: Vector2) -> void:
	fx._particules("etincelle", p + Vector3(dir.x, 0, dir.y) * 0.6, Color("ffc08a"), Vector3(dir.x, 0.6, dir.y), 0.8)

func cri(a: Acteur, dir: Vector2, portee: float, ouv: float) -> void:
	for i in 4:
		var m := _maillage(fx._arc(1.0, 0.2, ouv * 2.0), _franc())
		m.rotation.y = atan2(dir.x, dir.y)
		var o := a.p3(1.0)
		_bref(m, 0.34, func(x: MeshInstance3D, k: float):
			x.position = o
			x.scale = Vector3(1, 1.6, 1) * lerpf(0.7, portee, k)
			_teinte(x, Color(Color("a63cf0").lerp(Color("ff3f86"), k), 1.0 - k * k)), i * 0.055)

func langue(a: Acteur, dir: Vector2, l: float, pris: bool) -> void:
	var st := _st()
	_barreau(st, Vector3.ZERO, Vector3(0, 0, 1.0), 0.1, Color("d8406a"), Color("ff7a9a"))
	var m := _maillage(st.commit(), _peint(0.18))
	var bt := _maillage(fx._boule(0.21), fx._mat_vif(Color("ff6a92"), 0.35))
	m.add_child(bt)
	var o: Vector3 = a.corps.bouche() if a.corps is Corps else a.p3(0.9)
	var f := a.p3(0.8) + Vector3(dir.x, 0, dir.y) * l
	var v := f - o
	m.position = o
	m.look_at_from_position(o, o - v)
	_bref(m, 0.3, func(x: MeshInstance3D, k: float):
		var e := sin(minf(1.0, k * 1.25) * PI) if k < 0.4 else pow(1.0 - (k - 0.4) / 0.6, 1.6)
		var long := maxf(0.02, v.length() * minf(1.0, e))
		x.scale = Vector3(1, 1, long)
		bt.scale = Vector3(1, 1, 1.0 / long)
		bt.position.z = 1.0)
	if pris: fx._particules("eau", f, Color("ffb3c8"), -Vector3(dir.x, -0.6, dir.y), 0.6)

func iai(a: Acteur, dir: Vector2, l: float) -> void:
	var u := Vector3(dir.x, 0, dir.y)
	lame(a.p3(0.85) + u * 0.5, a.p3(0.7) + u * l, 0.62, Color("e8302a"), 0.26, 0.0, true)
	lame(a.p3(0.95) + u * 0.3, a.p3(0.85) + u * (l + 0.25), 0.2, Color("ffd9a0"), 0.34, 0.02, true)
	_balafre(a, dir, 1.7, 1.5, 0.8, 0.22, Color("e8302a"), 0.35, 0.18)

func pointe(b: Acteur) -> void:
	fx._particules("eclair", b.p3(0.9), Color("fff0c0"), Vector3.UP, 1.5)
	fx._particules("etincelle", b.p3(0.9), Color("ff6a5a"), Vector3.UP, 1.4)

func croc(a: Acteur, dir: Vector2, portee: float, ouv: float, k: int) -> void:
	var col := Color("ff2a4a") if a.plus.has("lune") else Color("6a4aff")
	for i in 3: _balafre(a, dir, portee * (0.68 + 0.16 * i), ouv * 1.9, 0.6 + 0.2 * i, 0.26, col, 0.5 if k == 0 else -0.5, 0.2, 0.015 * i)

func faux(a: Acteur, dir: Vector2, portee: float) -> void:
	var col := Color("ff3a5a") if a.plus.has("lune") else Color("7ad8ff")
	_balafre(a, dir, portee, 2.9, 0.8, 1.15, col, 0.1, 0.34)
	_balafre(a, dir, portee * 0.8, 2.6, 0.95, 0.5, Color("dff6ff"), 0.18, 0.3, 0.03)
	for i in 5:
		var u := dir.rotated((i - 2) * 0.5)
		fx._particules("etincelle", a.p3(0.6) + Vector3(u.x, 0, u.y) * portee * 0.85, col.lightened(0.4), Vector3(u.x, 0.8, u.y), 0.9)
	fx.secoue(0.16)

var _tentacules: Array = []
func tentacule(p: Vector2, angle: float) -> void:
	var ch := "res://persos/tentacule.glb"
	fx._particules("eau", Vector3(p.x, 0.1, p.y), Color("6fd0ff"), Vector3.UP, 1.1)
	fx.anneau(Vector3(p.x, 0.1, p.y), 1.2, Color("5fd0ff"), 0.35)
	if not ResourceLoader.exists(ch):
		fx.racine(p, 0.95)
		return
	var n: Node3D
	for x: Node3D in _tentacules:
		if not x.visible and not x.has_meta("pris"): n = x; break
	if n == null:
		if _tentacules.size() >= 24: return
		n = load(ch).instantiate()
		add_child(n)
		_habille_tentacule(n)
		_tentacules.append(n)
	n.position = Vector3(p.x, 0, p.y)
	n.rotation.y = angle
	n.scale = Vector3.ONE * randf_range(0.8, 1.0)
	n.visible = true
	var l: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	l.stop()
	l.play(l.get_animation_list()[0] if not l.has_animation("jaillit") else &"jaillit")
	var tw := n.create_tween()
	tw.tween_interval(l.current_animation_length)
	tw.tween_callback(n.hide)

func _habille_tentacule(_n: Node3D) -> void: pass

func eclats(p: Vector3) -> void:
	fx._particules("terre", p, Color("a39a86"), Vector3.UP, 1.7)
	fx._particules("bouffee", p, Color("d8d0bc"), Vector3.UP, 1.0)

func boum(p: Vector2, r: float, col: Color) -> void:
	var q := Vector3(p.x, 0.1, p.y)
	fx.anneau(q, r, col, 0.35)
	fx._particules("etincelle", q + Vector3(0, 0.5, 0), col.lightened(0.3), Vector3.UP, 1.7)
	fx._particules("bouffee", q + Vector3(0, 0.4, 0), col.lerp(Color("fff3dc"), 0.55), Vector3.UP, 1.3)
	_eclat(q + Vector3(0, 0.6, 0), r * 0.9, col, 0.16)

func _eclat(p: Vector3, r: float, col: Color, d: float) -> void:
	for q in 2: # une lueur de couleur, et son cœur clair par-dessus
		var t := _halo()
		t.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		t.render_priority = q
		var m := _maillage(fx._quad(1.0), t)
		m.position = p
		var co := col.lightened(0.08) if q == 0 else col.lightened(0.72)
		var ta := r * (2.6 if q == 0 else 1.35)
		_bref(m, d, func(x: MeshInstance3D, k: float):
			x.scale = Vector3.ONE * ta * (0.5 + 0.5 * sqrt(k))
			_teinte(x, Color(co, (1.0 - k) * (0.95 if q == 0 else 1.0 - k))))

func _halo() -> StandardMaterial3D:
	var t := _additif()
	t.albedo_texture = FX.tex("doux")
	t.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	t.billboard_keep_scale = true
	return t

func recrache(p: Vector2) -> void:
	var q := Vector3(p.x, 0.1, p.y)
	fx.anneau(q, 4.2, Color("8fe6ff"), 0.5)
	fx.plouf(q)
	fx._particules("eau", q + Vector3(0, 0.5, 0), Color("c4f4ff"), Vector3.UP, 2.6)
	_eclat(q + Vector3(0, 0.8, 0), 3.0, Color("4fb0ff"), 0.22)
	fx.secoue(0.5)

func choc(b: Acteur) -> void:
	fx._particules("eclair", b.p3(0.8), Color("ffe0a0"), Vector3.UP, 1.4)
	fx._particules("bouffee", b.p3(0.5), Color("fff0d8"), Vector3.UP, 0.8)

func eblouit(a: Acteur) -> void:
	_eclat(a.p3(1.2), 3.6, Color("7affe0"), 0.4)
	fx.anneau(a.p3(0.1), 7.5, Color("7affe0"), 0.5)

func rayon(o: Vector2, u: Vector2, l: float, k: float) -> void:
	var col := Color("3fe8d0").lerp(Color("5a7aff"), absf(k))
	var a := Vector3(o.x, 1.5 - 0.35 * absf(k), o.y)
	lame(a, Vector3(o.x + u.x * l, 0.6, o.y + u.y * l), 0.62, col, 0.42, 0.0, true)
	fx._particules("etincelle", Vector3(o.x + u.x * l, 0.6, o.y + u.y * l), col.lightened(0.4), Vector3.UP, 1.0)

func traversee(de: Vector2, a: Vector2) -> void:
	lame(Vector3(de.x, 0.9, de.y), Vector3(a.x, 0.9, a.y), 0.7, Color("ff4a3a"), 0.45)
	lame(Vector3(de.x, 0.5, de.y), Vector3(a.x, 0.5, a.y), 0.25, Color("ffd9a0"), 0.6)

func coupes(b: Acteur) -> void:
	for i in 5:
		var u := Vector3(cos(i * 1.3 + 0.4), sin(i * 1.3 + 0.4) * 0.8, 0.3 * sin(i * 2.0)).normalized() * 1.35
		lame(b.p3(0.9) - u, b.p3(0.9) + u, 0.34, Color("ff4a3a"), 0.2, i * 0.028)
	fx._particules("etincelle", b.p3(0.9), Color("ff8a7a"), Vector3.UP, 1.6)

func renait(a: Acteur) -> void:
	boum(a.pos, 2.7, Color("ff8a2a"))
	_eclat(a.p3(1.2), 3.4, Color("ffc24a"), 0.4)
	fx._particules("flamme", a.p3(0.9), Color.WHITE, Vector3.UP, 1.25)
	fx.secoue(0.35)

## Le portrait de celui qu'elle imite passe au-dessus de sa tête.
func copie(a: Acteur, m: String) -> void:
	fx._particules("bulle", a.p3(1.2), Donnees.couleur(m), Vector3.UP, 1.6)
	fx._particules("petale", a.p3(1.2), Donnees.couleur(m).lightened(0.2), Vector3.UP, 1.2)
	var s := Sprite3D.new()
	s.texture = Menus.portrait(m, 0)
	if s.texture == null: return
	s.pixel_size = 1.3 / s.texture.get_width()
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.position = a.p3(2.5)
	_bref(s, 1.1, func(x: Sprite3D, k: float):
		x.position = a.p3(2.4 + 0.5 * k)
		x.scale = Vector3.ONE * (minf(1.0, k * 8.0) * (1.0 + 0.4 * exp(-9.0 * k) * cos(26.0 * k)))
		x.modulate = Color(1, 1, 1, clampf((1.0 - k) * 4.0, 0, 1)))

func pose(t: Combat.Tir) -> void:
	var p := Vector3(t.but.x, 0.2, t.but.y)
	if t.genre == "ruche":
		fx.anneau(p, t.r, Color("ffc93a"), 0.4)
		fx._particules("eau", p, Color("ffb52a"), Vector3.UP, 1.6)
	else:
		fx.terre(p)
		fx.anneau(p, 4.3, Color("8fd0ff"), 0.5)

# ------------------------------------------------------------ ce qui dure

const PLANQUES := ["oeuf", "nuee"] ## le corps ne se montre pas

func montre(a: Acteur, dt: float) -> void:
	var n: String = a.actes.get("n", "") if a.vivant else ""
	if n == "" and a.plus.is_empty() and not _etats.has(a): return
	var e: Dictionary = _etats.get_or_add(a, {})
	for k: String in ["oeuf", "nuee", "toupie", "renaissance"]:
		if (n == k) != e.has(k):
			if n == k: e[k] = call("_fait_" + k, a)
			else:
				if is_instance_valid(e[k]): e[k].queue_free()
				e.erase(k)
				if k == "renaissance" and a.corps is Corps: a.corps.colossal(1.35 if a.plus.has("lune") else 1.0, 0.3)
	var lune: bool = a.vivant and a.plus.has("lune")
	if lune != e.has("lune"):
		if a.corps is Corps: a.corps.colossal(1.35 if lune else 1.0)
		if lune: e["lune"] = _fait_lune(a)
		else:
			e.lune.queue_free()
			e.erase("lune")
	if e.has("oeuf"): e.oeuf.rotation.z = 0.09 * sin(fx.temps * lerpf(9.0, 30.0, clampf(float(a.actes.t) / 2.5, 0, 1))) * clampf(float(a.actes.t), 0.2, 1.4)
	if e.has("nuee"):
		for i in e.nuee.get_child_count():
			var s: Node3D = e.nuee.get_child(i)
			if not s.has_meta("aile"): continue
			var u: float = fx.temps * (4.0 + 0.23 * i) + i * 2.4
			s.position = Vector3(cos(u) * (0.7 + 0.35 * sin(u * 0.7 + i)), 0.9 + 0.55 * sin(u * 1.3 + i * 1.7), sin(u) * (0.7 + 0.3 * cos(i * 3.1)))
			s.rotation.y = -u
			var b := 0.75 * sin(fx.temps * 26.0 + i * 1.9)
			s.get_child(0).rotation.z = b
			s.get_child(1).rotation.z = -b
	if n == "express" and a.vit.length() > 5.0:
		var p := a.p3(0.8)
		if e.has("av") and (e.av as Vector3).distance_to(p) > 0.05: lame(e.av - (p - e.av).normalized() * 1.2, p, 0.8, Color("ff9a2a"), 0.2)
		e["av"] = p
	else: e.erase("av")
	if e.has("toupie"): e.toupie.rotation.y -= dt * 19.0
	if e.has("lune"): (e.lune as Node3D).position.y = 1.2 + 0.1 * sin(fx.temps * 3.0)
	if e.is_empty(): _etats.erase(a)

func _fait_oeuf(a: Acteur) -> Node3D:
	var n := Node3D.new()
	a.add_child(n)
	var ch := "res://persos/oeuf_ignis.glb"
	if ResourceLoader.exists(ch):
		var o: Node3D = load(ch).instantiate()
		n.add_child(o)
		var l := o.find_children("*", "AnimationPlayer", true, false)
		if l.size() and (l[0] as AnimationPlayer).has_animation("attente"):
			l[0].get_animation("attente").loop_mode = Animation.LOOP_LINEAR
			l[0].play("attente")
	else:
		var m := _maillage(fx._boule(0.45), fx._mat_vif(Color("ff7a2a"), 1.2))
		m.scale = Vector3(1, 1.3, 1)
		m.position.y = 0.55
		n.add_child(m)
	n.add_child(_feu(0.42, 16))
	var h := _maillage(fx._quad(3.0), _halo())
	_teinte(h, Color("ff7a1f", 0.65))
	h.position.y = 0.6
	n.add_child(h)
	return n

## Panache de flammes qui reste derrière celui qui bouge.
func _feu(r: float, n: int) -> CPUParticles3D:
	var q := CPUParticles3D.new()
	q.amount = n
	q.lifetime = 0.6
	q.local_coords = false
	q.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	q.emission_sphere_radius = r
	q.direction = Vector3.UP
	q.spread = 25.0
	q.gravity = Vector3(0, 2.5, 0)
	q.initial_velocity_min = 0.3
	q.initial_velocity_max = 1.2
	q.scale_amount_min = 0.6
	q.scale_amount_max = 1.3
	var cu := Curve.new()
	cu.add_point(Vector2(0, 0.35)); cu.add_point(Vector2(0.25, 1.0)); cu.add_point(Vector2(1, 0.0))
	q.scale_amount_curve = cu
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1), Color(1, 0.95, 0.9), Color(1, 0.72, 0.6, 0.9), Color(0.9, 0.4, 0.3, 0.0)])
	q.color_ramp = g
	var m := fx._mat_vent()
	m.albedo_texture = FX.tex("flamme")
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_is_srgb = true
	q.angle_min = -14.0
	q.angle_max = 14.0
	q.mesh = fx._quad(0.5 + r * 0.24)
	q.mesh.surface_set_material(0, m)
	q.position.y = 0.6
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return q

func _aile(sens: float) -> ArrayMesh:
	var st := _st()
	var l := [Vector2(0, 0.06), Vector2(0.17, 0.13), Vector2(0.4, 0.1), Vector2(0.34, -0.02), Vector2(0.24, -0.05), Vector2(0.17, -0.12), Vector2(0.08, -0.07), Vector2(0, -0.1)]
	for i in range(1, l.size() - 1):
		for q: Vector2 in [l[0], l[i], l[i + 1]]:
			st.set_color(Color("5a2a78").lerp(Color("b05ae0"), q.x * 2.2))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(q.x * sens, 0, -q.y))
	return st.commit()

func _fait_nuee(a: Acteur) -> Node3D:
	var n := Node3D.new()
	a.add_child(n)
	fx.fumee(a.p3(0.7), Color("5a3a6a"))
	var ag := _aile(1.0)
	var ad := _aile(-1.0)
	var mat := _vif()
	var cm := fx._fuseau(0.075, 0.26)
	var cmat := fx._mat_vif(Color("3a1a4a"), 0.25)
	for i in 14:
		var s := Node3D.new()
		s.set_meta("aile", true)
		s.scale = Vector3.ONE * (1.15 + 0.35 * sin(i * 2.3))
		n.add_child(s)
		s.add_child(_maillage(ag, mat))
		s.add_child(_maillage(ad, mat))
		s.add_child(_maillage(cm, cmat))
	var h := _maillage(fx._quad(3.4), _halo())
	_teinte(h, Color("9a4ad0", 0.4))
	h.position.y = 0.9
	n.add_child(h)
	return n

func _fait_toupie(a: Acteur) -> Node3D:
	var n := Node3D.new()
	a.add_child(n)
	for i in 3:
		for h in 2:
			var m := _maillage(fx._arc(1.72 - h * 0.28, 0.4 - 0.16 * h, 1.75), _franc())
			m.rotation.y = i * TAU / 3 + h * 0.6
			m.position.y = 0.45 + h * 0.55
			_teinte(m, Color("7cc83a", 0.72) if h == 0 else Color("fffbe0", 0.9))
			n.add_child(m)
	return n

func _fait_renaissance(a: Acteur) -> Node3D:
	var n := Node3D.new()
	a.add_child(n)
	if a.corps is Corps: a.corps.colossal(1.3, 0.2)
	var f := _feu(1.0, 46)
	f.position.y = 1.1
	n.add_child(f)
	var h := _maillage(fx._quad(6.0), _halo())
	_teinte(h, Color("ff8a2a", 0.75))
	h.position.y = 1.2
	n.add_child(h)
	return n

func _fait_lune(a: Acteur) -> Node3D:
	var n := Node3D.new()
	a.add_child(n)
	var h := _maillage(fx._quad(4.4), _halo())
	_teinte(h, Color("ff2a4a", 0.5))
	n.add_child(h)
	# elle le suit, basse et rouge
	var lu := ShaderMaterial.new()
	lu.shader = load("res://scripts/lune.gdshader")
	var bo := fx._boule(0.42)
	bo.radial_segments = 32
	bo.rings = 16
	var l := _maillage(bo, lu)
	l.name = "astre"
	l.position = Vector3(-0.9, 1.35, -0.9)
	n.add_child(l)
	var hl := _maillage(fx._quad(2.2), _halo())
	_teinte(hl, Color("ff4a3a", 0.8))
	l.add_child(hl)
	var so := _sol(n, 2, Color("ff2a44"), 1.7)
	so.position.y = -1.12
	fx.fumee(a.p3(0.8), Color("8a2a4a"))
	return n

# ------------------------------------------------------------ zones

func zone(z: Combat.Zone) -> void:
	if z.genre == "barrage" and not z.plus.has("dir"): return
	var n := Node3D.new()
	add_child(n)
	n.position = Vector3(z.pos.x, 0, z.pos.y)
	var x := {"n": n, "l": []}
	var eq := c.teinte(z.equipe)
	match z.genre:
		"barrage":
			var u: Vector2 = z.plus.dir
			n.rotation.y = atan2(u.x, u.y)
			var g := RandomNumberGenerator.new()
			g.seed = z.num
			var nb := 9
			for i in nb:
				var h := g.randf_range(1.35, 1.95)
				var r := g.randf_range(0.27, 0.33)
				var m := _maillage(_rondin(r, h), forme("rivet")[1] if false else _mat_bois())
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				m.position = Vector3((float(i) / (nb - 1) - 0.5) * 2.0 * (float(z.plus.l) + 0.1), 0, g.randf_range(-0.1, 0.1))
				m.rotation = Vector3(g.randf_range(-0.07, 0.07), g.randf() * TAU, g.randf_range(-0.06, 0.06))
				n.add_child(m)
				x.l.append(m)
				fx._particules("terre", n.to_global(m.position), Color("8a6244"), Vector3.UP, 0.9)
			# la corde dit de quel camp il est
			var troncs: Array = x.l.duplicate()
			for y: float in [0.42, 0.98]:
				var st := _st()
				var lo: Array = []
				for s: float in [-1.0, 1.0]:
					for i in nb: # la corde passe d'un rondin à l'autre et pend un peu entre deux
						var q: Vector3 = troncs[i].position
						lo.append(Vector3(q.x, y + 0.03 * sin(i * 2.1 + s), q.z + s * 0.34))
						if i < nb - 1: lo.append(Vector3(lerpf(q.x, troncs[i + 1].position.x, 0.5), y - 0.07, lerpf(q.z, troncs[i + 1].position.z, 0.5) + s * 0.24))
				for i in lo.size() - 1:
					if (lo[i] as Vector3).distance_to(lo[i + 1]) < 1.2: _barreau(st, lo[i], lo[i + 1], 0.045, eq.darkened(0.12) if i % 2 else eq.lightened(0.15))
				var co := _maillage(st.commit(), _peint(0.7))
				n.add_child(co)
				x.l.append(co)
			fx.secoue(0.2)
		"rivet":
			var m := _pose_forme("rivet", n, 0.95)
			m.position.y = 0.75
			m.rotation = Vector3(-0.6, z.num * 2.0, 0)
			var h := _maillage(fx._quad(1.5), _halo())
			h.position.y = 0.85
			n.add_child(h)
			x["h"] = h
			x["s"] = _sol(n, 6, eq if c.ami(z.equipe) else Color("ff5a3a"), z.r)
		"miel":
			x["s"] = _sol(n, 2, Color("ffb52a") if c.ami(z.equipe) else Donnees.ADVERSE, z.r)
			var m := _maillage(_flaque(z.r * 0.93, z.num), _mat_miel())
			m.position.y = 0.05
			n.add_child(m)
			x["f"] = m
			var ru := _pose_forme("ruche", n, 1.0)
			x["r"] = ru
			for i in 5:
				var a := _pose_forme("abeille", n, 0.9)
				a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				x.l.append(a)
		"aimant":
			x["s"] = _sol(n, 2, Color("8fc8ff") if c.ami(z.equipe) else Donnees.ADVERSE, z.r)
			var m := _pose_forme("aimant", n, 2.1)
			m.position.y = 1.3
			x["r"] = m
			for i in 3: x.l.append(_sol(n, 4, Color("cfe8ff"), z.r))
		"bal":
			x["s"] = _sol(n, 2, Color("ffb06a") if c.ami(z.equipe) else Donnees.ADVERSE, z.r)
			var pi := MeshInstance3D.new()
			pi.mesh = fx.plan
			var sh := ShaderMaterial.new()
			sh.shader = load("res://scripts/piste.gdshader")
			pi.material_override = sh
			pi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pi.position.y = 0.07
			n.add_child(pi)
			x["t"] = pi
			for i in 6: x.l.append(_pose_forme("note", n, 0.95))
			for i in 2: x.l.append(_sol(n, 4, Color("ffd27a"), z.r))
			var q := _confettis(z.r)
			n.add_child(q)
			x["q"] = q
		"maelstrom":
			var m := MeshInstance3D.new()
			m.mesh = fx.plan
			var s := ShaderMaterial.new()
			s.shader = load("res://scripts/tourbillon.gdshader")
			s.render_priority = 1
			m.material_override = s
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.position.y = 0.1
			n.add_child(m)
			x["t"] = m
			x["s"] = _sol(n, 6, eq if c.ami(z.equipe) else Color("ff5a3a"), z.r)
			for i in 5: tentacule(z.pos + Vector2.from_angle(i * TAU / 5) * z.r * 0.92, -i * TAU / 5)
	_zones[z] = x
	_anime_zone(z, x)

func _sol(n: Node3D, f: int, col: Color, r: float) -> MeshInstance3D:
	var m := fx._forme(f, col)
	fx.remove_child(m)
	n.add_child(m)
	m.position.y = 0.08
	fx._taille(m, Vector2(r, r))
	fx._par(m, "a", 0.0)
	return m

func _confettis(r: float) -> CPUParticles3D:
	var q := CPUParticles3D.new()
	q.amount = 26
	q.lifetime = 1.5
	q.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	q.emission_sphere_radius = r * 0.75
	q.direction = Vector3.UP
	q.spread = 60.0
	q.gravity = Vector3(0, -2.2, 0)
	q.initial_velocity_min = 1.0
	q.initial_velocity_max = 2.6
	q.angle_min = -180.0
	q.angle_max = 180.0
	q.angular_velocity_min = -300.0
	q.angular_velocity_max = 300.0
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75])
	g.colors = PackedColorArray([Color("ff6a5a"), Color("ffd23c"), Color("6fd0ff"), Color("ff9ac8")])
	q.color_initial_ramp = g
	var m := fx._mat_vent()
	m.albedo_texture = FX.tex("petale")
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	q.mesh = fx._quad(0.24)
	q.mesh.surface_set_material(0, m)
	q.position.y = 0.6
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return q

var _bois: StandardMaterial3D
func _mat_bois() -> StandardMaterial3D:
	if _bois == null: _bois = _peint(0.85)
	return _bois

## Rondin écorcé en haut, taillé en pointe.
func _rondin(r: float, h: float) -> ArrayMesh:
	var st := _st()
	var pr := [[r * 1.08, -0.2, "4f3420"], [r * 1.04, h * 0.3, "6e4a2c"], [r, h * 0.68, "7f5834"], [r * 0.97, h * 0.72, "c99a62"], [r * 0.5, h * 0.92, "e8c28a"], [0.0, h, "f6dcae"]]
	var n := 10
	for i in pr.size() - 1:
		for j in n:
			var q := func(k: int, l: int) -> Vector3:
				var a := TAU * l / n
				var b: float = pr[k][0] * (1.0 + (0.07 * sin(l * 2.6 + k) if k < 3 else 0.0))
				return Vector3(cos(a) * b, pr[k][1], sin(a) * b)
			for v: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i + 1, j]]:
				var p: Vector3 = q.call(v[0], v[1])
				st.set_color(Color(pr[v[0]][2]).darkened(0.16 * float(int(v[1]) % 2) if v[0] < 3 else 0.0))
				st.set_normal((Vector3(p.x, 0, p.z).normalized() + Vector3(0, 0.55 if v[0] > 3 else 0.0, 0)).normalized())
				st.add_vertex(p)
	return st.commit()

func _flaque(r: float, g: int) -> ArrayMesh:
	var st := _st()
	var n := 72
	var ra := func(j: int) -> float:
		var a := TAU * (j % n) / n
		return r * (0.88 + 0.045 * sin(a * 3.0 + g) + 0.04 * sin(a * 7.0 + g * 2.0) + 0.05 * sin(a * 11.0 + g * 1.3) * (0.6 + 0.4 * sin(a * 2.0 + g)))
	for j in n:
		for k in 3:
			var ks := [0.0, 0.6, 0.93, 1.0]
			var hs := [0.1, 0.09, 0.06, 0.0]
			for v: Array in [[k, j], [k + 1, j], [k + 1, j + 1], [k, j], [k + 1, j + 1], [k, j + 1]]:
				var a: float = TAU * v[1] / n
				var d: float = float(ra.call(v[1])) * float(ks[v[0]])
				st.set_normal(Vector3(cos(a) * [0.0, 0.05, 0.5, 1.0][v[0]], 1, sin(a) * [0.0, 0.05, 0.5, 1.0][v[0]]).normalized())
				st.add_vertex(Vector3(cos(a) * d, hs[v[0]], sin(a) * d))
	return st.commit()

func _mat_miel() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.62, 0.08, 0.86)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	m.metallic_specular = 0.9
	m.emission_enabled = true
	m.emission = Color("ff9a10")
	m.emission_energy_multiplier = 0.28
	m.rim_enabled = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func zone_fin(z: Combat.Zone) -> bool:
	if not _zones.has(z): return z.genre in ZONES
	var x: Dictionary = _zones[z]
	_zones.erase(z)
	if x.has("q"): x.q.emitting = false
	if z.genre == "barrage":
		for m: Node3D in x.l: fx._particules("bois", m.global_position + Vector3(0, 0.6, 0), Color("b98a5a"), Vector3.UP, 0.8)
		if z.plus.pv <= 0.0: c.son("cosse_casse", Vector3(z.pos.x, 0, z.pos.y), -3.0)
	if z.genre == "rivet":
		x.n.queue_free()
		return true
	_bref(x.n, 0.3, func(n: Node3D, k: float): n.scale = Vector3(1.0 - k * k * 0.9, maxf(0.02, 1.0 - k), 1.0 - k * k * 0.9) if z.genre != "barrage" else Vector3(1, maxf(0.02, 1.0 - k), 1))
	return true

func _anime_zone(z: Combat.Zone, x: Dictionary) -> void:
	var t := fx.temps
	var k := 1.0 - pow(1.0 - minf(1.0, z.age / 0.3), 3.0)
	x.n.position = Vector3(z.pos.x, 0, z.pos.y)
	if x.has("s") and z.genre != "rivet": x.s.scale = Vector3(z.r * k, 1, z.r * k)
	match z.genre:
		"barrage":
			for i in x.l.size():
				var e := clampf((z.age - 0.025 * absf(i - 4)) / 0.16, 0.0, 1.0)
				x.l[i].scale = Vector3(1, maxf(0.02, e * (1.0 + 0.3 * exp(-10.0 * z.age) * sin(26.0 * z.age))), 1)
		"rivet":
			var f := z.age / z.duree
			var cl := 0.5 + 0.5 * sin(z.age * lerpf(20.0, 60.0, f))
			_teinte(x.h, Color(1.0, 0.45, 0.15, cl * 0.9))
			x.h.scale = Vector3.ONE * (0.7 + 0.8 * f)
			fx._par(x.s, "a", f)
			if z.plus.get("sur") is Acteur and is_instance_valid(z.plus.sur): x.n.position += Vector3(z.plus.sur.decal.x, z.plus.sur.hauteur, z.plus.sur.decal.y)
		"miel":
			x.f.scale = Vector3(k, 1, k)
			x.r.scale = Vector3(1.0 + 0.05 * sin(t * 13.0), 1.0 - 0.05 * sin(t * 13.0), 1.0 + 0.05 * sin(t * 13.0)) * k
			for i in x.l.size():
				var u: float = t * (2.6 + 0.3 * i) + i * 1.3
				x.l[i].position = Vector3(cos(u) * (0.8 + 0.14 * i), 0.9 + 0.3 * sin(u * 2.1 + i), sin(u) * (0.8 + 0.14 * i))
				x.l[i].rotation.y = -u
		"aimant":
			x.r.rotation.y = t * 5.0
			x.r.position.y = 1.3 + 0.12 * sin(t * 8.0)
			for i in 3: fx._par(x.l[i], "a", 1.0 - fposmod(t * 1.1 + i / 3.0, 1.0))
		"bal":
			x.t.scale = Vector3(z.r * k, 1, z.r * k)
			(x.t.material_override as ShaderMaterial).set_shader_parameter("t", z.age)
			(x.t.material_override as ShaderMaterial).set_shader_parameter("a", minf(1.0, (z.duree - z.age) * 4.0))
			for i in 6:
				var u := t * 1.5 + i * TAU / 6
				x.l[i].position = Vector3(cos(u) * z.r * 0.7, 1.0 + 0.45 * absf(sin(t * 4.6 + i)), sin(u) * z.r * 0.7)
				x.l[i].rotation = Vector3(0, -u + PI / 2, 0.3 * sin(t * 9.0 + i))
				x.l[i].scale = Vector3.ONE * 0.95 * k
			for i in 2: fx._par(x.l[6 + i], "a", fposmod(t * 0.95 + i * 0.5, 1.0))
		"maelstrom":
			x.t.scale = Vector3(z.r * k, 1, z.r * k)
			var m: ShaderMaterial = x.t.material_override
			m.set_shader_parameter("t", t)
			fx._par(x.s, "a", z.age / z.duree)
			if int(z.age * 9.0) != int(x.get("n9", -1)):
				x["n9"] = int(z.age * 9.0)
				var u := t * 5.0
				fx._particules("eau", Vector3(z.pos.x + cos(u) * z.r * 0.7, 0.15, z.pos.y + sin(u) * z.r * 0.7), Color("9fe6ff"), Vector3(-sin(u), 0.9, cos(u)), 0.75)

func _process(dt: float) -> void:
	if c == null: return
	if get_tree().paused: return
	for z in _zones: _anime_zone(z, _zones[z])
	var i := 0
	while i < _l.size():
		var x: Dictionary = _l[i]
		x.t += dt
		if not is_instance_valid(x.n):
			_l.remove_at(i)
			continue
		if x.t >= x.d:
			x.n.queue_free()
			_l.remove_at(i)
			continue
		x.n.visible = x.t >= 0.0
		if x.t >= 0.0: x.f.call(x.n, x.t / x.d)
		i += 1
	for a in _etats.keys():
		if not is_instance_valid(a): _etats.erase(a)
