extends Node3D
## Toutes les petites plantes et les menus objets autour de l'oeil : une couche = un MultiMesh fixe = un appel de dessin.
## Seule l'origine des carreaux visibles change (tableau d'uniformes) ; le sommet fait le reste.
const Q := [0.45, 0.75, 1.0, 1.25]      # densité selon la qualité
const D := [0.6, 0.8, 1.0, 1.2]         # portée
const PLACES := 128
const PLAFOND := [40000, 68000, 104000, 175000]   # triangles d'herbe par image ; là où tout pousse, le lointain s'éclaircit
const PAR_IMAGE := 6                    # couches remises à jour par image, sauf coupe de caméra

## nom, maille, côté du carreau, graines/m², portée [apparition 0, 1, disparition 0, 1], masques, matière
const COUCHES := [
	{"n": "herbe_a", "m": "touffe_a", "pm": [0, -1.6, 0, 0], "c": .9, "d": 26.0, "p": [.3, .8, 2.3, 4.0], "pb": [.25, 1.35, 0, 0], "t": [.06, .85, .38, .5], "o": .40},
	{"n": "herbe_b", "m": "touffe_b", "pm": [0, -1.6, 0, 0], "c": 1.5, "d": 8.5, "p": [2.3, 4.0, 8.0, 11.5], "pb": [.25, 1.35, 0, 0], "t": [.065, .87, .38, .45], "o": .40},
	{"n": "herbe_c", "m": "touffe_c", "pm": [0, -1.6, 0, 0], "c": 3.2, "d": 2.1, "p": [8.0, 11.5, 24.0, 33.0], "pb": [.25, 1.35, 0, 0], "t": [.065, .90, .38, .35], "o": .40},
	{"n": "herbe_d", "m": "touffe_d", "pm": [0, -1.6, 0, 0], "c": 8.0, "d": .31, "p": [24.0, 33.0, 66.0, 86.0], "pb": [.25, 1.35, 0, 0], "t": [.06, .95, .4, .35], "o": .40},
	{"n": "graminee", "m": "graminee", "pm": [0, -1.2, 0, 0], "c": 5.0, "d": 1.0, "p": [1.2, 1.9, 12.0, 17.0], "pb": [1.7, .3, 0, 0], "p0": -.75, "t": [.12, 1.0, .25, .6]},
	{"n": "pissenlit", "m": "pissenlit", "c": 3.0, "d": 1.1, "p": [.3, .8, 5.5, 7.5], "pb": [-1.0, .55, 0, .7], "p0": -.05, "t": [1, 0, .3, 0], "v": 0.0, "o": .25},
	{"n": "aigrette", "m": "aigrette", "c": 5.0, "d": .3, "p": [.3, .8, 8.0, 11.0], "pb": [-1.2, .7, 0, .5], "p0": -.1, "t": [1.05, 0, .25, 0], "v": 0.0, "o": .25},
	{"n": "paquerette", "m": "paquerette", "c": 2.5, "d": 1.3, "p": [.3, .8, 4.2, 6.0], "pb": [-2.2, .6, 0, 1.0], "p0": -.05, "t": [1, 0, .3, 0], "v": 0.0, "o": .25},
	{"n": "trefle", "m": "trefle", "c": 1.6, "d": 2.0, "p": [.3, .8, 2.8, 4.0], "pb": [-1.4, .8, 0, -.4], "p0": .05, "t": [1.05, 0, .3, 0], "v": .3, "i": 1.0, "o": .25},
	{"n": "bouton_or", "m": "bouton_or", "c": 4.0, "d": .55, "p": [.3, .8, 8.0, 11.0], "pb": [.8, .2, 0, .9], "p0": -.55, "t": [.9, .5, .25, 0], "v": .2, "o": .25},
	{"n": "ortie", "m": "ortie", "pm": [0, -2, 0, 0], "c": 3.0, "d": 1.3, "p": [.6, 1.2, 10.0, 13.5], "pb": [2.6, .1, 0, 0], "p0": -1.72, "t": [.95, 0, .3, 0], "v": .1, "o": .4},
	{"n": "coquelicot", "m": "coquelicot", "c": 5.0, "d": .22, "p": [.3, .8, 15.0, 20.0], "pb": [.9, 0, 0, .4], "pm": [-2, .22, 0, 0], "p0": -.62, "t": [1.05, .2, .2, 0], "v": 0.0, "o": .25},
	{"n": "bleuet", "m": "bleuet", "c": 5.0, "d": .2, "p": [.3, .8, 10.0, 14.0], "pb": [.8, 0, 0, .2], "pm": [-2, .20, 0, 0], "p0": -.62, "t": [1.05, .2, .2, 0], "v": 0.0, "o": .25},
	{"n": "ble_a", "m": "ble_a", "c": .8, "d": 11.0, "p": [.3, .8, 2.2, 3.6], "pm": [0, 1.3, 0, 0], "p0": -.1, "t": [.98, 0, .11, 0], "v": 0.0, "b": 1},
	{"n": "ble_b", "m": "ble_b", "c": 1.5, "d": 7.0, "p": [2.2, 3.6, 6.5, 9.0], "pm": [0, 1.3, 0, 0], "p0": -.1, "t": [.98, 0, .11, 0], "v": 0.0, "b": 1},
	{"n": "ble_c", "m": "ble_c", "c": 2.9, "d": 2.7, "p": [6.5, 9.0, 20.0, 27.0], "pm": [0, 1.3, 0, 0], "p0": -.1, "t": [.98, 0, .11, 0], "v": 0.0, "b": 1},
	{"n": "ble_d", "m": "ble_d", "c": 9.0, "d": .30, "p": [20.0, 27.0, 66.0, 88.0], "pm": [0, 1.3, 0, 0], "p0": -.1, "t": [.96, 0, .13, 0], "v": 0.0, "b": 1},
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
var _tour := 0
var _plafond := 104000
var _dense := 1.0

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
	m.set_shader_parameter("cote", cote)
	for k in [["pa", "pa"], ["pb", "pb"], ["pm", "pm"], ["t", "taille"]]:
		if c.has(k[0]): m.set_shader_parameter(k[1], Vector4(c[k[0]][0], c[k[0]][1], c[k[0]][2], c[k[0]][3]))
	m.set_shader_parameter("p0", float(c.get("p0", 0.0))); m.set_shader_parameter("vert", float(c.get("v", 1.0))); m.set_shader_parameter("incline", float(c.get("i", 0.0))); m.set_shader_parameter("souple", float(c.get("s", 1.0)))
	m.set_shader_parameter("ombre", float(c.get("o", 0.6)))
	if c.has("b"): m.set_shader_parameter("ombre", 0.78); m.set_shader_parameter("lisse", 0.35); m.set_shader_parameter("trans", 0.7)
	for k: String in plus: m.set_shader_parameter(k, plus[k])
	var p: Array = c["p"]
	# Nombre de carreaux qui tiennent dans le champ
	var nb := clampi(int(ceil(1.5 * pow(float(p[3]) * D[3] / cote + 1.2, 2.0))), 4, PLACES)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = me; mm.instance_count = par * nb   # sans couleurs, le rendu Compatibility multiplie COLOR par du bruit
	var r := RandomNumberGenerator.new(); r.seed = hash(c["n"])
	var un := PackedFloat32Array(); un.resize(par * 20); var g := int(ceil(sqrt(par)))
	for i in par:
		var a := r.randf() * TAU; var b := i * 20
		un[b] = cos(a); un[b + 2] = sin(a); un[b + 5] = 1.0; un[b + 8] = -sin(a); un[b + 10] = cos(a)
		un[b + 3] = (i % g + r.randf()) / g * cote; un[b + 11] = (float(i / g) + r.randf()) / ceilf(float(par) / g) * cote
		for k in 4: un[b + 12 + k] = 1.0; un[b + 16 + k] = r.randf()
	# Du pied le plus tenace au plus timide : un carreau n'envoie que ceux que ses masques peuvent faire lever.
	var rang := range(par); rang.sort_custom(func(a, b): return un[a * 20 + 16] < un[b * 20 + 16])
	var bat := PackedFloat32Array()
	for i: int in rang: bat.append_array(un.slice(i * 20, i * 20 + 20))
	var tir := PackedFloat32Array(); for i: int in rang: tir.append(un[i * 20 + 16])
	mm.visible_instance_count = 0
	# Un exemplaire par place du tableau d'uniformes : la hauteur de l'origine, inutilisée, porte le numéro de la place
	var places := []
	for k in nb:
		var t := bat.duplicate()
		for i in par: t[i * 20 + 7] = k
		places.append(t)
	var mi := MultiMeshInstance3D.new(); mi.name = c["n"]; mi.multimesh = mm; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 400, 4000)); add_child(mi)
	couches.append({"mm": mm, "mi": mi, "mat": m, "c": cote, "par": par, "places": places, "tir": tir, "nb": nb, "o": Vector3(1e9, 0, 0), "v": Vector3.ZERO, "f": 0.0, "cle": PackedInt32Array(), "k": 1.0, "p": p, "r": 1.0, "tri": _tri(me), "vus": {}, "d": c})

