extends Node3D
## Le manoir des Verne (Claude Inter, demande de Julien du 2026-12-06) : grande maison à étage au bout
## de la grand-rue, six habitants qui vivent dedans (repas, feu, piano, lecture, jeux, toilette, sommeil).
## Ce nœud construit le bâtiment et fait marcher ses habitants ; hunt/village.gd garde la perception,
## la peur, les portes, les mises à mort et la sauvegarde, comme pour les autres maisons (maison 16).
##
## Repère local : façade et porte d'entrée en z = +4 (comme les maisons), fond en z = -8, x de -8 à 8.
## Rez-de-chaussée y = 0, étage y = FLOOR. Les modèles regardent vers -Z (cap 0).

const PROPS = preload("res://kit/props/props.gd")
const FLORA = preload("res://kit/flora/flora.gd")
const FRAME := Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 44))
const NAME := "LE MANOIR"
const FLOOR := 3.4
const TOP := 6.4
const WALK := 1.15
const RUN := 2.9
## Cave (sol en y = CELLAR) et grenier (plancher en y = ATTIC), demande de Julien du 2026-12-06.
const CELLAR := -2.8
const ATTIC := TOP + 0.2
## Hauteur des murs du grenier sous la pente du toit (le toit est relevé d'autant).
const EAVE := 1.8
## Trémies des escaliers de la cave (rez-de-chaussée) et du grenier (plafond de l'étage), en repère local :
## [x0, x1, z0, z1]. world.gd évide le terrain en conséquence (CELLAR_HOLE, CELLAR_STAIR).
const CELLAR_WELL := [-1.5, 2.4, -7.75, -6.55]
const ATTIC_WELL := [-0.5, 2.45, -7.75, -6.55]
## Habitants du manoir (dans l'ordre des emplacements).
const FAMILY := ["Armand", "Hortense", "Lucien", "Mathilde", "Odile", "Berthe"]

# --- Plan de circulation -------------------------------------------------------
const NODES := {
	"entree": Vector3(0, 0, 3.0), "hall": Vector3(-1.2, 0, 1.0), "hall_n": Vector3(-1.2, 0, -2.0),
	"hall_back": Vector3(0, 0, -5.5), "salon_door": Vector3(2.5, 0, 3.0), "salon": Vector3(4.4, 0, 2.5),
	"salon_mid": Vector3(4.2, 0, 0.0), "dining_door": Vector3(-2.5, 0, 1.0), "dining": Vector3(-3.6, 0, 1.0),
	"dining_s": Vector3(-5.2, 0, 2.8), "dining_sw": Vector3(-6.9, 0, 2.6), "dk": Vector3(-3.8, 0, -3.0),
	"kitchen_door": Vector3(-2.5, 0, -5.5), "kitchen": Vector3(-3.7, 0, -5.5),
	"library_door": Vector3(2.5, 0, -5.5), "library": Vector3(3.7, 0, -5.5),
	"stair_bot": Vector3(1.8, 0, 2.7), "stair_lo": Vector3(1.8, 0, 2.0),
	"stair_hi": Vector3(1.8, FLOOR, -3.0), "stair_top": Vector3(1.8, FLOOR, -3.7),
	"palier": Vector3(0, FLOOR, -4.2), "couloir": Vector3(-1.2, FLOOR, -1.0), "couloir_av": Vector3(-1.0, FLOOR, 2.8),
	"couloir_ar": Vector3(0, FLOOR, -5.9), "enfants_door": Vector3(-2.5, FLOOR, 1.0), "enfants": Vector3(-3.7, FLOOR, 1.0),
	"maitre_door": Vector3(2.5, FLOOR, -3.8), "maitre": Vector3(3.7, FLOOR, -3.4), "maitre_mid": Vector3(4.4, FLOOR, 0.2),
	"grandmere_door": Vector3(-2.5, FLOOR, -5.5), "grandmere": Vector3(-3.7, FLOOR, -5.5),
	"bain_door": Vector3(2.5, FLOOR, -5.9), "bain": Vector3(3.7, FLOOR, -5.9),
	# Cave : escalier droit le long du mur du fond du hall, qui descend vers l'est.
	"cave_coin": Vector3(-2.0, 0, -6.1), "cave_pied": Vector3(-2.0, 0, -7.15), "cave_lo": Vector3(-1.4, 0, -7.15),
	"cave_hi": Vector3(2.4, CELLAR, -7.15), "cave_bas": Vector3(3.2, CELLAR, -6.8), "cave": Vector3(3.6, CELLAR, -4.6),
	"cave_o": Vector3(-3.6, CELLAR, -4.6),
	# Grenier : même emprise à l'étage, l'escalier monte vers l'est.
	"grenier_coin": Vector3(-2.0, FLOOR, -6.1), "grenier_pied": Vector3(-2.0, FLOOR, -7.15), "grenier_lo": Vector3(-1.4, FLOOR, -7.15),
	"grenier_hi": Vector3(2.4, ATTIC, -7.15), "grenier_top": Vector3(3.2, ATTIC, -6.8), "grenier": Vector3(3.6, ATTIC, -2.5),
	"grenier_o": Vector3(-3.6, ATTIC, -2.5),
}
const EDGES := [
	["entree", "hall"], ["entree", "salon_door"], ["entree", "stair_bot"], ["hall", "salon_door"],
	["hall", "dining_door"], ["hall", "hall_n"], ["hall_n", "hall_back"], ["hall_back", "kitchen_door"],
	["hall_back", "library_door"], ["salon_door", "salon"], ["salon", "salon_mid"], ["dining_door", "dining"],
	["dining", "dining_s"], ["dining_s", "dining_sw"], ["dining", "dk"], ["dk", "kitchen"],
	["kitchen_door", "kitchen"], ["library_door", "library"], ["stair_bot", "stair_lo"], ["stair_lo", "stair_hi"],
	["stair_hi", "stair_top"], ["stair_top", "palier"], ["palier", "couloir"], ["couloir", "couloir_av"],
	["couloir", "enfants_door"], ["enfants_door", "enfants"], ["palier", "maitre_door"], ["maitre_door", "maitre"],
	["maitre", "maitre_mid"], ["palier", "couloir_ar"], ["couloir_ar", "grandmere_door"],
	["grandmere_door", "grandmere"], ["couloir_ar", "bain_door"], ["bain_door", "bain"],
	["hall_back", "cave_coin"], ["cave_coin", "cave_pied"], ["cave_pied", "cave_lo"], ["cave_lo", "cave_hi"],
	["cave_hi", "cave_bas"], ["cave_bas", "cave"], ["cave", "cave_o"],
	["couloir_ar", "grenier_coin"], ["grenier_coin", "grenier_pied"], ["grenier_pied", "grenier_lo"], ["grenier_lo", "grenier_hi"],
	["grenier_hi", "grenier_top"], ["grenier_top", "grenier"], ["grenier", "grenier_o"],
]
## Activités : [position, cap, posture, nœud d'accès, phrase].
const SPOTS := {
	"cuisiner": [Vector3(-6.75, 0, -6.4), PI * 0.5, "stand", "kitchen", "remue la soupe"],
	"laver": [Vector3(-5.0, 0, -6.95), 0.0, "stand", "kitchen", "lave la vaisselle"],
	"table_cuisine": [Vector3(-4.8, 0, -4.35), 0.0, "sit", "kitchen", "épluche des pommes de terre"],
	"diner_0": [Vector3(-4.25, 0, -0.4), PI * 0.5, "sit", "dining", "dîne"],
	"diner_1": [Vector3(-4.25, 0, 0.6), PI * 0.5, "sit", "dining", "dîne"],
	"diner_2": [Vector3(-6.15, 0, -0.4), -PI * 0.5, "sit", "dining_sw", "dîne"],
	"diner_3": [Vector3(-6.15, 0, 0.6), -PI * 0.5, "sit", "dining_sw", "dîne"],
	"diner_4": [Vector3(-6.15, 0, 1.6), -PI * 0.5, "sit", "dining_sw", "dîne"],
	"diner_5": [Vector3(-3.7, 0, 2.2), PI * 0.5, "stand", "dining", "sert le repas"],
	"fenetre_salle": [Vector3(-5.0, 0, 3.35), PI, "stand", "dining_s", "regarde dehors"],
	"feu": [Vector3(6.55, 0, 0.5), -PI * 0.5, "stand", "salon_mid", "se chauffe les mains"],
	"canape": [Vector3(5.2, 0, 0.5), -PI * 0.5, "sit", "salon_mid", "somnole sur le canapé"],
	"fauteuil": [Vector3(6.3, 0, -1.75), PI, "sit", "salon_mid", "tricote"],
	"piano": [Vector3(3.5, 0, -1.75), 0.0, "sit", "salon_mid", "joue du piano"],
	"fenetre_salon": [Vector3(5.0, 0, 3.35), PI, "stand", "salon", "regarde dehors"],
	"lire": [Vector3(6.2, 0, -4.1), PI, "sit", "library", "lit"],
	"bureau": [Vector3(3.8, 0, -6.55), 0.0, "sit", "library", "écrit une lettre"],
	"rayons": [Vector3(6.75, 0, -5.8), -PI * 0.5, "stand", "library", "cherche un livre"],
	"horloge": [Vector3(-1.55, 0, 3.0), PI * 0.5, "stand", "hall", "remonte l'horloge"],
	"porte": [Vector3(0, 0, 3.35), PI, "stand", "entree", "vérifie la porte"],
	"jouer": [Vector3(-5.2, FLOOR, 0.85), 0.0, "stand", "enfants", "fait une réussite"],
	"jouer2": [Vector3(-4.75, FLOOR, -1.95), 0.0, "stand", "enfants", "huile le mécanisme d'une boîte à musique"],
	"fenetre_enfants": [Vector3(-5.0, FLOOR, 3.35), PI, "stand", "enfants", "guette la grand-rue à la vitre"],
	"coiffeuse": [Vector3(3.5, FLOOR, 2.62), PI, "sit", "maitre_mid", "se coiffe"],
	"armoire": [Vector3(4.05, FLOOR, 0.0), PI * 0.5, "stand", "maitre_mid", "range le linge"],
	"fenetre_maitre": [Vector3(7.3, FLOOR, 1.5), -PI * 0.5, "stand", "maitre_mid", "guette la forêt"],
	"lavabo": [Vector3(4.0, FLOOR, -7.15), 0.0, "stand", "bain", "se lave le visage"],
	"baignoire": [Vector3(5.6, FLOOR, -5.2), -PI * 0.5, "stand", "bain", "fait couler un bain"],
	"bascule": [Vector3(-6.6, FLOOR, -4.4), -PI * 0.5, "sit", "grandmere", "se balance en fredonnant"],
	"prier": [Vector3(-3.6, FLOOR, -7.3), 0.0, "stand", "grandmere", "prie"],
	"couloir_fenetre": [Vector3(0, FLOOR, 3.35), PI, "stand", "couloir_av", "regarde la grand-rue"],
	# Cave : seul, loin des autres, personne n'entend rien.
	"vin": [Vector3(5.6, CELLAR, -7.0), 0.0, "stand", "cave", "choisit une bouteille"],
	"charbon": [Vector3(-6.3, CELLAR, -4.2), PI * 0.5, "stand", "cave_o", "charge le poêle"],
	"conserves": [Vector3(-3.4, CELLAR, -7.05), 0.0, "stand", "cave_o", "compte les bocaux"],
	"etabli": [Vector3(4.6, CELLAR, -3.6), PI, "stand", "cave", "affûte un couteau"],
	# Grenier : malles, linge, vieux jouets, sous la pente du toit.
	"malle": [Vector3(-4.6, ATTIC, -1.2), PI * 0.5, "stand", "grenier_o", "fouille une vieille malle"],
	"linge": [Vector3(2.4, ATTIC, -2.6), PI, "stand", "grenier", "étend du linge"],
	"poupee": [Vector3(-2.2, ATTIC, 0.6), PI, "stand", "grenier_o", "berce une vieille poupée"],
	"lucarne": [Vector3(0.0, ATTIC, 2.3), PI, "stand", "grenier", "guette par la lucarne"],
}
## Geste joué à chaque activité (animations de kit/human) ; les autres attendent debout ou assis.
const ACTS := {"cuisiner": "stir", "laver": "wash", "table_cuisine": "knit", "diner_0": "eat", "diner_1": "eat", "diner_2": "eat", "diner_3": "eat",
	"diner_4": "eat", "diner_5": "stir", "fenetre_salle": "look", "feu": "warm", "canape": "doze", "fauteuil": "knit", "piano": "piano", "fenetre_salon": "look",
	"lire": "read", "bureau": "write", "rayons": "shelf", "horloge": "shelf", "porte": "look", "jouer2": "warm", "fenetre_enfants": "look", "armoire": "shelf",
	"fenetre_maitre": "look", "lavabo": "wash", "baignoire": "wash", "prier": "pray", "couloir_fenetre": "look", "vin": "shelf", "charbon": "warm",
	"conserves": "shelf", "etabli": "wash", "malle": "wash", "linge": "shelf", "lucarne": "look", "enquete": "look"}
