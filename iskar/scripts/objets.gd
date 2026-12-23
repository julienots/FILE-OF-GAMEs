class_name Objets
## Maillages d'objets (models/objets) et matières partagées.
static var _m := {}
static var _mat := {}
const DIR := "res://models/objets/"
static func mesh(n: String) -> Mesh:
	if not _m.has(n):
		var s: Node = (load(DIR + n + ".glb") as PackedScene).instantiate()
		var l := s.find_children("*", "MeshInstance3D", true, false)
		_m[n] = (l[0] if not l.is_empty() else s).mesh; s.free()
	return _m[n]
## Trois carrosseries, tirées de la couleur : la voiture garde la sienne quand Iskar l'arrache.
static func auto(c: Color) -> String: return ["voiture", "voiture_b", "voiture_c"][int(c.r8 * 7 + c.g8 * 3 + c.b8) % 3]
const STYLE := {"halle": 1, "baraque": 2, "maison": 2, "navire": 3, "grue": 3, "cuve": 3, "wagon": 3, "loco": 3, "cheminee": 4, "relais": 3, "mirador": 2, "ferme": 5, "logis": 5, "grange": 2, "silo": 3, "pylone": 3, "chateau_eau": 3, "pompe": 3, "balancier": 3, "phare_mer": 4}
static func mat(c := Color(0.5, 0.5, 0.5), n := "") -> ShaderMaterial:
	var st: int = STYLE.get(n, 0); var k := c.to_html() + str(st)
	if not _mat.has(k):
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/objet.gdshader"); m.set_shader_parameter("peinture", c); m.set_shader_parameter("style", st); m.set_shader_parameter("bruit", load("res://tex/clouds.png")); _mat[k] = m
	return _mat[k]
static func noeud(n: String, c := Color(0.5, 0.5, 0.5), loin := 0.0) -> MeshInstance3D:
	var o := MeshInstance3D.new(); o.mesh = mesh(auto(c) if n == "voiture" else n); o.material_override = mat(c, n); o.name = n
	if loin > 0: o.visibility_range_end = loin
	if n == "voiture": # au-delà de 26 m, la version légère prend le relais
		var l := MeshInstance3D.new(); l.mesh = mesh(auto(c) + "_l"); l.material_override = o.material_override; l.visibility_range_begin = 26.0; l.visibility_range_end = loin; o.visibility_range_end = 26.0; o.add_child(l)
	elif n == "pylone": var l := MeshInstance3D.new(); l.mesh = mesh("pylone_l"); l.material_override = o.material_override; l.visibility_range_begin = 110.0; l.visibility_range_end = loin; l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.visibility_range_end = 110.0; o.add_child(l)
	return o
static func foule(n: String, xf: Array, cols: Array = [], loin := 0.0, ombre := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true; mm.mesh = mesh(n) if n != "" else null; mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i]); mm.set_instance_color(i, Color.WHITE); mm.set_instance_custom_data(i, cols[i % cols.size()] if not cols.is_empty() else Color(0.5, 0.5, 0.5))
	var o := MultiMeshInstance3D.new(); o.multimesh = mm
	if not _mat.has("multi"): var m := ShaderMaterial.new(); m.shader = load("res://shaders/multi.gdshader"); m.set_shader_parameter("bruit", load("res://tex/clouds.png")); _mat["multi"] = m
	o.material_override = _mat["multi"]; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombre else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if loin > 0: o.visibility_range_end = loin
	return o
