extends Node3D
## Chapitre 7 : la Terre a une coquille. Globe de rayon 100 centré sur ce noeud ; la poule marche ou vole autour.
## Utilisation : cible = la poule, bouche = func() -> Vector3. coup(faible(), 1.0) neuf fois casse tout ; ouvre(0..1) ; boit(0..1). Rien n'est irréversible sauf coup().
signal touche(force: float)            # un missile a atteint `cible`
signal explose(p: Vector3, r: float)   # une explosion, pour le son et la secousse
signal casse(dir: Vector3, force: float)
const A := preload("res://cosmos/atelier.gd")
const RAYON := 100.0
const BESOIN := 9                      # points faibles à briser
const SOLEIL := Vector3(.10, .36, .93) # direction du Soleil : plein jour sur l'Afrique et l'Europe, nuit sur le Pacifique
const DEBUT := Vector3(.52, .48, .70)  # le premier point fragile est cherché par là, au Proche-Orient, en lumière rasante
var pret := false
var progres := 0.0
var bouche: Callable                   # point du monde où tout s'engouffre
var cible: Node3D                      # la poule, visée par les missiles
var avancement := 0.0
var portee_touche := 13.0              # un missile qui finit à moins de ça de la cible la touche
var lumieres: A.Lumieres
var _temps := 0.0
var _sol := SOLEIL.normalized()
# Plaques
var _n := 0
var _cen: PackedVector3Array; var _fai: PackedVector3Array; var _bris := PackedFloat32Array()
var _dom := PackedFloat32Array(); var _seuil := PackedFloat32Array(); var _haut := PackedFloat32Array(); var _haut_c := PackedFloat32Array(); var _libre := PackedFloat32Array(); var _chaud := PackedFloat32Array(); var _axe: PackedVector3Array; var _pen := PackedFloat32Array(); var _pen_c := PackedFloat32Array(); var _bloc := PackedInt32Array()
var _vives := {}                       # plaques à recalculer cette image
var _don := PackedFloat32Array(); var _img: Image; var _tex: ImageTexture
var _blocs: Array[Vector3] = []; var _baxe: Array[Vector3] = []
var _imp: Array[Vector4] = []; var _imp_but: Array[float] = []; var _ondes: Array[Vector4] = [Vector4(0, 1, 0, -1), Vector4(0, 1, 0, -1), Vector4(0, 1, 0, -1), Vector4(0, 1, 0, -1)]; var _io := 0
var _ix := 0; var _pulse := 1.0; var _ouv := 0.0; var _bu := 0.0; var _tir := 0.0
var _croute: ShaderMaterial; var _nuages: ShaderMaterial; var _air: ShaderMaterial; var _jaune: ShaderMaterial; var _ec: ShaderMaterial; var _vo: ShaderMaterial; var _loin: ShaderMaterial; var _et: ShaderMaterial
var _njaune: MeshInstance3D; var _nnuages: MeshInstance3D; var _nair: MeshInstance3D; var _nloin: MeshInstance3D
var _eclats: MultiMesh; var _ie := 0; var _volutes: MultiMesh; var _iv := 0; var _trainees: MultiMesh; var _fusees: MultiMesh; var _sats: MultiMesh; var _nsat: MultiMeshInstance3D; var _station: Node3D
var _mis: Array = []; var _attente: Array = []; var _vent := 0.0; var _h := RandomNumberGenerator.new(); var _q := 2; var _sale := true