## Assise du meuble, comparée à celle des animations (0,45 m) : [hauteur, recul au fond du siège].
const SEATS := {"lire": [0.04, 0.14], "canape": [-0.05, 0.20], "piano": [-0.02, 0.0], "fauteuil": [-0.02, 0.14]}
## Lit de chaque habitant : [pieds, cap de la tête, hauteur du matelas].
const BEDS := [
	[Vector3(5.92, FLOOR, -2.42), -PI * 0.5, FLOOR + 0.46],
	[Vector3(5.92, FLOOR, -1.58), -PI * 0.5, FLOOR + 0.46],
	[Vector3(-5.92, FLOOR, 2.75), PI * 0.5, FLOOR + 0.46],
	[Vector3(-5.92, FLOOR, -2.2), PI * 0.5, FLOOR + 0.46],
	[Vector3(-5.92, FLOOR, -7.0), PI * 0.5, FLOOR + 0.46],
	[Vector3(4.8, 0, -7.25), -PI * 0.5, 0.62],
]
## Où chacun court se cacher quand il a vu la créature.
## Les cadets se terrent au grenier et à la cave : des cachettes qui deviennent des pièges.
const HIDE := [["porte", "entree"], ["prier", "grandmere"], ["malle", "grenier_o"], ["conserves", "cave_o"], ["prier", "grandmere"], ["laver", "kitchen"]]
const POOLS := [
	["lire", "feu", "canape", "bureau", "horloge", "porte", "fenetre_salon", "rayons", "fenetre_maitre", "vin", "etabli"],
	["piano", "coiffeuse", "armoire", "canape", "fenetre_salle", "jouer", "lire", "feu", "linge"],
	["jouer", "jouer2", "fenetre_enfants", "canape", "horloge", "couloir_fenetre", "table_cuisine", "feu", "lucarne", "malle"],
	["jouer", "jouer2", "piano", "fenetre_enfants", "lavabo", "feu", "coiffeuse", "poupee"],
	["bascule", "prier", "fauteuil", "feu", "bascule", "fenetre_salle", "malle"],
	["cuisiner", "laver", "table_cuisine", "cuisiner", "baignoire", "armoire", "porte", "laver", "vin", "charbon", "conserves"],
]
## La nuit, ceux qui ne dorment pas errent : un verre d'eau, une fenêtre, l'horloge.
const NIGHT := ["laver", "fenetre_salle", "horloge", "couloir_fenetre", "porte", "fenetre_maitre", "prier", "charbon", "lucarne"]

var village: Node3D
var lit := true
var lights: Array = []
var glow: Node3D
var _boxes: Array = []
var _glass: Array = []
var _shine: Array = []
var _body := StaticBody3D.new()
## Vitres sur la couche 4 (HUNT-002) : on s'y cogne, mais le regard des habitants passe.
var _glass_body := StaticBody3D.new()
## Ampoule nue de la cave et bougie du grenier : allumées seulement quand la caméra y est.
var cellar_light: OmniLight3D
var attic_light: OmniLight3D
## Étage où se trouve la caméra : "cave", "maison", "grenier" ou "" (dehors).
var level := ""
## Multiplicateur des lumières principales (hunt/dread.gd les fait vaciller la nuit).
var dim := 1.0
var _fire: OmniLight3D
var _small: Array[OmniLight3D] = []
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _adj := {}

func _ready() -> void:
	_rng.seed = 7731
	for e in EDGES:
		for k in 2:
			if not _adj.has(e[k]):
				_adj[e[k]] = []
			_adj[e[k]].append(e[1 - k])
	add_child(_body)
	_glass_body.collision_layer = 4
	_glass_body.collision_mask = 0
	add_child(_glass_body)
	_build()

# --- Construction ----------------------------------------------------------------

var _props := {}
var _pieces := 0
var _flame_mat: ShaderMaterial
## [maillage, étage (-1 cave, 0, 1, 2 grenier)] : un étage qu'on ne peut pas voir n'est pas dessiné.
var _storeys: Array = []
var _here := -9

func box(c: Vector3, size: Vector3, col: String, solid := false, rot := Vector3.ZERO) -> void:
	var t := FRAME * Transform3D(Basis.from_euler(rot), c)
	_boxes.append([Transform3D(t.basis * Basis.from_scale(size), t.origin), Color(col)])
	if solid:
		_solid(t, size)

func shine(c: Vector3, size: Vector3, col: String) -> void:
	var t := FRAME * Transform3D(Basis.IDENTITY, c)
	_shine.append([Transform3D(t.basis * Basis.from_scale(size), t.origin), Color(col)])

func _solid(t: Transform3D, size: Vector3, body: StaticBody3D = null) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.transform = t
	(body if body else _body).add_child(col)

func _slab(y: float, th: float, outer: Array, hole: Array, col: String, solid: bool) -> void:
	## Dalle [x0, x1, z0, z1] percée d'une trémie rectangulaire (quatre morceaux).
	var x0: float = outer[0]
	var x1: float = outer[1]
	var z0: float = outer[2]
	var z1: float = outer[3]
	var parts := [[x0, x1, z0, hole[2]], [x0, x1, hole[3], z1], [x0, hole[0], hole[2], hole[3]], [hole[1], x1, hole[2], hole[3]]]
	for q in parts:
		if q[1] - q[0] > 0.01 and q[3] - q[2] > 0.01:
			box(Vector3((q[0] + q[1]) * 0.5, y, (q[2] + q[3]) * 0.5), Vector3(q[1] - q[0], th, q[3] - q[2]), col, solid)

## Mur percé. along_x : mur à z = fixed qui court en x ; sinon mur à x = fixed qui court en z.
## holes : [centre, largeur, bas, haut, fenêtre (bool)].
func wall(along_x: bool, fixed: float, a0: float, a1: float, y0: float, y1: float, th: float, col: String, holes := [], out := 0.0) -> void:
	# Les ouvertures de même centre (fenêtre du bas et fenêtre de l'étage) forment une seule colonne.
	var cols := {}
	for h in holes:
		var key := snappedf(h[0], 0.01)
		if not cols.has(key):
			cols[key] = []
		cols[key].append(h)
	var keys := cols.keys()
	keys.sort()
	var cur := a0
	for key in keys:
		var stack: Array = cols[key]
		stack.sort_custom(func(a, b): return a[2] < b[2])
		var wmax := 0.0
		for h in stack:
			wmax = maxf(wmax, h[1])
		var l: float = key - wmax * 0.5
		var r: float = key + wmax * 0.5
		if l > cur:
			_piece(along_x, fixed, cur, l, y0, y1, th, col)
		var y := y0
		for h in stack:
			if h[2] > y:
				_piece(along_x, fixed, l, r, y, h[2], th, col)
			if h[4]:
				_window(along_x, fixed, h[0], h[1], h[2], h[3], th, out)
			y = h[3]
		if y < y1:
			_piece(along_x, fixed, l, r, y, y1, th, col)
		cur = r
	if a1 > cur:
		_piece(along_x, fixed, cur, a1, y0, y1, th, col)

func _piece(along_x: bool, fixed: float, a: float, b: float, y0: float, y1: float, th: float, col: String) -> void:
	var mid := (a + b) * 0.5
	var c := Vector3(mid, (y0 + y1) * 0.5, fixed) if along_x else Vector3(fixed, (y0 + y1) * 0.5, mid)
	var s := Vector3(b - a, y1 - y0, th) if along_x else Vector3(th, y1 - y0, b - a)
	box(c, s, col, true)

func _window(along_x: bool, fixed: float, a: float, w: float, b: float, t: float, th: float, out: float) -> void:
	var c := Vector3(a, (b + t) * 0.5, fixed) if along_x else Vector3(fixed, (b + t) * 0.5, a)
	var s := Vector3(w, t - b, 0.04) if along_x else Vector3(0.04, t - b, w)
	var g := FRAME * Transform3D(Basis.IDENTITY, c)
	_glass.append([Transform3D(g.basis * Basis.from_scale(s), g.origin), Color.WHITE])
	_solid(g, s + (Vector3(0, 0, th) if along_x else Vector3(th, 0, 0)), _glass_body)
	# Croisillons et appui.
	var bar := Vector3(w, 0.06, 0.08) if along_x else Vector3(0.08, 0.06, w)
	box(c, bar, "2a1f1c")
	box(c, Vector3(0.06, t - b, 0.08) if along_x else Vector3(0.08, t - b, 0.06), "2a1f1c")
	box(c - Vector3(0, (t - b) * 0.5 + 0.04, 0), bar * Vector3(1.15, 1.4, 2.4) if along_x else bar * Vector3(2.4, 1.4, 1.15), "6f6457")
	# Lueur chaude vue du dehors (out = sens de l'extérieur sur l'axe normal au mur).
	if out != 0.0:
		var q := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(w - 0.04, t - b - 0.04)
		q.mesh = quad
		q.material_override = _warm()
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var off := Vector3(0, 0, out * (th * 0.5 + 0.03)) if along_x else Vector3(out * (th * 0.5 + 0.03), 0, 0)
		var basis := Basis.IDENTITY if along_x else Basis(Vector3.UP, PI * 0.5)
		q.transform = FRAME * Transform3D(basis, c + off)
		glow.add_child(q)

var _warm_mat: ShaderMaterial
func _warm() -> ShaderMaterial:
	if _warm_mat == null:
		_warm_mat = ShaderMaterial.new()
		_warm_mat.shader = preload("res://kit/lueur.gdshader")
		_warm_mat.set_shader_parameter("loin", 9.0)
	return _warm_mat

