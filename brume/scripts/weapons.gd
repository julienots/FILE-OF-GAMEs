class_name Weapons
extends Node3D
## The active boat's weapon: assisted aiming (turret follows the nearest creature in its arc),
## ballistic harpoons and shells, or a signal flare on unarmed boats.

signal fired(kind: String)
signal impact(kind: String, hit: bool, pos: Vector3)

var boat: Boat
var director: Node
var kind := "flare"
var reload := 0.0 # seconds left
var reload_time := 1.0
var target: Node3D = null
var _gun_base := Basis()
var _barrel_base := Basis()
var _gun_yaw := 0.0
var _gun_pitch := 0.0
var _recoil := 0.0

func setup(b: Boat) -> void:
	boat = b
	kind = Game.weapon_id(b.boat_id)
	reload_time = Game.weapon_reload(b.boat_id)
	reload = 0.0
	target = null
	_gun_yaw = 0.0
	_gun_pitch = 0.0
	if boat.gun:
		_gun_base = boat.gun.basis
	if boat.gun_barrel:
		_barrel_base = boat.gun_barrel.basis

func range_m() -> float:
	return float(Game.WEAPONS[kind]["range"])

func arc() -> float:
	return deg_to_rad(150.0) if kind == "cannon" else deg_to_rad(110.0)

func ready_fraction() -> float:
	return 1.0 - clampf(reload / maxf(reload_time, 0.01), 0.0, 1.0)

## Can the fire button be pressed now?
func can_fire() -> bool:
	if reload > 0.0 or boat == null:
		return false
	if kind == "flare":
		return true
	return target != null

func muzzle_pos() -> Vector3:
	if boat.muzzle:
		return boat.muzzle.global_position
	return boat.to_global(Vector3(0, 1.1 * boat.hs.y, 2.2 * boat.hs.z))

func _process(delta: float) -> void:
	if boat == null:
		return
	var dt := clampf(delta, 0.0, 0.1)
	reload = maxf(reload - dt, 0.0)
	_recoil = move_toward(_recoil, 0.0, dt * 3.0)
	target = null
	if kind != "flare" and director:
		var best := range_m()
		var fwd := boat.forward()
		for t in director.targets():
			var d: Vector3 = t.aim_point() - boat.global_position
			var fl := Vector2(d.x, d.z)
			if fl.length() > best:
				continue
			var ang := absf(Vector2(fwd.x, fwd.z).angle_to(fl))
			if ang > arc():
				continue
			best = fl.length()
			target = t
	# turret follows the target (or returns to rest)
	var want_yaw := 0.0
	var want_pitch := 0.0
	if target:
		var sol := _solve(target)
		var lp := boat.to_local(sol[0])
		want_yaw = atan2(lp.x, lp.z)
		want_pitch = sol[1]
	_gun_yaw = rotate_toward(_gun_yaw, want_yaw, dt * 1.8)
	_gun_pitch = move_toward(_gun_pitch, want_pitch, dt * 0.8)
	if boat.gun:
		boat.gun.basis = _gun_base * Basis(Vector3.UP, _gun_yaw)
	if boat.gun_barrel:
		boat.gun_barrel.basis = _barrel_base * Basis(Vector3.RIGHT, -_gun_pitch)
		boat.gun_barrel.position = boat.gun_barrel.position # recoil handled visually by the shake

func _speed() -> float:
	return 90.0 if kind == "cannon" else 42.0

## Lead the target: returns [aim point, elevation angle].
func _solve(t: Node3D) -> Array:
	var v := _speed()
	var from := muzzle_pos()
	var p: Vector3 = t.aim_point()
	var tv := Vector3.ZERO
	if t.get("heading") != null and t.get("speed") != null:
		var h: float = t.get("heading")
		tv = Vector3(sin(h), 0, cos(h)) * float(t.get("speed"))
	for _i in 2:
		var tt := Vector2(p.x - from.x, p.z - from.z).length() / v
		p = t.aim_point() + tv * tt
	var d := Vector2(p.x - from.x, p.z - from.z).length()
	var dy := p.y - from.y
	var g := 9.8
	var s := clampf(g * d / (v * v), -1.0, 1.0)
	var elev := 0.5 * asin(s) + atan2(dy, maxf(d, 0.1))
	return [p, elev]

func fire() -> bool:
	if not can_fire():
		return false
	reload = reload_time
	if kind == "flare":
		_launch_flare()
		fired.emit(kind)
		return true
	var sol := _solve(target)
	var from := muzzle_pos()
	var aim: Vector3 = sol[0]
	var flat := Vector3(aim.x - from.x, 0, aim.z - from.z).normalized()
	var elev: float = sol[1]
	var v := _speed()
	var vel := flat * cos(elev) * v + Vector3.UP * sin(elev) * v + Vector3(boat.vel.x, 0, boat.vel.z)
	var pr := Projectile.new()
	pr.kind = kind
	pr.vel = vel
	pr.director = director
	pr.weapons = self
	pr.damage = Game.weapon_damage(boat.boat_id)
	pr.origin_node = boat.muzzle if boat.muzzle else boat
	get_parent().add_child(pr)
	pr.global_position = from
	pr.build()
	if kind == "cannon":
		Fx.smoke(get_parent(), from, flat + Vector3.UP * 0.2, 1.6)
		boat.apply_impulse(-flat * 900.0)
	else:
		Fx.smoke(get_parent(), from, flat, 0.5)
	_recoil = 1.0
	fired.emit(kind)
	return true