func _ready() -> void:
	process_priority = 45; _h.seed = 71; var c := A.ciel(self); _et = c.etoiles; progres = .15; await get_tree().process_frame
	lumieres = A.Lumieres.new(); add_child(lumieres); lumieres.vers(_sol)
	var m: ArrayMesh = load("res://matieres_cosmos/coquille.res"); _cen = m.get_meta("centres"); _fai = m.get_meta("faibles"); _n = _cen.size(); _prepare(); for i in _fai.size(): if _fai[i].dot(DEBUT) > _fai[_ix].dot(DEBUT): _ix = i
	progres = .3; await get_tree().process_frame
	var com := {"soleil": _sol, "divers": A.cube("terre_divers"), "craquelures": A.cube("craquelures"), "bruits": A.cube("bruits"), "bruit": A.tex("bruit_plan.webp")}
	_croute = A.matiere("croute", com); _croute.set_shader_parameter("jour", A.cube("terre_jour")); _croute.set_shader_parameter("relief", A.cube("terre_relief")); _croute.set_shader_parameter("plaques", _tex); var g := A.pose(self, m, _croute, "croute"); g.custom_aabb = AABB(Vector3.ONE * -400, Vector3.ONE * 800); progres = .5; await get_tree().process_frame
	_jaune = A.matiere("jaune", com); _njaune = A.pose(self, A.sphere(1.0, 96, 64), _jaune, "jaune"); _njaune.custom_aabb = AABB(Vector3.ONE * -400, Vector3.ONE * 800)
	_nuages = A.matiere("nuages", com, 1); _nnuages = A.pose(self, A.sphere(101.3, 80, 48), _nuages, "nuages")
	_air = A.matiere("air", {"soleil": _sol}, 2); _nair = A.pose(self, A.sphere(105.2, 80, 48), _air, "air"); progres = .65; await get_tree().process_frame
	_loin = A.matiere("astre_loin", {"vers": _sol}, -8); var q := QuadMesh.new(); _nloin = A.pose(self, q, _loin, "soleil"); _nloin.custom_aabb = A.LOIN
	_ec = A.matiere("eclats", com); _eclats = A.essaim(self, A.caillou(3), _ec, 240); _ec.set_shader_parameter("lueur", Vector3(1.0, .22, .03))
	_vo = A.matiere("volutes", {"fumee": A.tex("fumee.png"), "soleil": _sol}, 4); var qv := QuadMesh.new(); qv.size = Vector2.ONE; _volutes = A.essaim(self, qv, _vo, 420)
	_trainees = A.essaim(self, _ruban(), A.matiere("trainees", com, 3), 24); for i in 24: _trainees.set_instance_custom_data(i, Color(0, 1, 0, 99))
	var f := A.Piece.new(); f.tube(Vector3(0, 0, .5), Vector3(0, 0, -.5), .16, .15, Color(.86, .84, .80), 8); f.tube(Vector3(0, 0, -.5), Vector3(0, 0, -.85), .15, .0, Color(.62, .13, .08), 8); for k in 4: f.boite(Vector3(0, .24, .38).rotated(Vector3.BACK, k * PI / 2), Vector3(.03, .3, .24).rotated(Vector3.BACK, k * PI / 2).abs(), Color(.30, .32, .34))
	_fusees = A.essaim(self, f.maille(), A.metal(.5, .2), 24); for i in 24: _fusees.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * .001), Vector3.ZERO))
	_satellites(); progres = .85; await get_tree().process_frame
	_ecrit_tout(); _pousse(); progres = .95; await _chauffe(); progres = 1.0; pret = true

func _prepare() -> void:
	for a in [_dom, _haut, _haut_c, _libre, _chaud, _pen, _pen_c]: a.resize(_n)
	# Les tableaux empaquetés sont des valeurs : la boucle ci-dessus n'agit que sur des copies
	_dom.resize(_n); _haut.resize(_n); _haut_c.resize(_n); _libre.resize(_n); _chaud.resize(_n); _pen.resize(_n); _pen_c.resize(_n); _seuil.resize(_n); _axe.resize(_n); _bloc.resize(_n); _bris.resize(_fai.size()); _don.resize(_n * 12)
	for b in 9: var y := 1.0 - 2.0 * (b + .5) / 9.0; var a := b * 2.39996 + .6; _blocs.append(Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y))); _baxe.append(Vector3(_h.randfn(), _h.randfn(), _h.randfn()).normalized())
	for i in _n:
		_seuil[i] = _h.randf_range(1.0, 1.9); _axe[i] = _cen[i].cross(Vector3(_h.randfn(), _h.randfn(), _h.randfn())).normalized(); var k := 0; var w := _cen[i] + Vector3(sin(_cen[i].y * 9.0), sin(_cen[i].z * 8.0), sin(_cen[i].x * 7.0)) * .13
		for b in 9: if _blocs[b].dot(w) > _blocs[k].dot(w): k = b
		_bloc[i] = k; _don[(_n * 2 + i) * 4] = _cen[i].x; _don[(_n * 2 + i) * 4 + 1] = _cen[i].y; _don[(_n * 2 + i) * 4 + 2] = _cen[i].z; _don[(_n * 2 + i) * 4 + 3] = 1.0; _don[(_n + i) * 4 + 3] = 1.0
	_img = Image.create_from_data(_n, 3, false, Image.FORMAT_RGBAF, _don.to_byte_array()); _tex = ImageTexture.create_from_image(_img)

