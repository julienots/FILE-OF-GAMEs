class_name Faune extends Node3D
## Les petites bêtes de l'arène. Elles broutent, se posent, se figent, filent quand on approche ou que ça claque, et reviennent.
## Une espèce = un MultiMesh animé par le nuanceur ; ici on ne calcule que les intentions et les trajets.
##   var f := Faune.creer("clairiere", arene) ; add_child(f) ; f.bouge(dt, positions) à chaque image ; f.bruit(p, 1.0) à chaque tir.
## arene peut être nulle (accueil) : elles vivent alors dans le rectangle `zone`.

signal envol(espece: String, p: Vector3)   ## une bête vient de s'enfuir (pour un petit son)

const D := "res://objets/"
enum { CALME, VA, ALERTE, FUITE, CACHE, VOLE, POSE }
enum { SOL, OISEAU, PAPILLON, LIBELLULE, POISSON }
## genre, vitesse calme, vitesse de fuite, distance d'alerte, distance de fuite, cycles par mètre, part du cycle en l'air, rayon d'ombre
const ESPECES := {
	"lapin": [SOL, 1.0, 5.6, 5.2, 3.3, 0.95, 0.7, 0.30], "oiseau": [OISEAU, 0.8, 7.0, 4.4, 3.0, 4.0, 1.0, 0.20], "papillon": [PAPILLON, 0.8, 4.2, 0.0, 1.7, 0.0, 1.0, 0.16],
	"libellule": [LIBELLULE, 5.0, 8.0, 0.0, 2.2, 0.0, 1.0, 0.16], "grenouille": [SOL, 1.1, 4.4, 3.6, 2.4, 0.85, 0.55, 0.24], "poisson": [POISSON, 0.45, 2.8, 0.0, 2.2, 1.6, 1.0, 0.0],
	"crabe": [SOL, 0.5, 2.7, 3.6, 2.3, 4.2, 1.0, 0.27], "lezard": [SOL, 1.5, 5.0, 3.8, 2.4, 2.6, 1.0, 0.24]}
const NUMEROS := {"lapin": 0, "oiseau": 1, "papillon": 2, "libellule": 3, "grenouille": 4, "poisson": 5, "crabe": 6, "lezard": 7}
## arène -> espèce -> [nombre, teintes]
const PEUPLES := {
	"clairiere": {"lapin": [3, ["d8a878", "b98a62", "fff4e4"]], "papillon": [10, ["ffd23a", "ff8a3a", "fff6e0", "7ad0ff"]], "oiseau": [5, ["7ab8ff", "ffcf5a", "ff9a7a"]], "libellule": [2, ["7affc8"]], "poisson": [6, ["ffffff"]], "grenouille": [2, ["a8e84a"]]},
	"automne": {"lapin": [4, ["c8794a", "a8623a", "e8b488"]], "oiseau": [6, ["ff8a5a", "c8a08a", "ffcf7a"]], "papillon": [7, ["ff8a2a", "ffc23a"]], "lezard": [2, ["d8a04a"]], "poisson": [5, ["ffd8b0"]]},
	"marais": {"grenouille": [5, ["6ae88a", "4ad8c8", "c88aff"]], "libellule": [7, ["6af0ff", "c88aff"]], "papillon": [8, ["8a9aff", "7affea"]], "poisson": [8, ["7af0ff", "d8a0ff"]], "luciole": [24, ["d8ff7a", "6ff2e0"]]},
	"givre": {"lapin": [5, ["ffffff", "f0f4ff", "d8e0f0"]], "oiseau": [6, ["ff8a7a", "8ac8ff", "ffffff"]], "papillon": [6, ["c8e8ff"]]},
	"chene": {"luciole": [24, ["ffe07a", "d8ff8a"]], "papillon": [8, ["b8a8ff", "ffe8b0"]], "lapin": [3, ["b0a0a8", "8a8098"]], "grenouille": [2, ["7ac87a"]], "poisson": [3, ["c8e0ff"]]},
	"verger": {"papillon": [13, ["ffb0d0", "ffffff", "ffd85a", "ff7ab0"]], "oiseau": [5, ["ffb0c0", "8ad0ff", "ffe08a"]], "lapin": [3, ["f0d0b0", "ffffff"]], "poisson": [6, ["ffffff", "ffc0b0"]], "libellule": [2, ["ffa0d8"]]},
	"ruines": {"lezard": [5, ["6ad87a", "4ac8b0", "d8d05a"]], "papillon": [9, ["3a9aff", "5affd8"]], "oiseau": [4, ["ff5a4a", "4ad86a", "ffc83a"]], "grenouille": [2, ["ffb03a", "5ad8ff"]], "luciole": [12, ["ffe89a"]], "poisson": [3, ["ffe0a0"]]},
	"canyon": {"lezard": [7, ["ff9a4a", "e8c878", "c86a4a"]], "oiseau": [4, ["d8a07a", "ffe0b0"]], "papillon": [6, ["ffe05a", "ff9a5a"]], "lapin": [3, ["e0b080"]], "poisson": [2, ["ffd0a0"]]},
	"cendres": {"lezard": [6, ["ff5a2a", "ff8a3a", "6a5a68"]], "oiseau": [4, ["5a5468", "7a7080"]], "papillon": [8, ["ff7a2a", "ffc04a"]], "luciole": [20, ["ff9a3a", "ff6a2a"]]},
	"lagon": {"crabe": [6, ["ff8a6a", "ffa84a", "ff6a7a"]], "oiseau": [4, ["ffffff", "e8f0ff"]], "poisson": [9, ["ffffff", "ffe04a", "5ad8ff"]], "papillon": [7, ["ffd84a", "ff9ac8"]], "lezard": [2, ["7ae0a0"]]}}
