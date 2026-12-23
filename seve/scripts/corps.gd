class_name Corps extends Node3D
## Corps animé d'un héros ou d'un Sec : modèle Blender, mélange haut/bas du corps, ressorts, éclats.
## Tant que persos/<id>.glb n'existe pas, une capsule colorée prend sa place avec la même API.

const GESTES_HAUT := ["tir", "touche", "depot"]          # jouables en courant
const GESTES_PLEIN := ["super", "super_fin", "apparition"] # tout le corps, puis retour au jeu
const SCENES := ["victoire", "defaite", "menu", "ko", "super_boucle"] # tiennent jusqu'à jouer("jeu")
const HAUT_DU_CORPS := ["torse", "tete", "machoire", "paupiere_g", "paupiere_d", "sourcil_g", "sourcil_d",
	"oreille_g", "oreille_d", "bras_g", "bras_d", "avant_bras_g", "avant_bras_d", "main_g", "main_d", "arme", "extra_1", "extra_2"]
const RESSORTS := {"queue_1": [120.0, 9.0], "queue_2": [80.0, 7.0], "queue_3": [55.0, 6.0], "oreille_g": [190.0, 10.0],
	"oreille_d": [190.0, 10.0], "extra_1": [110.0, 8.0], "extra_2": [70.0, 6.5]}
const REPLI := {"braise": Color("e8692a"), "pic": Color("8a6a4c"), "mousse": Color("6d9a3a"), "glouk": Color("58b64a"),
	"motte": Color("5d4a63"), "hulotte": Color("c9a06a"), "luce": Color("ffd23a"), "aman": Color("e03a3a")}

static var _fiches: Dictionary = {}
static var _nuanceurs: Array[Shader] = []

var id := ""
var hauteur := 1.7
var vitesse_course := 4.0   ## vitesse (m/s) à laquelle les pieds ne glissent pas
var reactif := true         ## faux : ressorts coupés (petits appareils)

var _pivot: Node3D
var _os: Skeleton3D
var _peaux: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _arbre: AnimationTree
var _lecteur: AnimationPlayer
var _racine: AnimationNodeBlendTree
var _durees := {}
var _cap := 0.0
var _torsion := 0.0
var _marche := 0.0
var _pas := 1.0
var _scene := 0.0
var _scene_but := 0.0
var _scene_nom := ""
var _voile := 1.0
var _eclat := 0.0
var _eclat_duree := 0.12
var _tourne := 0.0
var _mort := false
var _os_bouche := -1
var _bouche_loc := Vector3.INF
var _modif: Ressort

static func fiche(nom: String) -> Dictionary:
	if _fiches.is_empty() and FileAccess.file_exists("res://persos/fiches.json"):
		_fiches = JSON.parse_string(FileAccess.get_file_as_string("res://persos/fiches.json"))
	return _fiches.get(nom, {})

func _nuanceur(cache: bool) -> Shader:
	var cle := (1 if cache else 0) + (2 if id == "grand_sec" else 0)
	if _nuanceurs.is_empty():
		_nuanceurs.resize(4)
	if _nuanceurs[cle] == null:
		var s: Shader = load("res://scripts/perso.gdshader")
		if cle > 0:
			var t := Shader.new()
			var d := ("#define CACHE\n" if cle & 1 else "") + ("#define DEUX\n" if cle & 2 else "")
			t.code = s.code.replace("shader_type spatial;", "shader_type spatial;\n" + d)
			s = t
		_nuanceurs[cle] = s
	return _nuanceurs[cle]

static func creer(nom: String, habillage := 0) -> Corps:
	var c := Corps.new()
	c.id = nom
	c.name = nom
	c._batir(habillage)
	return c

