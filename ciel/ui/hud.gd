extends CanvasLayer
## Interface : commandes tactiles, action contextuelle, sous-titres, conversation, carnet, menus.
## Les doigts sont suivis par index : joystick, regard et boutons fonctionnent en même temps.
## Les menus (un seul doigt) utilisent des boutons standard, d'au moins 48 dp.
const Lines = preload("res://ciel/narrative/lines_fr.gd")

signal action_pressed
signal signal_pressed
signal choice_made(index: int)
signal dialogue_advance
signal menu(command: String)
signal option_changed(key: String, value: Variant)
signal hint_requested

# Palette du projet (5 couleurs) : crème, ciel pastel, vert haie, terre cuite, goudron
const CREAM := Color("f2e6cf")
const SKY := Color("a9c8dc")
const HEDGE := Color("5e7a4f")
const TERRA := Color("c46a4a")
const TAR := Color("3e3f45")

var player: Node3D
var settings: RefCounted
var touch_enabled := true
var in_dialogue := false
var root := Control.new()
var safe := MarginContainer.new()
var stick_center := Vector2.ZERO
var stick_vec := Vector2.ZERO
var _move_id := -1
var _look_id := -1
var _look_last := Vector2.ZERO
var _button_ids := {}
var _btn := {}                       # nom -> TouchButton
var prompt := Label.new()
var objective := Label.new()
var clock := Label.new()
var subtitle_box := PanelContainer.new()
var subtitle := RichTextLabel.new()
var _subs: Array = []                # [{"who","text","t"}]
var toast := Label.new()
var _toast_t := 0.0
var dialogue_panel := PanelContainer.new()
var dialogue_name := Label.new()
var dialogue_text := RichTextLabel.new()
var dialogue_choices := VBoxContainer.new()
var fade := ColorRect.new()
var dev := Label.new()
var menus := Control.new()
var title_font: Font
var stick_draw := Control.new()
var min_px := 48.0
var reticle := Control.new()
var _has_action := false

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists("res://studio/fonts/ArchivoBlack.woff2"):
		title_font = load("res://studio/fonts/ArchivoBlack.woff2")
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	add_child(root)
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(safe)
	var game_ui := Control.new()
	game_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_ui.name = "GameUI"
	safe.add_child(game_ui)
	stick_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	stick_draw.draw.connect(_draw_stick)
	game_ui.add_child(stick_draw)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	reticle.draw.connect(_draw_reticle)
	game_ui.add_child(reticle)
	# objectif et heure, en haut à gauche, sobres
	objective.position = Vector2(14, 10)
	objective.size = Vector2(520, 60)
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective.add_theme_font_size_override("font_size", 15)
	objective.add_theme_color_override("font_color", CREAM)
	objective.add_theme_color_override("font_outline_color", TAR)
	objective.add_theme_constant_override("outline_size", 3)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(TAR, 0.72)
	plate.set_corner_radius_all(8)
	plate.content_margin_left = 10
	plate.content_margin_right = 10
	plate.content_margin_top = 5
	plate.content_margin_bottom = 5
	objective.add_theme_stylebox_override("normal", plate)
	objective.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	clock.add_theme_stylebox_override("normal", plate)
	game_ui.add_child(objective)
	clock.add_theme_font_size_override("font_size", 14)
	clock.add_theme_color_override("font_color", CREAM)
	clock.add_theme_color_override("font_outline_color", TAR)
	clock.add_theme_constant_override("outline_size", 5)
	game_ui.add_child(clock)
	# boutons tactiles
	for b in [["action", "Action"], ["signal", "Signe"], ["pause", "II"], ["carnet", "Carnet"]]:
		var tb := TouchButton.new()
		tb.text = b[1]
		tb.kind = b[0]
		tb.font = title_font
		game_ui.add_child(tb)
		_btn[b[0]] = tb
	_btn["signal"].visible = false
	prompt.add_theme_font_size_override("font_size", 17)
	prompt.add_theme_color_override("font_color", TAR)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ps := StyleBoxFlat.new()
	ps.bg_color = CREAM
	ps.set_corner_radius_all(6)
	ps.content_margin_left = 10
	ps.content_margin_right = 10
	ps.content_margin_top = 4
	ps.content_margin_bottom = 4
	prompt.add_theme_stylebox_override("normal", ps)
	game_ui.add_child(prompt)
	# sous-titres
	subtitle_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.bbcode_enabled = true
	subtitle.fit_content = true
	subtitle.scroll_active = false
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_box.add_child(subtitle)
	game_ui.add_child(subtitle_box)
	subtitle_box.visible = false
	toast.add_theme_font_size_override("font_size", 15)
	toast.add_theme_color_override("font_color", TAR)
	var ts := ps.duplicate()
	ts.bg_color = SKY
	toast.add_theme_stylebox_override("normal", ts)
	toast.visible = false
	game_ui.add_child(toast)
	_build_dialogue(game_ui)
	dev.add_theme_font_size_override("font_size", 12)
	dev.add_theme_color_override("font_color", Color(1, 1, 0.7))
	dev.add_theme_color_override("font_outline_color", Color.BLACK)
	dev.add_theme_constant_override("outline_size", 4)
	dev.position = Vector2(14, 80)
	dev.visible = false
	game_ui.add_child(dev)
	menus.set_anchors_preset(Control.PRESET_FULL_RECT)
	menus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(menus)
	fade.color = Color.BLACK
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.modulate.a = 0.0
	root.add_child(fade)
	get_viewport().size_changed.connect(layout)
	layout()

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	var bn := StyleBoxFlat.new()
	bn.bg_color = CREAM
	bn.border_color = TAR
	bn.set_border_width_all(2)
	bn.border_width_bottom = 5
	bn.set_corner_radius_all(10)
	bn.content_margin_left = 16
	bn.content_margin_right = 16
	bn.content_margin_top = 8
	bn.content_margin_bottom = 8
	var bp := bn.duplicate()
	bp.border_width_bottom = 2
	bp.content_margin_top = 11
	bp.bg_color = CREAM.darkened(0.12)
	var bh := bn.duplicate()
	bh.bg_color = CREAM.lightened(0.3)
	bh.border_color = TERRA
	for s in ["normal", "focus"]:
		t.set_stylebox(s, "Button", bn if s == "normal" else bh)
	t.set_stylebox("hover", "Button", bh)
	t.set_stylebox("pressed", "Button", bp)
	t.set_color("font_color", "Button", TAR)
	t.set_color("font_hover_color", "Button", TAR)
	t.set_color("font_pressed_color", "Button", TAR)
	t.set_color("font_focus_color", "Button", TAR)
	t.set_color("font_color", "Label", TAR)
	var panel := StyleBoxFlat.new()
	panel.bg_color = CREAM
	panel.border_color = TAR
	panel.set_border_width_all(3)
	panel.set_corner_radius_all(12)
	panel.set_content_margin_all(18)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_color("default_color", "RichTextLabel", TAR)
	return t