const DEFAUT := {"papillon": [6, ["ffd23a", "ff9a7a", "fff6e0"]], "oiseau": [4, ["7ab8ff", "ffcf5a"]], "lapin": [2, ["d8a878", "fff4e4"]]}
const LUEURS := {"marais": 0.30, "chene": 0.18, "cendres": 0.22}

class Bete:
	var p := Vector3.ZERO
	var cap := 0.0
	var but := Vector3.ZERO
	var dep := Vector3.ZERO
	var etat := CALME
	var t := 0.0          # temps restant dans l'état
	var ph := 0.0         # cycle de marche ou de battement
	var m := 0.0          # allure montrée
	var pose := 0.0
	var pose_but := 0.0
	var reg := 0.0
	var reg_but := 0.0
	var e := 1.0          # taille montrée (0 = cachée)
	var e_but := 1.0
	var g := 1.0          # taille propre
	var menace := Vector3.INF
	var delai := -1.0     # réaction en attente
	var u := 0.0          # avancement d'un vol
	var d := 1.0          # durée d'un vol
	var haut := 0.0
	var terrier := false  # la fuite mène à une cachette
	var h := 0.0

class Groupe:
	var nom := ""
	var genre := SOL
	var f: Array
	var betes: Array[Bete] = []
	var mm: MultiMesh
	var buf := PackedFloat32Array()
	var refuges := PackedVector3Array()

var zone := Rect2(-10, -5.5, 20, 11)
var calme := false       ## vrai : personne ne les effraie (accueil)

var _a: Arene
var _groupes: Array[Groupe] = []
var _ombres: MultiMesh
var _obuf := PackedFloat32Array()
var _luc: MultiMesh
var _lbuf := PackedFloat32Array()
var _lbase := PackedVector3Array()
var _lpos := PackedVector3Array()
var _k := 0
var _permis := 1
var _t := 0.0
var _libres := PackedVector3Array()
var _herbes := PackedVector3Array()
var _rives := PackedVector3Array()
var _eaux := PackedVector3Array()
var _murs := PackedVector3Array()
var _gens := PackedVector3Array()

static func creer(id_arene: String, arene: Arene) -> Faune:
	var f := Faune.new()
	f.name = "Faune"
	f._a = arene
	if arene: f.zone = Rect2(-arene.taille * 0.5, arene.taille)
	f._reperer()
	f._peupler(PEUPLES.get(id_arene, DEFAUT), LUEURS.get(id_arene, 0.0))
	return f

# ---------------------------------------------------------------- mise en place
func _reperer() -> void:
	var y := zone.position.y + 0.7
	while y < zone.end.y - 0.5:
		var x := zone.position.x + 0.7
		while x < zone.end.x - 0.5:
			var q := Vector2(x + randf_range(-0.35, 0.35), y + randf_range(-0.35, 0.35))
			var v := Vector3(q.x, 0, q.y)
			if _a:
				var m := _a.mur(q)
				var o := _a.eau(q)
				if o < -0.45: _eaux.append(v)
				elif o > 0.35 and m > 0.45:
					if _a.herbe(q): _herbes.append(v)
					else: _libres.append(v)
					if o < 1.5: _rives.append(v)
				elif m > -0.4 and m < -0.12 and o > 0.6 and absf(q.x) < zone.end.x - 0.9 and absf(q.y) < zone.end.y - 0.9: _murs.append(v)
			else: _libres.append(v)
			x += 0.8
		y += 0.8
	if _libres.is_empty(): _libres.append(Vector3.ZERO)

