class_name FX extends Node3D
## Tout ce qui brille : caméra, projectiles, gouttes, particules, formes au sol, chiffres.

const MAX_TIRS := 64
var c: Combat
var cam: Camera3D
var cible_cam := Vector2.ZERO
var recul_cam := 18.3
var plongee := deg_to_rad(56.0)
var libre_cam := false ## vrai pendant les plans d'intro et de fin
var secousse := 0.0
var nombres: Array = [] ## {p, txt, c, t, dx, k}
var temps := 0.0
var _tirs := {} ## genre -> MultiMeshInstance3D
var _lueurs: MultiMeshInstance3D
var _ombres: MultiMeshInstance3D
var _gouttes: MultiMeshInstance3D
var _bassins := {} ## genre de particules -> {l, i}
var _sols: Array = []
var _anneaux := {} ## acteur -> MeshInstance3D
var _rebonds: Array = []
var _zones := {}
var _depots: Array[MeshInstance3D] = []
var _bulles_soin := 0.0
var visee: MeshInstance3D
var visee2: MeshInstance3D
var plan: PlaneMesh
var plus: FXPlus ## les héros de la 3.0
static var _tex := {}

static func tex(n: String) -> Texture2D:
	if not _tex.has(n): _tex[n] = load("res://ui/fx/%s.png" % n)
	return _tex[n]

func prepare(combat: Combat) -> void:
	c = combat
	plan = PlaneMesh.new()
	plan.size = Vector2(2, 2)
	cam = Camera3D.new()
	cam.fov = 32.0
	cam.near = 1.0
	cam.far = 90.0
	add_child(cam)
	cam.make_current()
	_lueurs = _multi(_quad(1.0), _mat_lueur(), 150)
	_ombres = _multi(plan, _mat_ombre(), 40)
	_ombres.sorting_offset = -5.0
	_mailles_tirs()
	plus = FXPlus.new()
	add_child(plus)
	plus.prepare(self)
	var m: Mesh = null
	var mat: Material = null
	var mo := Arene.modele("goutte")
	for mi: MeshInstance3D in mo.find_children("*", "MeshInstance3D", true, false) + ([mo] if mo is MeshInstance3D else []):
		m = mi.mesh
		mat = mi.material_override if mi.material_override else mi.get_surface_override_material(0)
		break
	mo.queue_free()
	if m == null: m = _boule(0.2)
	_gouttes = _multi(m, mat, 110)
	visee = _forme(0, Color.WHITE)
	visee2 = _forme(2, Color.WHITE)
	visee.visible = false
	visee2.visible = false
	if c.mode == "couronnes":
		var co := Objet.creer("couronne")
		var mc := _premier(co)
		_couronnes = _multi(mc[0] if mc[0] else _boule(0.2), mc[1], 60)
		co.free()
	var nd: int = (2 if c.mode == "noix" else 0) if c.regles else 0 if c.mode == "final" else (1 if c.mode == "entrainement" else c.arene.arbres.size())
	for e in nd:
		var d := _forme(7, Donnees.ALLIE if e == 0 else Donnees.ADVERSE)
		_taille(d, Vector2.ONE * (ModeNoix.BUT if c.mode == "noix" else 3.2))
		d.position = c.arene.arbres[e] + Vector3(0, 0.05, 0)
		_depots.append(d)
	cible_cam = Vector2.ZERO

var _couronnes: MultiMeshInstance3D

## Premier maillage d'une scène et sa matière.
func _premier(n: Node) -> Array:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh: return [mi.mesh, mi.material_override if mi.material_override else (mi.get_surface_override_material(0) if mi.get_surface_override_material(0) else mi.mesh.surface_get_material(0))]
	return [null, null]

func forme(f: int, col: Color) -> MeshInstance3D: return _forme(f, col)
func taille(m: MeshInstance3D, t: Vector2) -> void: _taille(m, t)
func par(m: MeshInstance3D, n: String, v) -> void: _par(m, n, v)

## Colonne de lumière : anneau vertical qui s'éteint vers le haut.
func pilier(r: float, col: Color, h := 3.4) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 48
	for i in n + 1:
		var a := TAU * i / n
		for b in 2:
			st.set_color(Color(1, 1, 1, 0.0 if b else 1.0))
			st.add_vertex(Vector3(cos(a) * r, h * b, sin(a) * r))
		if i < n:
			var q := i * 2
			for x in [q, q + 1, q + 2, q + 2, q + 1, q + 3]: st.add_index(x)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var t := _mat_vent()
	t.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	t.albedo_color = col
	m.material_override = t
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

