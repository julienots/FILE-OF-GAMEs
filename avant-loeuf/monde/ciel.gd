extends Node3D
## Ciel, soleil, lune, brouillard et ambiance. Poser `heure` (0..24) quand on veut : c'est une lecture de tableau.
## couverture 0..1 (nuages), rouge 0..1 (fin du monde), luminosite (réglage du joueur), eclair(), qualite(0..3), abri 0..1 (dans un bâtiment).

var heure := 6.5: set = _heure
var couverture := 0.0: set = _couv
var luminosite := 1.0: set = _lum
var rouge := 0.0: set = _rouge
## 0 dehors, 1 dans le poulailler : l'oeil s'habitue, la pénombre reste lisible. monde.gd le règle tout seul d'après la caméra.
var abri := 0.0: set = _abri
var soleil: DirectionalLight3D
var env: Environment
var monde_env: WorldEnvironment
var _mat: ShaderMaterial
var _flash := 0.0
var _suite := 0.0
var _derive := 0.0
var _peint := -99.0
var _sale := true
## État de la lumière pour les matières éclairées au sommet (herbe, feuillages) : dir, direct, haut, cote, bas. `tour` change à chaque réglage.
var lampe_ciel := {}
var tour := 0

## Tableau d'ambiance : heure -> réglages, tout est interpolé. Couleurs linéaires.
## l lumière directe (rvb * énergie), z zénith, c côté, b rebond du sol (ambiante), f brume, d densité, v voile, e éclat du ciel, x exposition
## p parts de ciel (jour, soir, aube, nuit), s soleil dans la brume, t teinte du ciel, h brume au ras du sol, a saturation
const T := {
	0.0: {"l": Color(.30, .42, .66), "z": Color(.050, .080, .150), "c": Color(.040, .062, .105), "b": Color(.016, .020, .022), "f": Color(.020, .033, .056), "d": .0040, "v": .20, "e": 1.0, "x": 1.35, "p": Vector4(0, 0, 0, 1), "s": .05, "t": Color(1, 1, 1), "h": .020, "a": .82},
	4.6: {"l": Color(.22, .32, .52), "z": Color(.050, .080, .150), "c": Color(.045, .062, .100), "b": Color(.016, .020, .022), "f": Color(.026, .038, .062), "d": .0050, "v": .22, "e": 1.0, "x": 1.35, "p": Vector4(0, 0, 0, 1), "s": .05, "t": Color(1, 1, 1), "h": .035, "a": .85},
	5.6: {"l": Color(.02, .02, .02), "z": Color(.14, .17, .27), "c": Color(.20, .17, .20), "b": Color(.05, .045, .045), "f": Color(.16, .15, .20), "d": .0060, "v": .22, "e": .32, "x": 1.2, "p": Vector4(0, 0, 1, .5), "s": .10, "t": Color(.85, .85, 1.1), "h": .055, "a": .95},
	6.2: {"l": Color(1.30, .66, .30), "z": Color(.24, .27, .38), "c": Color(.46, .32, .26), "b": Color(.14, .10, .065), "f": Color(.50, .37, .31), "d": .0062, "v": .24, "e": .72, "x": 1.05, "p": Vector4(0, 0, 1, 0), "s": .22, "t": Color(1.05, .95, .95), "h": .070, "a": 1.06},
	6.9: {"l": Color(2.35, 1.42, .74), "z": Color(.30, .35, .47), "c": Color(.55, .43, .34), "b": Color(.20, .15, .09), "f": Color(.64, .52, .43), "d": .0048, "v": .22, "e": .92, "x": 1.0, "p": Vector4(0, .15, .85, 0), "s": .20, "t": Color(1.05, .98, .94), "h": .055, "a": 1.08},
	9.0: {"l": Color(2.55, 2.10, 1.55), "z": Color(.36, .47, .66), "c": Color(.52, .54, .55), "b": Color(.22, .19, .12), "f": Color(.56, .62, .68), "d": .0018, "v": .20, "e": 1.0, "x": 1.0, "p": Vector4(1, 0, 0, 0), "s": .08, "t": Color(1, 1, 1), "h": .010, "a": 1.06},
	12.5: {"l": Color(2.75, 2.45, 2.02), "z": Color(.40, .53, .74), "c": Color(.50, .56, .62), "b": Color(.24, .21, .13), "f": Color(.52, .62, .74), "d": .0013, "v": .18, "e": 1.05, "x": 1.0, "p": Vector4(1, 0, 0, 0), "s": .05, "t": Color(1, 1, 1), "h": .0, "a": 1.05},
	16.5: {"l": Color(2.65, 2.18, 1.55), "z": Color(.36, .47, .66), "c": Color(.52, .53, .52), "b": Color(.23, .19, .11), "f": Color(.56, .60, .64), "d": .0015, "v": .18, "e": 1.0, "x": 1.0, "p": Vector4(1, 0, 0, 0), "s": .08, "t": Color(1, 1, .98), "h": .0, "a": 1.06},
	18.6: {"l": Color(2.60, 1.68, .86), "z": Color(.31, .37, .50), "c": Color(.56, .45, .34), "b": Color(.22, .16, .085), "f": Color(.62, .52, .42), "d": .0021, "v": .20, "e": .98, "x": 1.0, "p": Vector4(.2, .8, 0, 0), "s": .18, "t": Color(1.05, 1, .92), "h": .006, "a": 1.09},
	19.5: {"l": Color(2.45, 1.26, .46), "z": Color(.27, .29, .40), "c": Color(.56, .37, .24), "b": Color(.21, .13, .06), "f": Color(.66, .44, .28), "d": .0029, "v": .24, "e": .88, "x": 1.0, "p": Vector4(0, 1, 0, 0), "s": .24, "t": Color(1.14, .96, .80), "h": .014, "a": 1.12},
	20.3: {"l": Color(.75, .28, .10), "z": Color(.16, .17, .27), "c": Color(.32, .19, .17), "b": Color(.09, .055, .04), "f": Color(.30, .19, .18), "d": .0036, "v": .24, "e": .46, "x": 1.12, "p": Vector4(0, 1, 0, .25), "s": .22, "t": Color(1.08, .84, .86), "h": .022, "a": 1.02},
	21.0: {"l": Color(.01, .01, .015), "z": Color(.075, .10, .18), "c": Color(.075, .085, .125), "b": Color(.024, .026, .028), "f": Color(.050, .062, .095), "d": .0040, "v": .22, "e": .55, "x": 1.3, "p": Vector4(0, .22, 0, 1), "s": .08, "t": Color(.85, .85, 1.0), "h": .022, "a": .88},
	21.8: {"l": Color(.27, .38, .60), "z": Color(.052, .083, .155), "c": Color(.042, .064, .108), "b": Color(.016, .020, .022), "f": Color(.021, .034, .058), "d": .0040, "v": .20, "e": 1.0, "x": 1.35, "p": Vector4(0, 0, 0, 1), "s": .05, "t": Color(1, 1, 1), "h": .020, "a": .82},
}
const DIRECTE := 0.36
var _cles: Array = T.keys()

