class_name Arene extends Node3D
## Terrain de jeu : plan, collisions par champ de distance, arbres, source, décor vivant.

const EQUIPES := [Color("35a7ff"), Color("ff4d5a")]
const D := "res://decor/"
const R_ARBRE := 1.55
const R_SOURCE := 1.12
const RAYONS := [1.9, 3.3, 5.0, 7.0, 9.0]
const FEUILLAGES := [[Color("5fd6c4"), Color("17688c")], [Color("ff9a8c"), Color("a02c50")], [Color("c3df62"), Color("2f8052")]]
const BIOMES := {
	"clairiere": {soleil = Color(1.0, 0.94, 0.80), force = 0.98, angle = Vector3(-51, -40, 0), ambiance = Color(0.60, 0.72, 0.92), amb = 0.46, dehors = Color("4f6b3c"), mousse = Color("7fa03c"), seuil = 0.66, gazon = Color(0.9, 0.86, 0.86), brume = Color("9fc3a0"), air = "pollen"},
	"automne": {soleil = Color(1.0, 0.80, 0.55), force = 1.08, angle = Vector3(-42, -48, 0), ambiance = Color(0.62, 0.60, 0.86), amb = 0.5, dehors = Color("6e4a30"), mousse = Color("b98a38"), seuil = 0.72, gazon = Color(1.08, 1.0, 0.8), brume = Color("c98f63"), air = "feuilles"},
	"marais": {soleil = Color(0.80, 0.86, 1.0), force = 0.85, angle = Vector3(-54, -36, 0), ambiance = Color(0.60, 0.60, 0.88), amb = 0.68, dehors = Color("2a3a4c"), mousse = Color("4b9a86"), seuil = 0.6, gazon = Color(0.72, 1.0, 1.05), brume = Color("2c3b66"), air = "lucioles", creux = Color("1a2e5c"), bord = Color("2f9aa0"), ecume = Color("8ff5e4"), lueur = 0.32},
	"givre": {soleil = Color(1.0, 0.87, 0.80), force = 0.72, angle = Vector3(-44, -42, 0), ambiance = Color(0.60, 0.70, 1.0), amb = 0.42, dehors = Color("a9bad2"), mousse = Color("eef4ff"), seuil = 0.42, gazon = Color(1, 1, 1), brume = Color("c4d2ea"), air = "neige", creux = Color("6fa9cf"), bord = Color("b9e2ee"), gel = 1.0},
	"verger": {soleil = Color(1.0, 0.93, 0.84), force = 0.96, angle = Vector3(-49, -42, 0), ambiance = Color(0.72, 0.70, 0.94), amb = 0.48, dehors = Color("6d8f4a"), mousse = Color("9cc24a"), seuil = 0.70, gazon = Color(1.0, 0.98, 0.9), brume = Color("efc6d2"), air = "petales", creux = Color("2f8fb8"), bord = Color("7fd6d2")},
	"ruines": {soleil = Color(1.0, 0.90, 0.62), force = 1.02, angle = Vector3(-57, -32, 0), ambiance = Color(0.48, 0.72, 0.62), amb = 0.56, dehors = Color("24432f"), mousse = Color("7da63c"), seuil = 0.80, gazon = Color(0.92, 1.0, 0.84), brume = Color("6f9f72"), air = "rayons", creux = Color("1f6f6e"), bord = Color("5fc2a4"), ecume = Color("e8ffe4")},
	"canyon": {pres = 8.5, soleil = Color(1.0, 0.88, 0.70), force = 0.98, angle = Vector3(-36, -52, 0), ambiance = Color(0.68, 0.62, 0.90), amb = 0.50, dehors = Color("a5673f"), mousse = Color("d8a878"), seuil = 0.70, gazon = Color(1.05, 1.0, 0.8), brume = Color("e6b184"), air = "poussiere"},
	"cendres": {soleil = Color(1.0, 0.80, 0.68), force = 0.80, angle = Vector3(-47, -38, 0), ambiance = Color(0.70, 0.62, 0.78), amb = 0.58, dehors = Color("3b343f"), mousse = Color("a89ea6"), seuil = 0.62, gazon = Color(0.95, 1.05, 0.8), brume = Color("7d4644"), air = "braises", lave = 1.0},
	"lagon": {soleil = Color(1.0, 0.95, 0.84), force = 0.84, angle = Vector3(-55, -36, 0), ambiance = Color(0.62, 0.78, 1.0), amb = 0.50, dehors = Color("2392a4"), mousse = Color("dcc391"), seuil = 0.78, gazon = Color(1.0, 1.0, 0.88), brume = Color("aee0e8"), air = "embruns", creux = Color("1c8f9e"), bord = Color("72d8c0"), mer = true},
	"chene": {soleil = Color(0.80, 0.87, 1.0), force = 0.88, angle = Vector3(-55, -38, 0), ambiance = Color(0.54, 0.58, 0.88), amb = 0.66, dehors = Color("35503f"), mousse = Color("5f8a58"), seuil = 0.64, gazon = Color(0.88, 1.0, 0.95), brume = Color("2c4058"), air = "lucioles", creux = Color("1d3a5e"), bord = Color("3f8f9a"), lueur = 0.12},
}

