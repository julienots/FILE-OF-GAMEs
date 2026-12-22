extends Node3D
## Affiche toute la végétation du Val. Les plantes sont rangées par cases ; autour de l'oeil, un seul MultiMesh par
## maillage est rempli avec ce qui est assez proche et dans le champ (refait quand on bouge ou qu'on tourne). Au-delà
## de 42 m, des imposteurs fixes par lots de 48 m. Les fondus entre niveaux sont tramés dans leaf.gdshader.
const Flora = preload("res://kit/flora/flora.gd")

const WORLD = preload("res://world.gd")
const CELL := 12.0
const LOT := 48.0
const MOVE := 1.5
const TURN := 0.14
## Portée des ombres portées par les arbres (m), dessinées avec le maillage moyen.
const CAST := 18.0

## 0..3, réglage « Résolution 3D » : 0 et 1 sans ombres d'arbres.
var quality := 3
var count := 0
## Arbres par case : [espèce, x, z, instance]. Sous-bois par case : plante -> instances.
var cells := {}
var low := {}
var _far := {}
var _sets := {}
var _at := Vector3(1e9, 0, 0)
var _look := Vector3.ZERO
var _fov := 0.0
var _q := -1
## Niveaux d'une espèce : [maillage, de, à, ombres seulement]
var _levels := {}
## Portée de chaque plante du sous-bois (m).
var _reach := {}

## Un maillage et la liste de ses instances du moment.
class Batch:
	var mm: MultiMesh
	var node: MultiMeshInstance3D
	var buf := PackedFloat32Array()
	var n := 0

func _init() -> void:
	name = "Flore"

func plant(kind: String, pos: Vector3, h: float, yaw: float) -> void:
	## Arbre : espèce, pied, hauteur en mètres, orientation.
	if kind.begins_with("mort"):
		h = minf(h * 0.4, 5.0) if kind == "mort_b" else h * 0.7
	var fiche: Dictionary = Flora.trees()[kind]
	# Pied légèrement enterré : un tronc penché ne laisse pas de jour sous ses racines.
	pos.y -= 0.14
	var tint := Flora.hash2(pos.x, pos.z, 3.0)
	var lean := Basis(Vector3(sin(yaw * 3.0), 0, cos(yaw * 3.0)), 0.035 * Flora.hash2(pos.x, pos.z, 4.0))
	var basis := (lean * Basis(Vector3.UP, yaw)).scaled(Vector3.ONE * h)
	var dry := pow(Flora.hash2(pos.x, pos.z, 5.0), 3.0) * 0.5
	put(kind, pos, Flora.pack(pos, basis, Color(tint, dry, float(Flora.LEAN[kind]), 0)))
	if not _levels.has(kind):
		_levels[kind] = [[kind + "_near", 0.0, float(Flora.NEAR[1]), false], [kind + "_mid", float(Flora.NEAR[0]), float(Flora.MID[1]), false], [kind + "_mid", 0.0, CAST, true]]
	var lot := Vector2i(floori(pos.x / LOT), floori(pos.z / LOT))
	if not _far.has(lot):
		_far[lot] = PackedFloat32Array()
	var data: PackedFloat32Array = _far[lot]
	data.append_array(Flora.pack(pos, Basis.IDENTITY.scaled(Vector3.ONE * h), Color(float(fiche["row"]), float(fiche["span"]), tint, yaw)))
	_far[lot] = data
	count += 1
	foot(pos)

func _strew(kind: String, pos: Vector3, data: PackedFloat32Array) -> void:
	## Sous-bois : un seul tampon par plante et par case, ajouté d'un bloc à l'affichage.
	var c := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
	if not low.has(c):
		low[c] = {}
	var all: PackedFloat32Array = low[c].get(kind, PackedFloat32Array())
	all.append_array(data)
	low[c][kind] = all

func put(kind: String, pos: Vector3, data: PackedFloat32Array) -> void:
	var c := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
	if not cells.has(c):
		cells[c] = []
	cells[c].append([kind, pos.x, pos.z, data])

func bake() -> void:
	## Pose les imposteurs lointains. À appeler une fois tous les arbres plantés.
	for lot: Vector2i in _far:
		var data: PackedFloat32Array = _far[lot]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Flora.quad()
		mm.instance_count = data.size() / Flora.STRIDE
		mm.buffer = data
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Loin_%d_%d" % [lot.x + 100, lot.y + 100]
		mmi.multimesh = mm
		mmi.material_override = Flora.far()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(lot.x * LOT - 6.0, 0, lot.y * LOT - 6.0), Vector3(LOT + 12.0, 28, LOT + 12.0))
		mmi.visibility_range_end = Flora.VIEW + 30.0
		add_child(mmi)
	_far.clear()