static func _ruban(n := 44) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var u := PackedVector2Array(); var w := PackedVector2Array(); var ix := PackedInt32Array()
	for i in n + 1:
		for s in [-1.0, 1.0]: v.append(Vector3(0, 0, 0)); u.append(Vector2(float(i) / n, 0)); w.append(Vector2(s, 0))
		if i < n: ix.append_array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2])
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_TEX_UV2] = w; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

func _satellites() -> void:
	var p := A.Piece.new(); var or_ := Color(.80, .58, .22); var bl := Color(.10, .14, .30); var gr := Color(.75, .76, .78)
	p.boite(Vector3.ZERO, Vector3(.7, .7, 1.0), or_); p.tube(Vector3(0, .35, 0), Vector3(0, .62, 0), .06, .34, gr, 12)
	for s in [-1.0, 1.0]: p.tube(Vector3(.35 * s, 0, 0), Vector3(.7 * s, 0, 0), .04, .04, gr, 6); for k in 3: p.boite(Vector3((1.05 + k * .66) * s, 0, 0), Vector3(.62, .03, .82), bl)
	_sats = MultiMesh.new(); _sats.transform_format = MultiMesh.TRANSFORM_3D; _sats.mesh = p.maille(); _sats.instance_count = 9; _nsat = MultiMeshInstance3D.new(); _nsat.multimesh = _sats; _nsat.material_override = A.metal(); _nsat.custom_aabb = A.LOIN; add_child(_nsat)
	# La station : une poutre, des modules ronds, quatre ailes de panneaux, un anneau habité
	var t := A.Piece.new(); var bla := Color(.82, .82, .80)
	for k in 9: var x := -4.0 + k; t.boite(Vector3(x, 0, 0), Vector3(1.0, .05, .05), gr); t.boite(Vector3(x, .22, .1), Vector3(1.0, .04, .04), gr); t.boite(Vector3(x + .5, .11, .05), Vector3(.04, .3, .16), gr)
	for m in [[Vector3(-1.1, -.42, -1.5), Vector3(-1.1, -.42, 1.3), .34], [Vector3(.2, -.42, -.9), Vector3(.2, -.42, 2.1), .40], [Vector3(-2.0, -.42, -.4), Vector3(1.4, -.42, -.4), .30]]: t.tube(m[0], m[1], m[2], m[2], bla, 14); t.tube(m[1], m[1] + (m[1] - m[0]).normalized() * .3, m[2], m[2] * .45, gr, 14)
	for s in [-1.0, 1.0]:
		for z in [-1.0, 1.0]: for k in 6: t.boite(Vector3(4.1 * s + .0, .1, z * (.75 + k * .62)), Vector3(1.5, .03, .56), Color(.30, .17, .07) if k % 2 else Color(.24, .14, .07))
		t.boite(Vector3(2.4 * s, .9, 0), Vector3(.7, 1.3, .03), Color(.88, .88, .86))
	for k in 20: var g := TAU * k / 20.0; var g2 := TAU * (k + 1) / 20.0; t.tube(Vector3(cos(g) * 1.7, sin(g) * 1.7 - .42, -1.9), Vector3(cos(g2) * 1.7, sin(g2) * 1.7 - .42, -1.9), .20, .20, bla, 8)
	for k in 4: var g := TAU * k / 4.0 + .4; t.tube(Vector3(-1.1, -.42, -1.6), Vector3(cos(g) * 1.6, sin(g) * 1.6 - .42, -1.9), .06, .06, gr, 6)
	_station = Node3D.new(); add_child(_station); A.pose(_station, t.maille(), A.metal(.5, .3), "station").scale = Vector3.ONE * 1.25

