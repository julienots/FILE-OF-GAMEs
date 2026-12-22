extends RefCounted
## Gore de la chasse (Claude Inter, demande de Julien du 2026-12-06 : « plus gore »).
## Fonctions sans état : giclée de sang (particules), éclaboussures sur les murs, morceaux au sol,
## traces de pattes sanglantes. Violence graphique voulue par Julien (DECISIONS.md, chasse libre).
## Sang et chair texturés (tools/assets/make_gore_textures.py) ; membres découpés dans le corps même de la victime.

const DARK := Color("3a0306")
const FRESH := Color("ffffff")
const DIR := "res://kit/human/"
const HUMAN = preload("res://kit/human/human.gd")
## Cases de la planche de sang (blood_a.webp) : coin et taille, en fraction de la planche.
const CELLS := {"pool0": Rect2(0, 0, .5, .5), "pool1": Rect2(.5, 0, .5, .5), "splat0": Rect2(0, .5, .25, .25), "splat1": Rect2(.25, .5, .25, .25),
	"splat2": Rect2(.5, .5, .25, .25), "splat3": Rect2(.75, .5, .25, .25), "paw": Rect2(0, .75, .25, .25), "run": Rect2(.25, .75, .25, .25),
	"smear": Rect2(.5, .75, .25, .25), "pool2": Rect2(.75, .75, .25, .25)}

static var _mats := {}
static var _meshes := {}

static func blood_mat(col := FRESH) -> StandardMaterial3D:
	var key := "blood" + col.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(DIR + "blood_a.webp")
		m.albedo_color = col
		m.normal_enabled = true
		m.normal_texture = load(DIR + "blood_n.jpg")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.14
		m.metallic_specular = 0.6
		_mats[key] = m
	return _mats[key]

static func flesh_mat(col := Color.WHITE, scale := 1.0) -> StandardMaterial3D:
	var key := "flesh" + col.to_html() + str(scale)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(DIR + "flesh_a.jpg")
		m.albedo_color = col
		m.normal_enabled = true
		m.normal_texture = load(DIR + "flesh_n.jpg")
		m.uv1_scale = Vector3.ONE * scale
		m.roughness = 0.22
		m.metallic_specular = 0.65
		_mats[key] = m
	return _mats[key]

static func mat(col: Color, wet := true) -> StandardMaterial3D:
	var key := col.to_html() + str(wet)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.18 if wet else 0.65
		m.metallic_specular = 0.7 if wet else 0.35
		_mats[key] = m
	return _mats[key]

## Tache de sang : un carré de 1 m posé à plat (normale +Y), découpé dans la planche.
static func decal(cell: String, size: Vector2, col := FRESH) -> MeshInstance3D:
	if not _meshes.has(cell):
		var r: Rect2 = CELLS[cell]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-.5, 0, -.5), Vector3(.5, 0, -.5), Vector3(.5, 0, .5), Vector3(-.5, 0, .5)])
		a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
		a[Mesh.ARRAY_TANGENT] = PackedFloat32Array([1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1])
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		var q := ArrayMesh.new()
		q.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_meshes[cell] = q
	var m := MeshInstance3D.new()
	m.mesh = _meshes[cell]
	m.material_override = blood_mat(col)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.scale = Vector3(size.x, 1, size.y)
	m.visibility_range_end = 55.0
	return m

