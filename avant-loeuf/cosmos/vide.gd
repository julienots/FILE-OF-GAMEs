extends Node3D
## Chapitre 8, fin : les galaxies, la dernière étoile, l'oeil, l'oeuf. Première version (formes simples), API définitive.
var pret := false
var progres := 0.0
var bouche: Callable
var cible: Node3D
var galaxies: Array[Dictionary] = []
var derniere: Node3D
var oeuf: Node3D
var iris: Node3D                       # l'oeil immense, en (0, 0, -2400), tourné vers +Z
func _ready() -> void:
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color.BLACK; e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.4, .4, .6); add_child(e)
	var h := RandomNumberGenerator.new(); h.seed = 4
	for i in 20: var r := h.randf_range(50, 130); var a := i * 2.39996; var m := _boule(r, Color.from_hsv(h.randf(), .3, .8)); m.scale.y = .1; m.position = Vector3(cos(a) * (220 + i * 30), h.randf_range(-160, 160), sin(a) * (220 + i * 30)); galaxies.append({"nom": "Galaxie %d" % i, "noeud": m, "rayon": r, "avale": false, "depart": m.position})
	derniere = _boule(1.5, Color.WHITE); derniere.position = Vector3(0, 20, -500); derniere.visible = false
	iris = _boule(1100, Color.WHITE); iris.position = Vector3(0, 0, -2400); iris.visible = false
	oeuf = _boule(30, Color(.9, .8, .7)); oeuf.scale.y = 1.3; oeuf.visible = false
	await get_tree().process_frame; progres = 1.0; pret = true
func _boule(r: float, c: Color) -> MeshInstance3D: var m := MeshInstance3D.new(); m.mesh = SphereMesh.new(); m.mesh.radius = r; m.mesh.height = 2 * r; var k := StandardMaterial3D.new(); k.albedo_color = c; k.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.material_override = k; add_child(m); return m
func qualite(_n: int) -> void: pass
func eclaire(_n: Node3D) -> void: pass
func avale(i: int, t: float) -> void:
	if i < 0 or i >= galaxies.size(): return
	var a := galaxies[i]; a.avale = t >= 1.0; a.noeud.visible = t < 1.0; a.noeud.global_position = (a.depart as Vector3).lerp(bouche.call() if bouche.is_valid() else a.depart, t); a.noeud.scale = Vector3(1, .1, 1) * maxf(.001, 1.0 - t)
func eteint(x: float) -> void: derniere.visible = x > .6; for g in galaxies: if not g.avale: g.noeud.visible = x < .5
func oeil(x: float) -> void: iris.visible = x > 0.0; iris.scale.y = maxf(.001, x)
func naissance(x: float) -> void: oeuf.visible = x > 0.0
