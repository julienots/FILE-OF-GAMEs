extends RefCounted
## Meubles et objets scannés (tools/assets/make_props.py). Catalogue lisible : kit/props/CATALOGUE.md.
## const Props = preload("res://kit/props/props.gd")
## Props.place(salle, "chaise", Transform3D(Basis(Vector3.UP, a), pos), true)   # identiques regroupés en MultiMesh
## Props.fuse(salle, [["lit_gothique", t1], ["chevet", t2]], true)               # toute une pièce en 1 à 3 appels de dessin
## Origine au centre de la base, façade vers +Z, mètres. « mur » : dos vers -Z. « plafond » : poser à y = plafond - hauteur.

const DIR := "res://kit/props/"
## Lots séparés par cases de ce côté (m) : un objet lointain n'allonge pas la boîte des autres.
const CELL := 24.0

## Objets retirés du catalogue (scan inutilisable sans découpe, cadre vide) : le nom reste valable.
const ALIAS := {"plante": "sellette", "cadre_c": "cadre_b", "boite_medicale": "valise_a"}

static var _cat := {}
static var _mats := {}
static var _meshes := {}

static func catalog() -> Dictionary:
	if _cat.is_empty():
		var raw: Dictionary = (load(DIR + "catalogue.json") as JSON).data
		var scene: Node = (load(DIR + "props.glb") as PackedScene).instantiate()
		for n: String in raw:
			var node := scene.find_child(n, true, false) as MeshInstance3D
			var c: Dictionary = raw[n]
			var mesh := node.mesh as ArrayMesh
			mesh.surface_set_material(0, material(int(c["p"])))
			var fires: Array[Vector3] = []
			for f: Array in c["feux"]:
				fires.append(Vector3(f[0], f[1], f[2]))
			_cat[n] = {"mesh": mesh, "taille": Vector3(c["t"][0], c["t"][1], c["t"][2]), "origine": Vector3.ZERO,
				"aabb": mesh.get_aabb(), "pose": c["pose"], "feux": fires, "triangles": int(c["tri"]), "planche": int(c["p"]), "texte": c["d"]}
		scene.free()
		for n: String in ALIAS:
			_cat[n] = _cat[ALIAS[n]]
	return _cat

static func names() -> Array:
	return catalog().keys().filter(func(n): return not ALIAS.has(n))

static func has(nom: String) -> bool:
	return catalog().has(nom)

static func mesh(nom: String) -> Mesh:
	return catalog()[nom]["mesh"]

static func size(nom: String) -> Vector3:
	return catalog()[nom]["taille"]

static func material(sheet: int) -> ORMMaterial3D:
	## Une matière par planche : tous les objets d'une même planche se fondent en un seul maillage.
	if not _mats.has(sheet):
		var m := ORMMaterial3D.new()
		m.resource_name = "props%d" % sheet
		m.albedo_texture = load(DIR + "props%d_col.jpg" % sheet)
		m.normal_enabled = true
		m.normal_texture = load(DIR + "props%d_nor.jpg" % sheet)
		m.orm_texture = load(DIR + "props%d_orm.jpg" % sheet)
		m.ao_light_affect = 0.35
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[sheet] = m
	return _mats[sheet]

static func portrait(parent: Node3D, frame: Transform3D, who: int) -> void:
	## Toile peinte dans un « cadre_b » posé en `frame` : quatre membres de la famille, tirés des personnages du jeu.
	var key := "portrait%d" % posmod(who, 4)
	if not _mats.has("portrait"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(DIR + "portraits.jpg")
		m.roughness = 0.42   # vernis
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_mats["portrait"] = m
	if not _meshes.has(key):
		var u := Vector2(posmod(who, 4) % 2, posmod(who, 4) / 2) * 0.5
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_normal(Vector3.BACK)
			st.set_uv(u + c * 0.5)
			st.add_vertex(Vector3((c.x - 0.5) * 0.44, 0.387 + (0.5 - c.y) * 0.56, -0.015))
		st.set_material(_mats["portrait"])
		_meshes[key] = st.commit()
	var node := MeshInstance3D.new()
	node.name = "Portrait"
	node.mesh = _meshes[key]
	node.transform = frame
	node.visibility_range_end = 26.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

static func reach(nom: String) -> float:
	## Distance d'affichage : une tasse disparaît à 14 m, une armoire à 70 m.
	return clampf(size(nom).length() * 34.0, 14.0, 95.0)

static func place(parent: Node3D, nom: String, xf: Transform3D, solid := false) -> void:
	## Pose un objet (repère local de parent). Les objets identiques d'une même case partagent un MultiMesh.
	var key := ("props_%s_%d_%d" % [nom, floori(xf.origin.x / CELL), floori(xf.origin.z / CELL)]).replace("-", "m")
	var node: MultiMeshInstance3D = parent.get_meta(key) if parent.has_meta(key) else null
	if not is_instance_valid(node):
		node = MultiMeshInstance3D.new()
		node.name = nom
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh(nom)
		node.multimesh = mm
		if size(nom).length() < 0.6:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = reach(nom)
		node.set_meta("list", [])
		parent.add_child(node)
		parent.set_meta(key, node)
	var list: Array = node.get_meta("list")
	list.append(xf)
	node.multimesh.instance_count = list.size()
	for i in list.size():
		node.multimesh.set_instance_transform(i, list[i])
	if list.size() > 1:
		var box := AABB(list[0].origin, Vector3.ZERO)
		for t: Transform3D in list:
			box = box.expand(t.origin)
		node.visibility_range_end = reach(nom) + box.size.length() * 0.5
	if solid:
		collide(parent, nom, xf)

static func fuse(parent: Node3D, items: Array, solid := false, far := 0.0) -> Array[MeshInstance3D]:
	## Fond une liste [[nom, transform], ...] en un maillage par planche. Un troisième champ `false` retire la collision.
	var tools := {}
	for it: Array in items:
		var c: Dictionary = catalog()[it[0]]
		if not tools.has(c["planche"]):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[c["planche"]] = st
		(tools[c["planche"]] as SurfaceTool).append_from(c["mesh"], 0, it[1])
		if solid and (it.size() < 3 or it[2]):
			collide(parent, it[0], it[1])
	var out: Array[MeshInstance3D] = []
	for s: int in tools:
		var mi := MeshInstance3D.new()
		mi.name = "Meubles%d" % s
		mi.mesh = (tools[s] as SurfaceTool).commit()
		mi.material_override = material(s)
		mi.visibility_range_end = far
		parent.add_child(mi)
		out.append(mi)
	return out

static func collide(parent: Node3D, nom: String, xf: Transform3D) -> CollisionShape3D:
	## Boîte à la taille de l'objet, dans un unique StaticBody3D « ObjetsSolides » par parent.
	var body := parent.get_node_or_null("ObjetsSolides") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "ObjetsSolides"
		parent.add_child(body)
	var box: AABB = catalog()[nom]["aabb"]
	var shape := BoxShape3D.new()
	shape.size = (box.size * xf.basis.get_scale()).max(Vector3.ONE * 0.05)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = Transform3D(xf.basis.orthonormalized(), xf * box.get_center())
	body.add_child(col)
	return col

static func fires(nom: String, xf := Transform3D.IDENTITY) -> Array[Vector3]:
	## Où poser les flammes (bougies, lampes), dans le repère de parent.
	var out: Array[Vector3] = []
	for f: Vector3 in catalog()[nom]["feux"]:
		out.append(xf * f)
	return out