# ------------------------------------------------------------------ disposition
func layout() -> void:
	var vs := root.get_viewport_rect().size
	# 48 dp minimum, convertis en pixels d'interface
	var dpi := float(DisplayServer.screen_get_dpi())
	var win := Vector2(DisplayServer.window_get_size())
	# fenêtre inconnue (sans écran, ou avant la première image) : on raisonne à l'échelle 1
	var ui_scale := win.y / maxf(vs.y, 1.0) if win.y > 1.0 else 1.0
	min_px = 48.0 * maxf(dpi, 96.0) / 160.0 / maxf(ui_scale, 0.25)
	# jamais plus d'un sixième de la hauteur : les commandes ne doivent pas masquer la scène
	min_px = clampf(min_px, 28.0, vs.y / 6.0)
	var sc: float = settings.get_value("controls_scale") if settings else 1.0
	var big := maxf(min_px * 1.9, 96.0) * sc
	var small := maxf(min_px * 1.15, 58.0) * sc
	# zone sûre (encoches, barres)
	var sa := DisplayServer.get_display_safe_area()
	var margin := Vector4(12, 8, 12, 8)
	if sa.size.x > 0 and win.x > 0 and OS.has_feature("mobile"):
		var k := vs.x / win.x
		margin = Vector4(maxf(12, sa.position.x * k), maxf(8, sa.position.y * k), maxf(12, (win.x - sa.end.x) * k), maxf(8, (win.y - sa.end.y) * k))
	safe.add_theme_constant_override("margin_left", int(margin.x))
	safe.add_theme_constant_override("margin_top", int(margin.y))
	safe.add_theme_constant_override("margin_right", int(margin.z))
	safe.add_theme_constant_override("margin_bottom", int(margin.w))
	var area := Vector2(vs.x - margin.x - margin.z, vs.y - margin.y - margin.w)
	var left := bool(settings.get_value("left_handed")) if settings else false
	var ax := area.x - big - 24 if not left else 24.0
	_btn["action"].position = Vector2(ax, area.y - big - 34)
	_btn["action"].size = Vector2(big, big)
	_btn["signal"].size = Vector2(small, small)
	_btn["signal"].position = Vector2(ax + (-small - 18 if not left else big + 18), area.y - small - 40)
	_btn["pause"].size = Vector2(small, small)
	_btn["pause"].position = Vector2(area.x - small - 8 if not left else 8.0, 8)
	_btn["carnet"].size = Vector2(small * 1.6, small)
	_btn["carnet"].position = Vector2(area.x - small * 2.6 - 22 if not left else small + 22, 8)
	prompt.position = Vector2(ax + big * 0.5 - 140, area.y - big - 78)
	prompt.size = Vector2(280, 30)
	clock.position = Vector2(area.x - small * 2.6 - 110 if not left else small * 2.6 + 50, 18)
	objective.size.x = minf(520.0, area.x * 0.5)
	var w := minf(area.x * 0.62, 640.0)
	subtitle_box.position = Vector2((area.x - w) * 0.5, area.y - 150)
	subtitle_box.size = Vector2(w, 0)
	subtitle.custom_minimum_size = Vector2(w - 24, 0)
	dialogue_panel.position = Vector2(area.x * 0.18, area.y * 0.48)
	dialogue_panel.size = Vector2(area.x * 0.64, area.y * 0.5)
	dialogue_panel.custom_minimum_size = Vector2(area.x * 0.64, 0)
	toast.position = Vector2(14, 70)
	_apply_subtitle_style()
	stick_draw.queue_redraw()