var id := ""
var taille := Vector2(40, 22)
var arbres: Array[Vector3] = []
var source := Vector3.ZERO
var departs: Array = [[], []]
var cosses: Array[Vector3] = []
var entrees: Array[Vector3] = []
var ressorts: Array = []        ## {"de": Vector2, "vers": Vector2} : on saute par-dessus un mur
var terriers: Array = []        ## [Vector2, Vector2] : on entre d'un côté, on sort de l'autre
var solos: Array[Vector3] = []  ## 6 départs sur le pourtour, chacun pour soi

var _pas := 8
var _l := 320
var _h := 176
var _nu := PackedFloat32Array()   # murs seuls, sans arbres ni source
var _mur := PackedFloat32Array()  # murs, arbres et source présents
var _eau := PackedFloat32Array()
var _herbe := PackedByteArray()
var _d := {}
var _b := {}
var _grain: Texture2D
var _sol: ShaderMaterial
var _couche: Array[ShaderMaterial] = []   # herbes qui se couchent
var _trouees: Array[ShaderMaterial] = []  # feuillages percés autour des acteurs
var _plantes: Array = []                  # état des arbres
var _verdure := [Vector4(), Vector4()]
var _avec_source := true
var _avec_arbres := true
var _source: Node3D
var _halo_source: MeshInstance3D
var _seve: ShaderMaterial
var _elan := 0.0
var _gerbe: CPUParticles3D
var _lumiere: DirectionalLight3D
var _air: CPUParticles3D

static func creer(nom: String) -> Arene:
	var a := Arene.new()
	a.id = nom
	a.name = "Arene"
	a._lire()
	a._bati()
	return a

func _lire() -> void:
	_b = BIOMES[id]
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/arenes/%s.json" % id))
	taille = Vector2(d.taille[0], d.taille[1])
	_pas = int(d.pas)
	_l = int(taille.x) * _pas
	_h = int(taille.y) * _pas
	for p in d.arbres: arbres.append(_v(p))
	source = _v(d.source)
	for k in 2:
		departs[k] = []
		for p in d.departs[k]: departs[k].append(_v(p))
	for p in d.cosses: cosses.append(_v(p))
	for p in d.entrees: entrees.append(_v(p))
	for r in d.get("ressorts", []): ressorts.append({"de": Vector2(r.de[0], r.de[1]), "vers": Vector2(r.vers[0], r.vers[1])})
	for t in d.get("terriers", []): terriers.append([Vector2(t[0][0], t[0][1]), Vector2(t[1][0], t[1][1])])
	for p in d.get("solos", []): solos.append(_v(p))
	var o := FileAccess.get_file_as_bytes("res://data/arenes/%s_champ.bin" % id)
	var n := _l * _h
	_nu.resize(n)
	_eau.resize(n)
	for i in n:
		_nu[i] = (o[i] - 128) / 32.0
		_eau[i] = (o[n + i] - 128) / 32.0
	_herbe = o.slice(2 * n)
	_d = d
	_ronds()

## Murs + arbres et source encore présents.
func _ronds() -> void:
	_mur = _nu.duplicate()
	if _avec_arbres:
		for a in arbres: _rond(a, R_ARBRE)
	if _avec_source: _rond(source, R_SOURCE)

