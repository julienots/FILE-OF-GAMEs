extends CanvasLayer
## In-game HUD + menus. Touch input is handled centrally (multi-touch safe).

signal dock_pressed
signal new_game_requested
signal continue_requested
signal settings_changed
signal dialogue_finished
signal fire_pressed

var main: Node
var title_font: FontVariation
var ui_font: FontVariation
var ui_font_bold: FontVariation

var root: Control
var wheel: UIWidgets.Wheel
var throttle: UIWidgets.Throttle
var compass: UIWidgets.Compass
var map_view: UIWidgets.MapView
var dock_button: Button
var top_bar: HBoxContainer
var speed_label: Label
var objective_label: Label
var toast_label: Label
var dialogue_panel: PanelContainer
var dialogue_name: Label
var dialogue_text: Label
var dialogue_hint: Label
var fade_rect: ColorRect
var title_card: Label
var menu_layer: Control
var pause_menu: Control
var settings_menu: Control
var title_menu: Control
var journal_menu: Control
var map_menu: Control
var credits_menu: Control
var journal_text: RichTextLabel
var continue_button: Button
var new_game_button: Button
var _confirm_new := false
var coins_label: Label
var hull_bar: HullBar
var fire_button: Button
var fire_ring: ReloadRing
var alert_label: Label
var work_bar: HullBar
var work_label: Label
var shipyard: ShipyardUI
var _alert_time := 0.0
var _coins_shown := -1
var _coins_flash := 0.0

var _touch := {} # index -> "wheel" | "throttle" | "cam"
var _touch_pos := {}
var _wheel_grab_angle := 0.0
var _wheel_start := 0.0
var _pinch_dist := 0.0
var _dialogue_lines: Array = []
var _dialogue_idx := 0
var _dialogue_chars := 0.0
var _toast_time := 0.0
var _title_time := 0.0
var _fade_target := 0.0
var _fade_speed := 1.0
var gameplay_visible := true
var keyboard_steer := 0.0
var keyboard_throttle_axis := 0.0

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	title_font = FontVariation.new()
	title_font.base_font = load("res://fonts/Cormorant.ttf")
	title_font.variation_opentype = {"wght": 600}
	ui_font = FontVariation.new()
	ui_font.base_font = load("res://fonts/Inter.ttf")
	ui_font.variation_opentype = {"wght": 420}
	ui_font_bold = FontVariation.new()
	ui_font_bold.base_font = load("res://fonts/Inter.ttf")
	ui_font_bold.variation_opentype = {"wght": 650}
	var theme := Theme.new()
	theme.default_font = ui_font
	theme.default_font_size = 22
	theme.set_stylebox("normal", "Button", _sb(Color(0.06, 0.09, 0.1, 0.62), 22))
	theme.set_stylebox("hover", "Button", _sb(Color(0.12, 0.17, 0.18, 0.75), 22))
	theme.set_stylebox("pressed", "Button", _sb(Color(0.2, 0.26, 0.26, 0.85), 22))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_stylebox("disabled", "Button", _sb(Color(0.06, 0.09, 0.1, 0.3), 22))
	theme.set_color("font_color", "Button", Color(0.94, 0.91, 0.84))
	theme.set_color("font_hover_color", "Button", Color(1, 0.97, 0.9))
	theme.set_color("font_pressed_color", "Button", Color(1, 0.85, 0.55))
	theme.set_color("font_color", "Label", Color(0.94, 0.91, 0.84))
	theme.set_stylebox("panel", "PanelContainer", _sb(Color(0.03, 0.05, 0.06, 0.72), 26))
	theme.set_stylebox("slider", "HSlider", _sb(Color(1, 1, 1, 0.15), 6))
	theme.set_stylebox("grabber_area", "HSlider", _sb(Color(0.82, 0.66, 0.32, 0.8), 6))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _sb(Color(0.9, 0.72, 0.36, 0.9), 6))
	root = Control.new()
	root.theme = theme
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_gameplay()
	_build_dialogue()
	_build_menus()
	shipyard = ShipyardUI.new()
	shipyard.hud = self
	shipyard.build(title_font, ui_font_bold)
	menu_layer.add_child(shipyard)
	shipyard.closed.connect(func():
		get_tree().paused = false
		if main and main.has_method("on_shipyard_closed"):
			main.on_shipyard_closed())
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.01, 0.015, 0.02, 1.0)
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_rect)
	title_card = Label.new()
	title_card.add_theme_font_override("font", title_font)
	title_card.add_theme_font_size_override("font_size", 64)
	title_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_card.modulate.a = 0.0
	title_card.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title_card.add_theme_constant_override("shadow_offset_y", 3)
	root.add_child(title_card)

