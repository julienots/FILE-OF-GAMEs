extends Node3D
## Un habitant réaliste : corps MakeHuman habillé (kit/human/*.glb), une matière, un squelette léger, animations captées.
## Réglages avant add_child : variant, role. En jeu : speed, fright, gore, sitting, pose ; bloody(x), hold(objet, prise).
## S'anime dans _process, moins souvent de loin, pas du tout hors champ ; garde sa pose si set_process(false).
const DATA = preload("res://kit/human/data.gd")
const DIR := "res://kit/human/"
const SHADER = preload("res://kit/skin.gdshader")
const NEAR := 13.0            # au-delà : maillage lointain (≤ 1 500 triangles)
const FAR := 90.0
## Corps possibles par rôle ; le variant choisit dans la liste.
const ROLES := {
	"m": ["paysan", "fermier", "jeune", "forgeron"], "f": ["paysanne", "fille", "grandmere", "domestique"],
	"citadin": ["bourgeois", "jeune", "heritier", "paysan", "forgeron", "fermier"], "citadine": ["bourgeoise", "fille", "heritiere", "grandmere", "paysanne", "domestique"],
	"garde": ["garde"], "veilleur": ["veilleur"], "veilleuse": ["veilleuse"], "anselme": ["anselme"], "chasseuse": ["chasseuse"], "chasseur": ["chasseur"],
	"Armand": ["bourgeois"], "Hortense": ["bourgeoise"], "Lucien": ["heritier"], "Mathilde": ["heritiere"], "Odile": ["grandmere"], "Berthe": ["domestique"]}
## Remplaçants si un corps n'est pas dans la version installée.
const SPARE := {"garde": "veilleur", "veilleuse": "paysanne", "chasseuse": "chasseur", "anselme": "chasseur", "heritier": "jeune", "heritiere": "fille", "bourgeoise": "fille", "forgeron": "paysan", "fille": "paysanne", "fermier": "paysan", "jeune": "paysan", "grandmere": "paysanne", "bourgeois": "paysan", "domestique": "paysanne", "chasseur": "veilleur", "paysanne": "domestique", "veilleur": "paysan"}
## Teintes d'étoffe : usure et teintures naturelles, multipliées sur la couleur cuite.
const DYES := [Color(1, 1, 1), Color(1.12, .95, .78), Color(.80, .90, 1.08), Color(.92, 1.02, .80), Color(1.15, .82, .74), Color(.74, .72, .74), Color(1.2, 1.12, 1.0), Color(.95, .85, .98)]
const AFRAID := 0.30
const SEATED := ["read", "eat", "knit", "piano", "write", "doze"]
## Pose demandée -> animations possibles.
const POSES := {"sleep": ["sleep_back", "sleep_side"], "dead": ["death_back", "death_side", "death_front"], "cower": ["cower"], "work": ["stir", "wash", "shelf"], "carried": ["carried"], "cry": ["cry"], "bed": ["sleep_back", "sleep_side"]}
static var _cache := {}
static var _lib: AnimationLibrary
static var _arm: Array = []      # pose du bras qui tient la lanterne
## Ce que les habitants regardent (le joueur) ; facultatif.
static var focus: Node3D

var variant := 0
var role := ""
var speed := 0.0
var fright := 0.0
var gore := 0.0
var sitting := 0.0
var pose := "auto":
	set(v):
		if v != pose:
			pose = v
			_fresh = v == "dead"
			if _torn and not v in ["dead", "carried", "bed"]:
				_torn = false
				for b in ["upperarm_l", "lowerarm_r"]: skeleton.set_bone_pose_scale(_b[b], Vector3.ONE)
			_wake()
## Occupation : nom d'animation jouée au repos (« read », « stir », « pray »…), "" sinon.
var act := ""
var body := ""
var material: ShaderMaterial
var skeleton: Skeleton3D
var anim: AnimationPlayer
var near: MeshInstance3D
var far: MeshInstance3D
## Compatibilité avec les formes de models.gd.
var material_override: Material:
	get: return material