func _build() -> void:
	glow = Node3D.new()
	glow.name = "Lueurs"
	add_child(glow)
	var dw: float = preload("res://world.gd").DOOR_W
	var dh: float = preload("res://world.gd").DOOR_H
	const PLASTER = "8b8378"
	const STONE = "5f5852"
	# Soubassement, sols, plafonds.
	_slab(-0.05, 0.3, [-8.3, 8.3, -8.3, 4.3], CELLAR_WELL, STONE, true)
	_slab(0.11, 0.02, [-7.9, 7.9, -7.9, 3.9], CELLAR_WELL, "4a3626", false)
	# Plancher de l'étage percé de la trémie de l'escalier (x 1.1..2.45, z -3..2) : la créature y passe la tête.
	for part in [[Vector3(-3.45, 0, -2), Vector3(9.1, 0, 11.8)], [Vector3(5.225, 0, -2), Vector3(5.55, 0, 11.8)],
			[Vector3(1.775, 0, 2.95), Vector3(1.35, 0, 1.9)], [Vector3(1.775, 0, -5.45), Vector3(1.35, 0, 4.9)]]:
		box(Vector3(part[0].x, FLOOR - 0.1, part[0].z), Vector3(part[1].x, 0.2, part[1].z), "5a4030", true)
	_slab(TOP + 0.1, 0.2, [-8.0, 8.0, -8.0, 4.0], ATTIC_WELL, "3a2c26", true)
	# Murs extérieurs (fenêtres hautes et basses, porte au centre de la façade).
	var front := [[0.0, dw, 0.0, dh, false], [-5.0, 1.4, 0.9, 2.5, true], [5.0, 1.4, 0.9, 2.5, true],
		[-5.0, 1.4, FLOOR + 0.9, FLOOR + 2.4, true], [5.0, 1.4, FLOOR + 0.9, FLOOR + 2.4, true], [0.0, 1.1, FLOOR + 0.9, FLOOR + 2.4, true]]
	wall(true, 3.875, -8.0, 8.0, 0.0, TOP, 0.25, PLASTER, front, 1.0)
	var back := [[-5.0, 1.2, 1.0, 2.4, true], [5.0, 1.2, 1.0, 2.4, true], [-5.0, 1.2, FLOOR + 1.0, FLOOR + 2.4, true], [5.0, 1.2, FLOOR + 1.0, FLOOR + 2.4, true]]
	wall(true, -7.875, -8.0, 8.0, 0.0, TOP, 0.25, PLASTER, back, -1.0)
	for s in [-1.0, 1.0]:
		var side := [[1.5, 1.2, 1.0, 2.4, true], [-5.5, 1.2, 1.0, 2.4, true], [1.5, 1.2, FLOOR + 1.0, FLOOR + 2.4, true], [-5.5, 1.2, FLOOR + 1.0, FLOOR + 2.4, true]]
		wall(false, s * 7.875, -7.75, 3.75, 0.0, TOP, 0.25, PLASTER, side, s)
	# Doublage intérieur des murs extérieurs, au ton de chaque pièce (sinon on verrait le crépi du dehors).
	for lin in [[-7.75, -2.575, -2.925, 3.75, 0.0, "5c3b3c"], [2.575, 7.75, -2.925, 3.75, 0.0, "3f4f4b"], [-7.75, -2.575, -7.75, -3.075, 0.0, "8a8071"], [2.575, 7.75, -7.75, -3.075, 0.0, "4a3a2d"],
			[-7.75, -2.575, -2.925, 3.75, FLOOR, "6d7a8b"], [2.575, 7.75, -4.425, 3.75, FLOOR, "6a5848"], [-7.75, -2.575, -7.75, -3.075, FLOOR, "7a6a51"], [2.575, 7.75, -7.75, -4.575, FLOOR, "8a9a9b"],
			[-2.425, 2.425, -7.75, 3.75, 0.0, "6a5a4b"], [-2.425, 2.425, -7.75, 3.75, FLOOR, "5a4a3f"]]:
		var y1: float = FLOOR - 0.2 if lin[4] == 0.0 else TOP
		var pick := func(list: Array, a: float, b: float) -> Array:
			return list.filter(func(h): return h[0] > a and h[0] < b and h[2] >= lin[4] - 0.01 and h[2] < y1).map(func(h): return [h[0], h[1], h[2], h[3], false])
		var sides := [[1.5, 1.2, 1.0, 2.4, true], [-5.5, 1.2, 1.0, 2.4, true], [1.5, 1.2, FLOOR + 1.0, FLOOR + 2.4, true], [-5.5, 1.2, FLOOR + 1.0, FLOOR + 2.4, true]]
		if lin[3] > 3.0:
			wall(true, 3.735, lin[0], lin[1], lin[4], y1, 0.03, lin[5], pick.call(front, lin[0], lin[1]))
		if lin[2] < -7.0:
			wall(true, -7.735, lin[0], lin[1], lin[4], y1, 0.03, lin[5], pick.call(back, lin[0], lin[1]))
		if absf(lin[0]) > 7.0 or lin[1] > 7.0:
			wall(false, -7.735 if lin[0] < -7.0 else 7.735, lin[2], lin[3], lin[4], y1, 0.03, lin[5], pick.call(sides, lin[2], lin[3]))
	# Colombages sombres sur la façade.
	for x in [-7.9, -2.6, 2.6, 7.9]:
		box(Vector3(x, TOP * 0.5, 4.02), Vector3(0.22, TOP, 0.06), "3b2a24")
	box(Vector3(0, FLOOR, 4.03), Vector3(16.1, 0.22, 0.06), "3b2a24")
	box(Vector3(0, TOP, 4.03), Vector3(16.1, 0.22, 0.06), "3b2a24")
	# Cloisons du rez-de-chaussée.
	var low := FLOOR - 0.2
	wall(false, -2.5, -7.75, 3.75, 0.0, low, 0.15, "6a5a4a", [[1.0, 1.1, 0.0, 2.3, false], [-5.5, 1.1, 0.0, 2.3, false]])
	wall(false, 2.5, -7.75, 3.75, 0.0, low, 0.15, "6a5a4a", [[3.0, 1.0, 0.0, 2.3, false], [-5.5, 1.1, 0.0, 2.3, false]])
	wall(true, -3.0, -7.75, -2.575, 0.0, low, 0.15, "5c3b3b", [[-3.8, 1.1, 0.0, 2.3, false]])
	wall(true, -3.0, 2.575, 7.75, 0.0, low, 0.15, "3f4f4a")
	# Cloisons de l'étage.
	wall(false, -2.5, -7.75, 3.75, FLOOR, TOP, 0.15, "5a4a3e", [[1.0, 1.1, FLOOR, FLOOR + 2.3, false], [-5.5, 1.1, FLOOR, FLOOR + 2.3, false]])
	wall(false, 2.5, -7.75, 3.75, FLOOR, TOP, 0.15, "5a4a3e", [[-3.8, 1.1, FLOOR, FLOOR + 2.3, false], [-5.9, 1.0, FLOOR, FLOOR + 2.3, false]])
	wall(true, -3.0, -7.75, -2.575, FLOOR, TOP, 0.15, "6d7a8a")
	wall(true, -4.5, 2.575, 7.75, FLOOR, TOP, 0.15, "6a5848")
	# Papiers peints : un ton par pièce, en panneaux posés contre les murs.
	_paper(Vector3(-5.25, 0, 0.5), 5.2, 6.7, 0.0, "5c3b3b")
	_paper(Vector3(5.25, 0, 0.5), 5.2, 6.7, 0.0, "3f4f4a")
	_paper(Vector3(-5.25, 0, -5.5), 5.2, 4.7, 0.0, "8a8070")
	_paper(Vector3(5.25, 0, -5.5), 5.2, 4.7, 0.0, "4a3a2c")
	_paper(Vector3(-5.25, 0, 0.5), 5.2, 6.7, FLOOR, "6d7a8a")
	_paper(Vector3(5.25, 0, -0.25), 5.2, 8.2, FLOOR, "6a5848")
	_paper(Vector3(-5.25, 0, -5.5), 5.2, 4.7, FLOOR, "7a6a50")
	_paper(Vector3(5.25, 0, -6.25), 5.2, 3.2, FLOOR, "8a9a9a")
	_stairs()
	_cellar()
	_attic()
	_roof()
	_porch()
	_furnish()
	_lights()
	_bake()

func _paper(c: Vector3, w: float, d: float, y: float, col: String) -> void:
	## Plinthes et frise de la pièce, à la couleur de son papier peint.
	var h := FLOOR - 0.2 if y == 0.0 else TOP - FLOOR
	for s in [-1.0, 1.0]:
		box(Vector3(c.x + s * (w * 0.5 - 0.02), y + 0.08, c.z), Vector3(0.04, 0.16, d - 0.1), "2a1f1c")
		box(Vector3(c.x, y + 0.08, c.z + s * (d * 0.5 - 0.02)), Vector3(w - 0.1, 0.16, 0.04), "2a1f1c")
		box(Vector3(c.x + s * (w * 0.5 - 0.02), y + h - 0.25, c.z), Vector3(0.03, 0.08, d - 0.1), col)
		box(Vector3(c.x, y + h - 0.25, c.z + s * (d * 0.5 - 0.02)), Vector3(w - 0.1, 0.08, 0.03), col)

func _stairs() -> void:
	## Escalier droit contre la cloison est du hall : 17 marches de 20 cm, de z = 2 (bas) à z = -3 (haut).
	var n := 17
	var run := 5.0 / n
	for i in n:
		var top := FLOOR * float(i + 1) / n
		var z := 2.0 - run * (i + 0.5)
		box(Vector3(1.8, top * 0.5, z), Vector3(1.2, top, run + 0.01), "4a3626" if i % 2 else "523b2a")
		box(Vector3(1.8, top + 0.01, z + run * 0.35), Vector3(1.22, 0.03, run * 0.35), "6b4b33")
	var a := atan2(FLOOR, 5.0)
	var len := sqrt(25.0 + FLOOR * FLOOR)
	var normal := Basis(Vector3.RIGHT, a) * Vector3.UP
	var mid := Vector3(1.8, FLOOR * 0.5, -0.5) - normal * 0.1
	_solid(FRAME * Transform3D(Basis(Vector3.RIGHT, a), mid), Vector3(1.2, 0.2, len))
	# Dessous de l'escalier fermé (on ne passe pas sous les marches).
	_solid(FRAME * Transform3D(Basis.IDENTITY, Vector3(1.2, FLOOR * 0.5, -1.0)), Vector3(0.05, FLOOR, 4.0))
	# Rampe : main courante et balustres, en bas puis autour de la trémie à l'étage.
	for i in 9:
		var z := 2.0 - 5.0 * i / 8.0
		var y := FLOOR * i / 8.0
		box(Vector3(1.17, y + 0.5, z), Vector3(0.05, 1.0, 0.05), "2a1f1c")
	box(Vector3(1.17, FLOOR * 0.5 + 1.0, -0.5), Vector3(0.07, 0.07, len), "3b2a24", false, Vector3(a, 0, 0))
	for seg in [[Vector3(1.17, FLOOR + 0.5, -0.5), Vector3(0.07, 1.0, 5.0)], [Vector3(1.8, FLOOR + 0.5, 2.0), Vector3(1.3, 1.0, 0.07)]]:
		box(seg[0] + Vector3(0, 0.45, 0), Vector3(seg[1].x, 0.07, seg[1].z), "3b2a24")
		_solid(FRAME * Transform3D(Basis.IDENTITY, seg[0]), seg[1])
		var count := 8
		for i in count:
			var t := (i + 0.5) / count
			var p: Vector3 = seg[0] + (Vector3(0, 0, (t - 0.5) * seg[1].z) if seg[1].z > 1.0 else Vector3((t - 0.5) * seg[1].x, 0, 0))
			box(p, Vector3(0.04, 0.9, 0.04), "2a1f1c")

func _flight(x_lo: float, y_lo: float, x_hi: float, y_hi: float, z: float, width: float, n: int, base_y: float) -> void:
	## Escalier droit le long de x : marches visibles posées sur base_y, rampe de collision dessous.
	## (x_lo, y_lo) : bas de la volée ; (x_hi, y_hi) : haut. Fonctionne dans les deux sens.
	var run := (x_hi - x_lo) / n
	for i in n:
		var top := lerpf(y_lo, y_hi, float(i + 1) / n)
		var x := x_lo + run * (i + 0.5)
		box(Vector3(x, (base_y + top) * 0.5, z), Vector3(absf(run) + 0.01, top - base_y, width), "4a3626" if i % 2 else "3f2f22")
		box(Vector3(x - run * 0.35, top + 0.01, z), Vector3(absf(run) * 0.35, 0.03, width + 0.02), "5e4330")
	var dx := x_hi - x_lo
	var dy := y_hi - y_lo
	var len := sqrt(dx * dx + dy * dy)
	# atan (et non atan2) : la normale de la rampe reste tournée vers le haut quelle que soit la direction.
	var basis := Basis(Vector3.BACK, atan(dy / dx))
	var mid := Vector3((x_lo + x_hi) * 0.5, (y_lo + y_hi) * 0.5, z) - basis * Vector3.UP * 0.1
	_solid(FRAME * Transform3D(basis, mid), Vector3(len, 0.2, width))

