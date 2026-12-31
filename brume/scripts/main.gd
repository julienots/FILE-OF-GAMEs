extends Node3D
## Game orchestrator: builds the scene, runs the story, docking sequences, saves.

const WORLD_LIMIT := 1500.0

var env_node: WorldEnvironment
var sun: DirectionalLight3D
var weather: Node3D
var water: MeshInstance3D
var water_mat: ShaderMaterial
var world: Node3D
var boat: Boat
var wake: MeshInstance3D
var rig: Node3D
var audio: Node
var hud: CanvasLayer
var loading_label: Label
var aurel_boat: Boat

var in_title := true
var in_sequence := false
var ready_done := false
var _autosave := 60.0
var _dock_target := ""
var _discover_timer := 1.0
var _bounds_warned := 0.0
var _title_angle := 0.0
var _aurel_active := false
var _test_mode := false
var _back_time := -100000
var governor: Node
var director: CreatureDirector
var weapons: Weapons
var salvage: Salvage
var life: AmbientLife
var _wrecked := false
var _hit_cool := 0.0
var _rumble_t := 0.0

func _ready() -> void:
	_test_mode = OS.get_cmdline_user_args().has("--test-run")
	var q: int = Game.settings["quality"]
	if RenderingServer.get_current_rendering_driver_name() == "opengl3":
		q = 0 # GLES fallback devices are weak: lowest settings
	_apply_quality_viewport(q)
	_build_environment(q)
	_build_grade()
	hud = preload("res://scripts/hud.gd").new()
	hud.main = self
	add_child(hud)
	hud.fade_rect.color.a = 1.0
	hud.fade_to(1.0)
	hud.set_gameplay_visible(false)
	loading_label = Label.new()
	loading_label.text = "Chargement de l'archipel…"
	loading_label.add_theme_font_override("font", hud.title_font)
	loading_label.add_theme_font_size_override("font_size", 38)
	loading_label.set_anchors_preset(Control.PRESET_CENTER)
	loading_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	loading_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	loading_label.z_index = 10
	hud.root.add_child(loading_label)
	await get_tree().process_frame
	await get_tree().process_frame
	world = preload("res://scripts/world.gd").new()
	world.name = "World"
	add_child(world)
	world.build(q)
	await get_tree().process_frame
	_build_sea(q)
	boat = _new_boat(Game.active_boat())
	weather.follow = boat
	wake = preload("res://scripts/wake.gd").new()
	wake.boat = boat
	add_child(wake)
	rig = preload("res://scripts/camera_rig.gd").new()
	rig.target = boat
	add_child(rig)
	audio = preload("res://scripts/audio.gd").new()
	audio.boat = boat
	audio.weather = weather
	add_child(audio)
	salvage = Salvage.new()
	salvage.name = "Salvage"
	salvage.boat = boat
	add_child(salvage)
	salvage.build()
	salvage.reward.connect(_on_reward)
	director = CreatureDirector.new()
	director.name = "Creatures"
	director.boat = boat
	director.world = world
	director.weather = weather
	add_child(director)
	director.boat_hit.connect(_on_creature_hit)
	director.creature_killed.connect(_on_creature_killed)
	director.creature_seen.connect(_on_creature_seen)
	director.squid_repelled.connect(_on_squid_repelled)
	director.grip_changed.connect(_on_grip)
	life = AmbientLife.new()
	life.name = "Life"
	life.boat = boat
	life.weather = weather
	life.director = director
	add_child(life)
	life.build()
	life.seen.connect(func(k):
		if Game.discover_creature(k):
			hud.toast("Nouveau dans le Bestiaire : " + ("les marsouins" if k == "porpoise" else "les méduses-lanternes"), 3.5))
	weapons = Weapons.new()
	weapons.name = "Weapons"
	weapons.director = director
	add_child(weapons)
	weapons.setup(boat)
	weapons.fired.connect(_on_fired)
	weapons.impact.connect(_on_impact)
	hud.fire_pressed.connect(func():
		if not in_sequence and boat.controls_enabled:
			weapons.fire())
	hud.dock_pressed.connect(_on_dock_pressed)
	hud.new_game_requested.connect(_on_new_game)
	hud.continue_requested.connect(_on_continue)
	hud.settings_changed.connect(func(): audio.apply_volumes())
	weather.lightning_struck.connect(_on_lightning)
	_apply_lit_state(true)
	var berth: Dictionary = world.docks.get("vesper", {})
	if berth.is_empty():
		boat.place(Vector3(-120, 0, 860), 0.0)
	else:
		boat.place(berth["pos"], berth["yaw"])
	boat.controls_enabled = false
	rig.snap()
	await _warm_up_effects()
	loading_label.queue_free()
	ready_done = true
	in_title = true
	hud.show_title(Game.has_save())
	hud.fade_to(0.0, 0.6)
	if _test_mode:
		_run_test_sequence()