## Nappe de brume percée d'un trou rond.
func brume() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = c.arene.taille + Vector2(36, 30)
	m.mesh = p
	var s := ShaderMaterial.new()
	s.shader = load("res://scripts/brume.gdshader")
	s.render_priority = 3
	m.material_override = s
	m.position.y = 1.15
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func _boule(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 14
	s.rings = 7
	return s

func _quad(t: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(t, t)
	return q

func _mat_lueur() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex("doux")
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.disable_fog = true
	return m

func _mat_ombre() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex("doux")
	m.albedo_color = Color(0.02, 0.04, 0.05, 0.75)
	return m

func _multi(m: Mesh, mat: Material, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m
	mm.instance_count = n
	mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.material_override = mat
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 30, 80))
	add_child(i)
	return i

func _mat_vif(col: Color, brille := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.vertex_color_use_as_albedo = false
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = brille
	m.roughness = 0.45
	return m

func _mailles_tirs() -> void:
	var epine := _fuseau(0.075, 0.95)
	var plume := _fuseau(0.13, 1.25, 0.22)
	_tirs = {
		"braise": _multi(_fuseau(0.17, 0.62), _mat_vif(Color("ff8226"), 1.6), MAX_TIRS),
		"epine": _multi(epine, _mat_vif(Color("f6e3bd"), 0.35), MAX_TIRS),
		"plume": _multi(plume, _mat_vif(Color("e9dcff"), 0.7), 24),
		"lueur": _multi(_boule(0.24), _mat_vif(Color("fff3a0"), 1.8), 24),
		"bulle": _multi(_boule(0.42), _mat_bulle(Color("79f0c8")), 16),
		"spore": _multi(_boule(0.34), _mat_vif(Color("ff7f8f"), 0.4), 16),
		"crachat": _multi(_boule(0.19), _mat_vif(Color("ffd0a8"), 0.6), 32),
		"echarde": _multi(_fuseau(0.1, 0.9), _mat_vif(Color("ff8c3a"), 0.9), 48),
		"vent": _multi(_croissant(), _mat_vent(), 8)}
	# seulement les tirs des héros présents
	var g := {}
	for e: Array in c.regle.equipes:
		for x: Dictionary in e: g[x.id] = true
	if g.has("noisette") or g.has("nuance"): # Nuance la copie quand elle est seule
		_tirs["noisette"] = _multi(_noisette(0.22), _mat_noisette(), 16)
		_tirs["marron"] = _multi(_noisette(0.36), _mat_noisette(), 24)
	if g.has("nacre"):
		_tirs["eau"] = _multi(_fuseau(0.15, 0.6), _mat_vif(Color("7fe9ff"), 0.9), 48)
		_tirs["vague"] = _multi(_rouleau(), _mat_vent(), 4)
	if g.has("suie"): _tirs["dague"] = _multi(_fuseau(0.12, 0.78, 0.25), _mat_vif(Color("8d9bd0"), 0.55), 32)
	if g.has("tisse"):
		_tirs["aiguille"] = _multi(_fuseau(0.055, 1.25), _mat_vif(Color("ffe3f1"), 0.9), 16)
		_tirs["cocon"] = _multi(_boule(0.34), _mat_vif(Color("fff6fb"), 0.7), 6)
	if g.has("sylve"): _tirs["trait"] = _multi(_fuseau(0.1, 0.85), _mat_vif(Color("7fe03a"), 0.75), 32)
	if g.has("selene"): _tirs["lune"] = _multi(_lune(0.42), _mat_vif(Color("9ff0d0"), 0.55), 16)

func _mat_noisette() -> StandardMaterial3D:
	var m := _mat_vif(Color.WHITE, 0.0)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.emission_enabled = false
	m.rim_enabled = true
	m.rim = 0.6
	return m

## Noisette : coque rayée et pointue, dans sa collerette verte dentelée.
func _noisette(r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	for o in 2:
		var de := o * 9 * (n + 1)
		for i in 9:
			for j in n + 1:
				var an := TAU * j / n
				var k := i / 8.0
				var p := Vector3.ZERO
				var col := Color("a8602a").lerp(Color("6e3513"), 0.8 * float(j % 3 == 0)).lerp(Color("d9a05c"), clampf(k * 1.5 - 1.0, 0.0, 0.7))
				if o == 0:
					var ra := pow(sin(k * PI), 0.85) * r * (1.0 - 0.22 * k)
					p = Vector3(cos(an) * ra, -cos(k * PI) * r * (1.0 + 0.3 * k), sin(an) * ra)
				else:
					# la collerette couvre le bas, une dent sur deux dépasse
					var kk := k * (0.46 + 0.12 * (1.0 if j % 3 == 1 else 0.0))
					var ra := pow(sin(kk * PI), 0.85) * r * (1.1 + 0.16 * k * k)
					p = Vector3(cos(an) * ra, -cos(kk * PI) * r * 1.08, sin(an) * ra)
					col = Color("4f7a1e").lerp(Color("8fb83a"), k * k)
				st.set_color(col)
				st.set_normal((p * Vector3(1, 0.8, 1)).normalized() if p.length() > 0.001 else Vector3.DOWN)
				st.add_vertex(p)
		for i in 8:
			for j in n:
				var q := de + i * (n + 1) + j
				for x in [q, q + n + 1, q + 1, q + 1, q + n + 1, q + n + 2]: st.add_index(x)
	return st.commit()

## Solide de révolution autour de Y.
func _tourne(l: PackedVector2Array, n: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in l.size():
		var t := (l[mini(i + 1, l.size() - 1)] - l[maxi(0, i - 1)]).normalized()
		for j in n + 1:
			var a := TAU * j / n
			st.set_normal(Vector3(cos(a) * t.y, -t.x, sin(a) * t.y))
			st.add_vertex(Vector3(cos(a) * l[i].x, l[i].y, sin(a) * l[i].x))
	for i in l.size() - 1:
		for j in n:
			var q := i * (n + 1) + j
			for x in [q, q + n + 1, q + 1, q + 1, q + n + 1, q + n + 2]: st.add_index(x)
	return st.commit()

## Croissant de lune à plat, bombé.
func _lune(r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 20
	for i in n + 1:
		var a := lerpf(0.55, TAU - 0.55, float(i) / n)
		var e := Vector2(cos(a), sin(a)) * r
		var d := e.lerp(Vector2(cos(a), sin(a)) * r * 0.72 + Vector2(r * 0.34, 0), sin(float(i) / n * PI))
		var m := (e + d) / 2
		for q: Array in [[e, 0.0, Vector3(cos(a), 0.2, sin(a))], [m, 0.13 * sin(float(i) / n * PI), Vector3.UP], [d, 0.0, Vector3(-cos(a), 0.2, -sin(a))]]:
			st.set_normal((q[2] as Vector3).normalized())
			st.add_vertex(Vector3(q[0].x, q[1], q[0].y))
		if i < n:
			for b in 2:
				var k := i * 3 + b
				for x in [k, k + 1, k + 3, k + 3, k + 1, k + 4, k, k + 3, k + 1, k + 3, k + 4, k + 1]: st.add_index(x)
	return st.commit()

## Rouleau de vague : une crête qui se recourbe vers l'avant.
func _rouleau() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pr := [Vector2(0, -1.5), Vector2(0.25, -0.95), Vector2(0.7, -0.45), Vector2(1.15, -0.05), Vector2(1.42, 0.3), Vector2(1.38, 0.58), Vector2(1.1, 0.72), Vector2(0.85, 0.62)]
	var co := [Color("1a86b8", 0.0), Color("1f9ac8", 0.6), Color("34b8dc", 0.85), Color("5fd6ea", 0.92), Color("c4f6ff", 0.95), Color("ffffff", 0.95), Color("e8fdff", 0.8), Color("ffffff", 0.0)]
	var n := 18
	for i in n + 1:
		var k := float(i) / n * 2.0 - 1.0
		var e := pow(maxf(0.0, 1.0 - k * k), 0.45)
		for j in pr.size():
			var q: Vector2 = pr[j]
			st.set_color(co[j])
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(k * 1.75, q.x * (0.25 + 0.75 * e) * (1.0 + 0.09 * sin(i * 1.9)), q.y - 0.75 * k * k))
	for i in n:
		for j in pr.size() - 1:
			var q := i * pr.size() + j
			for x in [q, q + 1, q + pr.size(), q + pr.size(), q + 1, q + pr.size() + 1]: st.add_index(x)
	return st.commit()

func _mat_bulle(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/dome.gdshader")
	m.set_shader_parameter("teinte", col)
	m.set_shader_parameter("force", 1.6)
	return m

func _mat_vent() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	return m

## Fuseau lisse pointé vers +Z
func _fuseau(r: float, l: float, plat := 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 8
	var m := 7
	for i in m + 1:
		var k := float(i) / m
		var ray := r * pow(sin(pow(k, 0.72) * PI), 0.85) if i > 0 and i < m else 0.0
		for j in n + 1:
			var a := TAU * j / n
			st.set_normal(Vector3(cos(a), sin(a), k - 0.5).normalized())
			st.add_vertex(Vector3(cos(a) * ray, sin(a) * ray * plat, (k - 0.5) * l))
	for i in m:
		for j in n:
			var q := i * (n + 1) + j
			for x in [q, q + n + 1, q + 1, q + 1, q + n + 1, q + n + 2]: st.add_index(x)
	return st.commit()

func _croissant() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e in 3:
		var n := 18
		var base := e * (n + 1) * 2
		for i in n + 1:
			var k := float(i) / n
			var a := lerpf(-1.05, 1.05, k)
			var w := sin(k * PI)
			for b in 2:
				var ray := 1.55 - e * 0.28 - (0.42 - e * 0.08) * w * b
				st.set_color(Color(1, 1, 1, w * (0.75 - e * 0.18) * (1.0 - b)))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(sin(a) * ray, e * 0.32 - 0.25, cos(a) * ray - 1.0 - e * 0.4))
			if i < n:
				var q := base + i * 2
				for x in [q, q + 1, q + 2, q + 2, q + 1, q + 3]: st.add_index(x)
	return st.commit()

func _forme(f: int, col: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = plan
	var s := ShaderMaterial.new()
	s.shader = load("res://scripts/sol.gdshader")
	s.set_shader_parameter("forme", f)
	s.set_shader_parameter("teinte", col)
	s.render_priority = 1
	m.material_override = s
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func _taille(m: MeshInstance3D, t: Vector2) -> void:
	m.scale = Vector3(t.x, 1, t.y)
	(m.material_override as ShaderMaterial).set_shader_parameter("taille", t)

func _par(m: MeshInstance3D, n: String, v) -> void:
	(m.material_override as ShaderMaterial).set_shader_parameter(n, v)

# ------------------------------------------------------------ caméra

func _place_cam(dt: float) -> void:
	var b := c.arene.taille / 2
	var asp := get_viewport().get_visible_rect().size.aspect() if is_inside_tree() else 2.2
	var demi := recul_cam * tan(deg_to_rad(16.0)) * asp
	var mx := maxf(0.0, b.x + 2.5 - demi)
	var mz := maxf(0.0, b.y - 4.2)
	# le camp 1 regarde le terrain depuis l'autre bord : son arbre reste à gauche
	var sens := -1.0 if c.dos else 1.0
	var p := Vector2(clampf(cible_cam.x, -mx, mx), sens * clampf(sens * cible_cam.y, -mz - (2.5 if libre_cam else 0.0), mz + 0.6))
	var dir := Vector3(0, sin(plongee), sens * cos(plongee))
	var k := Vector3(p.x, 0.6, p.y)
	cam.look_at_from_position(k + dir * recul_cam, k)
	if secousse > 0.001:
		var q := secousse * secousse
		cam.h_offset = sin(temps * 61.0) * q * 0.9
		cam.v_offset = sin(temps * 73.0 + 1.0) * q * 0.9
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0

func secoue(n: float) -> void:
	if Sauve.p.reglages.secousse: secousse = minf(0.9, maxf(secousse, sqrt(n)))

var suivi: Acteur ## celui qu'on regarde quand on est dehors pour de bon
var _t_suivi := 0.0

## Le suivant de ceux qui jouent encore.
func change_suivi() -> void:
	var l := c.acteurs.filter(func(a: Acteur): return a.vivant and not a.fixe and not a.sec)
	if l.size(): suivi = l[(l.find(suivi) + 1) % l.size()]

func suit(dt: float) -> void:
	temps += dt
	secousse = maxf(0.0, secousse - dt * 2.0)
	if not libre_cam and c.joueur:
		var j := c.joueur
		var but := j.pos + j.decal + j.vit * 0.18
		if not j.vivant: but = j.pos if j.t_retour > 1.2 else j.depart
		if not j.vivant and c.regles and not c.regles.revient(j):
			# plus de retour : on regarde les autres, celui qui nous a eu d'abord
			_t_suivi += dt
			if _t_suivi > 1.6 and (suivi == null or not is_instance_valid(suivi) or not suivi.vivant):
				suivi = j.dernier if j.dernier and is_instance_valid(j.dernier) and j.dernier.vivant else null
				for a in c.acteurs:
					if a.vivant and not a.fixe and not a.sec and (suivi == null or a.vrai and not suivi.vrai): suivi = a
			if suivi and is_instance_valid(suivi): but = suivi.pos + suivi.decal
		cible_cam = cible_cam.lerp(but, 1.0 - exp(-6.5 * dt))
	_place_cam(dt)
	Son.oreille = Vector3(cible_cam.x, 0, cible_cam.y)
	_montre_tirs()
	_montre_gouttes()
	_montre_acteurs(dt)
	_anime(dt)
	for d in _depots: _par(d, "t", temps)
	if _depots.size() and c.joueur:
		var q := mini(c.camp, _depots.size() - 1)
		_par(_depots[q], "a", 1.0 if c.joueur.gouttes > 0 else 0.4)
		if _depots.size() > 1: _par(_depots[1 - q], "a", 0.3)

# ------------------------------------------------------------ affichage par lots

func _montre_tirs() -> void:
	var n := {}
	var nl := 0
	var no := 0
	var lu := _lueurs.multimesh
	var om := _ombres.multimesh
	for t in c.tirs:
		if not _tirs.has(t.genre): continue
		var mm: MultiMesh = _tirs[t.genre].multimesh
		var i: int = n.get(t.genre, 0)
		if i >= mm.instance_count: continue
		n[t.genre] = i + 1
		var p := Vector3(t.pos.x, t.h, t.pos.y)
		if c.lien:
			var q := t.pos
			if t.duree <= 0.0: q -= t.dir * t.v * minf(c.recule, t.age)
			else:
				var k := clampf((t.age - c.recule) / t.duree, 0.0, 1.0)
				q = t.depuis.lerp(t.but, k)
				p.y = 0.9 + sin(k * PI) * (1.6 + t.portee * 0.2) - 0.7 * k
			q += t.decal * maxf(0.0, 1.0 - t.age / 0.25)
			p.x = q.x
			p.z = q.y
		var b := Basis.looking_at(Vector3(-t.dir.x, 0, -t.dir.y)) if t.dir != Vector2.ZERO else Basis()
		if t.genre in ["braise", "echarde"]: b = b * Basis(Vector3.FORWARD, t.tour + temps * 9.0)
		elif t.genre in ["bulle", "spore"]: b = b.scaled(Vector3.ONE * (0.85 + 0.12 * sin(temps * 14.0 + t.tour) + minf(0.15, t.age)))
		elif t.genre in ["noisette", "marron"]: b = b * Basis(Vector3.RIGHT, temps * 15.0 + t.tour)
		elif t.genre == "lune": b = Basis(Vector3.UP, temps * 13.0 + t.tour)
		elif t.genre in ["dague", "aiguille"]: b = b * Basis(Vector3.BACK, temps * 12.0 + t.tour)
		elif t.genre in ["vent", "vague"]: b = b.scaled(Vector3.ONE * minf(1.0, 0.4 + t.age * 4.0))
		if FXPlus.LUEURS.has(t.genre): b = plus.base(t, b)
		mm.set_instance_transform(i, Transform3D(b, p))
		mm.set_instance_color(i, Color(1, 1, 1, minf(1.0, t.reste * 0.6)) if t.genre in ["vent", "vague"] else Color.WHITE)
		if nl < 60:
			var coul: Color = {"braise": Color("ff7a1f"), "epine": Color("ffdf9e"), "plume": Color("b79bff"), "lueur": Color("ffe25a"), "bulle": Color("3fe0b0"), "spore": Color("ff5a72"), "crachat": Color("ff9a6a"), "echarde": Color("ff6a1a"), "vent": Color("cfeaff"),
				"noisette": Color("ff9a3a"), "marron": Color("ff9a3a"), "eau": Color("3fc8ff"), "vague": Color("6fdcff"), "dague": Color("5a6ad8"), "aiguille": Color("ff8fc4"), "cocon": Color("ffd8ec"), "trait": Color("9dff5a"), "lune": Color("a8ffd8")}.get(t.genre, FXPlus.LUEURS.get(t.genre, Color.WHITE))
			coul.a = 0.6 if t.genre in ["epine", "plume", "vent", "eau", "aiguille", "dague"] else (0.42 if t.genre in ["trait", "lune"] else 0.9)
			var e := {"lueur": 1.7, "bulle": 1.5, "braise": 1.0, "spore": 1.3, "trait": 1.2, "lune": 1.5, "vague": 3.0, "cocon": 1.2}.get(t.genre, FXPlus.TAILLES.get(t.genre, 0.8)) as float
			lu.set_instance_transform(nl, Transform3D(Basis().scaled(Vector3.ONE * e), p))
			lu.set_instance_color(nl, coul)
			nl += 1
		if no < 40:
			om.set_instance_transform(no, Transform3D(Basis().scaled(Vector3.ONE * (0.55 if t.duree > 0.0 else 0.3)), Vector3(p.x, 0.04, p.z)))
			no += 1
	for g: String in _tirs: _tirs[g].multimesh.visible_instance_count = n.get(g, 0)
	om.visible_instance_count = no
	_nl = nl
	plus.suite_tirs()

var _nl := 0

func _montre_gouttes() -> void:
	var mm := _gouttes.multimesh
	var lu := _lueurs.multimesh
	var i := 0
	var nl := _nl
	var nc := 0
	for g in c.gouttes:
		if i >= 110: break
		var p := Vector3(g.pos.x, g.h, g.pos.y)
		if c.lien and g.arbre < 0 and g.vers == null: p -= Vector3(g.vit.x, g.vh, g.vit.y) * c.recule
		if g.genre == "couronne":
			if nc < 60:
				var ec := 1.0 if g.age < 11.0 or fmod(g.age, 0.3) < 0.18 else 0.01
				_couronnes.multimesh.set_instance_transform(nc, Transform3D(Basis(Vector3.UP, temps * 2.4 + g.pos.x).scaled(Vector3.ONE * ec), p + Vector3(0, 0.15 + 0.08 * sin(temps * 3.0 + g.pos.x), 0)))
				_couronnes.multimesh.set_instance_color(nc, Color.WHITE)
				nc += 1
				if nl < 150:
					lu.set_instance_transform(nl, Transform3D(Basis().scaled(Vector3.ONE * 1.3), p))
					lu.set_instance_color(nl, Color(Donnees.ALLIE if g.camp == 0 else Donnees.ADVERSE, 0.5))
					nl += 1
			continue
		var e := 1.0
		if g.arbre >= 0:
			var but := (c.boss.p3(2.6) if c.mode == "final" else c.arene.arbres[mini(g.arbre, c.arene.arbres.size() - 1)] + Vector3(0, 1.0 + c.stades[g.arbre] * 0.8, 0))
			p = g.de.lerp(but, g.t * g.t * (3 - 2 * g.t)) + Vector3(0, sin(g.t * PI) * 1.6, 0)
			e = 1.0 - g.t * 0.5
		elif g.sol: p.y += 0.12 + 0.1 * sin(temps * 3.0 + g.pos.x * 2.0)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, temps * 1.8 + g.pos.y).scaled(Vector3.ONE * e), p))
		mm.set_instance_color(i, Color.WHITE)
		i += 1
		if nl < 150:
			lu.set_instance_transform(nl, Transform3D(Basis().scaled(Vector3.ONE * (1.25 + 0.15 * sin(temps * 5.0 + g.pos.x))), p))
			lu.set_instance_color(nl, Color(1.0, 0.68, 0.16, 0.55))
			nl += 1
	for a in c.acteurs:
		if a.gouttes == 0 or not a.vivant or a.voile < 0.3 and not c.ami(a.equipe): continue
		for k in a.gouttes:
			if i >= 110: break
			var an := TAU * k / a.gouttes + temps * 1.5
			var ray := 0.55 + 0.035 * a.gouttes
			var p := a.p3(1.15 + 0.1 * sin(temps * 4.0 + k * 1.7)) + Vector3(cos(an) * ray, 0, sin(an) * ray)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, an).scaled(Vector3.ONE * 0.58), p))
			mm.set_instance_color(i, Color.WHITE)
			i += 1
		if nl < 150:
			lu.set_instance_transform(nl, Transform3D(Basis().scaled(Vector3.ONE * (2.0 + 0.22 * a.gouttes)), a.p3(1.0)))
			lu.set_instance_color(nl, Color(1.0, 0.66, 0.14, 0.14 + 0.04 * a.gouttes))
			nl += 1
	if _couronnes:
		for a in c.acteurs:
			if nc >= 60 or not a.vivant or a.fixe or a.couronnes < 1 or a.voile < 0.3 or not (a.corps is Corps): continue
			var e := 0.75 + 0.09 * a.couronnes
			_couronnes.multimesh.set_instance_transform(nc, Transform3D(Basis(Vector3.UP, temps * 1.2).scaled(Vector3.ONE * e), a.p3(a.corps.hauteur + 0.12 + 0.05 * sin(temps * 3.0))))
			_couronnes.multimesh.set_instance_color(nc, Color.WHITE)
			nc += 1
		_couronnes.multimesh.visible_instance_count = nc
	mm.visible_instance_count = i
	lu.visible_instance_count = nl

