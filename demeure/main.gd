extends Node
## Point d'entrée de « Ce qui demeure » : intro Super Essence → chargement → monde.
## Le chargement est réel : sons, lecture de la sauvegarde, rattrapage des mois écoulés
## pendant l'absence (la barre avance mois par mois), peinture du relief, interface.
const App = preload("res://demeure/app.gd")
const Splash = preload("res://demeure/ui/splash.gd")
const Style = preload("res://demeure/ui/style.gd")
const T = preload("res://demeure/narrative/textes.gd")

var app
var ui := CanvasLayer.new()
var bar := ProgressBar.new()
var lore := Label.new()
var step_label := Label.new()
var play_btn: Button
var emblem := Control.new()
var _lore_i := 0
var _lore_t := 0.0
var _t := 0.0
var ready_to_play := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var splash := Splash.new()
	add_child(splash)
	splash.play(App.reduced_motion())
	await splash.finished
	_build_loading()
	await get_tree().process_frame
	app = App.new()
	add_child(app)
	var steps: Array = app.build_steps()
	for i in steps.size():
		step_label.text = steps[i][0]
		while true:
			var done: bool = steps[i][1].call()
			var part: float = app.step_progress() if steps[i][0].begins_with("Rattrapage") else 1.0
			bar.value = 100.0 * (i + (part if not done else 1.0)) / steps.size()
			await get_tree().process_frame
			if done:
				break
	bar.visible = false
	step_label.text = ""
	play_btn.visible = true
	ready_to_play = true

func _build_loading() -> void:
	ui.layer = 50
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = Style.theme()
	ui.add_child(root)
	var bg := ColorRect.new()
	bg.color = Style.INK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	emblem.set_anchors_preset(Control.PRESET_FULL_RECT)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.draw.connect(func():
		var sz := emblem.size
		Style.draw_emblem(emblem, sz * Vector2(0.5, 0.3), minf(sz.x, sz.y) * 0.17, _t))
	root.add_child(emblem)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	var k := 1.0
	if win.x > 0:
		k = root.get_viewport_rect().size.x / float(win.x)
	m.add_theme_constant_override("margin_left", int(48 + safe.position.x * k))
	m.add_theme_constant_override("margin_right", int(48 + maxf(0, win.x - safe.end.x) * k))
	m.add_theme_constant_override("margin_bottom", int(30 + maxf(0, win.y - safe.end.y) * k))
	root.add_child(m)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	var t := Style.label(T.TITLE, 40, Style.PARCH, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	lore.text = T.LORE[0]
	lore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore.add_theme_font_size_override("font_size", 18)
	lore.add_theme_color_override("font_color", Style.PARCH)
	lore.custom_minimum_size.y = 52
	v.add_child(lore)
	step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step_label.add_theme_font_size_override("font_size", 14)
	step_label.add_theme_color_override("font_color", Color(Style.PARCH, 0.65))
	v.add_child(step_label)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 14)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Style.CLAY
	fill.set_corner_radius_all(7)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(Style.PARCH, 0.12)
	back.border_color = Style.PARCH
	back.set_border_width_all(2)
	back.set_corner_radius_all(7)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	v.add_child(bar)
	play_btn = Style.button("Toucher pour jouer", "pousse", "primary", 64)
	play_btn.name = "Jouer"
	play_btn.visible = false
	play_btn.custom_minimum_size.x = 340
	play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play_btn.pressed.connect(_go)
	v.add_child(play_btn)

func _process(delta: float) -> void:
	_t += delta
	if not ui.is_inside_tree():
		return
	emblem.queue_redraw()
	_lore_t += delta
	if _lore_t > 3.4:
		_lore_t = 0.0
		_lore_i = (_lore_i + 1) % T.LORE.size()
		lore.text = T.LORE[_lore_i]

## Le relâcher du doigt n'importe où lance le jeu une fois tout chargé
## (les Button reçoivent aussi le toucher, mais on ne dépend pas que d'eux).
func _unhandled_input(e: InputEvent) -> void:
	if not ready_to_play:
		return
	if (e is InputEventScreenTouch and not e.pressed) or (e is InputEventKey and e.pressed and not e.echo):
		get_viewport().set_input_as_handled()
		_go()

func _go() -> void:
	if not ready_to_play:
		return
	ready_to_play = false
	ui.queue_free()
	set_process(false)
	set_process_unhandled_input(false)
	app.begin()
