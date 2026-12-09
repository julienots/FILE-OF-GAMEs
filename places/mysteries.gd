extends Node3D
## Lieux mystérieux de la forêt (lot Claude). Trois sites autonomes, chacun avec une énigme
## qui libère un fragment de mémoire (le « cinquième nom ») :
##   Puits  : le puits qui répond — l'écouter trois nuits différentes.
##   Bornes : le cercle des bornes du bourg noyé — toucher les bornes de I à V dans l'ordre.
##   Barque : la barque échouée — la pousser sous forme créature, par brume ou pluie.
## Les sites sont des enfants Node3D de la scène (positions monde modifiables dans mysteries.tscn).
##
## Contrat :
##   interact(world_pos, ctx) -> String   ctx = {"monster": bool, "night": bool, "nid": int (numéro de nuit),
##                                               "mist": 0..1, "rain": 0..1}
##   prompt_at(world_pos) -> String
##   fragments() -> int (0..3), is_solved(site) -> bool
##   serialize_state() -> Dictionary, restore_state(data) -> bool (atomique)
##   signal changed, signal solved(site: String, text: String)

signal changed
signal solved(site: String, text: String)

const VERSION := 1
const MeshMerge = preload("res://common/mesh_merge.gd")
const SITES := ["Puits", "Bornes", "Barque"]
const REACH := 2.0
const NIGHTS_NEEDED := 3
const STONES := 5
const STONE_RADIUS := 4.0
## Ordre de placement des bornes autour du cercle : la borne i (0 = I) est à l'angle ORDER.find(i).
const ORDER := [2, 0, 4, 1, 3]
const NUMERALS := ["I", "II", "III", "IV", "V"]
const FRAGMENTS := {
	"Puits": "Le puits a répété une voix d'enfant : « Cinq on était, cinq on reste. » Quatre noms suivaient. Le cinquième s'est noyé dans l'écho.",
	"Bornes": "Les cinq bornes s'allument. Sur la dernière, un nom a été gratté au couteau — on devine encore la première lettre, la même que la tienne.",
	"Barque": "Sous le banc de la barque, une plaque : « Passeur du bourg ». Le registre de bord s'arrête la nuit de la crue. Il manque un passager à l'arrivée.",
}

var well_nights: Array[int] = []
var stones_lit := 0
var boat_done := false
var _solved := {"Puits": false, "Bornes": false, "Barque": false}

var _stone_mat: Array[StandardMaterial3D] = []
var _well_glow := StandardMaterial3D.new()
var _boat_lantern := StandardMaterial3D.new()
var _boat_root: Node3D
var _bark := StandardMaterial3D.new()
var _rock := StandardMaterial3D.new()
var _moss := StandardMaterial3D.new()
var _wood := StandardMaterial3D.new()
var _built := false

func _ready() -> void:
	_bark.albedo_color = Color("3b2c25")
	_rock.albedo_color = Color("5e605a")
	_rock.roughness = 0.92
	_moss.albedo_color = Color("3f5a3c")
	_wood.albedo_color = Color("5a4433")
	_wood.roughness = 0.85
	_well_glow.albedo_color = Color("0c1416")
	_well_glow.emission_enabled = true
	_boat_lantern.albedo_color = Color("3a3428")
	_boat_lantern.emission_enabled = true
	for s in SITES:
		if get_node_or_null(s) == null:
			var n := Node3D.new()
			n.name = s
			add_child(n)
	_build_well(get_node("Puits"))
	_build_stones(get_node("Bornes"))
	_build_boat(get_node("Barque"))
	# Moins d'appels de dessin : chaque site fusionne son décor par matériau (la coque reste mobile).
	MeshMerge.merge_children(self)
	_built = true
	_refresh()

# --- Contrat ---------------------------------------------------------------

func fragments() -> int:
	var n := 0
	for s in SITES:
		if _solved[s]:
			n += 1
	return n

func is_solved(site: String) -> bool:
	return _solved.get(site, false)

