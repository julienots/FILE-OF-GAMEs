extends Node3D
## Chapitre 8, fin : les galaxies, la dernière étoile, l'oeil, l'oeuf.
## Départ en (0, 0, 0). Vingt galaxies entre 230 et 900 ; l'oeil, rayon 1500, est centré en (-20, 400, -2400) face à +Z ; l'oeuf, haut de 13, est centré en (0, 2, 0).
const A := preload("res://cosmos/atelier.gd")
const R_OEIL := 1500.0
const AMPLE := 1.4                    # la boîte dépasse le disque visible : « rayon » est ce qu'on voit
const CADRE := Vector2(3.4, 2.1)       # demi-taille de la carte de l'oeil, en rayons
const OEUF := Vector3(4.9, 6.5, 4.9)
## nom, carte, rayon, genre (1 disque, 0 elliptique), grosseur du bulbe, force du bulbe, force, teinte
const VRAIES := [["Le Moulinet", "a", 125.0, 1, .13, .8, 1.15, Color(.95, 1.0, 1.12)], ["Le Tourbillon", "b", 105.0, 1, .15, 1.0, 1.0, Color(1, 1, 1)], ["La Barre", "c", 118.0, 1, .17, 1.0, 1.15, Color(1, 1, 1.05)], ["Le Moulinet austral", "d", 98.0, 1, .15, .9, .85, Color(1, .98, 1)], ["Le Fantôme", "e", 92.0, 1, .13, .8, .8, Color(1, 1, 1.05)],
	["Le Chapeau", "a", 96.0, 1, .42, 2.0, .55, Color(1.2, .95, .75)], ["La Vieille", "a", 84.0, 0, .3, .75, 1.0, Color(1, .8, .6)], ["Le Fuseau", "d", 110.0, 1, .20, 1.0, .7, Color(1.1, .95, .8)], ["La Bleue", "e", 70.0, 1, .09, .5, 1.1, Color(.7, .9, 1.35)], ["L’Aiguille", "b", 112.0, 1, .14, .9, .8, Color(1, .95, .9)]]
const NOMS := ["La Dentelle", "Le Lait", "La Cendrée", "Le Nid", "La Plume", "Le Grain", "La Traîne", "La Rousse", "Le Duvet", "La Lointaine"]
const PENTES := [.62, .95, .55, .80, .40, 1.45, .7, 1.36, .9, 1.50]
const TOURS := [.5, -.6, .9, 2.4, .0, .35, .0, -.8, 1.7, .7]
var pret := false
var progres := 0.0
var bouche: Callable
var cible: Node3D
var galaxies: Array[Dictionary] = []   # {nom, noeud, rayon, avale, t}
var derniere: Node3D
var oeuf: Node3D
var iris: Node3D
var lumieres: A.Lumieres
var _temps := 0.0; var _e := 0.0; var _o := 0.0; var _n := 0.0; var _q := 2; var _dern := -1; var _plein := 0.0; var _clin := 0.0; var _reg := Vector2.ZERO; var _h := RandomNumberGenerator.new()
var _mc: ShaderMaterial; var _et: ShaderMaterial; var _mo: ShaderMaterial; var _mi: ShaderMaterial; var _md: ShaderMaterial; var _ml: ShaderMaterial; var _env: Environment; var _lu: MultiMesh; var _nlu: MultiMeshInstance3D; var _net: Node3D; var _lampe := OmniLight3D.new(); var _tiede := OmniLight3D.new()