func _peupler(peuple: Dictionary, lueur: float) -> void:
	var ch := D + "faune.glb"
	var mailles := {}
	if ResourceLoader.exists(ch):
		var s: Node = (load(ch) as PackedScene).instantiate()
		for c in s.find_children("*", "MeshInstance3D", true, false): mailles[String(c.name)] = c.mesh
		s.free()
	var n := 0
	for nom in peuple:
		if nom == "luciole":
			_allumer(peuple[nom])
			continue
		if not mailles.has(nom) or (nom == "poisson" and _eaux.is_empty()): continue
		var g := Groupe.new()
		g.nom = nom
		g.f = ESPECES[nom]
		g.genre = g.f[0]
		match nom:
			"lapin": g.refuges = _herbes if _herbes.size() > 3 else _murs
			"grenouille": g.refuges = _eaux if _eaux.size() > 1 else _herbes
			"lezard": g.refuges = _murs if _murs.size() > 3 else _herbes
		var nb: int = peuple[nom][0]
		if nom == "poisson": nb = clampi(_eaux.size() / 3, 1, nb)   # pas de bousculade dans une flaque
		var mat := ShaderMaterial.new()
		mat.shader = load(D + "faune.gdshader")
		mat.set_shader_parameter("espece", NUMEROS[nom])
		mat.set_shader_parameter("lueur", lueur if nom in ["papillon", "libellule", "poisson", "lezard"] else lueur * 0.3)
		g.mm = _semer(mailles[nom], mat, nb)
		g.buf.resize(nb * 20)
		for i in nb:
			var b := Bete.new()
			b.g = randf_range(0.88, 1.14)
			b.ph = randf()
			b.cap = randf() * TAU
			b.t = randf_range(0.3, 3.5)
			b.p = _place(g)
			b.h = randf_range(0.8, 1.3)
			b.but = b.p
			b.dep = b.p
			if g.genre == PAPILLON or g.genre == LIBELLULE:
				b.p.y = b.h
				b.haut = b.h
				b.m = 1.0
				b.but = _ailleurs(b.p, 5.0)
				b.etat = VOLE
			elif g.genre == POISSON: b.p.y = -0.165
			g.betes.append(b)
			var c := Color(peuple[nom][1][i % peuple[nom][1].size()])
			var j := i * 20 + 12
			g.buf[j] = c.r
			g.buf[j + 1] = c.g
			g.buf[j + 2] = c.b
			g.buf[j + 3] = 1.0
			_ecrire(g, i, b)
		n += nb
		_groupes.append(g)
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * 2.0
	var mo := ShaderMaterial.new()
	mo.shader = load(D + "faune_ombre.gdshader")
	_ombres = _semer(q, mo, maxi(n, 1))
	_obuf.resize(maxi(n, 1) * 20)
	_ombrer()

