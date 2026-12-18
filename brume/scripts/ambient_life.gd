class_name AmbientLife
extends Node3D
## Harmless sea life: a pod of porpoises that rides the bow wave on calm days, and lantern
## jellyfish glowing at the surface at night.

signal seen(kind: String)

const PORPOISES := 3
const JELLIES := 14

var boat: Boat
var weather: Node
var director: Node
var _pods: Array = [] # {node, side, lead, phase, speed}
var _jellies: Array = [] # {node, mat, off, phase}
var _pod_on := 0.0
var _t := 0.0
var _seen_p := false
var _seen_j := false
var _rng := RandomNumberGenerator.new()

func build() -> void:
	_rng.seed = 515
	var pm := _porpoise_mesh()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.28
	mat.metallic_specular = 0.6
	for i in PORPOISES:
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_pods.append({"node": mi, "side": -1.0 if i % 2 == 0 else 1.0, "lead": 1.5 + i * 2.2, "phase": _rng.randf() * TAU, "lat": 2.2 + _rng.randf() * 1.5})
	var jm := _jelly_mesh()
	for i in JELLIES:
		var mi := MeshInstance3D.new()
		mi.mesh = jm
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.55, 0.8, 1.0, 0.45)
		m.emission_enabled = true
		m.emission = Color(0.35, 0.75, 1.0) if i % 3 != 0 else Color(0.75, 0.45, 1.0)
		m.emission_energy_multiplier = 0.0
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		var a := _rng.randf() * TAU
		_jellies.append({"node": mi, "mat": m, "off": Vector3(cos(a), 0, sin(a)) * _rng.randf_range(8.0, 40.0), "phase": _rng.randf() * TAU, "world": Vector3.ZERO})

func _porpoise_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var L := 1.7
	var rings := 12
	var sides := 10
	for i in rings:
		for j in sides:
			var t0 := float(i) / rings
			var t1 := float(i + 1) / rings
			var a0 := TAU * j / sides
			var a1 := TAU * (j + 1) / sides
			var r0 := 0.24 * pow(sin(PI * clampf(t0 * 0.95 + 0.03, 0.0, 1.0)), 0.75)
			var r1 := 0.24 * pow(sin(PI * clampf(t1 * 0.95 + 0.03, 0.0, 1.0)), 0.75)
			var z0 := L * (0.5 - t0)
			var z1 := L * (0.5 - t1)
			var q := [Vector3(cos(a0) * r0, sin(a0) * r0 * 0.9, z0), Vector3(cos(a0) * r1, sin(a0) * r1 * 0.9, z1),
				Vector3(cos(a1) * r1, sin(a1) * r1 * 0.9, z1), Vector3(cos(a1) * r0, sin(a1) * r0 * 0.9, z0)]
			for k in [0, 1, 2, 0, 2, 3]:
				var v: Vector3 = q[k]
				st.set_color(Color(0.18, 0.2, 0.23).lerp(Color(0.75, 0.76, 0.78), smoothstep(0.02, -0.12, v.y)))
				st.add_vertex(v)
	var dark := Color(0.15, 0.17, 0.2)
	for tri in [[Vector3(0, 0.18, 0.05), Vector3(0, 0.42, -0.12), Vector3(0, 0.18, -0.3)],
			[Vector3(0, 0, -0.78), Vector3(0.32, 0.02, -0.95), Vector3(0, 0, -0.86)],
			[Vector3(0, 0, -0.78), Vector3(-0.32, 0.02, -0.95), Vector3(0, 0, -0.86)],
			[Vector3(0.16, -0.08, 0.3), Vector3(0.38, -0.2, 0.12), Vector3(0.16, -0.1, 0.18)],
			[Vector3(-0.16, -0.08, 0.3), Vector3(-0.38, -0.2, 0.12), Vector3(-0.16, -0.1, 0.18)]]:
		for v in tri:
			st.set_color(dark)
			st.add_vertex(v)
		for v in [tri[0], tri[2], tri[1]]:
			st.set_color(dark)
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _jelly_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 14
	var rings := 5
	for i in rings:
		for j in sides:
			var p0 := float(i) / rings * PI * 0.5
			var p1 := float(i + 1) / rings * PI * 0.5
			var a0 := TAU * j / sides
			var a1 := TAU * (j + 1) / sides
			var q := [Vector3(sin(p0) * cos(a0), cos(p0) * 0.7, sin(p0) * sin(a0)), Vector3(sin(p1) * cos(a0), cos(p1) * 0.7, sin(p1) * sin(a0)),
				Vector3(sin(p1) * cos(a1), cos(p1) * 0.7, sin(p1) * sin(a1)), Vector3(sin(p0) * cos(a1), cos(p0) * 0.7, sin(p0) * sin(a1))]
			for k in [0, 1, 2, 0, 2, 3]:
				st.add_vertex((q[k] as Vector3) * 0.35)
	st.generate_normals()
	return st.commit()

