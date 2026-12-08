extends Node3D
## Résidence Les Aubépines : construction du quartier.
## Plan (x vers l'est, z vers le sud, en mètres) :
##   avenue des Aubépines (z≈0) de x=-70 à 60 ; rond-point à (-46, 0) ;
##   rue des Écoles (x≈-37), allée des Tilleuls (z≈47), passage du Stade (x≈30) ;
##   au nord : maisons, immeuble (hall, ascenseur, toit, local technique), cour et local vélos ;
##   au sud : arrêt de bus, boulangerie (arrière-boutique, chambre froide, cour), venelle,
##   salle des fêtes (porte de service), place de la fête, jardin d'Élise, maisons de l'allée ;
##   à l'est : la rue du Stade, puis la chicane de haies qui raccorde à l'entrée ouest (boucle).
## Tout est généré ici ; les règles (caméras, passages, Nora) sont branchées par game.gd.
const Kit = preload("res://ciel/world/kit.gd")
const Tuning = preload("res://ciel/core/tuning.gd")
const Door = preload("res://ciel/world/door.gd")
const Movable = preload("res://ciel/world/movable.gd")
const Interactable = preload("res://ciel/world/interactable.gd")
const SkyBox = preload("res://ciel/world/sky.gd")

const W := Tuning.LAYER_WORLD
const O := Tuning.LAYER_OCCLUDER
const SOLID := W | O

# Palette du quartier (5 dominantes : crème, ciel pastel, vert haie, terre cuite, goudron)
const CREAM := [Color("efe3cc"), Color("e8d6b9"), Color("f3e8d3"), Color("e6d2c0"), Color("ead9b0")]
const SHUTTERS := [Color("8fa3a8"), Color("9bb08a"), Color("b98c6e"), Color("a7a2c0"), Color("c7b59a")]
const TILE := Color("b56a4f")
const SLATE := Color("6b6e75")
const ASPHALT := Color("4b4c52")
const WALK := Color("bdb6aa")
const CURB := Color("dcd5c8")
const GRASS := Color("86a061")
const HEDGE := Color("4f6b42")
const PAVING := Color("cfc2ab")
const WOOD := Color("8a6a4f")
const METAL := Color("6f757c")

var kit: Kit
var sky := SkyBox.new()
var low := false
var doors := {}           # id -> Door
var ends := {}            # id -> Node3D (seuils de passage)
var points := {}          # id -> Vector3 (repères : reprises, habitants, actions)
var cams := []            # descriptions des caméras à créer
var movables := {}        # id -> Movable
var spots := {}           # id -> Interactable (examiner, panneau…)
var props := {}           # id -> Node3D (bâche, table de Bernard, linge, triporteur…)
var nav := []             # [[a, b], …] arêtes du graphe de marche des habitants

func build(is_low: bool) -> void:
	low = is_low
	kit = Kit.new(self)
	_ground_and_streets()
	_corridor(Tuning.LOOP_EXIT_PLANE - 20.0)                         # sortie (est)
	_corridor(Tuning.LOOP_EXIT_PLANE - 20.0 - Tuning.LOOP_OFFSET)   # entrée (ouest), identique
	_perimeter()
	_houses()
	_immeuble()
	_bakery()
	_venelle_and_salle()
	_place()
	_gardens()
	_street_furniture()
	add_child(sky)
	sky.build(kit, low)
	_backstage_walkway()
	kit.flush()
	_points()
	_nav()

# ---------------------------------------------------------------- sol et rues
func _ground_and_streets() -> void:
	kit.box(Vector3(-5, -0.25, 10), Vector3(250, 0.5, 160), GRASS, W, "herbe")
	# avenue et trottoirs
	kit.box(Vector3(-5, 0.01, 0), Vector3(130, 0.04, 7.0), ASPHALT, W, "asphalte")
	for s in [-1, 1]:
		kit.box(Vector3(-5, 0.07, s * 4.6), Vector3(130, 0.14, 2.2), WALK, W, "pierre")
		kit.deco(Vector3(-5, 0.08, s * 3.55), Vector3(130, 0.16, 0.18), CURB)
	# marquage discontinu
	for i in 40:
		kit.deco(Vector3(-66 + i * 3.2, 0.035, 0), Vector3(1.6, 0.01, 0.12), Color("e9e4d6"))
	# rond-point
	var c := Vector3(-46, 0, 0)
	for i in 24:
		var a := TAU * i / 24.0
		kit.box(c + Vector3(cos(a), 0, sin(a)) * 7.6 + Vector3(0, 0.015, 0), Vector3(5.2, 0.05, 2.4), ASPHALT, W, "asphalte", -a)
	kit.box(c + Vector3(0, 0.15, 0), Vector3(7.4, 0.3, 7.4), GRASS, W, "herbe", PI / 4)
	kit.cyl(c + Vector3(0, 0.3, 0), 0.25, 3.0, WOOD)
	kit.blob(c + Vector3(0, 4.2, 0), Vector3(2.4, 2.0, 2.4), Color("5f7f4a"))
	for i in 6:
		var a := TAU * i / 6.0
		kit.blob(c + Vector3(cos(a) * 2.6, 0.55, sin(a) * 2.6), Vector3(0.6, 0.4, 0.6), Color("c97a8a") if i % 2 == 0 else Color("e6c34f"))
	# rue des Écoles (ouest), allée des Tilleuls (sud), passage du Stade (est)
	kit.box(Vector3(-37, 0.01, 24), Vector3(6, 0.04, 40), ASPHALT, W, "asphalte")
	kit.box(Vector3(-5, 0.01, 47), Vector3(70, 0.04, 6), ASPHALT, W, "asphalte")
	kit.box(Vector3(30, 0.01, 25), Vector3(4, 0.04, 44), WALK, W, "pierre")
	for z in [10.0, 38.0]:
		kit.deco(Vector3(-37, 0.04, z), Vector3(5.6, 0.01, 0.4), Color("e9e4d6"))
	# trottoirs de l'allée
	kit.box(Vector3(-5, 0.07, 43.4), Vector3(70, 0.14, 1.4), WALK, W, "pierre")
	kit.box(Vector3(-5, 0.07, 50.6), Vector3(70, 0.14, 1.4), WALK, W, "pierre")

# ---------------------------------------------------------------- boucle : la chicane
## Couloir de haies de 40 m commençant en x0. Les deux couloirs sont strictement identiques.
func _corridor(x0: float) -> void:
	var y := 0.01
	var roads := [Rect2(x0, -3, 16, 6), Rect2(x0 + 10, 3, 6, 16), Rect2(x0 + 10, 13, 20, 6), Rect2(x0 + 24, -3, 6, 16), Rect2(x0 + 24, -3, 16, 6)]
	for r in roads:
		kit.box(Vector3(r.get_center().x, y, r.get_center().y), Vector3(r.size.x, 0.04, r.size.y), ASPHALT, W, "asphalte")
	var hh := 3.8
	var blocks := [Rect2(x0, -7.5, 40, 4.5), Rect2(x0, 19, 40, 4.5), Rect2(x0, 3, 10, 16), Rect2(x0 + 16, 3, 8, 10), Rect2(x0 + 30, 3, 10, 16)]
	for b in blocks:
		kit.box(Vector3(b.get_center().x, hh * 0.5, b.get_center().y), Vector3(b.size.x, hh, b.size.y), HEDGE, SOLID, "herbe")
		# sommet irrégulier pour que la haie ait l'air vivante
		var n := int(b.size.x / 3.0) + 1
		for i in n:
			kit.blob(Vector3(b.position.x + (i + 0.5) * b.size.x / n, hh + 0.1, b.get_center().y), Vector3(1.9, 0.7, b.size.y * 0.45), HEDGE.lightened(0.05 * (i % 2)))
	# un panneau « Gare 800 m » au début, un lampadaire au creux du virage (repère identique des deux côtés)
	kit.cyl(Vector3(x0 + 2, 0, -3.6), 0.05, 2.4, METAL)
	kit.deco(Vector3(x0 + 2.5, 2.2, -3.6), Vector3(1.0, 0.3, 0.04), Color("f2f0ea"))
	kit.cyl(Vector3(x0 + 20, 0, 18.6), 0.07, 4.2, METAL)
	kit.deco(Vector3(x0 + 20, 4.2, 18.2), Vector3(0.3, 0.12, 0.8), Color("ece7da"))
	kit.blob(Vector3(x0 + 13, 5.0, 21.5), Vector3(2.4, 2.6, 2.4), Color("5d7d49"))
	kit.cyl(Vector3(x0 + 13, 0, 21.5), 0.2, 3.0, WOOD)