func _cellar() -> void:
	## Cave voûtée sous l'arrière de la maison : vin, charbon, conserves... et ce que la famille y cache.
	const STONE = "4a4440"
	const DIRT = "2e2824"
	var w: Array = CELLAR_WELL
	# Volée de 15 marches de pierre, du hall (y 0,11) jusqu'au sol de la cave, contre le mur du fond.
	_flight(w[1], CELLAR, w[0] + 0.1, 0.11, -7.15, 1.2, 15, CELLAR)
	# Sol de terre battue, murs de pierre.
	box(Vector3(0, CELLAR - 0.1, -5.35), Vector3(16.0, 0.2, 5.3), DIRT, true)
	wall(true, -2.875, -8.0, 8.0, CELLAR, -0.2, 0.25, STONE)
	wall(true, -7.875, -8.0, 8.0, CELLAR, -0.2, 0.25, STONE)
	for sd in [-1.0, 1.0]:
		wall(false, sd * 7.875, -7.75, -3.0, CELLAR, -0.2, 0.25, STONE)
	# Cloison sous l'escalier (on ne se glisse pas sous les marches) et garde-corps du hall autour de la trémie.
	box(Vector3(-0.6, (CELLAR - 0.2) * 0.5, -6.5), Vector3(1.8, -0.2 - CELLAR, 0.1), STONE, true)
	box(Vector3(w[0], (CELLAR + 0.0) * 0.5, -7.15), Vector3(0.1, -CELLAR, 1.2), STONE, true)
	_solid(FRAME * Transform3D(Basis.IDENTITY, Vector3(0.95, 0.6, -6.5)), Vector3(2.9, 1.0, 0.08))
	box(Vector3(0.95, 1.05, -6.5), Vector3(2.95, 0.07, 0.09), "3b2a24")
	for i in 7:
		box(Vector3(-0.45 + i * 0.47, 0.55, -6.5), Vector3(0.04, 0.9, 0.04), "2a1f1c")
	# Poutres du plafond.
	for x in [-6.0, -3.0, 3.0, 6.0]:
		box(Vector3(x, -0.32, -5.3), Vector3(0.22, 0.22, 4.9), "2a1f1c")
	# Casiers à vin et tonneaux (est).
	for k in 4:
		box(Vector3(4.4 + k * 0.85, 1.0 + CELLAR, -7.68), Vector3(0.75, 2.0, 0.08), "3b2a1f", true)
		for q in [-0.36, -0.12, 0.12, 0.36]:
			box(Vector3(4.4 + k * 0.85 + q, 1.0 + CELLAR, -7.52), Vector3(0.03, 2.0, 0.3), "3b2a1f")
		for row in 6:
			box(Vector3(4.4 + k * 0.85, CELLAR + 0.06 + row * 0.38, -7.52), Vector3(0.75, 0.03, 0.3), "3b2a1f")
			for c in 3:
				if row < 5 and (row * 7 + c * 5 + k * 3) % 6:
					prop(["bouteille_a", "bouteille_b", "bouteille_c"][(c + row + k) % 3], Vector3(4.16 + k * 0.85 + c * 0.24, CELLAR + 0.12 + row * 0.38, -7.62), 0.0, Vector3.ONE, false, Vector3(PI * 0.5, 0, 0))
	for b in [[Vector3(7.1, 0, -4.0), "tonneau_vin"], [Vector3(7.1, 0, -5.1), "tonneau_a"], [Vector3(6.2, 0, -3.5), "tonneau_vin"]]:
		prop(b[1], b[0] + Vector3(0, CELLAR, 0), b[0].z, Vector3.ONE * 1.08)
	prop("tonneau_brise", Vector3(6.1, CELLAR, -5.6), 0.8, Vector3.ONE, false)
	# Établi, couteaux, scie (contre le mur de devant).
	for sx in [-0.8, 0.8]:
		for sz in [-0.18, 0.18]:
			box(Vector3(4.6 + sx, CELLAR + 0.42, -3.2 + sz), Vector3(0.1, 0.84, 0.1), "4a3626")
	box(Vector3(4.6, CELLAR + 0.87, -3.2), Vector3(1.9, 0.08, 0.6), "4a3626")
	box(Vector3(4.6, CELLAR + 0.25, -3.2), Vector3(1.7, 0.04, 0.45), "3b2a1f")
	_solid(FRAME * Transform3D(Basis.IDENTITY, Vector3(4.6, CELLAR + 0.45, -3.2)), Vector3(1.9, 0.9, 0.6))
	prop("caisse", Vector3(4.3, CELLAR + 0.27, -3.2), 0.0, Vector3.ONE * 0.8, false)
	prop("machette", Vector3(4.1, CELLAR + 1.25, -3.03), PI * 0.5, Vector3.ONE, false)
	prop("hache", Vector3(4.55, CELLAR + 1.25, -3.05), PI * 0.5, Vector3.ONE, false)
	prop("machette", Vector3(5.0, CELLAR + 0.93, -3.2), 0.0, Vector3.ONE, false, Vector3(0, 0, PI * 0.5))
	prop("lanterne_laiton", Vector3(3.85, CELLAR + 0.91, -3.25), 0.4, Vector3.ONE, false)
	stain(Vector3(5.1, CELLAR + 0.918, -3.2), Vector2(0.7, 0.55), 0.3)
	# Poêle et tas de charbon (ouest).
	prop("poele", Vector3(-7.25, CELLAR, -4.2), PI * 0.5, Vector3.ONE * 1.35)
	box(Vector3(-7.3, CELLAR + 2.0, -4.2), Vector3(0.25, 1.6, 0.25), "2a2628")
	turned(Vector3(-7.0, CELLAR - 0.02, -6.7), [[0.0, 0.95], [0.12, 0.8], [0.3, 0.52], [0.45, 0.25], [0.5, 0.0]], "121113", 1.0, 1.0, 2.0, 0.2, 5)
	_solid(FRAME * Transform3D(Basis.IDENTITY, Vector3(-7.0, CELLAR + 0.2, -6.7)), Vector3(1.4, 0.4, 1.4))
	prop("pelle", Vector3(-6.0, CELLAR, -7.55), 0.2, Vector3.ONE, false, Vector3(-0.14, 0, 0))
	prop("seau", Vector3(-6.0, CELLAR, -6.1), 0.9, Vector3.ONE, false)
	# Étagères de conserves.
	for row in 4:
		box(Vector3(-3.4, CELLAR + 0.4 + row * 0.5, -7.6), Vector3(2.2, 0.04, 0.3), "3b2a1f")
		for c in 7:
			prop(["cruche", "vase", "bouteille_b", "bol", "marmite"][(c * 3 + row) % 5], Vector3(-4.3 + c * 0.3, CELLAR + 0.42 + row * 0.5, -7.6), c * 1.7, Vector3.ONE * 0.8, false)
	# Ce que la famille cache : crochets à viande, chaînes, une cage, un billot taché.
	for k in 3:
		var hx := -1.0 + k * 1.1
		box(Vector3(hx, -0.75, -4.0), Vector3(0.03, 0.7, 0.03), "4a4a50")
		box(Vector3(hx, -1.2, -4.0), Vector3(0.12, 0.2, 0.03), "6a6a70")
	# Une demi-carcasse au croc : cage thoracique évasée, jarrets liés.
	turned(Vector3(0.1, -2.42, -4.0), [[0.0, 0.03], [0.05, 0.12], [0.18, 0.19], [0.36, 0.23], [0.52, 0.22], [0.66, 0.16], [0.78, 0.15], [0.9, 0.13], [1.0, 0.07], [1.12, 0.035], [1.16, 0.0]], "4a1a18", 1.0, 0.62, 2.0, 0.26, 2)
	turned(Vector3(0.12, -2.36, -3.9), [[0.0, 0.0], [0.06, 0.07], [0.3, 0.13], [0.46, 0.1], [0.56, 0.0]], "7a5a50", 0.9, 0.5, 2.0, 0.3, 7)
	stain(Vector3(0.1, CELLAR + 0.012, -4.0), Vector2(1.5, 1.3), 0.4, 1)
	for k in 4:
		box(Vector3(-5.2 + k * 0.08, -1.2, -3.1), Vector3(0.03, 1.6, 0.03), "3a3a40")
	box(Vector3(-2.2, CELLAR + 0.75, -3.6), Vector3(1.3, 0.04, 1.0), "2a2a30")
	box(Vector3(-2.2, CELLAR + 0.02, -3.6), Vector3(1.3, 0.04, 1.0), "2a2a30")
	for k in 7:
		var gx := -2.8 + k * 0.2
		box(Vector3(gx, CELLAR + 0.38, -3.1), Vector3(0.03, 0.75, 0.03), "3a3a40")
		box(Vector3(gx, CELLAR + 0.38, -4.1), Vector3(0.03, 0.75, 0.03), "3a3a40")
	_solid(FRAME * Transform3D(Basis.IDENTITY, Vector3(-2.2, CELLAR + 0.4, -3.6)), Vector3(1.3, 0.8, 1.0))
	box(Vector3(-2.3, CELLAR + 0.07, -3.6), Vector3(0.5, 0.06, 0.25), "d8d0c0")
	# Billot : une souche, son couperet, ce qui a coulé.
	var stump := MeshInstance3D.new()
	stump.name = "Billot"
	stump.mesh = FLORA.mesh("souche_a")
	var raw := stump.mesh.get_aabb()
	stump.transform = FRAME * Transform3D(Basis(Vector3.UP, 0.6).scaled(Vector3(0.95 / raw.size.x, 0.80 / raw.size.y, 0.95 / raw.size.z)), Vector3(1.6, CELLAR - 0.03, -5.7))
	stump.visibility_range_end = 20.0
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load("res://kit/flora/solid_col.jpg")
	bark.albedo_color = Color(1.0, 0.86, 0.74)
	bark.normal_enabled = true
	bark.normal_texture = load("res://kit/flora/solid_nor.jpg")
	bark.roughness = 0.8
	stump.material_override = bark
	add_child(stump)
	_solid(FRAME * Transform3D(Basis.IDENTITY, Vector3(1.6, CELLAR + 0.4, -5.7)), Vector3(0.7, 0.8, 0.7))
	stain(Vector3(1.6, CELLAR + 0.752, -5.7), Vector2(0.62, 0.62))
	prop("hache", Vector3(1.66, CELLAR + 0.68, -5.68), 0.7, Vector3.ONE, false, Vector3(0.5, 0, PI))
	for st in [Vector3(1.0, 0, -4.6), Vector3(2.3, 0, -5.9), Vector3(0.4, 0, -6.0), Vector3(-0.8, 0, -5.0)]:
		stain(st + Vector3(0, CELLAR + 0.014, 0), Vector2(1.3, 1.1), st.x * 2.0)
	stain(Vector3(0.9, CELLAR + 0.016, -5.0), Vector2(1.9, 0.6), 0.9, 4)
	# Ampoule nue au bout de son fil.
	box(Vector3(0.0, -0.55, -5.4), Vector3(0.01, 0.5, 0.01), "1a1618")
	turned(Vector3(0.0, -0.93, -5.4), [[0.0, 0.0], [0.01, 0.025], [0.04, 0.042], [0.08, 0.036], [0.11, 0.018], [0.13, 0.016]], "ffe6b0")
	(get_child(-1) as MeshInstance3D).material_override = _glowing()