func _batir(habillage: int) -> void:
	_pivot = Node3D.new()
	add_child(_pivot)
	var chemin := "res://persos/%s.glb" % id
	if not ResourceLoader.exists(chemin):
		_batir_repli()
		return
	var f := fiche(id)
	hauteur = f.get("hauteur", 1.7)
	vitesse_course = f.get("vitesse_course", 4.0)
	var m: Node3D = (load(chemin) as PackedScene).instantiate()
	_pivot.add_child(m)
	var tex: Texture2D
	for k in [habillage, 0]:
		var ct := "res://persos/%s_%d.webp" % [id, k]
		if ResourceLoader.exists(ct):
			tex = load(ct)
			break
	var mat := ShaderMaterial.new()
	mat.shader = _nuanceur(false)
	mat.set_shader_parameter("peinture", tex)
	_mats = [mat]
	for n in m.find_children("*", "MeshInstance3D", true, false):
		n.material_override = mat
		n.extra_cull_margin = 0.6
		_peaux.append(n)
	_os = m.find_children("*", "Skeleton3D", true, false)[0]
	_lecteur = m.find_children("*", "AnimationPlayer", true, false)[0]
	_os_bouche = _os.find_bone("canon")
	if id == "grand_sec":
		_os_feuilles = _os.find_bone("extra_2")
		if habillage == 1:
			feuillage = 1.0
	_monter_arbre()
	_modif = Ressort.new()
	_modif.corps = self
	_os.add_child(_modif)
	_modif.preparer(f.get("ressorts", []))

func _monter_arbre() -> void:
	for a in _lecteur.get_animation_list():
		var an := _lecteur.get_animation(a)
		_durees[a] = an.length
		an.loop_mode = Animation.LOOP_LINEAR if a in ["attente", "course", "menu", "victoire", "defaite", "super_boucle"] else Animation.LOOP_NONE
	_racine = AnimationNodeBlendTree.new()
	var ajoute := func(nom: String, anim: String):
		var n := AnimationNodeAnimation.new()
		n.animation = anim
		_racine.add_node(nom, n)
	ajoute.call("attente", "attente")
	ajoute.call("course", "course")
	ajoute.call("a_haut", "tir")
	ajoute.call("a_plein", "super")
	ajoute.call("a_scene", "victoire")
	_racine.add_node("pas", AnimationNodeTimeScale.new())
	_racine.add_node("marche", AnimationNodeBlend2.new())
	var haut := AnimationNodeOneShot.new()
	haut.filter_enabled = true
	for b in HAUT_DU_CORPS:
		haut.set_filter_path(NodePath(_chemin_os() + ":" + b), true)
	haut.fadein_time = 0.03
	haut.fadeout_time = 0.14
	_racine.add_node("haut", haut)
	var plein := AnimationNodeOneShot.new()
	plein.fadein_time = 0.05
	plein.fadeout_time = 0.16
	_racine.add_node("plein", plein)
	_racine.add_node("cale", AnimationNodeTimeSeek.new())
	_racine.add_node("scene", AnimationNodeBlend2.new())
	_racine.connect_node("pas", 0, "course")
	_racine.connect_node("marche", 0, "attente")
	_racine.connect_node("marche", 1, "pas")
	_racine.connect_node("haut", 0, "marche")
	_racine.connect_node("haut", 1, "a_haut")
	_racine.connect_node("plein", 0, "haut")
	_racine.connect_node("plein", 1, "a_plein")
	_racine.connect_node("cale", 0, "a_scene")
	_racine.connect_node("scene", 0, "plein")
	_racine.connect_node("scene", 1, "cale")
	_racine.connect_node("output", 0, "scene")
	_arbre = AnimationTree.new()
	_arbre.tree_root = _racine
	_lecteur.get_parent().add_child(_arbre)
	_arbre.anim_player = _arbre.get_path_to(_lecteur)
	_arbre.root_node = _arbre.get_path_to(_lecteur.get_node(_lecteur.root_node))
	_arbre.active = true
	# départ décalé : une équipe ne respire pas d'un seul souffle
	_arbre.advance(randf() * 2.0)