func _perimeter() -> void:
	var hh := 4.2
	# nord, sud, ouest (ouverture de l'entrée), est (ouverture de la sortie)
	kit.box(Vector3(-5, hh * 0.5, -37), Vector3(132, hh, 2), HEDGE, SOLID, "herbe")
	kit.box(Vector3(-5, hh * 0.5, 63), Vector3(132, hh, 2), HEDGE, SOLID, "herbe")
	kit.box(Vector3(-71, hh * 0.5, -20.5), Vector3(2, hh, 31), HEDGE, SOLID, "herbe")
	kit.box(Vector3(-71, hh * 0.5, 33.5), Vector3(2, hh, 59), HEDGE, SOLID, "herbe")
	kit.box(Vector3(61, hh * 0.5, -20.5), Vector3(2, hh, 31), HEDGE, SOLID, "herbe")
	kit.box(Vector3(61, hh * 0.5, 33.5), Vector3(2, hh, 59), HEDGE, SOLID, "herbe")
	# arbres au-dessus des haies pour casser la ligne
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 36:
		var t := rng.randf()
		var p: Vector3
		match i % 4:
			0: p = Vector3(lerpf(-68, 58, t), 0, -38.5)
			1: p = Vector3(lerpf(-68, 58, t), 0, 64.5)
			2: p = Vector3(-72.5, 0, lerpf(-34, 60, t))
			3: p = Vector3(62.5, 0, lerpf(-34, 60, t))
		if absf(p.z) < 8 and absf(absf(p.x) - 66) < 8:
			continue
		var s := rng.randf_range(2.2, 3.6)
		kit.cyl(p, 0.25, 3.5, WOOD)
		kit.blob(p + Vector3(0, 3.5 + s, 0), Vector3(s, s * 1.2, s), Color("5f7f4a").darkened(rng.randf() * 0.2))

# ---------------------------------------------------------------- maisons
## Maison simple : rectangle, façade crème, volets, toit, porte côté rue (`front` : direction de la rue).
func house(r: Rect2, floors: int, idx: int, front: Vector3, chimney := false, slate := false) -> void:
	var h := 3.0 * floors
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var facade: Color = CREAM[idx % CREAM.size()]
	kit.box(c + Vector3(0, h * 0.5, 0), Vector3(r.size.x, h, r.size.y), facade, SOLID, "pierre")
	kit.deco(c + Vector3(0, 0.3, 0), Vector3(r.size.x + 0.08, 0.6, r.size.y + 0.08), facade.darkened(0.12))
	var along_x := absf(front.z) > 0.5
	var roof_size := Vector3(r.size.x + 0.8, 2.4, r.size.y + 0.8) if along_x else Vector3(r.size.y + 0.8, 2.4, r.size.x + 0.8)
	kit.roof(c + Vector3(0, h + 1.2, 0), roof_size, SLATE if slate else TILE.darkened(0.05 * (idx % 3)), 0.0 if along_x else PI * 0.5)
	if chimney:
		kit.box(c + Vector3(r.size.x * 0.22, h + 2.2, 0), Vector3(0.7, 2.2, 0.7), Color("a3897a"), SOLID)
	# fenêtres et volets sur la façade côté rue
	var face := c + front * ((r.size.y if along_x else r.size.x) * 0.5 + 0.03)
	var side := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var span := r.size.x if along_x else r.size.y
	var shut: Color = SHUTTERS[idx % SHUTTERS.size()]
	var rot := 0.0 if along_x else PI * 0.5
	for f in floors:
		for k in [-0.3, 0.3]:
			if f == 0 and k < 0:
				continue
			var wpos: Vector3 = face + side * (k * span) + Vector3.UP * (1.6 + f * 3.0)
			kit.deco(wpos, Vector3(1.0, 1.25, 0.06), Color("3b4954"), rot)
			kit.deco(wpos + side * 0.78, Vector3(0.5, 1.35, 0.08), shut, rot)
			kit.deco(wpos - side * 0.78, Vector3(0.5, 1.35, 0.08), shut, rot)
			kit.deco(wpos + Vector3.DOWN * 0.72, Vector3(1.3, 0.1, 0.22), facade.darkened(0.2), rot)
	# porte d'entrée (décor) et marche
	var dpos := face + side * (-0.3 * span) + Vector3.UP * 1.05
	kit.deco(dpos, Vector3(1.0, 2.1, 0.08), SHUTTERS[(idx + 2) % SHUTTERS.size()].darkened(0.25), rot)
	kit.deco(dpos + Vector3(0, -1.0, 0) + front * 0.35, Vector3(1.4, 0.12, 0.6), CURB, rot)

func _houses() -> void:
	# nord de l'avenue
	house(Rect2(-34, -16, 10, 8), 2, 0, Vector3.BACK, true)      # maison des Ferrand : la cheminée de l'avion
	house(Rect2(-20, -16, 10, 8), 2, 1, Vector3.BACK)            # le chien
	house(Rect2(30, -16, 10, 8), 2, 2, Vector3.BACK)             # le volet qui claque
	house(Rect2(44, -16, 10, 8), 1, 3, Vector3.BACK, false, true)
	# sud de l'allée
	house(Rect2(-32, 52, 10, 8), 2, 4, Vector3.FORWARD)          # chez Sacha
	house(Rect2(-16, 52, 10, 8), 2, 0, Vector3.FORWARD, true)    # Gisèle
	house(Rect2(2, 52, 10, 8), 1, 1, Vector3.FORWARD)            # M. Pujol
	house(Rect2(18, 52, 10, 8), 2, 2, Vector3.FORWARD, false, true)
	# nord de l'allée
	house(Rect2(-20, 32, 12, 8), 2, 3, Vector3.BACK)             # Élise
	house(Rect2(16, 32, 10, 8), 2, 4, Vector3.BACK, true)        # Bernard
	# maisons du rond-point et de la rue du Stade
	house(Rect2(-60, -16, 8, 8), 1, 2, Vector3.BACK, false, true)
	house(Rect2(-60, 8, 8, 8), 2, 3, Vector3.FORWARD)
	house(Rect2(38, 8, 10, 8), 2, 0, Vector3.FORWARD)
	house(Rect2(46, 24, 10, 8), 1, 1, Vector3.LEFT)
	# le garage de la voiture grise, entre deux maisons du nord
	kit.box(Vector3(42, 1.4, -14.0), Vector3(3.8, 2.8, 4.0), Color("d9cbb4"), SOLID)
	kit.deco(Vector3(42, 1.15, -11.97), Vector3(3.0, 2.3, 0.05), Color("9aa0a4"))
	kit.box(Vector3(42, 0.02, -7.5), Vector3(3.6, 0.04, 7.0), ASPHALT.lightened(0.1), W, "asphalte")
	# garages (décor)
	for i in 3:
		kit.box(Vector3(40 + i * 4.2, 1.4, 20.5), Vector3(4.0, 2.8, 5.0), Color("d9cbb4"), SOLID)
		kit.deco(Vector3(40 + i * 4.2, 1.15, 17.97), Vector3(3.0, 2.3, 0.05), Color("9aa0a4") if i != 1 else Color("b7a07e"))