var mesh: Mesh:
	get: return near.mesh if near else null
## Attitude décidée par l'extérieur : 1 = en joue.
var aiming := false
var clip := ""
var _b := {}
var _rng := RandomNumberGenerator.new()
var _due := 0.0
var _t := 0.0
var _slot := 0
var _blink := 2.0
var _gaze := Vector2.ZERO
var _scream := 0.0
var _fresh := false
var _still := false
var _rifle: Node3D
var _lantern: Node3D
var _props := {}
var _swing := Vector2.ZERO
var _last := Vector3.ZERO
static var _count := 0
var _torn := false
var _red := -1.0
var _cover: MeshInstance3D

static func body_for(r: String, v: int) -> String:
	var l: Array = ROLES.get(r, ROLES["m"] if v % 2 == 0 else ROLES["f"])
	var n: String = l[posmod(v * 7 + v / 5, l.size())]
	for i in 6:
		if DATA.BODIES.has(n):
			return n
		n = SPARE.get(n, "paysan")
	return DATA.BODIES.keys()[0]

## Objet à tenir : « lantern », « rifle » ou « book » (kit/human/*.glb).
static func prop(n: String) -> MeshInstance3D:
	if not _cache.has("prop_" + n):
		var s: Node = (load(DIR + n + ".glb") as PackedScene).instantiate()
		var src: MeshInstance3D = s if s is MeshInstance3D else s.find_children("*", "MeshInstance3D", true, false)[0]
		var m := StandardMaterial3D.new()
		m.roughness = 0.8
		if ResourceLoader.exists(DIR + n + "_a.jpg"):
			m.albedo_texture = load(DIR + n + "_a.jpg")
			m.normal_enabled = true
			m.normal_texture = load(DIR + n + "_n.jpg")
			var o: Texture2D = load(DIR + n + "_o.jpg")
			m.roughness = 1.0
			m.roughness_texture = o
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.metallic = 0.7
			m.metallic_texture = o
			m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		else:
			m.vertex_color_use_as_albedo = true
		_cache["prop_" + n] = [src.mesh, m]
		s.free()
	var node := MeshInstance3D.new()
	node.mesh = _cache["prop_" + n][0]
	node.material_override = _cache["prop_" + n][1]
	node.visibility_range_end = 45.0
	return node

static func _model(n: String) -> Dictionary:
	if not _cache.has(n):
		var s: Node = (load(DIR + n + ".glb") as PackedScene).instantiate()
		var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
		var d := {"skin": null, "bones": []}
		for m in sk.get_children():
			if m is MeshInstance3D:
				d[str(m.name)] = m.mesh
				d["skin"] = m.skin
		for i in sk.get_bone_count():
			d["bones"].append([sk.get_bone_name(i), sk.get_bone_parent(i), sk.get_bone_rest(i)])
		s.free()
		for k in ["a", "n", "o"]:
			d["tex_" + k] = load(DIR + n + "_" + k + (".jpg" if k == "n" else ".webp"))
		_cache[n] = d
	return _cache[n]

