extends RefCounted
## Végétation scannée (tools/assets/make_flora.py, sources dans SOURCES.md).
## const Flora = preload("res://kit/flora/flora.gd")
## Flora.sapin(0) -> {"mesh", "material", "near", "mid", "far", "levels"} prêt pour un MultiMeshInstance3D.
## Un arbre a trois niveaux : près (moins de 1400 triangles), moyen (moins de 350), lointain (une image tournée vers
## l'oeil). Les maillages ont une hauteur de 1 : l'échelle de l'instance est la hauteur de l'arbre en mètres.
## kit/flora/field.gd s'occupe de tout afficher ; ces fonctions servent aux décors isolés et aux tests.

const DIR := "res://kit/flora/"
const LEAF = preload("res://kit/flora/leaf.gdshader")
const FAR = preload("res://kit/flora/far.gdshader")

## Fondus entre niveaux : [début, fin] en mètres.
const NEAR := [15.0, 18.0]
const MID := [46.0, 52.0]
const VIEW := 130.0
## Sous-bois : disparition des petites plantes.
const LOW := [21.0, 26.0]
## Souplesse d'ensemble au vent, part de la hauteur.
const LEAN := {"sapin_a": .012, "sapin_b": .014, "sapin_c": .022, "sapin_d": .022, "pin": .013, "mort_a": .003, "mort_b": .004, "mort_c": .003, "chene": .004, "bouleau": .016}

const SMALL := ["champignons", "branche_a", "branche_b", "branche_c", "racine_a"]

static var _trees := {}
static var _under := {}
static var _mesh := {}
static var _mats := {}

static func trees() -> Dictionary:
	## Fiche de chaque arbre : hauteur réelle du scan (h), demi-largeur (span), ligne de l'imposteur (row), écorce (bark).
	if _trees.is_empty():
		_trees = (load(DIR + "arbres.json") as JSON).data
	return _trees

static func _load() -> void:
	if not _mesh.is_empty():
		return
	for file in ["arbres.glb", "sousbois.glb"]:
		if not ResourceLoader.exists(DIR + file):
			continue
		var scene: Node = (load(DIR + file) as PackedScene).instantiate()
		for n: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_mesh[String(n.name)] = n.mesh
		scene.free()
	for k: String in trees():
		var near: ArrayMesh = _mesh[k + "_near"]
		near.surface_set_material(0, leaf("near"))
		near.surface_set_material(1, bark(trees()[k]["bark"]))
		(_mesh[k + "_mid"] as ArrayMesh).surface_set_material(0, leaf("mid"))
	for k: String in under():
		if _mesh.has(k):
			(_mesh[k] as ArrayMesh).surface_set_material(0, leaf("low") if under()[k]["leaf"] else solid(k in SMALL, k in ["roche_d", "roche_e", "roche_f"]))

static func under() -> Dictionary:
	## Fiches du sous-bois : taille réelle des volumes (t), triangles (tri), feuillage ou volume (leaf), tuiles d'herbe.
	if _under.is_empty() and ResourceLoader.exists(DIR + "sousbois.json"):
		_under = (load(DIR + "sousbois.json") as JSON).data
	return _under

static func step(p: Vector3) -> void:
	## Position de la créature : fougères, ronces et herbes se couchent sous ses pas.
	leaf("low").set_shader_parameter("walker", p)

static func mesh(n: String) -> ArrayMesh:
	_load()
	return _mesh[n]

static func has(n: String) -> bool:
	_load()
	return _mesh.has(n)

static func _make(key: String, tex: String, range: Vector4, more := {}) -> ShaderMaterial:
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = LEAF
		var ext := ".png" if tex == "leaf" else ".jpg"
		m.set_shader_parameter("atlas", load(DIR + tex + "_col" + ext))
		m.set_shader_parameter("relief", load(DIR + tex + "_nor.jpg"))
		m.set_shader_parameter("range", range)
		for k: String in more:
			m.set_shader_parameter(k, more[k])
		_mats[key] = m
	return _mats[key]

static func leaf(level: String) -> ShaderMaterial:
	## Feuillage : "near", "mid", "cast" (ombres portées, sans fondu).
	match level:
		"near": return _make("near", "leaf", Vector4(-2, -1, NEAR[0], NEAR[1]))
		"mid": return _make("mid", "leaf", Vector4(NEAR[0], NEAR[1], MID[0], MID[1]))
		"low": return _make("low", "leaf", Vector4(-2, -1, LOW[0], LOW[1]), {"press": 1.0, "cut": 0.5, "gain": Vector3(0.85, 0.82, 0.84)})
	return _make("cast", "leaf", Vector4(-2, -1, 1e6, 2e6))