func _apply_subtitle_style() -> void:
	var sizes := [17, 21, 27]
	var idx: int = settings.get_value("subtitle_size") if settings else 1
	var fs: int = sizes[clampi(idx, 0, 2)]
	subtitle.add_theme_font_size_override("normal_font_size", fs)
	subtitle.add_theme_font_size_override("bold_font_size", fs)
	dialogue_text.add_theme_font_size_override("normal_font_size", fs)
	var sb := StyleBoxFlat.new()
	var bg: bool = settings.get_value("subtitle_bg") if settings else true
	sb.bg_color = Color(0.1, 0.1, 0.12, 0.78) if bg else Color(0, 0, 0, 0)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	subtitle_box.add_theme_stylebox_override("panel", sb)
	subtitle.add_theme_color_override("default_color", CREAM)
	subtitle.add_theme_color_override("font_outline_color", Color.BLACK)
	subtitle.add_theme_constant_override("outline_size", 0 if bg else 6)

# ------------------------------------------------------------------ entrées tactiles
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_touch(e)
	elif e is InputEventScreenDrag:
		_drag(e)

func _touch(e: InputEventScreenTouch) -> void:
	var p := _to_ui(e.position)
	if e.pressed:
		if not touch_enabled or menus.get_child_count() > 0:
			return
		if in_dialogue:
			return
		for k in _btn:
			var b: Control = _btn[k]
			if b.visible and b.get_global_rect().grow(6).has_point(p):
				_button_ids[e.index] = k
				b.pressed = true
				b.queue_redraw()
				get_viewport().set_input_as_handled()
				return
		var left := bool(settings.get_value("left_handed")) if settings else false
		var vs := root.get_viewport_rect().size
		var move_side := p.x < vs.x * 0.45 if not left else p.x > vs.x * 0.55
		if move_side and _move_id == -1:
			_move_id = e.index
			stick_center = p
			stick_vec = Vector2.ZERO
		elif _look_id == -1:
			_look_id = e.index
			_look_last = p
		get_viewport().set_input_as_handled()
	else:
		if _button_ids.has(e.index):
			var k: String = _button_ids[e.index]
			_button_ids.erase(e.index)
			var b: Control = _btn[k]
			b.pressed = false
			b.queue_redraw()
			if b.get_global_rect().grow(20).has_point(p):
				_press(k)
		if e.index == _move_id:
			_move_id = -1
			stick_vec = Vector2.ZERO
		if e.index == _look_id:
			_look_id = -1
		_push_move()
		stick_draw.queue_redraw()