func _ready() -> void:
	process_priority = 45; _h.seed = 11; var c := A.ciel(self); _env = c.env; _et = c.etoiles; _net = c.noeud; _mc = A.matiere("champ", {"champ": A.cube("champ"), "force": .30}); _env.sky.sky_material = _mc
	lumieres = A.Lumieres.new(); add_child(lumieres); lumieres.soleil.light_energy = 0.0; lumieres.contour.light_color = Color(.84, .90, 1.0); progres = .1; await get_tree().process_frame
	# --- Les galaxies : une boîte plate chacune, le volume est dans le nuanceur
	var boite := BoxMesh.new(); boite.size = Vector3(2, .62, 2); var bruit := A.tex("bruit_plan.webp"); var ou: Array[Vector3] = []; var ray: Array[float] = []
	for i in 20:
		var l: Array = VRAIES[i % 10]; var r: float = float(l[2]) * (1.0 if i < 10 else _h.randf_range(.55, .85)); var p := Vector3.ZERO
		for k in 200:
			# Les dix premières près de la route, les autres plus loin ; aucune ne se touche
			var a := _h.randf() * TAU; var d := _h.randf_range(250, 560) if i < 10 else _h.randf_range(480, 900); p = Vector3(cos(a) * d, _h.randf_range(-.34, .34) * d, sin(a) * d)
			if i == 0: p = Vector3(-60, 20, -330)
			elif i == 1: p = Vector3(235, -40, -480)
			var libre := p.length() > r + 90.0
			for j in ou.size(): libre = libre and p.distance_to(ou[j]) > (r + ray[j]) * 1.15
			if libre: break
		ou.append(p); ray.append(r); var tn: Color = l[7]
		var m := A.matiere("galaxie", {"carte": A.tex("gal_%s.webp" % l[1]), "bruit": bruit, "disque": float(l[3]), "gros": l[4], "force_bulbe": l[5], "force": l[6], "teinte": Vector3(tn.r, tn.g, tn.b), "bulbe": Vector3(1.0, _h.randf_range(.70, .82), _h.randf_range(.42, .58))})
		# Inclinaisons choisies pour la vue depuis le départ : de face, de trois quarts, de profil
		var v := -p.normalized(); var x := v.cross(Vector3.UP).normalized(); var inc: float = float(PENTES[i % 10]) + (_h.randf_range(-.25, .10) if i >= 10 else 0.0); var tour: float = float(TOURS[i % 10]) + (_h.randf() * TAU if i >= 10 else 0.0)
		var y := v.rotated(x, inc).rotated(v, tour).normalized(); var z := y.cross(x if absf(y.dot(x)) < .9 else Vector3.UP).normalized(); var b := Basis(y.cross(z), y, z) * Basis(Vector3.UP, _h.randf() * TAU)
		var g := A.pose(self, boite, m, "galaxie%d" % i); g.transform = Transform3D(b.scaled(Vector3.ONE * r * AMPLE), p); galaxies.append({"nom": l[0] if i < 10 else NOMS[i - 10], "noeud": g, "rayon": r, "avale": false, "t": 0.0, "depart": p, "base": b, "mat": m, "force": float(l[6]), "tour": 0.0, "vite": _h.randf_range(.006, .014), "retard": _h.randf()}); progres += .03
		if i % 5 == 4: await get_tree().process_frame
	# --- Poussière d'étoiles arrachée
	_ml = A.matiere("lueurs", {}, 3); _lu = A.essaim(self, QuadMesh.new(), _ml, 420); _nlu = get_child(get_child_count() - 1)
	for k in 420: var a := _h.randf() * TAU; var r := pow(_h.randf(), .7) * .95; _lu.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(cos(a) * r, _h.randfn(0, .5), sin(a) * r))); _lu.set_instance_custom_data(k, Color(_h.randf(), _h.randf(), 1.6 + 5.0 * pow(_h.randf(), 5.0), _h.randf()))
	# --- La dernière étoile
	_md = A.matiere("derniere", {}, 4); derniere = A.pose(self, QuadMesh.new(), _md, "derniere"); derniere.position = Vector3(0, 20, -500); (derniere as MeshInstance3D).custom_aabb = A.LOIN
	_lampe.light_color = Color(.86, .92, 1.0); _lampe.omni_range = 230.0; _lampe.omni_attenuation = 1.1; _lampe.shadow_enabled = false; _lampe.light_energy = 0.0; derniere.add_child(_lampe); progres = .8; await get_tree().process_frame
	# --- L'oeil et l'oeuf
	_mi = A.matiere("oeil", {"iris": A.tex("iris.webp"), "ecailles": A.tex("ecailles.webp"), "bruit": bruit, "champ": A.cube("champ"), "cadre": CADRE}, -6); iris = A.pose(self, QuadMesh.new(), _mi, "oeil"); iris.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(CADRE.x * 2.0 * R_OEIL, CADRE.y * 2.0 * R_OEIL, 1.0)), Vector3(-20, 400, -2400)); (iris as MeshInstance3D).custom_aabb = A.LOIN
	_mo = A.matiere("oeuf_monde", {"ga": A.tex("gal_a.webp"), "gb": A.tex("gal_b.webp"), "gc": A.tex("gal_c.webp"), "bruits": A.cube("bruits"), "craquelures": A.cube("craquelures"), "champ": A.cube("champ")}); oeuf = A.pose(self, _coquille(), _mo, "oeuf"); oeuf.position = Vector3(0, 2, 0); (oeuf as MeshInstance3D).custom_aabb = A.LOIN
	_tiede.light_color = Color(1.0, .40, .14); _tiede.omni_range = 60.0; _tiede.omni_attenuation = 1.2; _tiede.shadow_enabled = false; _tiede.light_energy = 0.0; _tiede.position = Vector3(0, -7.5, 0); oeuf.add_child(_tiede)
	# Tout est dessiné une fois avant de commencer : rien ne se compilera pendant le jeu
	_mi.set_shader_parameter("x", .01); _ml.set_shader_parameter("avale", .5); for k in 3: await get_tree().process_frame
	_ml.set_shader_parameter("avale", 0.0); derniere.visible = false; iris.visible = false; oeuf.visible = false; _nlu.visible = false; progres = 1.0; pret = true; eteint(_e); oeil(_o); naissance(_n)