## Fait passer chaque nuanceur devant la caméra pendant le chargement : aucune compilation en pleine scène.
func _chauffe() -> void:
	for i in 24: _trainees.set_instance_custom_data(i, Color(.5, 3, 0, 0)); _trainees.set_instance_transform(i, Transform3D(Basis(Vector3(1, 0, 0), Vector3(2, 1, 0), Vector3(3, 0, 1)), Vector3(0, 101, 0)))
	_volute(Vector3(0, 102, 0), 0, 1, 1); _eclat(Vector3(0, 101, 0), .5, 5); _uniformes(); for k in 3: await get_tree().process_frame
	for i in 24: _trainees.set_instance_custom_data(i, Color(0, 1, 0, 99))
	for i in 420: _volutes.set_instance_custom_data(i, Color(1e9, 1, 0, 0))
	for i in 240: _eclats.set_instance_custom_data(i, Color(1e9, 0, 0, 0))

func qualite(n: int) -> void:
	_q = clampi(n, 0, 3); if _nnuages == null: return
	(_nnuages.mesh as SphereMesh).radial_segments = [48, 64, 80, 96][_q]; (_nnuages.mesh as SphereMesh).rings = [24, 32, 48, 48][_q]; (_njaune.mesh as SphereMesh).radial_segments = [56, 72, 96, 112][_q]; (_njaune.mesh as SphereMesh).rings = [36, 48, 64, 72][_q]
	_et.set_shader_parameter("ecran", get_viewport().get_visible_rect().size.y * get_viewport().scaling_3d_scale if is_inside_tree() else 720.0)
## Rayon du sol dans une direction (monde) : 100 partout, la croûte est lisse à cette échelle.
func hauteur(_dir := Vector3.UP) -> float: return RAYON
func eclaire(n: Node3D) -> void: if lumieres: lumieres.sujet = n
## Hauteur et milieu du corps de la cible (les pattes sont à son origine).
func _taille() -> float: var e = cible.get("ech"); return float(e) * .45 * cible.global_basis.get_scale().y if e != null else 30.0
func _corps() -> Vector3: return _loc(cible.global_position + cible.global_basis.y.normalized() * _taille() * .5)
func _loc(p: Vector3) -> Vector3: return global_transform.affine_inverse() * p if is_inside_tree() else p

# --- La coquille
## Direction du prochain point fragile (il palpite en or sous la croûte).
func faible() -> Vector3: return _fai[_ix] if _fai.size() else Vector3.UP
func coup(dir: Vector3, force := 1.0) -> float:
	if not pret: return avancement
	dir = (global_basis.inverse() * dir).normalized() if dir.length() > .001 else Vector3.UP; force = clampf(force, 0.0, 1.5); if force <= 0.0: return avancement
	var k := 0; for i in _fai.size(): if _fai[i].dot(dir) > _fai[k].dot(dir): k = i
	var franc := _fai[k].dot(dir) > cos(.21); var c: Vector3 = _fai[k] if franc else dir; _bris[k] = minf(1.0, _bris[k] + force * (1.0 if franc else .35))
	var t := 0.0; for b in _bris: t += b
	avancement = minf(1.0, t / BESOIN); _impact(c, force * (1.0 if franc else .55)); casse.emit(dir, force)
	if _bris[_ix] >= 1.0 and avancement < 1.0: _suivant(c)
	elif avancement >= 1.0: _pulse = 0.0
	return avancement
func _suivant(c: Vector3) -> void:
	# Le plus proche encore entier, mais pas collé au précédent : elle fait le tour de la Terre
	var m := -1; var note := 1e9
	for i in _fai.size(): if _bris[i] < 1.0: var a := _fai[i].angle_to(c); var x := absf(a - .85); if x < note: note = x; m = i
	if m >= 0: _ix = m; _pulse = 0.0
