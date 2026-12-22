extends RefCounted
## Gore de la chasse (Claude Inter, demande de Julien du 2026-12-06 : « plus gore »).
## Fonctions sans état : giclée de sang (particules), éclaboussures sur les murs, morceaux au sol,
## traces de pattes sanglantes. Violence graphique voulue par Julien (DECISIONS.md, chasse libre).

const DARK := Color("3a0306")
const FRESH := Color("6a070c")
const FLESH := Color("8a3a3c")

static var _mats := {}

static func mat(col: Color, wet := true) -> StandardMaterial3D:
	var key := col.to_html() + str(wet)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.2 if wet else 0.8
		m.metallic_specular = 0.75 if wet else 0.3
		_mats[key] = m
	return _mats[key]

enum { SPLAT, POOL, RUN, PAW, SMEAR }
static var _stains := {}
static var _lumps: Array[Mesh] = []
static var _drop: SphereMesh

static func stain_mat(col: Color, forme := SPLAT) -> ShaderMaterial:
	## Sang à contour irrégulier (kit/blood.gdshader).
	var key := col.to_html() + str(forme)
	if not _stains.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://kit/blood.gdshader")
		m.set_shader_parameter("teinte", col)
		m.set_shader_parameter("forme", forme)
		_stains[key] = m
	return _stains[key]

static func flat(size: Vector2, col: Color, forme := SPLAT) -> MeshInstance3D:
	## Tache à plat (plan XZ, face vers le haut), à poser à un ou deux centimètres du sol.
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = size
	m.mesh = q
	m.material_override = stain_mat(col, forme)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

static func lump(i: int) -> Mesh:
	## Trois lambeaux de chair bosselés, partagés par tous les corps.
	if _lumps.is_empty():
		var noise := FastNoiseLite.new()
		noise.frequency = 0.9
		for k in 3:
			noise.seed = 40 + k
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var at := func(a: int, b: int) -> Vector3:
				var u := TAU * (a % 9) / 9.0
				var v := PI * (b / 5.0 - 0.5)
				var d := Vector3(cos(u) * cos(v), sin(v), sin(u) * cos(v))
				return d * (0.36 + 0.42 * absf(noise.get_noise_3dv(d * 1.6)) + 0.14 * noise.get_noise_3dv(d * 5.0))
			for b in 5:
				for a in 9:
					for q in [[a, b], [a + 1, b + 1], [a, b + 1], [a, b], [a + 1, b], [a + 1, b + 1]]:
						st.add_vertex(at.call(q[0], q[1]))
			st.index()
			st.generate_normals()
			_lumps.append(st.commit())
	return _lumps[i % 3]

static func drop_mesh() -> SphereMesh:
	if _drop == null:
		_drop = SphereMesh.new()
		_drop.radius = 0.024
		_drop.height = 0.062
		_drop.radial_segments = 6
		_drop.rings = 3
	return _drop

static func burst(parent: Node3D, pos: Vector3, toward: Vector3) -> CPUParticles3D:
	## Giclée au moment de la mise à mort : 80 gouttes qui jaillissent puis retombent. Se libère seule.
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 80
	p.lifetime = 1.3
	p.mesh = drop_mesh()
	p.particle_flag_align_y = true
	p.material_override = mat(FRESH)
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
		var size := Vector3(rng.randf_range(0.06, 0.18), rng.randf_range(0.04, 0.09), rng.randf_range(0.06, 0.16))
		m.mesh = lump(i)
		m.material_override = mat(FLESH if i % 3 == 0 else DARK)
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.4, 1.6)
		root.add_child(m)
		m.global_position = ground + Vector3(cos(a) * d, size.y * 0.35, sin(a) * d)
		m.rotation = Vector3(0, rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
		m.scale = size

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
		var w := rng.randf_range(0.25, 0.8)
		var t := rng.randf_range(0.18, 0.6)
		_stain(root, hit.position + n * 0.012, n, Vector2(maxf(w, t), maxf(w, t)) * 1.5, rng.randf() * TAU, DARK if i % 2 else FRESH)
		# Coulure qui descend sous la tache.
		var run := rng.randf_range(0.25, 0.9)
		_stain(root, hit.position + n * 0.013 + Vector3.DOWN * run * 0.5, n, Vector2(0.09, run), 0.0, DARK, RUN)
		made += 1
	return made

static func _stain(root: Node3D, pos: Vector3, normal: Vector3, size: Vector2, spin: float, col: Color, forme := SPLAT) -> void:
	var m := flat(size, col, forme)
	root.add_child(m)
	var z := normal.normalized()
	var x := Vector3.UP.cross(z).normalized()
	if x.length() < 0.1:
		x = Vector3.RIGHT
	var y := z.cross(x)
	m.global_transform = Transform3D(Basis(x, z, -y) * Basis(Vector3.UP, spin), pos)

static func footprint(parent: Node3D, pos: Vector3, yaw: float, left: bool, strength: float) -> MeshInstance3D:
	## Empreinte de patte sanglante, plus pâle à mesure que le sang sèche sur la créature.
	var c := DARK.lerp(Color("2a1a18"), 1.0 - strength)
	c.a = lerpf(0.35, 1.0, strength)
	var m := flat(Vector2(0.3, 0.36), Color(snappedf(c.r, 0.02), snappedf(c.g, 0.02), snappedf(c.b, 0.02), snappedf(c.a, 0.1)), PAW)
	parent.add_child(m)
	var side := Basis(Vector3.UP, yaw) * Vector3(0.22 if left else -0.22, 0, 0)
	m.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos + side + Vector3.UP * 0.02)
	return m

