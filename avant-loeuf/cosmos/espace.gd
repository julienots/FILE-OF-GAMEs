extends Node3D
## Chapitre 8 : des grains. Départ en (0, 0, 0), là où était la Terre ; le parcours fait le tour du Soleil puis plonge vers lui.
## À 60 unités par seconde : 5 à 8 s entre deux astres. Tous s'avalent dans n'importe quel ordre, et avale(i, 0) remet tout en place.
signal touche(force: float)
signal annonce(dir: Vector3)           # éruption dans 1,5 s, vers dir : le foyer blanchit à la surface
signal jaillit(dir: Vector3)           # le jet part
const A := preload("res://cosmos/atelier.gd")
const R_SOLEIL := 230.0
const P_SOLEIL := Vector3(0, 0, -950)
const PREAVIS := 1.5
## nom, rayon, angle autour du Soleil (degrés), distance au Soleil, hauteur
const PARCOURS := [["Lune", 22.0, 13.0, 935.0, 14.0], ["Mars", 30.0, 33.0, 950.0, -18.0], ["Ceinture", 60.0, 52.0, 960.0, 6.0], ["Jupiter", 110.0, 76.0, 1040.0, 30.0], ["Saturne", 90.0, 106.0, 1010.0, -25.0], ["Uranus", 52.0, 133.0, 960.0, 25.0], ["Neptune", 50.0, 157.0, 940.0, -20.0], ["Vénus", 40.0, 190.0, 720.0, 16.0], ["Mercure", 20.0, 222.0, 520.0, -10.0]]
## matière, genre, air, bosses, vents, cœur, gain, tour (rad/s), inclinaison
const ROBES := {"Lune": ["lune", 0, Color(0, 0, 0), 1.0, 0.0, Color(1, .42, .10), 1.0, .010, .1], "Mars": ["mars", 1, Color(.10, .055, .035), .85, 0.0, Color(1, .34, .08), 1.35, .02, .44], "Jupiter": ["jupiter", 2, Color(.030, .024, .018), 0.0, 1.0, Color(1, .70, .35), 1.0, .035, .05], "Saturne": ["saturne", 2, Color(.040, .032, .018), 0.0, .5, Color(1, .74, .38), .85, .035, .47], "Uranus": ["uranus", 2, Color(.02, .06, .07), 0.0, .25, Color(.55, .95, 1.0), .52, .02, 1.6], "Neptune": ["neptune", 2, Color(.028, .050, .085), 0.0, .7, Color(.55, .74, 1.0), .95, .025, .49], "Vénus": ["venus", 2, Color(.07, .055, .03), 0.0, .6, Color(1, .55, .12), 1.0, -.02, .05], "Mercure": ["mercure", 0, Color(0, 0, 0), 1.0, 0.0, Color(1, .36, .07), 1.5, .012, .0]}
var pret := false
var progres := 0.0
var bouche: Callable
var cible: Node3D
var astres: Array[Dictionary] = []     # {nom, noeud, rayon, avale, t}
var soleil: Node3D
var lumieres: A.Lumieres
var _temps := 0.0; var _x := 0.0; var _dernier := -1; var _q := 2; var _ciel := {}; var _h := RandomNumberGenerator.new()
var _ms: ShaderMaterial; var _mc: ShaderMaterial; var _mf: ShaderMaterial; var _mj: ShaderMaterial; var _md: ShaderMaterial; var _ncour: MeshInstance3D; var _nfl: MultiMeshInstance3D; var _jet: MeshInstance3D; var _nd: MultiMesh; var _ceint: MultiMesh
var _ph := 0.0; var _tj := 0.0; var _dir := Vector3.BACK; var _mord := false     # _ph : 0 calme, 1 annonce, 2 jet