func _ready() -> void:
	if not DATA.BODIES.has(body):
		body = body_for(role, variant)
	var d := _model(body)
	var info: Dictionary = DATA.BODIES[body]
	_rng.seed = 7919 * variant + 13
	_slot = _count
	_count += 1
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("albedo_tex", d["tex_a"])
	material.set_shader_parameter("normal_tex", d["tex_n"])
	material.set_shader_parameter("orm_tex", d["tex_o"])
	material.set_shader_parameter("tint_mask", 1.0)
	var dye: Color = DYES[posmod(variant * 5 + variant / 7, DYES.size())]
	material.set_shader_parameter("tint", dye.lerp(Color.WHITE, _rng.randf_range(0.0, 0.5)))
	material.set_shader_parameter("flesh", 0.12)
	var root := Node3D.new()
	root.name = "Corps"
	root.scale = Vector3.ONE * (_rng.randf_range(0.965, 1.035) if variant != 0 else 1.0)
	root.position.y = info["lift"] * root.scale.y
	add_child(root)
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	for b in d["bones"]:
		var i := skeleton.add_bone(b[0])
		_b[b[0]] = i
		skeleton.set_bone_parent(i, b[1])
		skeleton.set_bone_rest(i, b[2])
	skeleton.reset_bone_poses()
	skeleton.motion_scale = info["scale"]
	root.add_child(skeleton)
	near = _part(d["near"], d["skin"])
	near.visibility_range_end = NEAR
	far = _part(d["far"], d["skin"])
	far.visibility_range_begin = NEAR
	far.visibility_range_end = FAR
	if _lib == null:
		_lib = load(DIR + "anims.res")
		var h: Animation = _lib.get_animation("hold_lantern")
		for b in ["upperarm_r", "lowerarm_r", "hand_r", "fingers_a_r", "fingers_b_r", "thumb_r"]:
			_arm.append([b, h.rotation_track_interpolate(h.find_track("Skeleton3D:" + b, Animation.TYPE_ROTATION_3D), 0.0)])
	anim = AnimationPlayer.new()
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	root.add_child(anim)
	anim.root_node = NodePath("..")
	anim.add_animation_library("", _lib)
	_t = _rng.randf() * 20.0
	_blink = _rng.randf_range(0.5, 5.0)
	bloody(gore)
	pose_now()

func _part(m: Mesh, s: Skin) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.skin = s
	n.material_override = material
	n.custom_aabb = AABB(Vector3(-1.3, -1.0, -1.9), Vector3(2.6, 3.0, 3.6))
	skeleton.add_child(n)
	n.skeleton = NodePath("..")
	return n

func bloody(amount: float) -> void:
	gore = clampf(amount, 0.0, 1.0)
	if material and not is_equal_approx(_red, gore):
		_red = gore
		material.set_shader_parameter("gore", gore * 0.55)

const LIMBS := {"upperarm": ["upperarm", "lowerarm", "hand", "fingers_a", "fingers_b", "thumb"], "lowerarm": ["lowerarm", "hand", "fingers_a", "fingers_b", "thumb"]}

