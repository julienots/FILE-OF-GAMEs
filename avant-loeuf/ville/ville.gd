extends Node3D
## La ville du chapitre 6 : un village, des faubourgs, une capitale, une grande tour. Voir docs/SUITE.md, « Ville ».
## var v = preload("res://ville/ville.gd").new(); v.cible = poule; add_child(v); attendre v.pret. Le ciel (groupe « ciel ») est trouvé tout seul.
## Repère : x est, -z nord. On arrive par le sud (lieu("arrivee")), le village est en z = 470, la rivière en z = -35, la tour en z = -520.
signal avale(genre: String, p: Vector3)
signal tombe(p: Vector3, hauteur: float)
signal tir(de: Vector3, vers: Vector3, genre: String)
signal touche(force: float)
signal explose(p: Vector3, r: float)
signal klaxon(p: Vector3)
signal vitres(p: Vector3, r: float)
signal pret_a_jouer
const COTE := 600.0
const EAU := -3.1
const LIT := -5.2
const ZONES := ["village", "faubourgs", "capitale", "tour"]
const SOLS := ["goudron", "pave", "trottoir", "dalle", "gravier", "herbe", "terre", "ballast", "pierre", "eau", "cour", "champ"]
const NIVEAU := [0.0, 0.0, .13, .13, .13, .13, .06, .10, .13, 0.0, .13, .13]
const PONTS := [[Vector2(-62, 18), Vector2(-62, -92), 7.5], [Vector2(196, 26), Vector2(196, -66), 7.5]]
const LIEUX := {
	"arrivee": Vector2(47, 588), "village": Vector2(-24, 474), "place": Vector2(-24, 474), "eglise": Vector2(-37, 442), "mairie": Vector2(-54, 470), "ferme": Vector2(146, 460), "sortie_village": Vector2(12, 320),
	"faubourgs": Vector2(2, 280), "gare": Vector2(182, 208), "ateliers": Vector2(-190, 60), "silo": Vector2(262, 172), "ecoles": Vector2(-44, 128), "quai": Vector2(66, 18), "pont_1": Vector2(-62, -36), "pont_2": Vector2(196, -20),
	"capitale": Vector2(-62, -110), "boulevard": Vector2(-50, -180), "parvis": Vector2(-140, -236), "etoile": Vector2(48, -286), "halles": Vector2(94, -150), "jardin": Vector2(-32, -392), "tour": Vector2(48, -440), "pied_tour": Vector2(48, -500)}
var pret := false
var progres := 0.0
var cible: Node3D
var taille := 1.2
var bornes := Rect2(-440, -590, 880, 1215)       ## Où la poule peut aller ; au-delà, plus rien ne se mange.
var ciel: Node3D
var plan: Dictionary = {}                         # ville.json
var bati: Node3D
var effets: Node3D
var semis: Node3D
var foule: Node3D
var trafic: Node3D
var armee: Node3D
var ombres: Node
var temps := 0.0
var niveau_q := 2
var mats: Array[ShaderMaterial] = []              # matières éclairées par lumiere_ville
var mat_sol: ShaderMaterial
var mat_eau: ShaderMaterial
var tex := {}
var lampes: Array = []                            # [position, portée, couleur, vie, durée] : feux et éclairs, les quatre plus proches éclairent la ville
var _h: PackedFloat32Array
var _r: PackedByteArray
var _tour := -1
var _nuit := -1.0
var lueurs: Array[OmniLight3D] = []               # la nuit, la ville éclaire la poule : réverbères et vitrines par en dessous, feux et projecteurs. Le sol (calque 2) n'est pas concerné.
var corps_fin: StaticBody3D
var corps_gros: StaticBody3D
var _gros := false
var vue_o := Vector3.ZERO                          # oeil, axe et ouverture de l'image en cours : le tri des petites choses se fait dans un cône, sans interroger la caméra à chaque fois
var vue_d := Vector3.FORWARD
var vue_t := 1.0
var vue_z := 1.0