# ---------------------------------------------------------------- immeuble
func _immeuble() -> void:
	var fac := Color("e9dcc4")
	var x0 := 6.0
	var x1 := 22.0
	var z0 := -22.0
	var z1 := -6.0
	var top := 12.0
	# murs extérieurs (le hall est vitré à l'avant)
	# arrière, avec l'ouverture du local vélos (x 15,4..16,6, h 2,2)
	kit.box(Vector3(10.7, top * 0.5, z0 + 0.15), Vector3(9.4, top, 0.3), fac, SOLID)
	kit.box(Vector3(19.3, top * 0.5, z0 + 0.15), Vector3(5.4, top, 0.3), fac, SOLID)
	kit.box(Vector3(16, (top + 2.2) * 0.5, z0 + 0.15), Vector3(1.2, top - 2.2, 0.3), fac, SOLID)
	kit.box(Vector3(x0 + 0.15, top * 0.5, -14), Vector3(0.3, top, 16), fac, SOLID)                # ouest
	kit.box(Vector3(x1 - 0.15, top * 0.5, -14), Vector3(0.3, top, 16), fac, SOLID)                # est
	# façade avant : rez-de-chaussée vitré entre x=10 et 18, plein au-dessus et sur les côtés
	kit.box(Vector3(8, 1.5, z1 - 0.15), Vector3(4, 3, 0.3), fac, SOLID)
	kit.box(Vector3(20, 1.5, z1 - 0.15), Vector3(4, 3, 0.3), fac, SOLID)
	kit.box(Vector3(14, 7.5, z1 - 0.15), Vector3(16, 9, 0.3), fac, SOLID)
	# vitrage : on ne passe pas, mais il ne masque pas les caméras
	for gx in [11.55, 16.45]:
		kit.col_box(Vector3(gx, 1.5, z1 - 0.15), Vector3(3.1, 3.0, 0.1), W, "verre")
		_glass(Vector3(gx, 1.5, z1 - 0.15), Vector2(3.1, 3.0))
	kit.deco(Vector3(14, 3.05, z1 - 0.1), Vector3(8.2, 0.12, 0.4), METAL)
	_door("hall", Vector3(14, 0, z1 - 0.15), 0.0, 1.8, Color("b9c4c9"))
	doors["hall"].auto_close = 4.0
	# dalle du rez-de-chaussée et du toit
	kit.box(Vector3(14, 0.05, -14), Vector3(16, 0.1, 16), Color("d6d0c5"), W, "carrelage")
	kit.box(Vector3(14, top - 0.15, -14), Vector3(16.6, 0.3, 16.6), Color("bdb5a6"), SOLID, "pierre")
	# hall : x 10..18, z -14..-6 ; mur du fond avec l'ascenseur ; le reste de l'étage est plein
	kit.box(Vector3(11.7, 1.5, -14.15), Vector3(3.4, 3, 0.3), Color("ddd2bd"), SOLID)  # mur du fond, ouverture d'ascenseur au milieu
	kit.box(Vector3(16.3, 1.5, -14.15), Vector3(3.4, 3, 0.3), Color("ddd2bd"), SOLID)
	kit.box(Vector3(14, 2.7, -14.15), Vector3(1.2, 0.6, 0.3), Color("ddd2bd"), SOLID)
	kit.box(Vector3(10 - 0.15, 1.5, -10), Vector3(0.3, 3, 8), Color("ddd2bd"), SOLID)
	kit.box(Vector3(18 + 0.15, 1.5, -10), Vector3(0.3, 3, 8), Color("ddd2bd"), SOLID)
	kit.box(Vector3(14, 3.0, -10), Vector3(8, 0.2, 8), Color("efe8da"), SOLID)     # plafond du hall
	kit.box(Vector3(8, 1.5, -14), Vector3(3.6, 3, 15.4), fac.darkened(0.1), SOLID)  # volume plein à l'ouest
	kit.box(Vector3(20, 1.5, -14), Vector3(3.6, 3, 15.4), fac.darkened(0.1), SOLID) # volume plein à l'est
	kit.box(Vector3(11.5, 1.5, -18), Vector3(3, 3, 7.4), fac.darkened(0.1), SOLID)    # derrière l'ascenseur (ouest)
	kit.box(Vector3(14, 6.0, -14), Vector3(15.4, 6, 15.4), fac.darkened(0.08), SOLID)  # étages pleins
	kit.box(Vector3(14, 10.5, -14), Vector3(15.4, 3, 15.4), fac.darkened(0.08), SOLID)
	# ouverture d'ascenseur : on remplace une portion du mur du fond
	_carve_note("ascenseur : ouverture 1,2 m dans le mur du fond du hall")
	# cabine d'ascenseur (destination habituelle) : 1,6 × 1,6
	kit.box(Vector3(14, 0.05, -15.2), Vector3(1.6, 0.1, 1.8), Color("9a8f80"), W, "metal")
	kit.box(Vector3(13.05, 1.5, -15.2), Vector3(0.3, 3, 2.0), METAL, SOLID)
	kit.box(Vector3(14.95, 1.5, -15.2), Vector3(0.3, 3, 2.0), METAL, SOLID)
	kit.box(Vector3(14, 1.5, -16.25), Vector3(2.2, 3, 0.3), METAL, SOLID)
	kit.deco(Vector3(14.75, 1.3, -14.4), Vector3(0.12, 0.3, 0.05), Color("1f2326"))
	_door("ascenseur", Vector3(14, 0, -14.1), 0.0, 1.2, Color("a7adb3"), true)
	ends["lift"] = _end(Vector3(14, 0, -14.1), 0.0)
	# boîtes aux lettres, plante, panneau : le hall a une personnalité
	kit.deco(Vector3(10.3, 1.3, -11), Vector3(0.3, 0.9, 1.6), Color("8c6b4f"))
	kit.cyl(Vector3(17.3, 0.1, -7.2), 0.3, 0.6, Color("b4643f"))
	kit.blob(Vector3(17.3, 1.1, -7.2), Vector3(0.5, 0.6, 0.5), Color("4f7a45"))
	_spot("hall_panneau", Vector3(10.4, 0, -8.4), "Lire le panneau", "« Résidence Les Tilleuls. Fête des voisins samedi 19 h. Apportez vos chaises. — Le comité (Bernard) »")
	# escalier de secours, côté est (x 22..27), quatre volées jusqu'au toit
	kit.box(Vector3(24.5, 0.03, -14), Vector3(5, 0.06, 16), WALK, W, "pierre")
	# deux voies (x 24,0 et 25,4) pour qu'une volée ne passe jamais au-dessus de la tête sur la suivante
	var zs := [[-7.0, -13.0], [-15.0, -9.0], [-7.0, -13.0], [-15.0, -9.0]]
	for i in 4:
		var za: float = zs[i][0]
		var zb: float = zs[i][1]
		var ya := i * 3.0
		var lane := 24.0 if i % 2 == 0 else 25.4
		var ang := atan2(3.0, absf(zb - za))
		var slope := ang if zb < za else -ang
		kit.ramp(Vector3(lane, ya + 1.5, (za + zb) * 0.5), Vector3(1.4, 0.16, Vector2(6, 3).length()), slope, METAL)
		# palier en haut de la volée, sur les deux voies
		var zl := zb - 1.0 if zb < za else zb + 1.0
		kit.box(Vector3(24.7, ya + 3.0 - 0.08, zl), Vector3(2.8, 0.16, 2.0), METAL.darkened(0.1), W, "metal")
		# garde-corps extérieur
		kit.box(Vector3(26.2, ya + 3.55, -11), Vector3(0.06, 1.1, 10.0), METAL, W, "metal")
		kit.deco(Vector3(26.2, ya + 4.1, -11), Vector3(0.08, 0.06, 10.0), METAL.lightened(0.1))
	kit.box(Vector3(24.0, -0.05, -6.0), Vector3(1.4, 0.1, 2.0), METAL, W, "metal")
	kit.deco(Vector3(24.7, 6, -16.1), Vector3(2.8, 12, 0.1), METAL.darkened(0.2))
	# passerelle vers le toit, depuis le dernier palier (z -8, y 12)
	kit.box(Vector3(22.6, top - 0.08, -8.0), Vector3(1.6, 0.16, 2.0), METAL, W, "metal")
	# toit : rambarde (1,1 m), sauf l'arrivée de l'escalier (z -9..-7)
	for e in [[Vector3(14, top + 0.55, -6.2), Vector3(16, 1.1, 0.1)], [Vector3(14, top + 0.55, -21.8), Vector3(16, 1.1, 0.1)],
			[Vector3(6.2, top + 0.55, -14), Vector3(0.1, 1.1, 16)], [Vector3(21.8, top + 0.55, -15.5), Vector3(0.1, 1.1, 13.0)],
			[Vector3(21.8, top + 0.55, -6.5), Vector3(0.1, 1.1, 1.0)]]:
		kit.box(e[0], e[1], METAL, W, "metal")
	# local technique sur le toit (x 8..12, z -20..-16), porte à l'est
	kit.box(Vector3(10, top + 1.3, -20.0 + 0.15), Vector3(4, 2.6, 0.3), Color("cfc5b4"), SOLID)
	kit.box(Vector3(10, top + 1.3, -16.0 - 0.15), Vector3(4, 2.6, 0.3), Color("cfc5b4"), SOLID)
	kit.box(Vector3(8.15, top + 1.3, -18), Vector3(0.3, 2.6, 4), Color("cfc5b4"), SOLID)
	kit.box(Vector3(11.85, top + 2.4, -18), Vector3(0.3, 0.4, 1.2), Color("cfc5b4"), SOLID)   # au-dessus de la porte (passage 2,2 m)
	kit.box(Vector3(11.85, top + 1.3, -19.3), Vector3(0.3, 2.6, 1.4), Color("cfc5b4"), SOLID)
	kit.box(Vector3(11.85, top + 1.3, -16.7), Vector3(0.3, 2.6, 1.4), Color("cfc5b4"), SOLID)
	kit.box(Vector3(10, top + 2.7, -18), Vector3(4.4, 0.2, 4.4), Color("8f877b"), SOLID)
	kit.deco(Vector3(8.4, top + 1.4, -18.5), Vector3(0.4, 1.8, 1.2), Color("7d8a7e"))        # armoire à relais
	kit.deco(Vector3(8.4, top + 1.7, -17.2), Vector3(0.3, 0.9, 0.7), Color("a3a99c"))
	_door("local", Vector3(11.85, top, -18), PI * 0.5, 1.0, Color("7b8c84"))
	doors["local"].locked = true
	doors["local"].locked_text = "Verrouillé. Derrière, une armoire grésille."
	ends["local"] = _end(Vector3(11.85, top, -18), -PI * 0.5)   # on arrive à l'intérieur du local
	_spot("local_armoire", Vector3(9.4, top, -18.0), "Examiner l'armoire",
		"Un schéma plastifié : « SECTEUR AUBÉPINES — PLAFOND. Trappe de service : SALLE DES FÊTES, côté venelle. »")
	spots["local_armoire"].height = 1.4
	# antenne et support de la caméra du toit
	kit.cyl(Vector3(19.5, top, -20.5), 0.08, 3.2, METAL)
	# cour (z -36..-22) et local vélos à l'arrière de l'immeuble
	kit.box(Vector3(14, 0.03, -29), Vector3(24, 0.06, 14), PAVING.darkened(0.1), W, "pierre")
	kit.box(Vector3(2, 1.2, -29), Vector3(0.3, 2.4, 14), Color("d8ccb8"), SOLID)    # mur ouest de la cour
	kit.box(Vector3(16, 0.05, -20), Vector3(4, 0.1, 4), Color("a69f93"), W, "pierre")
	kit.box(Vector3(14.15, 1.5, -20), Vector3(0.3, 3, 4), fac, SOLID)
	kit.box(Vector3(17.85, 1.5, -20), Vector3(0.3, 3, 4), fac, SOLID)
	kit.box(Vector3(16, 1.5, -18.15), Vector3(3.4, 3, 0.3), fac, SOLID)
	_door("velos", Vector3(16, 0, -21.85), PI, 1.0, Color("5e6f7a"))
	doors["velos"].locked = true
	doors["velos"].locked_text = "Le local vélos. Fermé à clé."
	ends["velos"] = _end(Vector3(16, 0, -21.85), PI)
	for i in 3:
		kit.deco(Vector3(15.0 + i * 0.8, 0.5, -19.2), Vector3(0.06, 0.9, 1.4), Color("2e3135"))
	# banc de la cour
	kit.box(Vector3(22, 0.45, -33.5), Vector3(2.2, 0.12, 0.6), WOOD, W, "bois")
	kit.deco(Vector3(22, 0.22, -33.5), Vector3(2.0, 0.44, 0.1), METAL)
	# ruelle de la cour : de l'avenue, à l'est de l'immeuble (x 22..27), déjà dallée par l'escalier
	kit.box(Vector3(27.3, 1.2, -21), Vector3(0.3, 2.4, 30), Color("d8ccb8"), SOLID)