func _montre_acteurs(dt: float) -> void:
	for a in c.acteurs:
		if not _anneaux.has(a):
			var m := _forme(3, a.couleur())
			_taille(m, Vector2.ONE * (a.rayon * 1.5 + 0.15))
			_par(m, "a", 1.0 if a.humain else 0.0)
			_anneaux[a] = m
		var m: MeshInstance3D = _anneaux[a]
		m.visible = a.vivant and c.phase != "fin" and a.voile > 0.25 and not a.actes.get("sous_terre", false)
		m.position = Vector3(a.pos.x + a.decal.x, 0.06, a.pos.y + a.decal.y)
		if a.humain: m.rotation.y = a.regard
		var inv := a.vivant and a.invuln > 0.0 and not a.fixe
		if a.bouclier > 0.0 or inv:
			if not a.has_meta("dome"):
				var d := MeshInstance3D.new()
				var bo := SphereMesh.new()
				bo.radius = 1.25
				bo.height = 2.5
				bo.radial_segments = 40
				bo.rings = 20
				d.mesh = bo
				d.material_override = _mat_bulle(Color("b9ff6a"))
				d.position.y = 0.9
				a.add_child(d)
				a.set_meta("dome", d)
			a.get_meta("dome").visible = true
			var dm: MeshInstance3D = a.get_meta("dome")
			dm.scale = Vector3.ONE * (0.7 + 0.35 * minf(1.0, a.bouclier / (a.pv_max * 0.42))) if a.bouclier > 0.0 else Vector3.ONE * (0.92 + 0.04 * sin(temps * 9.0))
			(dm.material_override as ShaderMaterial).set_shader_parameter("teinte", Color("b9ff6a") if a.bouclier > 0.0 else Color("6fc4ff"))
		elif a.has_meta("dome"): a.get_meta("dome").visible = false
	for a in _anneaux.keys():
		if not is_instance_valid(a) or a.is_queued_for_deletion():
			_anneaux[a].queue_free()
			_anneaux.erase(a)