func _attic() -> void:
	## Grenier sous les combles : malles, draps sur les meubles, mannequin, berceau... et une corde.
	const DUST = "4a4038"
	var w: Array = ATTIC_WELL
	# Volée de 16 marches, du couloir de l'étage jusqu'au plancher du grenier.
	_flight(CELLAR_WELL[0] + 0.1, FLOOR, w[1] - 0.05, ATTIC, -7.15, 1.2, 16, FLOOR)
	# Cloison le long de l'escalier (le couloir s'arrête devant la porte de la salle de bains).
	box(Vector3(1.225, (FLOOR + TOP) * 0.5, -6.5), Vector3(2.45, TOP - FLOOR, 0.1), "5a4a3e", true)
	# Plancher de planches, garde-corps autour de la trémie.
	_slab(ATTIC + 0.01, 0.02, [-7.75, 7.75, -7.75, 3.75], w, "54463a", false)
	_solid(FRAME * Transform3D(Basis.IDENTITY, Vector3(0.975, ATTIC + 0.5, -6.5)), Vector3(2.95, 1.0, 0.08))
	_solid(FRAME * Transform3D(Basis.IDENTITY, Vector3(w[0], ATTIC + 0.5, -7.1)), Vector3(0.08, 1.0, 1.3))
	box(Vector3(0.975, ATTIC + 0.95, -6.5), Vector3(2.95, 0.07, 0.09), "3b2a24")
	box(Vector3(w[0], ATTIC + 0.95, -7.1), Vector3(0.09, 0.07, 1.3), "3b2a24")
	for i in 7:
		box(Vector3(-0.45 + i * 0.47, ATTIC + 0.45, -6.5), Vector3(0.04, 0.9, 0.04), "2a1f1c")
	# Charpente : entrait, poinçons, fermes.
	for x in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		box(Vector3(x, TOP + EAVE + 1.6, -2.0), Vector3(0.18, 0.18, 7.0), "2a1f1c")
		box(Vector3(x, (ATTIC + TOP + EAVE + 2.9) * 0.5, -2.0), Vector3(0.16, TOP + EAVE + 2.9 - ATTIC, 0.16), "2a1f1c")
	# Malles et coffres.
	for m in [[Vector3(-5.6, 0, -1.2), "5a3a2a"], [Vector3(-5.8, 0, 0.4), "3a3a4a"], [Vector3(-6.4, 0, -3.6), "4a2a1a"]]:
		prop("malle", m[0] + Vector3(0, ATTIC + 0.02, 0), PI * 0.5 + m[0].z * 0.05, Vector3.ONE * 1.08)
	prop("valise_b", Vector3(-6.7, ATTIC + 0.02, -1.0), 1.4, Vector3.ONE, false)
	prop("caisse_longue", Vector3(6.6, ATTIC + 0.02, -3.4), 0.3)
	prop("cadre_b", Vector3(-6.9, ATTIC + 0.02, -5.6), 1.1, Vector3.ONE, false, Vector3(-0.2, 0, 0))
	# Meubles sous des draps blancs : on dirait des silhouettes.
	for d in [[Vector3(5.6, 0, -0.6), Vector3(0.9, 1.6, 0.7)], [Vector3(6.0, 0, 2.1), Vector3(1.4, 0.9, 0.8)], [Vector3(-3.4, 0, -4.8), Vector3(0.7, 1.75, 0.6)]]:
		var hh: float = d[1].y
		turned(d[0] + Vector3(0, ATTIC + 0.02, 0), [[0.0, 0.62], [hh * 0.3, 0.55], [hh * 0.62, 0.5], [hh * 0.82, 0.46], [hh * 0.94, 0.34], [hh, 0.16], [hh + 0.02, 0.0]], "b8b2a4", d[1].x, d[1].z, 2.6, 0.13, int(d[0].x * 3.0))
		_solid(FRAME * Transform3D(Basis.IDENTITY, d[0] + Vector3(0, ATTIC + hh * 0.5, 0)), d[1])
	# Mannequin de couture, berceau, cheval à bascule, poupée.
	box(Vector3(-1.0, ATTIC + 0.6, 1.8), Vector3(0.05, 1.2, 0.05), "2a1f1c")
	turned(Vector3(-1.0, ATTIC + 0.95, 1.8), [[0.0, 0.0], [0.0, 0.17], [0.12, 0.19], [0.3, 0.14], [0.5, 0.2], [0.62, 0.19], [0.7, 0.08], [0.78, 0.055], [0.8, 0.0]], "7a6a58", 1.0, 0.72, 2.0, 0.02, 1)
	turned(Vector3(-1.0, ATTIC + 0.02, 1.8), [[0.0, 0.2], [0.03, 0.19], [0.05, 0.03]], "2a1f1c")
	prop("fauteuil_bascule", Vector3(3.6, ATTIC + 0.02, 1.4), PI + 0.4)
	prop("rouet", Vector3(2.2, ATTIC + 0.02, 0.4), 0.7)
	# La poupée, assise dans son panier.
	prop("panier", Vector3(-2.2, ATTIC + 0.02, 1.35), 0.2, Vector3.ONE * 1.4, false)
	turned(Vector3(-2.2, ATTIC + 0.1, 1.38), [[0.0, 0.11], [0.12, 0.08], [0.2, 0.06], [0.26, 0.03]], "8a7a72", 1.0, 0.8, 2.0, 0.12, 2)
	turned(Vector3(-2.2, ATTIC + 0.35, 1.38), [[0.0, 0.0], [0.02, 0.04], [0.07, 0.062], [0.12, 0.05], [0.145, 0.0]], "d8c8b8", 1.0, 0.95)
	for sx in [-0.022, 0.022]:
		box(Vector3(-2.2 + sx, ATTIC + 0.425, 1.322), Vector3(0.014, 0.014, 0.01), "080606")
	# Corde à linge tendue entre deux poinçons, draps qui pendent.
	box(Vector3(1.5, ATTIC + 1.9, -2.0), Vector3(3.0, 0.02, 0.02), "8a8070")
	for k in 3:
		turned(Vector3(0.5 + k * 0.9, ATTIC + 0.8, -2.0), [[0.0, 0.37], [0.5, 0.35], [1.0, 0.34], [1.11, 0.33], [1.12, 0.0]], ["b8b0a0", "a8a090", "b0a8a0"][k], 1.0, 0.09, 3.0, 0.14, k * 3)
	# Vieux portrait retourné contre le mur, et la corde nouée qui pend de l'entrait.
	box(Vector3(-7.6, ATTIC + 0.6, -5.0), Vector3(0.05, 1.0, 0.8), "3b2a1f", false, Vector3(0, 0, 0.15))
	box(Vector3(0.0, TOP + EAVE + 1.0, -1.0), Vector3(0.04, 1.2, 0.04), "8a7a5a")
	box(Vector3(0.0, TOP + EAVE + 0.33, -1.0), Vector3(0.22, 0.22, 0.04), "8a7a5a")
	prop("tabouret", Vector3(0.1, ATTIC + 0.22, -0.8), 0.4, Vector3.ONE, false, Vector3(0.2, 0, 1.45))
	# Poussière et toiles.
	for k in 6:
		box(Vector3(-6.5 + k * 2.4, ATTIC + 0.02, -0.5 + (k % 3) * 1.4), Vector3(1.2, 0.01, 0.9), DUST)
	# Bougie posée sur une malle.
	prop("bougeoir", Vector3(-5.6, ATTIC + 0.68, -1.0), 0.0, Vector3.ONE, false)

func _roof() -> void:
	## Toit relevé de EAVE : murs bas du grenier, pignons en gradins, cheminée, lucarnes sombres.
	var base := TOP + EAVE
	var a := atan2(2.9, 6.6)
	var len := sqrt(6.6 * 6.6 + 2.9 * 2.9) + 0.4
	box(Vector3(0, base + 1.45, 1.3), Vector3(17.0, 0.22, len), "343038", true, Vector3(a, 0, 0))
	box(Vector3(0, base + 1.45, -5.3), Vector3(17.0, 0.22, len), "343038", true, Vector3(-a, 0, 0))
	box(Vector3(0, base + 2.95, -2.0), Vector3(17.2, 0.16, 0.4), "2a2730")
	# Murs bas du grenier : trois fenêtres en façade, deux au fond, jamais éclairées.
	var knee := EAVE + 0.35
	var attic_front := [[-5.0, 0.9, TOP + 0.75, TOP + 1.6, true], [0.0, 1.1, TOP + 0.7, TOP + 1.7, true], [5.0, 0.9, TOP + 0.75, TOP + 1.6, true]]
	wall(true, 3.875, -8.0, 8.0, TOP, TOP + knee, 0.25, "8b8378", attic_front, 0.0)
	wall(true, -7.875, -8.0, 8.0, TOP, TOP + knee, 0.25, "8b8378", [[-4.0, 0.9, TOP + 0.75, TOP + 1.6, true], [4.0, 0.9, TOP + 0.75, TOP + 1.6, true]], 0.0)
	box(Vector3(0, TOP + knee, 4.03), Vector3(16.1, 0.2, 0.06), "3b2a24")
	# Pignons : partie droite puis gradins, pleins (on ne sort pas du grenier par les côtés).
	for s in [-1.0, 1.0]:
		box(Vector3(s * 7.875, TOP + knee * 0.5, -2.0), Vector3(0.25, knee, 12.0), "8b8378", true)
		for i in 6:
			var depth := 13.2 * (1.0 - float(i) / 6.0) - 0.4
			box(Vector3(s * 7.875, base + 0.25 + i * 0.48, -2.0), Vector3(0.25, 0.48, maxf(depth, 0.5)), "8b8378", true)
	# Cheminée : traverse le grenier jusqu'au-dessus du faîte.
	var chim_top := base + 4.8
	box(Vector3(6.3, (ATTIC + chim_top) * 0.5, 0.5), Vector3(1.0, chim_top - ATTIC, 1.1), "5f5852", true)
	box(Vector3(6.3, chim_top + 0.05, 0.5), Vector3(1.2, 0.18, 1.3), "3a3436")
	# Épi de faîtage et girouette noire.
	box(Vector3(-7.6, base + 3.4, -2.0), Vector3(0.06, 1.0, 0.06), "1a1618")
	box(Vector3(-7.6, base + 3.7, -2.0), Vector3(0.5, 0.18, 0.04), "1a1618", false, Vector3(0, 0.6, 0))

func _porch() -> void:
	box(Vector3(0, 0.1, 4.7), Vector3(3.2, 0.2, 1.4), "5f5852", true)
	box(Vector3(0, 0.22, 4.3), Vector3(3.0, 0.04, 0.6), "6f6457")
	box(Vector3(0, 3.15, 4.75), Vector3(3.2, 0.14, 1.6), "343038", false, Vector3(-0.18, 0, 0))
	for s in [-1.0, 1.0]:
		box(Vector3(s * 1.45, 1.55, 5.3), Vector3(0.14, 3.1, 0.14), "3b2a24", true)
		box(Vector3(s * 1.0, 2.3, 4.12), Vector3(0.16, 0.26, 0.16), "2a1f1c")
		shine(Vector3(s * 1.0, 2.3, 4.12), Vector3(0.1, 0.18, 0.1), "ffc06a")
	# Allée et haies basses devant le manoir.
	box(Vector3(0, 0.02, 7.5), Vector3(2.0, 0.04, 4.2), "766d62")
	for s in [-1.0, 1.0]:
		box(Vector3(s * 5.0, 0.4, 5.6), Vector3(5.6, 0.8, 0.7), "2f4a3c", true)

var _portraits := 0

func prop(nom: String, at: Vector3, yaw := 0.0, sc := Vector3.ONE, solid := true, tilt := Vector3.ZERO) -> void:
	## Objet scanné (kit/props), rangé par pièce : chaque pièce est fondue en un à trois maillages par _bake.
	var b := Basis(Vector3.UP, yaw) * Basis.from_euler(tilt) * Basis.from_scale(sc)
	var room := "%d_%d" % [roundi(level_of(at.y + 0.3) * 10.0), int(at.x > 2.5) - int(at.x < -2.5)]
	if not _props.has(room):
		_props[room] = []
	_props[room].append([nom, FRAME * Transform3D(b, at), solid])
	if nom == "cadre_b":
		PROPS.portrait(self, FRAME * Transform3D(b, at), _portraits)
		_portraits += 1
	for f: Vector3 in PROPS.fires(nom, Transform3D(b, at)):
		shine(f + Vector3(0, 0.025, 0), Vector3(0.018, 0.05, 0.018), "ffd27a")

func _glowing() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("ffe6b0")
	return m

func stain(at: Vector3, size: Vector2, yaw := 0.0, forme := 0) -> void:
	var gore := load("res://hunt/gore.gd") as GDScript
	var mi: MeshInstance3D = gore.flat(size, gore.DARK, forme)
	mi.visibility_range_end = 26.0
	mi.transform = FRAME * Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(mi)
	_storeys.append([mi, {CELLAR: -1, 0.0: 0, FLOOR: 1}.get(level_of(at.y + 0.3), 2)])

func flame(at: Vector3, wide: float, high: float) -> void:
	if _flame_mat == null:
		_flame_mat = ShaderMaterial.new()
		_flame_mat.shader = preload("res://kit/fire.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.center_offset = Vector3(0, 0.5, 0)
	var mi := MeshInstance3D.new()
	mi.name = "Feu"
	mi.mesh = q
	mi.material_override = _flame_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 40.0
	mi.transform = FRAME * Transform3D(Basis.from_scale(Vector3(wide, high, wide)), at)
	add_child(mi)

func turned(at: Vector3, profile: Array, col: String, sx := 1.0, sz := 1.0, square := 2.0, fold := 0.0, seed_ := 0, tilt := Vector3.ZERO) -> void:
	## Forme tournée [[hauteur, rayon], ...] : baignoire, drap tombant, carcasse. `square` > 2 carre la section, `fold` plisse le bas.
	const N := 28
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := profile.size() - 1
	var point := func(i: int, j: int) -> Vector3:
		var a := TAU * (i % N) / float(N)
		var c := cos(a)
		var s := sin(a)
		var r: float = profile[j][1] / pow(pow(absf(c), square) + pow(absf(s), square), 1.0 / square)
		var low := 1.0 - float(j) / last
		r *= 1.0 + fold * low * (sin(a * 7.0 + seed_) * 0.6 + sin(a * 11.0 + seed_ * 2.3) * 0.4) + absf(fold) * 0.25 * sin(a * 2.0 + j * 1.3 + seed_)
		return Vector3(c * r * sx, profile[j][0], s * r * sz)
	for j in last:
		for i in N:
			for q in [[i, j], [i + 1, j + 1], [i, j + 1], [i, j], [i + 1, j], [i + 1, j + 1]]:
				st.set_uv(Vector2(q[0] / float(N) * 3.0, profile[q[1]][0] * 2.0))
				st.set_smooth_group(0)
				st.add_vertex(point.call(q[0], q[1]))
	st.index()
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col)
	m.roughness = 0.25 if fold == 0.0 else 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Forme"
	mi.mesh = st.commit()
	mi.material_override = m
	if col in ["b8b2a4", "b8b0a0", "a8a090", "b0a8a0", "c9c0a0"]:   # draps et linges
		var cloth := ShaderMaterial.new()
		cloth.shader = preload("res://kit/cloth.gdshader")
		cloth.set_shader_parameter("teinte", Color(col))
		mi.material_override = cloth
	mi.visibility_range_end = 30.0
	mi.transform = FRAME * Transform3D(Basis.from_euler(tilt), at)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_storeys.append([mi, {CELLAR: -1, 0.0: 0, FLOOR: 1}.get(level_of(at.y + 0.3), 2)])