func _ready() -> void:
	process_priority = 90
	plan = (load("res://matieres_ville/ville.json") as JSON).data
	_h = (load("res://matieres_ville/hauteurs.res") as Image).get_data().to_float32_array(); _r = (load("res://matieres_ville/regions.res") as Image).get_data(); progres = .04; await _suite()
	for n: String in ["mur_col", "mur_nor", "fac_col", "fac_nor", "sol_col", "sol_nor"]: tex[n] = load("res://matieres_ville/%s.%s" % [n, "webp" if n != "mur_col" and n != "sol_col" else "jpg"]); progres += .03; await _suite()
	tex["enseignes"] = load("res://matieres_ville/enseignes.webp"); tex["bruit"] = ImageTexture.create_from_image(load("res://matieres_ville/bruit.res")); tex["ciel_img"] = load("res://matieres/ciel_jour.jpg"); tex["plan"] = ImageTexture.create_from_image(load("res://matieres_ville/plan.res"))
	ombres = preload("res://ville/ombres.gd").new(); ombres.ville = self; add_child(ombres); tex["ombres"] = ombres.texture(); tex["degats"] = ombres.tex_degats
	bati = preload("res://ville/bati_ville.gd").new(); bati.ville = self; add_child(bati); progres = .28; await _suite()
	await bati.batit(func(x: float): progres = .28 + .22 * x)
	await _sol(); progres = .66
	for f: Array in [["effets", .70], ["semis", .76], ["foule", .84], ["trafic", .89], ["armee", .94]]:
		if ResourceLoader.exists("res://ville/%s.gd" % f[0]):
			var n: Node3D = load("res://ville/%s.gd" % f[0]).new(); n.ville = self; set(f[0], n); add_child(n); await n.batit()
		progres = f[1]; await _suite()
	for k in 2: var o := OmniLight3D.new(); o.shadow_enabled = false; o.light_cull_mask = 1; o.light_specular = .8; o.visible = false; o.name = "Lueur%d" % k; add_child(o); lueurs.append(o)
	qualite(niveau_q); ombres.tout(); _eclaire(true)
	if effets: await effets.prechauffe()
	progres = 1.0; pret = true; pret_a_jouer.emit()

func _suite() -> void: await get_tree().process_frame

## Matière de la ville : shader de ville/, toutes les textures communes branchées.
func matiere(n: String, p := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://ville/%s.gdshader" % n)
	for k in tex: m.set_shader_parameter(k, tex[k])
	for k in p: m.set_shader_parameter(k, p[k])
	mats.append(m); return m

# --- Sol
func _sol() -> void:
	mat_sol = matiere("sol_ville"); var corps := StaticBody3D.new(); corps.name = "Sol"; corps.collision_layer = 1; corps.collision_mask = 0; add_child(corps); var n := 0
	for i in 6:
		for j in 6:
			var m: ArrayMesh = load("res://matieres_ville/maillages/sol_%d%d.res" % [i, j]); var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat_sol; mi.layers = 2; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
			var s := CollisionShape3D.new(); s.shape = m.create_trimesh_shape(); corps.add_child(s); n += 1
			if n % 3 == 0: progres = .5 + .15 * n / 36.0; await _suite()
	corps_gros = StaticBody3D.new(); corps_gros.name = "SolGros"; corps_gros.collision_layer = 0; corps_gros.collision_mask = 0; add_child(corps_gros); var sg := CollisionShape3D.new(); sg.shape = _grossier(); corps_gros.add_child(sg); corps_fin = corps
	for p in PONTS:       # tabliers des ponts
		for k in 6:
			var a: Vector2 = p[0].lerp(p[1], k / 6.0); var b: Vector2 = p[0].lerp(p[1], (k + 1) / 6.0); var ha := hauteur(a.x, a.y); var hb := hauteur(b.x, b.y); var s := CollisionShape3D.new(); var f := BoxShape3D.new(); var l := a.distance_to(b); f.size = Vector3(p[2] * 2, 1.0, l + .1); s.shape = f
			s.transform = Transform3D(Basis.looking_at(Vector3(b.x - a.x, hb - ha, b.y - a.y).normalized()), Vector3((a.x + b.x) / 2, (ha + hb) / 2 - .5, (a.y + b.y) / 2)); corps.add_child(s); corps_gros.add_child(s.duplicate())
	var h := MeshInstance3D.new(); h.mesh = load("res://matieres_ville/maillages/horizon.res"); h.material_override = mat_sol; h.layers = 2; h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(h)
	var mo := matiere("objet")
	for nom in ["ouvrages", "voies"]: var o := MeshInstance3D.new(); o.mesh = load("res://matieres_ville/maillages/obj_%s.res" % nom); o.material_override = mo; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o)
	mat_eau = matiere("eau_ville"); var e := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(5200, 260); q.subdivide_width = 40; e.mesh = q; e.position = Vector3(0, EAU, -5); e.material_override = mat_eau; e.layers = 2; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(e)