func _init() -> void:
	name = "Ciel"
	add_to_group("ciel")
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://monde/ciel.gdshader")
	for n in ["jour", "soir", "aube", "couvert"]: _mat.set_shader_parameter(n, load("res://matieres/ciel_%s.jpg" % n))
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = _mat
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.0
	env.fog_light_energy = 1.0
	env.adjustment_enabled = true
	monde_env = WorldEnvironment.new()
	monde_env.environment = env
	add_child(monde_env)
	soleil = DirectionalLight3D.new()
	soleil.name = "Soleil"
	soleil.shadow_enabled = true
	soleil.shadow_bias = 0.03
	soleil.shadow_normal_bias = 1.1
	soleil.shadow_blur = 1.2
	soleil.light_angular_distance = 0.0
	add_child(soleil)
	qualite(2)
	_applique()

func qualite(n: int) -> void:
	soleil.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][clampi(n, 0, 3)]
	soleil.directional_shadow_max_distance = [16.0, 28.0, 42.0, 60.0][clampi(n, 0, 3)]
	soleil.directional_shadow_split_1 = 0.22 if n < 3 else 0.09
	soleil.directional_shadow_split_2 = 0.24
	soleil.directional_shadow_split_3 = 0.5
	soleil.directional_shadow_fade_start = 0.8
	soleil.directional_shadow_blend_splits = n >= 2

func _heure(h: float) -> void:
	heure = fposmod(h, 24.0); _sale = true
	if not is_inside_tree() or absf(heure - _peint) > 0.2: _applique()
func _couv(c: float) -> void: couverture = clampf(c, 0, 1); _sale = true
func _lum(c: float) -> void: luminosite = c; _sale = true
func _rouge(c: float) -> void: rouge = clampf(c, 0, 1); _sale = true
func _abri(c: float) -> void: abri = clampf(c, 0, 1); _sale = true

func eclair() -> void:
	_flash = 1.0; _suite = 0.22

func _process(dt: float) -> void:
	_derive = fposmod(_derive + dt * 0.00022, 1.0)
	_mat.set_shader_parameter("derive", _derive)
	if _flash > 0.0 or _suite > 0.0:
		_flash = maxf(_flash - dt * 4.5, 0.0)
		if _suite > 0.0:
			_suite -= dt
			if _suite <= 0.0: _flash = 0.75
		_sale = true
	if _sale: _applique()

static func dir_soleil(h: float) -> Vector3:
	## Direction vers le soleil : lever à l'est, midi au sud, coucher à l'ouest (fin d'été en France).
	var t := (h - 13.0) / 7.35
	var az := t * 1.62
	var el := deg_to_rad(54.0) * cos(clampf(t, -1.35, 1.35) * PI / 2)
	return Vector3(-sin(az) * cos(el), sin(el), cos(az) * cos(el)).normalized()