## Draws every one-shot effect once behind the loading screen. Without this the first splash, cannon
## smoke, ink cloud or shower shows as plain white squares (and stutters) while its shader compiles.
func _warm_up_effects() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var warm := Node3D.new()
	add_child(warm)
	var cam: Camera3D = rig.cam
	var at := cam.global_position - cam.global_transform.basis.z * 9.0
	weather.set_process(false)
	weather.rain.global_position = at + Vector3(0, 6, 0)
	weather.rain.emitting = true
	weather.rain.amount_ratio = 1.0
	var t0 := Time.get_ticks_msec()
	var frames := 0
	while frames < 12 or Time.get_ticks_msec() - t0 < 1500:
		if frames % 6 == 0:
			Fx.splash(warm, at, 1.0)
			Fx.smoke(warm, at, Vector3.UP, 1.0)
			Fx.ink(warm, at)
			Fx.blood(warm, at)
		frames += 1
		await get_tree().process_frame
	weather.rain.emitting = false
	weather.rain.restart()
	weather.rain.emitting = false
	weather.set_process(true)
	warm.queue_free()

func _apply_quality_viewport(q: int) -> void:
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	# MSAA is nearly free on tile-based phone GPUs; FXAA is an extra full-screen pass, so only on high
	vp.msaa_3d = Viewport.MSAA_DISABLED if q == 0 else Viewport.MSAA_2X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 2 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_debanding = true # the dark mist gradients band badly in 8 bits
	vp.mesh_lod_threshold = [4.0, 2.0, 1.0][q]
	governor = preload("res://scripts/perf_governor.gd").new()
	governor.name = "PerfGovernor"
	governor.enabled = not _test_mode
	add_child(governor)
	governor.setup(q)
	governor.tier_changed.connect(_on_perf_tier)

func _on_perf_tier(tier: int) -> void:
	if tier >= 1 and weather:
		weather.shadows_allowed = false
		sun.shadow_enabled = false
	if tier >= 2:
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		if env_node:
			env_node.environment.glow_enabled = false

func _build_environment(q: int) -> void:
	env_node = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("cloud_tex", preload("res://textures/storm_clouds.png"))
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if q > 0 else Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = q > 0
	env.glow_intensity = 0.7
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.004
	env.fog_aerial_perspective = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.04
	env_node.environment = env
	add_child(env_node)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = q > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0 if q == 2 else 35.0
	sun.shadow_blur = 1.5
	sun.light_angular_distance = 0.5
	add_child(sun)
	weather = preload("res://scripts/weather.gd").new()
	weather.name = "Weather"
	add_child(weather)
	weather.setup(env_node, sun, q)

## Lens vignette under the HUD.
func _build_grade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/vignette.gdshader")
	r.material = m
	layer.add_child(r)
	add_child(layer)

func _build_sea(q: int) -> void:
	water = preload("res://scripts/water.gd").new()
	water.name = "Ocean"
	water_mat = ShaderMaterial.new()
	# the full shader copies the screen for refraction; lower qualities use the lite variant (alpha shallows)
	water_mat.shader = preload("res://shaders/water.gdshader") if q == 2 else preload("res://shaders/water_lite.gdshader")
	water_mat.set_shader_parameter("normal_a", preload("res://textures/sea_a.png"))
	water_mat.set_shader_parameter("normal_b", preload("res://textures/sea_b.png"))
	water_mat.set_shader_parameter("foam_tex", preload("res://textures/foam_sea.png"))
	water_mat.set_shader_parameter("foam_cells", preload("res://textures/foam_sea.png"))
	water_mat.set_shader_parameter("cloud_tex", preload("res://textures/storm_clouds.png"))
	water_mat.set_shader_parameter("use_refraction", 1.0 if q > 0 else 0.0)
	water_mat.set_shader_parameter("quality", q)
	water.material_override = water_mat
	add_child(water)
	water.build(q)
	Ocean.register_material(water_mat)

