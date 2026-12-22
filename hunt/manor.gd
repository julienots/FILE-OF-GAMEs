extends Node3D
## Le manoir des Verne (Claude Inter, demande de Julien du 2026-12-06) : grande maison à étage au bout
## de la grand-rue, six habitants qui vivent dedans (repas, feu, piano, lecture, jeux, toilette, sommeil).
## Ce nœud construit le bâtiment et fait marcher ses habitants ; hunt/village.gd garde la perception,
## la peur, les portes, les mises à mort et la sauvegarde, comme pour les autres maisons (maison 16).
##
## Repère local : façade et porte d'entrée en z = +4 (comme les maisons), fond en z = -8, x de -8 à 8.
## Rez-de-chaussée y = 0, étage y = FLOOR. Les modèles regardent vers -Z (cap 0).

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
	"lire": [Vector3(6.3, 0, -4.1), PI, "sit", "library", "lit"],
	"bureau": [Vector3(3.8, 0, -6.55), 0.0, "sit", "library", "écrit une lettre"],
	"rayons": [Vector3(7.05, 0, -5.8), -PI * 0.5, "stand", "library", "cherche un livre"],
	"horloge": [Vector3(-1.55, 0, 3.0), PI * 0.5, "stand", "hall", "remonte l'horloge"],
	"porte": [Vector3(0, 0, 3.35), PI, "stand", "entree", "vérifie la porte"],
	"jouer": [Vector3(-4.6, FLOOR, 0.4), -PI * 0.5, "stand", "enfants", "feuillette un vieux livre"],
	"jouer2": [Vector3(-5.6, FLOOR, -0.9), 0.4, "stand", "enfants", "caresse le vieux cheval de bois"],
	"fenetre_enfants": [Vector3(-5.0, FLOOR, 3.35), PI, "stand", "enfants", "guette derrière la vitre"],
	"coiffeuse": [Vector3(3.6, FLOOR, 3.0), PI, "sit", "maitre_mid", "se coiffe"],
	"armoire": [Vector3(3.3, FLOOR, 0.0), PI * 0.5, "stand", "maitre_mid", "range le linge"],
	"fenetre_maitre": [Vector3(7.3, FLOOR, 1.5), -PI * 0.5, "stand", "maitre_mid", "guette la forêt"],
	"lavabo": [Vector3(4.0, FLOOR, -7.15), 0.0, "stand", "bain", "se lave le visage"],
	"baignoire": [Vector3(5.6, FLOOR, -5.2), -PI * 0.5, "stand", "bain", "fait couler un bain"],
	"bascule": [Vector3(-6.6, FLOOR, -4.4), PI * 0.5, "sit", "grandmere", "se balance en fredonnant"],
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
## Lit de chaque habitant : [pieds, cap de la tête, hauteur du matelas].
const BEDS := [
	[Vector3(6.05, FLOOR, -2.45), -PI * 0.5, FLOOR + 0.62],
	[Vector3(6.05, FLOOR, -1.55), -PI * 0.5, FLOOR + 0.62],
	[Vector3(-6.15, FLOOR, 2.7), PI * 0.5, FLOOR + 0.55],
	[Vector3(-6.15, FLOOR, -1.6), PI * 0.5, FLOOR + 0.55],
	[Vector3(-6.15, FLOOR, -7.0), PI * 0.5, FLOOR + 0.55],
	[Vector3(5.6, 0, -7.3), -PI * 0.5, 0.5],
]
## Où chacun court se cacher quand il a vu la créature.
## Les enfants se terrent au grenier et à la cave : des cachettes qui deviennent des pièges.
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