static func dir_lune(h: float) -> Vector3:
	var t := (fposmod(h + 12.0, 24.0) - 12.5) / 6.5
	var el := deg_to_rad(24.0 + 18.0 * cos(clampf(t, -1, 1) * PI / 2))
	return Vector3(-sin(t * 1.1 - 0.35) * cos(el), sin(el), cos(t * 1.1 - 0.35) * cos(el)).normalized()

func lu(h: float) -> Dictionary:
	## Ligne du tableau interpolée pour l'heure h.
	var i := 0
	while i + 1 < _cles.size() and _cles[i + 1] <= h: i += 1
	var a: Dictionary = T[_cles[i]]
	var b: Dictionary = T[_cles[(i + 1) % _cles.size()]]
	var fin: float = _cles[i + 1] if i + 1 < _cles.size() else 24.0
	var t := smoothstep(0.0, 1.0, (h - float(_cles[i])) / (fin - float(_cles[i])))
	var r := {}
	for k in a: r[k] = lerp(a[k], b[k], t)
	return r

static func _v(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)

func _applique() -> void:
	_sale = false
	_peint = heure
	var k := lu(heure)
	var nuit := heure < 5.6 or heure > 21.0
	var so := dir_soleil(heure)
	var lu_ := dir_lune(heure)
	var d := lu_ if nuit else so
	d.y = maxf(d.y, 0.045); d = d.normalized()
	soleil.basis = Basis.looking_at(-d, Vector3.UP)
	var couv := couverture
	var l: Color = k["l"]
	var gris := Color.WHITE * l.get_luminance()
	l = l.lerp(gris, couv * 0.7) * (1.0 - 0.86 * couv)
	l = l.lerp(Color(l.get_luminance() * 2.3 + .25, .06, .03), rouge * 0.85)
	l += Color(3.0, 3.3, 4.2) * _flash
	var e := maxf(maxf(l.r, l.g), maxf(l.b, 0.001))
	soleil.light_color = Color(l.r / e, l.g / e, l.b / e).linear_to_srgb()
	# Le rendu Compatibility ajoute la lumière ombrée en sRGB : à énergie égale elle paraît trois fois plus forte.
	soleil.light_energy = e * DIRECTE
	soleil.shadow_opacity = 1.0 if not nuit else 0.92
	soleil.visible = e > 0.015
	var rg := Color(1.75, .34, .26)
	var f: Color = k["f"]
	f = f.lerp(Color.WHITE * f.get_luminance() * 0.86, couv * 0.75)
	f = f.lerp(f.get_luminance() * rg + Color(.035, .002, .0), rouge * 0.9)
	f += Color(.20, .23, .32) * _flash
	env.fog_light_color = f.linear_to_srgb()
	env.fog_density = float(k["d"]) * (1.0 + 1.3 * couv) * (1.0 + rouge)
	env.fog_height = 1.6
	env.fog_height_density = float(k["h"])
	env.fog_sun_scatter = float(k["s"]) * (1.0 - couv)
	for n in [["haut", "z"], ["cote", "c"], ["bas", "b"]]:
		var c: Color = k[n[1]]
		c = c.lerp(Color.WHITE * c.get_luminance(), couv * 0.6) * (1.0 - 0.12 * couv)
		c = c.lerp(c.get_luminance() * rg, rouge * 0.8)
		_mat.set_shader_parameter(n[0], _v(c)); lampe_ciel[n[0]] = _v(c)
	_mat.set_shader_parameter("parts", k["p"])
	_mat.set_shader_parameter("couverture", couv)
	_mat.set_shader_parameter("eclat", float(k["e"]))
	_mat.set_shader_parameter("teinte", _v(k["t"]))
	_mat.set_shader_parameter("soleil", so)
	_mat.set_shader_parameter("lune", lu_)
	_mat.set_shader_parameter("feu", _v(l) * (0.0 if nuit else 1.0) * smoothstep(-0.02, 0.03, so.y))
	_mat.set_shader_parameter("brume", _v(f))
	_mat.set_shader_parameter("halo", _v(l) * env.fog_sun_scatter)
	_mat.set_shader_parameter("voile", float(k["v"]) * (1.0 + 0.5 * couv))
	_mat.set_shader_parameter("eclair", _flash)
	_mat.set_shader_parameter("rouge", rouge)
	env.ambient_light_energy = 1.0 + 0.5 * abri
	env.tonemap_exposure = float(k["x"]) * luminosite * (1.0 + (0.7 if nuit else 0.22) * abri)
	env.adjustment_saturation = float(k["a"])
	env.adjustment_contrast = 1.04
	lampe_ciel["dir"] = d; lampe_ciel["direct"] = _v(l) * DIRECTE; tour += 1