static func _coquille(n := 72, m := 48) -> ArrayMesh:
	## Un vrai profil d'oeuf : gros bout en bas, pointe en haut.
	var a := []; a.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var no := PackedVector3Array(); var ix := PackedInt32Array()
	for j in m + 1:
		var t := PI * j / m; var y := cos(t); var k := 1.0 - .15 * y - .04 * y * y; var r := sin(t) * k; var dr := y * k + sin(t) * sin(t) * (.15 + .08 * y)
		for i in n + 1: var g := TAU * i / n; v.append(Vector3(cos(g) * r * OEUF.x, y * OEUF.y, sin(g) * r * OEUF.z)); no.append(Vector3(cos(g) * sin(t) * OEUF.y, dr * OEUF.x, sin(g) * sin(t) * OEUF.y).normalized() if j > 0 and j < m else Vector3(0, signf(y), 0))
	for j in m: for i in n: var k := j * (n + 1) + i; ix.append_array([k, k + n + 1, k + 1, k + 1, k + n + 1, k + n + 2])
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = no; a[Mesh.ARRAY_INDEX] = ix; var s := ArrayMesh.new(); s.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return s

func qualite(n: int) -> void:
	_q = clampi(n, 0, 3); for g in galaxies: g.mat.set_shader_parameter("pas", [7, 9, 13, 18][_q])
	if _lu: _lu.visible_instance_count = [140, 260, 420, 420][_q]
	if _et and is_inside_tree(): _et.set_shader_parameter("ecran", get_viewport().get_visible_rect().size.y * get_viewport().scaling_3d_scale)
func eclaire(n: Node3D) -> void: if lumieres: lumieres.sujet = n
func _gueule(d: Vector3) -> Vector3: return bouche.call() if bouche.is_valid() else d + Vector3(0, 0, 1)

## t de 0 (entière) à 1 (avalée) : elle s'enroule, s'étire vers la gueule, ses étoiles filent en spirale devant elle.
func avale(i: int, t: float) -> void:
	if i < 0 or i >= galaxies.size(): return
	var a := galaxies[i]; a.t = clampf(t, 0.0, 1.0); a.avale = t >= 1.0; a.noeud.visible = t < 1.0; _dern = i; _aspire(a)
func _aspire(a: Dictionary) -> void:
	var t: float = a.t; var p: Vector3 = a.depart; var b: Basis = (a.base as Basis) * Basis(Vector3.UP, a.tour); var r: float = a.rayon
	if t <= 0.0: a.noeud.transform = Transform3D(b.scaled(Vector3.ONE * r * AMPLE), p); a.mat.set_shader_parameter("torsion", 0.0); a.mat.set_shader_parameter("force", a.force)
	else:
		var g := _gueule(p); var d := g - p; var x := d.normalized() if d.length() > .01 else Vector3.UP; var large := lerpf(1.0, .03, smoothstep(.05, .95, t)); var k := (1.0 + 1.1 * smoothstep(0.0, .6, t)) * (1.0 - .97 * smoothstep(.6, 1.0, t)) - large
		var e := Basis(Vector3(large, 0, 0) + x * x.x * k, Vector3(0, large, 0) + x * x.y * k, Vector3(0, 0, large) + x * x.z * k); var n: Vector3 = b.y.normalized()
		a.noeud.transform = Transform3D(e * Basis(n, t * 2.2) * b.scaled(Vector3.ONE * r * AMPLE), p.lerp(g, pow(t, 2.4))); a.mat.set_shader_parameter("torsion", t * 1.6); a.mat.set_shader_parameter("force", a.force * (1.0 + .9 * t))
	if _dern >= 0 and galaxies[_dern] == a:
		_nlu.visible = t > 0.0 and t < 1.0
		if _nlu.visible: for u in [["avale", t], ["gueule", _gueule(p)], ["centre", p], ["rayon", r], ["axe", (a.base as Basis).y.normalized()]]: _ml.set_shader_parameter(u[0], u[1])