func prompt_at(world_pos: Vector3) -> String:
	var t := _target(world_pos)
	match t.x:
		0: return "Écouter le puits"
		1: return "Toucher la borne " + NUMERALS[t.y]
		2: return "Pousser la barque"
	return ""

func interact(world_pos: Vector3, ctx: Dictionary) -> String:
	var t := _target(world_pos)
	if t.x < 0:
		return ""
	var monster: bool = ctx.get("monster", false)
	var night: bool = ctx.get("night", false)
	match t.x:
		0:
			if _solved["Puits"]:
				return "Le puits se tait. Il a dit ce qu'il avait à dire."
			if not night:
				return "Le jour, le puits n'est qu'un trou plein de mousse."
			var nid := int(ctx.get("nid", -1))
			if nid < 0 or nid in well_nights:
				return "L'écho ne répète rien de nouveau cette nuit. Reviens une autre nuit."
			well_nights.append(nid)
			changed.emit()
			if well_nights.size() >= NIGHTS_NEEDED:
				return _solve("Puits")
			return ["Une voix répond depuis le fond, trop tard, comme si elle avait dû remonter de loin.",
				"La voix compte jusqu'à quatre. Elle hésite avant cinq."][well_nights.size() - 1]
		1:
			if _solved["Bornes"]:
				return "Les bornes brillent doucement. Le cercle est complet."
			if t.y == stones_lit:
				stones_lit += 1
				_refresh()
				changed.emit()
				if stones_lit >= STONES:
					return _solve("Bornes")
				return "La borne %s s'éclaire." % NUMERALS[t.y]
			if t.y < stones_lit:
				return "Cette borne brille déjà."
			stones_lit = 0
			_refresh()
			changed.emit()
			return "Les bornes s'éteignent toutes. Un murmure : « Dans l'ordre, comme on comptait les maisons. »"
		2:
			if _solved["Barque"]:
				return "La barque a trouvé sa place dans la vase. Elle n'attend plus personne."
			if not monster:
				return "Elle est trop lourde pour des bras humains."
			if float(ctx.get("mist", 0.0)) < 0.4 and float(ctx.get("rain", 0.0)) < 0.4:
				return "La coque racle la vase. Il faudrait que l'eau soit cachée : brume ou pluie."
			boat_done = true
			_refresh()
			return _solve("Barque")
	return ""

func serialize_state() -> Dictionary:
	var nights: Array = []
	for n in well_nights:
		nights.append(n)
	return {"v": VERSION, "well": nights, "stones": stones_lit, "boat": boat_done,
		"solved": [_solved["Puits"], _solved["Bornes"], _solved["Barque"]]}

func restore_state(data) -> bool:
	if not data is Dictionary or _int(data.get("v"), VERSION, VERSION) < 0:
		return false
	var w = data.get("well")
	var sol = data.get("solved")
	var boat = data.get("boat")
	if not w is Array or w.size() > NIGHTS_NEEDED or not sol is Array or sol.size() != 3 or not boat is bool:
		return false
	var nights: Array[int] = []
	for x in w:
		var n := _int(x, 0, 100000000)
		if n < 0 or n in nights:
			return false
		nights.append(n)
	for b in sol:
		if not b is bool:
			return false
	var st := _int(data.get("stones"), 0, STONES)
	if st < 0:
		return false
	# Cohérence : un site résolu doit avoir son état complet, et réciproquement.
	if sol[0] != (nights.size() >= NIGHTS_NEEDED) or sol[1] != (st == STONES) or sol[2] != boat:
		return false
	well_nights = nights
	stones_lit = st
	boat_done = boat
	_solved = {"Puits": sol[0], "Bornes": sol[1], "Barque": sol[2]}
	if _built:
		_refresh()
	return true

# --- Interne -----------------------------------------------------------------

func _solve(site: String) -> String:
	_solved[site] = true
	_refresh()
	changed.emit()
	solved.emit(site, FRAGMENTS[site])
	return FRAGMENTS[site]