func _process(delta: float) -> void:
	if boat == null:
		return
	var dt := clampf(delta, 0.0, 0.1)
	_t += dt
	var night: float = weather.night_amount() if weather and weather.has_method("night_amount") else 0.0
	var storm: float = weather.get("storm") if weather else 0.0
	var danger: bool = director != null and director.any_hunting()
	# porpoises: day, calm, the boat moving, nothing hunting
	var want := 1.0 if (night < 0.3 and storm < 0.35 and boat.speed > 3.0 and not danger) else 0.0
	_pod_on = move_toward(_pod_on, want, dt * 0.2)
	var f := boat.forward()
	var r := boat.right()
	for p in _pods:
		var n: MeshInstance3D = p["node"]
		n.visible = _pod_on > 0.05
		if not n.visible:
			continue
		p["phase"] += dt * (2.2 + boat.speed * 0.12)
		var ph: float = p["phase"]
		var base := boat.global_position + f * (boat.hs.z * 2.6 + float(p["lead"])) + r * float(p["side"]) * float(p["lat"]) * boat.hs.x
		var s := sin(ph)
		var wy := Ocean.height(base.x, base.z)
		# porpoising: an arc out of the water then a long dive
		var arc := maxf(s, 0.0) * 0.55 - 0.7 + (1.0 - _pod_on) * -1.5
		n.global_position = Vector3(base.x, wy + arc, base.z)
		var pitch := -cos(ph) * 0.55 if s > -0.2 else 0.3
		n.basis = Basis(Vector3.UP, boat.yaw) * Basis(Vector3.RIGHT, pitch)
		if not _seen_p and s > 0.6 and _pod_on > 0.9:
			_seen_p = true
			seen.emit("porpoise")
	# jellies at night around the boat
	var jn := smoothstep(0.35, 0.7, night)
	for j in _jellies:
		var n2: MeshInstance3D = j["node"]
		n2.visible = jn > 0.01
		if not n2.visible:
			continue
		var w: Vector3 = j["world"]
		if w == Vector3.ZERO or w.distance_to(boat.global_position) > 60.0:
			var a := _rng.randf() * TAU
			w = boat.global_position + boat.forward() * 30.0 + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(6.0, 36.0)
			if Terrain.height(w.x, w.z) > -3.0:
				w = boat.global_position + Vector3(cos(a), 0, sin(a)) * 40.0
			j["world"] = w
		var ph2: float = j["phase"] + _t * 0.9
		var pulse := 0.5 + 0.5 * sin(ph2)
		var wy2 := Ocean.height(w.x, w.z)
		n2.global_position = Vector3(w.x, wy2 - 0.08 + pulse * 0.05, w.z)
		n2.scale = Vector3(1.0 + pulse * 0.12, 1.0 - pulse * 0.15, 1.0 + pulse * 0.12)
		(j["mat"] as StandardMaterial3D).emission_energy_multiplier = jn * (1.2 + 1.4 * pulse)
		if not _seen_j and jn > 0.8 and w.distance_to(boat.global_position) < 15.0:
			_seen_j = true
			seen.emit("jelly")