## Le noir gagne par vagues. Jusqu'à .9 les galaxies ne font que pâlir ; de .9 à 1 elles s'éteignent toutes, et il reste la dernière étoile.
func eteint(x: float) -> void:
	_e = clampf(x, 0.0, 1.0); if not pret: return
	_mc.set_shader_parameter("eteint", _e); _et.set_shader_parameter("eteint", _e); _net.visible = _e < 1.0
	for g in galaxies: var k := lerpf(.38 * smoothstep(.0, .9, _e), 1.0, smoothstep(.90 + .06 * g.retard, .94 + .06 * g.retard, _e)); g.mat.set_shader_parameter("eteint", k); g.noeud.visible = not g.avale and k < .999
	derniere.visible = _e > .6; _md.set_shader_parameter("force", smoothstep(.6, 1.0, _e)); _lumiere()
## 0 fermé et noir, 1 grand ouvert. La paupière d'écailles se devine avant de s'ouvrir.
func oeil(x: float) -> void:
	_o = clampf(x, 0.0, 1.0); if not pret: return
	iris.visible = _o > 0.0; _mi.set_shader_parameter("x", _o); if _o < 1.0: _plein = 0.0; _clin = 0.0; _mi.set_shader_parameter("clin", 0.0)
	_lumiere()
## 0 rien, .5 l'oeuf est pondu, opaque et pâle ; ensuite la coquille devient translucide et les galaxies s'y allument.
func naissance(x: float) -> void:
	_n = clampf(x, 0.0, 1.0); if not pret: return
	oeuf.visible = _n > 0.0; var s := smoothstep(0.0, .42, _n); oeuf.scale = Vector3.ONE * lerpf(.25, 1.0, s); oeuf.position = Vector3(0, lerpf(6.0, 2.0, s), 0); _mo.set_shader_parameter("x", _n); _lumiere()
func _lumiere() -> void:
	# Même dans le noir complet, un liseré blanc la détache ; l'oeil ouvert l'éclaire aussi
	lumieres.force = lerpf(2.8, 3.0, _e) + .5 * _o; lumieres.douce = lerpf(1.7, .75, _e) + .5 * _o; _env.ambient_light_energy = lerpf(.9, .35, _e)

func _process(dt: float) -> void:
	if not pret: return
	_temps += dt
	for a in galaxies: a.tour += dt * a.vite; if not a.avale and a.noeud.visible: _aspire(a)
	if derniere.visible: _lampe.light_energy = smoothstep(.6, 1.0, _e) * (3.0 + 1.2 * sin(_temps * 9.1) * sin(_temps * 3.7) + .5 * sin(_temps * 23.0))
	if _o > 0.0:
		# Il suit la poule, par petites saccades ; une fois grand ouvert, il cligne une seule fois
		var v := Vector2(.012 * sin(_temps * .31), .008 * sin(_temps * .43)) + Vector2(.02, -.055)
		if is_instance_valid(cible) and cible.is_inside_tree(): var c := cible.global_position; v += Vector2(clampf(c.x / 900.0, -.12, .12), clampf((c.y - 60.0) / 900.0, -.12, .12))
		if _reg.distance_to(v) > .008: _reg = _reg.lerp(v, 1.0 - exp(-dt * 14.0))
		if _o >= 1.0: _plein += dt; var k := _plein - 3.2; _clin = smoothstep(0.0, .16, k) * (1.0 - smoothstep(.26, .75, k)); _mi.set_shader_parameter("clin", _clin)
		_mi.set_shader_parameter("regard", _reg); _mi.set_shader_parameter("pupille", lerpf(.50, .36, smoothstep(.2, .9, _o)))
	if _n > 0.0:
		var q := fmod(_temps, 1.25); var c := exp(-pow((q - .12) * 11.0, 2.0)) + .6 * exp(-pow((q - .40) * 9.0, 2.0)); _mo.set_shader_parameter("coeur", c); _tiede.light_energy = smoothstep(.20, 1.0, _n) * (3.4 + 1.4 * c)
		var cam := get_viewport().get_camera_3d(); if cam: _mo.set_shader_parameter("cle", cam.global_basis * Vector3(-.75, .75, .25))
	lumieres.suit()