func _launch_flare() -> void:
	var f := Flare.new()
	get_parent().add_child(f)
	f.global_position = boat.global_position + Vector3(0, 1.6 * boat.hs.y, 0)
	f.vel = Vector3(boat.vel.x * 0.5, 26.0, boat.vel.z * 0.5)
	f.build()
	if director:
		director.flare(boat.global_position)

# ------------------------------------------------------------------ projectiles
class Projectile extends Node3D:
	var kind := "harpoon"
	var vel := Vector3.ZERO
	var damage := 30.0
	var director: Node
	var weapons: Node
	var origin_node: Node3D
	var life := 0.0
	var _rope: MeshInstance3D
	var _im: ImmediateMesh

	func build() -> void:
		var mi := MeshInstance3D.new()
		var m := StandardMaterial3D.new()
		if kind == "cannon":
			var sm := SphereMesh.new()
			sm.radius = 0.09
			sm.height = 0.18
			sm.radial_segments = 8
			sm.rings = 4
			mi.mesh = sm
			m.albedo_color = Color(1.0, 0.75, 0.4)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.6, 0.25)
			m.emission_energy_multiplier = 3.0
		else:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.025
			cm.bottom_radius = 0.03
			cm.height = 1.3
			cm.radial_segments = 6
			mi.mesh = cm
			mi.rotation.x = PI * 0.5
			m.albedo_color = Color(0.32, 0.3, 0.28)
			m.metallic = 0.8
			m.roughness = 0.4
			# rope back to the gun
			_im = ImmediateMesh.new()
			_rope = MeshInstance3D.new()
			_rope.mesh = _im
			_rope.top_level = true
			var rm := StandardMaterial3D.new()
			rm.albedo_color = Color(0.55, 0.48, 0.36)
			rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_rope.material_override = rm
			add_child(_rope)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	func _process(delta: float) -> void:
		var dt := clampf(delta, 0.0, 0.05)
		life += dt
		var steps := 3
		for _s in steps:
			var sdt := dt / steps
			vel += Vector3(0, -9.8, 0) * sdt
			global_position += vel * sdt
			if vel.length() > 0.1:
				look_at(global_position + vel, Vector3.UP)
			# creature hit
			if director:
				for t in director.targets():
					if (t.aim_point() as Vector3).distance_to(global_position) < float(t.hit_radius()):
						t.take_damage(damage, global_position)
						Fx.splash(get_parent(), global_position, 2.5 if kind == "cannon" else 1.0)
						if weapons:
							weapons.impact.emit(kind, true, global_position)
						queue_free()
						return
			var wy := Ocean.height(global_position.x, global_position.z)
			if global_position.y < wy or life > 6.0:
				Fx.splash(get_parent(), global_position, 2.6 if kind == "cannon" else 0.8)
				if weapons:
					weapons.impact.emit(kind, false, global_position)
				queue_free()
				return
		if _im and is_instance_valid(origin_node):
			_im.clear_surfaces()
			_im.surface_begin(Mesh.PRIMITIVE_LINES)
			var a := origin_node.global_position
			var b := global_position
			var n := 10
			for i in n:
				var t0 := float(i) / n
				var t1 := float(i + 1) / n
				var sag0 := sin(t0 * PI) * 0.8
				var sag1 := sin(t1 * PI) * 0.8
				_im.surface_add_vertex(a.lerp(b, t0) - Vector3(0, sag0, 0))
				_im.surface_add_vertex(a.lerp(b, t1) - Vector3(0, sag1, 0))
			_im.surface_end()

class Flare extends Node3D:
	var vel := Vector3.ZERO
	var life := 0.0
	var _light: OmniLight3D
	var _glow: MeshInstance3D

	func build() -> void:
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.25, 0.12)
		_light.light_energy = 6.0
		_light.omni_range = 70.0
		add_child(_light)
		_glow = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 8
		sm.rings = 4
		_glow.mesh = sm
		var gm := ShaderMaterial.new()
		gm.shader = preload("res://shaders/glow.gdshader")
		gm.set_shader_parameter("intensity", 2.5)
		gm.set_shader_parameter("glow_color", Color(1.0, 0.3, 0.15))
		_glow.material_override = gm
		_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_glow)

	func _process(delta: float) -> void:
		var dt := clampf(delta, 0.0, 0.05)
		life += dt
		# rises, then drifts down under its little parachute
		if vel.y > -1.5:
			vel.y -= 14.0 * dt
		vel.x *= 1.0 - dt * 0.5
		vel.z *= 1.0 - dt * 0.5
		global_position += vel * dt
		var flick := 0.85 + 0.15 * sin(life * 37.0) * sin(life * 13.0)
		_light.light_energy = 6.0 * flick * clampf((14.0 - life) / 3.0, 0.0, 1.0)
		if life > 14.0:
			queue_free()
