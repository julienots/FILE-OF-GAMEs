extends Node3D
## Toutes les petites plantes et les menus objets autour de l'oeil : une couche = un MultiMesh fixe = un appel de dessin.
## Seule l'origine des carreaux visibles change (tableau d'uniformes) ; le sommet fait le reste.
const Q := [0.45, 0.75, 1.0, 1.25]      # densité selon la qualité
const D := [0.6, 0.8, 1.0, 1.2]         # portée

## nom, maille, côté du carreau, graines/m², portée [apparition 0, 1, disparition 0, 1], masques, matière
const COUCHES := [
	{"n": "herbe_a", "m": "touffe_a", "c": 1.5, "d": 24.0, "p": [.3, .8, 3.0, 5.0], "pb": [.25, 1.35, 0, 0], "t": [.06, .85, .38, .5], "o": .48},
	{"n": "herbe_b", "m": "touffe_b", "c": 2.5, "d": 9.0, "p": [3.0, 5.0, 9.0, 13.0], "pb": [.25, 1.35, 0, 0], "t": [.065, .87, .38, .45], "o": .48},
	{"n": "herbe_c", "m": "touffe_c", "c": 5.0, "d": 2.1, "p": [9.0, 13.0, 26.0, 36.0], "pb": [.25, 1.35, 0, 0], "t": [.065, .90, .38, .35], "o": .48},
	{"n": "herbe_d", "m": "touffe_d", "c": 13.0, "d": .36, "p": [26.0, 36.0, 75.0, 100.0], "pb": [.25, 1.35, 0, 0], "t": [.06, .95, .4, .35], "o": .48},
	{"n": "graminee", "m": "graminee", "c": 5.0, "d": 1.0, "p": [.3, .8, 12.0, 17.0], "pb": [1.7, .3, 0, 0], "p0": -.75, "t": [.12, 1.0, .25, .6]},
	{"n": "pissenlit", "m": "pissenlit", "c": 4.0, "d": 1.1, "p": [.3, .8, 8.0, 11.0], "pb": [-1.0, .55, 0, .7], "p0": -.05, "t": [1, 0, .3, 0], "v": 0.0, "o": .25},
	{"n": "aigrette", "m": "aigrette", "c": 5.0, "d": .3, "p": [.3, .8, 8.0, 11.0], "pb": [-1.2, .7, 0, .5], "p0": -.1, "t": [1.05, 0, .25, 0], "v": 0.0, "o": .25},
	{"n": "paquerette", "m": "paquerette", "c": 3.0, "d": 1.6, "p": [.3, .8, 6.0, 8.5], "pb": [-2.2, .6, 0, 1.0], "p0": -.05, "t": [1, 0, .3, 0], "v": 0.0, "o": .25},
	{"n": "trefle", "m": "trefle", "c": 2.0, "d": 2.0, "p": [.3, .8, 3.8, 5.5], "pb": [-1.4, .8, 0, -.4], "p0": .05, "t": [1.05, 0, .3, 0], "v": .3, "i": 1.0, "o": .25},
	{"n": "bouton_or", "m": "bouton_or", "c": 5.0, "d": .7, "p": [.3, .8, 11.0, 15.0], "pb": [.8, .2, 0, .9], "p0": -.55, "t": [.9, .5, .25, 0], "v": .2, "o": .25},
	{"n": "coquelicot", "m": "coquelicot", "c": 6.0, "d": .22, "p": [.3, .8, 20.0, 27.0], "pb": [.9, 0, 0, .4], "pm": [-2, .22, 0, 0], "p0": -.62, "t": [1.05, .2, .2, 0], "v": 0.0, "o": .25},
	{"n": "bleuet", "m": "bleuet", "c": 6.0, "d": .2, "p": [.3, .8, 13.0, 18.0], "pb": [.8, 0, 0, .2], "pm": [-2, .20, 0, 0], "p0": -.62, "t": [1.05, .2, .2, 0], "v": 0.0, "o": .25},
	{"n": "ble_a", "m": "ble_a", "c": 1.5, "d": 15.0, "p": [.3, .8, 2.2, 3.6], "pm": [0, 1.3, 0, 0], "p0": -.1, "t": [.98, 0, .11, 0], "v": 0.0, "b": 1},
	{"n": "ble_b", "m": "ble_b", "c": 3.0, "d": 11.0, "p": [2.2, 3.6, 7.0, 10.0], "pm": [0, 1.3, 0, 0], "p0": -.1, "t": [.98, 0, .11, 0], "v": 0.0, "b": 1},
	{"n": "ble_c", "m": "ble_c", "c": 5.0, "d": 4.5, "p": [7.0, 10.0, 22.0, 30.0], "pm": [0, 1.3, 0, 0], "p0": -.1, "t": [.98, 0, .11, 0], "v": 0.0, "b": 1},
	{"n": "ble_d", "m": "ble_d", "c": 14.0, "d": .55, "p": [22.0, 30.0, 85.0, 110.0], "pm": [0, 1.3, 0, 0], "p0": -.1, "t": [.96, 0, .13, 0], "v": 0.0, "b": 1},
	{"n": "paille", "m": "paille", "c": 2.5, "d": 5.0, "p": [.3, .8, 5.5, 8.0], "pa": [.05, 0, 1.1, 0], "pb": [0, -.1, 0, 0], "t": [1, 0, .3, 0], "v": 0.0, "i": 1.0, "s": 0.0, "o": 0.0, "pm": [0, .35, 0, 0]},
	{"n": "cailloux", "m": "cailloux", "c": 2.5, "d": 1.6, "p": [.3, .8, 5.0, 7.5], "pa": [.22, .05, -.6, .8], "t": [1, 0, .5, 0], "v": 0.0, "i": 1.0, "s": 0.0, "o": 0.0},
	{"n": "plume", "m": "plume", "c": 8.0, "d": .55, "p": [.3, .8, 7.0, 9.0], "pa": [.35, 0, .55, -.6], "p0": -.05, "t": [1.1, 0, .35, 0], "v": 0.0, "i": 1.0, "s": 0.0, "o": 0.0},
	{"n": "feuilles", "m": "feuilles_mortes", "c": 5.0, "d": 4.0, "p": [.3, .8, 11.0, 15.0], "pm": [1.0, 0, 0, 0], "p0": -.05, "t": [1, 0, .3, 0], "v": 0.0, "i": 1.0, "s": 0.0, "o": 0.0},
]
var couches: Array[Dictionary] = []
var _oeil := Vector3(1e9, 0, 0)
var _vise := Vector3.ZERO
var _marche: Array[Vector4] = []
var _dernier := Vector3(1e9, 0, 0)