## Découpe un membre dans le maillage d'un corps : axe Z, moignon côté -Z (deuxième surface : la chair).
static func limb(n: String, bone: String) -> Dictionary:
	var key := "limb_%s_%s" % [n, bone]
	if _cache.has(key):
		return _cache[key]
	var d := _model(n)
	var side := bone.right(2)
	var ids := {}
	var rest := {}
	for i in d["bones"].size():
		var b: Array = d["bones"][i]
		rest[i] = b[2] if b[1] < 0 else (rest[b[1]] as Transform3D) * (b[2] as Transform3D)
		if str(b[0]).ends_with(side) and str(b[0]).trim_suffix(side) in LIMBS[bone.trim_suffix(side)]:
			ids[i] = true
		if b[0] == bone: rest["from"] = rest[i].origin
		if b[0] == "fingers_b" + side: rest["to"] = rest[i].origin
	var a: Array = d["near"].surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / v.size()
	var skin: Skin = d["skin"]
	var bind := {}
	for i in skin.get_bind_count():
		var b := skin.get_bind_bone(i)
		if b < 0:
			for j in d["bones"].size():
				if d["bones"][j][0] == str(skin.get_bind_name(i)): b = j
		bind[i] = ids.has(b)
	var inside := PackedByteArray()
	inside.resize(v.size())
	for i in v.size():
		var s := 0.0
		for k in per:
			if bind[bones[i * per + k]]: s += w[i * per + k]
		inside[i] = 1 if s > 0.55 else 0
	var z: Vector3 = (rest["to"] - rest["from"]).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var to := Transform3D(Basis(x, z.cross(x), z), (rest["from"] + rest["to"]) * 0.5).affine_inverse()
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edges := {}
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	for t in range(0, ix.size(), 3):
		if inside[ix[t]] + inside[ix[t + 1]] + inside[ix[t + 2]] < 3: continue
		for k in 3:
			var i := ix[t + k]
			st.set_normal(to.basis * nrm[i])
			st.set_uv(uv[i])
			st.add_vertex(to * v[i])
			var p := v[i].snappedf(0.0005)
			var q := v[ix[t + (k + 1) % 3]].snappedf(0.0005)
			if edges.has([q, p]): edges.erase([q, p])
			else: edges[[p, q]] = true
	st.generate_tangents()
	var m := st.commit()
	# Moignon : bords ouverts proches de la coupure, refermés par une calotte de chair.
	var half: float = (rest["to"] - rest["from"]).length() * 0.5
	var cut := SurfaceTool.new()
	cut.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := []
	for e in edges:
		var p: Vector3 = to * e[0]
		var q: Vector3 = to * e[1]
		if p.z < -half * 0.45 and q.z < -half * 0.45: rim.append([p, q])
	var c := Vector3.ZERO
	var radius := 0.0
	for e in rim: c += e[0] / rim.size()
	for e in rim: radius = maxf(radius, (e[0] - c).length())
	for e in rim:
		var o := c - Vector3(0, 0, 0.012)
		for p in [o, e[1], e[0]]:
			cut.set_uv(Vector2(p.x, p.y) * 5.0)
			cut.set_normal((Vector3(0, 0, -1) + (p - c) * 4.0).normalized())
			cut.add_vertex(p)
	if not rim.is_empty():
		cut.generate_tangents()
		cut.commit(m)
	_cache[key] = {"mesh": m, "length": half * 2.0, "radius": clampf(radius, 0.04, 0.09), "stump": c}
	return _cache[key]

## Arrache des membres : ils disparaissent du corps et sont rendus prêts à voler (voir hunt/gore.gd).
func tear(bones: Array) -> Array:
	var out := []
	for b in bones:
		var l := limb(body, b).duplicate()
		var m: ShaderMaterial = material.duplicate()
		m.set_shader_parameter("gore", 0.75)
		m.set_shader_parameter("dissolve", 0.0)
		l["material"] = m
		out.append(l)
		skeleton.set_bone_pose_scale(_b[b], Vector3.ONE * 0.02)
		_torn = true
	return out

static func spare_limbs() -> Array:
	var h = load("res://kit/human/human.gd").new()
	h.body = body_for("m", 0)
	var d := _model(h.body)
	var out := []
	for b in ["upperarm_l", "lowerarm_r"]:
		var l := limb(h.body, b).duplicate()
		var m := ShaderMaterial.new()
		m.shader = SHADER
		for k in [["albedo_tex", "tex_a"], ["normal_tex", "tex_n"], ["orm_tex", "tex_o"]]: m.set_shader_parameter(k[0], d[k[1]])
		m.set_shader_parameter("gore", 0.75)
		l["material"] = m
		out.append(l)
	h.free()
	return out

func triangles() -> Vector2i:
	return Vector2i(near.mesh.surface_get_array_index_len(0) / 3, far.mesh.surface_get_array_index_len(0) / 3)

## Fixe un objet au corps. grip : « rifle », « lantern », « book », « spoon » (DATA.GRIPS) ou « belt » (hanche gauche).
func hold(node: Node3D, grip: String) -> void:
	if skeleton == null:
		ready.connect(hold.bind(node, grip), CONNECT_ONE_SHOT)
		return
	var at := BoneAttachment3D.new()
	at.bone_name = "pelvis" if grip == "belt" else DATA.GRIPS[grip]["bone"]
	skeleton.add_child(at)
	if node.get_parent():
		node.get_parent().remove_child(node)
	at.add_child(node)
	node.transform = Transform3D(Basis.IDENTITY, Vector3(-0.21, 0.02, -0.03)) if grip == "belt" else (DATA.GRIPS[grip]["xf"] as Transform3D)
	if grip == "rifle": _rifle = node
	if grip == "lantern": _lantern = node
	_props[grip] = node
	pose_now()