static func _tri(m: Mesh) -> int:
	return (m as ArrayMesh).surface_get_array_index_len(0) / 3

func detail() -> String:
	var t := ""
	for c in couches:
		if c["mi"].visible: t += "%s %d×%d=%dk, " % [c["mi"].name, c["cle"].size() / 2, int(c["mm"].visible_instance_count) / maxi(1, c["cle"].size() / 2), int(c["mm"].visible_instance_count) * int(c["tri"]) / 1000]
	return t

func triangles() -> int:
	## Triangles soumis pour l'image courante (une passe).
	var n := 0
	for c in couches:
		if c["mi"].visible: n += int(c["mm"].visible_instance_count) * int(c["tri"])
	return n

func _peuple(c: Dictionary, i: int, j: int, sol: Node3D) -> float:
	## Densité la plus forte du carreau pour cette plante (0 : rien n'y pousse). Lue une fois dans les masques, puis retenue.
	var k := Vector2i(i, j); var v: Dictionary = c["vus"]
	if v.has(k): return v[k]
	var d: Dictionary = c["d"]; var cote: float = c["c"]; var a: Array = d.get("pa", [0, 0, 0, 0]); var b: Array = d.get("pb", [0, 0, 0, 0]); var m: Array = d.get("pm", [0, 0, 0, 0]); var p0: float = d.get("p0", 0.0); var r := 0.0
	var n := clampi(int(cote / 1.6), 2, 6)
	for y in n + 1:
		for x in n + 1:
			var px := (i + float(x) / n) * cote; var pz := (j + float(y) / n) * cote
			var mo: Color = sol.masque_moy(px, pz); var fa: Color = sol.masque_a(px, pz); var fb: Color
			if sol.dans(sol.FIN, px, pz): fb = sol.masque_b(px, pz)
			else: fb = Color(mo.b, (1.0 - mo.a) * smoothstep(.02, .10, mo.b), 0, 1.0)
			fb.g *= (1.0 - smoothstep(.1, .5, mo.g)) * (1.0 - .9 * mo.r)
			r = maxf(r, fa.r * a[0] + fa.g * a[1] + fa.b * a[2] + fa.a * a[3] + fb.r * b[0] + fb.g * b[1] + fb.b * b[2] + fb.a * b[3] + mo.r * m[0] + mo.g * m[1] + mo.b * m[2] + mo.a * m[3] + p0)
		if r >= .95: break
	r = 0.0 if r < .01 else minf(r * 1.08 + .02, 1.0)
	if v.size() > 6000: v.clear()
	v[k] = r
	return r

