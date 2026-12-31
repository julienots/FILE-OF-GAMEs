class_name Terrain
extends RefCounted
## Analytic archipelago height field. Used by island meshes, collision, docks and tests.

const SEABED := -26.0

# name, center x, z, radius, peak height, seed, cliffiness
const ISLANDS := [
	{"id": "vesper", "name": "Port-Vesper", "pos": Vector2(-120, 1040), "r": 210.0, "h": 34.0, "seed": 11, "cliff": 0.3},
	{"id": "sterne", "name": "Île Basse", "pos": Vector2(-700, 330), "r": 150.0, "h": 22.0, "seed": 23, "cliff": 0.2},
	{"id": "corbeaux", "name": "Île aux Corbeaux", "pos": Vector2(-880, -560), "r": 190.0, "h": 96.0, "seed": 37, "cliff": 0.85, "cove": 0.9},
	{"id": "kerhaven", "name": "Kerhaven", "pos": Vector2(120, -1060), "r": 230.0, "h": 58.0, "seed": 41, "cliff": 0.55, "cove": 1.6},
	{"id": "recif", "name": "Le Récif", "pos": Vector2(980, -330), "r": 120.0, "h": 44.0, "seed": 53, "cliff": 0.7, "cove": 3.3},
	{"id": "veuve", "name": "La Veuve", "pos": Vector2(820, 660), "r": 170.0, "h": 40.0, "seed": 67, "cliff": 0.45},
	{"id": "oeil", "name": "L'Œil", "pos": Vector2(0, -40), "r": 85.0, "h": 18.0, "seed": 79, "cliff": 0.6},
	{"id": "dents", "name": "Les Dents", "pos": Vector2(420, 260), "r": 55.0, "h": 48.0, "seed": 83, "cliff": 0.9, "teeth": 1.0},
	{"id": "sel", "name": "Îlot du Sel", "pos": Vector2(-420, -180), "r": 60.0, "h": 11.0, "seed": 97, "cliff": 0.3},
	{"id": "phoque", "name": "Roc du Phoque", "pos": Vector2(560, -820), "r": 48.0, "h": 40.0, "seed": 101, "cliff": 0.9, "teeth": 0.6},
	{"id": "guet", "name": "Le Guet", "pos": Vector2(-1180, 120), "r": 70.0, "h": 46.0, "seed": 103, "cliff": 0.7, "teeth": 0.45},
]

static var _noise: FastNoiseLite
static var _noise2: FastNoiseLite

static func _init_noise() -> void:
	if _noise:
		return
	_noise = FastNoiseLite.new()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.012
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 4
	_noise.seed = 1234
	_noise2 = FastNoiseLite.new()
	_noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise2.frequency = 0.05
	_noise2.fractal_octaves = 3
	_noise2.seed = 99