func _drag(e: InputEventScreenDrag) -> void:
	var p := _to_ui(e.position)
	if e.index == _move_id:
		var r: float = 70.0 * (settings.get_value("controls_scale") if settings else 1.0)
		var d := p - stick_center
		if d.length() > r:
			stick_center = p - d.normalized() * r      # le centre suit le doigt
			d = p - stick_center
		stick_vec = d / r
		_push_move()
		stick_draw.queue_redraw()
		get_viewport().set_input_as_handled()
	elif e.index == _look_id:
		var delta := p - _look_last
		_look_last = p
		if player and touch_enabled and not in_dialogue:
			player.add_look(delta * 0.22)
		get_viewport().set_input_as_handled()

## Les événements reçus par _input sont déjà dans l'espace du viewport (étirement appliqué) ;
## l'interface vit dans un CanvasLayer sans transformation : rien à convertir.
func _to_ui(screen: Vector2) -> Vector2:
	return screen

func _push_move() -> void:
	if player:
		player.move = stick_vec if touch_enabled and not in_dialogue else Vector2.ZERO

## Gestes interrompus (pause, arrière-plan) : tout relâcher.
func release_all() -> void:
	_move_id = -1
	_look_id = -1
	_button_ids.clear()
	stick_vec = Vector2.ZERO
	for k in _btn:
		_btn[k].pressed = false
		_btn[k].queue_redraw()
	_push_move()
	stick_draw.queue_redraw()

func _press(k: String) -> void:
	match k:
		"action": action_pressed.emit()
		"signal": signal_pressed.emit()
		"pause": menu.emit("pause")
		"carnet": menu.emit("carnet")

func _draw_stick() -> void:
	if _move_id == -1:
		return
	var r: float = 70.0 * (settings.get_value("controls_scale") if settings else 1.0)
	var o := stick_center - Vector2(safe.get_theme_constant("margin_left"), safe.get_theme_constant("margin_top"))
	stick_draw.draw_circle(o, r, Color(CREAM, 0.18))
	stick_draw.draw_arc(o, r, 0, TAU, 40, Color(CREAM, 0.6), 3.0)
	stick_draw.draw_circle(o + stick_vec * r, r * 0.42, Color(CREAM, 0.7))

func _draw_reticle() -> void:
	var c := reticle.size * 0.5
	var col := Color(CREAM, 0.85 if _has_action else 0.45)
	reticle.draw_circle(c, 3.5 if _has_action else 2.2, col)
	if _has_action:
		reticle.draw_arc(c, 9, 0, TAU, 24, Color(CREAM, 0.7), 2.0)

# ------------------------------------------------------------------ affichage en jeu
func set_action(label: String) -> void:
	var has := label != ""
	prompt.text = label
	prompt.visible = has and touch_enabled and not in_dialogue
	_btn["action"].text = label.split(" ")[0] if has else "Action"
	_btn["action"].dim = not has
	_btn["action"].queue_redraw()
	if has != _has_action:
		_has_action = has
		reticle.queue_redraw()

func set_signal_available(v: bool) -> void:
	_btn["signal"].visible = v

func set_objective(text: String, clock_text: String) -> void:
	objective.text = text
	objective.size.y = 0
	objective.visible = text != ""
	clock.text = clock_text

func show_game_ui(v: bool) -> void:
	safe.get_node("GameUI").visible = v

## Sous-titre avec locuteur ; `who` vide pour un son ([…]).
func say(who: String, text: String, duration := 0.0) -> void:
	var d := duration if duration > 0.0 else clampf(1.6 + text.length() * 0.055, 2.2, 7.5)
	_subs.append({"who": who, "text": text, "t": d})
	if _subs.size() > 3:
		_subs.pop_front()
	_refresh_subs()

func _refresh_subs() -> void:
	var lines := []
	for s in _subs:
		var w: String = s["who"]
		var t := tr(s["text"])
		lines.append(("[b]%s —[/b] %s" % [tr(w), t]) if w != "" else "[i]%s[/i]" % t)
	subtitle.text = "\n".join(lines)
	subtitle_box.visible = lines.size() > 0
	subtitle_box.reset_size()

func note_toast(text: String) -> void:
	toast.text = "  Carnet : " + text + "  "
	toast.visible = true
	_toast_t = 3.5

