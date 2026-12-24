class_name Objet extends Node3D
## Objets vedettes : escargot, noix, ressort, terrier, fruits, couronne, cosses surprises.
## Objet.creer("escargot") puis jouer("marche"). Regard et avant vers +Z, pied à y = 0.
## Exception : la noix, que le jeu fait rouler, a son origine en son centre (la poser à y = 0,4).
## Tant qu'un modèle manque, une bille dorée prend sa place avec la même API.

signal ouvert              ## cosses : l'instant exact où les valves cèdent
signal fini(anim: String)  ## fin d'une animation qui ne boucle pas

const D := "res://objets/"
const NOMS := ["escargot", "noix", "ressort", "terrier", "fruit_vitesse", "fruit_force", "fruit_bouclier", "couronne", "coffre_0", "coffre_1", "coffre_2"]
const BOUCLES := ["attente", "marche", "mange"]
const HALOS := {"noix": [Color(1.0, 0.72, 0.22, 0.5), 2.0], "fruit_vitesse": [Color(0.45, 1.0, 0.62, 0.55), 1.7], "fruit_force": [Color(1.0, 0.42, 0.16, 0.6), 1.7],
	"fruit_bouclier": [Color(0.55, 0.55, 1.0, 0.65), 1.7]}
const FLOTTANTS := ["noix", "fruit_vitesse", "fruit_force", "fruit_bouclier"]

static var _fiches: Dictionary = {}
static var _communs: Dictionary = {}   # nom -> matériau partagé

var nom := ""
var hauteur := 1.0
var vitesse_marche := 0.62   ## escargot : vitesse (m/s) à laquelle le pied ne glisse pas
var coeur: Node3D            ## cosses : d'où sort la lumière ; ailleurs, le milieu de l'objet
var anim := ""               ## animation en cours
var eclairage := true        ## cosses : halo et lueur intérieure gérés ici

var _pivot: Node3D
var _os: Skeleton3D
var _lecteur: AnimationPlayer
var _peaux: Array[MeshInstance3D] = []
var _mat: ShaderMaterial
var _propre := false
var _halo: MeshInstance3D
var _base := "attente"
var _t := 0.0
var _depuis := 0.0
var _instant := 0.0
var _ouvert := false
var _vague := 0.15
var _phase := 0.0
var _eclat := 0.0
var _eclat_duree := 0.12
var _eclat_c := Color.WHITE
var _regard: Regard
var _roule := 0.0

static func fiche(n: String) -> Dictionary:
	if _fiches.is_empty() and FileAccess.file_exists(D + "fiches.json"):
		_fiches = JSON.parse_string(FileAccess.get_file_as_string(D + "fiches.json"))
	return _fiches.get(n, {})

static func creer(n: String) -> Objet:
	var o := Objet.new()
	o.nom = n
	o.name = n
	o._batir()
	return o