func _furnish() -> void:
	const CLOTH = "6a2f35"
	const G := 0.12
	const U := FLOOR + 0.01
	const W := PI * 0.5      # dos au mur ouest, façade vers l'est
	const E := -PI * 0.5
	const BACK := PI         # façade vers -Z
	# --- Hall
	prop("horloge", Vector3(-2.2, G, 3.0), W)
	box(Vector3(0, 0.125, 0.2), Vector3(1.2, 0.01, 5.0), CLOTH)
	prop("cadre_b", Vector3(-2.37, 1.35, -1.6), W, Vector3.ONE * 1.15, false)
	prop("gueridon", Vector3(-2.18, G, -0.75), W, Vector3(1, 1.35, 1))
	prop("vase", Vector3(-2.18, G + 0.72, -0.75), 0.0, Vector3.ONE, false)
	prop("chaise_haute", Vector3(-2.07, G, -3.3), W, Vector3.ONE * 0.9)
	prop("lustre_lanternes", Vector3(-0.6, FLOOR - 0.2 - 0.88, -1.6), 0.0, Vector3.ONE, false)
	# --- Salle à manger
	prop("table_manger", Vector3(-5.2, G, 0.6), W, Vector3(1.2, 1, 1))
	for z in [-0.4, 0.6, 1.6]:
		for s in [-1.0, 1.0]:
			prop("chaise", Vector3(-5.2 + s * 0.97, G, z), E if s > 0 else W, Vector3.ONE, false)
			prop("assiette", Vector3(-5.2 + s * 0.46, G + 0.815, z), 0.0, Vector3.ONE * 1.2, false)
			prop("bol" if z == 0.6 else "tasse", Vector3(-5.2 + s * 0.3, G + 0.815, z + 0.22), z * 3.0, Vector3.ONE * (0.6 if z == 0.6 else 1.0), false)
	for z in [0.05, 1.2]:
		prop("chandelier" if z > 1.0 else "bougeoir_double", Vector3(-5.2, G + 0.815, z), W, Vector3.ONE * 0.8, false)
	prop("bouteille_a", Vector3(-5.35, G + 0.815, 0.75), 0.0, Vector3.ONE, false)
	prop("cruche", Vector3(-5.1, G + 0.815, 0.5), 0.8, Vector3.ONE, false)
	prop("vitrine", Vector3(-7.4, G, -0.3), W)
	for k in 5:
		prop(["assiette", "theiere", "vase", "assiette", "cruche"][k], Vector3(-7.32, G + 0.92, -1.0 + k * 0.34), W, Vector3.ONE, false)
	prop("cadre_b", Vector3(-6.0, 1.45, -2.9), 0.0, Vector3.ONE, false)
	prop("cadre_a", Vector3(-2.61, 1.6, 2.6), E, Vector3.ONE * 1.3, false)
	prop("sellette", Vector3(-7.2, G, 3.2), 0.4, Vector3.ONE, false)
	prop("vase", Vector3(-7.2, G + PROPS.size("sellette").y, 3.2), 0.4, Vector3.ONE, false)
	box(Vector3(-5.2, 0.125, 0.6), Vector3(3.0, 0.01, 4.4), "4a2a2e")
	prop("lustre", Vector3(-5.2, FLOOR - 1.0, 0.6), 0.0, Vector3.ONE, false)
	# --- Salon : cheminée de pierre, canapé, fauteuils, piano droit, tapis.
	for s in [-1.0, 1.0]:
		box(Vector3(7.5, 0.7, 0.5 + s * 0.88), Vector3(0.6, 1.4, 0.44), "5f5852", true)
	box(Vector3(7.62, 0.7, 0.5), Vector3(0.36, 1.4, 1.35), "141012", true)
	box(Vector3(7.5, 1.26, 0.5), Vector3(0.6, 0.28, 2.2), "5f5852")
	box(Vector3(7.58, 2.35, 0.5), Vector3(0.44, 1.7, 1.7), "5f5852")
	box(Vector3(7.4, 1.45, 0.5), Vector3(0.75, 0.1, 2.5), "3b2a24")
	box(Vector3(7.0, 0.15, 0.5), Vector3(0.5, 0.06, 1.9), "4a4642")
	for k in 4:
		box(Vector3(7.36, 0.24 + 0.09 * (k / 2), 0.36 + 0.24 * (k % 2)), Vector3(0.14, 0.12, 0.8), "2a1a12", false, Vector3(0, 1.2 + k * 0.5, 0.1 * k))
	for k in 5:
		flame(Vector3(7.34 - 0.03 * (k % 2), 0.2, 0.18 + k * 0.16), 0.42, 0.5 + 0.22 * absf(sin(k * 2.1)))
	prop("miroir", Vector3(7.33, 1.62, 0.5), E, Vector3(1.5, 1.35, 1), false)
	prop("pendule", Vector3(7.3, 1.5, 0.5), E, Vector3.ONE, false)
	for s in [-1.0, 1.0]:
		prop("bougeoir", Vector3(7.3, 1.5, 0.5 + s * 0.8), E, Vector3.ONE, false)
	prop("canape", Vector3(5.0, G, 0.5), W, Vector3(1.25, 1.12, 1.1))
	prop("gueridon", Vector3(5.95, G, 0.5), 0.0, Vector3.ONE, false)
	prop("theiere", Vector3(5.95, G + 0.54, 0.45), 0.6, Vector3.ONE, false)
	prop("tasse", Vector3(6.05, G + 0.54, 0.62), 0.0, Vector3.ONE, false)
	prop("fauteuil", Vector3(6.3, G, -1.75), 0.0)
	prop("fauteuil", Vector3(6.3, G, 2.75), BACK)
	box(Vector3(3.5, 0.68, -2.62), Vector3(1.5, 1.12, 0.42), "1c1416", true)
	box(Vector3(3.5, 0.78, -2.3), Vector3(1.5, 0.1, 0.32), "1c1416")
	box(Vector3(3.5, 1.26, -2.6), Vector3(1.58, 0.05, 0.5), "120c0d")
	for s in [-1.0, 1.0]:
		box(Vector3(3.5 + s * 0.71, 0.44, -2.2), Vector3(0.08, 0.64, 0.08), "1c1416")
	box(Vector3(3.5, 0.84, -2.26), Vector3(1.3, 0.025, 0.17), "e8e0c8")
	for k in 26:
		if k % 7 not in [2, 6]:
			box(Vector3(2.885 + k * 0.049, 0.862, -2.3), Vector3(0.022, 0.025, 0.1), "100c0c")
	prop("tabouret", Vector3(3.5, G, -1.75), 0.0, Vector3.ONE, false)
	for s in [-1.0, 1.0]:
		prop("bougeoir", Vector3(3.5 + s * 0.6, 1.285, -2.62), 0.0, Vector3.ONE, false)
	prop("buste", Vector3(3.5, 1.285, -2.62), 0.0, Vector3.ONE * 0.8, false)
	box(Vector3(5.2, 0.125, 0.5), Vector3(3.2, 0.01, 3.6), "3a4a48")
	prop("cadre_a", Vector3(2.61, 1.5, 0.5), W, Vector3(2.0, 1.9, 1), false)
	prop("tete_taureau", Vector3(5.2, 1.95, -2.9), 0.0, Vector3.ONE * 1.3, false)
	prop("sellette", Vector3(7.2, G, 3.2), 1.0, Vector3.ONE, false)
	prop("vase", Vector3(7.2, G + PROPS.size("sellette").y, 3.2), 1.0, Vector3.ONE, false)
	# --- Cuisine
	prop("poele", Vector3(-7.32, G, -6.4), W, Vector3(1.3, 1.1, 1.3))
	box(Vector3(-7.45, 2.1, -6.4), Vector3(0.16, 2.2, 0.16), "2a2628")
	prop("marmite", Vector3(-7.28, G + 0.93, -6.4), 0.3, Vector3.ONE, false)
	box(Vector3(-5.0, 0.45, -7.5), Vector3(4.2, 0.9, 0.6), "5a3d2a", true)
	box(Vector3(-5.0, 0.925, -7.5), Vector3(4.25, 0.05, 0.66), "8a7a68")
	turned(Vector3(-5.0, 0.8, -7.45), [[0.0, 0.0], [0.0, 0.2], [0.03, 0.26], [0.15, 0.29], [0.165, 0.31], [0.15, 0.32]], "c8c6bc", 1.25, 0.8, 4.0)
	for k in 7:
		prop(["bol", "cruche", "bouteille_b", "marmite", "assiette", "bouteille_c", "theiere"][k], Vector3([-6.7, -6.35, -6.0, -4.1, -3.75, -3.5, -3.3][k], 0.95, -7.55 + 0.08 * (k % 3)), k * 1.3, Vector3.ONE * [0.8, 1, 1, 0.8, 1.2, 1, 1][k], false)
	for x in [-6.6, -5.8, -4.2, -3.4]:
		box(Vector3(x, 1.75, -7.66), Vector3(0.7, 0.04, 0.24), "3b2a1f")
		for k in 3:
			prop(["tasse", "bouteille_a", "vase", "cruche", "bol"][(k + int(x * -3.0)) % 5], Vector3(x - 0.22 + k * 0.22, 1.77, -7.65), k * 2.0, Vector3.ONE * 0.75, false)
	prop("table_longue", Vector3(-4.8, G, -5.15), 0.0, Vector3(0.82, 1.33, 1.2))
	prop("panier", Vector3(-5.15, G + 0.735, -5.2), 0.4, Vector3.ONE, false)
	prop("bol", Vector3(-4.65, G + 0.735, -5.05), 0.0, Vector3.ONE, false)
	prop("tabouret", Vector3(-4.8, G, -4.35), 0.0, Vector3.ONE, false)
	prop("chaise", Vector3(-3.9, G, -5.95), 0.3, Vector3.ONE, false)
	for x in [-6.2, -5.7, -5.2]:
		prop("marmite", Vector3(x, 2.3, -6.2), x, Vector3.ONE * (0.7 + 0.12 * fposmod(x * 3.0, 2.0)), false)
		box(Vector3(x, 2.88, -6.2), Vector3(0.015, 0.68, 0.015), "2a2628")
	prop("tonneau_a", Vector3(-3.0, G, -7.3), 0.5, Vector3.ONE * 0.85)
	prop("seau", Vector3(-6.7, G, -3.5), 0.7, Vector3.ONE, false)
	prop("buffet", Vector3(-6.0, G, -3.4), BACK)
	prop("lanterne", Vector3(-6.2, G + 1.18, -3.45), 2.6, Vector3.ONE, false)
	# --- Bibliothèque
	for k in 3:
		var sz := -4.1 - k * 1.42
		prop("bibliotheque", Vector3(7.44, G, sz), E, Vector3(1, 1.15, 1))
		for row in 6:
			for c in 2:
				if (k * 5 + row * 3 + c) % 7 != 3:
					prop("livres", Vector3(7.4, G + [0.11, 0.39, 0.67, 0.96, 1.27, 1.66][row] * 1.15, sz - 0.3 + c * 0.6), E, Vector3(1.0, 0.92 + 0.12 * ((row + c) % 2), 1.0), false)
				else:
					prop("cheval_bronze" if row % 2 else "livre", Vector3(7.4, G + [0.11, 0.39, 0.67, 0.96, 1.27, 1.66][row] * 1.15, sz - 0.3 + c * 0.6), E, Vector3.ONE, false)
	prop("table_longue", Vector3(3.8, G, -7.25), 0.0, Vector3(0.85, 1.36, 1.15))
	prop("bougeoir", Vector3(3.3, G + 0.75, -7.35), 0.0, Vector3.ONE, false)
	prop("livres", Vector3(4.2, G + 0.75, -7.42), 0.1, Vector3(0.7, 1, 1), false)
	prop("livre", Vector3(3.75, G + 0.79, -7.2), 0.2, Vector3.ONE, false, Vector3(0, 0, PI * 0.5))
	prop("chaise", Vector3(3.8, G, -6.5), BACK, Vector3.ONE, false)
	prop("fauteuil", Vector3(6.2, G, -4.1), 0.0)
	prop("gueridon", Vector3(5.45, G, -4.0), 0.0, Vector3.ONE, false)
	prop("lampe_huile", Vector3(5.45, G + 0.54, -4.0), 0.0, Vector3.ONE, false)
	prop("banquette", Vector3(5.6, G, -7.28), 0.0)
	prop("cadre_b", Vector3(3.6, 1.4, -3.1), BACK, Vector3.ONE, false)
	# --- Chambre des parents
	prop("lit_gothique", Vector3(6.68, U, -2.0), E, Vector3(1.32, 1, 1))
	for z in [-3.35, -0.65]:
		prop("chevet", Vector3(7.5, U, z), E)
	prop("lampe_huile", Vector3(7.5, U + 0.7, -0.65), 0.0, Vector3.ONE, false)
	prop("livre", Vector3(7.45, U + 0.74, -3.35), 0.5, Vector3.ONE, false, Vector3(0, 0, PI * 0.5))
	prop("armoire_gothique", Vector3(3.12, U, 0.0), W)
	prop("commode_gothique", Vector3(3.5, U, 3.42), BACK)
	prop("tabouret", Vector3(3.5, U, 2.62), 0.0, Vector3.ONE, false)
	prop("miroir", Vector3(5.6, FLOOR + 1.25, -4.4), 0.0, Vector3.ONE * 1.2, false)
	prop("fauteuil", Vector3(3.1, U, -1.95), W)
	box(Vector3(5.0, FLOOR + 0.025, -0.2), Vector3(2.6, 0.01, 3.0), "4a2a26")
	# --- Chambre des cadets (adultes)
	for z in [2.75, -2.2]:
		prop("lit_gothique", Vector3(-6.68, U, z), W, Vector3(0.72, 1, 1))
	prop("chevet", Vector3(-7.5, U, 1.75), W)
	prop("bougeoir_double", Vector3(-7.5, U + 0.7, 1.75), W, Vector3.ONE, false)
	prop("malle", Vector3(-3.35, U, -2.6), 0.0)
	prop("buffet", Vector3(-4.75, U, -2.6), 0.0)
	prop("pendule", Vector3(-4.75, U + 1.18, -2.6), 0.0, Vector3.ONE, false)
	prop("gueridon", Vector3(-5.2, U, 0.2), 0.0, Vector3(1.2, 1.3, 1.2), false)
	for k in 9:
		box(Vector3(-5.38 + 0.09 * (k % 5), U + 0.703, 0.12 + 0.13 * (k / 5)), Vector3(0.06, 0.003, 0.09), "e8e0c8" if k % 3 else "8a2a2a", false, Vector3(0, 0.06 * (k % 3), 0))
	prop("valise_a", Vector3(-7.5, U, 0.3), W, Vector3.ONE, false)
	box(Vector3(-4.9, FLOOR + 0.025, 0.6), Vector3(2.2, 0.01, 2.2), "4a5a6a")
	# --- Chambre d'Odile, la grand-mère
	prop("lit_gothique", Vector3(-6.68, U, -7.0), W, Vector3(0.72, 1, 1))
	prop("fauteuil_bascule", Vector3(-6.6, U, -4.4), W, Vector3.ONE, false)
	prop("chevet", Vector3(-7.5, U, -6.1), W)
	prop("bougeoir", Vector3(-7.5, U + 0.7, -6.1), 0.0, Vector3.ONE, false)
	prop("rouet", Vector3(-4.6, U, -3.75), 2.4)
	prop("cadre_b", Vector3(-7.7, FLOOR + 1.3, -3.7), W, Vector3.ONE * 0.8, false)
	box(Vector3(-3.6, FLOOR + 1.8, -7.73), Vector3(0.06, 0.7, 0.04), "2a1f1c")
	box(Vector3(-3.6, FLOOR + 1.95, -7.73), Vector3(0.4, 0.06, 0.04), "2a1f1c")
	# --- Salle de bains : baignoire d'émail à pieds, lavabo, miroir.
	turned(Vector3(6.8, U + 0.12, -6.4), [[0.06, 0.0], [0.06, 0.24], [0.12, 0.31], [0.46, 0.38], [0.5, 0.4], [0.49, 0.43], [0.44, 0.415], [0.1, 0.34], [0.0, 0.25], [0.0, 0.0]], "d8d6cc", 2.0, 1.0, 2.6)
	turned(Vector3(6.8, U + 0.48, -6.4), [[0.0, 0.372], [0.001, 0.0]], "2c3a38", 2.0, 1.0, 2.6)
	_solid(FRAME * Transform3D(Basis.IDENTITY, Vector3(6.8, U + 0.32, -6.4)), Vector3(1.7, 0.62, 0.84))
	for sx in [-0.58, 0.58]:
		for sz in [-0.24, 0.24]:
			turned(Vector3(6.8 + sx, U, -6.4 + sz), [[0.0, 0.0], [0.0, 0.045], [0.05, 0.05], [0.09, 0.03], [0.16, 0.05]], "8a6a3a")
	turned(Vector3(4.0, U + 0.66, -7.5), [[0.08, 0.0], [0.08, 0.12], [0.2, 0.22], [0.22, 0.25], [0.19, 0.26], [0.0, 0.1], [-0.6, 0.07], [-0.66, 0.13]], "d8d6cc", 1.15, 0.9, 2.4)
	prop("miroir", Vector3(4.0, FLOOR + 1.25, -7.74), 0.0, Vector3.ONE, false)
	turned(Vector3(5.2, FLOOR + 0.85, -7.7), [[0.0, 0.2], [0.35, 0.18], [0.7, 0.19], [0.72, 0.0]], "c9c0a0", 1.1, 0.16, 3.0, 0.12, 3)
	prop("tabouret", Vector3(5.6, U, -7.3), 0.0, Vector3.ONE, false)
	# --- Couloir de l'étage
	box(Vector3(-0.6, FLOOR + 0.025, -2.0), Vector3(1.0, 0.01, 9.0), CLOTH)
	for z in [2.35, -1.3, -3.0]:
		prop("cadre_b" if z > -2.0 else "cadre_b", Vector3(-2.37, FLOOR + 1.35, z), W, Vector3.ONE, false)
	prop("gueridon", Vector3(-2.18, U, -2.2), W, Vector3(1, 1.35, 1))
	prop("bougeoir_double", Vector3(-2.18, U + 0.72, -2.2), W, Vector3.ONE, false)
	prop("lustre_lanternes", Vector3(0, TOP - 0.88, -1.0), 0.0, Vector3.ONE, false)