func scream() -> void:
	_scream = 1.6
	if pose == "auto" and speed < 0.3 and sitting < 0.5:
		_play("scream", 0.12)
	_wake()

func startle() -> void:
	if pose == "auto" and speed < 0.3 and sitting < 0.5:
		_play("startle", 0.08)
	_wake()

func shoot() -> void:
	if _rifle:
		_play("fire", 0.03)
	_wake()

## La chute se joue (mise à mort sous les yeux du joueur) au lieu du corps déjà étendu.
func fall(from_behind := false) -> void:
	if pose != "dead":
		return
	_play("death_front" if from_behind else ["death_back", "death_side"][variant % 2], 0.12)
	_wake()

func fallen() -> bool:
	return pose == "dead" and _still

## Applique la pose tout de suite, sans fondu (naissance, relecture d'une partie, tests).
func pose_now() -> void:
	if anim == null:
		return
	clip = ""
	_choose(0.0)
	anim.advance(0.0)
	if pose == "dead":
		anim.seek(anim.current_animation_length, true)
	elif anim.current_animation != "":
		anim.seek(fposmod(_t, maxf(anim.current_animation_length, 0.01)), true)
	_overlay(0.0)
	_blanket(pose in ["sleep", "bed"])

func _book(on: bool) -> void:
	if on and not _props.has("book"):
		hold(prop("book"), "book")
	if _props.has("book"):
		_props["book"].visible = on

## Couverture de laine : une nappe posée sur le corps endormi, relevée d'après sa forme (calculée une fois par corps et par pose).
const DOWN := 24
const WIDE := 16
func _blanket(on: bool) -> void:
	# Couché sur le côté, les genoux ramenés : le corps recule pour rester au milieu du lit.
	(skeleton.get_parent() as Node3D).position.x = 0.14 if on and clip == "sleep_side" else 0.0
	tete_nue(on)
	if not on:
		if _cover: _cover.visible = false
		return
	var key := "blanket_%s_%s" % [body, clip]
	if not _cache.has(key): _cache[key] = _drape()
	if _cover == null:
		_cover = MeshInstance3D.new()
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("albedo_tex", load(DIR + "blanket_a.jpg"))
		m.set_shader_parameter("normal_tex", load(DIR + "blanket_n.jpg"))
		m.set_shader_parameter("tint", [Color("d9a184"), Color("b9c4dd"), Color("c9c79c"), Color("e6c391"), Color("cf8f80")][posmod(variant, 5)])
		m.set_shader_parameter("flesh", 0.0)
		_cover.material_override = m
		_cover.visibility_range_end = 40.0
		add_child(_cover)
	_cover.mesh = _cache[key]
	_cover.layers = near.layers
	_cover.visible = true
	(_cover.material_override as ShaderMaterial).set_shader_parameter("gore", gore * 0.7)

## Personne ne dort avec son chapeau : le même corps, sans les morceaux de maillage posés sur le haut du crâne.
var _coiffe: Mesh
func tete_nue(oui: bool) -> void:
	if near == null: return
	if _coiffe == null: _coiffe = near.mesh
	if not oui: near.mesh = _coiffe; return
	var key := "nue_" + body
	if not _cache.has(key): _cache[key] = _sans_chapeau(_coiffe)
	near.mesh = _cache[key]