func _batir() -> void:
	_pivot = Node3D.new()
	add_child(_pivot)
	var f := fiche(nom)
	hauteur = f.get("hauteur", 1.0)
	vitesse_marche = f.get("vitesse_marche", 0.62)
	_instant = f.get("instant", 0.0)
	_t = randf() * 6.0
	coeur = Node3D.new()
	coeur.name = "coeur"
	coeur.position.y = hauteur * 0.5
	var ch := D + nom + ".glb"
	if not ResourceLoader.exists(ch):
		_pivot.add_child(coeur)
		_repli()
		return
	var m: Node3D = (load(ch) as PackedScene).instantiate()
	_pivot.add_child(m)
	if nom.begins_with("fruit"): m.scale = Vector3.ONE * 1.2
	if not _communs.has(nom):
		var mat := ShaderMaterial.new()
		mat.shader = load(D + "objet.gdshader")
		mat.set_shader_parameter("peinture", load(D + nom + ".webp"))
		if f.has("lumiere"): mat.set_shader_parameter("lumiere", Color(f.lumiere))
		mat.set_shader_parameter("nervures", f.get("nervures", 0.0))
		mat.set_shader_parameter("battement", f.get("battement", 0.0))
		_communs[nom] = mat
	_mat = _communs[nom]
	for n in m.find_children("*", "MeshInstance3D", true, false):
		n.material_override = _mat
		n.extra_cull_margin = 0.8
		_peaux.append(n)
	var os_ := m.find_children("*", "Skeleton3D", true, false)
	if os_.size() > 0:
		_os = os_[0]
		_lecteur = m.find_children("*", "AnimationPlayer", true, false)[0]
		_lecteur.playback_default_blend_time = 0.18
		for a in _lecteur.get_animation_list():
			_lecteur.get_animation(a).loop_mode = Animation.LOOP_LINEAR if a in BOUCLES else Animation.LOOP_NONE
		_lecteur.animation_finished.connect(_sur_fin)
		var b := _os.find_bone("coeur")
		if b >= 0:
			coeur.position = Vector3.ZERO
			var at := BoneAttachment3D.new()
			at.bone_name = "coeur"
			_os.add_child(at)
			at.add_child(coeur)
		if nom == "escargot":
			_matiere_propre()
			_regard = Regard.new()
			_regard.objet = self
			_os.add_child(_regard)
	if coeur.get_parent() == null: _pivot.add_child(coeur)
	if HALOS.has(nom): _poser_halo(HALOS[nom][0], HALOS[nom][1])
	if _coffre():
		_matiere_propre()
		var l := Color(f.get("lumiere", "ffc85a"))
		_poser_halo(Color(l.r, l.g * l.g, l.b * l.b * l.b, 0.0), 3.6)
		_halo.visible = false
	jouer("attente")
	if _lecteur: _lecteur.advance(randf() * 2.0)

func _coffre() -> bool:
	return nom.begins_with("coffre")

func _poser_halo(c: Color, t: float) -> void:
	_halo = MeshInstance3D.new()
	_halo.mesh = QuadMesh.new()
	_halo.mesh.size = Vector2(t, t)
	var m := ShaderMaterial.new()
	m.shader = load(D + ("rayons.gdshader" if _coffre() else "halo.gdshader"))
	m.set_shader_parameter("couleur", c)
	_halo.material_override = m
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coeur.add_child(_halo)

## Matériau à soi, dès qu'un réglage ne doit pas toucher les autres exemplaires.
func _matiere_propre() -> void:
	if _propre or _mat == null: return
	_propre = true
	_mat = _mat.duplicate()
	for p in _peaux: p.material_override = _mat

## escargot : attente, marche, mange (en boucle), peur. ressort : attente, rebond. Cosses : attente, secoue, ouverture (tenue).
## noix, fruits, couronne, terrier : attente, apparition, prise, repos (immobile) ; terrier : passage.
func jouer(a: String) -> void:
	if a in BOUCLES or a == "repos": _base = a
	anim = a
	_depuis = 0.0
	_ouvert = false
	if _lecteur and _lecteur.has_animation(a):
		_lecteur.speed_scale = 1.0
		if a in BOUCLES: _lecteur.play(a)
		else:
			_lecteur.stop(true)
			_lecteur.play(a, 0.06)

func duree(a: String) -> float:
	if _lecteur: return _lecteur.get_animation(a).length if _lecteur.has_animation(a) else 0.0
	return {"apparition": 0.7, "prise": 0.28, "passage": 0.6}.get(a, 0.0)

func _sur_fin(a: StringName) -> void:
	fini.emit(String(a))
	if String(a) != "ouverture" and String(a) == anim: jouer(_base)

## Escargot : marche calée sur la vitesse réelle (m/s), repos en dessous de 0,03. Laisse finir mange et peur.
func allure(vitesse: float) -> void:
	if anim == "peur" or anim == "mange": return
	var a := "marche" if vitesse > 0.03 else "attente"
	if a != anim: jouer(a)
	if a == "marche" and _lecteur: _lecteur.speed_scale = clampf(vitesse / vitesse_marche, 0.5, 2.5)

## Escargot : ses yeux et sa tête suivent un point du monde. Vector3.INF pour le laisser rêver.
func regarder(p: Vector3) -> void:
	if _regard: _regard.cible = p

func flash(c: Color, duree_ := 0.12) -> void:
	_matiere_propre()
	_eclat = 1.0
	_eclat_duree = maxf(duree_, 0.01)
	_eclat_c = c

func contour(c: Color) -> void:
	_matiere_propre()
	if _mat: _mat.set_shader_parameter("equipe", c)