func _sb(col: Color, r: int, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(r)
	s.anti_aliasing = true
	s.content_margin_left = pad + 8
	s.content_margin_right = pad + 8
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	return s

# ------------------------------------------------------------------ build
func _build_gameplay() -> void:
	wheel = UIWidgets.Wheel.new()
	wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel.anchor_top = 1.0
	wheel.anchor_bottom = 1.0
	wheel.offset_left = 40
	wheel.offset_top = -330
	wheel.offset_right = 330
	wheel.offset_bottom = -40
	root.add_child(wheel)
	throttle = UIWidgets.Throttle.new()
	throttle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	throttle.anchor_left = 1.0
	throttle.anchor_right = 1.0
	throttle.anchor_top = 1.0
	throttle.anchor_bottom = 1.0
	throttle.offset_left = -190
	throttle.offset_right = -60
	throttle.offset_top = -420
	throttle.offset_bottom = -40
	root.add_child(throttle)
	compass = UIWidgets.Compass.new()
	compass.font = ui_font_bold
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.anchor_left = 0.5
	compass.anchor_right = 0.5
	compass.offset_left = -330
	compass.offset_right = 330
	compass.offset_top = 22
	compass.offset_bottom = 66
	root.add_child(compass)
	top_bar = HBoxContainer.new()
	top_bar.offset_left = 26
	top_bar.offset_top = 20
	top_bar.add_theme_constant_override("separation", 12)
	root.add_child(top_bar)
	for spec in [["II", "_on_pause"], ["Carte", "_on_map"], ["Journal", "_on_journal"]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(86 if spec[0] == "II" else 130, 64)
		b.pressed.connect(Callable(self, spec[1]))
		top_bar.add_child(b)
	speed_label = Label.new()
	speed_label.anchor_left = 1.0
	speed_label.anchor_right = 1.0
	speed_label.offset_left = -300
	speed_label.offset_right = -30
	speed_label.offset_top = 26
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_label.add_theme_font_override("font", ui_font_bold)
	speed_label.add_theme_font_size_override("font_size", 26)
	speed_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	root.add_child(speed_label)
	objective_label = Label.new()
	objective_label.anchor_left = 0.5
	objective_label.anchor_right = 0.5
	objective_label.offset_left = -420
	objective_label.offset_right = 420
	objective_label.offset_top = 118
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective_label.add_theme_font_override("font", title_font)
	objective_label.add_theme_font_size_override("font_size", 28)
	objective_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	objective_label.add_theme_constant_override("shadow_offset_y", 2)
	objective_label.add_theme_constant_override("shadow_outline_size", 5)
	objective_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.03, 0.45))
	objective_label.add_theme_constant_override("outline_size", 3)
	root.add_child(objective_label)
	toast_label = Label.new()
	toast_label.anchor_left = 0.5
	toast_label.anchor_right = 0.5
	toast_label.anchor_top = 0.5
	toast_label.anchor_bottom = 0.5
	toast_label.offset_left = -520
	toast_label.offset_right = 520
	toast_label.offset_top = -170
	toast_label.offset_bottom = -110
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.add_theme_font_override("font", title_font)
	toast_label.add_theme_font_size_override("font_size", 34)
	toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	toast_label.add_theme_constant_override("shadow_offset_y", 2)
	toast_label.add_theme_constant_override("shadow_outline_size", 5)
	toast_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.03, 0.45))
	toast_label.add_theme_constant_override("outline_size", 3)
	toast_label.modulate.a = 0.0
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_label)
	dock_button = Button.new()
	dock_button.text = "Accoster"
	dock_button.add_theme_font_override("font", ui_font_bold)
	dock_button.add_theme_font_size_override("font_size", 28)
	dock_button.anchor_left = 1.0
	dock_button.anchor_right = 1.0
	dock_button.anchor_top = 1.0
	dock_button.anchor_bottom = 1.0
	dock_button.offset_left = -470
	dock_button.offset_right = -230
	dock_button.offset_top = -170
	dock_button.offset_bottom = -90
	dock_button.add_theme_stylebox_override("normal", _sb(Color(0.55, 0.38, 0.12, 0.85), 30))
	dock_button.add_theme_stylebox_override("hover", _sb(Color(0.65, 0.45, 0.15, 0.9), 30))
	dock_button.add_theme_stylebox_override("pressed", _sb(Color(0.75, 0.55, 0.2, 0.95), 30))
	dock_button.visible = false
	dock_button.pressed.connect(func(): dock_pressed.emit())
	root.add_child(dock_button)
	# crowns + hull (top right, under the speed)
	coins_label = Label.new()
	coins_label.anchor_left = 1.0
	coins_label.anchor_right = 1.0
	coins_label.offset_left = -340
	coins_label.offset_right = -30
	coins_label.offset_top = 64
	coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	coins_label.add_theme_font_override("font", ui_font_bold)
	coins_label.add_theme_font_size_override("font_size", 24)
	coins_label.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	coins_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	root.add_child(coins_label)
	hull_bar = HullBar.new()
	hull_bar.anchor_left = 1.0
	hull_bar.anchor_right = 1.0
	hull_bar.offset_left = -250
	hull_bar.offset_right = -32
	hull_bar.offset_top = 102
	hull_bar.offset_bottom = 124
	hull_bar.label = "Coque"
	hull_bar.font = ui_font_bold
	hull_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hull_bar)
	# weapon / flare button (bottom right, left of the throttle)
	fire_button = Button.new()
	fire_button.anchor_left = 1.0
	fire_button.anchor_right = 1.0
	fire_button.anchor_top = 1.0
	fire_button.anchor_bottom = 1.0
	fire_button.offset_left = -390
	fire_button.offset_right = -230
	fire_button.offset_top = -350
	fire_button.offset_bottom = -190
	fire_button.add_theme_font_override("font", ui_font_bold)
	fire_button.add_theme_font_size_override("font_size", 22)
	fire_button.add_theme_stylebox_override("normal", _sb(Color(0.45, 0.1, 0.07, 0.8), 80, 6))
	fire_button.add_theme_stylebox_override("hover", _sb(Color(0.55, 0.13, 0.08, 0.85), 80, 6))
	fire_button.add_theme_stylebox_override("pressed", _sb(Color(0.75, 0.2, 0.1, 0.95), 80, 6))
	fire_button.add_theme_stylebox_override("disabled", _sb(Color(0.12, 0.1, 0.1, 0.5), 80, 6))
	fire_button.visible = false
	fire_button.pressed.connect(func(): fire_pressed.emit())
	root.add_child(fire_button)
	fire_ring = ReloadRing.new()
	fire_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	fire_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fire_button.add_child(fire_ring)
	alert_label = Label.new()
	alert_label.anchor_left = 0.5
	alert_label.anchor_right = 0.5
	alert_label.offset_left = -520
	alert_label.offset_right = 520
	alert_label.offset_top = 164
	alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alert_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	alert_label.add_theme_font_override("font", title_font)
	alert_label.add_theme_font_size_override("font_size", 32)
	alert_label.add_theme_color_override("font_color", Color(1.0, 0.7, 0.58))
	alert_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	alert_label.add_theme_constant_override("shadow_offset_y", 2)
	alert_label.add_theme_constant_override("shadow_outline_size", 5)
	alert_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.03, 0.45))
	alert_label.add_theme_constant_override("outline_size", 3)
	alert_label.modulate.a = 0.0
	alert_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(alert_label)
	work_label = Label.new()
	work_label.anchor_left = 0.5
	work_label.anchor_right = 0.5
	work_label.anchor_top = 1.0
	work_label.anchor_bottom = 1.0
	work_label.offset_left = -200
	work_label.offset_right = 200
	work_label.offset_top = -150
	work_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	work_label.add_theme_font_override("font", ui_font_bold)
	work_label.add_theme_font_size_override("font_size", 22)
	work_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	work_label.visible = false
	root.add_child(work_label)
	work_bar = HullBar.new()
	work_bar.anchor_left = 0.5
	work_bar.anchor_right = 0.5
	work_bar.anchor_top = 1.0
	work_bar.anchor_bottom = 1.0
	work_bar.offset_left = -170
	work_bar.offset_right = 170
	work_bar.offset_top = -112
	work_bar.offset_bottom = -94
	work_bar.fixed_color = Color(0.55, 0.9, 0.8)
	work_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work_bar.visible = false
	root.add_child(work_bar)

