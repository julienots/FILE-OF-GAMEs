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