func qualite(n: int) -> void:
	for c in couches:
		var p: Array = c["p"]; var k: float = D[n]; c["r"] = k; c["k"] = Q[n]; c["o"] = Vector3(1e9, 0, 0); c["cle"] = PackedInt32Array()
		c["mat"].set_shader_parameter("portee", Vector4(p[0] * k, p[1] * k, p[2] * k, p[3] * k)); c["mat"].set_shader_parameter("densite", Q[n])
	_oeil = Vector3(1e9, 0, 0); _plafond = PLAFOND[n]; _dense = 1.0

func suit(cam: Camera3D, sol: Node3D) -> void:
	var o := cam.global_position; var d := -cam.global_basis.z; var f := cam.fov; var reste := PAR_IMAGE
	if o.distance_to(_oeil) > 2.0 or d.distance_to(_vise) > .4: reste = 99
	_oeil = o; _vise = d; var pl := cam.get_frustum(); var n := couches.size(); var t := _tour
	for q in n:
		var c := couches[(t + q) % n]; var loin: float = float(c["p"][3]) * float(c["r"])
		if o.distance_to(c["o"]) < maxf(.3, loin * .03) and d.distance_to(c["v"]) < .03 and absf(f - float(c["f"])) < .5: continue
		c["o"] = o; c["v"] = d; c["f"] = f; _pose(c, o, d, pl, loin, sol); _tour = (t + q + 1) % n; reste -= 1
		if reste <= 0: return
	# Tout est à jour : la densité au-delà de six mètres se règle sur le compte de triangles.
	var veut := clampf(_dense * _plafond / maxf(triangles(), 1.0), .4, 1.0)
	if veut < _dense - .03 or veut > _dense + .10:
		_dense = veut
		for c in couches:
			if float(c["p"][3]) > 6.0: c["o"] = Vector3(1e9, 0, 0)