func _rond(p: Vector3, r: float) -> void:
	var cx := (p.x + taille.x * 0.5) * _pas - 0.5
	var cy := (p.z + taille.y * 0.5) * _pas - 0.5
	var e := (r + 4.0) * _pas     # le champ est borné à 4 m
	for y in range(maxi(0, int(cy - e)), mini(_h, int(cy + e) + 2)):
		for x in range(maxi(0, int(cx - e)), mini(_l, int(cx + e) + 2)):
			var d := sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy)) / _pas - r
			if d < _mur[y * _l + x]: _mur[y * _l + x] = d

## Retire la source, image et collision : le centre devient du sol libre. À appeler juste après creer().
func sans_source() -> void:
	if not _avec_source: return
	_avec_source = false
	_ronds()
	for o in [_source, _halo_source, _gerbe]: o.visible = false

## Retire les arbres d'équipe, image, verdure et collision (chacun pour soi). À appeler juste après creer().
func sans_arbres() -> void:
	if not _avec_arbres: return
	_avec_arbres = false
	_ronds()
	for a in _plantes:
		a.racine.visible = false
		a.touffes.visible = false
	_verdure = [Vector4(0, 0, 0, 0), Vector4(0, 0, 0, 0)]
	_sol.set_shader_parameter("verdure", PackedVector4Array(_verdure))

func _v(p) -> Vector3:
	return Vector3(p[0], 0, p[1])

## Distance signée (m) au mur le plus proche, positive dehors, bord de carte compris.
func mur(p: Vector2) -> float:
	var b := minf(taille.x * 0.5 - absf(p.x), taille.y * 0.5 - absf(p.y))
	return minf(b, _lit(_mur, p))

## Distance signée (m) à l'eau : bloque les pas, pas les tirs.
func eau(p: Vector2) -> float:
	return _lit(_eau, p)

## Vrai dans les hautes herbes.
func herbe(p: Vector2) -> bool:
	var x := int((p.x + taille.x * 0.5) * _pas)
	var y := int((p.y + taille.y * 0.5) * _pas)
	if x < 0 or y < 0 or x >= _l or y >= _h: return false
	return _herbe[y * _l + x] > 127

func _lit(t: PackedFloat32Array, p: Vector2) -> float:
	var x := clampf((p.x + taille.x * 0.5) * _pas - 0.5, 0.0, _l - 1.001)
	var y := clampf((p.y + taille.y * 0.5) * _pas - 0.5, 0.0, _h - 1.001)
	var i := int(x)
	var j := int(y)
	var u := x - i
	var v := y - j
	var k := j * _l + i
	return lerpf(lerpf(t[k], t[k + 1], u), lerpf(t[k + _l], t[k + _l + 1], u), v)

## Arbre d'une équipe au stade 0..4 ; progres 0..1 vers le stade suivant.
func pousse(equipe: int, stade: int, progres: float) -> void:
	if equipe >= _plantes.size() or not _avec_arbres: return
	var a: Dictionary = _plantes[equipe]
	stade = clampi(stade, 0, 4)
	progres = clampf(progres, 0.0, 1.0)
	a.cible = 0.86 + 0.2 * progres if stade < 4 else 1.0
	a.rayon_cible = lerpf(RAYONS[stade], RAYONS[mini(stade + 1, 4)], progres)
	if a.stade != stade:
		var monte: bool = stade > a.stade and a.stade >= 0
		a.stade = stade
		_montre(a, stade)
		if monte:
			a.e = a.cible * 0.45
			a.v = 5.0
			_eclater(a, 26, false)
			_clignote(a, 0.9, 0.5)
	elif progres != a.progres:
		a.v += 0.9
		_clignote(a, 0.22, 0.2)
	a.progres = progres

## Grand final : l'arbre fleurit, la verdure gagne toute la carte, pluie de pétales.
func fleurir(equipe: int) -> void:
	if equipe >= _plantes.size() or not _avec_arbres: return
	pousse(equipe, 4, 1.0)
	var a: Dictionary = _plantes[equipe]
	a.rayon_cible = 30.0
	a.v = 7.0
	a.pluie.emitting = true
	_clignote(a, 1.0, 1.2)
	_eclater(a, 90, true)

## L'arbre est frappé.
func souffrir(equipe: int) -> void:
	if equipe >= _plantes.size() or not _avec_arbres: return
	var a: Dictionary = _plantes[equipe]
	a.choc = 1.0
	a.v -= 0.8
	_clignote(a, 0.5, 0.16)
	_eclater(a, 5, false)