func _lights() -> void:
	for spec in [[Vector3(5.6, 2.2, 0.5), 6.5], [Vector3(-5.2, 2.5, 0.6), 6.0], [Vector3(0, TOP - 0.9, -1.0), 8.0]]:
		var l := OmniLight3D.new()
		l.transform = FRAME * Transform3D(Basis.IDENTITY, spec[0])
		l.light_color = Color("ffb867")
		l.light_energy = 1.3
		l.omni_range = spec[1]
		l.distance_fade_enabled = true
		l.distance_fade_begin = 28
		l.distance_fade_length = 10
		add_child(l)
		lights.append(l)
	_fire = lights[0]
	# Petites lampes des autres pièces, allumées seulement au même étage que la caméra et tout près (4 au plus à la fois).
	for spec in [[Vector3(-5.0, 1.9, -5.6), 5.2, 0.9], [Vector3(5.2, 1.6, -5.6), 5.2, 0.9], [Vector3(-0.6, 2.3, -1.6), 5.0, 0.8],
			[Vector3(5.6, FLOOR + 1.7, -0.6), 5.6, 0.8], [Vector3(-6.0, FLOOR + 1.6, 1.4), 5.2, 0.75], [Vector3(-6.0, FLOOR + 1.6, -5.6), 4.6, 0.75], [Vector3(4.8, FLOOR + 1.9, -6.4), 4.2, 0.7]]:
		var l := OmniLight3D.new()
		l.transform = FRAME * Transform3D(Basis.IDENTITY, spec[0])
		l.light_color = Color("ffb067")
		l.light_energy = spec[2]
		l.omni_range = spec[1]
		l.distance_fade_enabled = true
		l.distance_fade_begin = 6.5
		l.distance_fade_length = 3.0
		l.visible = false
		add_child(l)
		_small.append(l)
	cellar_light = OmniLight3D.new()
	cellar_light.transform = FRAME * Transform3D(Basis.IDENTITY, Vector3(0.0, -1.0, -5.4))
	cellar_light.light_color = Color("ffd59a")
	cellar_light.light_energy = 1.1
	cellar_light.omni_range = 7.5
	cellar_light.visible = false
	add_child(cellar_light)
	attic_light = OmniLight3D.new()
	attic_light.transform = FRAME * Transform3D(Basis.IDENTITY, Vector3(-5.6, ATTIC + 1.0, -1.0))
	attic_light.light_color = Color("ffae5a")
	attic_light.light_energy = 1.5
	attic_light.omni_range = 9.5
	attic_light.visible = false
	add_child(attic_light)

func _bake() -> void:
	var amber := StandardMaterial3D.new()
	amber.vertex_color_use_as_albedo = true
	amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.85, 0.9, 1.0, 0.2)
	glass.roughness = 0.08
	glass.metallic_specular = 0.9
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var skin := preload("res://kit/surface.gd")
	for spec in [[_boxes, skin.material(0, false), "Bâti"], [_shine, amber, "Flammes"], [_glass, glass, "Vitres"]]:
		var list: Array = spec[0]
		var mm := MultiMesh.new()
		mm.mesh = BoxMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var built: bool = spec[2] == "Bâti"
		mm.use_custom_data = built
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
			if built:
				mm.set_instance_custom_data(i, skin.custom("box", list[i][1], list[i][0].basis, true))
		var inst := MultiMeshInstance3D.new()
		inst.name = spec[2]
		inst.multimesh = mm
		inst.material_override = spec[1]
		if not built:
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
	for room: String in _props:
		_pieces += _props[room].size()
		var storey: int = {-28: -1, 0: 0, 34: 1}.get(int(room.split("_")[0]), 2)
		for mi in PROPS.fuse(self, _props[room], true, 34.0):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # à l'abri du toit : aucune ombre du soleil
			_storeys.append([mi, storey])
	_props.clear()
	_boxes.clear()
	_shine.clear()
	_glass.clear()

func set_lit(on: bool) -> void:
	lit = on
	_light_levels()
	glow.visible = on

static func level_of(y: float) -> float:
	## Sol de l'étage où se trouve un point (cave, rez-de-chaussée, étage, grenier).
	if y < -1.0:
		return CELLAR
	if y < FLOOR - 0.5:
		return 0.0
	if y < ATTIC - 0.5:
		return FLOOR
	return ATTIC

func _light_levels() -> void:
	## Les lumières ne traversent pas les dalles (pas d'ombres portées) : on n'allume que l'étage de la caméra.
	for l in lights:
		l.visible = lit and level != "cave" and level != "grenier"
	if cellar_light:
		cellar_light.visible = level == "cave"
		attic_light.visible = level == "grenier"

func box_count() -> int:
	var n := _pieces
	for c in get_children():
		if c is MultiMeshInstance3D:
			n += c.multimesh.instance_count
	return n

# --- Les habitants -----------------------------------------------------------------