func _impact(c: Vector3, f: float) -> void:
	var j := -1; for i in _imp.size(): if Vector3(_imp[i].x, _imp[i].y, _imp[i].z).dot(c) > .999: j = i
	if j < 0:
		if _imp.size() < 24: _imp.append(Vector4(c.x, c.y, c.z, 0.0)); _imp_but.append(0.0); j = _imp.size() - 1
		else: j = _h.randi() % 24; _imp[j] = Vector4(c.x, c.y, c.z, _imp[j].w * .5)
	_imp_but[j] = minf(.62, maxf(_imp_but[j], .10) + .26 * f); _ondes[_io] = Vector4(c.x, c.y, c.z, 0.0); _io = (_io + 1) % 4; var R := .13 + .13 * f
	for i in _n:
		var a := _cen[i].distance_to(c); if a > R * 1.6: continue
		var d := f * maxf(0.0, 1.0 - a / (R * 1.6)); _dom[i] += d * 1.55; _haut_c[i] = minf(3.4, _dom[i] * 1.5) * (.5 + .5 * absf(sin(i * 7.3))); _pen_c[i] = minf(.30, _dom[i] * .13) * (1.0 if i % 2 else -1.0); _vives[i] = true
		if _libre[i] <= 0.0 and _dom[i] > _seuil[i] and a < R * .95: _libre[i] = .0001
	var p := c * RAYON; var ne := int((10 + 16 * f) * [.5, .75, 1.0, 1.0][_q])
	for i in ne: _eclat((c + Vector3(_h.randfn(), _h.randfn(), _h.randfn()) * .05).normalized() * RAYON, _h.randf_range(.25, 1.5) * (.6 + .5 * f), _h.randf_range(9, 70))
	_volute(p + c * 2.0, 3, 34.0 * (.5 + .5 * f), .55); var ti := _tangente(c); var ti2 := c.cross(ti); var nv := int((9 + 9 * f) * [.4, .7, 1.0, 1.0][_q])
	for i in nv: var g := TAU * (i + _h.randf()) / nv; var rr := _h.randf_range(.02, .13); var d := (c + (ti * cos(g) + ti2 * sin(g)) * rr).normalized(); _volute(d * (RAYON + 1.5), 1 if i % 3 == 0 else 0, _h.randf_range(9.0, 21.0) * (.6 + .5 * f), _h.randf_range(5.0, 12.0), (d * _h.randf_range(1.5, 5.0) + (d - c) * 16.0), _h.randf() * -.9 - rr * 3.0)
	explose.emit(global_transform * p, 20.0 * f)
static func _tangente(c: Vector3) -> Vector3: return c.cross(Vector3.UP if absf(c.y) < .9 else Vector3.RIGHT).normalized()
func _eclat(p: Vector3, t: float, loin: float) -> void:
	_eclats.set_instance_transform(_ie, Transform3D(Basis.from_euler(Vector3(_h.randf(), _h.randf(), _h.randf()) * TAU).scaled(Vector3.ONE * t), p)); _eclats.set_instance_custom_data(_ie, Color(_temps, _h.randf(), loin, 0)); _ie = (_ie + 1) % 240
## genre : 0 vapeur, 1 suie, 2 feu, 3 éclair.
func _volute(p: Vector3, genre: int, taille: float, duree: float, v := Vector3.ZERO, retard := 0.0) -> void:
	_volutes.set_instance_transform(_iv, Transform3D(Basis(v, Vector3(0, 1, 0), Vector3(0, 0, 1)), p)); _volutes.set_instance_custom_data(_iv, Color(_temps - retard, duree, taille, genre + _h.randf() * .99)); _iv = (_iv + 1) % 420

## 0 fermée, 1 grande ouverte : neuf grands morceaux courbes s'écartent, le jaune apparaît. Se rejoue dans les deux sens.
func ouvre(t: float) -> void: t = clampf(t, 0.0, 1.0); if t != _ouv: _ouv = t; _sale = true
## 0 plein, 1 bu : le jaune se creuse, s'étire vers bouche et se vide.
func boit(x: float) -> void: _bu = clampf(x, 0.0, 1.0)