func _semer(m: Mesh, mat: Material, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = m
	mm.instance_count = n
	mm.custom_aabb = AABB(Vector3(zone.position.x - 8, -1, zone.position.y - 8), Vector3(zone.size.x + 16, 9, zone.size.y + 16))
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm
	o.material_override = mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
	return mm

func _allumer(l: Array) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = load(D + "luciole.gdshader")
	_luc = _semer(q, m, l[0])
	_lbuf.resize(l[0] * 20)
	for i in l[0]:
		var p := _herbes[randi() % _herbes.size()] if _herbes.size() > 4 and randf() < 0.6 else _libres[randi() % _libres.size()]
		p.y = randf_range(0.7, 1.7)
		_lbase.append(p)
		_lpos.append(p)
		var c := Color(l[1][i % l[1].size()]).srgb_to_linear()
		_lbuf[i * 20 + 12] = c.r
		_lbuf[i * 20 + 13] = c.g
		_lbuf[i * 20 + 14] = c.b
		_lbuf[i * 20 + 15] = 1.0

func _place(g: Groupe) -> Vector3:
	var l := _libres
	if g.genre == POISSON: l = _eaux
	elif g.nom in ["grenouille", "crabe"] and _rives.size() > 4: l = _rives
	var r := l[randi() % l.size()]
	var mieux := -1.0
	for k in 5:   # loin des gens et des siens
		var q := l[randi() % l.size()]
		var d := minf(_proche(q), 60.0)
		for b in g.betes: d = minf(d, 1.5 * (Vector2(q.x - b.p.x, q.z - b.p.z).length_squared() + 4.0))
		if d > mieux:
			mieux = d
			r = q
	return r

func _proche(p: Vector3) -> float:
	var d := 1e9
	for q in _gens: d = minf(d, Vector2(q.x - p.x, q.z - p.z).length_squared())
	return d

func _libre(p: Vector3, q: Vector3, fin_libre := true) -> bool:
	if not zone.grow(-0.4).has_point(Vector2(q.x, q.z)): return false
	if _a == null: return true
	var n := maxi(1, ceili(p.distance_to(q) / 0.75))
	for i in range(1, n + (1 if fin_libre else 0)):
		var r := p.lerp(q, float(i) / n)
		var v := Vector2(r.x, r.z)
		if _a.mur(v) < 0.28 or _a.eau(v) < 0.22: return false
	return true

func _ailleurs(p: Vector3, portee: float) -> Vector3:
	for k in 4:
		var q := _libres[randi() % _libres.size()]
		if Vector2(q.x - p.x, q.z - p.z).length() < portee: return Vector3(q.x, randf_range(0.7, 1.5), q.z)
	var a := randf() * TAU
	var z := zone.grow(-1.0)
	return Vector3(clampf(p.x + cos(a) * portee * 0.5, z.position.x, z.end.x), randf_range(0.7, 1.5), clampf(p.z + sin(a) * portee * 0.5, z.position.y, z.end.y))

# ---------------------------------------------------------------- à chaque image
## gens : positions de tous les acteurs.
func bouge(dt: float, gens: PackedVector3Array) -> void:
	dt = minf(dt, 0.05)
	_t += dt
	_k = (_k + 1) % 5
	_gens = gens
	_permis = 1   # une seule recherche de chemin par image, les autres attendent la suivante
	var n := 0
	for g in _groupes:
		var alerte: float = g.f[3]
		var peur: float = g.f[4]
		var i := 0
		for b in g.betes:
			if (n + _k) % 5 == 0 and b.delai < 0.0 and b.etat != CACHE and b.etat != FUITE and not calme:
				for q in gens:
					var x := q.x - b.p.x
					var z := q.z - b.p.z
					var d := x * x + z * z
					if d < peur * peur:
						b.menace = q
						b.delai = randf_range(0.0, 0.12)
						break
					elif d < alerte * alerte and b.etat <= VA:
						_alerter(b, q)
						break
			if b.delai >= 0.0:
				b.delai -= dt
				if b.delai < 0.0:
					if _permis > 0: _fuir(g, b)
					else: b.delai = 0.0
			match g.genre:
				SOL: _au_sol(g, b, dt)
				OISEAU: _oiseau(g, b, dt)
				PAPILLON: _papillon(g, b, dt)
				LIBELLULE: _libellule(b, dt)
				POISSON: _poisson(g, b, dt)
			_ecrire(g, i, b)
			i += 1
			n += 1
		g.mm.buffer = g.buf
	if n > 0: _ombrer()
	if _luc: _lucioles(dt)

## Un tir, un choc : les bêtes à moins de 3,5 m (× force) détalent, celles un peu plus loin dressent l'oreille.
func bruit(p: Vector3, force: float) -> void:
	if calme: return
	var r := 3.5 * force
	r *= r
	for g in _groupes:
		for b in g.betes:
			if b.etat == CACHE or b.etat == FUITE or b.delai >= 0.0: continue
			var x := p.x - b.p.x
			var z := p.z - b.p.z
			var d := x * x + z * z
			if d < r:
				b.menace = p
				b.delai = randf_range(0.02, 0.22)
			elif d < r * 3.0 and b.etat <= VA and g.f[3] > 0.0: _alerter(b, p)

func _alerter(b: Bete, q: Vector3) -> void:
	b.etat = ALERTE
	b.t = randf_range(0.5, 1.2)
	b.pose_but = -1.0
	b.menace = q
	b.reg_but = clampf(angle_difference(b.cap, atan2(q.x - b.p.x, q.z - b.p.z)), -0.9, 0.9)

func _ecrire(g: Groupe, i: int, b: Bete) -> void:
	var o := i * 20
	var e := b.e * b.g
	var c := cos(b.cap) * e
	var s := sin(b.cap) * e
	var t := g.buf
	t[o] = c
	t[o + 2] = s
	t[o + 3] = b.p.x
	t[o + 5] = e
	t[o + 7] = b.p.y
	t[o + 8] = -s
	t[o + 10] = c
	t[o + 11] = b.p.z
	t[o + 16] = b.ph
	t[o + 17] = b.m
	t[o + 18] = b.pose
	t[o + 19] = b.reg
	g.buf = t

func _ombrer() -> void:
	var o := 0
	var t := _obuf
	_obuf = PackedFloat32Array()
	for g in _groupes:
		var r: float = g.f[7]
		for b in g.betes:
			var h := maxf(b.p.y, 0.0)
			var e := r * b.e * b.g * (1.0 + h * 0.12)
			t[o] = e
			t[o + 3] = b.p.x
			t[o + 5] = e
			t[o + 7] = 0.035
			t[o + 10] = e
			t[o + 11] = b.p.z
			t[o + 15] = 0.42 * clampf(1.0 + minf(b.p.y, 0.0) * 5.0, 0.0, 1.0) * maxf(0.0, 1.0 - h * 0.17)   # sous terre ou sous l'eau : plus d'ombre
			o += 20
	_obuf = t
	_ombres.buffer = _obuf

# ---------------------------------------------------------------- au sol : lapin, grenouille, crabe, lézard
func _au_sol(g: Groupe, b: Bete, dt: float) -> void:
	b.e = move_toward(b.e, b.e_but, dt * 6.0)
	b.pose = lerpf(b.pose, b.pose_but, minf(1.0, dt * 7.0))
	b.reg = lerpf(b.reg, b.reg_but, minf(1.0, dt * 8.0))
	if b.etat == VA or b.etat == FUITE:
		var air: float = g.f[6]
		var v: float = g.f[2] if b.etat == FUITE else g.f[1]
		b.ph += dt * v * g.f[5] / (1.0 if b.etat == VA else 1.7)
		if b.ph >= 1.0:
			b.ph -= 1.0
		var x := b.but.x - b.p.x
		var z := b.but.z - b.p.z
		var d := sqrt(x * x + z * z)
		var pas := v * dt * (0.0 if b.ph > air else 1.0 / air)
		b.m = minf(1.0, b.m + dt * 9.0)
		if d <= pas + 0.03:
			_arriver(g, b)
			return
		b.p.x += x / d * pas
		b.p.z += z / d * pas
		var cap := atan2(x, z)
		if g.nom == "crabe": cap += PI * 0.5 if angle_difference(b.cap, cap + PI * 0.5) > -PI * 0.5 and angle_difference(b.cap, cap + PI * 0.5) < PI * 0.5 else -PI * 0.5
		b.cap = lerp_angle(b.cap, cap, minf(1.0, dt * (14.0 if b.etat == FUITE else 7.0)))
		if b.terrier and d < 0.5 and b.etat == FUITE:
			b.e_but = 0.0
			if g.nom == "grenouille": b.p.y = -0.35 * (0.5 - d) * 2.0
		return
	b.m = maxf(0.0, b.m - dt * 7.0)
	b.t -= dt
	if b.t > 0.0:
		if b.etat == CACHE and g.nom == "crabe": b.p.y = maxf(b.p.y - dt * 0.9, -0.34)
		return
	if b.etat != ALERTE:
		if _permis <= 0:
			b.t = 0.02
			return
		_permis -= 1
	match b.etat:
		ALERTE:
			b.etat = CALME
			b.t = randf_range(0.4, 1.4)
			b.pose_but = 0.0
			b.reg_but = 0.0
		CACHE:
			if _proche(b.p) < 30.0:
				b.t = randf_range(1.0, 3.0)
				return
			# ressort d'un autre endroit, et s'en éloigne tranquillement
			if g.refuges.size() > 0 and g.nom != "crabe":
				var r := g.refuges[randi() % g.refuges.size()]
				if _proche(r) > 30.0: b.p = Vector3(r.x, 0, r.z)
			b.p.y = 0.0
			b.e_but = 1.0
			b.terrier = false
			b.etat = CALME
			b.t = 0.3
			var l := _rives if g.nom == "grenouille" and _rives.size() > 0 else _libres
			var meilleur := 1e9
			for k in 10:
				var q := l[randi() % l.size()]
				var d := q.distance_squared_to(b.p)
				if d < meilleur and d > 0.6:
					meilleur = d
					b.but = q
			b.etat = VA
		_:
			if randf() < 0.55:
				for k in 2:
					var a := b.cap + randf_range(-1.6, 1.6)
					var l := randf_range(0.7, 2.6)
					var q := b.p + Vector3(sin(a) * l, 0, cos(a) * l)
					if _libre(b.p, q):
						b.but = q
						b.etat = VA
						b.ph = 0.0
						b.pose_but = 0.0
						b.reg_but = 0.0
						return
			b.etat = CALME
			b.t = randf_range(0.8, 3.6)
			var r := randf()
			b.pose_but = 1.0 if r < 0.55 else (0.0 if r < 0.8 else -0.7)
			b.reg_but = 0.0 if b.pose_but > 0.5 else randf_range(-0.8, 0.8)

func _arriver(g: Groupe, b: Bete) -> void:
	if b.etat == FUITE:
		if b.terrier:
			b.etat = CACHE
			b.e_but = 0.0
			b.t = randf_range(6.0, 14.0)
			return
		if g.nom == "crabe":   # s'enfouit
			b.etat = CACHE
			b.e_but = 1.0
			b.t = randf_range(5.0, 10.0)
			return
		if _proche(b.p) < 20.0:
			_fuir(g, b)
			return
	b.etat = CALME
	b.t = randf_range(0.6, 2.2)
	b.pose_but = 1.0 if randf() < 0.5 else 0.0

func _fuir(g: Groupe, b: Bete) -> void:
	_permis -= 1
	envol.emit(g.nom, b.p)
	b.pose_but = 0.0
	b.reg_but = 0.0
	var fx := b.p.x - b.menace.x
	var fz := b.p.z - b.menace.z
	var l := maxf(sqrt(fx * fx + fz * fz), 0.01)
	var a := atan2(fx / l, fz / l)
	match g.genre:
		SOL:
			b.etat = FUITE
			b.ph = 0.0
			b.terrier = false
			var mieux := 1e9
			var choix := Vector3.INF
			for k in mini(8, g.refuges.size()):
				var q := g.refuges[randi() % g.refuges.size()]
				var x := q.x - b.p.x
				var z := q.z - b.p.z
				var d := sqrt(x * x + z * z)
				var n := d * (1.0 + 1.4 * maxf(0.0, -(x * fx + z * fz) / (maxf(d, 0.01) * l)))
				if d < 8.0 and n < mieux:
					mieux = n
					choix = q
			if choix != Vector3.INF and _libre(b.p, choix, false):
				b.but = choix
				b.terrier = true
				return
			for k in 4:
				var c := a + (0.6 * ((k + 1) / 2)) * (1.0 if k % 2 == 0 else -1.0) + randf_range(-0.15, 0.15)
				var q := b.p + Vector3(sin(c), 0, cos(c)) * randf_range(1.8, 2.8)
				if _libre(b.p, q):
					b.but = q
					return
			b.but = b.p + Vector3(sin(a), 0, cos(a)) * 0.4
			if not _libre(b.p, b.but): b.but = b.p
		OISEAU:
			a += randf_range(-0.7, 0.7)
			b.etat = FUITE
			b.dep = b.p
			b.but = b.p + Vector3(sin(a) * 11.0, 6.5, cos(a) * 11.0)
			b.u = 0.0
			b.d = randf_range(1.5, 2.0)
			b.cap = a
		PAPILLON, LIBELLULE:
			b.etat = FUITE
			b.but = b.p + Vector3(sin(a) * 4.0, 0, cos(a) * 4.0)
			b.but.y = randf_range(1.8, 2.8)
			b.t = randf_range(0.9, 1.4)
			b.dep = b.p
			b.u = 0.0
			b.d = 0.55
		POISSON:
			b.etat = FUITE
			b.t = randf_range(3.0, 7.0)
			b.cap = lerp_angle(b.cap, a, 0.7)

# ---------------------------------------------------------------- oiseau : sautille, picore, s'envole, revient se poser
func _oiseau(g: Groupe, b: Bete, dt: float) -> void:
	match b.etat:
		FUITE, VOLE:
			b.u += dt / b.d
			var u := minf(b.u, 1.0)
			var y0 := b.p.y
			b.m = minf(1.0, b.m + dt * 8.0) if b.etat == FUITE or u < 0.86 else maxf(0.0, b.m - dt * 5.0)
			if b.etat == FUITE:
				var k := u * (0.45 + 0.55 * u)
				b.p = b.dep.lerp(b.but, k)
				b.p.y = b.but.y * sin(minf(u * 1.35, 1.0) * PI * 0.5)
				b.ph = fmod(b.ph + dt * (6.5 - 1.5 * u), 1.0)
			else:
				var k := 1.0 - (1.0 - u) * (1.0 - u)
				b.p = b.dep.lerp(b.but, k)
				b.p.y = b.dep.y * pow(1.0 - u, 1.6)
				b.ph = fmod(b.ph + dt * (2.0 + 5.0 * u), 1.0)   # plane, puis freine à grands coups d'ailes
			b.pose = lerpf(b.pose, clampf((y0 - b.p.y) / maxf(dt, 0.001) * 0.10, -0.7, 0.5), minf(1.0, dt * 8.0))
			if u >= 1.0:
				b.pose_but = 0.0
				if b.etat == FUITE:
					b.etat = CACHE
					b.e = 0.0
					b.t = randf_range(5.0, 12.0)
				else:
					b.p.y = 0.0
					b.m = 0.0
					b.etat = CALME
					b.t = randf_range(0.5, 1.5)
		CACHE:
			b.t -= dt
			if b.t > 0.0: return
			var q := _place(g)
			if _proche(q) < 25.0:
				b.t = 2.0
				return
			var a := randf() * TAU
			b.but = q
			b.dep = q + Vector3(sin(a) * 10.0, 6.0, cos(a) * 10.0)
			b.p = b.dep
			b.cap = a + PI
			b.e = 1.0
			b.m = 1.0
			b.u = 0.0
			b.d = randf_range(2.0, 2.6)
			b.etat = VOLE
		VA:
			b.u += dt * 3.4
			b.m = 0.0
			var u := fmod(b.u, 1.0)
			b.p.y = 0.10 * maxf(0.0, sin(minf(u / 0.6, 1.0) * PI))
			var x := b.but.x - b.p.x
			var z := b.but.z - b.p.z
			var d := sqrt(x * x + z * z)
			b.cap = lerp_angle(b.cap, atan2(x, z), minf(1.0, dt * 12.0))
			if u < 0.6 and d > 0.02:
				var pas := minf(d, 1.7 * dt)
				b.p.x += x / d * pas
				b.p.z += z / d * pas
			elif d <= 0.03:
				b.p.y = 0.0
				b.etat = CALME
				b.t = randf_range(0.3, 1.2)
			b.pose = lerpf(b.pose, 0.0, minf(1.0, dt * 14.0))
		_:
			b.t -= dt
			b.m = 0.0
			b.pose = lerpf(b.pose, b.pose_but, minf(1.0, dt * 22.0))
			b.reg = lerpf(b.reg, b.reg_but, minf(1.0, dt * 20.0))
			if b.t > 0.0: return
			var r := randf()
			b.reg_but = 0.0
			if r < 0.5:       # coup de bec, relève, coup de bec
				b.pose_but = 0.9 if b.pose_but < 0.4 else 0.0
				b.t = randf_range(0.10, 0.28)
			elif r < 0.72:    # tourne la tête d'un coup
				b.pose_but = -0.12
				b.reg_but = randf_range(-1.1, 1.1)
				b.t = randf_range(0.4, 1.3)
			else:
				var a := b.cap + randf_range(-1.8, 1.8)
				var q := b.p + Vector3(sin(a), 0, cos(a)) * randf_range(0.3, 1.2)
				b.pose_but = 0.0
				b.t = 0.4
				if _libre(b.p, q):
					b.but = q
					b.u = 0.0
					b.etat = VA

# ---------------------------------------------------------------- papillon : vol brouillon, pauses ailes jointes
func _papillon(_g: Groupe, b: Bete, dt: float) -> void:
	if b.etat == POSE:
		b.t -= dt
		b.m = maxf(0.0, b.m - dt * 4.0)
		b.p.y = lerpf(b.p.y, b.haut, minf(1.0, dt * 6.0))
		if b.t <= 0.0:
			b.etat = VOLE
			b.but = _ailleurs(b.p, 6.0)
		return
	var x := b.but.x - b.p.x
	var z := b.but.z - b.p.z
	var d := sqrt(x * x + z * z)
	var fuit := b.etat == FUITE
	b.m = minf(1.0, b.m + dt * 6.0)
	b.ph = fmod(b.ph + dt * (8.0 if fuit else 4.6 + 1.6 * sin(_t * 2.3 + b.h * 40.0)), 1.0)
	var cap := atan2(x, z) + sin(_t * 3.1 + b.h * 60.0) * 0.9
	b.cap = lerp_angle(b.cap, cap, minf(1.0, dt * (9.0 if fuit else 3.6)))
	var v := 4.2 if fuit else 0.95
	b.p.x += sin(b.cap) * v * dt
	b.p.z += cos(b.cap) * v * dt
	b.p.y = lerpf(b.p.y, b.but.y + 0.22 * sin(_t * 4.3 + b.h * 30.0), minf(1.0, dt * (4.0 if fuit else 1.8)))
	if fuit:
		b.t -= dt
		if b.t <= 0.0: b.etat = VOLE
	elif d < 0.5:
		if randf() < 0.45 and (_a == null or _a.eau(Vector2(b.p.x, b.p.z)) > 0.1):
			b.etat = POSE
			b.t = randf_range(1.8, 5.0)
			b.haut = 0.42 if _a and _a.herbe(Vector2(b.p.x, b.p.z)) else 0.05
		else: b.but = _ailleurs(b.p, 6.0)

# ---------------------------------------------------------------- libellule : vol sur place, traits soudains
func _libellule(b: Bete, dt: float) -> void:
	if b.u < 1.0 and (b.etat == FUITE or b.etat == VA):
		b.u = minf(1.0, b.u + dt / b.d)
		var k := b.u * b.u * (3.0 - 2.0 * b.u)
		b.p = b.dep.lerp(b.but, k)
		b.m = sin(b.u * PI)
		return
	if b.etat != VOLE:
		b.etat = VOLE
		b.t = randf_range(0.5, 2.4)
		b.haut = b.p.y
	b.m = 0.0
	b.p.y = b.haut + 0.05 * sin(_t * 3.0 + b.h * 20.0)
	b.t -= dt
	if b.t > 0.0: return
	b.dep = b.p
	b.but = _ailleurs(b.p, 5.0)
	if _eaux.size() > 0 and randf() < 0.65:
		var q := _eaux[randi() % _eaux.size()]
		if q.distance_to(b.p) < 9.0: b.but = Vector3(q.x, randf_range(0.5, 1.0), q.z)
	b.cap = atan2(b.but.x - b.p.x, b.but.z - b.p.z)
	b.u = 0.0
	b.d = maxf(0.22, b.dep.distance_to(b.but) / 6.5)
	b.etat = VA

# ---------------------------------------------------------------- poisson : dos à fleur d'eau, plonge quand on s'approche
func _poisson(_g: Groupe, b: Bete, dt: float) -> void:
	var fuit := b.etat == FUITE
	var v := 0.45
	if fuit:
		b.t -= dt
		v = 2.6 if b.p.y > -0.34 else 0.5
		b.p.y = maxf(b.p.y - dt * 0.5, -0.36)
		if b.t <= 0.0 and _proche(b.p) > 9.0: b.etat = CALME
	else: b.p.y = minf(b.p.y + dt * 0.12, -0.165)
	b.m = lerpf(b.m, 1.0 if fuit else 0.25, minf(1.0, dt * 6.0))
	b.ph = fmod(b.ph + dt * (3.4 if fuit else 1.0), 1.0)
	if (b.but.x - b.p.x) * (b.but.x - b.p.x) + (b.but.z - b.p.z) * (b.but.z - b.p.z) < 0.12 or b.u <= 0.0:
		b.u = randf_range(2.0, 5.0)
		for k in 3:
			var q := _eaux[randi() % _eaux.size()]
			if q.distance_to(b.p) < 3.5 and _dans_l_eau(b.p, q):
				b.but = q
				break
	b.u -= dt
	b.cap = lerp_angle(b.cap, atan2(b.but.x - b.p.x, b.but.z - b.p.z), minf(1.0, dt * 2.4))
	var x := b.p.x + sin(b.cap) * v * dt
	var z := b.p.z + cos(b.cap) * v * dt
	if _a.eau(Vector2(x + sin(b.cap) * 0.28, z + cos(b.cap) * 0.28)) < -0.12:
		b.p.x = x
		b.p.z = z
	else: b.cap += dt * 3.5

func _dans_l_eau(p: Vector3, q: Vector3) -> bool:
	for i in 4:
		var r := p.lerp(q, (i + 1) * 0.25)
		if _a.eau(Vector2(r.x, r.z)) > -0.25: return false
	return true

# ---------------------------------------------------------------- lucioles : dérivent, s'écartent des gens
func _lucioles(dt: float) -> void:
	var l := _lbuf
	_lbuf = PackedFloat32Array()
	for i in _lbase.size():
		var b := _lbase[i]
		var a := _t * 0.35 + i * 2.4
		var but := b + Vector3(sin(a) * 1.3 + sin(a * 2.7) * 0.4, 0.3 * sin(a * 1.9), cos(a * 0.8) * 1.2)
		if (i + _k) % 5 == 0 and not calme:
			for q in _gens:
				var x := but.x - q.x
				var z := but.z - q.z
				var d := x * x + z * z
				if d < 4.0:
					d = maxf(sqrt(d), 0.1)
					_lpos[i] += Vector3(x / d, 0.35, z / d) * (2.0 - d) * 0.35
		_lpos[i] = _lpos[i].lerp(but, minf(1.0, dt * 1.6))
		var p := _lpos[i]
		var o := i * 20
		var f := 0.34 + 0.14 * sin(_t * 1.7 + i)
		l[o] = f
		l[o + 3] = p.x
		l[o + 5] = f
		l[o + 7] = p.y
		l[o + 10] = f
		l[o + 11] = p.z
		l[o + 16] = 0.12 + 0.88 * maxf(0.0, sin(_t * 1.5 + i * 1.9)) ** 1.5
	_lbuf = l
	_luc.buffer = _lbuf