var _warm_mat: StandardMaterial3D
func _warm() -> StandardMaterial3D:
	if _warm_mat == null:
		_warm_mat = StandardMaterial3D.new()
		_warm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_warm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_warm_mat.albedo_color = Color(1.0, 0.74, 0.40, 0.66)
		_warm_mat.disable_fog = true
		_warm_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		_warm_mat.distance_fade_min_distance = 3.5
		_warm_mat.distance_fade_max_distance = 9.0
		_warm_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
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
	wall(true, -4.5, 2.575, 7.75, FLOOR, TOP, 0.15, "6b4f5f")
	# Papiers peints : un ton par pièce, en panneaux posés contre les murs.
	_paper(Vector3(-5.25, 0, 0.5), 5.2, 6.7, 0.0, "5c3b3b")
	_paper(Vector3(5.25, 0, 0.5), 5.2, 6.7, 0.0, "3f4f4a")
	_paper(Vector3(-5.25, 0, -5.5), 5.2, 4.7, 0.0, "8a8070")
	_paper(Vector3(5.25, 0, -5.5), 5.2, 4.7, 0.0, "4a3a2c")
	_paper(Vector3(-5.25, 0, 0.5), 5.2, 6.7, FLOOR, "6d7a8a")
	_paper(Vector3(5.25, 0, -0.25), 5.2, 8.2, FLOOR, "6b4f5f")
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
		box(Vector3(4.4 + k * 0.85, 1.0 + CELLAR, -7.55), Vector3(0.75, 2.0, 0.35), "3b2a1f", true)
		for row in 5:
			for c in 3:
				box(Vector3(4.17 + k * 0.85 + c * 0.23, CELLAR + 0.3 + row * 0.38, -7.42), Vector3(0.09, 0.09, 0.12), ["1e2a1c", "3a1418", "1e2a1c"][(c + row + k) % 3])
	for b in [Vector3(7.1, 0, -4.0), Vector3(7.1, 0, -5.1), Vector3(6.2, 0, -3.5)]:
		box(b + Vector3(0, CELLAR + 0.5, 0), Vector3(0.8, 1.0, 0.8), "5a3d2a", true)
		for hy in [0.18, 0.82]:
			box(b + Vector3(0, CELLAR + hy, 0), Vector3(0.84, 0.05, 0.84), "2a2628")
	# Établi, couteaux, scie (contre le mur de devant).
	box(Vector3(4.6, CELLAR + 0.45, -3.15), Vector3(1.8, 0.9, 0.5), "4a3626", true)
	for k in 4:
		box(Vector3(4.0 + k * 0.4, CELLAR + 1.5, -2.98), Vector3(0.05, 0.35, 0.02), "9aa0a0")
	box(Vector3(5.1, CELLAR + 0.92, -3.15), Vector3(0.5, 0.02, 0.3), "5a1418")
	# Poêle et tas de charbon (ouest).
	box(Vector3(-7.3, CELLAR + 0.6, -4.2), Vector3(0.8, 1.2, 0.9), "1c1a1c", true)
	box(Vector3(-7.3, CELLAR + 2.0, -4.2), Vector3(0.25, 1.6, 0.25), "2a2628")
	shine(Vector3(-6.88, CELLAR + 0.45, -4.2), Vector3(0.03, 0.25, 0.45), "ff5a1a")
	box(Vector3(-7.0, CELLAR + 0.25, -6.6), Vector3(1.4, 0.5, 1.6), "141214", true, Vector3(0, 0.3, 0))
	box(Vector3(-6.6, CELLAR + 0.2, -5.6), Vector3(0.12, 0.05, 0.9), "6a5a4a", false, Vector3(0.4, 0.2, 0))
	# Étagères de conserves.
	for row in 4:
		box(Vector3(-3.4, CELLAR + 0.4 + row * 0.5, -7.6), Vector3(2.2, 0.04, 0.3), "3b2a1f")
		for c in 7:
			box(Vector3(-4.3 + c * 0.3, CELLAR + 0.52 + row * 0.5, -7.6), Vector3(0.14, 0.2, 0.14), ["7a3a2a", "8a7a3a", "4a6a3a", "6a1418"][(c + row) % 4])
	# Ce que la famille cache : crochets à viande, chaînes, une cage, un billot taché.
	for k in 3:
		var hx := -1.0 + k * 1.1
		box(Vector3(hx, -0.75, -4.0), Vector3(0.03, 0.7, 0.03), "4a4a50")
		box(Vector3(hx, -1.2, -4.0), Vector3(0.12, 0.2, 0.03), "6a6a70")
	box(Vector3(0.1, -1.95, -4.0), Vector3(0.45, 1.25, 0.3), "6a2a2a")
	box(Vector3(0.1, -1.35, -4.0), Vector3(0.5, 0.25, 0.34), "8a4a44")
	box(Vector3(0.1, -2.62, -4.0), Vector3(0.6, 0.02, 0.6), "3a0a0e")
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
	box(Vector3(1.6, CELLAR + 0.4, -5.7), Vector3(0.7, 0.8, 0.7), "4a3020", true)
	box(Vector3(1.6, CELLAR + 0.81, -5.7), Vector3(0.72, 0.02, 0.72), "4a0a10")
	box(Vector3(1.75, CELLAR + 0.86, -5.6), Vector3(0.04, 0.04, 0.4), "9aa0a0", false, Vector3(0, 0.5, 0))
	for st in [Vector3(1.0, 0, -4.6), Vector3(2.3, 0, -5.9), Vector3(0.4, 0, -6.0), Vector3(-0.8, 0, -5.0)]:
		box(st + Vector3(0, CELLAR + 0.012, 0), Vector3(0.9, 0.01, 0.6), "3a0a0e", false, Vector3(0, st.x, 0))
	# Ampoule nue au bout de son fil.
	box(Vector3(0.0, -0.55, -5.4), Vector3(0.01, 0.5, 0.01), "1a1618")
	shine(Vector3(0.0, -0.85, -5.4), Vector3(0.08, 0.1, 0.08), "ffe0a0")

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
		box(m[0] + Vector3(0, ATTIC + 0.3, 0), Vector3(0.7, 0.6, 1.1), m[1], true)
		box(m[0] + Vector3(0, ATTIC + 0.62, 0), Vector3(0.72, 0.05, 1.12), "2a1f1c")
	# Meubles sous des draps blancs : on dirait des silhouettes.
	for d in [[Vector3(5.6, 0, -0.6), Vector3(0.9, 1.6, 0.7)], [Vector3(6.0, 0, 2.1), Vector3(1.4, 0.9, 0.8)], [Vector3(-3.4, 0, -4.8), Vector3(0.7, 1.75, 0.6)]]:
		box(d[0] + Vector3(0, ATTIC + d[1].y * 0.5, 0), d[1], "c8c2b4", true)
		box(d[0] + Vector3(0, ATTIC + d[1].y + 0.05, 0), d[1] * Vector3(0.6, 0.0, 0.6) + Vector3(0, 0.1, 0), "c8c2b4")
	# Mannequin de couture, berceau, cheval à bascule, poupée.
	box(Vector3(-1.0, ATTIC + 0.6, 1.8), Vector3(0.05, 1.2, 0.05), "2a1f1c")
	box(Vector3(-1.0, ATTIC + 1.35, 1.8), Vector3(0.42, 0.55, 0.28), "8a7a6a")
	box(Vector3(-1.0, ATTIC + 1.7, 1.8), Vector3(0.12, 0.14, 0.12), "6a5a4a")
	box(Vector3(3.6, ATTIC + 0.35, 1.6), Vector3(0.9, 0.4, 0.5), "6a5040", true)
	box(Vector3(3.6, ATTIC + 0.1, 1.6), Vector3(1.0, 0.05, 0.15), "4a3020", false, Vector3(0.3, 0, 0))
	box(Vector3(-2.2, ATTIC + 0.05, 1.3), Vector3(0.5, 0.06, 0.4), "6a4a3a")
	box(Vector3(-2.2, ATTIC + 0.25, 1.4), Vector3(0.14, 0.3, 0.08), "d8c8b8")
	box(Vector3(-2.2, ATTIC + 0.45, 1.4), Vector3(0.12, 0.12, 0.1), "e8d8c8")
	shine(Vector3(-2.17, ATTIC + 0.46, 1.36), Vector3(0.02, 0.02, 0.02), "201010")
	box(Vector3(2.2, ATTIC + 0.4, 0.4), Vector3(0.18, 0.5, 0.9), "9a6a3a")
	box(Vector3(2.2, ATTIC + 0.1, 0.4), Vector3(0.1, 0.06, 1.1), "5a3a2a", false, Vector3(0.12, 0, 0))
	# Corde à linge tendue entre deux poinçons, draps qui pendent.
	box(Vector3(1.5, ATTIC + 1.9, -2.0), Vector3(3.0, 0.02, 0.02), "8a8070")
	for k in 3:
		box(Vector3(0.5 + k * 0.9, ATTIC + 1.35, -2.0), Vector3(0.6, 1.1, 0.02), ["d8d0c0", "c0b8a8", "d0c8c0"][k])
	# Vieux portrait retourné contre le mur, et la corde nouée qui pend de l'entrait.
	box(Vector3(-7.6, ATTIC + 0.6, -5.0), Vector3(0.05, 1.0, 0.8), "3b2a1f", false, Vector3(0, 0, 0.15))
	box(Vector3(0.0, TOP + EAVE + 1.0, -1.0), Vector3(0.04, 1.2, 0.04), "8a7a5a")
	box(Vector3(0.0, TOP + EAVE + 0.33, -1.0), Vector3(0.22, 0.22, 0.04), "8a7a5a")
	box(Vector3(0.0, ATTIC + 0.25, -1.0), Vector3(0.4, 0.5, 0.4), "3b2a1f", false, Vector3(0.6, 0, 1.2))
	# Poussière et toiles.
	for k in 6:
		box(Vector3(-6.5 + k * 2.4, ATTIC + 0.02, -0.5 + (k % 3) * 1.4), Vector3(1.2, 0.01, 0.9), DUST)
	# Bougie posée sur une malle.
	box(Vector3(-5.6, ATTIC + 0.74, -1.0), Vector3(0.05, 0.16, 0.05), "e8e0c8")
	shine(Vector3(-5.6, ATTIC + 0.86, -1.0), Vector3(0.035, 0.07, 0.035), "ffc06a")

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