func batit(sol: Node3D) -> void:
	var sc: Node = (load("res://matieres/plantes.glb") as PackedScene).instantiate()
	var ma := {}
	for n: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false): ma[String(n.name)] = n.mesh
	sc.free()
	var sh := preload("res://monde/plante.gdshader")
	for c: Dictionary in COUCHES: ajoute(sol, c, ma[c["m"]], sh)
	for i in 8: _marche.append(Vector4(0, 0, 0, .3))

func ajoute(sol: Node3D, c: Dictionary, me: Mesh, sh: Shader, plus := {}) -> void:
	var m := ShaderMaterial.new(); m.shader = sh; sol.branche(m)
	var cote: float = c["c"]; var par := maxi(1, int(round(cote * cote * float(c["d"]))))
	m.set_shader_parameter("par_carreau", par); m.set_shader_parameter("cote", cote)
	for k in [["pa", "pa"], ["pb", "pb"], ["pm", "pm"], ["t", "taille"]]:
		if c.has(k[0]): m.set_shader_parameter(k[1], Vector4(c[k[0]][0], c[k[0]][1], c[k[0]][2], c[k[0]][3]))
	m.set_shader_parameter("p0", float(c.get("p0", 0.0))); m.set_shader_parameter("vert", float(c.get("v", 1.0))); m.set_shader_parameter("incline", float(c.get("i", 0.0))); m.set_shader_parameter("souple", float(c.get("s", 1.0)))
	m.set_shader_parameter("ombre", float(c.get("o", 0.6)))
	if c.has("b"): m.set_shader_parameter("ombre", 0.78); m.set_shader_parameter("lisse", 0.35); m.set_shader_parameter("trans", 0.7)
	for k: String in plus: m.set_shader_parameter(k, plus[k])
	var p: Array = c["p"]
	# Nombre de carreaux qui tiennent dans le champ
	var nb := clampi(int(ceil(1.5 * pow(float(p[3]) * D[3] / cote + 1.2, 2.0))), 4, 64)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = me; mm.instance_count = par * nb   # sans couleurs, le rendu Compatibility multiplie COLOR par du bruit
	var r := RandomNumberGenerator.new(); r.seed = hash(c["n"])
	var un := PackedFloat32Array(); un.resize(par * 20); var g := int(ceil(sqrt(par)))
	for i in par:
		var a := r.randf() * TAU; var b := i * 20
		un[b] = cos(a); un[b + 2] = sin(a); un[b + 5] = 1.0; un[b + 8] = -sin(a); un[b + 10] = cos(a)
		un[b + 3] = (i % g + r.randf()) / g * cote; un[b + 11] = (float(i / g) + r.randf()) / ceilf(float(par) / g) * cote
		for k in 4: un[b + 12 + k] = 1.0; un[b + 16 + k] = r.randf()
	var tout := PackedFloat32Array()
	for i in nb: tout.append_array(un)
	mm.buffer = tout
	var mi := MultiMeshInstance3D.new(); mi.name = c["n"]; mi.multimesh = mm; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 400, 4000)); add_child(mi)
	couches.append({"mm": mm, "mi": mi, "mat": m, "c": cote, "par": par, "nb": nb, "p": p, "r": 1.0, "tri": _tri(me), "vus": {}, "d": c})