func _lot(key: String, mesh: String, casts: bool) -> Batch:
	if not _sets.has(key):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Flora.mesh(mesh)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = key
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if casts:
			mmi.material_override = Flora.leaf("cast")
		add_child(mmi)
		var b := Batch.new()
		b.mm = mm
		b.node = mmi
		_sets[key] = b
	return _sets[key]

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	var look := -cam.global_basis.z
	if at.distance_to(_at) < MOVE and look.distance_to(_look) < TURN and quality == _q and absf(cam.fov - _fov) < 3.0:
		return
	_at = at
	_look = look
	_q = quality
	_fov = cam.fov
	refresh(cam)

func refresh(cam: Camera3D) -> void:
	for b: Batch in _sets.values():
		b.n = 0
		b.buf.clear()
	var at := cam.global_position
	var fwd := Vector2(_look.x, _look.z)
	# Champ horizontal, élargi de la rotation tolérée avant la prochaine mise à jour. En plongée, tout est gardé.
	var size := get_viewport().get_visible_rect().size
	var half := atan(tan(deg_to_rad(cam.fov) * 0.5) * maxf(size.x / maxf(size.y, 1.0), 1.0)) + 0.24
	var edge := cos(minf(half, PI)) if fwd.length() > 0.55 else -2.0
	fwd = fwd.normalized()
	var reach := float(Flora.MID[1]) + 1.0
	var eye := Vector2(at.x, at.z)
	var casts := quality >= 2
	for cx in range(floori((at.x - reach) / CELL), floori((at.x + reach) / CELL) + 1):
		for cz in range(floori((at.z - reach) / CELL), floori((at.z + reach) / CELL) + 1):
			var key := Vector2i(cx, cz)
			var mid := Vector2((cx + 0.5) * CELL, (cz + 0.5) * CELL) - eye
			if quality > 0 and mid.length() < 38.0:
				_grow(key)
			var gap := mid.length() - CELL * 0.71
			if gap > reach:
				continue
			if low.has(key):
				var aside := mid + fwd * 10.0
				if gap < 3.0 or aside.dot(fwd) > edge * aside.length():
					var bed: Dictionary = low[key]
					for k: String in bed:
						if gap < _reach[k]:
							var b := _lot(k, k, false)
							var part: PackedFloat32Array = bed[k]
							b.buf.append_array(part)
							b.n += part.size() / Flora.STRIDE
			if not cells.has(key):
				continue
			for e: Array in cells[key]:
				var to := Vector2(e[1], e[2]) - eye
				var d := sqrt(to.length_squared() + at.y * at.y)
				# Recul de 7 m : la ramure d'un arbre dont le pied sort du champ reste visible.
				var back := to + fwd * 7.0
				var inside := d < 9.0 or back.dot(fwd) > edge * back.length()
				for l: Array in _levels[e[0]]:
					if d > l[2] + 1.6 or d < l[1] - 1.6:
						continue
					if l[3]:
						if not casts:
							continue
					elif not inside:
						continue
					var s := _lot(("Ombre_" if l[3] else "") + String(l[0]), l[0], l[3])
					s.buf.append_array(e[3])
					s.n += 1
	for k: String in _sets:
		var s: Batch = _sets[k]
		var mm := s.mm
		var node := s.node
		node.visible = s.n > 0
		if s.n == 0:
			continue
		if mm.instance_count < s.n:
			mm.instance_count = nearest_po2(s.n)
		s.buf.resize(mm.instance_count * Flora.STRIDE)
		mm.buffer = s.buf
		mm.visible_instance_count = s.n
		node.custom_aabb = AABB(at - Vector3(54, 30, 54), Vector3(108, 60, 108)) if not k.ends_with("_near") else AABB(at - Vector3(20, 30, 20), Vector3(40, 60, 40))

## Sous-bois semé par case, la première fois qu'on en approche : [plante, part du tirage]. Toujours le même au même endroit.
const FOREST := [["fougere", .42], ["branche", .15], ["ronce", .05], ["herbe_haute", .11], ["ortie", .07], ["roche", .06], ["buisson", .05], ["champignons", .045], ["racine_a", .02], ["souche", .009], ["tronc_b", .006]]
const DEEP := [["fougere", .47], ["branche", .20], ["champignons", .09], ["ronce", .04], ["roche", .08], ["racine_a", .035], ["ortie", .03], ["souche", .016], ["tronc_b", .014]]
const MEADOW := [["herbe_seche", .52], ["herbe_haute", .24], ["buisson", .07], ["ortie", .07], ["ronce", .02], ["roche", .04], ["fougere", .04]]
## Essais par case de 12 m.
const SOW := 58
const ROCKS := ["roche_a", "roche_b", "roche_c", "roche_d", "roche_e", "roche_f"]
const TWIGS := ["branche_a", "branche_b", "branche_c"]

var _grown := {}