func _target(world_pos: Vector3) -> Vector2i:
	## (site, borne) le plus proche à portée, ou (-1, -1).
	var best := Vector2i(-1, -1)
	var best_d := REACH
	var well: Node3D = get_node("Puits")
	var d := _flat(well.to_local(world_pos)).length()
	if d < best_d + 0.6:   # le rebord du puits fait 1,2 m de rayon
		best_d = d - 0.6
		best = Vector2i(0, 0)
	var ring: Node3D = get_node("Bornes")
	var local := ring.to_local(world_pos)
	for i in STONES:
		var dd := _flat(local - _stone_pos(i)).length()
		if dd < best_d:
			best_d = dd
			best = Vector2i(1, i)
	var boat: Node3D = get_node("Barque")
	var db := _flat(boat.to_local(world_pos)).length()
	if db < best_d + 1.0:   # la barque fait 4 m de long
		best = Vector2i(2, 0)
	return best

static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func _stone_pos(i: int) -> Vector3:
	var slot := ORDER.find(i)
	var a := TAU * slot / STONES
	return Vector3(sin(a) * STONE_RADIUS, 0, cos(a) * STONE_RADIUS)

static func _int(x, lo: int, hi: int) -> int:
	if x is int:
		return x if x >= lo and x <= hi else -1
	if x is float and is_finite(x) and x == floorf(x):
		var n := int(x)
		return n if n >= lo and n <= hi else -1
	return -1

func _refresh() -> void:
	for i in _stone_mat.size():
		var on: bool = _solved["Bornes"] or i < stones_lit
		_stone_mat[i].emission_enabled = on
		_stone_mat[i].emission = Color("8fd8c6")
		_stone_mat[i].emission_energy_multiplier = 1.4 if on else 0.0
	_well_glow.emission = Color("6fb6c8") if _solved["Puits"] else Color("1c3a40")
	_well_glow.emission_energy_multiplier = 1.5 if _solved["Puits"] else 0.25 * well_nights.size()
	_boat_lantern.emission = Color("ffc06a")
	_boat_lantern.emission_energy_multiplier = 2.0 if _solved["Barque"] else 0.0
	if _boat_root:
		_boat_root.rotation.y = -0.35 if boat_done else 0.0