# ------------------------------------------------------------------ main loop
func _process(delta: float) -> void:
	if not ready_done:
		return
	var dt := clampf(delta, 0.0, 0.1)
	if get_tree().paused:
		return
	Ocean.advance(dt)
	# inputs
	var kb_steer := Input.get_axis("ui_left", "ui_right")
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_Q):
		kb_steer = -1.0
	if Input.is_key_pressed(KEY_D):
		kb_steer = 1.0
	hud.keyboard_steer = kb_steer
	var kb_thr := Input.get_axis("ui_down", "ui_up")
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_Z):
		kb_thr = 1.0
	if Input.is_key_pressed(KEY_S):
		kb_thr = -1.0
	hud.keyboard_throttle_axis = kb_thr
	boat.steer_input = hud.steer_value()
	boat.throttle_input = hud.throttle_value()
	# world boundary: the brume turns the boat around
	var flat := Vector2(boat.global_position.x, boat.global_position.z)
	if flat.length() > WORLD_LIMIT and not in_sequence:
		var to_center := -flat.normalized()
		var fwd := Vector2(boat.forward().x, boat.forward().z)
		var cross := fwd.x * to_center.y - fwd.y * to_center.x
		boat.steer_input = clampf(cross * 3.0, -1.0, 1.0)
		var out := Vector3(-to_center.x, 0, -to_center.y)
		boat.vel -= out * maxf(boat.vel.dot(out), 0.0) * clampf(dt * 3.0, 0.0, 1.0)
		if flat.length() > WORLD_LIMIT + 60.0:
			var cl := flat.normalized() * (WORLD_LIMIT + 60.0)
			boat.global_position = Vector3(cl.x, boat.global_position.y, cl.y)
		_bounds_warned -= dt
		if _bounds_warned <= 0.0:
			_bounds_warned = 8.0
			hud.toast("La Brume est trop épaisse. Mara fait demi-tour.")
	# simulate in fixed-size substeps
	var steps := int(ceil(dt / (1.0 / 60.0)))
	var sdt := dt / maxf(steps, 1)
	for i in steps:
		boat.simulate(sdt)
		if _aurel_active and aurel_boat:
			_drive_aurel(sdt)
	RenderingServer.global_shader_parameter_set("boat_inv_xform", Projection(boat.hull_xform().affine_inverse()))
	RenderingServer.global_shader_parameter_set("boat_speed", boat.speed)
	RenderingServer.global_shader_parameter_set("boat_throttle", boat.throttle)
	var night: float = weather.night_amount()
	boat.set_lantern(clampf(night * 1.4 + weather.storm * 0.6, 0.0, 1.0))
	world.set_night_lights(night > 0.35)
	boat.set_wetness(maxf(weather.wetness, 0.25))
	if in_title:
		_title_camera(dt)
		return
	_update_hud()
	director.enabled = not in_sequence and not _wrecked
	if in_sequence:
		return
	_update_threats(dt)
	_check_docks()
	_check_bottles()
	_discover_timer -= dt
	if _discover_timer <= 0.0:
		_discover_timer = 1.0
		_check_discovery()
	Game.state["play_time"] = float(Game.state["play_time"]) + dt
	_autosave -= dt
	if _autosave <= 0.0:
		_autosave = 60.0
		save()

func _title_camera(dt: float) -> void:
	_title_angle += dt * 0.07
	rig.cinematic = true
	var bp := boat.global_position
	# seaward side of the berth: away from the dock line
	var base_dir := boat.right()
	var dk: Dictionary = world.docks.get("vesper", {})
	if dk.has("seg_a"):
		var a: Vector3 = dk["seg_a"]
		var b: Vector3 = dk["seg_b"]
		var ab := (b - a)
		var t := clampf((bp - a).dot(ab) / maxf(ab.length_squared(), 0.01), 0.0, 1.0)
		base_dir = (bp - (a + ab * t))
		base_dir.y = 0.0
		base_dir = base_dir.normalized()
	var swing := sin(_title_angle) * 0.9
	var dir := base_dir.rotated(Vector3.UP, swing)
	rig.cine_pos = bp + dir * 11.0 + Vector3(0, 2.6 + sin(_title_angle * 1.3) * 0.4, 0)
	var cam_right := (-dir).cross(Vector3.UP).normalized()
	rig.cine_look = bp + Vector3(0, 1.4, 0) - cam_right * 4.2

func _update_hud() -> void:
	var kn := boat.speed * 1.94384
	hud.speed_label.text = "%d nœuds" % int(round(kn))
	var cam: Camera3D = rig.cam
	var fwd: Vector3 = -cam.global_transform.basis.z
	hud.compass.heading = atan2(fwd.x, -fwd.z)
	var markers := []
	var obj := Game.next_objective()
	if obj != "" and world.lighthouses.has(obj):
		var lh: Node3D = world.lighthouses[obj]
		var d := lh.global_position - boat.global_position
		var name_s: String = lh.get("display_name")
		markers.append({"angle": atan2(d.x, -d.z), "label": name_s, "color": Color(1.0, 0.78, 0.35), "dist": Vector2(d.x, d.z).length()})
		hud.objective_label.text = ("Rallumer : " + name_s) if obj != "oeil" else "Rallumer l'Œil, au centre de l'archipel"
	else:
		hud.objective_label.text = ""
	# nearest uncollected bottle within 250 m
	var best_d := 250.0
	var best: Node3D = null
	for b in world.bottle_nodes:
		if b.collected:
			continue
		var dd: float = Vector2(b.rest.x - boat.global_position.x, b.rest.z - boat.global_position.z).length()
		if dd < best_d:
			best_d = dd
			best = b
	if best:
		var d2: Vector3 = best.rest - boat.global_position
		markers.append({"angle": atan2(d2.x, -d2.z), "color": Color(0.55, 0.95, 0.8), "dist": best_d})
	for mk in salvage.nearest_markers(boat.global_position, 260.0):
		var d3: Vector3 = mk["pos"] - boat.global_position
		var col := Color(0.85, 0.65, 0.4) if mk["kind"] == "crate" else (Color(0.6, 0.85, 1.0) if mk["kind"] == "fish" else Color(0.75, 0.75, 0.72))
		markers.append({"angle": atan2(d3.x, -d3.z), "color": col, "dist": float(mk["dist"])})
	hud.compass.markers = markers
	hud.set_hull(Game.hull_hp() / float(Game.boat_max_hp(Game.active_boat())))
	var wk := weapons.kind
	var wl := "Fusée" if wk == "flare" else ("Harpon" if wk == "harpoon" else "Canon")
	var danger := director.any_hunting() or (director.squid != null and is_instance_valid(director.squid))
	var show_w := (wk == "flare" and danger) or weapons.target != null or weapons.reload > 0.0
	hud.set_weapon(wl, weapons.can_fire() and not in_sequence, weapons.ready_fraction(), show_w and not in_sequence)
	hud.set_work(salvage.progress_label, salvage.progress if not in_sequence else -1.0)