func _ecrit_tout() -> void: for i in _n: _ecrit(i)
func _ecrit(i: int) -> void:
	var c := _cen[i]; var o := c * _haut[i]; var q := Quaternion(_axe[i], _pen[i]) if absf(_pen[i]) > 1e-5 else Quaternion.IDENTITY; var l := _libre[i]
	if l > 0.0:
		var h1 := fmod(absf(sin(i * 12.9898) * 43758.5), 1.0); var h2 := fmod(absf(sin(i * 78.233) * 12345.6), 1.0); var k := 1.0 - exp(-l * .42); var ax := c.cross(_axe[i]).normalized(); var p := c.rotated(ax, (.02 + .045 * h1) * l * k + .10 * k * h2) * (RAYON + _haut[i] + (10.0 + 46.0 * h2 * h2) * k + 1.4 * minf(l * 3.0, 1.0)); o = p - c * RAYON; q = Quaternion(Vector3(h1 - .5, h2 - .5, .3).normalized(), l * (.10 + .35 * h2) * k) * q
	if _ouv > 0.0:
		var b := _bloc[i]; var g := _blocs[b]; var retard := .10 * (b % 3); var e := smoothstep(retard, 1.0, _ouv); e = e * e * (3.0 - 2.0 * e); var r := Quaternion(_baxe[b], e * (.55 + .12 * (b % 4))); var bo := g; if bouche.is_valid(): var bv := _loc(bouche.call()).normalized(); bo = (g - bv * maxf(0.0, g.dot(bv)) * .8 * e).normalized()
		var p := c * RAYON + o; p = g * RAYON + r * (p - g * RAYON) + bo * e * (95.0 + 22.0 * (b % 3)) + g * smoothstep(0.0, .12, _ouv) * 3.0; o = p - c * RAYON; q = r * q
	var x := i * 4; _don[x] = o.x; _don[x + 1] = o.y; _don[x + 2] = o.z; _don[x + 3] = _chaud[i]; x += _n * 4; _don[x] = q.x; _don[x + 1] = q.y; _don[x + 2] = q.z; _don[x + 3] = q.w
func _pousse() -> void: _img.set_data(_n, 3, false, Image.FORMAT_RGBAF, _don.to_byte_array()); _tex.update(_img)

# --- Les missiles
func missiles() -> int: return _mis.size() + _attente.size()
## n missiles partent de la surface, un par un, chacun annoncé par un éclair au sol 0,9 s avant. Ils suivent la cible jusqu'à 62 % du vol, puis filent droit : on les esquive au dernier moment.
func salve(n: int) -> void:
	if not is_instance_valid(cible): return
	for i in clampi(n, 0, 24): if missiles() < 24: _attente.append(i * .28 + _h.randf() * .12)
## Un coup de gueule contre eux : détruit ceux qui passent à moins de r de p, rend leur nombre.
func frappe(p: Vector3, r: float) -> int:
	var k := 0; for m in _mis.duplicate(): if m.s > 0.0 and m.fin == 0.0 and _tete(m).distance_to(_loc(p)) < r: _eclate(m, false); k += 1
	return k
static func _bez(m: Dictionary, s: float) -> Vector3: var i := 1.0 - s; return m.a * (i * i * i) + m.b * (3.0 * i * i * s) + m.c * (3.0 * i * s * s) + m.d * (s * s * s)
static func _tete(m: Dictionary) -> Vector3: return _bez(m, clampf(m.s, 0, 1))
func _lance() -> void:
	var pris := {}; for m in _mis: pris[m.i] = true
	var i := 0; while pris.has(i): i += 1
	if i > 23 or not is_instance_valid(cible): return
	var c := _corps(); var h := c.normalized() if c.length() > 1.0 else Vector3.UP; var t := _tangente(h).rotated(h, _h.randf() * TAU); var a := h.rotated(t, _h.randf_range(.32, .72)); a = a.normalized() * RAYON; var d := c + Vector3(_h.randfn(), _h.randfn(), _h.randfn()) * 1.5
	_mis.append({"i": i, "a": a, "b": a * _h.randf_range(1.22, 1.38), "c": (a + c) * .5 + h * 22.0 + t * _h.randf_range(-26, 26), "d": d, "s": -.9, "T": clampf(a.distance_to(c) / 34.0, 1.9, 4.6), "fin": 0.0, "g": _h.randf()})
	for k in 3: _volute(a * 1.008, 3, 9.0 + 3.0 * k, .34, Vector3.ZERO, -.30 * k)
