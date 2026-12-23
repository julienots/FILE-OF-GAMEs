extends RefCounted
## Matières des volailles : une robe par race, partagées entre les poules identiques.
const PLUMAGE = preload("res://shaders/plumage.gdshader")
const CHAIR = preload("res://shaders/chair.gdshader")
const ROBES := {
	"rousse": {"corps": Color("6f4029"), "poitrail": Color("79492e"), "camail": Color("8f6238"), "aile": Color("633824"), "queue": Color("2a1f1c"), "lisere": Color("54230f"), "lisere_force": .45, "irise": .5},
	"blanche": {"corps": Color("d8d0c2"), "poitrail": Color("ddd6c9"), "camail": Color("e2dccf"), "aile": Color("d2cabb"), "queue": Color("cfc8ba"), "lisere": Color("b0a694"), "lisere_force": .35, "irise": 0.},
	"sussex": {"corps": Color("d9d2c4"), "poitrail": Color("ddd7ca"), "camail": Color("3a3632"), "aile": Color("d2cbbd"), "queue": Color("25211f"), "lisere": Color("e6e0d2"), "lisere_force": .6, "irise": .4},
	"noire": {"corps": Color("231d1c"), "poitrail": Color("271f1c"), "camail": Color("7a3d18"), "aile": Color("1f1a1a"), "queue": Color("17151a"), "lisere": Color("151112"), "lisere_force": .7, "irise": 1.},
	"coucou": {"corps": Color("a8a6a2"), "poitrail": Color("b0aeaa"), "camail": Color("b9b6b0"), "aile": Color("9f9d9a"), "queue": Color("8c8a88"), "lisere": Color("5c5b5c"), "lisere_force": .2, "irise": 0., "barres": .85, "barre_c": Color("38383c")},
	"fauve": {"corps": Color("b97f3e"), "poitrail": Color("c28a48"), "camail": Color("c08038"), "aile": Color("a86f34"), "queue": Color("4a2f1d"), "lisere": Color("e0bd83"), "lisere_force": .5, "irise": .2},
	"poussin": {"corps": Color("cf9f45"), "poitrail": Color("d9b364"), "camail": Color("c48f38"), "aile": Color("bd8a38"), "queue": Color("a87a30"), "lisere": Color("e2c27a"), "lisere_force": .7, "irise": 0., "duvet": 1.},
	"monstre": {"corps": Color("0f0c0d"), "poitrail": Color("150e0f"), "camail": Color("1a0f0f"), "aile": Color("0d0b0c"), "queue": Color("0b0a0d"), "lisere": Color("2a0b0b"), "lisere_force": .8, "irise": 1.2}}
static var _m := {}
static func plumage(robe: String, propre := false) -> ShaderMaterial:
	if _m.has(robe) and not propre: return _m[robe]
	var m := ShaderMaterial.new(); m.shader = PLUMAGE
	m.set_shader_parameter("planche", load("res://modeles/plumes.png")); m.set_shader_parameter("relief", load("res://modeles/plumes_n.jpg"))
	for k in ROBES[robe]: m.set_shader_parameter(k, ROBES[robe][k])
	if not propre: _m[robe] = m
	return m
static func chair(robe := "", propre := false) -> ShaderMaterial:
	var cle := "chair_" + robe
	if _m.has(cle) and not propre: return _m[cle]
	var m := ShaderMaterial.new(); m.shader = CHAIR; m.set_shader_parameter("grain", load("res://modeles/grain.png"))
	if robe in ["blanche", "sussex"]: m.set_shader_parameter("teinte_patte", Color(1.15, 1.05, 1.0))
	if robe == "noire": m.set_shader_parameter("teinte_patte", Color(.55, .55, .6))
	if robe == "poussin": m.set_shader_parameter("iris", Color("1a0f0a"))
	if not propre: _m[cle] = m
	return m
## Pose les matières sur un modèle ; propre = matières à soi (joueuse).
static func habille(n: Node, robe: String, propre := false) -> Array:
	var p := plumage(robe, propre); var c := chair(robe, propre)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var nom := m.mesh.surface_get_material(i).resource_name if m.mesh.surface_get_material(i) else ""
			m.set_surface_override_material(i, p if nom == "plumage" else c)
	return [p, c]