# ------------------------------------------------------------------ story flow
func _clear_aurel() -> void:
	if aurel_boat:
		aurel_boat.queue_free()
	aurel_boat = null
	_aurel_active = false

func _on_new_game() -> void:
	_clear_aurel()
	Game.reset_state()
	_swap_boat(Game.active_boat())
	director.clear_all()
	salvage.refresh_wrecks()
	_apply_lit_state(true)
	for b in world.bottle_nodes:
		b.set_collected(false)
	var berth: Dictionary = world.docks["vesper"]
	boat.place(berth["pos"], berth["yaw"])
	weather.time_of_day = 0.3
	weather.storm = 0.0
	weather.storm_target = 0.0
	_start_game(true)

func _on_continue() -> void:
	if not Game.load_game():
		hud.toast("Sauvegarde illisible. Nouvelle traversée.")
		_on_new_game()
		return
	_swap_boat(Game.active_boat())
	director.clear_all()
	salvage.refresh_wrecks()
	_apply_lit_state(true)
	for b in world.bottle_nodes:
		b.set_collected((Game.state["bottles"] as Array).has(b.index))
	var bs: Dictionary = Game.state["boat"]
	var p := Vector3(float(bs["x"]), 0, float(bs["z"]))
	var docked: String = bs.get("docked_at", "")
	if docked != "" and world.docks.has(docked):
		p = world.docks[docked]["pos"]
		boat.place(p, world.docks[docked]["yaw"])
	else:
		boat.place(p, float(bs["yaw"]))
		# never resume inside land
		if Terrain.height(p.x, p.z) > -1.0:
			var berth: Dictionary = world.docks["vesper"]
			boat.place(berth["pos"], berth["yaw"])
	weather.load_state(Game.state.get("weather", {}))
	_start_game(false)

func _start_game(intro: bool) -> void:
	in_title = false
	hud.hide_title()
	audio.play("ui_open", -6.0)
	in_sequence = true
	hud.fade_to(1.0, 2.0)
	await _wait_fade()
	rig.cinematic = false
	rig.orbit_yaw = 0.0
	rig.orbit_pitch = 0.3
	rig.snap()
	wake.reset()
	hud.fade_to(0.0, 0.7)
	if intro and not Game.state["intro_done"]:
		hud.show_title_card("Chapitre I\nLa Sterne", 4.5)
		await get_tree().create_timer(4.0).timeout
		hud.play_dialogue(Game.INTRO)
		await hud.dialogue_finished
		Game.state["intro_done"] = true
		hud.toast("Tourne le volant à gauche, pousse la manette des gaz à droite.\nGlisse au centre pour regarder autour.", 7.0)
		get_tree().create_timer(9.0).timeout.connect(func():
			hud.toast("Caisses à la dérive, bancs de poissons, épaves : tout rapporte des couronnes.\nLe chantier d'Ysolde, à Port-Vesper, vend des bateaux plus solides.", 7.0))
	_end_sequence()
	save()

func _end_sequence() -> void:
	in_sequence = false
	boat.controls_enabled = true
	hud.set_gameplay_visible(true)

func _wait_fade() -> void:
	var guard := 0
	while not hud.is_fade_done() and guard < 600:
		await get_tree().process_frame
		guard += 1

func _check_docks() -> void:
	var best := ""
	var best_d := 14.0
	for id in world.docks:
		var d: Dictionary = world.docks[id]
		var p: Vector3 = d["pos"]
		var dd := Vector2(p.x - boat.global_position.x, p.z - boat.global_position.z).length()
		if dd < best_d:
			best_d = dd
			best = id
	var can := best != "" and boat.speed < 3.0
	_dock_target = best if can else ""
	hud.dock_button.visible = can and hud.gameplay_visible
	if can:
		var label := "Accoster"
		if best == "vesper":
			label = "Accoster — Port-Vesper"
		elif world.lighthouses.has(best):
			label = "Accoster — " + String(world.lighthouses[best].display_name)
		hud.dock_button.text = label