func _eclate(m: Dictionary, sur_elle: bool) -> void:
	var p := _tete(m); m.fin = .001; _volute(p, 3, 26.0, .35); for k in int([2, 3, 5, 6][_q]): _volute(p + Vector3(_h.randfn(), _h.randfn(), _h.randfn()) * 1.2, 2, _h.randf_range(6, 11), _h.randf_range(1.1, 2.0), Vector3(_h.randfn(), _h.randfn(), _h.randfn()) * 2.4)
	explose.emit(global_transform * p, 9.0); if sur_elle: touche.emit(.25)
func _missiles(dt: float) -> void:
	for i in range(_attente.size() - 1, -1, -1): _attente[i] -= dt; if _attente[i] <= 0.0: _attente.remove_at(i); _lance()
	for m in _mis.duplicate():
		if m.fin > 0.0: m.fin += dt
		elif m.s < 0.0:
			m.s += dt
			if m.s >= 0.0:
				m.s = .0001
				for k in 3: _volute(m.a * 1.01, 0, 5.0, 2.6, m.a.normalized() * 1.5 + Vector3(_h.randfn(), _h.randfn(), _h.randfn()))
		else:
			m.s += dt / m.T * lerpf(.55, 1.30, m.s)
			if is_instance_valid(cible) and m.s < .62: var c := _corps(); m.d = m.d.lerp(c, 1.0 - exp(-5.0 * dt))
			var pr := is_instance_valid(cible) and _tete(m).distance_to(_corps()) < _taille() * .22
			if m.s >= 1.0 or pr: _eclate(m, is_instance_valid(cible) and _tete(m).distance_to(_corps()) < maxf(portee_touche, _taille() * .40))
		var i: int = m.i; _trainees.set_instance_transform(i, Transform3D(Basis(m.b - m.a, m.c - m.a, m.d - m.a), m.a)); _trainees.set_instance_custom_data(i, Color(clampf(m.s, 0, 1), m.T, m.g, m.fin))
		if m.s > 0.0 and m.fin == 0.0: var p := _tete(m); var v := _bez(m, m.s + .01) - p; _fusees.set_instance_transform(i, Transform3D(Basis.looking_at(v, p.normalized() if absf(v.normalized().dot(p.normalized())) < .99 else Vector3.RIGHT).scaled_local(Vector3.ONE * 1.5), p))
		else: _fusees.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * .0001), Vector3.ZERO))
		if m.fin > 5.0: _mis.erase(m); _trainees.set_instance_custom_data(i, Color(0, 1, 0, 99))

# --- Boucle
func _process(dt: float) -> void:
	if not pret: return
	_temps += dt; _vent += dt * .0042; _pulse = move_toward(_pulse, 0.0 if avancement >= 1.0 or _ouv > .05 else 1.0, dt * .8)
	for i in _imp.size(): _imp[i].w = move_toward(_imp[i].w, _imp_but[i], dt * maxf(.05, (_imp_but[i] - _imp[i].w) * 2.6))
	for i in 4: if _ondes[i].w >= 0.0: _ondes[i].w += dt; if _ondes[i].w > 5.0: _ondes[i].w = -1.0
	var bouge := _sale
	for i in _vives.keys():
		_haut[i] = lerpf(_haut[i], _haut_c[i], 1.0 - exp(-5.0 * dt)); _pen[i] = lerpf(_pen[i], _pen_c[i], 1.0 - exp(-4.0 * dt)); _chaud[i] = lerpf(_chaud[i], minf(1.0, _dom[i] * .75), 1.0 - exp(-2.0 * dt)); if _libre[i] > 0.0: _libre[i] += dt
		if not _sale: _ecrit(i)
		bouge = true; if _libre[i] <= 0.0 and absf(_haut[i] - _haut_c[i]) < .002 and absf(_chaud[i] - minf(1.0, _dom[i] * .75)) < .004: _vives.erase(i)
	if _sale: _ecrit_tout(); _sale = false
	if bouge: _pousse()
	_missiles(dt); _orbites(); _uniformes(); lumieres.suit()