## Goutte pour les particules : ovale lisse, étirée dans le sens du vol.
static func _drop(size: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = size * 0.5
	s.height = size * 1.9
	s.radial_segments = 6
	s.rings = 3
	return s

## Morceau de chair : boule bosselée, trois modèles gardés en mémoire.
static func _chunk(k: int) -> ArrayMesh:
	var key := "chunk%d" % k
	if not _meshes.has(key):
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 12
		s.rings = 7
		var a := s.get_mesh_arrays()
		var n := FastNoiseLite.new()
		n.seed = 11 + k
		n.frequency = 1.1
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var d := v[i].normalized()
			v[i] = d * (0.5 + 0.34 * n.get_noise_3dv(d) + 0.12 * n.get_noise_3dv(d * 3.0)) * Vector3(1.0, 0.55, 0.75)
		a[Mesh.ARRAY_VERTEX] = v
		var st := SurfaceTool.new()
		st.create_from_arrays(a)
		st.generate_normals()
		st.generate_tangents()
		_meshes[key] = st.commit()
	return _meshes[key]

## Tube organique le long d'une courbe (boyau, côte, os).
static func tube(pts: PackedVector3Array, radii: PackedFloat32Array, sides := 7) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run := 0.0
	for i in pts.size():
		var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var x := t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		var y := t.cross(x)
		if i > 0:
			run += pts[i].distance_to(pts[i - 1])
		for j in sides + 1:
			var g := TAU * j / sides
			st.set_uv(Vector2(j / float(sides), run * 4.0))
			st.add_vertex(pts[i] + (x * cos(g) + y * sin(g)) * radii[i])
	for i in pts.size() - 1:
		for j in sides:
			var q := i * (sides + 1) + j
			for v in [q, q + sides + 1, q + 1, q + 1, q + sides + 1, q + sides + 2]:
				st.add_index(v)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

static func burst(parent: Node3D, pos: Vector3, toward: Vector3) -> CPUParticles3D:
	## Giclée au moment de la mise à mort : 80 gouttes qui jaillissent puis retombent. Se libère seule.
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 80
	p.lifetime = 1.3
	p.mesh = _drop(0.045)
	p.particle_flag_align_y = true
	p.material_override = mat(WET)
	var dir := (toward.normalized() + Vector3.UP * 1.3).normalized() if toward.length() > 0.01 else Vector3.UP
	p.direction = dir
	p.spread = 55.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 6.5
	p.gravity = Vector3(0, -13, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.8
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p

static func chunks(root: Node3D, ground: Vector3, salt: int) -> void:
	## Morceaux de chair et éclats autour du corps (positions déterministes : identiques après relecture).
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	for i in 7:
		var m := MeshInstance3D.new()
		var size := rng.randf_range(0.05, 0.13)
		m.mesh = _chunk(i % 3)
		m.material_override = flesh_mat(Color.WHITE if i % 3 == 0 else Color(0.6, 0.5, 0.5))
		m.visibility_range_end = 30.0
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.4, 1.6)
		root.add_child(m)
		m.global_position = ground + Vector3(cos(a) * d, size * 0.2 + 0.01, sin(a) * d)
		m.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
		m.scale = Vector3.ONE * size
		var ring := decal("splat%d" % (i % 4), Vector2.ONE * size * 3.5)
		root.add_child(ring)
		ring.global_position = ground + Vector3(cos(a) * d, 0.012 + 0.001 * i, sin(a) * d)

static func walls(root: Node3D, center: Vector3, salt: int, exclude: Array = []) -> int:
	## Éclaboussures sur les murs et meubles proches (rayons horizontaux), avec coulures. Renvoie leur nombre.
	var space := root.get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var made := 0
	for i in 12:
		var a := TAU * i / 12.0 + rng.randf_range(-0.2, 0.2)
		var h := rng.randf_range(0.3, 1.5)
		var from := center + Vector3(0, h, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(cos(a), rng.randf_range(-0.15, 0.25), sin(a)) * 2.6, 1)
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf(hit.normal.y) > 0.6:
			continue
		var n: Vector3 = hit.normal
		var w := rng.randf_range(0.5, 1.15)
		_stain(root, hit.position + n * 0.012, n, Vector2(w, w * rng.randf_range(0.8, 1.2)), rng.randf() * TAU, "splat%d" % (i % 4))
		# Coulures qui descendent sous la tache.
		var run := rng.randf_range(0.3, 0.9)
		_stain(root, hit.position + n * 0.014 + Vector3.DOWN * run * 0.48, n, Vector2(rng.randf_range(0.16, 0.34), run), 0.0, "run")
		made += 1
	return made

static func _stain(root: Node3D, pos: Vector3, normal: Vector3, size: Vector2, spin: float, cell: String) -> void:
	var m := decal(cell, size)
	root.add_child(m)
	# Le carré est dans le plan XZ : +Y suit la normale du mur, +Z descend.
	var y := normal.normalized()
	var x := Vector3.UP.cross(y).normalized()
	if x.length() < 0.1:
		x = Vector3.RIGHT
	m.global_transform = Transform3D(Basis(x, y, x.cross(y)) * Basis(Vector3.UP, spin) * Basis.from_scale(Vector3(size.x, 1, size.y)), pos)

static func footprint(parent: Node3D, pos: Vector3, yaw: float, left: bool, strength: float) -> MeshInstance3D:
	## Empreinte de patte sanglante, plus pâle à mesure que le sang sèche sur la créature.
	var m := decal("paw", Vector2.ONE, Color(1, 1, 1, snappedf(clampf(0.35 + 0.65 * strength, 0.0, 1.0), 0.1)))
	parent.add_child(m)
	var side := Basis(Vector3.UP, yaw) * Vector3(0.22 if left else -0.22, 0, 0)
	m.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(0.34 if left else -0.34, 1, 0.38)), pos + side + Vector3.UP * 0.02)
	return m