## Sol des géantes : mailles de 12 m (4 m au bord des quais). Une grosse capsule posée sur le sol fin toucherait des dizaines de triangles à chaque pas.
func _grossier() -> ConcavePolygonShape3D:
	var v := PackedVector3Array()
	for j in 100:
		for i in 100:
			var x := -COTE + i * 12.0; var z := -COTE + j * 12.0; var eau := 0
			for k in 16: if region(x + (k % 4) * 4.0, z + (k >> 2) * 4.0) == 9: eau += 1
			var m := 3 if eau > 0 and eau < 16 else 1; var p := 12.0 / m
			for b in m:
				for a in m:
					var q := [];
					for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: var u := x + (a + c.x) * p; var w := z + (b + c.y) * p; q.append(Vector3(u, LIT if region(u, w) == 9 else relief(u, w) + .08, w))
					v.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	var f := ConcavePolygonShape3D.new(); f.backface_collision = true; f.set_faces(v); return f
## Le sol fin sous 4 m, le grossier au-dessus ; l'écart (moins de 8 cm) ne se voit pas à cette taille.
func _choisit_sol() -> void:
	var g := taille > (3.8 if _gros else 4.1)
	if g != _gros: _gros = g; corps_fin.collision_layer = 0 if g else 1; corps_gros.collision_layer = 1 if g else 0

func relief(x: float, z: float) -> float:
	var i := clampf((x + COTE) / 4.0, 0, 299.99); var j := clampf((z + COTE) / 4.0, 0, 299.99); var a := int(i); var b := int(j); var f := i - a; var g := j - b; var k := b * 301 + a
	return lerpf(lerpf(_h[k], _h[k + 1], f), lerpf(_h[k + 301], _h[k + 302], f), g)
func region(x: float, z: float) -> int: return _r[clampi(int(z + COTE), 0, 1199) * 1200 + clampi(int(x + COTE), 0, 1199)]
func sur_pont(x: float, z: float) -> float:
	## Avancée 0..1 sur un pont, -1 ailleurs.
	if z > 26.0 or z < -92.0: return -1.0
	for p in PONTS: if absf(x - p[0].x) < p[2] and z < p[0].y and z > p[1].y: return (z - p[0].y) / (p[1].y - p[0].y)
	return -1.0
## Hauteur du sol, tabliers des ponts et trottoirs compris ; dans la rivière, le fond.
func hauteur(x: float, z: float) -> float:
	var t := sur_pont(x, z) if z < 26.0 and z > -92.0 else -1.0
	if t >= 0.0: return maxf(relief(x, z), 0.0) + 1.5 * sin(PI * t) * smoothstep(0.0, .12, minf(t, 1.0 - t)) + .02
	var r := region(x, z); return LIT if r == 9 else relief(x, z) + NIVEAU[r]
## Matière sous les pieds : goudron, pave, trottoir, dalle, gravier, herbe, terre, ballast, pierre, eau, cour, gravats.
func sol(x: float, z: float) -> String:
	if sur_pont(x, z) >= 0.0: return "pave"
	if ombres and ombres.gravats(x, z) > .4: return "gravats"
	return SOLS[region(x, z)]
func lieu(nom: String) -> Vector3: var v: Vector2 = LIEUX.get(nom, Vector2.ZERO); return Vector3(v.x, hauteur(v.x, v.y), v.y)
func zone(p: Vector3) -> String: return "village" if p.z > 330.0 else ("faubourgs" if p.z > -20.0 else ("capitale" if p.z > -455.0 else "tour"))

