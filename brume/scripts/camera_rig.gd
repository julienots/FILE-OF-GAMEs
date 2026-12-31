extends Node3D
## Third-person orbit camera with smoothing, touch orbit, pinch zoom, auto-recenter,
## water/terrain avoidance, shake, and cinematic override.

var target: Node3D
var cam: Camera3D
var orbit_yaw := 0.0 # relative to boat heading
var orbit_pitch := 0.24
var distance := 9.5
var min_dist := 4.5
var max_dist := 22.0
var _idle := 0.0
var _pos := Vector3.ZERO
var _look := Vector3.ZERO
var _shake := 0.0
var _heading := 0.0
var cinematic := false
var cine_pos := Vector3.ZERO
var cine_look := Vector3.ZERO
var _cine_blend := 0.0

func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 52.0
	cam.near = 0.1
	cam.far = 4000.0
	add_child(cam)
	cam.current = true

func snap() -> void:
	if not target:
		return
	_heading = float(target.get("yaw"))
	_compute(1.0)
	cam.global_position = _pos
	cam.look_at(_look, Vector3.UP)

func orbit(dx: float, dy: float) -> void:
	var sens: float = Game.settings["cam_sensitivity"]
	var inv := -1.0 if Game.settings["invert_y"] else 1.0
	orbit_yaw -= dx * 0.006 * sens
	orbit_pitch = clampf(orbit_pitch + dy * 0.005 * sens * inv, -0.05, 1.25)
	_idle = 0.0

func zoom(factor: float) -> void:
	distance = clampf(distance * factor, min_dist, max_dist)
	_idle = 0.0

func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)

func _compute(blend: float) -> void:
	var tp := target.global_position
	var h := _heading + PI + orbit_yaw
	var dir := Vector3(sin(h) * cos(orbit_pitch), sin(orbit_pitch), cos(h) * cos(orbit_pitch))
	# bigger boats are filmed from further back; the lens is long, like a chase boat's camera
	var sc := lerpf(1.0, float((target.get("hs") as Vector3).z), 0.62) if target.get("hs") != null else 1.0
	var look := tp + Vector3(0, 1.75 * sc, 0)
	var desired := look + dir * distance * sc
	# keep above the water surface and terrain
	var wh := Ocean.height(desired.x, desired.z) + 0.8
	var th := Terrain.height(desired.x, desired.z) + 1.5
	desired.y = maxf(desired.y, maxf(wh, th))
	_pos = _pos.lerp(desired, blend)
	_look = _look.lerp(look, blend)

func _process(delta: float) -> void:
	if not target:
		return
	var dt := clampf(delta, 0.0, 0.1)
	# heading follows the boat smoothly (so the camera does not jitter with yaw oscillation)
	var by: float = float(target.get("yaw"))
	_heading = lerp_angle(_heading, by, clampf(dt * 2.2, 0.0, 1.0))
	_idle += dt
	var spd: float = float(target.get("speed"))
	if _idle > 3.5 and spd > 1.5:
		orbit_yaw = lerp_angle(orbit_yaw, 0.0, clampf(dt * 0.6, 0.0, 1.0))
		orbit_pitch = lerpf(orbit_pitch, 0.24, clampf(dt * 0.5, 0.0, 1.0))
	_compute(clampf(dt * 6.0, 0.0, 1.0))
	var p := _pos
	var l := _look
	_cine_blend = move_toward(_cine_blend, 1.0 if cinematic else 0.0, dt * 0.5)
	if _cine_blend > 0.0:
		var e := smoothstep(0.0, 1.0, _cine_blend)
		p = p.lerp(cine_pos, e)
		l = l.lerp(cine_look, e)
	if _shake > 0.0:
		_shake = maxf(_shake - dt * 1.5, 0.0)
		var s := _shake * _shake * 0.25
		p += Vector3(randf_range(-s, s), randf_range(-s, s), randf_range(-s, s))
	cam.global_position = p
	if p.distance_to(l) > 0.01:
		cam.look_at(l, Vector3.UP)
	# subtle FOV breathing with speed
	cam.fov = lerpf(cam.fov, 52.0 + clampf(spd, 0.0, 12.0) * 0.55, clampf(dt * 2.0, 0.0, 1.0))