func _furnish() -> void:
	const WOOD = "5a3d2a"
	const DARKW = "3b2a1f"
	const CLOTH = "6a2f35"
	# --- Hall
	box(Vector3(-2.15, 1.1, 3.0), Vector3(0.45, 2.2, 0.55), DARKW, true)
	box(Vector3(-1.92, 1.6, 3.0), Vector3(0.02, 0.32, 0.32), "c9b78a")
	box(Vector3(0, 0.125, 0.2), Vector3(1.2, 0.01, 5.0), CLOTH)
	box(Vector3(-2.3, 1.7, -1.5), Vector3(0.05, 0.9, 0.7), "2a1f1c")
	box(Vector3(-2.27, 1.7, -1.5), Vector3(0.02, 0.75, 0.55), "7a5a48")
	# --- Salle à manger : longue table, six chaises, buffet.
	box(Vector3(-5.2, 0.76, 0.6), Vector3(1.1, 0.08, 3.2), WOOD, true)
	for z in [-0.8, 2.0]:
		for x in [-5.6, -4.8]:
			box(Vector3(x, 0.36, z), Vector3(0.08, 0.72, 0.08), DARKW)
	for z in [-0.4, 0.6, 1.6]:
		for s in [-1.0, 1.0]:
			var cx: float = -5.2 + s * 0.95
			box(Vector3(cx, 0.45, z), Vector3(0.45, 0.06, 0.45), DARKW)
			box(Vector3(cx + s * 0.2, 0.85, z), Vector3(0.05, 0.8, 0.45), DARKW)
			for q in [-0.18, 0.18]:
				box(Vector3(cx, 0.22, z + q), Vector3(0.05, 0.45, 0.05), DARKW)
	for z in [-0.3, 0.6, 1.5]:
		box(Vector3(-5.2, 0.82, z), Vector3(0.22, 0.02, 0.22), "d8d0c0")
	for z in [0.0, 1.2]:
		box(Vector3(-5.2, 0.92, z), Vector3(0.05, 0.2, 0.05), "e8e0c8")
		shine(Vector3(-5.2, 1.06, z), Vector3(0.04, 0.07, 0.04), "ffd27a")
	box(Vector3(-7.55, 0.5, 0.6), Vector3(0.55, 1.0, 2.4), DARKW, true)
	for z in [-0.2, 0.3, 0.8, 1.3]:
		box(Vector3(-7.4, 1.18, z), Vector3(0.05, 0.36, 0.36), "d8d0c0")
	box(Vector3(-5.2, 0.125, 0.6), Vector3(3.0, 0.01, 4.4), "4a2a2e")
	_chandelier(Vector3(-5.2, FLOOR - 0.6, 0.6))
	# --- Salon : cheminée, canapé, fauteuils, piano, tapis.
	box(Vector3(7.55, 1.6, 0.5), Vector3(0.5, 3.2, 2.2), "5f5852", true)
	box(Vector3(7.28, 0.5, 0.5), Vector3(0.1, 1.0, 1.2), "1a1416")
	box(Vector3(7.25, 1.25, 0.5), Vector3(0.4, 0.12, 2.4), "3b2a24")
	shine(Vector3(7.3, 0.3, 0.5), Vector3(0.12, 0.35, 0.8), "ff8a3a")
	shine(Vector3(7.28, 0.18, 0.5), Vector3(0.14, 0.14, 1.0), "ffbf5a")
	box(Vector3(7.25, 1.75, 0.5), Vector3(0.05, 0.7, 1.0), "7a6a58")
	box(Vector3(5.0, 0.28, 0.5), Vector3(0.9, 0.42, 2.3), CLOTH, true)
	box(Vector3(4.6, 0.7, 0.5), Vector3(0.18, 0.6, 2.3), CLOTH)
	for s in [-1.0, 1.0]:
		box(Vector3(5.0, 0.55, 0.5 + s * 1.12), Vector3(0.9, 0.3, 0.14), CLOTH)
	box(Vector3(6.2, 0.38, 0.5), Vector3(0.6, 0.06, 1.0), WOOD)
	box(Vector3(6.2, 0.18, 0.5), Vector3(0.5, 0.36, 0.08), WOOD)
	for z in [-1.75, 2.75]:
		box(Vector3(6.3, 0.3, z), Vector3(0.75, 0.42, 0.75), "4f3a52", true)
		box(Vector3(6.3, 0.75, z - 0.32 if z < 0 else z + 0.32), Vector3(0.75, 0.6, 0.14), "4f3a52")
	box(Vector3(3.5, 0.55, -2.55), Vector3(1.5, 1.1, 0.6), "1c1416", true)
	box(Vector3(3.5, 0.82, -2.2), Vector3(1.3, 0.04, 0.2), "e8e0c8")
	box(Vector3(3.5, 0.45, -1.85), Vector3(0.8, 0.06, 0.35), "1c1416")
	box(Vector3(5.2, 0.125, 0.5), Vector3(3.2, 0.01, 3.6), "3a4a48")
	box(Vector3(5.2, 2.0, 3.72), Vector3(1.0, 0.7, 0.04), "6a5040")
	box(Vector3(2.62, 1.8, 0.5), Vector3(0.04, 0.9, 1.3), "2a1f1c")
	box(Vector3(2.64, 1.8, 0.5), Vector3(0.02, 0.75, 1.15), "8a6a4a")
	# --- Cuisine : fourneau, plan de travail, évier, table, étagères, marmites.
	box(Vector3(-7.45, 0.45, -6.4), Vector3(0.7, 0.9, 1.3), "1c1a1c", true)
	shine(Vector3(-7.08, 0.35, -6.4), Vector3(0.03, 0.2, 0.6), "ff7a2a")
	box(Vector3(-7.45, 1.8, -6.4), Vector3(0.6, 1.8, 0.5), "2a2628")
	box(Vector3(-7.3, 1.0, -6.4), Vector3(0.3, 0.25, 0.3), "4a4a50")
	box(Vector3(-5.0, 0.45, -7.5), Vector3(4.2, 0.9, 0.6), WOOD, true)
	box(Vector3(-5.0, 0.91, -7.5), Vector3(4.25, 0.04, 0.65), "8a7a68")
	box(Vector3(-5.0, 0.85, -7.45), Vector3(0.7, 0.1, 0.45), "9aa0a0")
	for x in [-6.6, -5.8, -4.2, -3.4]:
		box(Vector3(x, 1.75, -7.72), Vector3(0.6, 0.04, 0.25), DARKW)
		for k in 3:
			box(Vector3(x - 0.18 + k * 0.18, 1.86, -7.72), Vector3(0.1, 0.18, 0.1), ["7a5a3a", "8a8a6a", "5a3a2a"][k])
	box(Vector3(-4.8, 0.74, -5.1), Vector3(1.4, 0.06, 0.9), WOOD, true)
	for x in [-5.4, -4.2]:
		for z in [-5.45, -4.75]:
			box(Vector3(x, 0.36, z), Vector3(0.06, 0.72, 0.06), DARKW)
	for p in [Vector3(-4.8, 0.45, -4.35), Vector3(-4.0, 0.45, -5.8)]:
		box(p, Vector3(0.36, 0.06, 0.36), DARKW)
		box(p - Vector3(0, 0.22, 0), Vector3(0.06, 0.44, 0.06), DARKW)
	box(Vector3(-4.8, 0.82, -5.1), Vector3(0.3, 0.1, 0.3), "9a8060")
	for x in [-6.2, -5.7, -5.2]:
		box(Vector3(x, 2.5, -6.2), Vector3(0.22, 0.2, 0.22), "4a4a50")
		box(Vector3(x, 2.85, -6.2), Vector3(0.02, 0.5, 0.02), "2a2628")
	box(Vector3(-3.0, 0.45, -7.4), Vector3(0.55, 0.9, 0.55), "5a4030", true)
	# --- Bibliothèque : rayonnages pleins, bureau, fauteuil de lecture, lit de Berthe.
	box(Vector3(7.62, 1.3, -5.5), Vector3(0.45, 2.6, 4.2), DARKW, true)
	var books := ["6a2f35", "2f4a5a", "5a5a2a", "3a2a4a", "7a5a2a", "2a3a2a", "8a7a5a"]
	for row in 5:
		box(Vector3(7.38, 0.3 + row * 0.5, -5.5), Vector3(0.04, 0.04, 4.1), "2a1f1c")
		for k in 12:
			box(Vector3(7.45, 0.52 + row * 0.5, -7.35 + k * 0.33), Vector3(0.22, 0.36 - 0.04 * (k % 3), 0.28), books[(k + row * 3) % books.size()])
	box(Vector3(3.8, 0.76, -7.2), Vector3(1.4, 0.06, 0.7), WOOD, true)
	box(Vector3(3.8, 0.38, -7.45), Vector3(1.3, 0.76, 0.1), DARKW)
	box(Vector3(3.8, 0.81, -7.1), Vector3(0.32, 0.02, 0.24), "e8e0c8")
	box(Vector3(3.3, 0.88, -7.3), Vector3(0.08, 0.14, 0.08), "c9b78a")
	shine(Vector3(3.3, 1.0, -7.3), Vector3(0.05, 0.08, 0.05), "ffd27a")
	box(Vector3(3.8, 0.45, -6.55), Vector3(0.45, 0.06, 0.45), DARKW)
	box(Vector3(3.8, 0.8, -6.32), Vector3(0.45, 0.7, 0.05), DARKW)
	box(Vector3(6.3, 0.3, -4.1), Vector3(0.75, 0.42, 0.75), "5a3a2a", true)
	box(Vector3(6.3, 0.75, -4.42), Vector3(0.75, 0.6, 0.14), "5a3a2a")
	_bed(Vector3(6.45, 0.0, -7.3), true, 1.9, 0.85, 0.5, "7a7060")
	# --- Chambre des parents : grand lit, armoire, coiffeuse, fauteuil.
	_bed(Vector3(6.85, FLOOR, -2.0), true, 2.0, 1.8, 0.62, "4a2a3a")
	box(Vector3(7.75, FLOOR + 1.1, -2.0), Vector3(0.1, 1.2, 1.9), DARKW)
	box(Vector3(2.9, FLOOR + 1.1, 0.0), Vector3(0.6, 2.2, 1.4), DARKW, true)
	box(Vector3(3.6, FLOOR + 0.42, 3.55), Vector3(1.0, 0.84, 0.45), WOOD, true)
	box(Vector3(3.6, FLOOR + 1.35, 3.74), Vector3(0.6, 0.8, 0.03), "b8c4cc")
	box(Vector3(3.6, FLOOR + 0.45, 3.0), Vector3(0.4, 0.06, 0.4), DARKW)
	box(Vector3(5.2, FLOOR + 0.025, -0.2), Vector3(2.6, 0.01, 3.0), "5a3a4a")
	# --- Chambre des enfants : deux lits, coffre à jouets, cheval de bois, billes.
	_bed(Vector3(-6.9, FLOOR, 2.7), false, 1.9, 0.9, 0.55, "3a5a7a")
	_bed(Vector3(-6.9, FLOOR, -1.6), false, 1.9, 0.9, 0.55, "7a3a3a")
	box(Vector3(-3.4, FLOOR + 0.3, -2.4), Vector3(1.0, 0.6, 0.55), "8a5a3a", true)
	box(Vector3(-5.6, FLOOR + 0.55, -1.5), Vector3(0.25, 0.45, 0.9), "c9a070")
	box(Vector3(-5.6, FLOOR + 0.9, -1.85), Vector3(0.2, 0.35, 0.25), "c9a070")
	box(Vector3(-5.6, FLOOR + 0.12, -1.5), Vector3(0.12, 0.08, 1.2), "6a4a2a", false, Vector3(0.15, 0, 0))
	for k in 6:
		box(Vector3(-4.9 + 0.13 * k, FLOOR + 0.04, 0.3 + 0.08 * (k % 2)), Vector3(0.05, 0.05, 0.05), ["c43a3a", "3a8ac4", "e8c43a"][k % 3])
	box(Vector3(-4.8, FLOOR + 0.025, 0.5), Vector3(2.2, 0.01, 2.2), "4a5a6a")
	# --- Chambre de la grand-mère : lit, fauteuil à bascule, table de chevet, crucifix.
	_bed(Vector3(-6.9, FLOOR, -7.0), false, 1.9, 0.9, 0.55, "5a5a3a")
	box(Vector3(-6.6, FLOOR + 0.45, -4.4), Vector3(0.5, 0.06, 0.5), WOOD)
	box(Vector3(-6.85, FLOOR + 0.85, -4.4), Vector3(0.06, 0.8, 0.5), WOOD)
	box(Vector3(-6.6, FLOOR + 0.06, -4.4), Vector3(0.6, 0.04, 0.08), WOOD, false, Vector3(0, 0, 0.2))
	box(Vector3(-5.6, FLOOR + 0.3, -7.5), Vector3(0.5, 0.6, 0.4), DARKW, true)
	box(Vector3(-5.6, FLOOR + 0.7, -7.5), Vector3(0.08, 0.2, 0.08), "e8e0c8")
	shine(Vector3(-5.6, FLOOR + 0.85, -7.5), Vector3(0.04, 0.08, 0.04), "ffd27a")
	box(Vector3(-3.6, FLOOR + 1.8, -7.73), Vector3(0.06, 0.7, 0.04), "2a1f1c")
	box(Vector3(-3.6, FLOOR + 1.95, -7.73), Vector3(0.4, 0.06, 0.04), "2a1f1c")
	# --- Salle de bains : baignoire à pieds, lavabo, miroir, serviettes.
	box(Vector3(6.8, FLOOR + 0.35, -6.4), Vector3(1.7, 0.6, 0.8), "d8d8d0", true)
	box(Vector3(6.8, FLOOR + 0.62, -6.4), Vector3(1.5, 0.04, 0.6), "6a8a9a")
	box(Vector3(4.0, FLOOR + 0.8, -7.65), Vector3(0.6, 0.15, 0.4), "d8d8d0", true)
	box(Vector3(4.0, FLOOR + 0.4, -7.7), Vector3(0.15, 0.8, 0.15), "d8d8d0")
	box(Vector3(4.0, FLOOR + 1.6, -7.76), Vector3(0.5, 0.6, 0.02), "b8c4cc")
	box(Vector3(5.2, FLOOR + 1.2, -7.75), Vector3(0.5, 0.7, 0.03), "c9c0a0")
	# --- Couloir de l'étage : tapis, console, portraits.
	box(Vector3(-0.6, FLOOR + 0.025, -2.0), Vector3(1.0, 0.01, 9.0), CLOTH)
	for z in [1.8, -1.2]:
		box(Vector3(-2.4, FLOOR + 1.8, z), Vector3(0.04, 0.8, 0.6), "2a1f1c")
		box(Vector3(-2.38, FLOOR + 1.8, z), Vector3(0.02, 0.65, 0.45), "6a5a4a")
	_chandelier(Vector3(0, TOP - 0.5, -1.0))