func _on_dock_pressed() -> void:
	if _dock_target == "" or in_sequence:
		return
	var id := _dock_target
	ui_click()
	in_sequence = true
	boat.controls_enabled = false
	hud.set_gameplay_visible(false)
	hud.throttle.value = 0.0
	hud.wheel.angle = 0.0
	hud.fade_to(1.0, 1.6)
	await _wait_fade()
	var d: Dictionary = world.docks[id]
	boat.place(d["pos"], d["yaw"])
	wake.reset()
	Game.state["boat"] = {"x": d["pos"].x, "z": d["pos"].z, "yaw": d["yaw"], "docked_at": id}
	if id == "vesper":
		rig.cinematic = false
		rig.snap()
		hud.fade_to(0.0, 1.0)
		await _wait_fade()
		Game.state["last_port"] = "vesper"
		var lines := []
		if not Game.has_flag("shipyard_met"):
			Game.set_flag("shipyard_met")
			lines.append(["Mara", "Port-Vesper. Les fenêtres allumées me rappellent pourquoi je pars."])
			lines.append_array(Game.SHIPYARD_FIRST)
		else:
			var bl: Array = Game.BRANN_LINES[int(Game.state["play_time"]) % Game.BRANN_LINES.size()]
			lines.append_array(bl)
		if Game.lit_count() > 0:
			lines.append(["", "Phares rallumés : %d / 5. La partie est sauvegardée." % Game.lit_count()])
		else:
			lines.append(["", "La partie est sauvegardée."])
		hud.play_dialogue(lines)
		await hud.dialogue_finished
		save()
		hud.open_shipyard()
		return
	var lh: Lighthouse = world.lighthouses.get(id)
	if lh == null:
		_end_sequence()
		return
	# cinematic view of the tower
	var lamp := lh.lamp_world_position()
	var from := Vector3(d["pos"].x, 0, d["pos"].z)
	var to_lamp := (Vector3(lamp.x, 0, lamp.z) - from).normalized()
	rig.cine_pos = _pick_cine_pos(from, lamp)
	rig.cine_look = from.lerp(Vector3(lamp.x, lamp.y * 0.8, lamp.z), 0.6) + Vector3(0, 1.5, 0)
	rig.cinematic = true
	rig._cine_blend = 1.0
	hud.fade_to(0.0, 0.8)
	await _wait_fade()
	if id == "oeil":
		if Game.lit_count() < 5:
			hud.play_dialogue(Game.OEIL_LOCKED)
			await hud.dialogue_finished
			_leave_cinematic()
			return
		if not Game.state["oeil_lit"]:
			await _finale(lh)
			return
	if Game.is_lit(id) or (id == "oeil" and Game.state["oeil_lit"]):
		hud.play_dialogue([["Mara", "La lumière tient bon. Il faut continuer."]])
		await hud.dialogue_finished
		_leave_cinematic()
		return
	var lines2: Array = Game.LIGHTHOUSE_TEXT.get(id, [])
	hud.play_dialogue(lines2.slice(0, lines2.size() - 1))
	await hud.dialogue_finished
	audio.play("ignite", 0.0)
	audio.lock_music("")
	lh.set_lit(true)
	rig.shake(0.35)
	(Game.state["lit"] as Array).append(id)
	Game.state["last_port"] = id
	_update_brume()
	_on_reward("lighthouse", Game.REWARDS["lighthouse"], boat.global_position)
	await get_tree().create_timer(3.0).timeout
	hud.show_title_card(lh.display_name + "\nrallumé", 3.5)
	await get_tree().create_timer(3.5).timeout
	hud.play_dialogue([lines2[lines2.size() - 1]])
	await hud.dialogue_finished
	if Game.lit_count() == 5:
		hud.play_dialogue([["Mara", "Les cinq brillent. L'Œil m'attend, au centre."]])
		await hud.dialogue_finished
	save()
	_leave_cinematic()

## Finds a camera spot over open water, behind the boat, with the tower in view.
func _pick_cine_pos(from: Vector3, lamp: Vector3) -> Vector3:
	var best := from + Vector3(0, 6, 0)
	var best_score := -1e9
	var away := (from - Vector3(lamp.x, 0, lamp.z)).normalized()
	for k in 24:
		var a := TAU * k / 24.0
		for rad in [9.0, 13.0, 17.0]:
			var p: Vector3 = from + Vector3(cos(a), 0, sin(a)) * rad
			var th := Terrain.height(p.x, p.z)
			if th > -1.5:
				continue
			var dirp := (p - from).normalized()
			var score: float = dirp.dot(away) * 10.0 - absf(rad - 13.0) * 0.3
			# keep the line to the lamp clear of high ground
			var clear := true
			for i in range(1, 8):
				var q := p.lerp(lamp, i / 8.0)
				if Terrain.height(q.x, q.z) > lerpf(4.0, lamp.y, i / 8.0) - 2.0:
					clear = false
			if clear:
				score += 6.0
			if score > best_score:
				best_score = score
				best = p
	best.y = maxf(Ocean.height(best.x, best.z), 0.0) + 3.4
	return best

func _leave_cinematic() -> void:
	rig.cinematic = false
	_end_sequence()

func _finale(lh: Lighthouse) -> void:
	audio.lock_music("music_finale")
	hud.play_dialogue(Game.FINALE.slice(0, 2))
	await hud.dialogue_finished
	audio.play("ignite", 2.0)
	lh.set_lit(true)
	rig.shake(0.5)
	Game.state["oeil_lit"] = true
	_on_reward("oeil", Game.REWARDS["oeil"], boat.global_position)
	_update_brume()
	weather.forced_storm = 0.0
	await get_tree().create_timer(4.0).timeout
	hud.play_dialogue(Game.FINALE.slice(2, 4))
	await hud.dialogue_finished
	# Aurel's boat emerges from the fog
	_spawn_aurel()
	var ap := aurel_boat.global_position
	rig.cine_pos = boat.global_position + Vector3(0, 4.0, 0) + (boat.global_position - ap).normalized() * 6.0
	rig.cine_look = ap + Vector3(0, 1.5, 0)
	await get_tree().create_timer(5.0).timeout
	audio.play("horn", -4.0)
	hud.play_dialogue(Game.FINALE.slice(4, 6))
	await hud.dialogue_finished
	hud.fade_to(1.0, 0.5)
	await _wait_fade()
	hud.show_title_card("BRUME\nLa Dernière Barque", 6.0)
	await get_tree().create_timer(6.0).timeout
	hud.play_dialogue(Game.FINALE.slice(6, 7))
	await hud.dialogue_finished
	weather.forced_storm = -1.0
	audio.lock_music("")
	save()
	hud.fade_to(0.0, 0.6)
	_leave_cinematic()