static func forbidden(p: Vector3) -> bool:
	## Ni allées, ni bourg, ni ville, ni rivière, ni lac, ni lieux dégagés, ni sentiers.
	if minf(absf(p.x), absf(p.z)) < 5.0 or (absf(p.x) < 62.0 and absf(p.z) < 64.0) or maxf(absf(p.x), absf(p.z)) > WORLD.WIDE_EDGE + 14.0:
		return true
	if WORLD.in_river(p, 1.6) or p.distance_to(WORLD.LAKE) < 11.0 or WORLD.lair_clearing(p) or WORLD.place_clearing(p):
		return true
	return WORLD.wild_clearing(p)

func sow(kind: String, pos: Vector3, scale3: Vector3, yaw: float, tilt := 0.0) -> void:
	## Plante basse, rocher ou bois mort : pied, échelle, orientation. Sans collision.
	if not Flora.has(kind):
		return
	var leaf: bool = Flora.under()[kind]["leaf"]
	_reach[kind] = float(Flora.LOW[1]) if leaf or kind in Flora.SMALL else 48.0
	var basis := Basis(Vector3(cos(yaw * 5.0), 0, sin(yaw * 5.0)), tilt) * Basis(Vector3.UP, yaw) * Basis.from_scale(scale3)
	var dry := Flora.hash2(pos.x, pos.z, 6.0)
	_strew(kind, pos, Flora.pack(pos, basis, Color(Flora.hash2(pos.x, pos.z, 7.0), dry * dry * 0.8 if leaf else 0.0, 0.10 if leaf else 0.0, 0)))

func stone(t: Transform3D, big := false) -> void:
	## Rocher scanné à la place exacte d'un ancien rocher (même boîte, donc même collision).
	var k: String = ROCKS[int(Flora.hash2(t.origin.x, t.origin.z, 8.0) * 2.99) + (0 if big else 3)]
	if not Flora.has(k):
		return
	_reach[k] = 48.0 if big else 30.0
	_strew(k, t.origin, Flora.pack(t.origin, t.basis, Color(Flora.hash2(t.origin.x, t.origin.z, 9.0), 0, 0, 0)))

func foot(pos: Vector3) -> void:
	## Au pied d'un arbre : de quoi casser la jonction avec le sol.
	var r := Flora.hash2(pos.x, pos.z, 10.0)
	var a := Flora.hash2(pos.x, pos.z, 11.0) * TAU
	var at := Vector3(pos.x + cos(a) * 0.55, 0, pos.z + sin(a) * 0.55)
	if minf(absf(at.x), absf(at.z)) < 4.6 or WORLD.village_clearing(at) or WORLD.wild_clearing(at):
		return
	if r < 0.34:
		sow("fougere", at, Vector3.ONE * (0.7 + r), a)
	elif r < 0.46:
		sow("champignons", at, Vector3.ONE * (0.8 + r), a)
	elif r < 0.54:
		sow("racine_a", at, Vector3(0.7, 1.0, 0.7), a)
	elif r < 0.66:
		sow("ronce", at, Vector3.ONE * r, a)

func _grow(key: Vector2i) -> void:
	if _grown.has(key):
		return
	_grown[key] = true
	var r := RandomNumberGenerator.new()
	r.seed = hash(key) ^ 60211
	for i in SOW:
		var p := Vector3((key.x + r.randf()) * CELL, 0, (key.y + r.randf()) * CELL)
		var pick := r.randf()
		var yaw := r.randf() * TAU
		var size := r.randf_range(0.7, 1.25)
		var roll := r.randf()
		# Nappes : les fougères se serrent, le reste s'éclaircit.
		var patch := 0.5 + 0.5 * sin(p.x * 0.17 + 2.0 * sin(p.z * 0.11)) * cos(p.z * 0.19 + sin(p.x * 0.07))
		if roll > 0.35 + 0.65 * patch or forbidden(p):
			continue
		var table: Array = MEADOW if p.z < WORLD.MEADOW_Z else (DEEP if p.z > WORLD.DEEP_Z else FOREST)
		for e: Array in table:
			pick -= e[1]
			if pick > 0.0:
				continue
			match String(e[0]):
				"branche":
					sow(TWIGS[i % 3], p + Vector3.UP * 0.01, Vector3.ONE * size * 1.3, yaw)
				"roche":
					stone(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1.1, 0.7, 0.9) * size * size), p + Vector3.UP * 0.12 * size))
				"souche":
					sow("souche_a" if i % 2 else "souche_b", p - Vector3.UP * 0.03, Vector3.ONE * size * 0.75, yaw)
				"racine_a", "tronc_b":
					sow(e[0], p, Vector3.ONE * size, yaw)
				_:
					sow(e[0], p, Vector3(size, size * (0.8 + 0.4 * roll), size), yaw, 0.12 * roll)
			break