static func _tri(m: Mesh) -> int:
	return (m as ArrayMesh).surface_get_array_index_len(0) / 3

func detail() -> String:
	var t := ""
	for c in couches:
		if c["mi"].visible: t += "%s %d×%d=%dk, " % [c["mi"].name, int(c["mm"].visible_instance_count) / int(c["par"]), c["par"], int(c["mm"].visible_instance_count) * int(c["tri"]) / 1000]
	return t

func triangles() -> int:
	## Triangles soumis pour l'image courante (une passe).
	var n := 0
	for c in couches:
		if c["mi"].visible: n += int(c["mm"].visible_instance_count) * int(c["tri"])
	return n

func _peuple(c: Dictionary, i: int, j: int, sol: Node3D) -> bool:
	## Ce carreau porte-t-il au moins un pied de cette plante ? Lu une fois dans les masques, puis retenu.
	var k := Vector2i(i, j); var v: Dictionary = c["vus"]
	if v.has(k): return v[k]
	var d: Dictionary = c["d"]; var cote: float = c["c"]; var a: Array = d.get("pa", [0, 0, 0, 0]); var b: Array = d.get("pb", [0, 0, 0, 0]); var m: Array = d.get("pm", [0, 0, 0, 0]); var r := false
	var n := clampi(int(cote / 1.6), 2, 9)
	for y in n + 1:
		for x in n + 1:
			var px := (i + float(x) / n) * cote; var pz := (j + float(y) / n) * cote
			var mo: Color = sol.masque_moy(px, pz); var fa: Color = sol.masque_a(px, pz); var fb: Color
			if sol.dans(sol.FIN, px, pz): fb = sol.masque_b(px, pz)
			else: fb = Color(mo.b, 1.0 - .9 * mo.r, 0, .7)
			fb.g *= 1.0 - smoothstep(.1, .5, mo.g)
			if fa.r * a[0] + fa.g * a[1] + fa.b * a[2] + fa.a * a[3] + fb.r * b[0] + fb.g * b[1] + fb.b * b[2] + fb.a * b[3] + mo.r * m[0] + mo.g * m[1] + mo.b * m[2] + mo.a * m[3] + float(d.get("p0", 0.0)) > 0.02: r = true; break
		if r: break
	if v.size() > 6000: v.clear()
	v[k] = r
	return r

