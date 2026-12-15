extends Node
## Ocean wave model shared by CPU (buoyancy, camera, props) and GPU (water shader).
## All wave angular frequencies are integer multiples of 2*PI/LOOP so the time can wrap
## every LOOP seconds without any visible discontinuity and without float precision loss.

const LOOP := 600.0
const G := 9.81
const WAVE_COUNT := 6

# Harmonic numbers (period = LOOP / n) and base parameters.
const HARMONICS := [97, 127, 168, 217, 283, 375]
const DIR_DEG := [12.0, -21.0, 37.0, -48.0, 68.0, -75.0]
const BASE_AMP := [0.55, 0.38, 0.24, 0.15, 0.085, 0.05]
const STORM_AMP := [1.55, 1.0, 0.62, 0.36, 0.18, 0.09]
const STEEP := [0.55, 0.6, 0.65, 0.7, 0.7, 0.7]
const PHASE := [0.0, 1.7, 4.1, 2.3, 5.2, 0.9]

var time := 0.0 # wrapped ocean time
var storm := 0.0 # 0..1, drives amplitudes
var wind_angle := 0.0 # radians, rotates the whole wave field slightly

var dirs: PackedVector2Array = PackedVector2Array()
var amps: PackedFloat32Array = PackedFloat32Array()
var ks: PackedFloat32Array = PackedFloat32Array()
var ws: PackedFloat32Array = PackedFloat32Array()
var qs: PackedFloat32Array = PackedFloat32Array()
var phases: PackedFloat32Array = PackedFloat32Array()

var _materials: Array[ShaderMaterial] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	dirs.resize(WAVE_COUNT)
	amps.resize(WAVE_COUNT)
	ks.resize(WAVE_COUNT)
	ws.resize(WAVE_COUNT)
	qs.resize(WAVE_COUNT)
	phases.resize(WAVE_COUNT)
	for i in WAVE_COUNT:
		var w: float = TAU * float(HARMONICS[i]) / LOOP
		ws[i] = w
		ks[i] = w * w / G
		phases[i] = PHASE[i]
	_rebuild()

func register_material(m: ShaderMaterial) -> void:
	if m and not _materials.has(m):
		_materials.append(m)
		_push(m)

func set_storm(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if absf(v - storm) > 0.0005:
		storm = v
		_rebuild()

func _rebuild() -> void:
	for i in WAVE_COUNT:
		var a := deg_to_rad(DIR_DEG[i]) + wind_angle
		dirs[i] = Vector2(cos(a), sin(a))
		amps[i] = lerpf(BASE_AMP[i], STORM_AMP[i], storm)
		# Q normalised so the sum of Q*A*k stays < 1 (no looping crests).
		qs[i] = STEEP[i] / (ks[i] * amps[i] * float(WAVE_COUNT))
	for m in _materials:
		_push(m)

func _push(m: ShaderMaterial) -> void:
	var p := PackedVector4Array()
	var p2 := PackedVector4Array()
	p.resize(WAVE_COUNT)
	p2.resize(WAVE_COUNT)
	for i in WAVE_COUNT:
		p[i] = Vector4(dirs[i].x, dirs[i].y, amps[i], ks[i])
		p2[i] = Vector4(ws[i], qs[i], phases[i], 0.0)
	m.set_shader_parameter("wave_a", p)
	m.set_shader_parameter("wave_b", p2)
	m.set_shader_parameter("chop_base_angle", atan2(dirs[0].y, dirs[0].x))

func advance(delta: float) -> void:
	time = fmod(time + delta, LOOP)
	RenderingServer.global_shader_parameter_set("ocean_time", time)

# Wave groups: slow spatial/temporal modulation of the three longest waves ("sets" of swell).
# Must match group_mod() in water.gdshader. Frequencies are integer multiples of 2*PI/LOOP.
const GROUP_K1 := TAU / 310.0
const GROUP_K2 := TAU / 470.0
const GROUP_W1 := TAU * 3.0 / LOOP
const GROUP_W2 := TAU * 5.0 / LOOP

static func group_mod(x: float, z: float, t: float) -> float:
	var a := sin((x * 0.8 + z * 0.6) * GROUP_K1 - t * GROUP_W1)
	var b := sin((x * -0.5 + z * 0.87) * GROUP_K2 - t * GROUP_W2 + 1.3)
	return 1.0 + 0.32 * a * b + 0.12 * a

## Displacement of the surface point whose rest position is (x, z).
func displacement(x: float, z: float, t: float = -1.0) -> Vector3:
	if t < 0.0:
		t = time
	var d := Vector3(0.0, 0.0, 0.0)
	var g := group_mod(x, z, t)
	for i in WAVE_COUNT:
		var dir := dirs[i]
		var th := ks[i] * (dir.x * x + dir.y * z) - ws[i] * t + phases[i]
		var c := cos(th)
		var amp := amps[i] * (g if i < 3 else 1.0)
		# groups scale height only: horizontal shift (and so steepness) stays bounded
		var qa := qs[i] * amps[i]
		d.x += qa * dir.x * c
		d.z += qa * dir.y * c
		d.y += amp * sin(th)
	return d

## Surface height at the world position (x, z): inverts the horizontal Gerstner shift.
func height(x: float, z: float) -> float:
	var px := x
	var pz := z
	var d := Vector3.ZERO
	for _it in 4:
		d = displacement(px, pz)
		px = x - d.x
		pz = z - d.z
	return displacement(px, pz).y


## Analytic surface normal at world (x, z) (same formula as the shader, at the rest point).
func normal(x: float, z: float) -> Vector3:
	var px := x
	var pz := z
	for _it in 3:
		var d := displacement(px, pz)
		px = x - d.x
		pz = z - d.z
	var g := group_mod(px, pz, time)
	var n := Vector3(0.0, 1.0, 0.0)
	for i in WAVE_COUNT:
		var dir := dirs[i]
		var th := ks[i] * (dir.x * px + dir.y * pz) - ws[i] * time + phases[i]
		var amp := amps[i] * (g if i < 3 else 1.0)
		var wa := ks[i] * amp
		var c := cos(th)
		n.x -= dir.x * wa * c
		n.z -= dir.y * wa * c
		n.y -= qs[i] * ks[i] * amps[i] * sin(th)
	return n.normalized()

## Horizontal surface velocity (orbital drift) at world (x, z), m/s.
func surface_velocity(x: float, z: float) -> Vector3:
	var v := Vector3.ZERO
	for i in WAVE_COUNT:
		var dir := dirs[i]
		var th := ks[i] * (dir.x * x + dir.y * z) - ws[i] * time + phases[i]
		var s := sin(th)
		var qa := qs[i] * amps[i] * ws[i]
		v.x += qa * dir.x * s
		v.z += qa * dir.y * s
		v.y += -amps[i] * ws[i] * cos(th)
	return v
