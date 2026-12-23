extends Node3D
## Le terrain : trois grilles de hauteur emboîtées (0,25 m autour de la ferme, 1 m jusqu'à 384 m, 16 m jusqu'à l'horizon),
## un seul MultiMesh de dalles 8 x 8 dont la finesse suit l'oeil, et les formes de collision tirées des mêmes grilles.

const FIN := Vector4(-54, -74, 128, 512)
const MOY := Vector4(-384, -384, 768, 768)
const LOIN := Vector4(-2048, -2048, 4096, 256)
const DALLE := 2.0        # côté de la plus petite dalle (m)
const NIVEAUX := 10
const N := 8

var h_fin: PackedFloat32Array
var h_moy: PackedFloat32Array
var h_loin: PackedFloat32Array
var m_fin_a: PackedByteArray
var m_fin_b: PackedByteArray
var m_moy: PackedByteArray
var tex := {}
var mat: ShaderMaterial
## Portée du niveau 0 en dalles : finesse du sol.
var finesse := 4.0
var _mm := MultiMesh.new()
var _oeil := Vector3(1e9, 0, 0)
var _vise := Vector3.ZERO
var _champ := 0.0
var _tampon := PackedFloat32Array()
var _n := 0
var _plans: Array[Plane] = []

func charge() -> void:
	## Lecture des grilles : quelques millisecondes. À appeler avant tout hauteur().
	for n in ["h_fin", "h_moy", "h_loin", "m_fin_a", "m_fin_b", "m_moy", "m_loin", "m_bruit"]:
		var im: Image = load("res://matieres/terrain/%s.res" % n)
		tex[n] = ImageTexture.create_from_image(im)
		match n:
			"h_fin": h_fin = im.get_data().to_float32_array()
			"h_moy": h_moy = im.get_data().to_float32_array()
			"h_loin": h_loin = im.get_data().to_float32_array()
			"m_fin_a": m_fin_a = im.get_data()
			"m_fin_b": m_fin_b = im.get_data()
			"m_moy": m_moy = im.get_data()

func branche(m: ShaderMaterial) -> ShaderMaterial:
	## Donne à une matière les textures de terrain.gdshaderinc.
	for n in ["h_fin", "h_moy", "h_loin", "m_fin_a", "m_fin_b", "m_moy", "m_loin"]: m.set_shader_parameter(n, tex[n])
	m.set_shader_parameter("bruit", tex["m_bruit"])
	return m

static func _lit(t: PackedFloat32Array, g: Vector4, x: float, z: float) -> float:
	var u := clampf((x - g.x) / g.z, 0.0, 0.99999) * g.w
	var v := clampf((z - g.y) / g.z, 0.0, 0.99999) * g.w
	var i := int(u); var j := int(v); var f := u - i; var k := v - j; var s := int(g.w) + 1
	var o := j * s + i
	if f + k < 1.0: return t[o] + (t[o + 1] - t[o]) * f + (t[o + s] - t[o]) * k
	return t[o + s + 1] + (t[o + s] - t[o + s + 1]) * (1.0 - f) + (t[o + 1] - t[o + s + 1]) * (1.0 - k)

static func dans(g: Vector4, x: float, z: float) -> bool:
	return x >= g.x and z >= g.y and x < g.x + g.z and z < g.y + g.z

func hauteur(x: float, z: float) -> float:
	if dans(FIN, x, z): return _lit(h_fin, FIN, x, z)
	if dans(MOY, x, z): return _lit(h_moy, MOY, x, z)
	return _lit(h_loin, LOIN, x, z)

func normale(x: float, z: float, e := 0.25) -> Vector3:
	return Vector3(hauteur(x - e, z) - hauteur(x + e, z), 2.0 * e, hauteur(x, z - e) - hauteur(x, z + e)).normalized()

static func _m(t: PackedByteArray, g: Vector4, x: float, z: float) -> Color:
	var i := clampi(int((x - g.x) / g.z * 1024.0), 0, 1023); var j := clampi(int((z - g.y) / g.z * 1024.0), 0, 1023); var o := (j * 1024 + i) * 4
	return Color(t[o] / 255.0, t[o + 1] / 255.0, t[o + 2] / 255.0, t[o + 3] / 255.0)

func masque_a(x: float, z: float) -> Color: return _m(m_fin_a, FIN, x, z) if dans(FIN, x, z) else Color(0, 0, 0, 0)
func masque_b(x: float, z: float) -> Color: return _m(m_fin_b, FIN, x, z) if dans(FIN, x, z) else Color(_m(m_moy, MOY, x, z).b, 1, 0, 0)
func masque_moy(x: float, z: float) -> Color: return _m(m_moy, MOY, x, z)