static func bark(n: String) -> ShaderMaterial:
	return _make("bark_" + n, "bark_" + n, Vector4(-2, -1, NEAR[0], NEAR[1]))

static func solid(small := false, stone := false) -> ShaderMaterial:
	## Rochers, souches, troncs couchés, racines, branches mortes, champignons.
	if stone:
		return _make("solid_stone", "solid", Vector4(-2, -1, 25, 30), {"moss": 1.0})
	if small:
		return _make("solid_small", "solid", Vector4(-2, -1, LOW[0], LOW[1]), {"moss": 0.7})
	return _make("solid", "solid", Vector4(-2, -1, 44, 51), {"moss": 1.0})

static func far() -> ShaderMaterial:
	if not _mats.has("far"):
		var m := ShaderMaterial.new()
		m.shader = FAR
		m.set_shader_parameter("atlas", load(DIR + "far_col.png"))
		m.set_shader_parameter("relief", load(DIR + "far_nor.jpg"))
		m.set_shader_parameter("rows", float(trees().size()))
		m.set_shader_parameter("range", Vector2(MID[0], MID[1]))
		_mats["far"] = m
	return _mats["far"]

static func quad() -> ArrayMesh:
	## Support des imposteurs : un rectangle, pied au sol.
	if not _mesh.has("quad"):
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-.5, 0, 0), Vector3(.5, 0, 0), Vector3(.5, 1, 0), Vector3(-.5, 1, 0)])
		a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_load()
		_mesh["quad"] = m
	return _mesh["quad"]

static func tree(kind: String) -> Dictionary:
	return {"mesh": mesh(kind + "_near"), "mid_mesh": mesh(kind + "_mid"), "far_mesh": quad(), "material": leaf("near"), "bark": bark(trees()[kind]["bark"]),
		"mid_material": leaf("mid"), "far_material": far(), "near": NEAR[1], "mid": MID[1], "far": VIEW, "height": float(trees()[kind]["h"])}

static func sapin(i := 0) -> Dictionary: return tree(["sapin_a", "sapin_b"][posmod(i, 2)])
static func jeune(i := 0) -> Dictionary: return tree(["sapin_c", "sapin_d"][posmod(i, 2)])
static func mort(i := 0) -> Dictionary: return tree(["mort_a", "mort_b", "mort_c"][posmod(i, 3)])
static func pin() -> Dictionary: return tree("pin")
static func chene() -> Dictionary: return tree("chene")
static func bouleau() -> Dictionary: return tree("bouleau")

static func hash2(x: float, z: float, salt := 0.0) -> float:
	## Tirage stable d'après un lieu : aucun générateur partagé n'est touché.
	return fposmod(sin(x * 12.9898 + z * 78.233 + salt * 37.719) * 43758.5453, 1.0)

static func species(x: float, z: float, h: float, deep: bool) -> String:
	## Espèce d'un sapin du monde d'après son lieu et sa taille.
	var r := hash2(x, z, 1.0)
	var s := hash2(x, z, 2.0)
	if r < (0.13 if deep else 0.075):
		return "mort_a" if s < 0.45 else ("mort_b" if s < 0.75 else "mort_c")
	if h < 11.0:
		return "sapin_c" if s < 0.5 else "sapin_d"
	if r > 0.87 and not deep:
		return "pin"
	return "sapin_a" if s < (0.75 if h > 15.0 else 0.4) else "sapin_b"

## Nombre de réels par instance dans le tampon.
const STRIDE := 20

static func pack(pos: Vector3, basis: Basis, custom: Color) -> PackedFloat32Array:
	## Une instance au format du tampon de MultiMesh : transformée, couleur blanche, donnée personnalisée.
	## (Sans couleur, le rendu Compatibility multiplie COLOR par une valeur non initialisée.)
	return PackedFloat32Array([basis.x.x, basis.y.x, basis.z.x, pos.x, basis.x.y, basis.y.y, basis.z.y, pos.y, basis.x.z, basis.y.z, basis.z.z, pos.z,
		1, 1, 1, 1, custom.r, custom.g, custom.b, custom.a])
