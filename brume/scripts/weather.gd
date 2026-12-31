extends Node3D
## Day/night cycle, storms, fog, lightning, rain. Drives global shader uniforms and the Environment.

signal lightning_struck(distance: float)

const DAY_LENGTH := 840.0 # seconds per full day

var time_of_day := 0.32 # 0..1, 0.25 = sunrise, 0.5 = noon, 0.75 = sunset
var storm := 0.0
var storm_target := 0.0
var _storm_timer := 240.0
var _lightning_timer := 6.0
var _flash := 0.0
var brume := 1.0 # 1 = thick magical fog, 0 = clear (lighthouses push it back)
var brume_target := 1.0
var gloom := 0.7 # storm ceiling and cold grade: brume or storm, whichever is stronger
var wetness := 0.0 # decks and rocks shine when it rains
var mist: MultiMeshInstance3D
var _mist_mat: ShaderMaterial
var forced_storm := -1.0 # for cutscenes / tests

var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var rain: GPUParticles3D
var follow: Node3D
var quality := 1
var shadows_allowed := true

const C_DAY_TOP := Color(0.22, 0.42, 0.68)
const C_DAY_HOR := Color(0.68, 0.76, 0.82)
const C_SET_TOP := Color(0.2, 0.25, 0.45)
const C_SET_HOR := Color(0.98, 0.58, 0.32)
const C_NIGHT_TOP := Color(0.018, 0.03, 0.06)
const C_NIGHT_HOR := Color(0.06, 0.08, 0.12)

func setup(world_env: WorldEnvironment, sun_light: DirectionalLight3D, q: int) -> void:
	quality = q
	sun = sun_light
	env = world_env.environment
	sky_mat = (env.sky.sky_material as ShaderMaterial)
	_build_rain()
	_build_mist()
	update_now()

func _build_rain() -> void:
	rain = GPUParticles3D.new()
	rain.amount = [800, 2200, 3800][clampi(quality, 0, 2)]
	rain.lifetime = 0.9
	rain.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	rain.local_coords = false
	rain.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26, 1, 26)
	pm.direction = Vector3(0.42, -1, 0.2)
	pm.spread = 2.0
	pm.initial_velocity_min = 22.0
	pm.initial_velocity_max = 28.0
	pm.gravity = Vector3(0, -9.8, 0)
	rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.013, 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.72, 0.78, 0.84, 0.26)
	m.render_priority = 3 # after the sea and the mist
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.0
	m.distance_fade_max_distance = 6.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	rain.draw_pass_1 = q
	rain.emitting = false
	add_child(rain)

## Low banks of brume lying on the sea at 90-520 m: they give depth between the boat and the islands.
func _build_mist() -> void:
	var n: int = [10, 22, 34][clampi(quality, 0, 2)]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in n:
		var a := TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / float(n) * 5.0
		var d := lerpf(90.0, 520.0, (float(i) + 0.5) / float(n))
		var w := d * rng.randf_range(0.8, 1.3)
		var h := rng.randf_range(16.0, 30.0) + d * 0.05
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, h, 1.0)), Vector3(cos(a) * d, h * 0.3, sin(a) * d)))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf_range(0.5, 1.0), d))
	mist = MultiMeshInstance3D.new()
	mist.multimesh = mm
	_mist_mat = ShaderMaterial.new()
	_mist_mat.shader = preload("res://shaders/mist.gdshader")
	_mist_mat.set_shader_parameter("cloud_tex", preload("res://textures/storm_clouds.png"))
	_mist_mat.render_priority = 2
	mist.material_override = _mist_mat
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.custom_aabb = AABB(Vector3(-900, -20, -900), Vector3(1800, 120, 1800))
	add_child(mist)

func _process(delta: float) -> void:
	time_of_day = fmod(time_of_day + delta / DAY_LENGTH, 1.0)
	# storm scheduler: calm most of the time, a storm every few minutes
	_storm_timer -= delta
	if _storm_timer <= 0.0:
		if storm_target > 0.5:
			storm_target = 0.0
			_storm_timer = randf_range(300.0, 520.0)
		else:
			storm_target = randf_range(0.7, 1.0)
			_storm_timer = randf_range(120.0, 200.0)
	var tgt := storm_target if forced_storm < 0.0 else forced_storm
	storm = move_toward(storm, tgt, delta / 40.0)
	brume = move_toward(brume, brume_target, delta / 12.0)
	Ocean.set_storm(storm)
	if storm > 0.55:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(5.0, 16.0)
			_flash = 1.0
			lightning_struck.emit(randf_range(300.0, 2200.0))
	_flash = maxf(_flash - delta * 3.2, 0.0)
	if follow and rain:
		# the shower falls between the lens and the boat, not only on the boat
		var vc := get_viewport().get_camera_3d()
		var mid: Vector3 = follow.global_position.lerp(vc.global_position, 0.6) if vc else follow.global_position
		rain.global_position = Vector3(mid.x - 7.0, follow.global_position.y + 15.0, mid.z - 2.0)
		rain.emitting = storm > 0.3
		rain.amount_ratio = clampf((storm - 0.3) * 2.0, 0.0, 1.0)
	wetness = move_toward(wetness, smoothstep(0.25, 0.6, storm), delta / 15.0)
	if mist:
		var c := get_viewport().get_camera_3d()
		if c:
			mist.global_position = Vector3(c.global_position.x, 0.0, c.global_position.z)
	update_now()

func sun_elevation() -> float:
	return sin((time_of_day - 0.25) * TAU)

func night_amount() -> float:
	return 1.0 - smoothstep(-0.18, 0.06, sun_elevation())