func _build_dialogue() -> void:
	dialogue_panel = PanelContainer.new()
	dialogue_panel.anchor_left = 0.5
	dialogue_panel.anchor_right = 0.5
	dialogue_panel.anchor_top = 1.0
	dialogue_panel.anchor_bottom = 1.0
	dialogue_panel.offset_left = -560
	dialogue_panel.offset_right = 560
	dialogue_panel.offset_top = -250
	dialogue_panel.offset_bottom = -40
	dialogue_panel.visible = false
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dialogue_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_panel.add_child(vb)
	dialogue_name = Label.new()
	dialogue_name.add_theme_font_override("font", ui_font_bold)
	dialogue_name.add_theme_font_size_override("font_size", 22)
	dialogue_name.add_theme_color_override("font_color", Color(0.95, 0.75, 0.42))
	vb.add_child(dialogue_name)
	dialogue_text = Label.new()
	dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_text.add_theme_font_override("font", title_font)
	dialogue_text.add_theme_font_size_override("font_size", 34)
	dialogue_text.custom_minimum_size = Vector2(1000, 100)
	vb.add_child(dialogue_text)
	dialogue_hint = Label.new()
	dialogue_hint.text = "Touchez pour continuer"
	dialogue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dialogue_hint.add_theme_font_size_override("font_size", 16)
	dialogue_hint.modulate.a = 0.6
	vb.add_child(dialogue_hint)