func qualite(n: int) -> void:
	for c in couches:
		var p: Array = c["p"]; var k: float = D[n]; c["r"] = k
		c["mat"].set_shader_parameter("portee", Vector4(p[0] * k, p[1] * k, p[2] * k, p[3] * k)); c["mat"].set_shader_parameter("densite", Q[n])
	_oeil = Vector3(1e9, 0, 0)

func suit(cam: Camera3D, sol: Node3D) -> void:
	var o := cam.global_position; var d := -cam.global_basis.z
	if o.distance_to(_oeil) < 0.3 and d.distance_to(_vise) < 0.03: return
	_oeil = o; _vise = d
	var pl := cam.get_frustum()
	for c in couches:
		var cote: float = c["c"]; var loin: float = float(c["p"][3]) * float(c["r"]); var pres: float = float(c["p"][0]) * float(c["r"]); var l := []
		for j in range(floori((o.z - loin) / cote), floori((o.z + loin) / cote) + 1):
			for i in range(floori((o.x - loin) / cote), floori((o.x + loin) / cote) + 1):
				var x := i * cote; var z := j * cote
				var e := Vector2(maxf(maxf(x - o.x, o.x - x - cote), 0), maxf(maxf(z - o.z, o.z - z - cote), 0)).length()
				if e > loin: continue
				var lx := maxf(absf(x - o.x), absf(x + cote - o.x)); var lz := maxf(absf(z - o.z), absf(z + cote - o.z))
				if pres > 0.0 and lx * lx + lz * lz < pres * pres: continue
				var m := Vector3(x + cote * .5, 0, z + cote * .5); m.y = sol.hauteur(m.x, m.z) + .3
				var dedans := true
				for k in range(2, 6):
					if pl[k].distance_to(m) > cote * .71 + .35: dedans = false; break
				if dedans and _peuple(c, i, j, sol): l.append([e, Vector4(x, z, fposmod(sin(i * 12.9898 + j * 78.233) * 43758.5453, 1.0), 0)])
		if l.size() > c["nb"]: l.sort_custom(func(a, b): return a[0] < b[0]); l.resize(c["nb"])
		var t := PackedVector4Array()
		for k in l: t.append(k[1])
		t.resize(64); c["mat"].set_shader_parameter("carreaux", t)
		c["mm"].visible_instance_count = l.size() * int(c["par"]); c["mi"].visible = l.size() > 0

func eclairage(c: Dictionary) -> void:
	for k in couches: lumiere(k["mat"], c)

static func lumiere(m: ShaderMaterial, c: Dictionary) -> void:
	m.set_shader_parameter("l_dir", c["dir"]); m.set_shader_parameter("l_dir_c", c["direct"]); m.set_shader_parameter("l_haut", c["haut"]); m.set_shader_parameter("l_cote", c["cote"]); m.set_shader_parameter("l_bas", c["bas"])

func marcheur(p: Vector3, rayon := 0.34) -> void:
	## Les tiges s'écartent ici ; la trace se referme en quelques secondes.
	_marche[0] = Vector4(p.x, p.z, 1.0, rayon)
	if _dernier.distance_to(p) > 0.28:
		_dernier = p
		for i in range(7, 1, -1): _marche[i] = _marche[i - 1]
		_marche[1] = _marche[0]

func respire(dt: float) -> void:
	for i in range(1, 8): _marche[i].z = maxf(_marche[i].z - dt * 0.30, 0.0)
	var t := PackedVector4Array(_marche)
	for c in couches:
		if float(c["p"][0]) < 6.0: c["mat"].set_shader_parameter("marche", t)