static func pool(root: Node3D, at: Vector3, width: float, salt: int) -> MeshInstance3D:
	## Mare de sang, de forme et d'orientation propres à chaque corps.
	var m := decal("pool%d" % (salt % 3), Vector2.ONE * width)
	root.add_child(m)
	m.position = at
	m.rotation.y = salt * 1.7
	return m

# --- v9 (Claude Inter, demande de Julien du 2026-12-07 : « encore plus gore ») ---------------------------------

const BONE := Color("e8dcc0")
const WET := Color("4d0406")

static func geyser(parent: Node3D, pos: Vector3, seconds := 2.6) -> CPUParticles3D:
	## Jet de sang qui gicle par saccades de la plaie (au rythme d'un cœur qui lâche), puis s'arrête.
	var p := CPUParticles3D.new()
	p.amount = 70
	p.lifetime = 0.9
	p.direction = Vector3(0.2, 1, 0.1)
	p.spread = 18.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	p.mesh = _drop(0.04)
	p.particle_flag_align_y = true
	p.material_override = mat(WET)
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	var t := p.create_tween()
	for k in int(seconds / 0.65):
		t.tween_property(p, "initial_velocity_max", 5.0 - k * 0.5, 0.05)
		t.tween_property(p, "initial_velocity_max", 1.2, 0.6)
	t.tween_callback(func(): p.emitting = false)
	t.tween_interval(1.0)
	t.tween_callback(p.queue_free)
	return p

static func _limb(parent: Node3D, pos: Vector3, piece: Dictionary, rng: RandomNumberGenerator, push: Vector3) -> RigidBody3D:
	## Un membre arraché, découpé dans le corps de la victime : manche, chair, os qui dépasse. Il vole, roule et s'immobilise.
	var length: float = piece["length"]
	var radius: float = piece["radius"]
	var b := RigidBody3D.new()
	b.collision_layer = 0
	b.collision_mask = 1
	b.mass = 2.0
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius * 0.8
	cap.height = maxf(length, radius * 2.2)
	shape.shape = cap
	shape.rotation.x = PI * 0.5
	b.add_child(shape)
	var m := MeshInstance3D.new()
	m.mesh = piece["mesh"]
	m.set_surface_override_material(0, piece["material"])
	if m.mesh.get_surface_count() > 1:
		m.set_surface_override_material(1, flesh_mat(Color.WHITE, 1.5))
	b.add_child(m)
	var bone := MeshInstance3D.new()
	if not _meshes.has("bone"):
		_meshes["bone"] = tube(PackedVector3Array([Vector3(0, 0, .06), Vector3(.002, .002, 0), Vector3(-.002, .004, -.045), Vector3(.003, .001, -.072), Vector3(.004, 0, -.078)]), PackedFloat32Array([.013, .012, .0125, .009, .001]), 7)
	bone.mesh = _meshes["bone"]
	bone.material_override = mat(BONE, false)
	bone.position.z = -length * 0.5
	b.add_child(bone)
	# Le sang qui s'écoule du moignon pendant le vol.
	var trail := CPUParticles3D.new()
	trail.amount = 20
	trail.lifetime = 0.7
	trail.gravity = Vector3(0, -9, 0)
	trail.initial_velocity_min = 0.2
	trail.initial_velocity_max = 0.8
	trail.spread = 40.0
	trail.mesh = _drop(0.03)
	trail.particle_flag_align_y = true
	trail.material_override = mat(WET)
	trail.local_coords = false
	trail.position.z = -length * 0.5
	b.add_child(trail)
	parent.add_child(b)
	b.global_position = pos
	b.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)
	b.apply_central_impulse(push * b.mass)
	b.apply_torque_impulse(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.6)
	var t := b.create_tween()
	t.tween_interval(1.8)
	t.tween_callback(func(): trail.emitting = false)
	t.tween_interval(3.0)
	t.tween_callback(func(): b.freeze = true)
	t.tween_interval(80.0)
	t.tween_callback(b.queue_free)
	return b