func _make_menu(title: String) -> Array:
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.02, 0.03, 0.45)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.visible = false
	menu_layer.add_child(bg)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(560, 0)
	bg.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	panel.add_child(vb)
	if title != "":
		var t := Label.new()
		t.text = title
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_override("font", title_font)
		t.add_theme_font_size_override("font_size", 52)
		vb.add_child(t)
	return [bg, vb]

func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(420, 72)
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(func():
		if main and main.has_method("ui_click"):
			main.ui_click()
		cb.call())
	parent.add_child(b)
	return b

func _build_menus() -> void:
	menu_layer = Control.new()
	menu_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(menu_layer)
	# title
	title_menu = Control.new()
	title_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_menu.visible = false
	menu_layer.add_child(title_menu)
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.0, 0.01, 0.02, 0.72))
	g.set_color(1, Color(0, 0, 0, 0.0))
	gt.gradient = g
	gt.fill_from = Vector2(0.0, 0.5)
	gt.fill_to = Vector2(0.62, 0.5)
	grad.texture = gt
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_menu.add_child(grad)
	var tvb := VBoxContainer.new()
	tvb.anchor_left = 0.0
	tvb.anchor_right = 0.0
	tvb.anchor_top = 0.5
	tvb.anchor_bottom = 0.5
	tvb.offset_left = 70
	tvb.offset_right = 610
	tvb.offset_top = -300
	tvb.offset_bottom = 360
	tvb.add_theme_constant_override("separation", 14)
	title_menu.add_child(tvb)
	var tl := Label.new()
	tl.text = "BRUME"
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.add_theme_font_override("font", title_font)
	tl.add_theme_font_size_override("font_size", 150)
	tl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	tl.add_theme_constant_override("shadow_offset_y", 4)
	tvb.add_child(tl)
	var st := Label.new()
	st.text = "La Dernière Barque"
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.add_theme_font_override("font", title_font)
	st.add_theme_font_size_override("font_size", 40)
	st.modulate = Color(0.95, 0.85, 0.65)
	tvb.add_child(st)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 40)
	tvb.add_child(sp)
	continue_button = _button(tvb, "Continuer", func(): continue_requested.emit())
	new_game_button = _button(tvb, "Nouvelle traversée", func():
		if Game.has_save() and not _confirm_new:
			_confirm_new = true
			new_game_button.text = "Effacer la partie ? Touchez pour confirmer"
			return
		_confirm_new = false
		new_game_button.text = "Nouvelle traversée"
		new_game_requested.emit())
	_button(tvb, "Réglages", func(): _open(settings_menu))
	_button(tvb, "Crédits", func(): _open(credits_menu))
	# pause
	var pm := _make_menu("Pause")
	pause_menu = pm[0]
	_button(pm[1], "Reprendre", _on_resume)
	_button(pm[1], "Carte", func(): _close_all(); _on_map())
	_button(pm[1], "Journal", func(): _close_all(); _on_journal())
	_button(pm[1], "Réglages", func(): _open(settings_menu))
	_button(pm[1], "Sauvegarder et quitter", func():
		if main: main.save_and_quit_to_title())
	# settings
	var sm := _make_menu("Réglages")
	settings_menu = sm[0]
	var svb: VBoxContainer = sm[1]
	var q := OptionButton.new()
	for n in ["Qualité : Basse", "Qualité : Moyenne", "Qualité : Haute"]:
		q.add_item(n)
	q.selected = int(Game.settings["quality"])
	q.custom_minimum_size = Vector2(420, 64)
	q.item_selected.connect(func(i):
		Game.settings["quality"] = i
		Game.save_settings()
		settings_changed.emit())
	svb.add_child(q)
	var note := Label.new()
	note.text = "La qualité s'applique au prochain chargement de la mer."
	note.add_theme_font_size_override("font_size", 16)
	note.modulate.a = 0.65
	svb.add_child(note)
	_slider(svb, "Sensibilité caméra", "cam_sensitivity", 0.3, 2.5)
	_slider(svb, "Effets sonores", "sfx_volume", 0.0, 1.0)
	_slider(svb, "Musique", "music_volume", 0.0, 1.0)
	var inv := CheckButton.new()
	inv.text = "Inverser l'axe vertical"
	inv.button_pressed = bool(Game.settings["invert_y"])
	inv.toggled.connect(func(v):
		Game.settings["invert_y"] = v
		Game.save_settings())
	svb.add_child(inv)
	_button(svb, "Retour", func(): _back_from_settings())
	# journal
	var jm := _make_menu("Journal de bord")
	journal_menu = jm[0]
	journal_text = RichTextLabel.new()
	journal_text.custom_minimum_size = Vector2(980, 520)
	journal_text.bbcode_enabled = true
	journal_text.add_theme_font_override("normal_font", title_font)
	journal_text.add_theme_font_size_override("normal_font_size", 27)
	journal_text.scroll_active = true
	jm[1].add_child(journal_text)
	_button(jm[1], "Fermer", _close_overlay)
	# map
	map_menu = Control.new()
	map_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_menu.visible = false
	menu_layer.add_child(map_menu)
	var mbg := ColorRect.new()
	mbg.color = Color(0, 0, 0, 0.6)
	mbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_menu.add_child(mbg)
	map_view = UIWidgets.MapView.new()
	map_view.font = ui_font
	map_view.title_font = title_font
	map_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_view.offset_top = 20
	map_view.offset_bottom = -20
	map_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_menu.add_child(map_view)
	var close := Button.new()
	close.text = "Fermer"
	close.custom_minimum_size = Vector2(160, 64)
	close.anchor_left = 1.0
	close.anchor_right = 1.0
	close.offset_left = -200
	close.offset_right = -30
	close.offset_top = 30
	close.offset_bottom = 94
	close.pressed.connect(_close_overlay)
	map_menu.add_child(close)
	# credits
	var cm := _make_menu("Crédits")
	credits_menu = cm[0]
	var cl := Label.new()
	cl.text = "BRUME — La Dernière Barque\nUne production du studio de Julien\n\nConception, code, shaders, modèles, sons et musique :\ngénérés de façon procédurale avec Claude\n\nPolices : Cormorant Garamond & Inter (SIL OFL)\nMoteur : Godot Engine 4.5 (MIT)"
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.add_theme_font_size_override("font_size", 22)
	cm[1].add_child(cl)
	_button(cm[1], "Retour", func(): _open(title_menu if main and main.in_title else pause_menu))