func _pose(c: Dictionary, o: Vector3, d: Vector3, pl: Array[Plane], loin: float, sol: Node3D) -> void:
	## Carreaux visibles de la couche, et dans chacun les seuls pieds que la densité et la distance laissent debout.
	var cote: float = c["c"]; var e0: float = float(c["p"][0]) * float(c["r"]); var e1: float = float(c["p"][1]) * float(c["r"]); var e2: float = float(c["p"][2]) * float(c["r"]); var l := []; var marge := cote * .74 + .5 + loin * .04; var qual: float = float(c["k"]) * (_dense if float(c["p"][3]) > 6.0 else 1.0)
	for j in range(floori((o.z - loin) / cote), floori((o.z + loin) / cote) + 1):
		for i in range(floori((o.x - loin) / cote), floori((o.x + loin) / cote) + 1):
			var x := i * cote; var z := j * cote
			if (x + cote * .5 - o.x) * d.x + (z + cote * .5 - o.z) * d.z < -marge: continue
			var ex := maxf(maxf(x - o.x, o.x - x - cote), 0); var ez := maxf(maxf(z - o.z, o.z - z - cote), 0); var e := sqrt(ex * ex + ez * ez)
			if e > loin: continue
			var lx := maxf(absf(x - o.x), absf(x + cote - o.x)); var lz := maxf(absf(z - o.z), absf(z + cote - o.z)); var g := sqrt(lx * lx + lz * lz)
			if g < e0: continue
			var m := Vector3(x + cote * .5, 0, z + cote * .5); m.y = sol.hauteur(m.x, m.z) + .3
			var dedans := true
			for k in range(2, 6):
				if pl[k].distance_to(m) > marge: dedans = false; break
			if not dedans: continue
			var w := _peuple(c, i, j, sol) * qual * smoothstep(e0, e1, g) * (1.0 - smoothstep(e2, loin, e))
			if w > .004: l.append([e, i, j, w])
	l.sort_custom(func(a, b): return a[0] < b[0])
	var nb: int = c["nb"]; if l.size() > nb: l.resize(nb)
	var tir: PackedFloat32Array = c["tir"]; var cle := PackedInt32Array(); var t := PackedVector4Array(); t.resize(PLACES)
	var tampon := PackedFloat32Array(); var places: Array = c["places"]
	for k in l.size():
		var q: Array = l[k]; var i: int = q[1]; var j: int = q[2]; var pieds := tir.bsearch(q[3], false)
		t[k] = Vector4(i * cote, j * cote, fposmod(sin(i * 12.9898 + j * 78.233) * 43758.5453, 1.0), 0); cle.append((i + 20000) * 40000 + j + 20000); cle.append(pieds)
		tampon.append_array((places[k] as PackedFloat32Array).slice(0, pieds * 20))
	if cle == c["cle"]: return
	c["mat"].set_shader_parameter("densite", qual); c["cle"] = cle; var total := tampon.size() / 20; c["mi"].visible = total > 0; var mm: MultiMesh = c["mm"]
	mm.visible_instance_count = total
	if total == 0: return
	tampon.resize(mm.instance_count * 20); mm.buffer = tampon; c["mat"].set_shader_parameter("carreaux", t)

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