# ------------------------------------------------------------ particules

const RECETTES := {
	# n, vie, vitesse min, max, gravité, taille, ouverture, image, additif
	"feuille": [10, 0.9, 2.5, 6.0, -7.0, 0.34, 70.0, "feuille", false],
	"petale": [16, 1.8, 2.0, 6.0, -3.5, 0.3, 80.0, "petale", false],
	"flamme": [12, 0.6, 2.0, 5.5, 1.5, 0.62, 75.0, "flamme", false],
	"etincelle": [10, 0.4, 3.0, 8.0, -9.0, 0.3, 60.0, "etoile", true],
	"bouffee": [7, 0.55, 1.0, 3.0, 1.2, 0.8, 80.0, "bouffee", false],
	"eau": [14, 0.6, 3.0, 7.0, -14.0, 0.3, 50.0, "goutte", false],
	"terre": [9, 0.6, 2.5, 6.0, -14.0, 0.28, 45.0, "caillou", false],
	"bulle": [9, 0.7, 1.0, 3.5, 1.5, 0.34, 90.0, "bulle", false],
	"eclair": [1, 0.1, 0.0, 0.0, 0.0, 1.6, 0.0, "etoile", true],
	"soin": [6, 0.8, 0.8, 1.8, 1.5, 0.26, 40.0, "etoile", true],
	"bois": [9, 0.7, 2.5, 6.0, -13.0, 0.3, 60.0, "trait", false]}