func _slider(parent: Control, label: String, key: String, lo: float, hi: float) -> void:
	var l := Label.new()
	l.text = label
	parent.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01
	s.value = float(Game.settings[key])
	s.custom_minimum_size = Vector2(420, 40)
	s.value_changed.connect(func(v):
		Game.settings[key] = v
		settings_changed.emit())
	s.drag_ended.connect(func(_changed): Game.save_settings())
	parent.add_child(s)

# ------------------------------------------------------------------ menu flow
func _menus() -> Array:
	return [title_menu, pause_menu, settings_menu, journal_menu, map_menu, credits_menu, shipyard]

func _open(m: Control) -> void:
	for x in _menus():
		x.visible = x == m

func _close_all() -> void:
	for x in _menus():
		x.visible = false

func any_menu_open() -> bool:
	for x in _menus():
		if x.visible:
			return true
	return false

func show_title(has_save: bool) -> void:
	continue_button.visible = has_save
	_confirm_new = false
	new_game_button.text = "Nouvelle traversée"
	_open(title_menu)
	set_gameplay_visible(false)

func hide_title() -> void:
	_close_all()

func _back_from_settings() -> void:
	if main and main.in_title:
		_open(title_menu)
	else:
		_open(pause_menu)

func _on_pause() -> void:
	if main and main.in_title:
		return
	if main:
		main.ui_click()
	_open(pause_menu)
	get_tree().paused = true

