extends Node3D
## Repaire de la Chose — scène autonome (lot réservé à Claude, voir collaboration/DEMANDES.md REQ-001).
## Origine locale au centre de la clairière, entrée orientée vers +Z local.
## Une souche renversée forme une voûte de racines ; deux emplacements de décoration
## interchangeables (couche, trophée) et un bassin relié au lac (secret en trois états).
##
## Contrat d'intégration (game.gd) :
##   serialize_state() -> Dictionary      état versionné, sérialisable en JSON
##   restore_state(data) -> bool          true si accepté ; état inchangé si refusé
##   interact(world_pos, monster, night) -> String   texte à afficher ("" si rien à portée)
##   prompt_at(world_pos) -> String       libellé de l'action proposée ("" si rien)
##   notify_lake_visit() -> bool          à appeler quand le joueur atteint la rive du lac
##   is_inside(world_pos) -> bool         le joueur est dans le repaire
## Signal `changed` émis à chaque modification d'état (pour déclencher la sauvegarde).

signal changed

const VERSION := 1
const MeshMerge = preload("res://common/mesh_merge.gd")
const RADIUS := 5.2
const REACH := 1.9
const ENTRANCE_HALF_ANGLE := 0.4887  # 28 degrés
const SLOT_NAMES := ["Couche", "Trophée"]
const VARIANTS := [
	["Lit de mousse", "Nid de plumes et de ronces", "Paillasse volée au moulin"],
	["Lanterne éteinte", "Cloche fêlée", "Liasse de lettres mouillées"],
]
const SLOT_POS := [Vector3(-2.3, 0, -1.6), Vector3(2.3, 0, -1.7)]
const BASIN_POS := Vector3(0, 0, -3.0)
## Tronc couché, en coordonnées locales : extrémités au sol (xz) et rayons. Source unique
## pour world.gd (clairière sans arbres) et pour la collision ci-dessous.
const TRUNK_XZ := [Vector2(0, -5.8), Vector2(11.0, -8.8)]
const TRUNK_Y := [1.3, 0.7]
const TRUNK_R := [1.45, 0.7]
const SECRET_HIDDEN := 0
const SECRET_HINTED := 1
const SECRET_REVEALED := 2
const SECRET_TEXT := [
	"L'eau du bassin est noire et immobile. Elle semble attendre une autre eau.",
	"Le bassin frémit depuis ta visite au lac. Le reflet ne répond qu'aux yeux de la Chose, la nuit.",
	"Sous la surface, des lettres remontent : les noms du bourg noyé, et un cinquième, effacé, qui a ta forme.",
]

var slots: Array[int] = [0, 0]
var secret := SECRET_HIDDEN
var visits := 0

var _deco: Array[Node3D] = [null, null]
var _water_mat := StandardMaterial3D.new()
var _bark := StandardMaterial3D.new()
var _moss := StandardMaterial3D.new()
var _stone := StandardMaterial3D.new()
var _glow := StandardMaterial3D.new()
var _body := StaticBody3D.new()
var _inside_last := false
var _t := 0.0

func _ready() -> void:
	_bark.albedo_color = Color("3b2c25")
	_bark.roughness = 0.95
	_moss.albedo_color = Color("3f5a3c")
	_moss.roughness = 1.0
	_stone.albedo_color = Color("5c5f5a")
	_stone.roughness = 0.9
	_glow.albedo_color = Color("9fe8d8")
	_glow.emission_enabled = true
	_glow.emission = Color("6fd6c2")
	_glow.emission_energy_multiplier = 1.6
	_water_mat.albedo_color = Color("0d1a1c")
	_water_mat.roughness = 0.08
	_water_mat.metallic = 0.3
	_water_mat.emission_enabled = true
	_body.name = "Collision"
	_body.collision_layer = 1
	add_child(_body)
	_build_floor()
	_build_trunk()
	_build_roots()
	_build_basin()
	_build_mushrooms()
	# Moins d'appels de dessin : décor statique fusionné par matériau (l'eau reste à part).
	MeshMerge.merge_children(self, ["Eau"])
	var light := OmniLight3D.new()
	light.name = "Lueur"
	light.position = Vector3(0, 2.2, -1.0)
	light.light_color = Color("7fd9c8")
	light.light_energy = 0.9
	light.omni_range = 7.5
	light.distance_fade_enabled = true
	light.distance_fade_begin = 20.0
	light.distance_fade_length = 8.0
	add_child(light)
	for i in 2:
		_rebuild_slot(i)
	_apply_secret_visual()