func _chemin_os() -> String:
	var a := _lecteur.get_animation("attente")
	for i in a.get_track_count():
		var p := str(a.track_get_path(i))
		if ":" in p:
			return p.get_slice(":", 0)
	return "Skeleton3D"

## À chaque image : vitesse monde (m/s) et angle de visée (rad, 0 = +Z).
func allure(vitesse: Vector3, regard: float) -> void:
	var dt := get_process_delta_time()
	var v := Vector2(vitesse.x, vitesse.z)
	var n := v.length()
	var cap := regard
	var sens := 1.0
	if n > 0.3:
		cap = atan2(v.x, v.y)
		if absf(angle_difference(cap, regard)) > 1.9:
			cap += PI
			sens = -1.0
	var ecart := clampf(angle_difference(cap, regard), -1.25, 1.25)
	if n > 0.3:
		cap = regard - ecart
	_cap = lerp_angle(_cap, cap, 1.0 - exp(-14.0 * dt))
	_torsion = clampf(angle_difference(_cap, regard), -1.35, 1.35)
	_pivot.rotation.y = _cap
	_marche = move_toward(_marche, clampf(n / 1.2, 0.0, 1.0), dt * 9.0)
	_pas = lerpf(_pas, sens * clampf(n / vitesse_course, 0.55, 1.9), 1.0 - exp(-12.0 * dt))
	if _arbre:
		_arbre.set("parameters/marche/blend_amount", _marche)
		_arbre.set("parameters/pas/scale", _pas)

