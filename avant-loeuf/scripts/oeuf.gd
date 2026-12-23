extends CanvasLayer
## Chapitre 1 : dans l’oeuf. On frappe la coquille du bec, là où l’on touche, jusqu’à ce qu’elle cède.
signal fini
const BESOIN := 9
var jeu: Node3D
var m := ShaderMaterial.new()
var f: Array[Vector3] = []
var coups := 0
var actif := false
var _r: ColorRect
var _t := 0.0
var _batt := 0.0
var _choc := Vector2.ZERO
var _inv := 0.0
var _om := -1.6
var _aide: Label
static var _bruit: ImageTexture

static func bruit() -> ImageTexture:
	if _bruit: return _bruit
	var T := 256; var a := FastNoiseLite.new(); a.frequency = .016; a.fractal_octaves = 5; var v := FastNoiseLite.new(); v.seed = 7; v.frequency = .011; v.fractal_type = FastNoiseLite.FRACTAL_RIDGED; v.fractal_octaves = 3; v.fractal_gain = .38; var c := FastNoiseLite.new(); c.noise_type = FastNoiseLite.TYPE_CELLULAR; c.frequency = .07
	var ia := a.get_seamless_image(T, T); var iv := v.get_seamless_image(T, T); var ic := c.get_seamless_image(T, T, true); var o := Image.create(T, T, false, Image.FORMAT_RGB8)
	for y in T:
		for x in T: o.set_pixel(x, y, Color(ia.get_pixel(x, y).r, iv.get_pixel(x, y).r, ic.get_pixel(x, y).r))
	o.generate_mipmaps(); _bruit = ImageTexture.create_from_image(o); return _bruit

func _ready() -> void:
	layer = 6; _r = ColorRect.new(); _r.set_anchors_preset(Control.PRESET_FULL_RECT); _r.mouse_filter = Control.MOUSE_FILTER_IGNORE; m.shader = load("res://shaders/oeuf.gdshader"); m.set_shader_parameter("bruit", bruit()); m.set_shader_parameter("eveil", 0.0); _r.material = m; add_child(_r)
	_aide = jeu.hud._label(jeu.hud.texte, 27, jeu.hud.COQ); _aide.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); _aide.position.y -= 90; _aide.grow_horizontal = Control.GROW_DIRECTION_BOTH; _aide.text = "Touche la coquille"; _aide.modulate.a = 0; add_child(_aide)

func eveille(t := 4.0) -> void: create_tween().tween_method(func(x: float): m.set_shader_parameter("eveil", x), 0.0, 1.0, t)
func passe_ombre(t := 5.0) -> void: create_tween().tween_method(func(x: float): _om = x, -1.5, 1.6, t)

func _input(e: InputEvent) -> void:
	if actif and e is InputEventScreenTouch and e.pressed and not get_tree().paused: tape(e.position)

func tape(pos: Vector2) -> void:
	if not actif or _t < .16: return
	_t = 0.0; _inv = 0.0; var s := _r.size; var p := (pos / s - Vector2(.5, .5)) * Vector2(s.x / s.y, 1.0) * 2.0; p = p.limit_length(1.55); var k := -1
	for i in f.size(): if Vector2(f[i].x, f[i].y).distance_to(p) < .34: k = i
	if k < 0 and f.size() < 14: f.append(Vector3(p.x, p.y, .30))
	elif k >= 0: f[k].z = minf(1.0, f[k].z + .30)
	for i in f.size(): f[i].z = minf(1.0, f[i].z + .035)
	coups += 1; _choc = -p.normalized() * .05; Son.joue("bec_coquille", null, 0.0, randf_range(.95, 1.08))
	if coups % 2 == 0: Son.joue("coquille_craque", null, -4.0)
	if Etat.reglages["vibre"]: Input.vibrate_handheld(22)
	jeu.hud.avance = float(coups) / BESOIN
	if coups >= BESOIN: actif = false; _cede()

func _cede() -> void:
	Son.joue("coquille_cede", null, 2.0); if Etat.reglages["vibre"]: Input.vibrate_handheld(260)
	_aide.modulate.a = 0; var w := create_tween().set_parallel(); for i in f.size(): w.tween_method(func(x: float): f[i].z = maxf(f[i].z, x), f[i].z, 1.0, .5)
	w.tween_method(func(x: float): m.set_shader_parameter("jour", x), 0.0, 1.0, 1.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); w.tween_method(Son.filtre, 1.0, 0.0, 1.3); await w.finished; fini.emit()

func _process(dt: float) -> void:
	_t += dt; _batt = fmod(_batt + dt, .82); var c := exp(-_batt * 9.0) + .7 * exp(-absf(_batt - .24) * 14.0); _choc = _choc.lerp(Vector2.ZERO, 1.0 - exp(-11.0 * dt)); _inv += dt
	_aide.modulate.a = move_toward(_aide.modulate.a, 1.0 if actif and _inv > (1.0 if coups == 0 else 3.5) else 0.0, dt * 1.6)
	m.set_shader_parameter("aspect", _r.size.x / maxf(_r.size.y, 1)); m.set_shader_parameter("coeur", c); m.set_shader_parameter("choc", _choc + Vector2(0, .006 * c)); m.set_shader_parameter("ombre", _om); m.set_shader_parameter("nb", f.size())
	var a := PackedVector3Array(f); a.resize(14); m.set_shader_parameter("fissures", a)