func _process(dt: float) -> void:
	_t += dt
	if secret >= SECRET_HINTED:
		var pulse := 0.35 + 0.25 * sin(_t * (1.4 if secret == SECRET_HINTED else 0.6))
		_water_mat.emission_energy_multiplier = pulse * (1.0 if secret == SECRET_HINTED else 2.2)

# --- Contrat ---------------------------------------------------------------

func serialize_state() -> Dictionary:
	return {"v": VERSION, "slots": [slots[0], slots[1]], "secret": secret, "visits": visits}

func restore_state(data) -> bool:
	if not data is Dictionary:
		return false
	if _int_in(data.get("v"), VERSION, VERSION) < 0:
		return false
	var raw = data.get("slots")
	if not raw is Array or raw.size() != 2:
		return false
	var s0 := _int_in(raw[0], 0, VARIANTS[0].size() - 1)
	var s1 := _int_in(raw[1], 0, VARIANTS[1].size() - 1)
	var sec := _int_in(data.get("secret"), SECRET_HIDDEN, SECRET_REVEALED)
	var vis := _int_in(data.get("visits"), 0, 1000000)
	if s0 < 0 or s1 < 0 or sec < 0 or vis < 0:
		return false
	slots = [s0, s1]
	secret = sec
	visits = vis
	if is_inside_tree():
		for i in 2:
			_rebuild_slot(i)
		_apply_secret_visual()
	return true

func interact(world_pos: Vector3, monster: bool, night: bool) -> String:
	var target := _nearest(world_pos)
	if target < 0:
		return ""
	if target < 2:
		slots[target] = (slots[target] + 1) % VARIANTS[target].size()
		_rebuild_slot(target)
		changed.emit()
		return "%s · %s" % [SLOT_NAMES[target], VARIANTS[target][slots[target]]]
	# Bassin
	if secret == SECRET_HINTED and monster and night:
		secret = SECRET_REVEALED
		_apply_secret_visual()
		changed.emit()
	return SECRET_TEXT[secret]

func prompt_at(world_pos: Vector3) -> String:
	var target := _nearest(world_pos)
	if target < 0:
		return ""
	if target < 2:
		return "Changer : " + SLOT_NAMES[target].to_lower()
	return "Regarder le bassin"

func notify_lake_visit() -> bool:
	if secret != SECRET_HIDDEN:
		return false
	secret = SECRET_HINTED
	_apply_secret_visual()
	changed.emit()
	return true

func is_inside(world_pos: Vector3) -> bool:
	var l := to_local(world_pos)
	var inside := Vector2(l.x, l.z).length() < RADIUS - 0.4
	if inside and not _inside_last:
		visits += 1
	_inside_last = inside
	return inside

# --- Outils internes ---------------------------------------------------------

static func _int_in(x, lo: int, hi: int) -> int:
	## Entier valide dans [lo, hi] ou -1. Accepte les float entiers produits par JSON.
	if x is int:
		return x if x >= lo and x <= hi else -1
	if x is float:
		if not is_finite(x) or x != floorf(x):
			return -1
		var n := int(x)
		return n if n >= lo and n <= hi else -1
	return -1

func _nearest(world_pos: Vector3) -> int:
	var l := to_local(world_pos)
	var p := Vector2(l.x, l.z)
	var best := -1
	var best_d := REACH
	var points := [SLOT_POS[0], SLOT_POS[1], BASIN_POS]
	for i in points.size():
		var d := p.distance_to(Vector2(points[i].x, points[i].z))
		if d < best_d:
			best_d = d
			best = i
	return best