func _sans_chapeau(m: Mesh) -> Mesh:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var id: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var haut := 0.0
	for p in v: haut = maxf(haut, p.y)
	var vus := {}
	var chef := PackedInt32Array(); chef.resize(v.size())
	for i in v.size():
		var k := Vector3i((v[i] * 5000.0).round())
		if not vus.has(k): vus[k] = i
		chef[i] = vus[k]
	for t in range(0, id.size(), 3):
		var r := _racine(chef, id[t])
		chef[_racine(chef, id[t + 1])] = r
		chef[_racine(chef, id[t + 2])] = r
	var boites := {}
	for i in v.size():
		var r := _racine(chef, i)
		boites[r] = (boites[r] as AABB).expand(v[i]) if boites.has(r) else AABB(v[i], Vector3.ZERO)
	var garde := PackedInt32Array()
	for t in range(0, id.size(), 3):
		var b: AABB = boites[_racine(chef, id[t])]
		if b.position.y > haut - 0.185 and b.size.x > 0.14: continue
		garde.append_array([id[t], id[t + 1], id[t + 2]])
	if garde.size() == id.size(): return m
	a[Mesh.ARRAY_INDEX] = garde
	var n := ArrayMesh.new()
	n.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (m as ArrayMesh).surface_get_format(0) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS))
	return n

func _racine(c: PackedInt32Array, i: int) -> int:
	while c[i] != i: i = c[i]
	return i

func _drape() -> ArrayMesh:
	var a: Array = near.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := b.size() / v.size()
	var xf := []
	var base := (skeleton.get_parent() as Node3D).transform
	for i in near.skin.get_bind_count():
		var bone := near.skin.get_bind_bone(i)
		if bone < 0: bone = skeleton.find_bone(near.skin.get_bind_name(i))
		xf.append(base * skeleton.get_bone_global_pose(bone) * near.skin.get_bind_pose(i))
	var h := PackedFloat32Array()
	h.resize((DOWN + 1) * (WIDE + 1))
	var size := Vector2(0.90 / WIDE, 1.42 / DOWN)
	var chest: float = (base * skeleton.get_bone_global_pose(_b["spine_03"])).origin.z
	var mid: float = ((base * skeleton.get_bone_global_pose(_b["pelvis"])).origin.x + (base * skeleton.get_bone_global_pose(_b["calf_l"])).origin.x) * 0.5
	var from := Vector2(mid - 0.45, chest - 0.02)
	for i in v.size():
		var p := Vector3.ZERO
		for k in per:
			if w[i * per + k] > 0.0: p += (xf[b[i * per + k]] * v[i]) * w[i * per + k]
		var g := (Vector2(p.x, p.z) - from) / size
		var gx := floori(g.x)
		var gy := floori(g.y)
		for y in range(gy - (1 if g.y - gy < 0.35 else 0), gy + (3 if g.y - gy > 0.65 else 2)):
			for x in range(gx - (1 if g.x - gx < 0.35 else 0), gx + (3 if g.x - gx > 0.65 else 2)):
				if x > 0 and y >= 0 and x < WIDE and y < DOWN: h[y * (WIDE + 1) + x] = maxf(h[y * (WIDE + 1) + x], p.y + 0.034)
	# La laine se tend entre les bosses : lissages qui ne descendent jamais sous le corps.
	var low := h.duplicate()
	for n in 10:
		var q := h.duplicate()
		for y in range(0, DOWN):
			for x in range(1, WIDE):
				var o := y * (WIDE + 1) + x
				h[o] = maxf(low[o], (q[o - 1] + q[o + 1] + q[maxi(o - WIDE - 1, x)] + q[o + WIDE + 1]) * 0.25)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in DOWN + 1:
		for x in WIDE + 1:
			var c := from + Vector2(x, y) * size
			var y_ := h[y * (WIDE + 1) + x] + 0.006 + 0.007 * sin(x * 1.3 + 2.0 * sin(y * 0.45)) * sin(y * 0.21 + 1.0)
			if x == 0 or x == WIDE or y == DOWN: y_ = -0.03
			st.set_uv(c * 2.2)
			st.add_vertex(Vector3(c.x + 0.012 * sin(y * 0.9), y_, c.y + 0.015 * sin(x * 0.8)))
	for y in DOWN:
		for x in WIDE:
			var o := y * (WIDE + 1) + x
			for i in [o, o + 1, o + WIDE + 1, o + 1, o + WIDE + 2, o + WIDE + 1]: st.add_index(i)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