func _process(delta: float) -> void:
	var changed := false
	for s in _subs.duplicate():
		s["t"] -= delta
		if s["t"] <= 0.0:
			_subs.erase(s)
			changed = true
	if changed:
		_refresh_subs()
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			toast.visible = false
	var vs := subtitle_box.size
	subtitle_box.position.y = root.get_viewport_rect().size.y - safe.get_theme_constant("margin_bottom") - safe.get_theme_constant("margin_top") - vs.y - 140
	reticle.queue_redraw() if Engine.get_process_frames() % 30 == 0 else null

# ------------------------------------------------------------------ conversation
func _build_dialogue(parent: Control) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	dialogue_panel.add_child(v)
	dialogue_name.add_theme_font_size_override("font_size", 17)
	dialogue_name.add_theme_color_override("font_color", TERRA)
	if title_font:
		dialogue_name.add_theme_font_override("font", title_font)
	v.add_child(dialogue_name)
	dialogue_text.bbcode_enabled = true
	dialogue_text.fit_content = true
	dialogue_text.scroll_active = false
	dialogue_text.custom_minimum_size = Vector2(300, 40)
	dialogue_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(dialogue_text)
	dialogue_choices.add_theme_constant_override("separation", 6)
	v.add_child(dialogue_choices)
	parent.add_child(dialogue_panel)
	dialogue_panel.visible = false
	dialogue_panel.gui_input.connect(func(ev):
		if dialogue_choices.get_child_count() == 0 and ((ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)):
			dialogue_advance.emit())

func show_dialogue(d: Dictionary) -> void:
	in_dialogue = not d.is_empty()
	dialogue_panel.visible = in_dialogue
	_push_move()
	for c in dialogue_choices.get_children():
		c.queue_free()
	if not in_dialogue:
		set_action(prompt.text)
		return
	release_all()
	prompt.visible = false
	dialogue_name.text = tr(d["name"])
	dialogue_text.text = tr(d["text"])
	var i := 1
	for c in d["choices"]:
		var b := Button.new()
		b.text = "%d. %s" % [i, tr(c["text"])]
		b.custom_minimum_size = Vector2(0, maxf(min_px, 48.0))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var idx: int = c["index"]
		b.pressed.connect(func(): choice_made.emit(idx))
		dialogue_choices.add_child(b)
		i += 1
	if d["choices"].is_empty():
		var b := Button.new()
		b.text = "Continuer"
		b.custom_minimum_size = Vector2(0, maxf(min_px, 48.0))
		b.pressed.connect(func(): dialogue_advance.emit())
		dialogue_choices.add_child(b)
	dialogue_panel.reset_size()
	var vs := root.get_viewport_rect().size
	dialogue_panel.position.y = vs.y - dialogue_panel.size.y - 24 - safe.get_theme_constant("margin_bottom")

# ------------------------------------------------------------------ menus
func clear_menus() -> void:
	for c in menus.get_children():
		c.queue_free()
	menus.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _menu_panel(title: String, width := 460.0) -> VBoxContainer:
	clear_menus()
	release_all()
	menus.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(TAR, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	menus.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menus.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	center.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vs := root.get_viewport_rect().size
	scroll.custom_minimum_size = Vector2(width - 40, minf(vs.y - 80, 440))
	panel.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	scroll.add_child(v)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 26)
	t.add_theme_color_override("font_color", TERRA)
	if title_font:
		t.add_theme_font_override("font", title_font)
	v.add_child(t)
	return v

func _button(parent: Control, text: String, cmd: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, maxf(min_px, 48.0))
	b.pressed.connect(func(): menu.emit(cmd))
	parent.add_child(b)
	return b

func _text(parent: Control, text: String, size := 17) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	parent.add_child(l)
	return l

