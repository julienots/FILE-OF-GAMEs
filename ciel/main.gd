extends Node
## Point d'entrée de « Le ciel est bas » : intro Super Essence → chargement du quartier → titre.
## Le chargement est réel : chaque étape de construction (sons, quartier, règles, habitants)
## fait avancer la barre ; une phrase du quartier change pendant l'attente.
const Game = preload("res://ciel/game.gd")
const Splash = preload("res://ciel/ui/splash.gd")
const Settings = preload("res://ciel/core/settings.gd")
const Lines = preload("res://ciel/narrative/lines_fr.gd")

const SKY := Color("a9c8dc")
const CREAM := Color("f2e6cf")
const TAR := Color("3e3f45")
const TERRA := Color("c46a4a")

var game: Node3D
var ui := CanvasLayer.new()
var bar := ProgressBar.new()
var lore := Label.new()
var play_btn := Button.new()
var _lore_i := 0
var _lore_t := 0.0
var _loading := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var s := Settings.new()
	s.load_file()
	var splash := Splash.new()
	add_child(splash)
	splash.play(bool(s.get_value("reduced_motion")))
	await splash.finished
	_build_loading()
	await get_tree().process_frame
	game = Game.new()
	add_child(game)
	var steps: Array = game.build_steps()
	_loading = true
	for i in steps.size():
		steps[i].call()
		bar.value = 100.0 * (i + 1) / steps.size()
		await get_tree().process_frame
	_loading = false
	bar.visible = false
	play_btn.visible = true
	play_btn.grab_focus()

func _build_loading() -> void:
	ui.layer = 50
	add_child(ui)
	var bg := ColorRect.new()
	bg.color = SKY
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(bg)
	# emblème du jeu : une dalle de ciel, ses joints, et la fente
	var emblem := Control.new()
	emblem.set_anchors_preset(Control.PRESET_FULL_RECT)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.draw.connect(func():
		var sz := emblem.size
		var c := sz * Vector2(0.5, 0.34)
		var r := minf(sz.x, sz.y) * 0.17
		emblem.draw_rect(Rect2(c - Vector2(r, r * 0.6), Vector2(r * 2, r * 1.2)), CREAM)
		emblem.draw_rect(Rect2(c - Vector2(r, r * 0.6), Vector2(r * 2, r * 1.2)), TAR, false, 4.0)
		emblem.draw_line(c - Vector2(0, r * 0.6), c + Vector2(0, r * 0.6), TAR, 3.0)
		emblem.draw_rect(Rect2(c + Vector2(r * 0.25, -r * 0.05), Vector2(r * 0.45, r * 0.12)), TAR)
		emblem.draw_circle(c + Vector2(-r * 0.45, -r * 0.1), r * 0.09, TERRA))
	ui.add_child(emblem)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override("separation", 14)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	var k := 1.0
	if win.x > 0:
		k = ui.get_viewport().get_visible_rect().size.x / float(win.x)
	m.add_theme_constant_override("margin_left", int(40 + safe.position.x * k))
	m.add_theme_constant_override("margin_right", int(40 + maxf(0, win.x - safe.end.x) * k))
	m.add_theme_constant_override("margin_bottom", int(36 + maxf(0, win.y - safe.end.y) * k))
	ui.add_child(m)
	m.add_child(v)
	var t := Label.new()
	t.text = "LE CIEL EST BAS"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 40)
	t.add_theme_color_override("font_color", TAR)
	if ResourceLoader.exists("res://studio/fonts/ArchivoBlack.woff2"):
		t.add_theme_font_override("font", load("res://studio/fonts/ArchivoBlack.woff2"))
	v.add_child(t)
	lore.text = Lines.LORE[0]
	lore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore.add_theme_font_size_override("font_size", 18)
	lore.add_theme_color_override("font_color", TAR)
	lore.custom_minimum_size.y = 52
	v.add_child(lore)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 14)
	var fill := StyleBoxFlat.new()
	fill.bg_color = TERRA
	var back := StyleBoxFlat.new()
	back.bg_color = CREAM
	back.border_color = TAR
	back.set_border_width_all(2)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	v.add_child(bar)
	play_btn.text = "Toucher pour jouer"
	play_btn.visible = false
	play_btn.custom_minimum_size = Vector2(320, 64)
	play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play_btn.add_theme_font_size_override("font_size", 22)
	var sb := StyleBoxFlat.new()
	sb.bg_color = TERRA
	sb.set_corner_radius_all(14)
	sb.border_color = TAR
	sb.set_border_width_all(3)
	sb.border_width_bottom = 7
	var sp := sb.duplicate()
	sp.border_width_bottom = 3
	sp.bg_color = TERRA.darkened(0.12)
	play_btn.add_theme_stylebox_override("normal", sb)
	play_btn.add_theme_stylebox_override("hover", sb)
	play_btn.add_theme_stylebox_override("focus", sb)
	play_btn.add_theme_stylebox_override("pressed", sp)
	play_btn.add_theme_color_override("font_color", CREAM)
	play_btn.pressed.connect(_go)
	v.add_child(play_btn)

func _process(delta: float) -> void:
	_lore_t += delta
	if _lore_t > 3.2 and lore:
		_lore_t = 0.0
		_lore_i = (_lore_i + 1) % Lines.LORE.size()
		lore.text = Lines.LORE[_lore_i]

func _unhandled_input(e: InputEvent) -> void:
	if play_btn.visible and ((e is InputEventScreenTouch and e.pressed) or (e is InputEventKey and e.pressed and not e.echo)):
		get_viewport().set_input_as_handled()
		_go()

func _go() -> void:
	if not play_btn.visible:
		return
	play_btn.visible = false
	ui.queue_free()
	set_process(false)
	set_process_unhandled_input(false)
	game.show_title()
