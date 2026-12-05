extends CanvasLayer
## Intro Super Essence Studio (skill splash-super-essence, Claude Inter).
## Utilise UNIQUEMENT les PNG officiels déposés dans studio/ : le logo n'est jamais redessiné.
## Si un fichier manque, l'intro est sautée (signal finished immédiat) et le jeu démarre comme avant.
## Minutage : mot 0,15 s (rebond 0,62 → 1) · point 0,72 s (chute, rebond, anneau) · reflet 1,05 s ·
## « STUDIO » 1,1 s · fondu au noir 2,35 s pendant 0,35 s, puis le voile s'efface sur le titre en 0,25 s. Toucher pour passer après un premier visionnage complet.
signal finished

const WORD := "res://studio/super-essence-mot.png"
const DOT := "res://studio/super-essence-point.png"
const SEEN := "user://studio.cfg"
const BLACK := Color("000000")
const YELLOW := Color("fccc24")
const LOGO_WIDTH := 0.62   # part de la largeur d'écran

const FIELD := "user://field.cfg"
var reduced := false        # mouvement réduit : simple fondu, sans rebond ni reflet
var skippable := false
var playing := false
var root: Control
var word: TextureRect
var dot: TextureRect
var ring: Control
var studio: Label
var veil: ColorRect
var shine: ShaderMaterial
var _ring_t := -1.0
var _ring_center := Vector2.ZERO
var _done := false
var elapsed := -1.0         # temps écoulé depuis le début de l'animation (après préchauffage)

static func available() -> bool:
	return ResourceLoader.exists(WORD) and ResourceLoader.exists(DOT)

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not available():
		finish.call_deferred()
		return
	var cfg := ConfigFile.new()
	skippable = cfg.load(SEEN) == OK and cfg.get_value("intro", "seen", false) == true
	# UI-005 : réglage « Mouvement réduit » du jeu (ui.gd, user://field.cfg).
	var opts := ConfigFile.new()
	if opts.load(FIELD) == OK and opts.get_value("options", "calm", false) == true:
		reduced = true
	playing = true
	build()
	# Préchauffage : textures envoyées et shader du reflet compilé avant de lancer le minutage,
	# sinon la première image bloque et l'animation saute (skill : attendre le décodage).
	shine.set_shader_parameter("sweep", -0.3)
	word.modulate.a = 0.004
	dot.modulate.a = 0.004
	await get_tree().process_frame
	await get_tree().process_frame
	if not _done:
		play()

func build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := ColorRect.new()
	bg.color = BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var tex_word: Texture2D = load(WORD)
	var tex_dot: Texture2D = load(DOT)
	var view := get_viewport().get_visible_rect().size
	var w := view.x * LOGO_WIDTH
	var size := Vector2(w, w * tex_word.get_height() / tex_word.get_width())
	var origin := (view - size) * 0.5 - Vector2(0, size.y * 0.25)
	word = frame(tex_word, origin, size)
	shine = ShaderMaterial.new()
	shine.shader = Shader.new()
	shine.shader.code = """shader_type canvas_item;
uniform float sweep = -0.3;
void fragment(){
	vec4 c = texture(TEXTURE, UV);
	float band = smoothstep(0.09, 0.0, abs(UV.x - sweep + (UV.y - 0.5) * 0.25));
	COLOR = vec4(mix(c.rgb, vec3(1.0), band * 0.85), c.a);
}"""
	word.material = shine
	dot = frame(tex_dot, origin, size)
	# Centre du point d'après ses pixels opaques (mêmes cadrages pour le mot et le point).
	var used := tex_dot.get_image().get_used_rect()
	var k := size.x / tex_dot.get_width()
	_ring_center = origin + (Vector2(used.position) + Vector2(used.size) * 0.5) * k
	ring = Control.new()
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(_draw_ring)
	root.add_child(ring)
	studio = Label.new()
	studio.text = "S  T  U  D  I  O"
	studio.add_theme_font_size_override("font_size", maxi(14, int(size.y * 0.16)))
	studio.add_theme_color_override("font_color", Color(1, 1, 1, 0.72))
	studio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	studio.position = Vector2(0, origin.y + size.y * 1.12)
	studio.size = Vector2(view.x, size.y * 0.3)
	studio.modulate.a = 0.0
	root.add_child(studio)
	veil = ColorRect.new()
	veil.color = BLACK
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.modulate.a = 0.0
	root.add_child(veil)

func frame(tex: Texture2D, pos: Vector2, size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.position = pos
	r.size = size
	r.pivot_offset = size * 0.5
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate.a = 0.0
	root.add_child(r)
	return r

func play() -> void:
	playing = true
	elapsed = 0.0
	var t := create_tween().set_parallel(true)
	if reduced:
		t.tween_property(word, "modulate:a", 1.0, 0.4).set_delay(0.15)
		t.tween_property(dot, "modulate:a", 1.0, 0.4).set_delay(0.15)
		t.tween_property(studio, "modulate:a", 1.0, 0.4).set_delay(1.1)
	else:
		word.scale = Vector2.ONE * 0.62
		t.tween_property(word, "modulate:a", 1.0, 0.12).set_delay(0.15)
		t.tween_property(word, "scale", Vector2.ONE, 0.5).set_delay(0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var rest := dot.position
		dot.position = rest - Vector2(0, get_viewport().get_visible_rect().size.y * 0.6)
		t.tween_property(dot, "modulate:a", 1.0, 0.05).set_delay(0.72)
		t.tween_property(dot, "position", rest, 0.55).set_delay(0.72).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		t.tween_callback(func(): _ring_t = 0.0).set_delay(0.95)
		t.tween_method(func(v): shine.set_shader_parameter("sweep", v), -0.3, 1.3, 0.6).set_delay(1.05)
		t.tween_property(studio, "modulate:a", 1.0, 0.35).set_delay(1.1)
	t.tween_property(veil, "modulate:a", 1.0, 0.35).set_delay(2.35)
	t.chain().tween_callback(complete)

func _process(dt: float) -> void:
	if elapsed >= 0.0:
		elapsed += dt
	if _ring_t >= 0.0:
		_ring_t += dt
		if _ring_t > 0.6:
			_ring_t = -1.0
		ring.queue_redraw()

func _draw_ring() -> void:
	if _ring_t < 0.0:
		return
	var k := _ring_t / 0.6
	ring.draw_arc(_ring_center, lerpf(6.0, 90.0, k), 0, TAU, 48, Color(YELLOW, 1.0 - k), 3.0 * (1.0 - k) + 1.0)

func complete() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SEEN)
	cfg.set_value("intro", "seen", true)
	cfg.save(SEEN)
	finish()

func finish() -> void:
	if _done:
		return
	_done = true
	playing = false
	finished.emit()
	if not is_instance_valid(veil):
		queue_free()
		return
	# Sortie douce : seul le voile noir reste, puis s'efface sur le titre (0,25 s).
	for c in root.get_children():
		if c != veil:
			c.visible = false
	veil.modulate.a = 1.0
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(veil, "modulate:a", 0.0, 0.25)
	t.tween_callback(queue_free)

func _input(e: InputEvent) -> void:
	if not playing:
		return
	# Pendant l'intro, aucun toucher n'atteint le titre en dessous.
	get_viewport().set_input_as_handled()
	if skippable and (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
		finish()