func batit() -> void:
	mat = ShaderMaterial.new()
	mat.shader = preload("res://monde/sol.gdshader")
	branche(mat)
	mat.set_shader_parameter("col", load("res://matieres/sol_col.jpg"))
	mat.set_shader_parameter("rel", load("res://matieres/sol_nor.webp"))
	var a := []; a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array(); var u := PackedVector2Array(); var ix := PackedInt32Array()
	for j in N + 1:
		for i in N + 1: v.append(Vector3(i, 0, j)); u.append(Vector2(i, j) / N)
	for j in N:
		for i in N:
			var o := j * (N + 1) + i
			ix.append_array([o, o + 1, o + N + 1, o + 1, o + N + 2, o + N + 1])
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_INDEX] = ix
	var n := PackedVector3Array(); n.resize(v.size()); n.fill(Vector3.UP); a[Mesh.ARRAY_NORMAL] = n
	var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_custom_data = true; _mm.mesh = me; _mm.instance_count = 640
	_tampon.resize(640 * 16)
	var mi := MultiMeshInstance3D.new()
	mi.name = "Sol"; mi.multimesh = _mm; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-3000, -200, -3000), Vector3(6000, 600, 6000))
	add_child(mi)

func collision() -> void:
	## Deux nappes : fine autour de la ferme, 1 m ailleurs (creusée sous la fine pour ne jamais la dépasser).
	for g in [[h_fin, FIN, 513], [h_moy, MOY, 769]]:
		var c := StaticBody3D.new(); c.collision_layer = 1; c.collision_mask = 0; c.name = "Terre%d" % g[2]
		var s := CollisionShape3D.new(); var h := HeightMapShape3D.new(); var r: Vector4 = g[1]; var p := r.z / r.w
		var d: PackedFloat32Array = g[0].duplicate()
		if g[2] == 769:
			for j in range(int(FIN.y + 384) + 2, int(FIN.y + 384 + 128) - 1):
				for i in range(int(FIN.x + 384) + 2, int(FIN.x + 384 + 128) - 1): d[j * 769 + i] = -30.0
		for i in d.size(): d[i] /= p
		h.map_width = g[2]; h.map_depth = g[2]; h.map_data = d
		s.shape = h; c.scale = Vector3.ONE * p
		c.position = Vector3(r.x + r.z * 0.5, 0, r.y + r.z * 0.5)
		c.add_child(s); add_child(c)

func suit(cam: Camera3D) -> void:
	var o := cam.global_position; var d := -cam.global_basis.z
	if o.distance_to(_oeil) < 0.12 and d.distance_to(_vise) < 0.015 and cam.fov == _champ: return
	_oeil = o; _vise = d; _champ = cam.fov; _n = 0
	_plans = cam.get_frustum()
	mat.set_shader_parameter("oeil", o)
	var c := DALLE * pow(2, NIVEAUX - 1)
	for j in range(-2, 2):
		for i in range(-2, 2): _visite(i * c, j * c, c, NIVEAUX - 1)
	_mm.visible_instance_count = _n
	_mm.buffer = _tampon

func _visite(x: float, z: float, c: float, l: int) -> void:
	# Hors du champ (côtés gauche, droit, haut et bas) : rien.
	var m := Vector3(x + c * 0.5, 0, z + c * 0.5)
	m.y = hauteur(m.x, m.z); var r := c * 0.78 + (1.6 if c < 100 else 45.0)
	for i in range(2, 6):
		if _plans[i].distance_to(m) > r: return
	if l > 0:
		var d := maxf(maxf(x - _oeil.x, _oeil.x - x - c), maxf(z - _oeil.z, _oeil.z - z - c))
		if d < finesse * c * 0.5:
			var k := c * 0.5
			_visite(x, z, k, l - 1); _visite(x + k, z, k, l - 1); _visite(x, z + k, k, l - 1); _visite(x + k, z + k, k, l - 1)
			return
	if _n >= 640: return
	var b := _n * 16
	_tampon[b] = 1.0; _tampon[b + 5] = 1.0; _tampon[b + 10] = 1.0
	_tampon[b + 3] = x; _tampon[b + 11] = z; _tampon[b + 12] = c / N; _tampon[b + 13] = finesse * c
	_n += 1