func _on_resume() -> void:
	_close_all()
	get_tree().paused = false

func _close_overlay() -> void:
	_close_all()
	get_tree().paused = false

func _on_map() -> void:
	if not main or main.in_title:
		return
	main.ui_open_sound()
	main.fill_map(map_view)
	map_view.queue_redraw()
	_open(map_menu)
	get_tree().paused = true

func _on_journal() -> void:
	if not main or main.in_title:
		return
	main.ui_open_sound()
	var t := "[center][i]Pages retrouvées du journal d'Aurel[/i][/center]\n\n"
	var found: Array = Game.state["bottles"]
	if found.is_empty():
		t += "[center]Aucune bouteille pour l'instant. Elles brillent faiblement sur l'eau.[/center]"
	else:
		var sorted := found.duplicate()
		sorted.sort()
		for i in sorted:
			t += Game.BOTTLE_TEXTS[i] + "\n\n"
	t += "\n[center]Phares rallumés : %d / 5[/center]" % Game.lit_count()
	var best: Array = Game.state["bestiary"]
	if not best.is_empty():
		t += "\n\n[center][i]Bestiaire[/i][/center]\n\n"
		for c in ["shark", "squid", "porpoise", "jelly"]:
			if best.has(c):
				t += Game.BESTIARY[c] + "\n\n"
	var st: Dictionary = Game.state["stats"]
	t += "\n[center]Couronnes : %d   ·   Caisses : %d   ·   Prises : %d   ·   Requins : %d   ·   Mère-Encre repoussée : %d[/center]" % [Game.coins(), int(st["crates"]), int(st["fish"]), int(st["sharks"]), int(st["squid"])]
	journal_text.text = t
	_open(journal_menu)
	get_tree().paused = true

func set_gameplay_visible(v: bool) -> void:
	gameplay_visible = v
	for c in [wheel, throttle, compass, top_bar, speed_label, objective_label, coins_label, hull_bar]:
		c.visible = v
	if not v:
		dock_button.visible = false
		fire_button.visible = false
		work_bar.visible = false
		work_label.visible = false
		_touch.clear()

# ------------------------------------------------------------------ dialogue / toasts / fades
func play_dialogue(lines: Array) -> void:
	_dialogue_lines = lines
	_dialogue_idx = 0
	_dialogue_chars = 0.0
	dialogue_panel.visible = true
	_show_line()

func is_dialogue_active() -> bool:
	return dialogue_panel.visible

func _show_line() -> void:
	var line: Array = _dialogue_lines[_dialogue_idx]
	dialogue_name.text = line[0]
	dialogue_name.visible = line[0] != ""
	dialogue_text.text = line[1]
	dialogue_text.visible_characters = 0
	_dialogue_chars = 0.0

func _advance_dialogue() -> void:
	if dialogue_text.visible_characters < dialogue_text.text.length() and dialogue_text.visible_characters != -1:
		dialogue_text.visible_characters = -1
		return
	_dialogue_idx += 1
	if _dialogue_idx >= _dialogue_lines.size():
		dialogue_panel.visible = false
		dialogue_finished.emit()
	else:
		if main:
			main.ui_click()
		_show_line()

var _last_advance_frame := -1

func _tap_dialogue() -> void:
	var f := Engine.get_process_frames()
	if f - _last_advance_frame < 6:
		return
	_last_advance_frame = f
	_advance_dialogue()

## Danger message (creatures), stays while refreshed.
func alert(text: String, duration := 2.5) -> void:
	alert_label.text = text
	_alert_time = duration

func set_hull(frac: float) -> void:
	hull_bar.value = clampf(frac, 0.0, 1.0)

func set_weapon(label: String, can_fire: bool, ready_frac: float, show: bool) -> void:
	fire_button.visible = show and gameplay_visible
	fire_button.text = label
	fire_button.disabled = not can_fire
	fire_ring.value = ready_frac

func set_work(label: String, frac: float) -> void:
	var on := frac >= 0.0 and gameplay_visible
	work_bar.visible = on
	work_label.visible = on
	if on:
		work_label.text = label
		work_bar.value = frac

func open_shipyard() -> void:
	_open(shipyard)
	shipyard.main = main
	shipyard.open()
	get_tree().paused = true

func toast(text: String, duration := 3.5) -> void:
	toast_label.text = text
	_toast_time = duration