func _wake() -> void:
	_still = false
	_due = 1.0
	set_process(true)

func _play(c: String, fade: float) -> void:
	if clip == c and anim.is_playing():
		return
	clip = c
	anim.play(c, fade)

func _busy() -> bool:
	return clip in ["scream", "startle", "fire"] and anim.is_playing() and anim.current_animation == clip

func _choose(dt: float) -> void:
	anim.speed_scale = 1.0
	if pose == "dead":
		if not clip.begins_with("death"):
			# Mort dans son lit : il garde la pose du sommeil ; sinon, corps étendu.
			_play(POSES["dead"][variant % 3], 0.0)
			anim.seek(anim.current_animation_length, true)
		return
	if pose != "auto":
		var l: Array = POSES.get(pose, [pose])
		var c: String = l[variant % l.size()]
		_play(c if anim.has_animation(c) else "idle", 0.0 if pose in ["sleep", "bed", "carried"] else 0.35)
		return
	if aiming and _rifle:
		if clip != "fire" or not _busy():
			_play("aim", 0.25)
		return
	if speed > 0.12:
		var g := "walk"
		if speed > 2.2: g = "panic" if fright > 0.5 and _rifle == null and variant % 3 != 0 else "run"
		elif fright > AFRAID: g = "walk_worry"
		elif body in ["grandmere", "fermier", "anselme"]: g = "walk_old"
		if _rifle and g in ["walk", "walk_old", "run", "walk_worry"]: g = "run_rifle" if g == "run" else "walk_rifle"
		_play(g, 0.22)
		anim.speed_scale = clampf(speed / (DATA.GAITS[g] * skeleton.motion_scale * skeleton.get_parent().scale.y), 0.35, 2.2)
		return
	if _busy():
		return
	if sitting > 0.35:
		_play(act if act in SEATED else "sit", 0.45)
		return
	if fright > 0.85: _play("cower", 0.3)
	elif fright > AFRAID: _play("cry" if variant % 4 == 1 else "worry", 0.4)
	elif _rifle: _play("carry_rifle", 0.35)
	elif act != "" and not act in SEATED and anim.has_animation(act): _play(act, 0.4)
	else: _play("idle" if (int(_t / 17.0) + variant) % 3 else "idle_b", 0.7)

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	# Cadence : chaque image de près, puis de moins en moins ; rien hors champ.
	_due += dt
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d := cam.global_position.distance_to(global_position)
		if d > 4.0 and not cam.is_position_in_frustum(global_position + Vector3.UP * 0.9) and not cam.is_position_in_frustum(global_position) and not cam.is_position_in_frustum(global_position + Vector3.UP * 1.9):
			if pose != "dead": return
		var every := 0.0 if d < 14.0 else (0.05 if d < 28.0 else (0.11 if d < 50.0 else 0.25))
		if _due < every: return
	var step := minf(_due, 0.3)
	_due = 0.0
	_t += step
	_scream = maxf(0.0, _scream - step)
	_choose(step)
	anim.advance(step)
	_overlay(step)
	_book(clip == "read")
	_blanket(pose in ["sleep", "bed"])
	if pose == "bed" or pose == "dead" and (not anim.is_playing() or anim.current_animation_position >= anim.current_animation_length - 0.001):
		_still = true
		set_process(false)

func _turn(b: String, q: Quaternion) -> void:
	var i: int = _b[b]
	skeleton.set_bone_pose_rotation(i, (skeleton.get_bone_pose_rotation(i) * q).normalized())