static func inside_local(l: Vector3) -> bool:
	return absf(l.x) < 7.9 and l.z < 3.95 and l.z > -7.95

func _process(dt: float) -> void:
	_t += dt
	var cam := get_viewport().get_camera_3d()
	var now := ""
	if cam:
		var l := FRAME.affine_inverse() * cam.global_position
		if inside_local(l):
			now = "cave" if l.y < 0.05 else ("grenier" if l.y > TOP + 0.15 else "maison")
	var here := 9
	if now != "":
		var y: float = (FRAME.affine_inverse() * cam.global_position).y
		here = -1 if y < 0.05 else (0 if y < FLOOR + 0.3 else (1 if y < ATTIC + 0.3 else 2))
		if absf((FRAME.affine_inverse() * cam.global_position).x) < 3.2:
			here = 8   # hall, paliers, escaliers : on voit d'un étage à l'autre
	if here != _here:
		_here = here
		for s in _storeys:
			s[0].visible = here == 8 or s[1] == here or (here == 9 and s[1] in [0, 1])
	for k in _small.size():
		var sp: Vector3 = _small[k].global_position
		_small[k].visible = lit and now == "maison" and cam.global_position.distance_to(sp) < 9.5 and absf(cam.global_position.y - sp.y) < 2.4
	if now != level:
		level = now
		_light_levels()
	for l in lights:
		l.light_energy = 1.3 * dim
	if _fire and _fire.visible:
		_fire.light_energy = (1.25 + 0.18 * sin(_t * 9.1) + 0.12 * sin(_t * 23.7)) * dim
	# L'ampoule de la cave grésille et se coupe par instants ; la bougie du grenier vacille.
	if cellar_light and cellar_light.visible:
		var cut := sin(_t * 1.7) * sin(_t * 0.31 + 1.0) > 0.82
		cellar_light.light_energy = 0.05 if cut and fmod(_t, 0.18) < 0.11 else 1.0 + 0.1 * sin(_t * 47.0)
	if attic_light and attic_light.visible:
		attic_light.light_energy = 0.7 + 0.15 * sin(_t * 7.3) + 0.1 * sin(_t * 17.9)

func _world_yaw(ly: float) -> float:
	return PI + ly

func _nearest(lp: Vector3) -> String:
	var best := ""
	var bd := INF
	for k in NODES:
		var n: Vector3 = NODES[k]
		if absf(n.y - lp.y) > 1.0:
			continue
		var d := Vector2(n.x - lp.x, n.z - lp.z).length()
		if d < bd:
			bd = d
			best = k
	return best

func route(from: String, to: String) -> Array:
	## Plus court chemin (Dijkstra) entre deux nœuds du plan.
	var dist := {from: 0.0}
	var prev := {}
	var open := [from]
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if dist[open[i]] < dist[open[best]]:
				best = i
		var u: String = open[best]
		open.remove_at(best)
		if u == to:
			break
		for v in _adj.get(u, []):
			var nd: float = dist[u] + (NODES[u] as Vector3).distance_to(NODES[v])
			if not dist.has(v) or nd < dist[v]:
				dist[v] = nd
				prev[v] = u
				if not v in open:
					open.append(v)
	if not dist.has(to):
		return []
	var path := [to]
	while path[0] != from:
		path.push_front(prev[path[0]])
	return path

func _go(r: Dictionary, spot: String, speed := WALK) -> void:
	var s: Array = SPOTS[spot]
	var lp: Vector3 = r["lp"]
	var start := _nearest(lp)
	var names := route(start, s[3])
	var pts := []
	for n in names:
		pts.append(NODES[n])
	# Inutile de revenir au premier nœud s'il est derrière soi.
	if pts.size() > 1 and lp.distance_to(pts[1]) < (NODES[start] as Vector3).distance_to(pts[1]):
		pts.remove_at(0)
	pts.append(s[0])
	r["path"] = pts
	r["act"] = spot
	r["speed"] = speed
	r["wait"] = 0.0

func _pick(r: Dictionary) -> String:
	var k: int = r["slot"]
	var c := fposmod(village.air.clock if village and village.air else 0.0, 240.0)
	var ph: String = village.phase() if village else "evening"
	if ph == "evening" and c >= 12.0 and c < 24.0:
		return "diner_%d" % k
	var pool: Array = NIGHT if ph == "night" else POOLS[k]
	var taken := []
	for o in village.residents if village else []:
		if o.has("manor") and o != r and o["state"] != "dead":
			taken.append(o.get("act", ""))
	var choice: String = pool[_rng.randi() % pool.size()]
	for i in 6:
		if choice != r.get("act", "") and not choice in taken:
			break
		choice = pool[_rng.randi() % pool.size()]
	return choice

func spawn(r: Dictionary) -> void:
	## Pose l'habitant directement à une activité (début de partie, nouvelle chasse).
	var spot := _pick(r)
	var s: Array = SPOTS[spot]
	r["lp"] = s[0]
	r["ly"] = float(s[1])
	r["act"] = spot
	r["path"] = []
	r["sit"] = 1.0 if s[2] == "sit" else 0.0
	r["wait"] = _rng.randf_range(4.0, 18.0)
	r["speed"] = WALK
	_apply(r)

func place(r: Dictionary) -> void:
	## Appelé par village._place à chaque changement d'état.
	match r["state"]:
		"dead":
			return
		"sleep":
			var b: Array = BEDS[r["slot"]]
			var m: Node3D = r["model"]
			m.sitting = 0.0
			m.pose = "sleep"
			m.transform = FRAME * Transform3D(Basis(Vector3.UP, b[1]), Vector3(b[0].x, b[2] + 0.02, b[0].z))
			r["lp"] = _bedside(r["slot"])
			r["ly"] = float(b[1])
			r["act"] = "lit"
			r["path"] = []
			r["sit"] = 0.0
			r["yaw"] = _world_yaw(b[1])
		"alert":
			if r.get("lp") == null:
				spawn(r)
			var h: Array = HIDE[r["slot"]]
			_go(r, h[0], RUN)
			r["wait"] = 9999.0
		_:
			if r.get("lp") == null:
				spawn(r)
			elif r.get("act", "") == "lit":
				r["lp"] = _bedside(r["slot"])
				_go(r, _pick(r))
			elif r.get("speed", WALK) == RUN and HIDE.any(func(h): return h[0] == r.get("act", "")):
				_go(r, _pick(r))

## Côté libre de chaque lit (vers l'intérieur de la pièce), pour se lever et se coucher.
const BEDSIDE := [-0.8, 0.8, -0.8, 0.8, 0.8, 0.8]

func _bedside(k: int) -> Vector3:
	var b: Array = BEDS[k]
	return Vector3(b[0].x, b[0].y, b[0].z + BEDSIDE[k]) + Basis(Vector3.UP, b[1]) * Vector3(0, 0, -0.6)

func investigate(r: Dictionary, at: Vector3) -> void:
	## Un bruit dans la maison : on va voir, par l'escalier s'il le faut, puis on reprend ce qu'on faisait.
	var l := FRAME.affine_inverse() * at
	if not inside_local(l) or r.get("lp") == null or r["state"] != "home":
		return
	var y := level_of(l.y)
	var probe := Vector3(clampf(l.x, -7.2, 7.2), y, clampf(l.z, -7.3, 3.4))
	var hub := _nearest(probe)
	if hub == "":
		return
	var names := route(_nearest(r["lp"]), hub)
	if names.is_empty():
		return
	var pts := []
	for n in names:
		pts.append(NODES[n])
	pts.append(probe)
	r["probe"] = [probe, r["ly"], "stand", hub, "cherche d'où vient le bruit"]
	r["path"] = pts
	r["act"] = "enquete"
	r["speed"] = WALK * 1.4
	r["wait"] = 0.0

func _spot(r: Dictionary) -> Array:
	if r.get("act", "") == "enquete" and r.has("probe"):
		return r["probe"]
	return SPOTS.get(r.get("act", ""), [Vector3.ZERO, 0.0, "stand", "", "attend"])

func look(r: Dictionary, world_yaw: float) -> void:
	## Un bruit : l'habitant se tourne et s'arrête un instant.
	r["ly"] = world_yaw - PI
	if r.get("path", []).is_empty():
		r["wait"] = maxf(r.get("wait", 0.0), 3.0)
	_apply(r)

func dinner_time() -> bool:
	var c := fposmod(village.air.clock if village and village.air else 0.0, 240.0)
	return village != null and village.phase() == "evening" and c >= 12.0 and c < 24.0

func tick(r: Dictionary, dt: float) -> void:
	if r["state"] in ["dead", "sleep", "cower"] or r.get("lp") == null:
		return
	# L'heure du dîner : chacun laisse ce qu'il fait et descend à table.
	if r["state"] == "home" and dinner_time() and not str(r["act"]).begins_with("diner"):
		_go(r, "diner_%d" % r["slot"])
	var path: Array = r["path"]
	var want_sit := 0.0
	if path.is_empty():
		var s: Array = _spot(r)
		if s[2] == "sit":
			want_sit = 1.0
		r["wait"] -= dt
		# Les personnes debout se tournent parfois vers un proche de la même pièce.
		if want_sit == 0.0 and _rng.randf() < dt * 0.12:
			for o in village.residents:
				if o != r and o.has("manor") and o["state"] != "dead" and o.get("lp") != null and (o["lp"] as Vector3).distance_to(r["lp"]) < 3.2:
					var to: Vector3 = o["lp"] - r["lp"]
					r["ly"] = atan2(-to.x, -to.z)
					break
		if r["wait"] <= 0.0 and r["state"] != "alert":
			_go(r, _pick(r))
			path = r["path"]
	if not path.is_empty():
		if r["sit"] > 0.01:
			r["sit"] = move_toward(r["sit"], 0.0, dt * 2.5)
		else:
			var lp: Vector3 = r["lp"]
			var target: Vector3 = path[0]
			var d := target - lp
			var step: float = r["speed"] * dt
			if d.length() <= step:
				r["lp"] = target
				path.pop_front()
				if path.is_empty():
					var s: Array = _spot(r)
					r["ly"] = float(s[1])
					var sit_spot: bool = s[2] == "sit"
					r["wait"] = _rng.randf_range(14.0, 30.0) if sit_spot else _rng.randf_range(7.0, 18.0)
			else:
				r["lp"] = lp + d / d.length() * step
				var flat := Vector2(d.x, d.z)
				if flat.length() > 0.01:
					r["ly"] = lerp_angle(r["ly"], atan2(-d.x, -d.z), 1.0 - exp(-10.0 * dt))
	else:
		r["sit"] = move_toward(r["sit"], want_sit, dt * 2.0)
	_apply(r)

static func ground(l: Vector3) -> float:
	## Épaisseur du plancher : 12 cm au rez-de-chaussée, à fleur ailleurs.
	return 0.12 if l.y >= 0.0 and l.y < 0.12 and inside_local(l) else 0.0

func _apply(r: Dictionary) -> void:
	var m: Node3D = r["model"]
	var lp: Vector3 = r["lp"]
	m.sitting = r.get("sit", 0.0)
	var seat: Array = SEATS.get(r.get("act", ""), [0.0, 0.0])
	var turn := Basis(Vector3.UP, r["ly"])
	m.transform = FRAME * Transform3D(turn, lp + Vector3(0, ground(lp), 0) + turn * Vector3(0, seat[0], seat[1]) * m.sitting)
	if m.pose != "auto":
		m.pose = "auto"
	var act: String = ACTS.get(r.get("act", ""), "") if r.get("path", []).is_empty() else ""
	if m.act != act:
		m.act = act
	r["pos"] = FRAME * lp
	r["yaw"] = _world_yaw(r["ly"])

func corpse(r: Dictionary, in_bed: bool) -> Array:
	## [position, cap] du corps pour village._lay_dead (au sol de l'étage où il était, ou sur son lit).
	if in_bed:
		var b: Array = BEDS[r["slot"]]
		return [FRAME * Vector3(b[0].x, b[2] + 0.01, b[0].z), _world_yaw(b[1])]
	var lp: Vector3 = r["lp"] if r.get("lp") != null else Vector3.ZERO
	return [FRAME * lp, -1.0]

func doing(r: Dictionary) -> String:
	if r["state"] == "sleep":
		return "dort"
	if not r.get("path", []).is_empty():
		return "marche"
	return _spot(r)[4]