func _spawn_aurel() -> void:
	if aurel_boat:
		return
	aurel_boat = Boat.new()
	aurel_boat.elder_skipper = true
	aurel_boat.name = "Aurel"
	add_child(aurel_boat)
	var dir := -boat.forward()
	var p := boat.global_position + dir.rotated(Vector3.UP, 0.5) * 70.0
	if Terrain.height(p.x, p.z) > -3.0:
		p = boat.global_position + Vector3(0, 0, 70)
	aurel_boat.place(p, atan2(boat.global_position.x - p.x, boat.global_position.z - p.z))
	aurel_boat.set_lantern(1.0)
	_aurel_active = true

func _drive_aurel(dt: float) -> void:
	var to := boat.global_position - aurel_boat.global_position
	var dist := Vector2(to.x, to.z).length()
	var want := atan2(to.x, to.z)
	var err := wrapf(want - aurel_boat.yaw, -PI, PI)
	aurel_boat.steer_input = clampf(-err * 2.0, -1.0, 1.0)
	aurel_boat.throttle_input = clampf((dist - 9.0) * 0.05, 0.0, 0.35)
	# keep a boat's length apart: he fends off instead of drifting through Mara's hull
	var room := 3.6 + 2.8 * boat.hs.z
	if dist < room and dist > 0.01:
		var away := Vector3(-to.x, 0.0, -to.z) / dist
		aurel_boat.throttle_input = 0.0
		aurel_boat.vel -= away * minf(aurel_boat.vel.dot(away), 0.0)
		aurel_boat.vel += away * (room - dist) * 2.0 * dt
	aurel_boat.simulate(dt)
	aurel_boat.set_lantern(1.0)

func _update_brume() -> void:
	var n := Game.lit_count()
	weather.brume_target = clampf(1.0 - n * 0.16, 0.0, 1.0)
	if Game.state["oeil_lit"]:
		weather.brume_target = 0.0

func _apply_lit_state(instant: bool) -> void:
	for id in world.lighthouses:
		var lh: Lighthouse = world.lighthouses[id]
		var on := Game.is_lit(id) if id != "oeil" else bool(Game.state["oeil_lit"])
		lh.set_lit(on, instant)
	var n := Game.lit_count()
	weather.brume_target = clampf(1.0 - n * 0.16, 0.0, 1.0)
	if Game.state["oeil_lit"]:
		weather.brume_target = 0.0
	if instant:
		weather.brume = weather.brume_target

func _check_bottles() -> void:
	for b in world.bottle_nodes:
		if b.collected:
			continue
		var d := Vector2(b.rest.x - boat.global_position.x, b.rest.z - boat.global_position.z).length()
		if d < 4.2:
			b.set_collected(true)
			var found: Array = Game.state["bottles"]
			if not found.has(b.index):
				found.append(b.index)
			audio.play("pickup", -2.0)
			Game.add_coins(Game.REWARDS["bottle"])
			hud.toast("Bouteille repêchée  (%d / 10)  +%d couronnes\nOuvre le Journal pour la lire." % [found.size(), Game.REWARDS["bottle"]], 5.0)
			save()

func _check_discovery() -> void:
	var disc: Array = Game.state["discovered"]
	for isl in Terrain.ISLANDS:
		if disc.has(isl["id"]):
			continue
		var c: Vector2 = isl["pos"]
		var d := Vector2(boat.global_position.x, boat.global_position.z).distance_to(c)
		if d < float(isl["r"]) + 220.0:
			disc.append(isl["id"])
			hud.show_title_card(String(isl["name"]), 3.5)

# ------------------------------------------------------------------ events
func _on_bumped(strength: float) -> void:
	audio.play("creak%d" % (randi() % 3 + 1), 0.0, 0.7)
	audio.play("splash%d" % (randi() % 3 + 1), -4.0, 0.8)
	rig.shake(clampf(strength * 0.25, 0.15, 0.6))
	if Game.settings["haptics"]:
		Input.vibrate_handheld(int(clampf(strength * 60.0, 30.0, 140.0)))

func _on_slammed(strength: float) -> void:
	audio.play("splash%d" % (randi() % 3 + 1), lerpf(-14.0, -3.0, strength), randf_range(0.9, 1.1))
	rig.shake(strength * 0.25)

func _on_lightning(dist: float) -> void:
	var delay := clampf(dist / 340.0, 0.3, 6.0)
	get_tree().create_timer(delay).timeout.connect(func():
		audio.play("thunder%d" % (randi() % 2 + 1), lerpf(0.0, -10.0, dist / 2200.0), randf_range(0.85, 1.05)))

