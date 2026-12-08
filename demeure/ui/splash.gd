extends CanvasLayer
## Intro Super Essence Studio (skill splash-super-essence), pour « Ce qui demeure ».
## Uniquement les PNG officiels de studio/ : le logo n'est ni redessiné, ni recoloré, ni étiré.
## Minutage : mot 0,15 s (rebond 0,62 → 1) · point 0,72 s (chute, rebond, anneau) · reflet 1,05 s ·
## « STUDIO » 1,1 s · fondu au noir 2,35 s (0,35 s). Toucher pour passer après un premier visionnage complet.
## Mouvement réduit : simple fondu, sans rebond ni reflet.
signal finished

const WORD := "res://studio/super-essence-mot.png"
const DOT := "res://studio/super-essence-point.png"
const SEEN := "user://demeure/studio.cfg"
var reduced := false
var skippable := false
var _done := false
var word := TextureRect.new()
var dot := TextureRect.new()
var ring := Control.new()
var studio := Label.new()
var veil := ColorRect.new()
var shine := ShaderMaterial.new()
var _ring_t := -1.0
var _t := -1.0

func play(reduce_motion: bool) -> void:
	reduced = reduce_motion
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not (ResourceLoader.exists(WORD) and ResourceLoader.exists(DOT)):
		_finish.call_deferred()
		return
	var cfg := ConfigFile.new()
	skippable = cfg.load(SEEN) == OK and cfg.get_value("intro", "seen", false)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.gui_input.connect(_on_input)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color("000000")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var tw: Texture2D = load(WORD)
	var td: Texture2D = load(DOT)
	var view := root.get_viewport_rect().size
	var w := view.x * 0.62
	var sz := Vector2(w, w * tw.get_height() / tw.get_width())
	var origin := (view - sz) * 0.5 - Vector2(0, sz.y * 0.25)
	for pair in [[word, tw], [dot, td]]:
		var r: TextureRect = pair[0]
		r.texture = pair[1]
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.position = origin
		r.size = sz
		r.pivot_offset = sz * 0.5
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(r)
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float sweep = -0.3;
void fragment(){
	vec4 c = texture(TEXTURE, UV);
	float band = smoothstep(0.08, 0.0, abs(UV.x - sweep - UV.y * 0.25));
	COLOR = vec4(mix(c.rgb, vec3(1.0), band * 0.85), c.a);
}"""
	shine.shader = sh
	word.material = shine
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(_draw_ring)
	root.add_child(ring)
	studio.text = "S T U D I O"
	studio.add_theme_font_size_override("font_size", int(sz.y * 0.16))
	studio.add_theme_color_override("font_color", Color(1, 1, 1, 0.72))
	studio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	studio.position = Vector2(0, origin.y + sz.y * 1.05)
	studio.size = Vector2(view.x, sz.y * 0.3)
	studio.modulate.a = 0.0
	root.add_child(studio)
	veil.color = Color.BLACK
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.modulate.a = 0.0
	root.add_child(veil)
	word.modulate.a = 0.0
	dot.modulate.a = 0.0
	# attendre que les textures soient envoyées et le shader compilé (pas de saut)
	await get_tree().process_frame
	await get_tree().process_frame
	_t = 0.0

func _on_input(e: InputEvent) -> void:
	if skippable and ((e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed) or (e is InputEventKey and e.pressed)):
		_finish()

func _unhandled_key_input(e: InputEvent) -> void:
	_on_input(e)

func _process(delta: float) -> void:
	if _t < 0.0 or _done:
		return
	_t += delta
	var t := _t
	if reduced:
		var a := clampf(t / 0.4, 0.0, 1.0) * (1.0 - clampf((t - 2.35) / 0.35, 0.0, 1.0))
		word.modulate.a = a
		dot.modulate.a = a
		studio.modulate.a = a * 0.72
	else:
		# mot : apparition avec rebond (0,62 → 1)
		var u := clampf((t - 0.15) / 0.45, 0.0, 1.0)
		word.modulate.a = clampf((t - 0.15) / 0.12, 0.0, 1.0)
		word.scale = Vector2.ONE * lerpf(0.62, 1.0, _back(u))
		# point : chute d'en haut, rebond, anneau
		var v := clampf((t - 0.72) / 0.42, 0.0, 1.0)
		dot.modulate.a = clampf((t - 0.72) / 0.06, 0.0, 1.0)
		dot.position.y = word.position.y - (1.0 - _bounce(v)) * word.size.y * 1.6
		if t >= 0.92 and _ring_t < 0.0:
			_ring_t = 0.0
		if _ring_t >= 0.0:
			_ring_t += delta
			ring.queue_redraw()
		# reflet
		shine.set_shader_parameter("sweep", lerpf(-0.3, 1.3, clampf((t - 1.05) / 0.5, 0.0, 1.0)))
		studio.modulate.a = clampf((t - 1.1) / 0.3, 0.0, 1.0)
	veil.modulate.a = clampf((t - 2.35) / 0.35, 0.0, 1.0)
	if t >= 2.72:
		var cfg := ConfigFile.new()
		DirAccess.make_dir_recursive_absolute("user://demeure")
		cfg.set_value("intro", "seen", true)
		cfg.save(SEEN)
		_finish()

func _draw_ring() -> void:
	if _ring_t < 0.0 or _ring_t > 0.6:
		return
	var k := _ring_t / 0.6
	# le point jaune est à droite du mot : on centre l'anneau sur sa position approximative
	var c := dot.position + dot.size * Vector2(0.93, 0.72)
	ring.draw_arc(c, lerpf(6.0, dot.size.y * 0.55, k), 0, TAU, 48, Color(Color("fccc24"), 1.0 - k), 4.0)

static func _back(x: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3) + c1 * pow(x - 1.0, 2)

static func _bounce(x: float) -> float:
	if x < 0.6:
		return (x / 0.6) * (x / 0.6)
	var y := (x - 0.8) / 0.2
	return 1.0 - 0.12 * (1.0 - y * y) if x < 1.0 else 1.0

func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	queue_free()