func show_title(can_resume: bool, notice: String, ending: String) -> void:
	clear_menus()
	menus.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = SKY
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	menus.add_child(bg)
	# emblème : une dalle de ciel, et son joint
	var emblem := Control.new()
	emblem.set_anchors_preset(Control.PRESET_FULL_RECT)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.draw.connect(func():
		var s := emblem.size
		for i in 7:
			var x := s.x * (i / 6.0)
			emblem.draw_line(Vector2(x, 0), Vector2(x, s.y * 0.42), Color(CREAM, 0.35), 2.0)
		emblem.draw_line(Vector2(0, s.y * 0.42), Vector2(s.x, s.y * 0.42), Color(CREAM, 0.5), 2.0)
		emblem.draw_rect(Rect2(0, s.y * 0.42, s.x, s.y * 0.58), Color(HEDGE, 0.9))
		for i in 9:
			var hx := s.x * (i / 8.0)
			emblem.draw_rect(Rect2(hx - 40, s.y * 0.5 - 30 - (i % 3) * 14, 70, 60 + (i % 3) * 14), CREAM.darkened(0.04 * (i % 3)))
			var pts := PackedVector2Array([Vector2(hx - 48, s.y * 0.5 - 30 - (i % 3) * 14), Vector2(hx - 5, s.y * 0.5 - 62 - (i % 3) * 14), Vector2(hx + 38, s.y * 0.5 - 30 - (i % 3) * 14)])
			emblem.draw_colored_polygon(pts, TERRA.darkened(0.05 * (i % 2))))
	menus.add_child(emblem)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menus.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	center.add_child(v)
	var t := Label.new()
	t.text = "LE CIEL EST BAS"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 46)
	t.add_theme_color_override("font_color", TAR)
	if title_font:
		t.add_theme_font_override("font", title_font)
	v.add_child(t)
	var st := _text(v, "Chapitre 1 · La fête des voisins", 19)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if notice != "":
		var n := _text(v, notice, 15)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.add_theme_color_override("font_color", TERRA.darkened(0.3))
	if ending != "":
		var e := _text(v, ending, 15)
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if can_resume:
		_button(v, "Reprendre", "resume_save")
	_button(v, "Nouvelle partie", "new_game")
	_button(v, "Options", "options")
	_button(v, "Crédits", "credits")
	for b in v.get_children():
		if b is Button:
			b.custom_minimum_size.x = 320
	var first := v.get_children().filter(func(c): return c is Button)
	if first.size() > 0:
		first[0].grab_focus.call_deferred()

func show_pause() -> void:
	var v := _menu_panel("Pause")
	_button(v, "Reprendre", "close")
	_button(v, "Carnet", "carnet")
	_button(v, "Options", "options")
	_button(v, "Revenir au dernier lieu sûr", "unstuck")
	_button(v, "Menu titre", "title")
	v.get_child(1).grab_focus.call_deferred()

func show_carnet(story: RefCounted, hint_text: String, hint_level: int) -> void:
	var v := _menu_panel("Carnet", 560.0)
	_text(v, "Objectif : " + tr(story.objective) if story.objective != "" else "Objectif : —", 16)
	_text(v, "Heure : " + story.clock_text(), 15)
	var sections := {"obs": "Observé", "fait": "Appris", "message": "Messages", "indice": "Indices demandés"}
	for k in sections:
		var items: Array = story.notes.filter(func(n): return n["kind"] == k)
		if items.is_empty():
			continue
		var h := _text(v, sections[k], 18)
		h.add_theme_color_override("font_color", HEDGE.darkened(0.3))
		for n in items:
			_text(v, "· " + tr(n["text"]) + "  (" + String(n.get("at", "")) + ")", 15)
	if hint_text != "":
		var hb := _button(v, "Demander un indice (%d/3)" % (hint_level + 1) if hint_level < 3 else "Tous les indices sont donnés", "hint")
		hb.disabled = hint_level >= 3
	_button(v, "Fermer", "close")

func show_options() -> void:
	var v := _menu_panel("Options", 560.0)
	_slider(v, "Sensibilité du regard", "sensitivity", 0.3, 2.5, 0.05)
	_toggle(v, "Inverser l'axe vertical", "invert_y")
	_slider(v, "Taille des commandes", "controls_scale", 0.8, 1.5, 0.05)
	_toggle(v, "Disposition gauchère", "left_handed")
	_toggle(v, "Mouvement réduit (pas de balancement)", "reduced_motion")
	_choice(v, "Taille des sous-titres", "subtitle_size", ["Petite", "Moyenne", "Grande"])
	_toggle(v, "Fond derrière les sous-titres", "subtitle_bg")
	_slider(v, "Volume général", "vol_master", 0.0, 1.0, 0.05)
	_slider(v, "Ambiance", "vol_amb", 0.0, 1.0, 0.05)
	_slider(v, "Effets", "vol_fx", 0.0, 1.0, 0.05)
	_slider(v, "Signaux et voix", "vol_voice", 0.0, 1.0, 0.05)
	_toggle(v, "Graphismes bas (téléphone d'entrée de gamme)", "low_graphics")
	if OS.is_debug_build():
		_toggle(v, "Développeur : champs et rayons des caméras", "dev_overlay")
	_button(v, "Retour", "back")

