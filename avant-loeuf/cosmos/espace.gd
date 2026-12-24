extends Node3D
## Chapitre 8 : des grains. Première version (formes simples), API et distances définitives.
signal touche(force: float)
signal annonce(dir: Vector3)           # éruption dans 1,5 s, vers dir
var pret := false
var progres := 0.0
var bouche: Callable
var cible: Node3D
var astres: Array[Dictionary] = []
var soleil: Node3D
const R_SOLEIL := 230.0
const P_SOLEIL := Vector3(0, 0, -950)
## nom, rayon, angle autour du Soleil (degrés), distance au Soleil, hauteur
const PARCOURS := [["Lune", 22.0, 13.0, 935.0, 14.0], ["Mars", 30.0, 33.0, 950.0, -18.0], ["Ceinture", 60.0, 52.0, 960.0, 6.0], ["Jupiter", 110.0, 76.0, 1040.0, 30.0], ["Saturne", 90.0, 106.0, 1010.0, -25.0], ["Uranus", 52.0, 133.0, 960.0, 25.0], ["Neptune", 50.0, 157.0, 940.0, -20.0], ["Vénus", 40.0, 190.0, 720.0, 16.0], ["Mercure", 20.0, 222.0, 520.0, -10.0]]
static func place(i: int) -> Vector3: var a := deg_to_rad(PARCOURS[i][2]); return P_SOLEIL + Vector3(sin(a) * PARCOURS[i][3], PARCOURS[i][4], cos(a) * PARCOURS[i][3])
func _ready() -> void:
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color.BLACK; e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.2, .25, .4); e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; add_child(e)
	var o := OmniLight3D.new(); o.omni_range = 4000; o.omni_attenuation = .01; o.light_energy = 2.0; add_child(o); o.position = P_SOLEIL
	for i in PARCOURS.size(): var m := _boule(PARCOURS[i][1], Color.from_hsv(i * .1, .4, .8)); m.position = place(i); astres.append({"nom": PARCOURS[i][0], "noeud": m, "rayon": PARCOURS[i][1], "avale": false, "depart": place(i)})
	soleil = _boule(R_SOLEIL, Color.WHITE); soleil.position = P_SOLEIL; (soleil as MeshInstance3D).material_override.emission_enabled = true; (soleil as MeshInstance3D).material_override.emission = Color(3, 2, 1)
	await get_tree().process_frame; progres = 1.0; pret = true
func _boule(r: float, c: Color) -> MeshInstance3D: var m := MeshInstance3D.new(); m.mesh = SphereMesh.new(); m.mesh.radius = r; m.mesh.height = 2 * r; var k := StandardMaterial3D.new(); k.albedo_color = c; m.material_override = k; add_child(m); return m
func qualite(_n: int) -> void: pass
func eclaire(_n: Node3D) -> void: pass
func _b(d: Vector3) -> Vector3: return bouche.call() if bouche.is_valid() else d
func avale(i: int, t: float) -> void:
	if i < 0 or i >= astres.size(): return
	var a := astres[i]; a.avale = t >= 1.0; a.noeud.visible = t < 1.0; a.noeud.global_position = (a.depart as Vector3).lerp(_b(a.depart), t); a.noeud.scale = Vector3.ONE * maxf(.001, 1.0 - t)
func eruption() -> void:
	var c: Vector3 = cible.global_position if is_instance_valid(cible) else Vector3.ZERO; var d := (c - P_SOLEIL).normalized(); annonce.emit(d); await get_tree().create_timer(1.5, false).timeout
	if is_instance_valid(cible) and (cible.global_position - P_SOLEIL).normalized().angle_to(d) < .12: touche.emit(.5)
func avale_soleil(x: float) -> void: soleil.visible = x < 1.0; soleil.scale = Vector3.ONE * maxf(.001, 1.0 - x)