# --- Dévorer, écraser, souffler, crier
func _compte() -> Dictionary: return {"gens": 0, "voitures": 0, "arbres": 0, "maisons": 0, "immeubles": 0, "volume": 0.0}
func mange(p: Vector3, r: float, force: float, bouche: Callable) -> Dictionary:
	var c := _compte()
	for n in [foule, trafic, semis, armee]: if n: n.mange(p, r, force, bouche, c)
	bati.frappe(p, r, force, 1.0, c); return c
func ecrase(p: Vector3, r: float, force: float) -> Dictionary:
	var c := _compte()
	for n in [foule, trafic, semis, armee]: if n: n.ecrase(p, r, force, c)
	bati.frappe(p, r, force, .55, c)
	if effets and force > 5.0: effets.poussiere(p, r * .7, int(clampf(r, 3, 10)))
	return c
func souffle(p: Vector3, dir: Vector3, r: float, force: float) -> void:
	for n in [foule, trafic, semis, armee]: if n: n.souffle(p, dir, r, force)
	bati.brise(p + dir.normalized() * r * .5, r); bati.vent(p, dir, r, force)
	if effets: effets.bourrasque(p, dir, r)
func cri(p: Vector3, r: float) -> void:
	bati.brise(p, r)
	for n in [foule, trafic]: if n: n.cri(p, r)
	if armee: armee.cri(p, r)
## Point du prochain morceau intéressant ("gens", "voitures", "arbres", "maisons", "immeubles", "armee" ou "" pour tout), ou null.
func proche(p: Vector3, force: float, genre := ""):
	var m = null; var d := 1e9
	for n: Array in [[foule, "gens"], [trafic, "voitures"], [semis, "arbres"], [armee, "armee"], [bati, "maisons"], [bati, "immeubles"]]:
		if n[0] == null or (genre != "" and genre != n[1]): continue
		var q = n[0].proche(p, force, n[1])
		if q != null:
			var k: float = p.distance_to(q)
			if k < d: d = k; m = q
	return m
func reste(z: String) -> float: return bati.reste(z)
func alerte(n: int) -> void: if armee: armee.alerte(n)
func frappe(p: Vector3, r: float) -> Dictionary: return armee.frappe(p, r) if armee else {}

# --- Lumière
func eclair(p: Vector3, portee: float, couleur: Color, duree := .25) -> void: lampes.append([p, portee, Vector3(couleur.r, couleur.g, couleur.b), duree, duree])
func _eclaire(force := false) -> void:
	if ciel == null or not is_instance_valid(ciel): ciel = get_tree().get_first_node_in_group("ciel")
	if ciel == null or (ciel.tour == _tour and not force): return
	if ciel.tour != _tour: ciel.env.fog_density *= lerpf(.8, .42, smoothstep(2.0, 50.0, taille))       # de haut, la brume laisse voir les toits
	_tour = ciel.tour; var l: Dictionary = ciel.lampe_ciel; var n: float = clampf(maxf((ciel.heure - 19.6) / 1.2, (6.1 - ciel.heure) / .8), 0.0, 1.0)
	# La nuit, la lune du jeu est très bleue : sur le zinc et la pierre on la veut grise et moins forte ; les murs à contre-jour gardent la lueur de la ville.
	var di: Vector3 = l["direct"]; var g := di.dot(Vector3(.3, .5, .2)); di = di.lerp(Vector3(g * .80, g * .95, g * 1.18) * .58, n); var co: Vector3 = l["cote"]; co = co.lerp(Vector3(co.x * 1.25 + .075, co.y * 1.05 + .062, co.z * .82 + .052), n); var ba: Vector3 = l["bas"]; ba += Vector3(.050, .034, .018) * n; var ha: Vector3 = l["haut"]; var gh := ha.dot(Vector3(.3, .5, .2)); ha = ha.lerp(Vector3(gh * .78, gh * .95, gh * 1.25) * .75, n)
	for m in mats: m.set_shader_parameter("l_dir", l["dir"]); m.set_shader_parameter("l_dir_c", di); m.set_shader_parameter("l_haut", ha); m.set_shader_parameter("l_cote", co); m.set_shader_parameter("l_bas", ba); m.set_shader_parameter("nuit", n)
	ombres.soleil(l["dir"])
	if absf(n - _nuit) > .001:
		_nuit = n
		for k in [trafic, armee, semis]: if k and k.has_method("nuit"): k.nuit(n)