static func place(i: int) -> Vector3: var a := deg_to_rad(PARCOURS[i][2]); return P_SOLEIL + Vector3(sin(a) * PARCOURS[i][3], PARCOURS[i][4], cos(a) * PARCOURS[i][3])
func _ready() -> void:
	process_priority = 45; _h.seed = 5; _ciel = A.ciel(self); lumieres = A.Lumieres.new(); add_child(lumieres); progres = .1; await get_tree().process_frame
	var com := {"craquelures": A.cube("craquelures"), "bruits": A.cube("bruits"), "bruit": A.tex("bruit_plan.webp"), "astre": P_SOLEIL}
	for i in PARCOURS.size():
		var l: Array = PARCOURS[i]; var p := place(i); var n: Node3D; var mats: Array = []
		if l[0] == "Ceinture":
			n = Node3D.new(); add_child(n); n.position = p; var m := A.matiere("eclats", com); m.set_shader_parameter("mode", 1); m.set_shader_parameter("ponctuel", true); m.set_shader_parameter("teinte", Vector3(.30, .265, .235)); m.set_shader_parameter("eclat", 3.4); mats.append(m); var tan_ := (P_SOLEIL - p).normalized().cross(Vector3.UP)
			_ceint = A.essaim(n, A.caillou(7, 10, 7), m, 230); var rad := (P_SOLEIL - p).normalized()
			for k in 230:
				# Un anneau de cailloux en travers de la route, quelques gros, beaucoup de petits, un passage au milieu
				var o := tan_ * _h.randfn(0, 190) + rad * _h.randfn(0, 48) + Vector3.UP * _h.randfn(0, 34); var t := .7 + 1.5 * _h.randf() + (7.5 * pow(_h.randf(), 9.0)); if k < 9: o = tan_ * _h.randfn(0, 60) + rad * _h.randfn(0, 40) + Vector3.UP * _h.randfn(0, 26); t = _h.randf_range(5, 10)
				_ceint.set_instance_transform(k, Transform3D(Basis.from_euler(Vector3(_h.randf(), _h.randf(), _h.randf()) * TAU).scaled(Vector3.ONE * t), o)); _ceint.set_instance_custom_data(k, Color(0, _h.randf(), _h.randf(), 0))
		else:
			var r: Array = ROBES[l[0]]; var m := A.matiere("astre", com); var c: Color = r[2]; var h: Color = r[5]; mats.append(m)
			for u in [["genre", r[1]], ["couleur", A.cube(r[0] + "_c")], ["air", Vector3(c.r, c.g, c.b)], ["bosses", r[3]], ["vents", r[4]], ["coeur", Vector3(h.r, h.g, h.b)], ["gain", r[6]], ["rayon", l[1]], ["centre", p]]: m.set_shader_parameter(u[0], u[1])
			if r[1] < 2: m.set_shader_parameter("relief", A.cube(r[0] + "_r"))
			var gros: bool = l[1] > 80.0; n = A.pose(self, A.sphere(l[1], 80 if gros else 64, 48 if gros else 36), m, l[0]); n.position = p; n.rotation = Vector3(r[8] * .6, i * 1.7 + .4, r[8]); (n as MeshInstance3D).custom_aabb = A.LOIN
			if l[0] == "Saturne":
				var ax := n.basis.y.normalized(); var an := Vector4(ax.x, ax.y, ax.z, 1); var ta := A.tex("anneaux.png"); m.set_shader_parameter("anneaux", ta); m.set_shader_parameter("anneau", an); var ma := A.matiere("anneaux", com, 2); ma.set_shader_parameter("anneaux", ta); ma.set_shader_parameter("anneau", an); ma.set_shader_parameter("planete", l[1]); ma.set_shader_parameter("centre", p); ma.set_shader_parameter("rayon", l[1] * 2.35); mats.append(ma); A.pose(n, _galette(), ma, "anneaux").scale = Vector3.ONE * l[1]; (n.get_node("anneaux") as MeshInstance3D).custom_aabb = A.LOIN
		astres.append({"nom": l[0], "noeud": n, "rayon": l[1], "avale": false, "t": 0.0, "mats": mats, "depart": p}); progres += .06; await get_tree().process_frame
	# --- Le Soleil
	_ms = A.matiere("soleil", com); _ms.set_shader_parameter("centre", P_SOLEIL); _ms.set_shader_parameter("rayon", R_SOLEIL); soleil = A.pose(self, A.sphere(R_SOLEIL, 96, 64), _ms, "Soleil"); soleil.position = P_SOLEIL; (soleil as MeshInstance3D).custom_aabb = A.LOIN
	_mc = A.matiere("couronne", com, -5); _mc.set_shader_parameter("rayon", R_SOLEIL); _ncour = A.pose(soleil, QuadMesh.new(), _mc, "couronne"); _ncour.custom_aabb = A.LOIN
	_mf = A.matiere("flamme", com, 3); var mm := A.essaim(soleil, load("res://cosmos/terre.gd")._ruban(28), _mf, 16); _nfl = soleil.get_child(soleil.get_child_count() - 1)
	for k in 16:
		var d := Vector3(_h.randfn(), _h.randfn() * .7, _h.randfn()).normalized(); var t := d.cross(Vector3.UP).normalized().rotated(d, _h.randf() * TAU); var o := _h.randf_range(.07, .26); var ht := _h.randf_range(.10, .34); var a := (d - t * o).normalized() * R_SOLEIL * .99; var b := (d + t * o).normalized() * R_SOLEIL * .99
		mm.set_instance_transform(k, Transform3D(Basis(a * (.25 + ht) + t * _h.randf_range(-20, 20), b * (1.0 + ht * 1.2) - a, b - a), a)); mm.set_instance_custom_data(k, Color(_h.randf_range(7, 20), _h.randf(), _h.randf_range(.6, 1.2), 0))
	_mj = A.matiere("jet", com, 4); _jet = A.pose(self, _fut(), _mj, "jet"); _jet.custom_aabb = A.LOIN; _jet.position = P_SOLEIL
	_md = A.matiere("eclats", com); _md.set_shader_parameter("mode", 2); _md.set_shader_parameter("ponctuel", true); _nd = A.essaim(self, A.caillou(4), _md, 90)
	for k in 90: _nd.set_instance_transform(k, Transform3D(Basis.from_euler(Vector3(_h.randf(), _h.randf(), _h.randf()) * TAU).scaled(Vector3.ONE * (.5 + 3.2 * pow(_h.randf(), 3.0))), Vector3(_h.randfn(), _h.randfn(), _h.randfn()).normalized())); _nd.set_instance_custom_data(k, Color(0, _h.randf(), _h.randf(), 0))
	progres = .9; _uniformes(); _md.set_shader_parameter("avale", .4); _mj.set_shader_parameter("avance", 300.0); for k in 3: await get_tree().process_frame
	_jet.visible = false; _md.set_shader_parameter("avale", 0.0); progres = 1.0; pret = true