func lueur(f: float) -> void:
	_matiere_propre()
	if _mat: _mat.set_shader_parameter("lueur", f)

func _process(dt: float) -> void:
	_t += dt
	_depuis += dt
	if _eclat > 0.0 and _mat:
		_eclat = maxf(0.0, _eclat - dt / _eclat_duree)
		_mat.set_shader_parameter("eclat", Color(_eclat_c.r, _eclat_c.g, _eclat_c.b, 0.85 * _eclat))
	if nom == "escargot":
		_vague = move_toward(_vague, {"marche": 1.0, "peur": 0.0, "mange": 0.35}.get(anim, 0.16), dt * 3.0)
		_phase += dt * (0.35 + 0.65 * _vague) * (_lecteur.speed_scale if anim == "marche" else 1.0)
		_mat.set_shader_parameter("vague", _vague)
		_mat.set_shader_parameter("temps", _phase)
	elif _coffre(): _eclairer()
	elif _lecteur == null: _vivre()

# noix, fruits, couronne, terrier : petits gestes calculés
func _vivre() -> void:
	var e := Vector3.ONE
	var y := 0.0
	# si le jeu la fait rouler (nœud penché), elle ne flotte plus et tourne autour de son centre
	var b := basis.orthonormalized()
	_roule = 1.0 if b.y.y < 0.999 else maxf(0.0, _roule - get_process_delta_time() * 1.5)
	var libre := 1.0 - _roule
	match anim:
		"attente":
			if nom in FLOTTANTS:
				y = (0.16 + 0.07 * sin(_t * 2.3)) * libre
				_pivot.rotation = Vector3(0.10 * sin(_t * 1.7) * libre, _pivot.rotation.y + 0.9 * libre * get_process_delta_time(), 0.12 * sin(_t * 1.3 + 1.0) * libre)
				var s := 0.025 * sin(_t * 4.6)
				e = Vector3(1.0 - s, 1.0 + s, 1.0 - s)
		"apparition":
			var k := clampf(_depuis / 0.7, 0.0, 1.0)
			var r := 1.0 - exp(-7.0 * k) * cos(k * 15.0)
			var l := 1.0 - exp(-9.0 * k) * cos(k * 11.0)
			e = Vector3(maxf(l, 0.01), maxf(r, 0.01), maxf(l, 0.01))
			if nom in FLOTTANTS:
				y = 0.16 * k + 0.5 * sin(minf(k * 1.6, 1.0) * PI)
				_pivot.rotation.y += 0.16 * (1.0 - k)
			if k >= 1.0: _finir()
		"prise":
			var k := clampf(_depuis / 0.28, 0.0, 1.0)
			var s := (1.0 + 0.9 * k) * (1.0 - k * k)
			e = Vector3(s, s * (1.0 + 0.4 * k), s).max(Vector3.ONE * 0.01)
			y = 0.16 + 0.9 * k
			_pivot.rotation.y += 0.35
			if k >= 1.0:
				visible = false
				_finir()
		"passage":
			var k := clampf(_depuis / 0.6, 0.0, 1.0)
			var s := 0.22 * exp(-5.0 * k) * sin(k * 20.0)
			e = Vector3(1.0 + s, 1.0 - s * 1.6, 1.0 + s)
			if k >= 1.0: _finir()
	_pivot.scale = e
	if nom == "noix":
		var c := hauteur * 0.5
		_pivot.position = b.inverse() * Vector3(0, c * (e.y - 1.0) + y, 0) - _pivot.basis * Vector3(0, c, 0)
	else: _pivot.position.y = y

func _finir() -> void:
	var a := anim
	if a == "prise": anim = "repos"
	else: jouer(_base)
	fini.emit(a)