func _particules(g: String, p: Vector3, col: Color, dir := Vector3.UP, taille := 1.0) -> void:
	if not _bassins.has(g): _bassins[g] = {"l": [], "i": 0}
	var b: Dictionary = _bassins[g]
	var q: Array = RECETTES[g]
	var n: CPUParticles3D
	if b.l.size() < 7:
		n = CPUParticles3D.new()
		n.one_shot = true
		n.emitting = false
		n.explosiveness = 0.95
		n.amount = q[0]
		n.lifetime = q[1]
		n.initial_velocity_min = q[2]
		n.initial_velocity_max = q[3]
		n.gravity = Vector3(0, q[4], 0)
		n.spread = q[6]
		n.scale_amount_min = 0.6
		n.scale_amount_max = 1.15
		n.damping_min = 1.0
		n.damping_max = 3.0
		n.angle_min = -180.0 if g not in ["eau", "flamme"] else 0.0
		n.angle_max = 180.0 if g not in ["eau", "flamme"] else 0.0
		n.angular_velocity_min = -260.0 if g in ["feuille", "petale", "terre", "bois"] else 0.0
		n.angular_velocity_max = 260.0 if g in ["feuille", "petale", "terre", "bois"] else 0.0
		n.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		n.emission_sphere_radius = 0.25 if g != "eclair" else 0.0
		var cu := Curve.new()
		if g == "bouffee":
			cu.add_point(Vector2(0, 0.35)); cu.add_point(Vector2(0.3, 1.0)); cu.add_point(Vector2(1, 0.0))
		else:
			cu.add_point(Vector2(0, 0.8)); cu.add_point(Vector2(0.15, 1.0)); cu.add_point(Vector2(1, 0.0))
		n.scale_amount_curve = cu
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if q[8] else BaseMaterial3D.BLEND_MODE_MIX
		m.albedo_texture = tex(q[7])
		m.vertex_color_use_as_albedo = true
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		n.mesh = _quad(q[5])
		n.mesh.surface_set_material(0, m)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		b.l.append(n)
	else:
		n = b.l[b.i % b.l.size()]
		b.i += 1
	n.position = p
	n.direction = dir
	n.color = col
	n.scale = Vector3.ONE * taille
	n.restart()

func poussiere(p: Vector3, _n := 7) -> void: _particules("bouffee", p, Color(0.93, 0.88, 0.76, 0.9))
func terre(p: Vector3, n := 5) -> void:
	_particules("terre", p + Vector3(0, 0.1, 0), Color("8a6244"), Vector3.UP, 1.5 if n > 8 else 1.0)
	if n > 8: _particules("bouffee", p, Color("c9a684"), Vector3.UP, 1.5)
func plouf(p: Vector3) -> void:
	_particules("eau", p, Color("8fe6ff"), Vector3.UP, 1.6)
	_particules("bouffee", p, Color("d8f7ff"), Vector3.UP, 1.5)

func impact(t: Combat.Tir, a: Acteur) -> void:
	var p := Vector3(t.pos.x, t.h, t.pos.y)
	var r := Vector3(-t.dir.x, 0.9, -t.dir.y)
	match t.genre:
		"braise": _particules("etincelle", p, Color("ffa13a"), r)
		"epine", "echarde": _particules("bois", p, Color("e8cfa0"), r)
		"plume": _particules("etincelle", p, Color("cdb8ff"), r, 1.3)
		"lueur": _particules("etincelle", p, Color("fff08a"), r, 1.2)
		"crachat": _particules("bouffee", p, Color("ff9fa8"), r, 0.6)
		"noisette": _particules("etincelle", p, Color("ffb45a"), r, 1.1)
		"eau": _particules("eau", p, Color("9fecff"), r, 0.55)
		"dague": _particules("etincelle", p, Color("9fb0ff"), r, 0.9)
		"aiguille", "cocon": _particules("bouffee", p, Color("fff0f8"), r, 0.55)
		"trait": _particules("feuille", p, Color("b8ff7a"), r, 0.7)
		"lune": _particules("etincelle", p, Color("d8ffe9"), r, 1.0)
		_: plus.impact(t, p, r)
	if a: _particules("eclair", p, Color(1, 0.95, 0.8), Vector3.UP, 0.8)

func fin_tir(t: Combat.Tir) -> void:
	if t.genre in ["plume", "lueur", "crachat"]: _particules("bouffee", Vector3(t.pos.x, t.h, t.pos.y), Color(1, 1, 1, 0.6), Vector3.UP, 0.4)

func eclate(t: Combat.Tir) -> void:
	var p := Vector3(t.but.x, 0.4, t.but.y)
	var col := Color("6fe8b8") if t.genre == "bulle" else Color("ff9a3c")
	if t.genre == "marron":
		anneau(Vector3(p.x, 0.1, p.z), t.r, col, 0.3)
		_particules("etincelle", p, Color("ffb84a"), Vector3.UP, 1.6)
		_particules("bouffee", p, Color("f3d9b0"), Vector3.UP, 1.1)
		return
	anneau(Vector3(p.x, 0.1, p.z), t.r, col, 0.35)
	_particules("bulle" if t.genre == "bulle" else "bois", p, Color("b8ffe6") if t.genre == "bulle" else Color("c98a4a"), Vector3.UP, 1.4)
	_particules("eau", p, col, Vector3.UP, 1.0)

func eclair(a: Acteur, dir: Vector2) -> void:
	var p: Vector3 = a.corps.bouche() if a.corps is Corps else a.p3(0.8)
	var col := Donnees.couleur(a.id)
	_particules("eclair", p, col.lightened(0.35), Vector3.UP, 0.9)
	if a.id in ["braise", "glouk", "aman"]: _particules("bouffee", p, col.lightened(0.6), Vector3(dir.x, 0.3, dir.y), 0.5)

func onde_poing(p: Vector3, dir: Vector2, portee: float, col: Color) -> void:
	var m := _forme(1, Color("eaffb0"))
	_taille(m, Vector2(portee, portee))
	m.position = Vector3(p.x, 0.12, p.z)
	m.rotation.y = atan2(dir.x, dir.y)
	_par(m, "a", 0.62)
	_sols.append({"m": m, "t": 0.0, "d": 0.2, "g": "fondu"})
	_particules("bouffee", p + Vector3(dir.x, 0, dir.y) * portee * 0.6 - Vector3(0, 0.5, 0), Color("dcd6b8"), Vector3(dir.x, 0.4, dir.y), 0.9)

func griffes(a: Acteur, dir: Vector2, portee: float, ouv: float) -> void:
	for k in 3:
		var m := MeshInstance3D.new()
		m.mesh = _arc(portee * (0.62 + 0.17 * k), 0.2, ouv)
		m.material_override = _mat_vent()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		m.position = a.p3(0.65 + 0.14 * k)
		m.rotation.y = atan2(dir.x, dir.y)
		_sols.append({"m": m, "t": -0.02 * k, "d": 0.2, "g": "griffe", "c": Color("ffe3f0")})