static func _galette() -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var ix := PackedInt32Array(); var n := 120; var m := 5
	for i in n + 1: for j in m + 1: var r := lerpf(1.105, 2.36, float(j) / m); var g := TAU * i / n; v.append(Vector3(cos(g) * r, 0, sin(g) * r))
	for i in n: for j in m: var k := i * (m + 1) + j; ix.append_array([k, k + 1, k + m + 1, k + 1, k + m + 2, k + m + 1])
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_INDEX] = ix; var s := ArrayMesh.new(); s.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return s
static func _fut(n := 28, m := 26) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var u := PackedVector2Array(); var ix := PackedInt32Array()
	for i in n + 1: for j in m + 1: v.append(Vector3.ZERO); u.append(Vector2(float(i) / n, float(j) / m))
	for i in n: for j in m: var k := i * (m + 1) + j; ix.append_array([k, k + 1, k + m + 1, k + 1, k + m + 2, k + m + 1])
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_INDEX] = ix; var s := ArrayMesh.new(); s.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return s

func qualite(n: int) -> void:
	_q = clampi(n, 0, 3); if _ceint: _ceint.visible_instance_count = [110, 170, 230, 230][_q]; _nd.visible_instance_count = [40, 60, 90, 90][_q]
	if _ciel.has("etoiles"): _ciel.etoiles.set_shader_parameter("ecran", get_viewport().get_visible_rect().size.y * get_viewport().scaling_3d_scale if is_inside_tree() else 720.0)