func _mi(mesh: Mesh, mat: Material, parent: Node3D, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	m.scale = scl
	parent.add_child(m)
	return m

func _solid(parent: Node3D, shape: Shape3D, pos: Vector3, rot := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var col := CollisionShape3D.new()
	col.shape = shape
	body.position = pos
	body.rotation = rot
	body.add_child(col)
	parent.add_child(body)

func _cyl(top: float, bottom: float, h: float, seg := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	return c

func _build_well(root: Node3D) -> void:
	# Margelle en pierres taillées
	var block := BoxMesh.new()
	block.size = Vector3(0.55, 0.32, 0.3)
	for layer in 3:
		for i in 12:
			var a := TAU * (i + 0.5 * layer) / 12
			_mi(block, _rock, root, Vector3(sin(a) * 1.0, 0.16 + layer * 0.31, cos(a) * 1.0),
				Vector3(0, a, 0), Vector3(1, 1, 1) * (0.97 + 0.06 * ((i * 7 + layer) % 3)))
	_mi(_cyl(0.85, 0.85, 0.02, 20), _well_glow, root, Vector3(0, 0.55, 0))
	# Toit de bois sur deux poteaux, treuil, seau
	for s in [-1, 1]:
		_mi(_cyl(0.07, 0.08, 2.4, 6), _wood, root, Vector3(s * 1.15, 1.2, 0))
	_mi(_cyl(0.06, 0.06, 2.4, 6), _wood, root, Vector3(0, 2.0, 0), Vector3(0, 0, PI / 2))
	for s in [-1, 1]:
		var plank := BoxMesh.new()
		plank.size = Vector3(2.8, 0.06, 0.9)
		_mi(plank, _bark, root, Vector3(0, 2.55, s * 0.38), Vector3(s * 0.55, 0, 0))
	_mi(_cyl(0.008, 0.008, 1.2, 4), _wood, root, Vector3(0.1, 1.4, 0))
	_mi(_cyl(0.13, 0.1, 0.22, 8), _wood, root, Vector3(0.1, 0.75, 0))
	_solid(root, _cyl_shape(1.25, 1.0), Vector3(0, 0.5, 0))

func _cyl_shape(r: float, h: float) -> CylinderShape3D:
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	return s

func _build_stones(root: Node3D) -> void:
	var stone := SphereMesh.new()
	stone.radius = 0.4
	stone.height = 0.8
	stone.radial_segments = 8
	stone.rings = 5
	for i in STONES:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("6a6a62")
		mat.roughness = 0.9
		_stone_mat.append(mat)
		var p := _stone_pos(i)
		var h := 1.3 + 0.15 * (i % 3)
		_mi(stone, mat, root, p + Vector3.UP * h * 0.5, Vector3(0, i * 1.3, 0.04 * (i - 2)), Vector3(0.9, h / 0.8, 0.6))
		var cap := SphereMesh.new()
		cap.radius = 0.32
		cap.height = 0.18
		_mi(cap, _moss, root, p + Vector3.UP * (h - 0.05), Vector3.ZERO, Vector3(1.1, 1, 0.8))
		var label := Label3D.new()
		label.text = NUMERALS[i]
		label.font_size = 64
		label.pixel_size = 0.004
		label.modulate = Color("d9d2bd")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.visibility_range_end = 9.0
		label.position = p + Vector3.UP * (h * 0.6)
		root.add_child(label)
		_solid(root, _cyl_shape(0.36, h), p + Vector3.UP * h * 0.5)
	# Dalle centrale
	_mi(_cyl(1.1, 1.2, 0.12, 14), _rock, root, Vector3(0, 0.06, 0))

func _build_boat(root: Node3D) -> void:
	_boat_root = Node3D.new()
	_boat_root.name = "Coque"
	root.add_child(_boat_root)
	# Coque : demi-sections en arc le long de l'axe Z, pointes effilées.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sections := 9
	var arc := 7
	var rings: Array = []
	for i in sections:
		var t := float(i) / (sections - 1)
		var z := lerpf(-2.0, 2.0, t)
		var w := 0.75 * sin(PI * clampf(t * 0.92 + 0.04, 0.0, 1.0))
		var ring: Array[Vector3] = []
		for k in arc:
			var a := PI * k / (arc - 1)
			ring.append(Vector3(-cos(a) * w, 0.55 - sin(a) * 0.5 * (0.4 + 0.6 * w / 0.75) + absf(t - 0.5) * 0.25, z))
		rings.append(ring)
	for i in sections - 1:
		for k in arc - 1:
			var a: Vector3 = rings[i][k]
			var b: Vector3 = rings[i][k + 1]
			var c: Vector3 = rings[i + 1][k]
			var d: Vector3 = rings[i + 1][k + 1]
			for v in [a, b, c, b, d, c]:
				st.add_vertex(v)
	st.generate_normals()
	var hull := st.commit()
	var hull_mat := _wood.duplicate() as StandardMaterial3D
	hull_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mi(hull, hull_mat, _boat_root, Vector3.ZERO, Vector3(0, 0, 0.18))
	var bench := BoxMesh.new()
	bench.size = Vector3(1.2, 0.05, 0.3)
	_mi(bench, _bark, _boat_root, Vector3(0, 0.42, 0.3), Vector3(0, 0, 0.18))
	for s in [-1, 1]:
		_mi(_cyl(0.03, 0.03, 2.2, 5), _wood, _boat_root, Vector3(s * 0.9, 0.2, -0.3), Vector3(0.12, 0, PI / 2 - s * 0.2))
	# Lanterne de proue
	_mi(_cyl(0.015, 0.015, 0.7, 4), _wood, _boat_root, Vector3(0, 0.8, 1.75))
	_mi(_cyl(0.09, 0.1, 0.2, 8), _boat_lantern, _boat_root, Vector3(0, 1.1, 1.75))
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 0.8, 4.0)
	_solid(_boat_root, box, Vector3(0, 0.4, 0), Vector3(0, 0, 0.18))