func camera_orbit(dx: float, dy: float) -> void:
	if not in_sequence:
		rig.orbit(dx, dy)

func camera_zoom(f: float) -> void:
	if not in_sequence:
		rig.zoom(f)

func ui_click() -> void:
	if audio:
		audio.play("ui_click", -6.0)

func ui_open_sound() -> void:
	if audio:
		audio.play("ui_open", -8.0)

func fill_map(m: UIWidgets.MapView) -> void:
	m.boat_pos = Vector2(boat.global_position.x, boat.global_position.z)
	m.boat_yaw = boat.yaw
	m.lit = Game.state["lit"]
	m.discovered = Game.state["discovered"]
	m.bottles_found = Game.state["bottles"]
	m.objective = Game.next_objective()
	var lp := {}
	for id in world.lighthouses:
		var p: Vector3 = world.lighthouses[id].global_position
		lp[id] = Vector2(p.x, p.z)
	m.lighthouse_pos = lp

func save() -> void:
	if in_title:
		return
	var docked := ""
	var bs: Dictionary = Game.state.get("boat", {})
	if bs.get("docked_at", "") != "" and world.docks.has(bs["docked_at"]):
		var dp: Vector3 = world.docks[bs["docked_at"]]["pos"]
		if Vector2(dp.x - boat.global_position.x, dp.z - boat.global_position.z).length() < 6.0:
			docked = bs["docked_at"]
	Game.state["boat"] = {"x": boat.global_position.x, "z": boat.global_position.z, "yaw": boat.yaw, "docked_at": docked}
	Game.state["weather"] = weather.save_state()
	Game.save_game()

func save_and_quit_to_title() -> void:
	save()
	_clear_aurel()
	get_tree().paused = false
	hud._close_all()
	hud.set_gameplay_visible(false)
	boat.controls_enabled = false
	hud.throttle.value = 0.0
	hud.wheel.angle = 0.0
	in_title = true
	hud.show_title(Game.has_save())

func _notification(what: int) -> void:
	if not ready_done:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()
		if not in_title and not in_sequence and not get_tree().paused and what != NOTIFICATION_WM_CLOSE_REQUEST:
			hud._on_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if in_title:
			if hud.any_menu_open() and not hud.title_menu.visible:
				hud._open(hud.title_menu)
				return
			var now := Time.get_ticks_msec()
			if now - _back_time < 2500:
				get_tree().quit()
			else:
				_back_time = now
				hud.toast("Touchez Retour encore une fois pour quitter.", 2.5)
			return
		save()
		if hud.any_menu_open() and not hud.pause_menu.visible and get_tree().paused:
			hud._open(hud.pause_menu)
		elif get_tree().paused:
			hud._on_resume()
		elif not in_sequence:
			hud._on_pause()

# ------------------------------------------------------------------ automated run (tests/screens)
func _run_test_sequence() -> void:
	var t: Node = load("res://tests/auto_play.gd").new()
	t.main = self
	add_child(t)

# ------------------------------------------------------------------ fleet, creatures, economy (1.1)
func _new_boat(id: String) -> Boat:
	var b := Boat.new()
	b.boat_id = id
	b.name = "Boat_" + id
	b.world = world
	add_child(b)
	b.bumped.connect(_on_bumped)
	b.slammed.connect(_on_slammed)
	return b

## Replaces the boat in place (shipyard purchase / choice): every system follows the new hull.
func _swap_boat(id: String) -> void:
	if boat and boat.boat_id == id:
		return
	var p := boat.global_position
	var y := boat.yaw
	director.clear_all()
	boat.queue_free()
	boat = _new_boat(id)
	boat.place(p, y)
	boat.controls_enabled = false
	weather.follow = boat
	wake.boat = boat
	wake.reset()
	rig.target = boat
	audio.boat = boat
	director.boat = boat
	salvage.boat = boat
	life.boat = boat
	weapons.setup(boat)
	rig.snap()

func _update_threats(dt: float) -> void:
	_hit_cool = maxf(_hit_cool - dt, 0.0)
	var sq = director.squid
	if sq and is_instance_valid(sq):
		if sq.state == GiantSquid.S.APPROACH:
			hud.alert("L'eau s'assombrit sous la coque…", 0.6)
			_rumble_t -= dt
			if _rumble_t <= 0.0:
				_rumble_t = 2.4
				audio.play("rumble", -4.0, randf_range(0.8, 1.0))
				rig.shake(0.08)
				if Game.settings["haptics"]:
					Input.vibrate_handheld(60)
		elif sq.state == GiantSquid.S.GRAB:
			hud.alert("Elle agrippe la coque ! Plein gaz et braque pour t'arracher !", 0.6)
	elif director.any_hunting():
		hud.alert("Des ailerons tournent autour du bateau.", 0.6)