func _bed(head: Vector3, head_east: bool, length: float, width: float, top: float, cover: String) -> void:
	## head : milieu du bord de la tête de lit contre le mur ; le lit s'étend vers l'intérieur.
	var dir := -1.0 if head_east else 1.0
	var c := head + Vector3(dir * length * 0.5 + (-0.05 if head_east else 0.05), 0, 0)
	box(c + Vector3(0, top * 0.5 - 0.1, 0), Vector3(length, top - 0.2, width), "3b2a1f", true)
	box(c + Vector3(0, top - 0.08, 0), Vector3(length - 0.05, 0.16, width - 0.05), "d8d0c0")
	box(c + Vector3(dir * 0.25, top + 0.02, 0), Vector3(length - 0.55, 0.1, width + 0.04), cover)
	box(head + Vector3(dir * 0.3, top + 0.06, 0), Vector3(0.35, 0.12, width - 0.2), "ece4d4")
	box(head + Vector3(dir * 0.04, top + 0.3, 0), Vector3(0.08, top + 0.6, width + 0.05), "3b2a1f")

func _chandelier(c: Vector3) -> void:
	box(c + Vector3(0, 0.3, 0), Vector3(0.03, 0.6, 0.03), "2a2628")
	box(c, Vector3(0.7, 0.05, 0.7), "3a3034")
	for k in 6:
		var a := TAU * k / 6.0
		var p := c + Vector3(cos(a) * 0.34, 0.08, sin(a) * 0.34)
		box(p, Vector3(0.04, 0.12, 0.04), "e8e0c8")
		shine(p + Vector3(0, 0.1, 0), Vector3(0.035, 0.06, 0.035), "ffd27a")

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
	attic_light.light_energy = 0.8
	attic_light.omni_range = 6.5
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
	var n := 0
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

func _apply(r: Dictionary) -> void:
	var m: Node3D = r["model"]
	var lp: Vector3 = r["lp"]
	m.sitting = r.get("sit", 0.0)
	m.transform = FRAME * Transform3D(Basis(Vector3.UP, r["ly"]), lp)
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