func _slider(v: Control, label: String, key: String, lo: float, hi: float, step: float) -> void:
	var l := _text(v, label, 15)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = settings.get_value(key)
	s.custom_minimum_size = Vector2(0, maxf(min_px, 48.0))
	s.value_changed.connect(func(x): option_changed.emit(key, x); l.text = label)
	v.add_child(s)

func _toggle(v: Control, label: String, key: String) -> void:
	var c := CheckButton.new()
	c.text = label
	c.button_pressed = settings.get_value(key)
	c.custom_minimum_size = Vector2(0, maxf(min_px, 48.0))
	c.toggled.connect(func(x): option_changed.emit(key, x))
	v.add_child(c)

func _choice(v: Control, label: String, key: String, names: Array) -> void:
	_text(v, label, 15)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	for i in names.size():
		var b := Button.new()
		b.text = ("● " if settings.get_value(key) == i else "○ ") + names[i]
		b.custom_minimum_size = Vector2(0, maxf(min_px, 48.0))
		b.pressed.connect(func(): option_changed.emit(key, i); show_options())
		h.add_child(b)
	v.add_child(h)

func show_credits(ending_line: String) -> void:
	var v := _menu_panel("Crédits", 560.0)
	if ending_line != "":
		_text(v, ending_line, 17)
	for c in Lines.CREDITS:
		if c[0] != "":
			var h := _text(v, c[0], 14)
			h.add_theme_color_override("font_color", HEDGE.darkened(0.3))
		_text(v, c[1], 18)
	_button(v, "Menu titre", "title")

func show_message(title: String, body: String, button := "Continuer", cmd := "close") -> void:
	var v := _menu_panel(title)
	_text(v, body, 17)
	_button(v, button, cmd)

func set_dev(text: String) -> void:
	dev.visible = text != ""
	dev.text = text

func fade_to(a: float, t := 0.6) -> void:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(fade, "modulate:a", a, t)
	await tw.finished


## Bouton tactile dessiné (relief, état appuyé, libellé texte : rien ne dépend de la couleur seule).
class TouchButton extends Control:
	var text := ""
	var kind := ""
	var pressed := false
	var dim := false
	var font: Font

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var col := Color("f2e6cf")
		var tar := Color("3e3f45")
		var depth := 3.0 if pressed else 7.0
		var face := Rect2(r.position + Vector2(0, 7.0 - depth), r.size - Vector2(0, 7))
		var round_ := kind == "action" or kind == "signal"
		if round_:
			var c := r.size * 0.5
			var rad := minf(r.size.x, r.size.y) * 0.5 - 4
			draw_circle(c + Vector2(0, 4), rad, Color(tar, 0.55))
			draw_circle(c + Vector2(0, 7.0 - depth - 3), rad, Color(col, 0.55 if dim else 0.92))
			draw_arc(c + Vector2(0, 7.0 - depth - 3), rad, 0, TAU, 40, tar, 3.0)
			if kind == "signal":
				# icône : une main levée (talkie)
				var o := c + Vector2(0, -6)
				draw_rect(Rect2(o + Vector2(-9, -4), Vector2(18, 22)), tar)
				draw_line(o + Vector2(5, -4), o + Vector2(5, -18), tar, 3.0)
		else:
			draw_rect(Rect2(r.position + Vector2(0, 4), r.size - Vector2(0, 4)), Color(tar, 0.55))
			draw_rect(face, Color(col, 0.9))
			draw_rect(face, tar, false, 2.5)
		var f := font if font else ThemeDB.fallback_font
		var fs := 15 if kind != "action" else 17
		var label := text
		if kind == "signal":
			label = "Signe"
		var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		var pos := Vector2((size.x - tw.x) * 0.5, size.y * 0.5 + fs * 0.35 - (depth - 7.0) * 0.5)
		if kind == "signal":
			pos.y = size.y - 12
		draw_string(f, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(tar, 0.6 if dim else 1.0))