func show_title_card(text: String, duration := 4.0) -> void:
	title_card.text = text
	_title_time = duration

func fade_to(alpha: float, speed := 1.2) -> void:
	_fade_target = alpha
	_fade_speed = speed

func is_fade_done() -> bool:
	return absf(fade_rect.color.a - _fade_target) < 0.01

# ------------------------------------------------------------------ update
func _process(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.1)
	fade_rect.color.a = move_toward(fade_rect.color.a, _fade_target, dt * _fade_speed)
	fade_rect.visible = fade_rect.color.a > 0.001
	if _toast_time > 0.0:
		_toast_time -= dt
		toast_label.modulate.a = clampf(minf(_toast_time, 3.0 - (3.0 - _toast_time)) * 2.0, 0.0, 1.0) if _toast_time < 0.5 else move_toward(toast_label.modulate.a, 1.0, dt * 3.0)
	else:
		toast_label.modulate.a = move_toward(toast_label.modulate.a, 0.0, dt * 2.0)
	if _title_time > 0.0:
		_title_time -= dt
		title_card.modulate.a = move_toward(title_card.modulate.a, 1.0 if _title_time > 1.0 else 0.0, dt * 1.0)
	else:
		title_card.modulate.a = move_toward(title_card.modulate.a, 0.0, dt)
	if dialogue_panel.visible and dialogue_text.visible_characters != -1:
		_dialogue_chars += dt * 42.0
		dialogue_text.visible_characters = int(_dialogue_chars)
		if dialogue_text.visible_characters >= dialogue_text.text.length():
			dialogue_text.visible_characters = -1
	# wheel springs back to centre when released
	if not wheel.active and absf(keyboard_steer) < 0.01:
		wheel.angle = move_toward(wheel.angle, 0.0, dt * 2.2)
	if absf(keyboard_steer) > 0.01:
		wheel.angle = clampf(wheel.angle + keyboard_steer * dt * 3.0, -wheel.max_angle, wheel.max_angle)
	if absf(keyboard_throttle_axis) > 0.01:
		throttle.value = clampf(throttle.value + keyboard_throttle_axis * dt * 0.8, -1.0, 1.0)
	wheel.queue_redraw()
	throttle.queue_redraw()
	compass.queue_redraw()
	if _alert_time > 0.0 and _toast_time <= 0.0:
		_alert_time -= dt
		alert_label.modulate.a = move_toward(alert_label.modulate.a, 1.0, dt * 4.0)
	else:
		_alert_time = maxf(_alert_time - dt, 0.0)
		alert_label.modulate.a = move_toward(alert_label.modulate.a, 0.0, dt * 3.0)
	var c := Game.coins()
	if c != _coins_shown:
		if _coins_shown >= 0 and c > _coins_shown:
			_coins_flash = 1.0
		_coins_shown = c
		coins_label.text = "%d couronnes" % c
	_coins_flash = maxf(_coins_flash - dt * 1.2, 0.0)
	coins_label.scale = Vector2.ONE * (1.0 + 0.12 * _coins_flash)
	coins_label.pivot_offset = Vector2(coins_label.size.x, 0)
	hull_bar.queue_redraw()
	fire_ring.queue_redraw()

func steer_value() -> float:
	return wheel.value()

func throttle_value() -> float:
	return throttle.value

# ------------------------------------------------------------------ touch handling
var _finger_button := {}

func _button_at(p: Vector2) -> Button:
	if dock_button.visible and dock_button.get_global_rect().has_point(p):
		return dock_button
	if fire_button.visible and not fire_button.disabled and fire_button.get_global_rect().has_point(p):
		return fire_button
	if top_bar.visible:
		for c in top_bar.get_children():
			if c is Button and (c as Button).get_global_rect().has_point(p):
				return c
	return null

func _hit_buttons(p: Vector2) -> bool:
	if dock_button.visible and dock_button.get_global_rect().has_point(p):
		return true
	if fire_button.visible and fire_button.get_global_rect().has_point(p):
		return true
	if top_bar.visible and top_bar.get_global_rect().has_point(p):
		return true
	if dialogue_panel.visible and dialogue_panel.get_global_rect().has_point(p):
		return true
	return false

