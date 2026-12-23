extends Node3D
## La ferme et ses alentours. var m = preload("res://monde/monde.gd").new(); add_child(m); attendre m.pret.
## Repère : poulailler en (0,0), z- au nord. Le ciel (ciel.gd) est un nœud à part, trouvé par son groupe "ciel".

## Points utiles. y = 0 : à poser au sol avec lieu(nom) ; sinon hauteur vraie.
const LIEUX := {
	"nid_1": Vector3(-2.46, .95, -1.70), "nid_2": Vector3(-1.94, .95, -1.70), "nid_3": Vector3(-1.42, .95, -1.70), "nid_4": Vector3(-.90, .95, -1.70),
	"perchoir": [Vector3(.10, 1.145, -.55), Vector3(.75, 1.145, -.55), Vector3(1.40, 1.145, -.55), Vector3(2.05, 1.145, -.55), Vector3(.10, 1.525, -.95), Vector3(.75, 1.525, -.95), Vector3(1.40, 1.525, -.95), Vector3(2.05, 1.525, -.95),
		Vector3(.10, 1.895, -1.35), Vector3(.75, 1.895, -1.35), Vector3(1.40, 1.895, -1.35), Vector3(2.05, 1.895, -1.35)],
	"trappe": Vector3(-1.19, .704, 2.03), "porte": Vector3(1.88, .704, 2.01), "rampe": Vector3(-1.19, 0, 3.75), "lanterne_poulailler": Vector3(1.2, 2.56, .3),
	"sous_poulailler": Vector3(-.6, 0, .1), "graine": Vector3(.35, 0, -.75),
	"mangeoire": Vector3(3.5, 0, 5.5), "abreuvoir": Vector3(-3, 0, 6.5), "poussiere": Vector3(7.5, 0, 5), "fumier": Vector3(10.6, 0, -5.6),
	"trou": Vector3(-11.41, 0, -10.0), "portail": Vector3(13, 0, 3), "maison_porte": Vector3(28.9, 0, -8), "grange": Vector3(20, 0, -31.8), "puits": Vector3(27, 0, -17.4),
	"etang": Vector3(-55.5, 0, 92), "foret": Vector3(-12, 0, -92), "ble": Vector3(-46, 0, -10), "chemin_sud": Vector3(22, 0, 34), "pommier": Vector3(-8.5, 0, 5.5), "pre": Vector3(52, 0, 14),
	"ronde": [Vector3(25.5, 0, -6), Vector3(21.5, 0, -14), Vector3(20.5, 0, -28), Vector3(8, 0, -24.5), Vector3(-6, 0, -13.5), Vector3(-15.5, 0, -5), Vector3(-15, 0, 9), Vector3(-2, 0, 13.5), Vector3(15.5, 0, 11), Vector3(16.5, 0, 3.5), Vector3(24, 0, -3)],
}
const EAU := -0.62
const OMBRES := [Vector4(0, 0, 3.2, 2.2), Vector4(34, -8, 4.1, 7.1), Vector4(20, -38, 8.1, 5.1)]
const OMBRES_Y := [Vector4(.6, 2.9, 0, 0), Vector4(-1, 5.2, 0, 0), Vector4(-1, 6.0, 0, 0)]
signal pret_a_jouer
var pret := false
var progres := 0.0
var terrain: Node3D
var bati: Node3D
var semis: Node3D
var arbres: Node3D
var decor: Node3D
var ciel: Node3D
var ouvert := {"trappe": true, "porte": false, "portail": false, "trou": false}
var _verts: Array[ShaderMaterial] = []     # matières éclairées au sommet (lumiere.gdshaderinc)
var _tour := -1
var _abri := 0.0
var _dedans := false
var _pas := Vector3.ZERO
var _lueur: OmniLight3D

func _ready() -> void:
	process_priority = 100     # après la caméra du jeu
	terrain = preload("res://monde/sol.gd").new(); terrain.charge(); add_child(terrain); progres = .2; await get_tree().process_frame
	terrain.batit(); progres = .3; await get_tree().process_frame
	terrain.collision(); progres = .5; await get_tree().process_frame
	bati = preload("res://monde/bati.gd").new(); add_child(bati); bati.charge(terrain); progres = .8; await get_tree().process_frame
	semis = preload("res://monde/semis.gd").new(); add_child(semis); semis.batit(terrain)
	progres = .9; await get_tree().process_frame
	arbres = preload("res://monde/arbres.gd").new(); add_child(arbres); arbres.batit(terrain)
	decor = preload("res://monde/decor.gd").new(); add_child(decor); decor.batit(terrain, bati, arbres.mats[0])
	for k in semis.couches: _verts.append(k["mat"])
	_verts.append_array(arbres.mats)
	for k in _verts: k.set_shader_parameter("l_boite", OMBRES); k.set_shader_parameter("l_boite_y", OMBRES_Y)
	_lueur = OmniLight3D.new(); _lueur.position = Vector3(28.4, 1.9, -8); _lueur.light_color = Color(1, .62, .30); _lueur.light_energy = 1.1; _lueur.omni_range = 11.0; _lueur.omni_attenuation = 1.4; _lueur.visible = false; add_child(_lueur)
	qualite(2)
	ouvre("trappe", true, 0.0)
	progres = 1.0; pret = true; pret_a_jouer.emit()