func _arc(r: float, l: float, ouv: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	for i in n + 1:
		var k := float(i) / n
		var an := lerpf(-ouv / 2, ouv / 2, k)
		var w := sin(k * PI) * l
		for b in 2:
			var q := r + w * (b - 0.5)
			st.set_color(Color(1, 1, 1, 0.95 * k + 0.05))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(sin(an) * q, 0, cos(an) * q))
		if i < n:
			var q := i * 2
			for x in [q, q + 1, q + 2, q + 2, q + 1, q + 3]: st.add_index(x)
	return st.commit()

func anneau(p: Vector3, r: float, col: Color, d: float) -> void:
	var m := _forme(4, col)
	_taille(m, Vector2(r, r))
	m.position = p
	_sols.append({"m": m, "t": 0.0, "d": d, "g": "onde"})

## Là où ça va tomber. En bleu quand c'est ton équipe qui tire.
func menace(p: Vector2, r: float, d: float, equipe := 1) -> void:
	var m := _forme(6, Color("4fb4ff") if c.ami(equipe) else Color("ff5a3a"))
	_taille(m, Vector2(r, r))
	m.position = Vector3(p.x, 0.07, p.y)
	_sols.append({"m": m, "t": 0.0, "d": d, "g": "menace"})

func racines(p: Vector2) -> void:
	var q := Vector3(p.x, 0.1, p.y)
	anneau(q, 2.1, Color("ff8a3a"), 0.4)
	_particules("terre", q, Color("6b4a35"), Vector3.UP, 2.0)
	_particules("bois", q, Color("ff9a4a"), Vector3.UP, 2.0)

## Éclair en zigzag le long des points, visible un instant.
func foudre(points: PackedVector3Array, ep := 1.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var oeil := cam.global_position
	var n := 0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var m := maxi(4, int(a.distance_to(b) / 0.7))
		var l := PackedVector3Array()
		for k in m + 1:
			var j := 0.0 if k == 0 or k == m else 0.32 * ep
			l.append(a.lerp(b, float(k) / m) + Vector3(randf_range(-j, j), randf_range(-j, j) * 0.6, randf_range(-j, j)))
		for couche in 2:
			var w := (0.34 if couche == 0 else 0.1) * ep
			var col := Color(0.35, 0.5, 1.0, 0.5) if couche == 0 else Color(1, 1, 1, 1)
			for k in m:
				var d := (l[k + 1] - l[k]).normalized()
				var s := d.cross((oeil - l[k]).normalized()).normalized() * w * 0.5
				for v: Vector3 in [l[k] - s, l[k] + s, l[k + 1] + s, l[k] - s, l[k + 1] + s, l[k + 1] - s]:
					st.set_color(col)
					st.add_vertex(v)
				n += 1
		_particules("etincelle", b, Color("a8c0ff"), Vector3.UP, 1.2)
	if n == 0: return
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var t := _mat_vent()
	t.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mi.material_override = t
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_sols.append({"m": mi, "t": 0.0, "d": 0.2, "g": "eclair"})

## Souffle de feu : un jet qui suit la gueule du héros.
func souffle(a: Acteur, dir: Vector2, portee: float, ouv: float, delai: float, dur: float) -> void:
	var q := CPUParticles3D.new()
	q.amount = 34
	q.lifetime = 0.42
	q.one_shot = false
	q.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	q.emission_sphere_radius = 0.12
	q.direction = Vector3(dir.x, 0.03, dir.y)
	q.spread = rad_to_deg(ouv) * 0.85
	q.flatness = 0.75
	q.gravity = Vector3(0, 1.4, 0)
	q.initial_velocity_min = portee / 0.42 * 0.8
	q.initial_velocity_max = portee / 0.42 * 1.1
	q.damping_min = 2.0
	q.damping_max = 5.0
	q.angle_min = -180.0
	q.angle_max = 180.0
	var cu := Curve.new()
	cu.add_point(Vector2(0, 0.25)); cu.add_point(Vector2(0.55, 1.0)); cu.add_point(Vector2(1, 0.35))
	q.scale_amount_curve = cu
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.97, 0.7, 1), Color(1.0, 0.72, 0.18, 0.95), Color(0.98, 0.34, 0.08, 0.8), Color(0.45, 0.12, 0.08, 0.0)])
	q.color_ramp = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex("bouffee")
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	q.mesh = _quad(1.25)
	q.mesh.surface_set_material(0, m)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.emitting = false
	add_child(q)
	_sols.append({"m": q, "t": -delai, "d": dur + 0.5, "g": "souffle", "a": a, "stop": dur})

func fumee(p: Vector3, col: Color) -> void:
	_particules("bouffee", p, col, Vector3.UP, 1.8)
	_particules("feuille", p, col.lightened(0.15), Vector3.UP, 1.1)

var _touffe: Mesh
## Racines qui percent le sol puis se retirent.
## Racines qui jaillissent : tiges tordues, écorce en bas, pousse verte au bout, quelques feuilles.
func _ronces() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := RandomNumberGenerator.new()
	g.seed = 12
	var nb := 0
	for i in 7:
		var an := i * TAU / 7 + g.randf_range(-0.25, 0.25)
		var haut := g.randf_range(1.0, 1.75)
		var gros := g.randf_range(0.11, 0.17)
		var tord := g.randf_range(1.6, 3.0) * (1 if i % 2 else -1)
		var dehors := Vector3(cos(an), 0, sin(an))
		var axe := func(k: float) -> Vector3:
			var e := dehors.rotated(Vector3.UP, tord * k)
			return dehors * 0.26 + e * (0.12 + 0.42 * sin(k * 2.6)) + Vector3(0, haut * (1.25 * k - 0.32 * k * k * k), 0)
		for s in 10:
			var k := s / 9.0
			var c0: Vector3 = axe.call(k)
			var d: Vector3 = ((axe.call(k + 0.05) as Vector3) - c0).normalized()
			var u := d.cross(Vector3(0.3, 0.2, 1)).normalized()
			var v := d.cross(u)
			for q in 7:
				var a := TAU * q / 6
				var n := u * cos(a) + v * sin(a)
				st.set_color(Color("4a2f1e").lerp(Color("7d5a35"), 0.6 * float(q % 2)).lerp(Color("7ec83c"), smoothstep(0.45, 0.95, k)))
				st.set_normal(n)
				st.add_vertex(c0 + n * gros * (1.0 - 0.93 * pow(k, 1.4)) * (1.0 + 0.16 * sin(s * 2.3 + q)))
		for s in 9:
			for q in 6:
				var x := nb + s * 7 + q
				for w in [x, x + 7, x + 1, x + 1, x + 7, x + 8]: st.add_index(w)
		nb += 70
		for f in 3:
			var k := 0.45 + 0.2 * f
			var c0: Vector3 = axe.call(k)
			var l := dehors.rotated(Vector3.UP, tord * k + f * 2.2) + Vector3(0, 0.35, 0)
			var t := l.cross(Vector3.UP).normalized() * 0.09
			for z in [[c0, "4f9a2a"], [c0 + l * 0.17 + t, "8fdc4a"], [c0 + l * 0.38, "c4f07a"], [c0 + l * 0.17 - t, "6cbf38"]]:
				st.set_color(Color(z[1]))
				st.set_normal(Vector3.UP)
				st.add_vertex(z[0])
			for w in [0, 1, 2, 0, 2, 3]: st.add_index(nb + w)
			nb += 4
	return st.commit()