# --- v9 (Claude Inter, demande de Julien du 2026-12-07 : « encore plus gore ») ---------------------------------

const BONE := Color("e8dcc0")
const GUT := Color("a8545a")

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
	p.mesh = drop_mesh()
	p.particle_flag_align_y = true
	p.material_override = mat(FRESH)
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

static func _limb(parent: Node3D, pos: Vector3, length: float, radius: float, skin: Color, sleeve: Color, rng: RandomNumberGenerator, push: Vector3) -> RigidBody3D:
	## Un membre arraché : manche, chair, os qui dépasse, moignon rouge. Il vole, roule et s'immobilise.
	var b := RigidBody3D.new()
	b.collision_layer = 0
	b.collision_mask = 1
	b.mass = 2.0
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = maxf(length, radius * 2.2)
	shape.shape = cap
	shape.rotation.x = PI * 0.5
	b.add_child(shape)
	var parts := [[length * 0.55, radius * 1.15, sleeve], [length * 0.45, radius, skin]]
	var z := -length * 0.5
	for part in parts:
		var m := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.height = part[0]
		cy.top_radius = part[1]
		cy.bottom_radius = part[1] * 0.9
		cy.radial_segments = 12
		cy.rings = 1
		m.mesh = cy
		m.material_override = mat(part[2], false)
		m.rotation.x = PI * 0.5
		m.position.z = z + part[0] * 0.5
		z += part[0]
		b.add_child(m)
	var hand := MeshInstance3D.new()
	hand.mesh = lump(1)
	hand.material_override = mat(skin, false)
	hand.scale = Vector3(radius * 2.4, radius * 1.2, radius * 3.2)
	hand.position.z = length * 0.5 + radius * 0.9
	b.add_child(hand)
	var stump := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.height = 0.04
	disc.top_radius = radius * 1.1
	disc.bottom_radius = radius * 1.1
	disc.radial_segments = 12
	stump.mesh = disc
	stump.material_override = mat(FRESH)
	stump.rotation.x = PI * 0.5
	stump.position.z = -length * 0.5
	b.add_child(stump)
	var bone := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.height = 0.12
	bc.top_radius = radius * 0.3
	bc.bottom_radius = radius * 0.35
	bc.radial_segments = 8
	bone.mesh = bc
	bone.material_override = mat(BONE, false)
	bone.rotation.x = PI * 0.5
	bone.position.z = -length * 0.5 - 0.06
	b.add_child(bone)
	# Le sang qui s'écoule du moignon pendant le vol.
	var trail := CPUParticles3D.new()
	trail.amount = 20
	trail.lifetime = 0.7
	trail.gravity = Vector3(0, -9, 0)
	trail.initial_velocity_min = 0.2
	trail.initial_velocity_max = 0.8
	trail.spread = 40.0
	trail.mesh = drop_mesh()
	trail.material_override = mat(FRESH)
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

