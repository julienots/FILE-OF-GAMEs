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

static func burst(parent: Node3D, pos: Vector3, toward: Vector3) -> CPUParticles3D:
	## Giclée au moment de la mise à mort : 80 gouttes qui jaillissent puis retombent. Se libère seule.
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 80
	p.lifetime = 1.3
	var drop := BoxMesh.new()
	drop.size = Vector3(0.05, 0.05, 0.05)
	p.mesh = drop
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
		var b := BoxMesh.new()
		b.size = Vector3(rng.randf_range(0.05, 0.16), rng.randf_range(0.03, 0.08), rng.randf_range(0.05, 0.14))
		m.mesh = b
		m.material_override = mat(FLESH if i % 3 == 0 else DARK)
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.4, 1.6)
		root.add_child(m)
		m.global_position = ground + Vector3(cos(a) * d, b.size.y * 0.5 + 0.01, sin(a) * d)
		m.rotation = Vector3(0, rng.randf() * TAU, rng.randf_range(-0.3, 0.3))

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
		_stain(root, hit.position + n * 0.012, n, Vector2(w, t), rng.randf() * TAU, DARK if i % 2 else FRESH)
		# Coulure qui descend sous la tache.
		var run := rng.randf_range(0.25, 0.9)
		_stain(root, hit.position + n * 0.013 + Vector3.DOWN * run * 0.5, n, Vector2(0.04, run), 0.0, DARK)
		made += 1
	return made

static func _stain(root: Node3D, pos: Vector3, normal: Vector3, size: Vector2, spin: float, col: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(size.x, size.y, 0.006)
	m.mesh = b
	m.material_override = mat(col)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)
	var z := normal.normalized()
	var x := Vector3.UP.cross(z).normalized()
	if x.length() < 0.1:
		x = Vector3.RIGHT
	var y := z.cross(x)
	m.global_transform = Transform3D(Basis(x, y, z) * Basis(Vector3.BACK, spin), pos)

static func footprint(parent: Node3D, pos: Vector3, yaw: float, left: bool, strength: float) -> MeshInstance3D:
	## Empreinte de patte sanglante, plus pâle à mesure que le sang sèche sur la créature.
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.2, 0.008, 0.3)
	m.mesh = b
	var c := DARK.lerp(Color("2a1a18"), 1.0 - strength)
	m.material_override = mat(Color(c, 1.0))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	var drop := BoxMesh.new()
	drop.size = Vector3(0.045, 0.045, 0.045)
	p.mesh = drop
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
		cy.radial_segments = 7
		cy.rings = 1
		m.mesh = cy
		m.material_override = mat(part[2], false)
		m.rotation.x = PI * 0.5
		m.position.z = z + part[0] * 0.5
		z += part[0]
		b.add_child(m)
	var stump := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.height = 0.04
	disc.top_radius = radius * 1.1
	disc.bottom_radius = radius * 1.1
	disc.radial_segments = 7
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
	bc.radial_segments = 5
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
	var dm := BoxMesh.new()
	dm.size = Vector3(0.035, 0.035, 0.035)
	trail.mesh = dm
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
		var bx := BoxMesh.new()
		bx.size = Vector3(0.03, 0.03, rng.randf_range(0.06, 0.14))
		shard.mesh = bx
		shard.material_override = mat(BONE, false)
		parent.add_child(shard)
		var a := rng.randf() * TAU
		shard.global_position = pos + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.6, 2.0) + Vector3.UP * 0.02
		shard.rotation.y = rng.randf() * TAU
	return out

static func entrails(root: Node3D, pos: Vector3, salt: int) -> void:
	## Entrailles répandues après un festin : boyaux en chapelet, côtes à nu, morceaux sombres.
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var p := pos + Vector3.UP * 0.06
	var heading := rng.randf() * TAU
	for i in 14:
		heading += rng.randf_range(-0.9, 0.9)
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = rng.randf_range(0.06, 0.1)
		s.height = s.radius * 1.6
		s.radial_segments = 6
		s.rings = 3
		m.mesh = s
		m.material_override = mat(GUT if i % 3 else FRESH)
		root.add_child(m)
		m.global_position = p
		p += Vector3(cos(heading), 0, sin(heading)) * 0.13
	for k in 5:
		var rib := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.height = 0.45
		c.top_radius = 0.018
		c.bottom_radius = 0.022
		c.radial_segments = 4
		rib.mesh = c
		rib.material_override = mat(BONE, false)
		root.add_child(rib)
		rib.global_position = pos + Vector3(-0.3 + k * 0.13, 0.22, 0.1)
		rib.rotation = Vector3(0.6, 0, 0.5)
	chunks(root, pos, salt + 7)