func _input(ev: InputEvent) -> void:
	if dialogue_panel.visible and not any_menu_open():
		if ev is InputEventScreenTouch and ev.pressed:
			_tap_dialogue()
			get_viewport().set_input_as_handled()
		return
	# Godot only turns the first finger into mouse clicks: let other fingers press buttons too
	if ev is InputEventScreenTouch and ev.index != 0 and not any_menu_open() and not get_tree().paused and gameplay_visible:
		var bt := _button_at(ev.position)
		if ev.pressed and bt:
			_finger_button[ev.index] = bt
			return
		if not ev.pressed and _finger_button.has(ev.index):
			var b0: Button = _finger_button[ev.index]
			_finger_button.erase(ev.index)
			if b0.visible and b0.get_global_rect().has_point(ev.position):
				b0.pressed.emit()
			return
	if not gameplay_visible or any_menu_open() or get_tree().paused:
		_touch.clear()
		wheel.active = false
		throttle.active = false
		return
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			if _hit_buttons(t.position):
				return
			var target := "cam"
			if wheel.get_global_rect().grow(40).has_point(t.position):
				target = "wheel"
				wheel.active = true
				var c := wheel.get_global_rect().get_center()
				_wheel_grab_angle = (t.position - c).angle()
				_wheel_start = wheel.angle
			elif throttle.get_global_rect().grow(30).has_point(t.position):
				target = "throttle"
				throttle.active = true
				throttle.value = throttle.value_at(t.position.y - throttle.get_global_rect().position.y)
			_touch[t.index] = target
			_touch_pos[t.index] = t.position
			_update_pinch()
		else:
			if _touch.get(t.index, "") == "wheel":
				wheel.active = false
			if _touch.get(t.index, "") == "throttle":
				throttle.active = false
			_touch.erase(t.index)
			_touch_pos.erase(t.index)
			_update_pinch()
	elif ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		if not _touch.has(d.index):
			return
		var kind: String = _touch[d.index]
		_touch_pos[d.index] = d.position
		match kind:
			"wheel":
				var c := wheel.get_global_rect().get_center()
				var a := (d.position - c).angle()
				var delta_a := wrapf(a - _wheel_grab_angle, -PI, PI)
				wheel.angle = clampf(_wheel_start + delta_a, -wheel.max_angle, wheel.max_angle)
				# allow continuous turning past the start angle
				_wheel_grab_angle = a
				_wheel_start = wheel.angle
			"throttle":
				throttle.value = throttle.value_at(d.position.y - throttle.get_global_rect().position.y)
			"cam":
				var cams := _cam_touches()
				if cams.size() >= 2:
					var p0: Vector2 = _touch_pos[cams[0]]
					var p1: Vector2 = _touch_pos[cams[1]]
					var dist := p0.distance_to(p1)
					if _pinch_dist > 10.0 and main:
						main.camera_zoom(_pinch_dist / maxf(dist, 1.0))
					_pinch_dist = dist
				elif main:
					main.camera_orbit(d.relative.x, d.relative.y)
	elif ev is InputEventMouseButton and main:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			main.camera_zoom(0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			main.camera_zoom(1.1)

func _cam_touches() -> Array:
	var out := []
	for k in _touch:
		if _touch[k] == "cam":
			out.append(k)
	return out

func _update_pinch() -> void:
	var cams := _cam_touches()
	if cams.size() >= 2:
		_pinch_dist = (_touch_pos[cams[0]] as Vector2).distance_to(_touch_pos[cams[1]])
	else:
		_pinch_dist = 0.0


class HullBar extends Control:
	var value := 1.0
	var label := ""
	var font: Font
	var fixed_color := Color(0, 0, 0, 0)
	func _draw() -> void:
		var h := size.y
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(_box(Color(0, 0, 0, 0.45)), r)
		var col := fixed_color
		if col.a == 0.0:
			col = Color(0.85, 0.25, 0.18).lerp(Color(0.55, 0.82, 0.45), smoothstep(0.15, 0.7, value))
		if value > 0.01:
			draw_style_box(_box(col), Rect2(Vector2(2, 2), Vector2((size.x - 4) * value, h - 4)))
		if label != "" and font:
			draw_string(font, Vector2(-70, h * 0.78), label, HORIZONTAL_ALIGNMENT_RIGHT, 62, 18, Color(0.94, 0.91, 0.84))
	func _box(c: Color) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.set_corner_radius_all(int(size.y * 0.5))
		s.anti_aliasing = true
		return s

class ReloadRing extends Control:
	var value := 1.0
	func _draw() -> void:
		if value >= 0.999:
			return
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 6.0
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * value, 48, Color(1.0, 0.85, 0.55, 0.9), 6.0, true)