func racine(p: Vector2, r: float) -> void:
	if _touffe == null: _touffe = _ronces()
	var m := MeshInstance3D.new()
	m.mesh = _touffe
	var t := StandardMaterial3D.new()
	t.vertex_color_use_as_albedo = true
	t.vertex_color_is_srgb = true
	t.roughness = 0.8
	t.rim_enabled = true
	t.rim = 0.5
	t.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = t
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position = Vector3(p.x, 0, p.y)
	m.rotation.y = randf() * TAU
	m.scale = Vector3.ONE * 0.01
	_sols.append({"m": m, "t": 0.0, "d": 1.5, "g": "racine", "r": r})
	_particules("terre", m.position, Color("6b4a35"), Vector3.UP, 0.9)

func ko(a: Acteur) -> void:
	var p := a.p3(0.8)
	var col := Donnees.couleur(a.id)
	if a.sec:
		_particules("bois", p, Color("7a5a44"), Vector3.UP, 1.4 + a.rayon)
		_particules("etincelle", p, Color("ff9a3c"), Vector3.UP, 1.5)
	else:
		_particules("feuille", p, col.lightened(0.15), Vector3.UP, 1.5)
		_particules("etincelle", p, a.couleur(), Vector3.UP, 1.4)
	_particules("bouffee", p, Color(1, 1, 1, 0.9), Vector3.UP, 1.3)

func retour(a: Acteur) -> void:
	anneau(a.p3(0.1), 1.6, a.couleur(), 0.6)
	_particules("feuille", a.p3(0.3), Color("9fe06a"), Vector3.UP, 1.0)

func super_debut(a: Acteur) -> void:
	anneau(a.p3(0.1), 1.8, Donnees.SEVE, 0.4)
	_particules("etincelle", a.p3(1.0), Donnees.SEVE, Vector3.UP, 1.3)

func prise(a: Acteur) -> void: _particules("etincelle", a.p3(1.3), Donnees.SEVE, Vector3.UP, 0.7)
func seve(p: Vector3) -> void: _particules("etincelle", p, Donnees.SEVE, Vector3.UP, 0.9)
func cosse(p: Vector3) -> void:
	_particules("feuille", p, Color("e8584a"), Vector3.UP, 1.1)
	_particules("bouffee", p, Color("fff0d0"), Vector3.UP, 0.8)
func stade(p: Vector3, col: Color) -> void:
	anneau(p + Vector3(0, 0.12, 0), 6.0, col, 0.9)
	anneau(p + Vector3(0, 0.14, 0), 4.0, Donnees.SEVE, 0.7)
	_particules("feuille", p + Vector3(0, 2, 0), Color("a6e35a"), Vector3.UP, 2.2)
	_particules("petale", p + Vector3(0, 2.5, 0), col.lightened(0.3), Vector3.UP, 1.6)

var _soins := {}
func soin(a: Acteur) -> void:
	if temps - float(_soins.get(a, -1.0)) < 0.35: return
	_soins[a] = temps
	_particules("soin", a.p3(0.6), Color("9dff7a"), Vector3.UP, 1.1)

func nombre(a: Acteur, n: float, col: Color) -> void:
	for x in nombres:
		if x.a == a and x.t < 0.14 and x.c == col:
			x.v += n
			x.t = 0.0
			return
	if nombres.size() > 26: nombres.pop_front()
	nombres.append({"a": a, "p": a.p3(1.9 if not a.sec else 1.3 + a.rayon), "v": n, "c": col, "t": 0.0, "dx": randf_range(-0.5, 0.5)})

func rebond(n: Node3D, de: float, vers: float) -> void:
	if n == null: return
	for r in _rebonds:
		if r.n == n: _rebonds.erase(r); break
	_rebonds.append({"n": n, "de": de, "v": vers, "t": 0.0})

func zone_refait(z: Combat.Zone) -> void:
	plus.zone(z)

func zone(z: Combat.Zone) -> void:
	if z.genre in FXPlus.ZONES:
		plus.zone(z)
		return
	var n := Node3D.new()
	add_child(n)
	n.position = Vector3(z.pos.x, 0, z.pos.y)
	var m := _forme(5 if z.genre == "feu" else 2, {"feu": Color("ff6a1a"), "eclipse": Color("7c86ff"), "spores": Color("c9a0ff") if c.ami(z.equipe) else Donnees.ADVERSE, "halo": Color("fff08a")}[z.genre])
	remove_child(m)
	n.add_child(m)
	m.position.y = 0.08
	_taille(m, Vector2(z.r, z.r))
	var x := {"n": n, "m": m, "g": z.genre, "z": z, "p": []}
	if z.genre in ["halo", "eclipse"]:
		var d := MeshInstance3D.new()
		d.mesh = _boule(1.0)
		d.mesh.radial_segments = 32
		d.mesh.rings = 16
		d.material_override = _mat_bulle(Color("ffe98a") if z.genre == "halo" else Color("6a70ff"))
		(d.material_override as ShaderMaterial).set_shader_parameter("force", 0.5 if z.genre == "halo" else 0.95)
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(d)
		x["d"] = d
	else:
		var q := CPUParticles3D.new()
		q.amount = 12 if z.genre == "spores" else 8
		q.lifetime = 1.1 if z.genre == "spores" else 0.6
		q.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		q.emission_sphere_radius = z.r * 0.7
		q.direction = Vector3.UP
		q.spread = 20.0
		q.gravity = Vector3(0, 0.6 if z.genre == "spores" else 3.0, 0)
		q.initial_velocity_min = 0.2
		q.initial_velocity_max = 0.8
		q.angle_min = -180.0
		q.angle_max = 180.0
		q.scale_amount_min = 0.6
		q.scale_amount_max = 1.2
		var cu := Curve.new()
		cu.add_point(Vector2(0, 0.1)); cu.add_point(Vector2(0.35, 1.0)); cu.add_point(Vector2(1, 0.0))
		q.scale_amount_curve = cu
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_texture = tex("bouffee" if z.genre == "spores" else "goutte")
		mt.vertex_color_use_as_albedo = true
		mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mt.billboard_keep_scale = true
		if z.genre == "feu": q.angle_min = 0.0; q.angle_max = 0.0
		q.mesh = _quad(1.15 if z.genre == "spores" else 0.6)
		q.mesh.surface_set_material(0, mt)
		q.color = (Color(0.86, 0.76, 1.0, 0.6) if c.ami(z.equipe) else Color(1.0, 0.66, 0.66, 0.6)) if z.genre == "spores" else Color("ffb03a")
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(q)
		q.position.y = 0.35
		x["q"] = q
	_zones[z] = x

func zone_fin(z: Combat.Zone) -> void:
	if plus.zone_fin(z): return
	if not _zones.has(z): return
	var x: Dictionary = _zones[z]
	_zones.erase(z)
	if x.has("q"): x.q.emitting = false
	_sols.append({"m": x.n, "t": 0.0, "d": 0.8, "g": "zone", "x": x})