func eclaire(n: Node3D) -> void: if lumieres: lumieres.sujet = n
func _gueule(d: Vector3) -> Vector3: return bouche.call() if bouche.is_valid() else d + Vector3(0, 0, 1)

## t de 0 (entier) à 1 (avalé). L'avant part d'abord, se fend, s'étire ; les débris le précèdent. Le noeud reste en place, invisible à 1.
func avale(i: int, t: float) -> void:
	if i < 0 or i >= astres.size(): return
	var a := astres[i]; a.t = clampf(t, 0.0, 1.0); a.avale = t >= 1.0; a.noeud.visible = t < 1.0; _dernier = i; _aspire(a)
func _aspire(a: Dictionary) -> void:
	var g := _gueule(a.depart)
	for m: ShaderMaterial in a.mats: m.set_shader_parameter("avale", a.t); m.set_shader_parameter("gueule", g)
	if _dernier >= 0 and astres[_dernier] == a: for u in [["avale", a.t if a.nom != "Ceinture" else 0.0], ["gueule", g], ["centre", a.depart], ["rayon", a.rayon], ["teinte", {"Lune": Vector3(.40, .38, .36), "Mars": Vector3(.42, .20, .11), "Mercure": Vector3(.30, .27, .25)}.get(a.nom, Vector3(.55, .47, .38))], ["lueur", Vector3(1, .3, .05)]]: _md.set_shader_parameter(u[0], u[1])

## Le foyer blanchit pendant 1,5 s vers la cible, puis un jet file droit à 420 unités par seconde : on s'écarte de sa ligne pour l'esquiver.
func eruption() -> void:
	if _ph != 0.0 or _x > .05 or not pret: return
	var c: Vector3 = cible.global_position if is_instance_valid(cible) else Vector3.ZERO; _dir = (c - soleil.global_position).normalized(); if _dir.length() < .5: _dir = Vector3.BACK
	_ph = 1.0; _tj = 0.0; _mord = false; annonce.emit(_dir)
func _eruption(dt: float) -> void:
	if _ph == 0.0: return
	_tj += dt; var f := 0.0
	if _ph == 1.0:
		f = smoothstep(0.0, PREAVIS, _tj)
		if _tj >= PREAVIS: _ph = 2.0; _tj = 0.0; _jet.visible = true; var t := _dir.cross(Vector3.UP if absf(_dir.y) < .9 else Vector3.RIGHT).normalized(); _jet.global_transform = Transform3D(Basis(t, _dir, t.cross(_dir)), soleil.global_position + _dir * R_SOLEIL * .97); jaillit.emit(_dir)
	else:
		f = maxf(0.0, 1.0 - _tj * .8); var av := _tj * 420.0; _mj.set_shader_parameter("avance", av); _mj.set_shader_parameter("vie", 1.0 - smoothstep(1.3, 2.6, _tj))
		if not _mord and _tj < 2.0 and is_instance_valid(cible): var q := cible.global_position - _jet.global_position; var l := q.dot(_dir); if l > 0.0 and l < minf(av, 700.0) and (q - _dir * l).length() < 22.0 + l * .045: _mord = true; touche.emit(.5)
		if _tj > 2.7: _ph = 0.0; _jet.visible = false; f = 0.0
	var d := soleil.global_basis.inverse() * _dir; _ms.set_shader_parameter("foyer", Vector4(d.x, d.y, d.z, f))