## tir, touche, depot (en courant) ; super, super_fin, apparition ; victoire, defaite, menu, super_boucle (tenus) ; jeu (retour).
func jouer(nom: String) -> void:
	if _arbre == null:
		_repli_geste(nom)
		return
	if nom == "jeu":
		_scene_but = 0.0
		_scene_nom = ""
		_mort = false
		return
	if not _durees.has(nom):
		return
	if nom in GESTES_HAUT:
		if nom == "touche" and _arbre.get("parameters/haut/active"):
			return
		(_racine.get_node("a_haut") as AnimationNodeAnimation).animation = nom
		_arbre.set("parameters/haut/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	elif nom in GESTES_PLEIN:
		_scene_but = 0.0
		_scene_nom = ""
		(_racine.get_node("a_plein") as AnimationNodeAnimation).animation = nom
		_arbre.set("parameters/plein/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	else:
		(_racine.get_node("a_scene") as AnimationNodeAnimation).animation = nom
		_arbre.set("parameters/cale/seek_request", 0.0)
		_scene_but = 1.0
		_scene_nom = nom

func duree(nom: String) -> float:
	return _durees.get(nom, 0.5)

func mourir() -> void:
	_mort = true
	jouer("ko")

func revivre() -> void:
	_mort = false
	_scene = 0.0
	_scene_but = 0.0
	_scene_nom = ""
	if _arbre:
		_arbre.set("parameters/scene/blend_amount", 0.0)
	else:
		_pivot.rotation.x = 0.0
	jouer("apparition")

func flash(c: Color, duree_ := 0.12) -> void:
	_eclat = 1.0
	_eclat_duree = maxf(duree_, 0.01)
	for m in _mats:
		m.set_shader_parameter("eclat", Color(c.r, c.g, c.b, 0.85))
		m.set_meta("c", c)

func opacite(a: float) -> void:
	a = clampf(a, 0.0, 1.0)
	if is_equal_approx(a, _voile):
		return
	var avant := _voile < 0.995
	_voile = a
	var cache := a < 0.995
	visible = a > 0.01
	for m in _mats:
		if avant != cache:
			m.shader = _nuanceur(cache)
		if cache:
			m.set_shader_parameter("voile", a)
	for p in _peaux:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if a < 0.6 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func contour(c: Color) -> void:
	for m in _mats:
		m.set_shader_parameter("equipe", Color(c.r, c.g, c.b, 1.0))

func lueur(f: float) -> void:
	for m in _mats:
		m.set_shader_parameter("lueur", f)

## Grand Sec : le feuillage est replié (os extra_2 à zéro) ; refleurir le déploie et change l'écorce.
var feuillage := 0.0
var _os_feuilles := -1
func refleurir(duree_ := 3.0) -> void:
	var ct := "res://persos/%s_1.webp" % id
	if ResourceLoader.exists(ct):
		for m in _mats:
			m.set_shader_parameter("peinture_2", load(ct))
		create_tween().tween_method(func(f: float):
			for m in _mats:
				m.set_shader_parameter("fondu", f), 0.0, 1.0, duree_)
	create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).tween_property(self, "feuillage", 1.0, duree_)

## Sortie du tir, en coordonnées monde.
func bouche() -> Vector3:
	if _os and _os_bouche >= 0 and is_inside_tree():
		# relevée dans le modificateur : hors de lui, Godot rend la pose sans torsion ni ressorts
		var p := _bouche_loc if _bouche_loc != Vector3.INF else _os.get_bone_global_pose(_os_bouche).origin
		return _os.global_transform * p
	return global_position + Vector3(sin(_cap + _torsion), 0, cos(_cap + _torsion)) * 0.6 + Vector3.UP * hauteur * 0.45

## Tourne tout le corps d'un coup (menus, apparition).
func orienter(angle: float) -> void:
	_cap = angle
	_torsion = 0.0
	if _pivot:
		_pivot.rotation.y = angle

func _process(dt: float) -> void:
	if _eclat > 0.0:
		_eclat = maxf(0.0, _eclat - dt / _eclat_duree)
		for m in _mats:
			var c: Color = m.get_meta("c", Color.WHITE)
			m.set_shader_parameter("eclat", Color(c.r, c.g, c.b, 0.85 * _eclat))
	if _arbre:
		if _scene != _scene_but:
			_scene = move_toward(_scene, _scene_but, dt * (14.0 if _mort else 8.0))
			_arbre.set("parameters/scene/blend_amount", _scene)
		# boule de Pic : la boucle tourne pour de vrai autour de l'axe des épaules
		if _scene_nom == "super_boucle" and id == "pic":
			_tourne = fmod(_tourne + dt * 17.0, TAU)
		elif _tourne > 0.0:
			_tourne = 0.0 if _tourne > TAU - 0.4 else _tourne + dt * 17.0
		if id == "pic":
			var h := 0.55
			_pivot.basis = Basis(Vector3.UP, _cap) * Basis(Vector3.RIGHT, _tourne)
			_pivot.position = Vector3(0, h, 0) - _pivot.basis * Vector3(0, h, 0) if _tourne > 0.0 else Vector3.ZERO

# ---------------------------------------------------------------- repli sans modèle
func _batir_repli() -> void:
	var m := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	var grand: float = {"grand_sec": 2.6, "sec_colosse": 1.5, "sec_rampant": 0.6}.get(id, 1.0)
	c.radius = 0.38
	c.height = 1.6
	m.mesh = c
	m.scale = Vector3.ONE * grand
	m.position.y = 0.8 * grand
	hauteur = 1.6 * grand
	var tete := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.12
	s.height = 0.24
	tete.mesh = s
	tete.position = Vector3(0, 0.45, 0.36)
	m.add_child(tete)
	_pivot.add_child(m)
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
	img.fill(REPLI.get(id, Color("6b4a3a")))
	var mat := ShaderMaterial.new()
	mat.shader = _nuanceur(false)
	mat.set_shader_parameter("peinture", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("lueur", 0.0)
	_mats = [mat]
	for n: MeshInstance3D in [m, tete]:
		n.material_override = mat
		_peaux.append(n)

func _repli_geste(nom: String) -> void:
	if not is_inside_tree():
		return
	var t := create_tween()
	match nom:
		"tir":
			t.tween_property(_pivot, "scale", Vector3(1.15, 0.88, 1.15), 0.05)
			t.tween_property(_pivot, "scale", Vector3.ONE, 0.18)
		"ko":
			t.tween_property(_pivot, "rotation:x", -PI / 2, 0.3)
		_:
			t.tween_property(_pivot, "scale", Vector3(0.9, 1.2, 0.9), 0.1)
			t.tween_property(_pivot, "scale", Vector3.ONE, 0.2)

# ---------------------------------------------------------------- torsion du buste et ressorts
class Ressort extends SkeletonModifier3D:
	var corps: Corps
	var _torse := -1
	var _liste: Array = []     # [os, raideur, frein, bout_local, position, vitesse]
	var _avant := 0

	func preparer(noms: Array) -> void:
		var s: Skeleton3D = get_parent()
		_torse = s.find_bone("torse")
		for n in noms:
			var o := s.find_bone(n)
			if o < 0:
				continue
			var r: Array = Corps.RESSORTS.get(n, [100.0, 8.0])
			var enfants := s.get_bone_children(o)
			var bout := Vector3(0, 0.25, 0)
			if enfants.size() > 0:
				bout = s.get_bone_rest(enfants[0]).origin
			_liste.append([o, r[0], r[1], bout, Vector3.INF, Vector3.ZERO])

	func _process_modification() -> void:
		var s := get_skeleton()
		_modifier(s)
		if corps._os_bouche >= 0:
			corps._bouche_loc = s.get_bone_global_pose(corps._os_bouche).origin

	func _modifier(s: Skeleton3D) -> void:
		var t := Time.get_ticks_usec()
		var dt := clampf((t - _avant) / 1e6, 0.001, 0.033)
		_avant = t
		if Engine.time_scale != 1.0:
			dt *= clampf(Engine.time_scale, 0.05, 1.0)
		if corps._os_feuilles >= 0:
			s.set_bone_pose_scale(corps._os_feuilles, Vector3.ONE * maxf(corps.feuillage, 0.001))
		var tw := corps._torsion * (1.0 - corps._scene)
		if absf(tw) > 0.001 and _torse >= 0:
			_pivoter(s, _torse, tw)   # tout au buste : l'arme vise exactement le regard
		if not corps.reactif or not is_inside_tree():
			return
		var g := s.global_transform
		var gi := g.affine_inverse()
		for r in _liste:
			var o: int = r[0]
			var pose := s.get_bone_global_pose(o)
			var but: Vector3 = g * (pose * (r[3] as Vector3))
			var x: Vector3 = r[4]
			var v: Vector3 = r[5]
			if x == Vector3.INF or x.distance_squared_to(but) > 1.0:
				x = but
				v = Vector3.ZERO
			v += (but - x) * float(r[1]) * dt
			v *= exp(-float(r[2]) * dt)
			x += v * dt
			var l: float = (r[3] as Vector3).length()
			var d := x - but
			if d.length() > l * 0.7:
				d = d.normalized() * l * 0.7
				x = but + d
			r[4] = x
			r[5] = v
			var a := (pose.basis * (r[3] as Vector3)).normalized()
			var b := (gi * x - pose.origin).normalized()
			if a.dot(b) < 0.99999:
				var q := Quaternion(a, b)
				var p := s.get_bone_parent(o)
				var pb := s.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis()
				s.set_bone_pose_rotation(o, (pb.inverse() * Basis(q) * pose.basis.orthonormalized()).get_rotation_quaternion())

	func _pivoter(s: Skeleton3D, o: int, angle: float) -> void:
		if o < 0:
			return
		var p := s.get_bone_parent(o)
		var pb := s.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis()
		var q := (pb.inverse() * Basis(Vector3.UP, angle) * pb).get_rotation_quaternion()
		s.set_bone_pose_rotation(o, q * s.get_bone_pose_rotation(o))