func _anime(dt: float) -> void:
	for z in _zones:
		var x: Dictionary = _zones[z]
		var k := minf(1.0, z.age / 0.25)
		k = 1.0 - pow(1.0 - k, 3.0)
		_par(x.m, "t", temps)
		if x.g == "feu": _par(x.m, "a", k)
		x.m.scale = Vector3(z.r * k, 1, z.r * k)
		if x.has("d"): x.d.scale = Vector3.ONE * z.r * k * (1.0 + 0.015 * sin(temps * 6.0))
	var i := 0
	while i < _sols.size():
		var s: Dictionary = _sols[i]
		s.t += dt
		var k := clampf(s.t / s.d, 0.0, 1.0)
		match s.g:
			"onde", "menace": _par(s.m, "a", k)
			"fondu": _par(s.m, "teinte", Color(0.92, 1.0, 0.7, 1.0 - k))
			"eclair": (s.m.material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, (1.0 - k) * (1.0 if fmod(s.t, 0.07) < 0.045 else 0.45))
			"souffle":
				if is_instance_valid(s.a) and s.a.vivant:
					s.m.position = s.a.corps.bouche() if s.a.corps is Corps else s.a.p3(0.8)
					s.m.emitting = s.t >= 0.0 and s.t < s.stop
				else: s.m.emitting = false
			"racine":
				var e: float = minf(1.0, s.t / 0.12) * (1.0 + 0.25 * exp(-9.0 * s.t) * sin(30.0 * s.t)) * clampf((s.d - s.t) / 0.3, 0.0, 1.0)
				s.m.scale = Vector3(s.r, s.r * maxf(0.01, e), s.r)
			"griffe":
				var q: Color = s.c
				q.a = 1.0 - k * k
				(s.m.material_override as StandardMaterial3D).albedo_color = q
				s.m.scale = Vector3.ONE * (0.8 + 0.25 * k)
			"zone":
				s.x.m.scale *= Vector3(1.0 - dt * 7.0, 1, 1.0 - dt * 7.0)
				if s.x.has("d"): s.x.d.scale *= 1.0 - dt * 6.0
		if s.t >= s.d:
			s.m.queue_free()
			_sols.remove_at(i)
		else: i += 1
	i = 0
	while i < _rebonds.size():
		var r: Dictionary = _rebonds[i]
		if not is_instance_valid(r.n):
			_rebonds.remove_at(i)
			continue
		r.t += dt
		var k := 1.0 - exp(-6.0 * r.t) * cos(18.0 * r.t)
		var e: float = lerpf(r.de, r.v, k)
		r.n.scale = Vector3(e, e * (2.0 - k) if r.de > 0.5 else e, e) if r.t < 0.8 else Vector3.ONE * float(r.v)
		if r.t >= 0.8: _rebonds.remove_at(i)
		else: i += 1
	i = 0
	while i < nombres.size():
		nombres[i].t += dt
		if nombres[i].t > 0.85: nombres.remove_at(i)
		else: i += 1

# ------------------------------------------------------------ visée du joueur

func montre_visee(a: Acteur, dir: Vector2, dist: float, sup: bool) -> void:
	var s := a.s
	if sup and s.super == "copie": s = Donnees.HEROS[Bestiaire.modele(c, a)]
	var col := Donnees.SEVE if sup else Color(1, 1, 1)
	var g: String = {"ruee": "ligne", "boule": "ligne", "grondement": "disque", "bond": "cible", "tunnel": "disque", "bourrasque": "ligne", "halo": "disque", "rejeton": "cible",
		"averse": "cible", "deferlante": "ligne", "ombre": "disque", "cocon": "ligne", "racines": "ligne", "foudre": "cible", "meteore": "cible", "eclipse": "cible",
		"barrage": "cible", "express": "disque", "bal": "disque", "ruche": "cible", "aimant": "cible", "nuee": "disque", "toupie": "disque", "roue": "cone", "coupes": "ligne", "renaissance": "ligne", "maelstrom": "cible", "lune": "disque"}[s.super] if sup else {"eventail": "cone", "onde": "cone", "balayage": "cone", "rafale": "ligne", "plume": "ligne", "rayon": "ligne", "cloche": "cible", "nuage": "cible",
		"ricochet": "ligne", "jet": "ligne", "dagues": "cone", "aiguille": "ligne", "traits": "cone", "arc": "cone", "souffle": "cone", "lunes": "cone",
		"scie": "ligne", "ruade": "cone", "note": "ligne", "essaim": "cone", "rivet": "ligne", "cri": "cone", "langue": "ligne", "galet": "ligne", "eventoeil": "cone", "iai": "ligne", "remiges": "cone", "tentacule": "ligne", "croc": "cone"}[s.genre]
	var porte: bool = not sup and c.regles != null and not c.regles.peut_tirer(a)
	if porte: g = "ligne"
	var portee: float = s.super_portee if sup else s.portee
	if porte: portee = maxf(2.5, dist)
	visee.visible = g in ["ligne", "cone"]
	visee2.visible = g in ["cible", "disque"]
	var p := a.pos + a.decal
	if g == "ligne":
		var l := {"ruee": 0.8, "boule": 0.7, "bourrasque": 1.5, "deferlante": 1.6, "racines": 0.95, "cocon": 0.45, "coupes": 1.15, "renaissance": 1.6}.get(s.super, 0.4) as float if sup else {"scie": 0.42, "note": 0.75, "galet": 0.62, "tentacule": 0.95, "iai": 0.34}.get(s.genre, 0.28) as float
		var L := portee
		var x := 0.4
		while x < portee and not (sup and s.super in ["boule", "racines", "renaissance"] or not sup and s.genre in Bestiaire.PASSE_MURS):
			if c.arene.mur(p + dir * x) < 0.05 and c.arene.mur(p) > 0.1:
				L = x
				break
			x += 0.2
		_par(visee, "forme", 0)
		_par(visee, "a", l)
		_taille(visee, Vector2(l + 0.1, L / 2 + 0.05))
		visee.position = Vector3(p.x + dir.x * L / 2, 0.09, p.y + dir.y * L / 2)
	elif g == "cone":
		_par(visee, "forme", 1)
		_par(visee, "a", {"eventail": s.ouverture * 0.55, "onde": s.ouverture, "balayage": s.ouverture / 2, "dagues": s.ouverture * 0.6, "traits": s.ouverture * 0.6, "arc": s.ouverture, "souffle": s.ouverture, "lunes": s.ouverture * 0.7}.get(s.genre, s.ouverture * (0.6 if int(s.n) > 1 else 1.0)) if not sup else 0.62)
		_taille(visee, Vector2(portee, portee))
		visee.position = Vector3(p.x, 0.09, p.y)
	elif g == "cible":
		var r: float = ({"bond": 3.1, "rejeton": 0.9, "averse": 3.4, "foudre": 2.7, "meteore": 3.0, "eclipse": 3.9, "barrage": 2.4, "ruche": 2.5, "aimant": 4.3, "maelstrom": 4.0}[s.super] if sup else s.r)
		var q := p + dir * clampf(dist, 1.2, portee)
		if sup and s.super in ["bond", "rejeton", "foudre", "meteore"]: q = c.libre(q)
		_taille(visee2, Vector2(r, r))
		visee2.position = Vector3(q.x, 0.09, q.y)
	else:
		if sup: portee = {"toupie": 1.9, "nuee": 1.6, "lune": 3.2}.get(s.super, portee)
		_taille(visee2, Vector2(portee, portee))
		visee2.position = Vector3(p.x, 0.09, p.y)
	visee.rotation.y = atan2(dir.x, dir.y)
	_par(visee, "teinte", Color(col, 0.95))
	_par(visee2, "teinte", Color(col, 0.95))

func cache_visee() -> void:
	visee.visible = false
	visee2.visible = false