func _process(dt: float) -> void:
	temps += dt
	if not pret: return
	_eclaire(); var cam := get_viewport().get_camera_3d(); var oeil := cam.global_position if cam else Vector3.ZERO; _choisit_sol()
	if cam: var ta := get_viewport().get_visible_rect().size; vue_o = oeil; vue_d = -cam.global_basis.z; vue_t = tan(deg_to_rad(cam.fov * .5)) * ta.x / maxf(ta.y, 1.0); vue_z = clampf(cam.fov / 60.0, .5, 1.5)
	var bo: Array = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	if is_instance_valid(cible): var c := cible.global_position; var f := -cible.global_basis.z.normalized(); var t := taille; bo = [_v4(c + Vector3.UP * t * .48, t * .30), _v4(c + Vector3.UP * t * .74 + f * t * .20, t * .15), _v4(c + Vector3.UP * t * .52 - f * t * .30, t * .20)]
	var li := []; var i := lampes.size() - 1
	while i >= 0:
		var q: Array = lampes[i]; q[3] -= dt
		if q[3] <= 0.0: lampes.remove_at(i)
		else: li.append([q[0], q[1], q[2] * clampf(q[3] / q[4] * 1.6, 0, 1)])
		i -= 1
	if effets: li.append_array(effets.feux(oeil))
	if armee: li.append_array(armee.lueurs(oeil))
	li.sort_custom(func(a, b): return a[0].distance_squared_to(oeil) - a[1] * a[1] * 4.0 < b[0].distance_squared_to(oeil) - b[1] * b[1] * 4.0)
	_eclaire_poule(li, oeil)
	var lp := []; var lc := []
	for k in 4: lp.append(_v4(li[k][0], li[k][1]) if k < li.size() else Vector4.ZERO); lc.append(li[k][2] if k < li.size() else Vector3.ZERO)
	for m in mats: m.set_shader_parameter("l_poule", bo); m.set_shader_parameter("l_lampe", lp); m.set_shader_parameter("l_lampe_c", lc)
func _eclaire_poule(li: Array, oeil: Vector3) -> void:
	var oui := _nuit > .05 and is_instance_valid(cible)
	for o in lueurs: o.visible = oui
	if not oui: return
	var h := cible.global_position; var t := taille; var u := (oeil - h) * Vector3(1, 0, 1); u = u.normalized() if u.length() > .1 else Vector3.BACK; var c := Vector3(-u.z, 0, u.x)
	lueurs[0].position = h + (u * .55 - c * .95) * t * 1.05 + Vector3.UP * t * .30; lueurs[0].omni_range = t * 3.0; lueurs[0].light_color = Color(1.0, .66, .36); lueurs[0].light_energy = 1.5 * _nuit
	# L'autre côté : le feu, l'explosion ou le projecteur le plus fort, sinon la lune sur les toits
	var co := Vector3(.34, .42, .55); var p := h + (c * 1.1 - u * .35) * t + Vector3.UP * t * 1.1; var m := .12
	for q in li:
		var k: float = (q[2] as Vector3).length() * maxf(0.0, 1.0 - h.distance_to(q[0]) / (q[1] + t * 1.5))
		if k > m: m = k; co = q[2]; p = h + (q[0] - h).normalized() * t * 1.2 + Vector3.UP * t * .4
	lueurs[1].position = lueurs[1].position.lerp(p, .35); lueurs[1].omni_range = t * 3.2; var f := maxf(co.x, maxf(co.y, co.z)); lueurs[1].light_color = Color(co.x / f, co.y / f, co.z / f); lueurs[1].light_energy = lerpf(lueurs[1].light_energy, clampf(f * 1.4, .3, 2.6) * _nuit, .4)
static func _v4(p: Vector3, w: float) -> Vector4: return Vector4(p.x, p.y, p.z, w)

func qualite(n: int) -> void:
	niveau_q = clampi(n, 0, 3)
	for m in mats: m.set_shader_parameter("finesse", 0.0 if niveau_q == 0 else 1.0)
	for k in [bati, semis, foule, trafic, armee, effets]: if k and k.has_method("qualite"): k.qualite(niveau_q)