func update_now() -> void:
	if not sun:
		return
	var ang := (time_of_day - 0.25) * TAU
	var sun_dir := Vector3(cos(ang) * 0.8, sin(ang), 0.45 + cos(ang) * 0.1).normalized()
	var elev := sun_dir.y
	var night := 1.0 - smoothstep(-0.18, 0.06, elev)
	var dusk := clampf(1.0 - absf(elev - 0.04) / 0.38, 0.0, 1.0) * (1.0 - night * 0.6)
	var moon_dir := Vector3(-sun_dir.x, absf(sun_dir.y) * 0.8 + 0.25, -sun_dir.z * 0.6 - 0.4).normalized()

	var top := C_DAY_TOP.lerp(C_SET_TOP, dusk).lerp(C_NIGHT_TOP, night)
	var hor := C_DAY_HOR.lerp(C_SET_HOR, dusk * 0.85).lerp(C_NIGHT_HOR, night)
	var sun_col := Color(1.0, 0.94, 0.84).lerp(Color(1.0, 0.55, 0.28), dusk)
	var key_dir := sun_dir
	var key_col := sun_col
	if night > 0.5:
		key_dir = moon_dir
		key_col = Color(0.6, 0.72, 0.92) * 0.75
	gloom = clampf(maxf(storm, brume * 0.74), 0.0, 1.0)
	# fair-weather haze, then the slate storm palette takes over with the gloom
	var fog_col := hor.lerp(Color(0.62, 0.68, 0.72).lerp(Color(0.8, 0.56, 0.42), dusk * 0.7) * lerpf(1.0, 0.1, night), 0.4)
	var ny := lerpf(1.0, 0.27, night)
	var warm := Color(1, 1, 1).lerp(Color(1.7, 0.98, 0.66), dusk)
	var g := smoothstep(0.0, 0.75, gloom)
	top = top.lerp(Color(0.12, 0.15, 0.185) * ny * (1.0 - storm * 0.35) * warm, g * 0.94)
	hor = hor.lerp(Color(0.33, 0.385, 0.43) * ny * (1.0 - storm * 0.35) * warm, g * 0.92)
	fog_col = fog_col.lerp(Color(0.27, 0.32, 0.365) * ny * warm * (1.0 - storm * 0.35), g * 0.94)
	if night <= 0.5:
		key_col = key_col.lerp(Color(0.98, 0.98, 0.96).lerp(Color(1.0, 0.7, 0.48), dusk), g * 0.8)
	if _flash > 0.0:
		var f := _flash * _flash
		top = top.lerp(Color(0.75, 0.8, 1.0), f * 0.8)
		hor = hor.lerp(Color(0.85, 0.88, 1.0), f * 0.8)
		fog_col = fog_col.lerp(Color(0.7, 0.75, 0.9), f * 0.7)

	RenderingServer.global_shader_parameter_set("sun_dir", key_dir)
	RenderingServer.global_shader_parameter_set("sun_color", key_col)
	RenderingServer.global_shader_parameter_set("sky_top", top)
	RenderingServer.global_shader_parameter_set("sky_horizon", hor)
	RenderingServer.global_shader_parameter_set("fog_color_g", fog_col)
	RenderingServer.global_shader_parameter_set("storm_amount", storm)
	RenderingServer.global_shader_parameter_set("night_amount", night)
	RenderingServer.global_shader_parameter_set("gloom", gloom)
	RenderingServer.global_shader_parameter_set("wetness", wetness)

	if sky_mat:
		sky_mat.set_shader_parameter("time_s", Ocean.time)
		sky_mat.set_shader_parameter("moon_dir", moon_dir)

	# light: always point the DirectionalLight from the key light direction
	var up := Vector3.UP if absf(key_dir.y) < 0.98 else Vector3.FORWARD
	sun.look_at_from_position(Vector3.ZERO, -key_dir, up)
	var key_energy := 1.25 * smoothstep(-0.05, 0.15, elev) if night <= 0.5 else 0.8
	key_energy *= (1.0 - gloom * 0.32 - storm * 0.2)
	sun.light_energy = key_energy + _flash * 2.5
	sun.light_color = key_col if _flash <= 0.0 else key_col.lerp(Color(0.85, 0.9, 1.0), _flash)
	sun.shadow_enabled = shadows_allowed and quality > 0 and key_energy > 0.15

	env.ambient_light_color = top.lerp(hor, 0.6)
	env.ambient_light_energy = lerpf(0.95, 2.7, g) * lerpf(1.0, 0.8, night) + _flash * 0.8
	env.fog_light_color = fog_col
	env.fog_density = lerpf(0.0006, 0.0038, brume) + storm * 0.0011 + night * 0.0003
	env.fog_sky_affect = 0.1 + 0.15 * brume
	env.tonemap_exposure = lerpf(1.0, lerpf(1.22, 1.4, night), g)
	env.adjustment_saturation = lerpf(1.06, 0.88, g)
	env.adjustment_contrast = lerpf(1.04, 1.03, g)
	if _mist_mat:
		_mist_mat.set_shader_parameter("amount", clampf(0.12 + brume * 0.55 + storm * 0.25, 0.0, 0.8))

func is_night() -> bool:
	return night_amount() > 0.5

func save_state() -> Dictionary:
	return {"tod": time_of_day, "storm": storm, "storm_target": storm_target, "storm_timer": _storm_timer}

func load_state(d: Dictionary) -> void:
	time_of_day = clampf(float(d.get("tod", 0.32)), 0.0, 1.0)
	storm = clampf(float(d.get("storm", 0.0)), 0.0, 1.0)
	storm_target = clampf(float(d.get("storm_target", 0.0)), 0.0, 1.0)
	_storm_timer = clampf(float(d.get("storm_timer", 240.0)), 10.0, 600.0)