func _on_creature_hit(dmg: float, source: String) -> void:
	if _wrecked or in_sequence:
		return
	var broke := Game.damage_hull(dmg)
	if source != "grip":
		audio.play("creak%d" % (randi() % 3 + 1), 0.0, 0.6)
		audio.play("hull_hit", -2.0, randf_range(0.85, 1.05))
		rig.shake(0.45 if source == "squid" else 0.3)
		if Game.settings["haptics"]:
			Input.vibrate_handheld(160 if source == "squid" else 90)
	if broke:
		_shipwreck()

func _on_creature_killed(kind: String) -> void:
	if kind == "shark":
		Game.state["stats"]["sharks"] = int(Game.state["stats"]["sharks"]) + 1
		_on_reward("shark", Game.REWARDS["shark"], boat.global_position)

func _on_creature_seen(kind: String) -> void:
	if Game.discover_creature(kind):
		var lines: Array = Game.FIRST_SHARK if kind == "shark" else Game.FIRST_SQUID
		hud.show_title_card("Bestiaire\n" + ("Requin-taupe du Nord" if kind == "shark" else "La Mère-Encre"), 3.0)
		get_tree().create_timer(3.2).timeout.connect(func():
			hud.toast(String(lines[0][1]) + "\n" + String(lines[1][1]), 6.0))
	if kind == "squid":
		audio.play("squid_roar", 0.0, 0.9)
		rig.shake(0.6)

func _on_squid_repelled() -> void:
	var first := int(Game.state["stats"]["squid"]) == 0
	Game.state["stats"]["squid"] = int(Game.state["stats"]["squid"]) + 1
	_on_reward("squid", Game.REWARDS["squid_first"] if first else Game.REWARDS["squid"], boat.global_position)
	hud.show_title_card("La Mère-Encre\nrepoussée", 3.0)

func _on_grip(on: bool) -> void:
	if on:
		audio.play("hull_hit", 0.0, 0.7)
		rig.shake(0.5)

func _on_fired(kind: String) -> void:
	match kind:
		"cannon":
			audio.play("cannon", 0.0, randf_range(0.95, 1.05))
			rig.shake(0.35)
		"harpoon":
			audio.play("harpoon", -2.0, randf_range(0.95, 1.1))
		"flare":
			audio.play("flare", -2.0)

func _on_impact(kind: String, hit: bool, pos: Vector3) -> void:
	var d := pos.distance_to(boat.global_position)
	audio.play("splash%d" % (randi() % 3 + 1), clampf(-2.0 - d * 0.08, -20.0, 0.0), 0.7 if kind == "cannon" else 1.0)

func _on_reward(kind: String, amount: int, pos: Vector3) -> void:
	Game.add_coins(amount)
	audio.play("coins", -4.0, randf_range(0.95, 1.05))
	var what := {"crate": "Caisse repêchée", "fish": "Belle prise", "wreck": "Épave fouillée", "shark": "Requin vaincu",
		"squid": "Mère-Encre repoussée", "lighthouse": "Prime du phare", "oeil": "Prime de l'Œil", "bottle": "Bouteille"}
	hud.toast("%s  +%d couronnes" % [what.get(kind, ""), amount], 2.6)

func _shipwreck() -> void:
	if _wrecked:
		return
	_wrecked = true
	in_sequence = true
	boat.controls_enabled = false
	hud.set_gameplay_visible(false)
	director.clear_all()
	audio.play("hull_hit", 0.0, 0.5)
	hud.fade_to(1.0, 0.8)
	await _wait_fade()
	var lost := Game.shipwreck_penalty()
	var port := String(Game.state.get("last_port", "vesper"))
	if not world.docks.has(port):
		port = "vesper"
	var d: Dictionary = world.docks[port]
	boat.place(d["pos"], d["yaw"])
	boat.drag_extra = 0.0
	boat.heave_offset = 0.0
	boat.roll_offset = 0.0
	wake.reset()
	hud.throttle.value = 0.0
	hud.wheel.angle = 0.0
	rig.snap()
	hud.fade_to(0.0, 0.8)
	await _wait_fade()
	var lines: Array = Game.SHIPWRECK.duplicate()
	if lost > 0:
		lines.append(["", "%d couronnes perdues dans les vagues." % lost])
	hud.play_dialogue(lines)
	await hud.dialogue_finished
	_wrecked = false
	save()
	_end_sequence()

# shipyard callbacks (ShipyardUI)
func shipyard_buy(id: String) -> bool:
	if not Game.buy_boat(id):
		return false
	_swap_boat(id)
	audio.play("coins", -2.0, 0.8)
	var lines: Array = Game.BOAT_BOUGHT.get(id, [])
	if not lines.is_empty():
		hud.toast(String(lines[lines.size() - 1][1]), 5.0)
	save()
	return true

func shipyard_select(id: String) -> bool:
	if not Game.select_boat(id):
		return false
	_swap_boat(id)
	save()
	return true

func shipyard_upgrade(kind: String) -> bool:
	if not Game.buy_upgrade(Game.active_boat(), kind):
		return false
	boat.apply_stats()
	weapons.setup(boat)
	audio.play("coins", -4.0, 1.1)
	save()
	return true

func shipyard_repair() -> bool:
	var ok := Game.repair()
	if ok:
		audio.play("creak1", -4.0, 1.2)
		save()
	return ok

func on_shipyard_closed() -> void:
	save()
	_end_sequence()