func _orbites() -> void:
	for i in 9: var a := _temps * (.020 + .004 * (i % 4)) * (1 if i % 2 else -1) + i * 2.4; var ax := Vector3(sin(i * 4.1) * .8, 1.0, cos(i * 2.7) * .8).normalized(); var p := _tangente(ax).rotated(ax, a) * (112.0 + (i * 7) % 24); _sats.set_instance_transform(i, Transform3D(Basis.looking_at(-p.normalized(), ax).rotated(p.normalized(), i * 1.1).scaled(Vector3.ONE * (.8 + .12 * (i % 3))), p * (1.0 + _ouv * 1.2)))
	var ax2 := Vector3(.25, 1, .12).normalized(); var ps := Vector3(.66, .22, .72).normalized().rotated(ax2, _temps * .016) * (121.0 + 90.0 * _ouv); _station.transform = Transform3D(Basis.looking_at(ax2.cross(ps).normalized(), ps.normalized()), ps)
func _uniformes() -> void:
	var im := PackedVector4Array(_imp); im.resize(24); var on := PackedVector4Array(_ondes); var tout := smoothstep(0.0, .10, _ouv)
	for m in [_croute, _nuages]: m.set_shader_parameter("impacts", im); m.set_shader_parameter("nb", _imp.size()); m.set_shader_parameter("ondes", on); m.set_shader_parameter("vent", _vent)
	var f := faible(); for m in [_croute, _nuages]: m.set_shader_parameter("faible", Vector4(f.x, f.y, f.z, _pulse))
	_croute.set_shader_parameter("tout", tout); _nuages.set_shader_parameter("reste", 1.0 - smoothstep(.0, .16, _ouv)); _nnuages.visible = _ouv < .16; _air.set_shader_parameter("force", 1.0 - smoothstep(.02, .30, _ouv)); _nair.visible = _ouv < .30
	if is_instance_valid(cible) and cible.is_inside_tree(): var c := _loc(cible.global_position); c = _corps(); _croute.set_shader_parameter("poule", Vector4(c.x, c.y, c.z, _taille() * .27))
	_ec.set_shader_parameter("temps", _temps); _vo.set_shader_parameter("temps", _temps); _vo.set_shader_parameter("reste", 1.0 - smoothstep(.05, .45, _ouv)); _jaune.set_shader_parameter("ouvert", _ouv); _jaune.set_shader_parameter("chaleur", avancement); _jaune.set_shader_parameter("bu", _bu); _njaune.visible = _bu < .999
	var b: Vector3 = _loc(bouche.call()) if bouche.is_valid() else Vector3(0, 160, 0); var l := b.length(); var d := b / l if l > 1.0 else Vector3.UP; var t := _tangente(d); _njaune.basis = Basis(t, d, t.cross(d)); _jaune.set_shader_parameter("loin", maxf(l, 20.0)); _jaune.set_shader_parameter("tire", smoothstep(0.0, .10, _bu)); _jaune.set_shader_parameter("soleil", _njaune.basis.inverse() * _sol)
	# La braise éclaire la poule par en dessous, selon les blessures proches d'elle
	var fo := 0.0; var pc: Vector3 = _loc(lumieres.sujet.global_position) if is_instance_valid(lumieres.sujet) and lumieres.sujet.is_inside_tree() else (_loc(cible.global_position) if is_instance_valid(cible) and cible.is_inside_tree() else Vector3(0, 130, 0)); var dc := pc.normalized()
	for i in _imp: fo = maxf(fo, i.w * 1.8 * clampf(1.0 - Vector3(i.x, i.y, i.z).distance_to(dc) / .75, 0, 1))
	lumieres.braise.position = dc * 97.0; lumieres.braise.light_energy = (fo * 5.0 + 9.0 * _ouv) * (1.0 - .9 * smoothstep(.6, 1.0, _bu)); lumieres.braise.omni_range = 90.0 + 160.0 * _ouv