func _mesh(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi

func _solid_cylinder(pos: Vector3, r: float, h: float) -> void:
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	col.shape = shape
	col.position = pos
	_body.add_child(col)

func _in_entrance(angle: float) -> bool:
	## angle mesuré depuis +Z autour de Y
	return absf(wrapf(angle, -PI, PI)) < ENTRANCE_HALF_ANGLE

func _ring_point(angle: float, r: float) -> Vector3:
	return Vector3(sin(angle) * r, 0, cos(angle) * r)

func _rock(seed_value: int, size: float) -> ArrayMesh:
	## Rocher : sphère déformée par un bruit déterministe.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var sphere := SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 6
	sphere.radius = size
	sphere.height = size * 1.3
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var offsets := {}
	for i in verts.size():
		var key := Vector3i(roundi(verts[i].x * 100), roundi(verts[i].y * 100), roundi(verts[i].z * 100))
		if not offsets.has(key):
			offsets[key] = rng.randf_range(0.82, 1.15)
		verts[i] = verts[i] * offsets[key]
	arrays[Mesh.ARRAY_VERTEX] = verts
	var st := SurfaceTool.new()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	st.create_from(mesh, 0)
	st.generate_normals()
	return st.commit()

func _tube(points: Array, r0: float, r1: float, sides := 6) -> ArrayMesh:
	## Tube effilé le long d'une polyligne (racines, branches).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var n := points.size()
	for i in n:
		var a: Vector3 = points[i]
		var dir: Vector3 = (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := dir.cross(Vector3.UP)
		if side.length() < 0.01:
			side = Vector3.RIGHT
		side = side.normalized()
		var up := side.cross(dir).normalized()
		var r := lerpf(r0, r1, float(i) / float(n - 1))
		var ring: Array[Vector3] = []
		for k in sides:
			var th := TAU * k / sides
			ring.append(a + (side * cos(th) + up * sin(th)) * r)
		rings.append(ring)
	for i in n - 1:
		for k in sides:
			var a: Vector3 = rings[i][k]
			var b: Vector3 = rings[i][(k + 1) % sides]
			var c: Vector3 = rings[i + 1][k]
			var d: Vector3 = rings[i + 1][(k + 1) % sides]
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
			st.add_vertex(b); st.add_vertex(c); st.add_vertex(d)
	st.generate_normals()
	return st.commit()

func _bezier(p0: Vector3, p1: Vector3, p2: Vector3, steps: int) -> Array:
	var out := []
	for i in steps + 1:
		var t := float(i) / steps
		out.append(p0.lerp(p1, t).lerp(p1.lerp(p2, t), t))
	return out

# --- Construction ------------------------------------------------------------

func _build_floor() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS + 0.6
	disc.bottom_radius = RADIUS + 0.8
	disc.height = 0.06
	disc.radial_segments = 28
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color("2a2420")
	earth.roughness = 1.0
	_mesh(disc, earth, Vector3(0, 0.02, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	var patch := SphereMesh.new()
	patch.radius = 0.6
	patch.height = 0.2
	patch.radial_segments = 8
	patch.rings = 3
	for i in 9:
		var a := rng.randf() * TAU
		var r := rng.randf_range(1.0, RADIUS - 0.5)
		_mesh(patch, _moss, _ring_point(a, r) + Vector3.UP * 0.03, Vector3(0, rng.randf() * TAU, 0),
			Vector3(rng.randf_range(0.8, 1.8), 0.4, rng.randf_range(0.6, 1.3)))

func _build_trunk() -> void:
	## Le chêne renversé : tronc couché derrière la clairière, dont les racines forment la voûte.
	var a := Vector3(TRUNK_XZ[0].x, TRUNK_Y[0], TRUNK_XZ[0].y)
	var b := Vector3(TRUNK_XZ[1].x, TRUNK_Y[1], TRUNK_XZ[1].y)
	var mid := Vector3(4.5, 1.1, -RADIUS - 2.2)
	var trunk := _tube(_bezier(a, mid, b, 8), TRUNK_R[0], TRUNK_R[1], 10)
	_mesh(trunk, _bark, Vector3.ZERO)
	# Collision le long du tronc (le tube visuel n'en a pas) : sphères qui se chevauchent.
	var pts := _bezier(a, mid, b, 12)
	for i in pts.size():
		var col_s := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = lerpf(TRUNK_R[0], TRUNK_R[1], float(i) / (pts.size() - 1)) * 0.95
		col_s.shape = sph
		col_s.position = pts[i]
		_body.add_child(col_s)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 2.8, 2.8)
	col.shape = box
	col.position = Vector3(0, 1.4, -RADIUS - 0.6)
	_body.add_child(col)
	var cap := SphereMesh.new()
	cap.radius = 1.5
	cap.height = 2.6
	_mesh(cap, _bark, Vector3(0, 1.3, -RADIUS - 0.3), Vector3.ZERO, Vector3(1.0, 1.0, 0.45))

func _build_roots() -> void:
	## Racines en arche + anneau de collision continu, sauf l'entrée (+Z).
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var top := Vector3(0, 3.7, -RADIUS + 0.4)
	var count := 22
	for i in count:
		var a := TAU * i / count + rng.randf_range(-0.06, 0.06)
		var foot := _ring_point(a, RADIUS + rng.randf_range(0.1, 0.5))
		if _in_entrance(a):
			# Au-dessus de l'entrée : racines hautes seulement, pas de pied au sol.
			foot.y = 3.0
		var mid := foot * 0.7 + Vector3(0, rng.randf_range(3.6, 4.6), 0)
		_mesh(_tube(_bezier(foot, mid, top, 9), rng.randf_range(0.18, 0.3), 0.08), _bark, Vector3.ZERO)
	# Collision : piliers chevauchants (espacement < diamètre), entrée libre.
	var pillar_r := 0.55
	var step := (pillar_r * 1.6) / RADIUS
	var a2 := 0.0
	while a2 < TAU:
		if not _in_entrance(a2):
			var c := _ring_point(a2, RADIUS + 0.2)
			_solid_cylinder(c + Vector3.UP * 1.5, pillar_r, 3.0)
		a2 += step
	# Rochers de bordure (décor) devant les piliers.
	for i in 14:
		var a := TAU * i / 14 + 0.11
		if _in_entrance(a):
			continue
		_mesh(_rock(300 + i, rng.randf_range(0.5, 0.8)), _stone, _ring_point(a, RADIUS + 0.35) + Vector3.UP * 0.25,
			Vector3(0, rng.randf() * TAU, 0))

func _build_basin() -> void:
	var rim := TorusMesh.new()
	rim.inner_radius = 0.75
	rim.outer_radius = 1.05
	rim.rings = 24
	rim.ring_segments = 8
	_mesh(rim, _stone, BASIN_POS + Vector3.UP * 0.15, Vector3.ZERO, Vector3(1, 0.7, 1))
	var water := CylinderMesh.new()
	water.top_radius = 0.8
	water.bottom_radius = 0.8
	water.height = 0.04
	water.radial_segments = 24
	var surface := _mesh(water, _water_mat, BASIN_POS + Vector3.UP * 0.2)
	surface.name = "Eau"
	_solid_cylinder(BASIN_POS + Vector3.UP * 0.3, 1.0, 0.6)

func _build_mushrooms() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1312
	var cap := SphereMesh.new()
	cap.radius = 0.09
	cap.height = 0.09
	cap.is_hemisphere = true
	cap.radial_segments = 8
	cap.rings = 3
	var stem := CylinderMesh.new()
	stem.top_radius = 0.02
	stem.bottom_radius = 0.03
	stem.height = 0.14
	stem.radial_segments = 5
	var pale := StandardMaterial3D.new()
	pale.albedo_color = Color("cfc7b5")
	for cluster in 6:
		var a := TAU * cluster / 6 + 0.4
		if _in_entrance(a):
			continue
		var c := _ring_point(a, RADIUS - 0.5)
		for k in 5:
			var off := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
			var s := rng.randf_range(0.7, 1.5)
			_mesh(stem, pale, c + off + Vector3.UP * 0.07 * s, Vector3.ZERO, Vector3.ONE * s)
			_mesh(cap, _glow, c + off + Vector3.UP * 0.14 * s, Vector3.ZERO, Vector3.ONE * s)

func _apply_secret_visual() -> void:
	match secret:
		SECRET_HIDDEN:
			_water_mat.emission = Color("000000")
			_water_mat.emission_energy_multiplier = 0.0
		SECRET_HINTED:
			_water_mat.emission = Color("2c6f78")
		_:
			_water_mat.emission = Color("9fd9e8")

func _rebuild_slot(i: int) -> void:
	if _deco[i] != null:
		# Détacher avant libération : sinon le nouveau nœud hérite d'un nom automatique
		# (l'ancien « EmplacementN » existe encore jusqu'à la fin de la frame).
		remove_child(_deco[i])
		_deco[i].queue_free()
	var root := Node3D.new()
	root.name = "Emplacement%d" % i
	root.position = SLOT_POS[i]
	add_child(root)
	_deco[i] = root
	if i == 0:
		_build_bed(slots[0], root)
	else:
		_build_trophy(slots[1], root)
	MeshMerge.merge_children(root)

func _build_bed(v: int, root: Node3D) -> void:
	match v:
		0:
			var bed := SphereMesh.new()
			bed.radius = 1.0
			bed.height = 0.5
			_mesh(bed, _moss, Vector3.UP * 0.12, Vector3.ZERO, Vector3(1.2, 0.6, 0.9), root)
			var tuft := SphereMesh.new()
			tuft.radius = 0.25
			tuft.height = 0.3
			for k in 6:
				_mesh(tuft, _moss, Vector3(cos(k * 1.1) * 0.9, 0.18, sin(k * 1.1) * 0.6), Vector3.ZERO, Vector3.ONE, root)
		1:
			var nest := TorusMesh.new()
			nest.inner_radius = 0.6
			nest.outer_radius = 1.05
			nest.rings = 18
			nest.ring_segments = 8
			var straw := StandardMaterial3D.new()
			straw.albedo_color = Color("6b5236")
			_mesh(nest, straw, Vector3.UP * 0.2, Vector3.ZERO, Vector3(1.1, 0.8, 0.9), root)
			var feather := CylinderMesh.new()
			feather.top_radius = 0.005
			feather.bottom_radius = 0.025
			feather.height = 0.5
			feather.radial_segments = 4
			var white := StandardMaterial3D.new()
			white.albedo_color = Color("d8d2c4")
			for k in 9:
				var a := k * TAU / 9
				_mesh(feather, white, Vector3(cos(a) * 0.85, 0.35, sin(a) * 0.7), Vector3(0.9, a, 0.3), Vector3.ONE, root)
		_:
			var mattress := CapsuleMesh.new()
			mattress.radius = 0.45
			mattress.height = 2.0
			var cloth := StandardMaterial3D.new()
			cloth.albedo_color = Color("8a7a56")
			_mesh(mattress, cloth, Vector3.UP * 0.18, Vector3(0, 0.3, PI / 2), Vector3(1, 1, 0.45), root)
			var stripe := TorusMesh.new()
			stripe.inner_radius = 0.44
			stripe.outer_radius = 0.47
			var red := StandardMaterial3D.new()
			red.albedo_color = Color("7a2e26")
			for x in [-0.5, 0.5]:
				_mesh(stripe, red, Vector3(x * cos(0.3), 0.18, -x * sin(0.3)), Vector3(0, 0.3, PI / 2), Vector3(1, 1, 0.45), root)

func _build_trophy(v: int, root: Node3D) -> void:
	var stump := CylinderMesh.new()
	stump.top_radius = 0.42
	stump.bottom_radius = 0.55
	stump.height = 0.7
	stump.radial_segments = 10
	_mesh(stump, _bark, Vector3.UP * 0.35, Vector3.ZERO, Vector3.ONE, root)
	match v:
		0:
			var body := CylinderMesh.new()
			body.top_radius = 0.14
			body.bottom_radius = 0.16
			body.height = 0.36
			body.radial_segments = 8
			var iron := StandardMaterial3D.new()
			iron.albedo_color = Color("2e2d2b")
			iron.metallic = 0.7
			iron.roughness = 0.5
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color("3a3428")
			glass.roughness = 0.1
			_mesh(body, glass, Vector3.UP * 0.9, Vector3.ZERO, Vector3.ONE, root)
			var roof := CylinderMesh.new()
			roof.top_radius = 0.02
			roof.bottom_radius = 0.2
			roof.height = 0.16
			roof.radial_segments = 8
			_mesh(roof, iron, Vector3.UP * 1.16, Vector3.ZERO, Vector3.ONE, root)
			var handle := TorusMesh.new()
			handle.inner_radius = 0.06
			handle.outer_radius = 0.08
			_mesh(handle, iron, Vector3.UP * 1.3, Vector3(PI / 2, 0, 0), Vector3.ONE, root)
		1:
			var bell := CylinderMesh.new()
			bell.top_radius = 0.16
			bell.bottom_radius = 0.34
			bell.height = 0.45
			bell.radial_segments = 14
			var bronze := StandardMaterial3D.new()
			bronze.albedo_color = Color("7d6234")
			bronze.metallic = 0.85
			bronze.roughness = 0.45
			_mesh(bell, bronze, Vector3(0, 0.95, 0), Vector3(0, 0, 0.35), Vector3.ONE, root)
			var crown := SphereMesh.new()
			crown.radius = 0.16
			crown.height = 0.2
			_mesh(crown, bronze, Vector3(-0.07, 1.18, 0), Vector3.ZERO, Vector3.ONE, root)
		_:
			var paper := StandardMaterial3D.new()
			paper.albedo_color = Color("c9c1ad")
			var letter := BoxMesh.new()
			letter.size = Vector3(0.32, 0.012, 0.22)
			for k in 6:
				_mesh(letter, paper, Vector3(0.02 * k, 0.71 + 0.014 * k, -0.01 * k), Vector3(0, k * 0.37, 0), Vector3.ONE, root)
			var twine := TorusMesh.new()
			twine.inner_radius = 0.14
			twine.outer_radius = 0.155
			var red := StandardMaterial3D.new()
			red.albedo_color = Color("7a2e26")
			_mesh(twine, red, Vector3(0.05, 0.76, -0.02), Vector3(PI / 2, 0, 0), Vector3(1.0, 1.0, 0.3), root)