## 0 entier, 1 avalé : il s'aplatit, s'étire, entre dans la gueule ; toute la lumière baisse, rougit, s'éteint.
func avale_soleil(x: float) -> void:
	_x = clampf(x, 0.0, 1.0); soleil.visible = _x < 1.0; if _x > .05 and _ph != 0.0: _ph = 0.0; _jet.visible = false; _ms.set_shader_parameter("foyer", Vector4(0, 1, 0, 0))
## Lumière restante, 0..1 (pour l'interface et le son).
func jour() -> float: return pow(1.0 - _x, .85)

func _process(dt: float) -> void:
	if not pret: return
	_temps += dt; _eruption(dt)
	for a in astres:
		if a.nom != "Ceinture": (a.noeud as Node3D).rotate_object_local(Vector3.UP, dt * float(ROBES[a.nom][7]))
		if a.t > 0.0 and a.t < 1.0: _aspire(a)
	soleil.rotate_object_local(Vector3.UP, dt * .004); _uniformes(); lumieres.suit()
func _uniformes() -> void:
	var j := jour(); var r := smoothstep(0.0, .75, _x); var l := Vector3(2.6, 2.5, 2.36).lerp(Vector3(3.0, .62, .14), r) * j
	for a in astres: for m: ShaderMaterial in a.mats: m.set_shader_parameter("lumiere", l); m.set_shader_parameter("temps", _temps); if a.nom == "Ceinture": m.set_shader_parameter("eclat", 3.4 * j)
	_md.set_shader_parameter("temps", _temps); _md.set_shader_parameter("astre", P_SOLEIL); _mf.set_shader_parameter("temps", _temps); _mf.set_shader_parameter("force", maxf(0.0, 1.0 - _x * 4.0)); _nfl.visible = _x < .25; _mc.set_shader_parameter("force", 1.0 - smoothstep(.05, .42, _x)); _mc.set_shader_parameter("rayon", R_SOLEIL * (1.0 - .35 * smoothstep(.1, .5, _x))); _mc.set_shader_parameter("teinte", Vector3(1, .48, .16).lerp(Vector3(1, .14, .02), r))
	_ms.set_shader_parameter("x", _x); _ms.set_shader_parameter("feu", 1.0 - .55 * r); _ms.set_shader_parameter("avale", clampf((_x - .12) / .88, 0.0, 1.0)); _ms.set_shader_parameter("gueule", _gueule(P_SOLEIL))
	if _ciel.has("mat"): _ciel.mat.set_shader_parameter("force", .55 * j * j); _ciel.etoiles.set_shader_parameter("force", lerpf(.16, 1.0, j * j)); _ciel.env.ambient_light_energy = lerpf(.24, .35, j)
	var s: Vector3 = lumieres.sujet.global_position if is_instance_valid(lumieres.sujet) and lumieres.sujet.is_inside_tree() else Vector3.ZERO; lumieres.vers(P_SOLEIL - s); lumieres.soleil.light_energy = 2.6 * j; lumieres.soleil.light_color = Color(1, .95, .88).lerp(Color(1, .22, .05), r); lumieres.force = lerpf(1.7, 1.2, j); lumieres.douce = lerpf(.55, .8, j)
	# Ce qu'elle avale l'éclaire du dedans : la gueule rougeoie, puis s'éteint avec lui
	var h := 60.0
	if is_instance_valid(cible): var c = cible.get("ech"); h = float(c) * .45 * cible.global_basis.get_scale().y if c != null else 60.0
	var g := _gueule(P_SOLEIL); lumieres.braise.position = g + (P_SOLEIL - g).normalized() * h * .10; lumieres.braise.omni_range = h * 1.3; lumieres.braise.light_color = Color(1, .62, .26).lerp(Color(1, .20, .04), r); lumieres.braise.light_energy = 9.0 * smoothstep(.03, .35, _x) * j if _x > 0.0 else 0.0