static func dismember(parent: Node3D, pos: Vector3, toward: Vector3, salt: int, skin: Color, coat: Color) -> Array:
	## Mise à mort brutale : un bras et un avant-bras arrachés qui volent, plus des éclats d'os. Renvoie les membres.
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var dir := toward.normalized() if toward.length() > 0.01 else Vector3.FORWARD
	var out := []
	for k in 2:
		var side := Vector3(-dir.z, 0, dir.x) * rng.randf_range(-1.0, 1.0)
		var push := (dir * rng.randf_range(2.5, 4.5) + side * 2.0 + Vector3.UP * rng.randf_range(3.0, 5.0))
		out.append(_limb(parent, pos + Vector3.UP * (1.2 - k * 0.3), 0.62 - k * 0.18, 0.07, skin, coat, rng, push))
	for k in 5:
		var shard := MeshInstance3D.new()
		var bx := PrismMesh.new()
		bx.size = Vector3(0.028, rng.randf_range(0.07, 0.15), 0.016)
		shard.mesh = bx
		shard.material_override = mat(BONE, false)
		parent.add_child(shard)
		var a := rng.randf() * TAU
		shard.global_position = pos + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.6, 2.0) + Vector3.UP * 0.02
		shard.rotation = Vector3(PI * 0.5 + rng.randf_range(-0.2, 0.2), rng.randf() * TAU, 0)
	return out

static func entrails(root: Node3D, pos: Vector3, salt: int) -> void:
	## Entrailles répandues après un festin : boyaux en chapelet, côtes à nu, morceaux sombres.
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var p := pos + Vector3.UP * 0.06
	var heading := rng.randf() * TAU
	var way: Array[Vector3] = []
	for i in 22:
		heading += rng.randf_range(-1.1, 1.1)
		way.append(p + Vector3.UP * (0.05 * absf(sin(i * 1.7))))
		p += Vector3(cos(heading), 0, sin(heading)) * 0.09
	var gut := MeshInstance3D.new()
	gut.mesh = _tube(way, 0.045)
	gut.material_override = mat(GUT)
	root.add_child(gut)
	gut.global_transform = Transform3D.IDENTITY
	var under := flat(Vector2(2.6, 2.2), DARK, POOL)
	root.add_child(under)
	under.global_position = pos + Vector3.UP * 0.022
	# Cage ouverte : côtes courbes plantées de part et d'autre de l'échine.
	for k in 5:
		for side in [-1.0, 1.0]:
			var arc: Array[Vector3] = []
			for q in 6:
				var a := q / 5.0 * 1.9
				arc.append(pos + Vector3(side * sin(a) * (0.17 + 0.015 * k), 0.03 + (1.0 - cos(a)) * 0.17, -0.3 + k * 0.12 + 0.05 * sin(a)))
			var rib := MeshInstance3D.new()
			rib.mesh = _tube(arc, 0.012)
			rib.material_override = mat(BONE, false)
			root.add_child(rib)
			rib.global_transform = Transform3D.IDENTITY
	chunks(root, pos, salt + 7)

static func _tube(way: Array[Vector3], radius: float) -> ArrayMesh:
	## Boyau continu, renflé par endroits, le long d'une suite de points (repère du monde).
	var curve := Curve3D.new()
	for i in way.size():
		var t: Vector3 = (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) * 0.25
		curve.add_point(way[i], -t, t)
	var rows := way.size() * 3
	var step := curve.get_baked_length() / rows
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows + 1:
		var c := curve.sample_baked(i * step)
		var dir := (curve.sample_baked(minf((i + 1) * step, curve.get_baked_length())) - curve.sample_baked(maxf((i - 1) * step, 0.0))).normalized()
		var x := dir.cross(Vector3.UP).normalized()
		var y := x.cross(dir)
		var r := radius * (0.8 + 0.35 * absf(sin(i * 0.9))) * smoothstep(0.0, 2.0, minf(i, rows - i) + 0.3)
		for k in 9:
			var a := TAU * k / 8.0
			st.set_normal(x * cos(a) + y * sin(a))
			st.add_vertex(c + (x * cos(a) + y * sin(a)) * r)
	for i in rows:
		for k in 8:
			var o := i * 9 + k
			for v in [o, o + 1, o + 10, o, o + 10, o + 9]:
				st.add_index(v)
	return st.commit()