# cosses : la lumière monte par les fentes, éclate à l'ouverture puis reste douce
func _eclairer() -> void:
	var t := _lecteur.current_animation_position if _lecteur and _lecteur.is_playing() else _depuis
	var d := 0.10 + 0.05 * sin(_t * 2.2)
	var h := 0.0
	if anim == "secoue": d = 0.12 + 0.75 * absf(sin(t * 9.0)) * clampf(1.0 - t / maxf(duree("secoue"), 0.1), 0.0, 1.0)
	elif anim == "ouverture":
		if t < _instant: d = 0.12 + 1.3 * pow(t / _instant, 2.0) * (0.75 + 0.25 * sin(t * 38.0))
		else:
			var u := t - _instant
			d = 0.34 + 1.3 * exp(-u * 3.0) + 0.05 * sin(_t * 2.4)
			h = (0.42 + 0.04 * sin(_t * 2.4)) * smoothstep(0.0, 0.12, u) + 1.0 * exp(-u * 3.2) * smoothstep(0.0, 0.05, u)
			if not _ouvert:
				_ouvert = true
				ouvert.emit()
	if not eclairage: h = 0.0
	_mat.set_shader_parameter("dedans", d)
	_halo.visible = h > 0.01
	if h > 0.01:
		var c: Color = _halo.material_override.get_shader_parameter("couleur")
		c.a = h
		_halo.material_override.set_shader_parameter("couleur", c)

func _repli() -> void:
	var o := MeshInstance3D.new()
	o.mesh = SphereMesh.new()
	o.scale = Vector3.ONE * 0.8
	o.position.y = 0.4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("ffc23a")
	o.material_override = m
	_pivot.add_child(o)

# ---------------------------------------------------------------- le regard de l'escargot
class Regard extends SkeletonModifier3D:
	var objet: Objet
	var cible := Vector3.INF
	var _a := Vector2.ZERO      # lacet, tangage suivis en douceur
	var _reve := Vector2.ZERO
	var _prochain := 0.0
	var _ids := {}
	var _avant := 0

	func _process_modification() -> void:
		var s := get_skeleton()
		if _ids.is_empty():
			for n in ["tete", "cou", "tent_1_g", "tent_1_d", "tent_2_g", "tent_2_d", "oeil_g", "oeil_d"]: _ids[n] = s.find_bone(n)
		var t := Time.get_ticks_usec()
		var dt := clampf((t - _avant) / 1e6, 0.001, 0.05)
		_avant = t
		var but := Vector2.ZERO
		if cible != Vector3.INF and is_inside_tree():
			but = _vers(s, cible)
		else:
			_prochain -= dt
			if _prochain <= 0.0:
				_prochain = randf_range(0.7, 2.6)
				_reve = Vector2(randf_range(-0.7, 0.7), randf_range(-0.35, 0.3)) if randf() < 0.7 else Vector2.ZERO
				var c := objet.get_viewport().get_camera_3d() if objet.is_inside_tree() else null
				if c and randf() < 0.5:   # un coup d'œil vers celui qui regarde
					_reve = _vers(s, c.global_position) * 0.8
			but = _reve
		var calme := 0.25 if objet.anim in ["mange", "peur"] else 1.0
		_a = _a.lerp(but * calme, 1.0 - exp(-9.0 * dt))
		var l := _a.x
		var h := _a.y
		_tourne(s, "cou", l * 0.16, 0.0)
		_tourne(s, "tete", l * 0.26, h * 0.25)
		for c in ["g", "d"]:
			_tourne(s, "tent_1_" + c, l * 0.20, h * 0.35)
			_tourne(s, "tent_2_" + c, l * 0.22, h * 0.45)
			_tourne(s, "oeil_" + c, clampf(l * 0.55, -0.55, 0.55), clampf(h * 0.6, -0.4, 0.4))

	func _vers(s: Skeleton3D, but: Vector3) -> Vector2:
		var p := s.global_transform.affine_inverse() * but - Vector3(0, 1.6, 1.0)
		return Vector2(clampf(atan2(p.x, p.z), -1.5, 1.5), clampf(atan2(-p.y, Vector2(p.x, p.z).length()), -0.8, 0.8))

	func _tourne(s: Skeleton3D, n: String, lacet: float, tangage: float) -> void:
		var o: int = _ids[n]
		if o < 0: return
		var pb := s.get_bone_global_pose(s.get_bone_parent(o)).basis.orthonormalized()
		var q := (pb.inverse() * (Basis(Vector3.UP, lacet) * Basis(Vector3.RIGHT, tangage)) * pb).get_rotation_quaternion()
		s.set_bone_pose_rotation(o, q * s.get_bone_pose_rotation(o))