## La source crache une goutte.
func jet() -> void:
	if not _avec_source: return
	_elan = 1.0
	_gerbe.restart()

## Positions des acteurs : herbe couchée et feuillage percé devant ceux qui passent derrière.
func pietiner(positions: PackedVector3Array) -> void:
	var n := mini(positions.size(), 8)
	for m in _couche:
		m.set_shader_parameter("nb", n)
		m.set_shader_parameter("acteurs", positions)
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	if c == null: return
	var e := PackedVector3Array()
	var k := c.global_transform.affine_inverse()
	for i in n:
		var v := k * (positions[i] + Vector3(0, 0.9, 0))
		e.append(Vector3(v.x / -v.z, v.y / -v.z, -v.z))
	for m in _trouees:
		m.set_shader_parameter("nb", n)
		m.set_shader_parameter("ecran", e)

## Allège l'image (0 = bas, 1 = normal).
func qualite(q: int) -> void:
	_lumiere.shadow_enabled = q > 0
	_air.visible = q > 0

## Modèle partagé prêt à poser : "goutte", "cosse", "rejeton".
static func modele(nom: String) -> Node3D:
	var s: Node3D = load(D + nom + ".glb").instantiate()
	for c in s.get_children():
		if c is MeshInstance3D:
			c.material_override = _solide({flux = 1.0})
	return s

static func _solide(p := {}, nom := "solide") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(D + "mat/%s.gdshader" % nom)
	m.set_shader_parameter("grain", load(D + "grain.png"))
	for k in p: m.set_shader_parameter(k, p[k])
	return m