func _process(dt: float) -> void:
	if not pret: return
	var c := get_viewport().get_camera_3d()
	if c == null: return
	terrain.suit(c); semis.suit(c, terrain); semis.respire(dt)
	if arbres.suit(c):
		for k in semis.couches: k["mat"].set_shader_parameter("l_boule", arbres.boules)
	if ciel == null: ciel = get_tree().get_first_node_in_group("ciel")
	if ciel == null: return
	# La caméra sous un toit : l'oeil s'habitue à la pénombre.
	var a := _couvert(c.global_position); _abri = a if absf(a - _abri) < .01 or dt > .25 else lerpf(_abri, a, 1.0 - exp(-3.5 * dt))
	if (a > .8) != _dedans: _dedans = a > .8; bati.dedans(_dedans); _tour = -1
	if absf(ciel.abri - _abri) > .004: ciel.abri = _abri
	if ciel.tour != _tour:
		_tour = ciel.tour; var l: Dictionary = ciel.lampe_ciel; 
		for k in _verts: k.set_shader_parameter("l_dir", l["dir"]); k.set_shader_parameter("l_dir_c", l["direct"]); k.set_shader_parameter("l_haut", l["haut"]); k.set_shader_parameter("l_cote", l["cote"]); k.set_shader_parameter("l_bas", l["bas"])
		decor.lumiere(l, _dedans)
		var dd: Vector3 = l["direct"]; dd = dd.lerp(Vector3.ONE * (dd.x + dd.y + dd.z) / 3.0, .55)     # dedans, le soleil bas a déjà rebondi : moins orange
		terrain.mat.set_shader_parameter("rebond", (l["haut"] + l["cote"]) * .16 * Vector3(1.10, .98, .80) + dd * .10 + Vector3(.018, .024, .036))
		bati.mat.set_shader_parameter("rebond", ((l["haut"] + l["cote"]) * .46 + dd * .34) * Vector3(1.12, .98, .78) + Vector3(.045, .060, .088))

static func _couvert(p: Vector3) -> float:
	if absf(p.x) < 3.05 and absf(p.z) < 2.05: return 1.0 if p.y > .55 and p.y < 3.2 else (.85 if p.y <= .55 else 0.0)
	if p.x > 12.2 and p.x < 27.8 and p.z > -42.8 and p.z < -33.2 and p.y < 6.0: return .8
	return 0.0

func lieu(nom: String) -> Vector3:
	## Point nommé, posé au sol. Pour une liste : son premier point.
	var v = LIEUX.get(nom, Vector3.ZERO)
	if v is Array: v = v[0]
	return v if v.y > .3 else Vector3(v.x, terrain.hauteur(v.x, v.z), v.z)

func hauteur(x: float, z: float) -> float: return terrain.hauteur(x, z)
func normale(x: float, z: float) -> Vector3: return terrain.normale(x, z)
static func route_x(z: float) -> float: return 21.5 + smoothstep(5.0, 70.0, z) * (7.0 * sin(z / 58.0) + 3.0 * sin(z / 23.0 + 1.0))

func sol(x: float, z: float, y := INF) -> String:
	## Matière sous les pieds. Dans l'emprise du poulailler, y tranche entre plancher et dessous ; sans y, le dernier marcheur() fait foi.
	if y == INF and Vector2(x - _pas.x, z - _pas.z).length() < .6: y = _pas.y
	if absf(x) < 3.05 and absf(z) < 2.05 and y > .45: return "paille"
	if y != INF and y > .06 and ((absf(x + 1.19) < .28 and z > 2.0 and z < 3.55) or (x > 1.3 and x < 2.5 and z > 2.0 and z < 2.7)) and y - terrain.hauteur(x, z) > .05: return "bois"
	var a: Color = terrain.masque_a(x, z); var m: Color = terrain.masque_moy(x, z)
	if terrain.hauteur(x, z) < EAU + .02 and Vector2((x + 70) / 1.25, z - 90).length() < 24.0: return "eau"
	if m.g > .5: return "chaume"
	var b := maxf(a.a, m.a if not terrain.dans(terrain.FIN, x, z) else 0.0); var k := maxf(maxf(a.r, a.g), maxf(a.b, b))
	if k < .42: return "herbe"
	if a.b * 1.15 >= k: return "paille"
	if a.g >= k: return "boue"
	return "chemin" if b >= k else "terre"

func ouvre(nom: String, oui: bool, duree := .9) -> void:
	## "trappe" (coulisse vers le haut), "porte", "portail".
	if not ouvert.has(nom): return
	ouvert[nom] = oui
	match nom:
		"trappe": bati.bouge("trappe", Transform3D(Basis.IDENTITY, Vector3(0, .57, 0)) if oui else Transform3D.IDENTITY, duree)
		"porte": bati.bouge("porte", Transform3D(Basis(Vector3.UP, 1.85), Vector3.ZERO) if oui else Transform3D.IDENTITY, duree)
		"portail": bati.bouge("portail", Transform3D(Basis(Vector3.UP, -1.75), Vector3.ZERO) if oui else Transform3D.IDENTITY, duree * 1.4)

func trou_ouvert(oui: bool) -> void:
	## La planche qui bouchait le trou du grillage est arrachée et gît à côté.
	if ouvert["trou"] == oui: return
	ouvert["trou"] = oui
	bati.bouge("planche_trou", Transform3D(Basis(Vector3.UP, .5) * Basis(Vector3.RIGHT, 1.48), Vector3(-1.05, .05, .35)) if oui else Transform3D.IDENTITY, 0.0)

func fenetres(oui: bool) -> void:
	bati.mat_fenetre.set_shader_parameter("allume", 1.0 if oui else 0.0); _lueur.visible = oui

func marcheur(p: Vector3) -> void:
	_pas = p; semis.marcheur(p)

func qualite(n: int) -> void:
	n = clampi(n, 0, 3)
	semis.qualite(n); arbres.qualite(n); terrain.finesse = [2.1, 2.3, 2.7, 4.2][n]; terrain.mat.set_shader_parameter("fin", 0.0 if n == 0 else 1.0); terrain._oeil = Vector3(1e9, 0, 0)
	bati.qualite(n)