static func dismember(parent: Node3D, pos: Vector3, toward: Vector3, salt: int, victim: Node3D = null) -> Array:
	## Mise à mort brutale : un bras et un avant-bras arrachés qui volent, plus des éclats d'os. Renvoie les membres.
	## victim : l'habitant (kit/human) à qui on les arrache ; sinon, ceux d'un paysan.
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var dir := toward.normalized() if toward.length() > 0.01 else Vector3.FORWARD
	var out := []
	var pieces: Array = victim.tear(["upperarm_l", "lowerarm_r"]) if victim else HUMAN.spare_limbs()
	for k in pieces.size():
		var side := Vector3(-dir.z, 0, dir.x) * rng.randf_range(-1.0, 1.0)
		var push := (dir * rng.randf_range(2.5, 4.5) + side * 2.0 + Vector3.UP * rng.randf_range(3.0, 5.0))
		out.append(_limb(parent, pos + Vector3.UP * (1.2 - k * 0.3), pieces[k], rng, push))
	for k in 5:
		var shard := MeshInstance3D.new()
		if not _meshes.has("shard"):
			_meshes["shard"] = tube(PackedVector3Array([Vector3(0, 0, -.5), Vector3(.02, .03, -.3), Vector3(0, .05, .1), Vector3(.03, 0, .5)]), PackedFloat32Array([.02, .12, .09, .01]), 5)
		shard.mesh = _meshes["shard"]
		shard.material_override = mat(BONE, false)
		shard.scale = Vector3.ONE * rng.randf_range(0.05, 0.11)
		shard.visibility_range_end = 20.0
		parent.add_child(shard)
		var a := rng.randf() * TAU
		shard.global_position = pos + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.6, 2.0) + Vector3.UP * 0.012
		shard.rotation.y = rng.randf() * TAU
	return out

static func entrails(root: Node3D, pos: Vector3, salt: int) -> void:
	## Entrailles répandues après un festin : boyau déroulé, caillots, côtes à nu, morceaux sombres.
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	var p := Vector3(0, 0.10, 0)
	var heading := rng.randf() * TAU
	for i in 54:
		heading += rng.randf_range(-0.75, 0.75) + 0.12 * sin(i * 0.35)
		pts.append(p)
		radii.append(0.024 + 0.006 * sin(i * 1.7) + rng.randf_range(-0.002, 0.002))
		p += Vector3(cos(heading), 0, sin(heading)) * 0.05
		p.y = 0.026 + 0.05 * maxf(0.0, 1.0 - i / 14.0) + 0.012 * sin(i * 0.6) + (0.035 if Vector2(p.x, p.z).length() < 0.18 and i > 14 else 0.0)
	var gut := MeshInstance3D.new()
	gut.mesh = tube(pts, radii, 7)
	gut.material_override = flesh_mat(Color(1.0, 0.72, 0.70), 0.7)
	gut.visibility_range_end = 40.0
	root.add_child(gut)
	gut.global_position = pos
	if not _meshes.has("clot"):
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 0.7
		s.radial_segments = 10
		s.rings = 5
		_meshes["clot"] = s
	for i in 11:
		var m := MeshInstance3D.new()
		m.mesh = _meshes["clot"]
		m.material_override = flesh_mat(Color(0.55, 0.40, 0.42))
		m.visibility_range_end = 30.0
		root.add_child(m)
		var a := rng.randf() * TAU
		m.global_position = pos + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.45) + Vector3.UP * 0.03
		m.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, 0)
		m.scale = Vector3(rng.randf_range(0.05, 0.11), rng.randf_range(0.03, 0.06), rng.randf_range(0.04, 0.09))
	if not _meshes.has("rib"):
		var rp := PackedVector3Array()
		var rr := PackedFloat32Array()
		for i in 9:
			var g := -0.35 + 2.1 * i / 8.0
			rp.append(Vector3(sin(g) * 0.14, cos(g) * 0.12, -0.05 * i / 8.0))
			rr.append(0.0085 - 0.0035 * absf(i / 4.0 - 1.0))
		_meshes["rib"] = tube(rp, rr, 6)
	for k in 6:
		var rib := MeshInstance3D.new()
		rib.mesh = _meshes["rib"]
		rib.material_override = mat(BONE, false)
		rib.visibility_range_end = 30.0
		root.add_child(rib)
		rib.global_position = pos + Vector3(-0.02 + (k % 2) * 0.04, 0.10, -0.12 + k * 0.045)
		rib.rotation = Vector3(0.15, PI * (k % 2), rng.randf_range(-0.12, 0.12))
	var m2 := pool(root, Vector3.ZERO, 1.3, salt)
	m2.global_position = pos + Vector3.UP * 0.018
	chunks(root, pos, salt + 7)