static func _mat(nom: String, p := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(D + "mat/%s.gdshader" % nom)
	for k in p: m.set_shader_parameter(k, p[k])
	return m

func _bati() -> void:
	_grain = load(D + "grain.png")
	_eclairage()
	var s: Node3D = load(D + id + ".glb").instantiate()
	var solide := _solide({mousse = _b.mousse, seuil = _b.seuil})
	var feuille := _mat("feuillage", {vent = 0.7})
	var voute_s := _solide({mousse = _b.mousse, seuil = _b.seuil, pres = _b.get("pres", 0.0)}, "solide_perce")
	var voute_f := _mat("feuillage_perce", {vent = 0.7})
	var maille := {}
	for c in s.get_children():
		var n := String(c.name)
		var q: Material = null
		if n.begins_with("solide") or n.begins_with("menu_s"): q = solide
		elif n.begins_with("feuille") or n.begins_with("menu_f"): q = feuille
		elif n.begins_with("voute_s"): q = voute_s
		elif n.begins_with("voute_f"): q = voute_f
		if q or n.begins_with("ombre"):
			s.remove_child(c)
			c.owner = null
			add_child(c)
			c.material_override = q
			# seules des silhouettes simples, invisibles, portent les ombres
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if q else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			if q in [voute_s, voute_f] and q not in _trouees: _trouees.append(q)
		else: maille[n] = c.mesh
	s.free()
	# sol
	var masque: Texture2D = load(D + id + "_masque.png")
	_sol = _mat("sol", {peinture = load(D + id + "_sol.webp"), masque = masque, gazon = load(D + "gazon.webp"), grain = _grain, dehors = _b.dehors, teinte_gazon = _b.gazon, rougeoie = Color(1.0, 0.36, 0.08, 0.85 if _b.has("lave") else 0.0),
		lisere = PackedVector3Array([_c3(EQUIPES[0]), _c3(EQUIPES[1])])})
	var sol := _objet(maille.sol, _sol)
	sol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _a_eau():
		var q := PlaneMesh.new()
		q.size = Vector2(72, 50) if _b.has("mer") else taille + Vector2(3, 3)
		var eau_ := _objet(q, _mat("eau", {masque = masque, grain = _grain, creux = _b.get("creux", Color("2b7f9c")), bord = _b.get("bord", Color("6cc7bd")), ecume = _b.get("ecume", Color("effff8")), gel = _b.get("gel", 0.0), lueur = _b.get("lueur", 0.0), lave = _b.get("lave", 0.0)}))
		eau_.position.y = -0.15
		eau_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# hautes herbes, par îlots
	var mh := _mat("herbe")
	_couche.append(mh)
	var ilots := {}
	for h in _d.herbe:
		var k := Vector2i(int((h[0] + 20) / 8.0), int((h[1] + 11) / 7.4))
		if not ilots.has(k): ilots[k] = []
		ilots[k].append(Transform3D(Basis(Vector3.UP, h[2]).scaled(Vector3.ONE * h[3]), Vector3(h[0], 0, h[1])))
	for k in ilots: _semer(maille.herbe, mh, ilots[k], false)
	# arbres du pourtour, par morceaux
	var lots := {}
	for a in _d.fond:
		var k := Vector3i(floori(a[0] / 14.0), floori(a[1] / 16.0), int(a[4]))
		if not lots.has(k): lots[k] = []
		lots[k].append(Transform3D(Basis(Vector3.UP, a[2]).scaled(Vector3.ONE * a[3]), Vector3(a[0], 0, a[1])))
	for k in lots:
		for n in ["fond_bois_%d" % k.z, "fond_feuille_%d" % k.z]:
			if maille.has(n): _semer(maille[n], solide if n.begins_with("fond_bois") else feuille, lots[k], false)
	# arbres-cœurs
	var arb: Node3D = load(D + "arbre.glb").instantiate()
	for i in arbres.size(): _planter(i, arb, maille.bouquet)
	arb.free()
	_puits()
	_atmosphere()

func _c3(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)

func _a_eau() -> bool:
	for v in _eau:
		if v < 0.0: return true
	return false

func _objet(m: Mesh, mat: Material, parent: Node = self) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = m
	o.material_override = mat
	parent.add_child(o)
	return o

func _semer(m: Mesh, mat: Material, ts: Array, ombre: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = ts.size()
	for i in ts.size(): mm.set_instance_transform(i, ts[i])
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm
	o.material_override = mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombre else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
	return o

func _eclairage() -> void:
	_lumiere = DirectionalLight3D.new()
	_lumiere.rotation_degrees = _b.angle
	_lumiere.light_color = _b.soleil
	_lumiere.light_energy = _b.force
	_lumiere.shadow_enabled = true
	_lumiere.shadow_opacity = 0.86
	_lumiere.shadow_blur = 1.2
	_lumiere.shadow_bias = 0.04
	_lumiere.shadow_normal_bias = 1.0
	_lumiere.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_lumiere.directional_shadow_max_distance = 34.0
	_lumiere.directional_shadow_fade_start = 0.95
	add_child(_lumiere)
	var w := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = _b.dehors
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = _b.ambiance
	e.ambient_light_energy = _b.amb
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = _b.brume
	e.fog_depth_begin = 21.0
	e.fog_depth_end = 40.0
	e.fog_density = 0.55
	e.fog_sky_affect = 0.0
	w.environment = e
	add_child(w)

func _planter(i: int, src: Node3D, bouquet: Mesh) -> void:
	var f: Array = FEUILLAGES[i] if arbres.size() > 1 else FEUILLAGES[2]
	var r := Node3D.new()
	r.position = arbres[i]
	add_child(r)
	var bois := _solide({mousse = _b.mousse, seuil = _b.seuil + 0.08, flux = 1.0})
	var fleurs := _solide({teinte = Color.WHITE if i == 0 else Color(1.0, 0.86, 0.9), flux = 1.0})
	var feuilles := _mat("feuillage_perce", {equipe = true, haut = f[0], bas = f[1], vent = 1.0})
	_trouees.append(feuilles)
	var corps := Node3D.new()
	r.add_child(corps)
	var st: Array = [[], [], [], [], []]
	for c in src.get_children():
		var n := String(c.name)
		if n == "socle":
			_objet(c.mesh, _solide({mousse = _b.mousse, seuil = _b.seuil}), r).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		var omb := n.begins_with("ombre")
		var o := _objet(c.mesh, null if omb else bois if n.begins_with("bois") else (feuilles if n.begins_with("feuille") else fleurs), corps)
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if omb else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		o.visible = false
		st[int(n.right(1))].append(o)
	var h := MeshInstance3D.new()
	h.mesh = QuadMesh.new()
	h.mesh.size = Vector2(6, 6)
	h.material_override = _mat("halo", {couleur = Color(EQUIPES[i] if arbres.size() > 1 else Color("ffd76a"), 0.0)})
	h.position.y = 1.6
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(h)
	var a := {racine = r, corps = corps, stades = st, stade = -1, progres = 0.0, e = 0.86, v = 0.0, cible = 0.86, rayon = 1.6, rayon_cible = 1.9, choc = 0.0, eclat = 0.0, dure = 1.0, mats = [bois, feuilles, fleurs], feuilles = feuilles, halo = h, centre = arbres[i]}
	a.gerbe = _particules(f[0].lerp(Color.WHITE, 0.25), 40, 1.3, false)
	a.gerbe.position.y = 1.5
	r.add_child(a.gerbe)
	a.pluie = _particules(Color(1, 0.95, 0.92) if i == 0 else Color(1, 0.8, 0.86), 120, 5.0, true)
	a.pluie.position.y = 6.0
	r.add_child(a.pluie)
	# bouquets qui jaillissent avec la verdure
	var ts := []
	var g := RandomNumberGenerator.new()
	g.seed = 77 + i
	for k in 900:
		if ts.size() >= 120: break
		var p := Vector2.from_angle(g.randf() * TAU) * sqrt(g.randf()) * 9.5
		var q := p + Vector2(arbres[i].x, arbres[i].z)
		if p.length() < 1.9 or absf(q.x) > 19.8 or absf(q.y) > 10.8 or mur(q) < 0.12 or eau(q) < 0.7 or herbe(q) or _pont(q): continue
		ts.append(Transform3D(Basis(Vector3.UP, g.randf() * TAU).scaled(Vector3.ONE * g.randf_range(0.7, 1.25)), Vector3(q.x, 0, q.y)))
	# du plus proche au plus loin : seuls ceux que la verdure a atteints sont dessinés
	var ici := arbres[i]
	ts.sort_custom(func(x, y): return x.origin.distance_squared_to(ici) < y.origin.distance_squared_to(ici))
	a.loin = ts.map(func(x): return x.origin.distance_to(ici))
	a.bouquets = _mat("herbe", {bouquet = true, fleur = EQUIPES[i].lerp(Color.WHITE, 0.45) if arbres.size() > 1 else Color("ffe9a0")})
	_couche.append(a.bouquets)
	a.touffes = _semer(bouquet, a.bouquets, ts, false)
	_plantes.append(a)
	pousse(i, 0, 0.0)
	a.e = a.cible

## Sur un pont ou un ponton ?
func _pont(p: Vector2) -> bool:
	for r in _d.get("ponts", []):
		if p.x > r[0] and p.y > r[1] and p.x < r[2] and p.y < r[3]: return true
	return false

func _montre(a: Dictionary, s: int) -> void:
	for k in 5:
		for o in a.stades[k]: o.visible = k == s

func _clignote(a: Dictionary, force: float, duree: float) -> void:
	a.eclat = maxf(a.eclat, force)
	a.dure = duree

func _eclater(a: Dictionary, n: int, fort: bool) -> void:
	var g: CPUParticles3D = a.gerbe
	g.amount = maxi(n, 1)
	g.position.y = 1.0 + 0.7 * a.stade
	g.initial_velocity_max = 9.0 if fort else 4.5
	g.restart()

func _particules(c: Color, n: int, vie: float, pluie: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = not pluie
	p.amount = n
	p.lifetime = vie
	p.explosiveness = 0.0 if pluie else 0.95
	p.mesh = QuadMesh.new()
	p.mesh.size = Vector2(0.3, 0.2)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(D + "petale.png")
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	p.material_override = m
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 7.0 if pluie else 0.9
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 0.2 if pluie else 2.0
	p.initial_velocity_max = 0.6 if pluie else 4.5
	p.gravity = Vector3(0.5, -1.1, 0.2) if pluie else Vector3(0, -5.0, 0)
	p.particle_flag_rotate_y = true
	p.angular_velocity_min = -220.0
	p.angular_velocity_max = 220.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var k := Curve.new()
	k.add_point(Vector2(0, 0.4))
	k.add_point(Vector2(0.15, 1))
	k.add_point(Vector2(0.8, 0.9))
	k.add_point(Vector2(1, 0))
	p.scale_amount_curve = k
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func _puits() -> void:
	_source = load(D + "source.glb").instantiate()
	_source.position = source
	add_child(_source)
	_seve = _mat("seve", {grain = _grain})
	for c in _source.get_children():
		if c.name == "seve":
			c.material_override = _seve
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif c.name == "ombre": c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		else:
			c.material_override = _solide({mousse = _b.mousse, seuil = _b.seuil, flux = 0.9})
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var h := MeshInstance3D.new()
	h.mesh = QuadMesh.new()
	h.mesh.size = Vector2(4.4, 4.4)
	h.material_override = _mat("halo", {couleur = Color(1.0, 0.66, 0.2, 0.42), bat = 0.22})
	h.position = source + Vector3(0, 0.6, 0)
	_halo_source = h
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(h)
	_gerbe = CPUParticles3D.new()
	_gerbe.emitting = false
	_gerbe.one_shot = true
	_gerbe.amount = 18
	_gerbe.lifetime = 0.8
	_gerbe.explosiveness = 0.95
	var s := SphereMesh.new()
	s.radius = 0.09
	s.height = 0.18
	s.radial_segments = 6
	s.rings = 3
	_gerbe.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("ffc84a")
	_gerbe.material_override = m
	_gerbe.direction = Vector3.UP
	_gerbe.spread = 24.0
	_gerbe.initial_velocity_min = 2.5
	_gerbe.initial_velocity_max = 6.0
	_gerbe.gravity = Vector3(0, -12, 0)
	_gerbe.scale_amount_min = 0.5
	_gerbe.scale_amount_max = 1.4
	_gerbe.position = source + Vector3(0, 0.4, 0)
	_gerbe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_gerbe)

func _atmosphere() -> void:
	var p := CPUParticles3D.new()
	_air = p
	p.preprocess = 8.0
	p.lifetime = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(22, 0.5, 13)
	p.position.y = 5.0
	p.mesh = QuadMesh.new()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load(D + "halo.png")
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	p.spread = 180.0
	var fondu := Gradient.new()
	fondu.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
	fondu.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fondu
	match String(_b.air):
		"feuilles", "petales":
			var rose: bool = _b.air == "petales"
			p.amount = 64 if rose else 46
			p.mesh.size = Vector2(0.2, 0.15) if rose else Vector2(0.3, 0.2)
			m.albedo_texture = load(D + "petale.png")
			m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			p.gravity = Vector3.ZERO
			p.direction = Vector3(0.7, -0.75, 0.15)
			p.spread = 16.0
			p.initial_velocity_min = 0.6
			p.initial_velocity_max = 1.1
			p.particle_flag_rotate_y = true
			p.angular_velocity_min = -140.0
			p.angular_velocity_max = 140.0
			p.angle_max = 360.0
			var g := Gradient.new()
			g.colors = PackedColorArray([Color("ffd6e6"), Color("ff9fc4")]) if rose else PackedColorArray([Color("e9862f"), Color("cf4a2c")])
			p.color_initial_ramp = g
		"poussiere":
			p.amount = 44
			p.mesh.size = Vector2(1.5, 0.07)
			p.emission_box_extents = Vector3(24, 1.4, 13)
			p.position = Vector3(-6, 1.7, 0)
			p.lifetime = 5.0
			p.gravity = Vector3.ZERO
			p.direction = Vector3(1, 0.03, 0.12)
			p.spread = 5.0
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 3.6
			p.scale_amount_min = 0.5
			p.color = Color(1.0, 0.92, 0.76, 0.5)
		"braises":
			p.amount = 90
			p.mesh.size = Vector2(0.17, 0.17)
			p.emission_box_extents = Vector3(21, 0.2, 12)
			p.position.y = 0.3
			p.lifetime = 5.0
			p.gravity = Vector3(0.12, 0.1, 0)
			p.direction = Vector3(0.25, 1, 0)
			p.spread = 38.0
			p.initial_velocity_min = 0.35
			p.initial_velocity_max = 1.1
			p.scale_amount_min = 0.35
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var g := Gradient.new()
			g.colors = PackedColorArray([Color("ffc14d"), Color("ff5a1f")])
			p.color_initial_ramp = g
		"embruns":
			p.amount = 46
			p.mesh.size = Vector2(0.17, 0.17)
			p.emission_box_extents = Vector3(21, 1.0, 12)
			p.position.y = 1.2
			p.lifetime = 4.0
			p.gravity = Vector3.ZERO
			p.initial_velocity_min = 0.05
			p.initial_velocity_max = 0.3
			p.scale_amount_min = 0.3
			fondu.offsets = PackedFloat32Array([0.0, 0.4, 0.5, 0.6, 1.0])
			fondu.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.1), Color.WHITE, Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)])
		"neige":
			p.amount = 170
			p.mesh.size = Vector2(0.15, 0.15)
			p.gravity = Vector3.ZERO
			p.direction = Vector3(0.35, -1, 0.1)
			p.spread = 14.0
			p.initial_velocity_min = 0.6
			p.initial_velocity_max = 1.0
			p.scale_amount_min = 0.5
			p.scale_amount_max = 1.3
		"lucioles":
			p.amount = 60
			p.mesh.size = Vector2(0.34, 0.34)
			p.emission_box_extents = Vector3(21, 1.1, 12)
			p.position.y = 1.7
			p.gravity = Vector3.ZERO
			p.initial_velocity_min = 0.1
			p.initial_velocity_max = 0.45
			p.scale_amount_min = 0.5
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var g := Gradient.new()
			g.colors = PackedColorArray([Color("d8ff7a"), Color("6ff2e0")]) if id == "marais" else PackedColorArray([Color("ffe07a"), Color("d8ff8a")])
			p.color_initial_ramp = g
			fondu.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
			fondu.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0.15), Color.WHITE, Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)])
		_:
			p.amount = 60
			p.mesh.size = Vector2(0.13, 0.13)
			p.emission_box_extents = Vector3(21, 1.6, 12)
			p.position.y = 2.2
			p.gravity = Vector3.ZERO
			p.direction = Vector3(1, 0.1, 0.2)
			p.spread = 40.0
			p.initial_velocity_min = 0.15
			p.initial_velocity_max = 0.5
			p.color = Color(1, 0.97, 0.78, 0.75)
	p.material_override = m
	add_child(p)
	if _b.air == "rayons": _rayons()