func _glass(center: Vector3, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = Kit.mat(Color("a9c3cf"), false, 0.28)
	mi.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(mi)
	mi.position = center

func _carve_note(_t: String) -> void:
	pass

# ---------------------------------------------------------------- boulangerie
func _bakery() -> void:
	var fac := Color("f1e4c8")
	var x0 := -20.0
	var x1 := -8.0
	# boutique z 5..12, arrière-boutique z 12..17 ; chambre froide x -20..-17
	kit.box(Vector3(-14, 0.05, 11), Vector3(12, 0.1, 12), Color("e3d6c0"), W, "carrelage")
	# façade avec vitrine et porte
	kit.box(Vector3(-18.5, 1.5, 5.15), Vector3(3, 3, 0.3), fac, SOLID)
	kit.box(Vector3(-9.5, 1.5, 5.15), Vector3(3, 3, 0.3), fac, SOLID)
	kit.col_box(Vector3(-12.0, 1.5, 5.15), Vector3(2.0, 3, 0.1), W, "verre")
	_glass(Vector3(-12.0, 1.6, 5.15), Vector2(2.0, 2.2))
	kit.box(Vector3(-14, 4.5, 5.15), Vector3(12, 3, 0.3), fac, SOLID)
	kit.box(Vector3(-14, 3.2, 4.6), Vector3(10, 0.5, 0.9), Color("c46a4a"), 0)       # store
	kit.deco(Vector3(-14, 3.75, 5.0), Vector3(6, 0.5, 0.1), Color("3e3f45"))         # enseigne
	_door("boulangerie", Vector3(-15.5, 0, 5.15), PI, 1.2, Color("c9a777"))
	doors["boulangerie"].auto_close = 5.0
	# murs latéraux et arrière, étage plein
	kit.box(Vector3(x0 + 0.15, 1.5, 11), Vector3(0.3, 3, 12), fac, SOLID)
	kit.box(Vector3(x1 - 0.15, 1.5, 11), Vector3(0.3, 3, 12), fac, SOLID)
	kit.box(Vector3(-14, 4.5, 11), Vector3(12, 3, 12), fac.darkened(0.05), SOLID)
	kit.roof(Vector3(-14, 7.2, 11), Vector3(12.8, 2.4, 12.8), TILE)
	kit.box(Vector3(-14, 3.0, 11), Vector3(11.4, 0.1, 11.4), Color("efe6d6"), 0)
	# cloison boutique / arrière-boutique (porte « privé »)
	kit.box(Vector3(-17.3, 1.5, 12), Vector3(5.4, 3, 0.2), fac, SOLID)
	kit.box(Vector3(-10.3, 1.5, 12), Vector3(4.6, 3, 0.2), fac, SOLID)
	_door("arriere", Vector3(-13.3, 0, 12), PI, 1.0, Color("a58a6a"))
	doors["arriere"].locked = true
	doors["arriere"].locked_text = "« Privé ». Malik préfère qu'on reste devant."
	# comptoir déplacé dans l'angle (hors du champ de la caméra de la rue), vitrine à pains
	kit.box(Vector3(-18.2, 0.5, 10.0), Vector3(1.0, 1.0, 3.0), WOOD, W, "bois")
	kit.deco(Vector3(-18.2, 1.05, 10.0), Vector3(1.1, 0.1, 3.1), Color("ddd2bd"))
	kit.box(Vector3(-11.0, 0.45, 9.0), Vector3(3.0, 0.9, 0.8), Color("caa47a"), W, "bois")
	for i in 6:
		kit.deco(Vector3(-12.2 + i * 0.45, 1.0, 9.0), Vector3(0.12, 0.08, 0.6), Color("d39b55"))
	kit.deco(Vector3(-19.8, 2.0, 8.0), Vector3(0.1, 1.2, 2.6), Color("b98c6e"))        # étagères
	# arrière-boutique : pétrin, sacs de farine, chambre froide à l'ouest
	kit.box(Vector3(-10, 0.5, 15.5), Vector3(1.8, 1.0, 1.2), METAL, SOLID)
	for i in 3:
		kit.box(Vector3(-15.0 + i * 0.7, 0.3, 16.4), Vector3(0.6, 0.6, 0.4), Color("e8e0cf"), W, "bois")
	kit.box(Vector3(-17.15, 1.5, 12.95), Vector3(0.3, 3, 1.7), Color("c8cfd2"), SOLID)
	kit.box(Vector3(-17.15, 1.5, 16.05), Vector3(0.3, 3, 1.7), Color("c8cfd2"), SOLID)
	kit.box(Vector3(-17.15, 2.6, 14.5), Vector3(0.3, 0.8, 1.4), Color("c8cfd2"), SOLID)
	kit.box(Vector3(-18.6, 0.05, 14.5), Vector3(2.8, 0.1, 4.6), Color("aeb7bb"), W, "metal")
	_door("froide", Vector3(-17.15, 0, 14.5), PI * 0.5, 1.2, Color("dfe5e8"))
	ends["froide"] = _end(Vector3(-17.15, 0, 14.5), PI * 0.5)
	# mur arrière avec porte sur la cour
	kit.box(Vector3(-17, 1.5, 17.15), Vector3(6, 3, 0.3), fac, SOLID)
	kit.box(Vector3(-10, 1.5, 17.15), Vector3(4, 3, 0.3), fac, SOLID)
	_door("cour_boulangerie", Vector3(-12.9, 0, 17.15), PI, 1.0, Color("8a6a4f"))
	# cour : z 17..24, x -20..-6, portail sur la venelle
	kit.box(Vector3(-13, 0.03, 20.5), Vector3(14, 0.06, 7), PAVING.darkened(0.05), W, "pierre")
	kit.box(Vector3(-20.15, 1.0, 20.5), Vector3(0.3, 2.0, 7), Color("d8ccb8"), SOLID)
	kit.box(Vector3(-13, 1.0, 24.0), Vector3(14, 2.0, 0.3), Color("d8ccb8"), SOLID)
	kit.box(Vector3(-6.15, 1.0, 18.3), Vector3(0.3, 2.0, 2.6), Color("d8ccb8"), SOLID)
	kit.box(Vector3(-6.15, 1.0, 22.7), Vector3(0.3, 2.0, 2.6), Color("d8ccb8"), SOLID)
	_door("portail_malik", Vector3(-6.15, 0, 20.5), PI * 0.5, 1.6, Color("6d5a47"))
	doors["portail_malik"].locked = true
	doors["portail_malik"].locked_text = "Le portail de la cour de Malik. Fermé au loquet, de l'autre côté."
	# le triporteur de Malik
	var tri := Node3D.new()
	add_child(tri)
	tri.position = Vector3(-17.5, 0, 20.5)
	props["triporteur"] = tri
	_prop_box(tri, Vector3(0, 0.55, 0), Vector3(1.1, 0.8, 0.9), Color("e2c35a"))
	_prop_box(tri, Vector3(0, 0.25, 1.0), Vector3(0.1, 0.5, 0.5), Color("2b2b2b"))
	# le compteur, dans la cour : un câble part vers le poteau de la venelle
	kit.deco(Vector3(-6.5, 1.6, 17.8), Vector3(0.25, 0.5, 0.2), Color("d9d4c7"))
	kit.deco(Vector3(-6.4, 3.6, 11.5), Vector3(0.03, 0.03, 13.0), Color("1f1f1f"))

func _prop_box(parent: Node3D, pos: Vector3, size: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = Kit.mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi

# ---------------------------------------------------------------- venelle et salle des fêtes
func _venelle_and_salle() -> void:
	# venelle : x -6..-1, z 5..32 (impasse au sud, fermée par une haie avec un passage étroit vers l'arrière de la salle)
	kit.box(Vector3(-3.5, 0.03, 18.5), Vector3(5, 0.06, 27), Color("b5aa98"), W, "pierre")
	kit.box(Vector3(-7.15, 1.0, 9.0), Vector3(2.3, 2.0, 7.6), Color("d8ccb8"), SOLID)   # mur bas entre boulangerie et venelle
	# haie du fond (z 32), avec une trouée côté est (x -2..-1) vers le chemin derrière la salle
	kit.box(Vector3(-4.25, 1.6, 32.5), Vector3(3.5, 3.2, 1.0), HEDGE, SOLID, "herbe")
	# salle des fêtes : x -1..14, z 20..30
	var fac := Color("e4d5b8")
	# volume plein, sauf un placard technique (x -1..1,2 ; z 24,2..25,8) derrière la porte de service
	kit.box(Vector3(7.6, 2.5, 25), Vector3(12.8, 5, 10), fac, SOLID)
	kit.box(Vector3(0.1, 2.5, 22.1), Vector3(2.2, 5, 4.2), fac, SOLID)
	kit.box(Vector3(0.1, 2.5, 27.9), Vector3(2.2, 5, 4.2), fac, SOLID)
	kit.box(Vector3(0.1, 3.6, 25.0), Vector3(2.2, 2.8, 1.6), fac, SOLID)
	kit.box(Vector3(0.1, 0.04, 25.0), Vector3(2.2, 0.08, 1.6), Color("8f877b"), W, "pierre")
	kit.roof(Vector3(6.5, 6.0, 25), Vector3(15.8, 2.0, 10.8), Color("8e8f93"))
	kit.deco(Vector3(6.5, 4.0, 19.95), Vector3(6, 0.7, 0.08), Color("f2e6cf"))   # « SALLE DES FÊTES »
	kit.deco(Vector3(6.5, 1.1, 19.95), Vector3(2.4, 2.2, 0.06), Color("7a5a44"))
	# la porte de service : mur ouest, côté venelle ; derrière, un placard technique
	_door("service", Vector3(-1.0, 0, 25.0), -PI * 0.5, 1.0, Color("6a7b6f"))
	doors["service"].locked = true
	doors["service"].locked_text = "« LOCAL TECHNIQUE — RÉSERVÉ AU COMITÉ ». Fermé."
	ends["service"] = _end(Vector3(-1.0, 0, 25.0), -PI * 0.5)
	kit.deco(Vector3(-1.05, 2.4, 25.0), Vector3(0.06, 0.3, 0.9), Color("e9e4d6"))
	# chemin derrière la salle (z 30..33), jusqu'à la place, et passage étroit vers la venelle
	kit.box(Vector3(6.5, 0.03, 31.5), Vector3(16, 0.06, 3), Color("b5aa98"), W, "pierre")
	kit.box(Vector3(6.5, 1.6, 33.4), Vector3(16, 3.2, 0.8), HEDGE, SOLID, "herbe")
	kit.box(Vector3(14.6, 0.5, 31), Vector3(0.8, 1.0, 0.8), Color("4a5d4e"), SOLID)   # poubelles
	kit.box(Vector3(12.8, 0.5, 31), Vector3(0.8, 1.0, 0.8), Color("5d4a3e"), SOLID)

# ---------------------------------------------------------------- place de la fête
func _place() -> void:
	kit.box(Vector3(13, 0.03, 12), Vector3(26, 0.06, 15.8), PAVING, W, "pierre")
	# muret bas côté venelle (ne masque pas : couche monde seulement) et haies basses
	kit.box(Vector3(-0.75, 0.4, 12.5), Vector3(0.5, 0.8, 15), Color("d8ccb8"), W)
	# tables de la fête (rangées), la table du gâteau sous la fente du plafond
	for row in 3:
		for col in 2:
			var c := Vector3(6.0 + col * 9.0, 0, 8.0 + row * 3.4)
			if row == 1 and col == 1:
				continue
			_table(c, 3.0)
	_table(Vector3(13.6, 0, 11.1), 2.2)
	props["gateau"] = _cake(Vector3(13.6, 0.82, 11.1))
	# mât d'éclairage, guirlandes
	kit.cyl(Vector3(2.0, 0, 5.5), 0.08, 4.6, METAL)
	kit.cyl(Vector3(24.0, 0, 5.5), 0.08, 4.6, METAL)
	kit.cyl(Vector3(24.0, 0, 18.8), 0.08, 4.6, METAL)
	kit.cyl(Vector3(2.0, 0, 18.8), 0.08, 4.6, METAL)
	# la bâche (roulée au début, tendue à la séquence 4)
	var bache := Node3D.new()
	add_child(bache)
	props["bache"] = bache
	var tarp := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(21, 12.6)
	pm.subdivide_width = 6
	pm.subdivide_depth = 4
	tarp.mesh = pm
	var tm := Kit.mat(Color("e9e2d0"))
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	tarp.material_override = tm
	tarp.position = Vector3(13, 4.3, 12.1)
	tarp.name = "Tarp"
	bache.add_child(tarp)
	tarp.visible = false
	var roll := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.22
	cm.height = 3.2
	roll.mesh = cm
	roll.material_override = Kit.mat(Color("e9e2d0"))
	roll.rotation.z = PI * 0.5
	roll.position = Vector3(20.5, 0.25, 17.5)
	roll.name = "Roll"
	bache.add_child(roll)
	# chariot de chaises (objet d'énigme : masque la caméra de la venelle si on le pousse dedans)
	var tr := _movable("chariot", Vector3(3.2, 0.06, 17.0), Vector3(1.2, 2.3, 0.9), Color("8a8d91"), "le chariot de chaises")
	for i in 8:
		var ch := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(1.0, 0.05, 0.7)
		ch.mesh = b
		ch.material_override = Kit.mat(Color("d6cfc3") if i % 2 == 0 else Color("c8c0b2"))
		ch.position = Vector3(0, 0.35 + i * 0.25, 0)
		tr.mesh.add_child(ch)
	var frame := MeshInstance3D.new()
	var fb := BoxMesh.new()
	fb.size = Vector3(1.2, 2.3, 0.9)
	frame.mesh = fb
	frame.material_override = Kit.mat(Color("7a7e83"), false, 0.25)
	frame.position.y = 1.15
	tr.mesh.add_child(frame)
	# la table de Bernard (déplaçable par lui seul) : au départ près de la salle
	var bt := Node3D.new()
	add_child(bt)
	bt.position = Vector3(9.0, 0, 18.0)
	props["table_bernard"] = bt
	_prop_box(bt, Vector3(0, 0.75, 0), Vector3(2.4, 0.06, 0.9), Color("f1ede4"))
	_prop_box(bt, Vector3(-1.0, 0.37, 0), Vector3(0.05, 0.74, 0.8), METAL)
	_prop_box(bt, Vector3(1.0, 0.37, 0), Vector3(0.05, 0.74, 0.8), METAL)
	var btc := StaticBody3D.new()
	btc.collision_layer = W
	var bcs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(2.4, 0.8, 0.9)
	bcs.shape = bsh
	bcs.position.y = 0.4
	btc.add_child(bcs)
	bt.add_child(btc)
	_spot("place_gateau", Vector3(13.6, 0, 12.3), "Regarder le gâteau", "Un fraisier immense. Quelqu'un a déjà tracé les parts au couteau, sans les couper.")

func _table(c: Vector3, length: float) -> void:
	kit.box(c + Vector3(0, 0.75, 0), Vector3(length, 0.05, 0.9), Color("f1ede4"), W, "plastique")
	for s in [-1, 1]:
		kit.deco(c + Vector3(s * (length * 0.5 - 0.2), 0.37, 0), Vector3(0.05, 0.74, 0.8), METAL)
	for i in int(length / 0.8):
		for side in [-1, 1]:
			kit.deco(c + Vector3(-length * 0.5 + 0.4 + i * 0.8, 0.45, side * 0.8), Vector3(0.42, 0.05, 0.42), Color("d6cfc3"))

func _cake(p: Vector3) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = p
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.34
	cm.bottom_radius = 0.34
	cm.height = 0.18
	mi.mesh = cm
	mi.material_override = Kit.mat(Color("f5e9e1"))
	mi.position.y = 0.09
	n.add_child(mi)
	for i in 8:
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.04
		sm.height = 0.08
		s.mesh = sm
		s.material_override = Kit.mat(Color("c43a45"))
		s.position = Vector3(cos(TAU * i / 8) * 0.24, 0.2, sin(TAU * i / 8) * 0.24)
		n.add_child(s)
	return n

# ---------------------------------------------------------------- jardins
func _gardens() -> void:
	# jardin d'Élise : x -20..-6, z 24..32 ; portillon sur la venelle et portillon sur l'allée (à l'ouest de la maison)
	kit.box(Vector3(-13, 0.02, 28), Vector3(14, 0.04, 8), GRASS.lightened(0.05), W, "herbe")
	kit.box(Vector3(-20.15, 0.9, 30), Vector3(0.3, 1.8, 12), HEDGE, SOLID, "herbe")
	kit.box(Vector3(-6.15, 0.9, 25.7), Vector3(0.3, 1.8, 3.4), HEDGE, SOLID, "herbe")
	kit.box(Vector3(-6.15, 0.9, 31.3), Vector3(0.3, 1.8, 2.6), HEDGE, SOLID, "herbe")
	_door("portillon_elise", Vector3(-6.15, 0, 28.8), PI * 0.5, 1.2, Color("b8b29c"))
	doors["portillon_elise"].locked = true
	doors["portillon_elise"].locked_text = "Le portillon du jardin d'Élise. Fermé de l'intérieur."
	# passage latéral d'Élise : de l'allée (z 44) au jardin, entre sa maison et la haie ouest
	kit.box(Vector3(-21.0, 0.03, 36.5), Vector3(1.6, 0.06, 9), Color("b5aa98"), W, "pierre")
	kit.box(Vector3(-22.0, 0.9, 36.5), Vector3(0.3, 1.8, 9), HEDGE, SOLID, "herbe")
	_door("cote_elise", Vector3(-21.0, 0, 40.4), 0.0, 1.2, Color("b8b29c"))
	doors["cote_elise"].locked = true
	doors["cote_elise"].locked_text = "Le passage d'Élise. Le loquet est mis."
	kit.box(Vector3(-21.0, 0.9, 32.0), Vector3(1.6, 1.8, 0.3), HEDGE, SOLID, "herbe")   # fond du passage…
	kit.box(Vector3(-20.4, 0.9, 28.0), Vector3(0.3, 1.8, 0.1), HEDGE, 0)
	# le passage latéral débouche dans le jardin : ouverture dans la haie ouest du jardin
	# (la haie ouest x=-20.15 est coupée entre z 31 et 33 par la position ci-dessus)
	# corde à linge d'Élise (le drap tendu au-dessus de la venelle est un accessoire)
	var sheet := Node3D.new()
	add_child(sheet)
	props["drap"] = sheet
	var sm := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(4.6, 2.2, 0.04)
	sm.mesh = b
	sm.material_override = Kit.mat(Color("f4f1ea"))
	sm.position = Vector3(-3.5, 1.9, 18.0)
	sheet.add_child(sm)
	var sb := StaticBody3D.new()
	sb.collision_layer = O                # masque la caméra, sans gêner le passage dessous
	var scs := CollisionShape3D.new()
	var ssh := BoxShape3D.new()
	ssh.size = Vector3(4.8, 2.2, 0.1)
	scs.shape = ssh
	scs.position = sm.position
	sb.add_child(scs)
	sheet.add_child(sb)
	sheet.visible = false
	sb.collision_layer = 0
	sheet.set_meta("body", sb)
	# jardins de devant de l'allée
	for x in [-27.0, -11.0, 7.0, 23.0]:
		kit.box(Vector3(x, 0.45, 51.6), Vector3(6, 0.9, 0.3), Color("d8ccb8"), W)
	# arrêt de bus
	kit.box(Vector3(-30, 1.25, 7.0), Vector3(3.6, 0.1, 1.6), Color("9aa3a6"), 0)
	kit.deco(Vector3(-30, 1.2, 7.75), Vector3(3.6, 2.4, 0.06), Color("b7c7cf"))
	kit.box(Vector3(-30, 0.45, 7.3), Vector3(2.4, 0.1, 0.5), WOOD, W, "bois")
	kit.cyl(Vector3(-27.6, 0, 6.2), 0.05, 2.6, METAL)
	kit.deco(Vector3(-27.6, 2.5, 6.2), Vector3(0.6, 0.4, 0.06), Color("2f4a6d"))
	_spot("arret_horaire", Vector3(-28.6, 0, 6.4), "Lire les horaires",
		"Ligne 4 — Les Aubépines. Départs : 18 h 32. Une seule ligne d'horaire. Le reste de la grille est blanc.")

func _street_furniture() -> void:
	# lampadaires
	for x in [-30.0, -14.0, 2.0, 18.0, 34.0, 50.0]:
		kit.cyl(Vector3(x, 0, -4.9), 0.07, 4.5, METAL)
		kit.deco(Vector3(x, 4.5, -4.4), Vector3(0.3, 0.12, 1.0), Color("ece7da"))
	# poteaux des caméras (les têtes sont créées avec les règles)
	kit.cyl(Vector3(-6.6, 0, 4.8), 0.08, 4.2, METAL)           # venelle
	kit.cyl(Vector3(-12.0, 0, -4.2), 0.07, 4.3, METAL)         # rue, face à la boulangerie
	kit.cyl(Vector3(3.0, 0, -35.6), 0.07, 3.2, METAL)          # cour
	# boîtes aux lettres, haies basses, bacs à fleurs le long de l'avenue
	for x in [-26.0, -16.0, 36.0, 48.0]:
		kit.box(Vector3(x, 0.4, -5.9), Vector3(4, 0.8, 0.5), HEDGE.lightened(0.1), W, "herbe")
	for x in [-24.0, 26.0, 44.0]:
		kit.box(Vector3(x, 0.3, 5.9), Vector3(1.2, 0.6, 0.6), Color("b4643f"), W)
		kit.blob(Vector3(x, 0.8, 5.9), Vector3(0.6, 0.35, 0.3), Color("d9a441"))
	# le conteneur à roulettes de la cour (objet d'énigme : masque la caméra de la cour)
	_movable("conteneur", Vector3(8.0, 0.06, -26.0), Vector3(1.4, 2.2, 1.0), Color("3e6b4a"), "le bac à cartons")
	var lid := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(1.26, 0.08, 1.06)
	lid.mesh = lb
	lid.material_override = Kit.mat(Color("2f5439"))
	lid.position.y = 2.24
	movables["conteneur"].mesh.add_child(lid)
	# la voiture grise et son garage : créée par les anomalies

# ---------------------------------------------------------------- au-dessus du ciel
func _backstage_walkway() -> void:
	var y := SkyBox.HEIGHT + 0.12
	var grate := Color("4c5157")
	# logement de la sortie de service (seuil B du dernier passage), au-dessus de la venelle
	kit.box(Vector3(-3.5, y + 1.3, 25.0 - 1.6), Vector3(3.0, 2.6, 0.2), Color("3c4046"), SOLID)
	kit.box(Vector3(-3.5, y + 1.3, 25.0 + 1.6), Vector3(3.0, 2.6, 0.2), Color("3c4046"), SOLID)
	kit.box(Vector3(-5.0, y + 1.3, 25.0), Vector3(0.2, 2.6, 3.4), Color("3c4046"), SOLID)
	kit.box(Vector3(-3.5, y + 2.6, 25.0), Vector3(3.2, 0.2, 3.4), Color("3c4046"), SOLID)
	kit.box(Vector3(-3.5, y - 0.05, 25.0), Vector3(3.0, 0.1, 3.2), grate, W, "metal")
	ends["dessus"] = _end(Vector3(-2.0, y, 25.0), PI * 0.5)     # on en sort vers l'est
	_door("dessus", Vector3(-2.0, y, 25.0), PI * 0.5, 1.0, Color("55606a"))
	# passerelle : de la sortie vers l'est (z 24.4..25.6), puis vers le nord jusqu'à la fente, puis vers la porte
	_walk(Rect2(-2.0, 24.3, 14.0, 1.4), y)
	_walk(Rect2(10.6, 12.0, 1.4, 13.7), y)
	_walk(Rect2(10.6, 11.9, 16.0, 1.4), y)
	# garde-corps ; au bord de la fente, une simple plinthe : on peut se pencher et regarder
	kit.box(Vector3(4.3, y + 0.55, 24.25), Vector3(12.6, 1.1, 0.06), METAL, W, "metal")
	# côté sud : une brèche (x 9,4..11) par où Nora sort sur les dalles pour laisser passer
	kit.box(Vector3(3.675, y + 0.55, 25.75), Vector3(11.45, 1.1, 0.06), METAL, W, "metal")
	kit.box(Vector3(11.525, y + 0.55, 25.75), Vector3(1.05, 1.1, 0.06), METAL, W, "metal")
	kit.box(Vector3(10.55, y + 0.55, 18.8), Vector3(0.06, 1.1, 10.9), METAL, W, "metal")
	kit.box(Vector3(12.05, y + 0.55, 19.5), Vector3(0.06, 1.1, 12.4), METAL, W, "metal")
	kit.box(Vector3(19.3, y + 0.55, 13.35), Vector3(14.6, 1.1, 0.06), METAL, W, "metal")
	kit.box(Vector3(11.3, y + 0.55, 11.85), Vector3(1.4, 1.1, 0.06), METAL, W, "metal")
	kit.box(Vector3(20.9, y + 0.55, 11.85), Vector3(11.4, 1.1, 0.06), METAL, W, "metal")
	kit.box(Vector3(13.6, y + 0.12, 11.85), Vector3(3.2, 0.24, 0.06), METAL, W, "metal")
	kit.col_box(Vector3(13.6, y + 0.6, 11.85), Vector3(3.2, 1.2, 0.1), W, "metal")      # on ne tombe pas par la fente
	# les panneaux portent (on ne passe pas au travers), sauf la fente ; limites des coulisses
	var s := SkyBox.SLIT
	kit.col_box(Vector3(2.0, SkyBox.HEIGHT + 0.05, 9.0), Vector3(20.0, 0.1, 40.0), W, "metal")
	kit.col_box(Vector3(29.6, SkyBox.HEIGHT + 0.05, 9.0), Vector3(28.8, 0.1, 40.0), W, "metal")
	kit.col_box(Vector3(s.get_center().x, SkyBox.HEIGHT + 0.05, (s.position.y - 11.0) * 0.5), Vector3(s.size.x, 0.1, s.position.y + 11.0), W, "metal")
	kit.col_box(Vector3(s.get_center().x, SkyBox.HEIGHT + 0.05, (s.end.y + 29.0) * 0.5), Vector3(s.size.x, 0.1, 29.0 - s.end.y), W, "metal")
	for b in [[Vector3(-6.0, y + 1.5, 18.0), Vector3(0.2, 3, 24)], [Vector3(30.0, y + 1.5, 18.0), Vector3(0.2, 3, 24)],
			[Vector3(12.0, y + 1.5, 7.0), Vector3(36, 3, 0.2)], [Vector3(12.0, y + 1.5, 29.0), Vector3(36, 3, 0.2)]]:
		kit.col_box(b[0], b[1], W, "metal")
	# bout de passerelle : la porte, ouverte. Derrière, une lumière blanche et des chaussures.
	kit.box(Vector3(27.0, y + 1.3, 12.6), Vector3(0.3, 2.6, 0.2), Color("e9e4d6"), 0)
	kit.deco(Vector3(26.0, y + 1.25, 12.0), Vector3(0.1, 2.5, 0.1), Color("d9d4c7"))
	kit.deco(Vector3(26.0, y + 1.25, 13.2), Vector3(0.1, 2.5, 0.1), Color("d9d4c7"))
	kit.deco(Vector3(26.0, y + 2.55, 12.6), Vector3(0.1, 0.1, 1.3), Color("d9d4c7"))
	kit.col_box(Vector3(27.4, y + 1.3, 12.6), Vector3(0.3, 3, 3), W)
	points["porte_finale"] = Vector3(26.0, y, 12.6)
	var light := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 2.4)
	light.mesh = q
	light.material_override = Kit.mat(Color("fffaf0"), true)
	add_child(light)
	light.position = Vector3(26.7, y + 1.22, 12.6)
	light.rotation.y = PI * 0.5
	props["lumiere_porte"] = light
	var shoes := Node3D.new()
	add_child(shoes)
	shoes.position = Vector3(26.45, y + 0.05, 12.6)
	props["chaussures"] = shoes
	for sd in [-1, 1]:
		var sh := _prop_box(shoes, Vector3(0, 0.05, sd * 0.09), Vector3(0.29, 0.1, 0.12), Color("2f4a6d"))
		sh.rotation.y = PI * 0.5 + sd * 0.15
		var st := _prop_box(shoes, Vector3(-0.03, 0.1, sd * 0.09), Vector3(0.06, 0.02, 0.125), Color("f2e6cf"))
		st.rotation.y = PI * 0.5

func _walk(r: Rect2, y: float) -> void:
	kit.box(Vector3(r.get_center().x, y - 0.05, r.get_center().y), Vector3(r.size.x, 0.1, r.size.y), Color("4c5157"), W, "metal")

# ---------------------------------------------------------------- outils
func _door(id: String, pos: Vector3, rot: float, width: float, color: Color, slide := false) -> Door:
	var d := Door.new()
	d.door_id = id
	d.width = width
	d.slide = slide
	d.color = color
	d.height = 2.1 if width < 1.7 else 2.4
	add_child(d)
	d.position = pos
	d.rotation.y = rot
	doors[id] = d
	return d

func _end(pos: Vector3, rot: float) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = pos
	n.rotation.y = rot
	return n

func _movable(id: String, pos: Vector3, size: Vector3, color: Color, title: String) -> Movable:
	var m := Movable.new()
	m.object_id = id
	m.size = size
	m.color = color
	m.title = title
	add_child(m)
	m.position = pos
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size * Vector3(0.96, 1.0, 0.96)
	mi.mesh = b
	mi.material_override = Kit.mat(color)
	mi.position.y = size.y * 0.5
	m.mesh.add_child(mi)
	m.home = m.global_transform
	movables[id] = m
	return m

func _spot(id: String, pos: Vector3, label: String, text: String) -> Interactable:
	var s := Interactable.new()
	s.label = label
	s.set_meta("text", text)
	s.add_to_group("interactable")
	add_child(s)
	s.position = pos
	spots[id] = s
	return s

func _points() -> void:
	var y := SkyBox.HEIGHT + 0.12
	points.merge({
		# points de reprise : position, regard (yaw)
		"cp_maison": Vector3(-27, 0.2, 45.2), "cp_rondpoint": Vector3(-58, 0.2, 0.0), "cp_toit": Vector3(18, 12.2, -12),
		"cp_arriere": Vector3(-12, 0.2, 14.8), "cp_local": Vector3(10.2, 12.2, -18.0), "cp_place": Vector3(13, 0.2, 6.0),
		"cp_ciel": Vector3(0.5, y + 0.1, 25.0),
		# habitants
		"gisele_portail": Vector3(-11, 0, 49.6), "gisele_place": Vector3(9.5, 0, 9.6), "gisele_boulangerie": Vector3(-12.0, 0, 7.0),
		"pujol_place": Vector3(16.5, 0, 9.6), "bernard_place": Vector3(9.0, 0, 16.9), "bernard_venelle": Vector3(-3.5, 0, 6.6),
		"malik_comptoir": Vector3(-18.9, 0, 10.0), "malik_cour": Vector3(-16.0, 0, 20.5), "malik_tournee": Vector3(34, 0, 3.5),
		"elise_jardin": Vector3(-12.0, 0, 27.5), "elise_arret": Vector3(-30.6, 0, 6.4), "elise_drap": Vector3(-4.0, 0, 17.0),
		"nora_muret": Vector3(-4.8, 0, 3.4), "nora_arriere": Vector3(-11.0, 0, 14.6), "nora_cour": Vector3(21.2, 0, -32.6),
		"nora_venelle": Vector3(-4.2, 0, 30.6), "nora_place": Vector3(20.5, 0, 16.0), "nora_dessus": Vector3(10.2, SkyBox.HEIGHT + 0.1, 26.8),
		"double_place": Vector3(13.6, 0, 12.0),
		# repères d'anomalies
		"cheminee": Vector3(-26.8, 8.4, -12.0), "toit_rambarde": Vector3(14, 12.9, -21.4),
		"chien": Vector3(-15, 0, -17), "volet": Vector3(32.5, 4.5, -7.9),
	})

## Graphe de marche des habitants (arêtes en ligne droite, dégagées).
func _nav() -> void:
	var y := SkyBox.HEIGHT + 0.12
	var n := {
		"av_w": Vector3(-34, 0, 3.0), "av_bus": Vector3(-30, 0, 4.6), "av_bak": Vector3(-15.5, 0, 3.4), "av_ven": Vector3(-3.5, 0, 3.4),
		"av_mid": Vector3(6, 0, 3.4), "av_hall": Vector3(14, 0, -3.4), "av_e": Vector3(25, 0, 3.4), "av_lane": Vector3(24.6, 0, -3.4),
		"av_stade": Vector3(30, 0, 3.4), "av_far": Vector3(34, 0, 3.5),
		"bak_in": Vector3(-15.5, 0, 7.5), "bak_counter": Vector3(-18.9, 0, 10.0), "bak_back": Vector3(-13.3, 0, 13.0),
		"bak_back2": Vector3(-11.0, 0, 14.6), "bak_yard": Vector3(-12.9, 0, 18.6), "bak_yard2": Vector3(-16.0, 0, 20.5),
		"yard_gate": Vector3(-7.4, 0, 20.5),
		"ven_n": Vector3(-3.5, 0, 6.6), "ven_mid": Vector3(-3.5, 0, 17.0), "ven_gate": Vector3(-4.0, 0, 20.5), "ven_door": Vector3(-3.0, 0, 25.0),
		"ven_s": Vector3(-4.2, 0, 30.6), "ven_gap": Vector3(-1.5, 0, 31.6), "salle_back": Vector3(6.5, 0, 31.5), "salle_e": Vector3(15.5, 0, 31.5),
		"pl_ne": Vector3(22, 0, 6), "pl_sw": Vector3(2, 0, 16), "pl_se": Vector3(22, 0, 16.5), "pl_mid": Vector3(13, 0, 13.6), "pl_nw": Vector3(2, 0, 6),
		"pl_s": Vector3(17, 0, 19.4),
		"stade_mid": Vector3(30, 0, 20), "stade_s": Vector3(30, 0, 44),
		"al_e": Vector3(24, 0, 46), "al_mid": Vector3(-5, 0, 46), "al_eli": Vector3(-14, 0, 46), "al_w": Vector3(-37, 0, 46),
		"ecoles_mid": Vector3(-37, 0, 24), "ecoles_n": Vector3(-37, 0, 4.5),
		"eli_front": Vector3(-14, 0, 41.5), "eli_side": Vector3(-21.0, 0, 41.5), "eli_side2": Vector3(-21.0, 0, 33.0), "eli_garden": Vector3(-12, 0, 27.5),
		"eli_gate": Vector3(-7.6, 0, 28.8), "gis_gate": Vector3(-11, 0, 49.6),
		"lane_s": Vector3(24.6, 0, -24), "court": Vector3(18, 0, -30), "bench": Vector3(21.2, 0, -32.6),
		"hall_in": Vector3(14, 0, -9), "lift": Vector3(14, 0, -12.6),
		"top_exit": Vector3(0.5, y, 25.0), "top_e": Vector3(11.3, y, 25.0), "top_slit": Vector3(11.3, y, 14.5), "top_door": Vector3(24.0, y, 12.6),
	}
	for k in n:
		points["nav_" + k] = n[k]
	var e := [["av_w", "av_bus"], ["av_bus", "av_bak"], ["av_bak", "av_ven"], ["av_ven", "av_mid"], ["av_mid", "av_e"], ["av_e", "av_stade"],
		["av_stade", "av_far"], ["av_mid", "av_hall"], ["av_e", "av_lane"], ["av_hall", "hall_in"], ["hall_in", "lift"], ["av_lane", "lane_s"],
		["lane_s", "court"], ["court", "bench"],
		["av_bak", "bak_in"], ["bak_in", "bak_counter"], ["bak_in", "bak_back"], ["bak_back", "bak_back2"], ["bak_back", "bak_yard"],
		["bak_yard", "bak_yard2"], ["bak_yard", "yard_gate"], ["yard_gate", "ven_gate"],
		["av_ven", "ven_n"], ["ven_n", "ven_mid"], ["ven_mid", "ven_gate"], ["ven_gate", "ven_door"], ["ven_door", "ven_s"], ["ven_s", "ven_gap"],
		["ven_gap", "salle_back"], ["salle_back", "salle_e"], ["salle_e", "pl_se"],
		["av_mid", "pl_nw"], ["pl_nw", "pl_sw"], ["pl_nw", "pl_mid"], ["pl_mid", "pl_ne"], ["pl_mid", "pl_se"], ["pl_mid", "pl_s"], ["pl_ne", "av_e"],
		["pl_se", "stade_mid"], ["av_stade", "stade_mid"], ["stade_mid", "stade_s"], ["stade_s", "al_e"], ["al_e", "al_mid"], ["al_mid", "al_eli"],
		["al_eli", "al_w"], ["al_w", "ecoles_mid"], ["ecoles_mid", "ecoles_n"], ["ecoles_n", "av_w"], ["al_eli", "eli_front"], ["al_eli", "gis_gate"],
		["eli_front", "eli_side"], ["eli_side", "eli_side2"], ["eli_side2", "eli_garden"], ["eli_garden", "eli_gate"], ["eli_gate", "ven_door"],
		["top_exit", "top_e"], ["top_e", "top_slit"], ["top_slit", "top_door"]]
	for pair in e:
		nav.append(["nav_" + pair[0], "nav_" + pair[1]])