static func island_height(isl: Dictionary, x: float, z: float) -> float:
	_init_noise()
	var c: Vector2 = isl["pos"]
	var r: float = isl["r"]
	var dx := x - c.x
	var dz := z - c.y
	var dist := sqrt(dx * dx + dz * dz)
	if dist > r * 1.9:
		return SEABED
	var sd: float = isl["seed"]
	var ang := atan2(dz, dx)
	# coastline wobble
	var wob := _noise.get_noise_2d(cos(ang) * 60.0 + sd * 31.0, sin(ang) * 60.0 - sd * 17.0) * 0.35
	wob += _noise2.get_noise_2d(x * 0.6 + sd, z * 0.6) * 0.08
	var d := dist / (r * (1.0 + wob))
	var peak: float = isl["h"]
	var cliff: float = isl["cliff"]
	# smooth dome with a cliff band near the coast
	var core := 1.0 - smoothstep(0.0, 1.0, d)
	var dome := pow(core, lerpf(1.6, 0.7, cliff))
	var shelf := 1.0 - smoothstep(0.92, 1.0 + 0.35 * (1.0 - cliff), d)
	var h := SEABED + (2.6 - SEABED) * shelf
	h = maxf(h, SEABED + (peak - SEABED) * dome * 0.15)
	h += (peak - 1.0) * dome * shelf
	# ridges / hills
	var n := _noise.get_noise_2d(x + sd * 100.0, z - sd * 50.0)
	h += n * peak * 0.35 * dome
	h += _noise2.get_noise_2d(x * 1.7, z * 1.7 + sd) * 1.2 * shelf
	# sea cliffs: a broken plateau dropping sheer into the water, with buttresses and gullies;
	# a cove stays open where the dock lands
	var cw := smoothstep(0.5, 0.7, cliff)
	if cw > 0.0 and d < 1.05:
		if isl.has("cove"):
			cw *= smoothstep(0.35, 0.75, absf(angle_difference(ang, float(isl["cove"]))))
		var gully := absf(_noise2.get_noise_2d(x * 0.9 + sd * 7.0, z * 0.9 - sd * 3.0))
		var dc := d + gully * 0.16 + _noise2.get_noise_2d(x * 2.0, z * 2.0 + sd) * 0.02
		# isolated stacks: channels split the rock into teeth of uneven height
		var teeth: float = isl.get("teeth", 0.0)
		if teeth > 0.0:
			var ch := absf(_noise2.get_noise_2d(x * 0.55 + sd * 3.0, z * 0.55 + sd))
			dc += teeth * (0.55 * (1.0 - smoothstep(0.0, 0.16, ch)) + 0.35 * maxf(_noise.get_noise_2d(x * 2.2 + sd * 9.0, z * 2.2), -0.2))
			peak *= lerpf(1.0, clampf(0.75 + 1.5 * _noise.get_noise_2d(x * 1.6 - sd * 5.0, z * 1.6), 0.35, 1.25), teeth)
		var wall := 1.0 - smoothstep(0.86, 0.98, dc)
		var tilt := cos(ang - sd) * 0.16 * minf(d, 1.0)
		var top := peak * (0.62 + 0.3 * core + tilt + n * 0.3)
		var ledge := peak * 0.12 * (1.0 - smoothstep(0.93, 1.0, dc))
		h = lerpf(h, maxf(minf(h, 0.6 + shelf), maxf(ledge, 0.0) * (1.0 - wall) + top * wall), cw * shelf)
	return h

static func height(x: float, z: float) -> float:
	var h := SEABED
	for isl in ISLANDS:
		var c: Vector2 = isl["pos"]
		var r: float = isl["r"]
		if absf(x - c.x) > r * 1.9 or absf(z - c.y) > r * 1.9:
			continue
		h = maxf(h, island_height(isl, x, z))
	return h

static func normal(x: float, z: float) -> Vector3:
	var e := 1.0
	return Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized()

static func island_by_id(id: String) -> Dictionary:
	for isl in ISLANDS:
		if isl["id"] == id:
			return isl
	return {}

## Walks from the island centre along dir until the water is deep enough for docking.
static func find_dock(isl: Dictionary, preferred_angle: float) -> Dictionary:
	var c: Vector2 = isl["pos"]
	var best := {}
	for attempt in 24:
		var a := preferred_angle + (attempt / 2) * 0.26 * (1.0 if attempt % 2 == 0 else -1.0)
		var dir := Vector2(cos(a), sin(a))
		var shore := Vector2.ZERO
		var found_shore := false
		var t := 0.0
		while t < float(isl["r"]) * 1.8:
			var p := c + dir * t
			var h := height(p.x, p.y)
			if not found_shore and h < 0.8:
				shore = p
				found_shore = true
			if found_shore and h < -3.2:
				var length := (p - shore).length()
				if length < 45.0:
					best = {"shore": shore, "end": p, "dir": dir, "angle": a}
					return best
				break
			t += 1.0
	return best