## Rais de soleil qui tombent entre les arbres.
func _rayons() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1.7, 7.0)
	var ts := []
	var g := RandomNumberGenerator.new()
	g.seed = 5
	for i in 9:
		var p := Vector3(-18.0 + i * 4.5 + g.randf_range(-1.2, 1.2), 2.6, [-8.0, -4.5, 5.5][i % 3] + g.randf_range(-1.0, 1.0))
		ts.append(Transform3D(Basis(Vector3(0, 0, 1), 0.42) * Basis(Vector3(1, 0, 0), -0.35).scaled(Vector3(g.randf_range(0.7, 1.5), 1, 1)), p))
	_semer(q, _mat("rayon"), ts, false)

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	for i in _plantes.size() if _avec_arbres else 0:
		var a: Dictionary = _plantes[i]
		# ressort : la croissance dépasse puis se pose
		a.v += (a.cible - a.e) * 150.0 * dt
		a.v *= exp(-9.0 * dt)
		a.e += a.v * dt
		var y: float = maxf(a.e, 0.05)
		var l: float = maxf(a.cible + (a.cible - y) * 0.55, 0.05)
		a.corps.scale = Vector3(l, y, l)
		a.choc = move_toward(a.choc, 0.0, dt * 3.2)
		a.eclat = move_toward(a.eclat, 0.0, dt / a.dure)
		a.feuilles.set_shader_parameter("secousse", a.choc)
		for m in a.mats: m.set_shader_parameter("eclat", a.eclat)
		a.rayon = lerpf(a.rayon, a.rayon_cible, 1.0 - exp(-dt * (0.9 if a.rayon_cible > 20.0 else 2.2)))
		_verdure[i] = Vector4(a.centre.x, a.centre.z, a.rayon, clampf((a.rayon_cible - a.rayon) * 1.6, 0.0, 1.0) * 0.9 + 0.12)
		a.bouquets.set_shader_parameter("verdure", _verdure[i])
		a.touffes.multimesh.visible_instance_count = a.loin.bsearch(a.rayon)
		var c: Color = EQUIPES[i] if _plantes.size() > 1 else Color("ffd76a")
		c.a = 0.1 + 0.05 * a.stade + 0.6 * a.eclat
		a.halo.material_override.set_shader_parameter("couleur", c)
		a.halo.position.y = 1.0 + 0.7 * a.stade
	if _avec_arbres: _sol.set_shader_parameter("verdure", PackedVector4Array(_verdure))
	if not _avec_source: return
	_elan = move_toward(_elan, 0.0, dt * 1.8)
	_seve.set_shader_parameter("elan", _elan)
	var k := 1.0 + 0.1 * _elan * sin(_elan * 14.0)
	_source.scale = Vector3(k, 2.0 - k, k)