## Par-dessus l'animation : regard, clignement, bouche, tremblement, bras qui porte la lanterne.
func _overlay(dt: float) -> void:
	var alive := not pose in ["dead", "carried", "bed"]
	if _lantern and pose == "auto" and sitting < 0.35:
		for a in _arm:
			skeleton.set_bone_pose_rotation(_b[a[0]], a[1])
	var lids := 0.0
	var jaw := 0.0
	if pose == "sleep":
		lids = 1.0
		jaw = 0.12 if variant % 3 == 0 else 0.0
	elif not alive:
		lids = 0.35
		jaw = 0.45
	else:
		_blink -= dt
		if _blink < 0.0:
			lids = 1.0
			if _blink < -0.13: _blink = _rng.randf_range(1.8, 5.5) * (0.5 if fright > AFRAID else 1.0)
		if clip == "doze": lids = 1.0
		elif clip in ["read", "knit", "write", "eat", "pray"]: lids = maxf(lids, 0.35)
		elif fright > AFRAID: lids = minf(lids, 1.0) if lids > 0.5 else -0.25
		jaw = 1.0 if _scream > 0.0 else (0.35 if fright > 0.6 else 0.0)
		if clip == "eat": jaw = 0.22 * maxf(0.0, sin(_t * 7.0))
		_look(dt)
		if fright > 0.05:
			var k := 0.022 * clampf(fright, 0.0, 1.0)
			_turn("spine_02", Quaternion(Vector3.RIGHT, k * sin(_t * 57.0 + variant)))
			_turn("head", Quaternion(Vector3.UP, k * 1.2 * sin(_t * 49.0)) * Quaternion(Vector3.BACK, k * sin(_t * 63.0)))
			_turn("lowerarm_l", Quaternion(Vector3.RIGHT, k * sin(_t * 61.0)))
			_turn("lowerarm_r", Quaternion(Vector3.RIGHT, k * sin(_t * 67.0 + 1.0)))
	skeleton.set_bone_pose_rotation(_b["lids"], Quaternion(Vector3.RIGHT, -0.62 * lids))
	skeleton.set_bone_pose_rotation(_b["jaw"], Quaternion(Vector3.RIGHT, -0.34 * jaw))
	if _lantern and is_inside_tree():
		_hang(dt)

func _look(dt: float) -> void:
	var want := Vector2.ZERO
	if focus and is_instance_valid(focus) and is_inside_tree() and sitting < 2.0 and not clip in ["read", "write", "knit", "eat", "pray", "doze", "cower", "cry", "aim"]:
		var to := global_transform.affine_inverse() * (focus.global_position + Vector3.UP * 1.5) - Vector3(0, 1.55, 0)
		var far_ := to.length()
		var yaw := atan2(-to.x, -to.z)
		if far_ < (14.0 if fright > 0.15 else 5.5) and far_ > 0.5 and absf(yaw) < 1.5:
			want = Vector2(clampf(yaw, -1.05, 1.05), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.5, 0.5))
	elif fright > AFRAID and speed < 0.2:
		want = Vector2(0.7 * signf(sin(_t * 0.9 + variant)), 0.0)
	_gaze = _gaze.lerp(want, 1.0 - exp(-4.5 * dt))
	if _gaze.length_squared() < 0.0004: return
	_turn("neck_01", Quaternion(Vector3.UP, _gaze.x * 0.42) * Quaternion(Vector3.RIGHT, _gaze.y * 0.4))
	_turn("head", Quaternion(Vector3.UP, _gaze.x * 0.58) * Quaternion(Vector3.RIGHT, _gaze.y * 0.6))

## La lanterne pend toujours à la verticale et balance un peu en marchant.
func _hang(dt: float) -> void:
	var v := (global_position - _last) / maxf(dt, 0.001) if dt > 0.0 else Vector3.ZERO
	_last = global_position
	var s := minf(v.length(), 4.0)
	_swing = _swing.lerp(Vector2(sin(_t * (4.0 + s)) * 0.05 * (0.4 + s), sin(_t * 3.1) * 0.03 * (0.4 + s)), 1.0 - exp(-6.0 * dt))
	_lantern.global_basis = Basis(Vector3.UP, global_rotation.y) * Basis(Vector3.RIGHT, _swing.x) * Basis(Vector3.BACK, _swing.y)
