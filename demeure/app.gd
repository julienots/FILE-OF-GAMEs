extends Node
## « Ce qui demeure » : le contrôleur. Relie le monde, l'horloge hors ligne, la sauvegarde
## qui se répare, la carte et l'interface (titre, fondation, genèse, vie, panneaux).

const World = preload("res://demeure/sim/world.gd")
const Agents = preload("res://demeure/sim/agents.gd")
const Bouture = preload("res://demeure/sim/bouture.gd")
const Store = preload("res://demeure/core/store.gd")
const Clock = preload("res://demeure/core/clock.gd")
const Names = preload("res://demeure/core/names.gd")
const T = preload("res://demeure/narrative/textes.gd")
const Style = preload("res://demeure/ui/style.gd")
const MapView = preload("res://demeure/ui/map_view.gd")
const Sfx = preload("res://demeure/audio/sfx.gd")

const OPTIONS := "user://demeure/options.cfg"
const GENESIS_MONTHS := 120

var world
var clock := Clock.new()
var store := Store.new()
var sfx: Node
var map
var ui := CanvasLayer.new()
var root := Control.new()

var state := "title"            # title, setup, plant, genesis, live
var opts := {"sound": true, "reduced": false}
var dirty := false
var cerne_seen := false
var seen_ev := 0
var saved_pop := 0
var months_away := 0
var load_report: Array = []
var genesis_left := 0
var _gen_acc := 0.0
var _clock_t := 0.0
var _save_t := 0.0
var _ticker_ev := 0
var _ticker_t := 0.0
var _toast_t := 0.0
var _last_season := -1
var _erase_armed := false
var catchup_left := 0
var catchup_total := 0

# éléments d'interface
var hud_name: Label
var hud_date: Label
var hud_pop: Label
var hud_gauge: Control
var bar: HBoxContainer
var ticker: PanelContainer
var ticker_label: Label
var panel: PanelContainer
var panel_title: Label
var panel_body: VBoxContainer
var panel_scroll: ScrollContainer
var tab := ""
var card: PanelContainer
var banner: PanelContainer
var banner_label: Label
var banner_btn: Button
var toast: PanelContainer
var toast_label: Label
var modal: Control = null
var margins := {"l": 12, "r": 12, "t": 10, "b": 10}

# ------------------------------------------------------------------ chargement (appelé par main.gd)

func build_steps() -> Array:
	return [
		["Réveil des sons", _step_sound],
		["Lecture de la mémoire du monde", _step_load],
		["Rattrapage du temps passé", _step_catchup],
		["Peinture du relief", _step_map],
		["Mise en place de l'interface", _step_ui],
	]

func step_progress() -> float:
	if catchup_total <= 0:
		return 1.0
	return 1.0 - float(catchup_left) / catchup_total

func _step_sound() -> bool:
	sfx = Sfx.new()
	add_child(sfx)
	Style.sfx = sfx
	_load_opts()
	return true

func _step_load() -> bool:
	world = World.new()
	var data := store.load_latest()
	load_report = store.last_report.duplicate()
	if data.is_empty() or not (data.get("world") is Dictionary):
		_fresh_world()
		return true
	world.from_dict(data["world"])
	clock.from_dict(data.get("clock", {}))
	seen_ev = int(data.get("seen_ev", world.ev_total))
	saved_pop = int(data.get("pop", world.population()))
	cerne_seen = bool(data.get("cerne_seen", false))
	for f in Agents.ravaudeur(world, true):
		world.agent_note("ravaudeur", f)
		load_report.append("Le Ravaudeur " + f)
	for r in store.last_report:
		world.agent_note("ravaudeur", r)
	if world.planted:
		state = "live"
		months_away = clock.due(Time.get_unix_time_from_system())
		if clock.clock_back:
			world.agent_note("ravaudeur", "a vu l'heure du téléphone reculer : le monde a attendu sans rien sauter.")
		catchup_left = months_away
		catchup_total = months_away
	else:
		state = "title"
	return true

func _fresh_world() -> void:
	world = World.new()
	var r := RandomNumberGenerator.new()
	r.randomize()
	var lang := Names.make_language(r)
	world.generate(r.randi() % 999999 + 1, Names.place(lang, r))
	state = "title"

func _step_catchup() -> bool:
	var n := mini(catchup_left, 24)
	for i in n:
		world.tick()
	catchup_left -= n
	return catchup_left <= 0

func _step_map() -> bool:
	map = MapView.new()
	add_child(map)
	map.set_world(world)
	map.tapped.connect(_on_tap)
	_last_season = map._season()
	return true

func _step_ui() -> bool:
	_build_ui()
	return true

## Appelé quand le joueur touche « Toucher pour jouer ».
func begin() -> void:
	get_tree().set_quit_on_go_back(false)
	_ticker_ev = world.ev_total
	match state:
		"title":
			_show_title()
		"live":
			_refresh_hud()
			if months_away > 0 or load_report.size() > 0:
				_show_recap()
			_save()

# ------------------------------------------------------------------ options

func _load_opts() -> void:
	var c := ConfigFile.new()
	if c.load(OPTIONS) == OK:
		opts["sound"] = bool(c.get_value("o", "sound", true))
		opts["reduced"] = bool(c.get_value("o", "reduced", false))
	_apply_opts()

func _save_opts() -> void:
	DirAccess.make_dir_recursive_absolute("user://demeure")
	var c := ConfigFile.new()
	c.set_value("o", "sound", opts["sound"])
	c.set_value("o", "reduced", opts["reduced"])
	c.save(OPTIONS)
	_apply_opts()

func _apply_opts() -> void:
	if sfx:
		sfx.enabled = opts["sound"]
	Style.reduced_motion = opts["reduced"]

static func reduced_motion() -> bool:
	var c := ConfigFile.new()
	return c.load(OPTIONS) == OK and bool(c.get_value("o", "reduced", false))

# ------------------------------------------------------------------ sauvegarde

func _save() -> void:
	if world == null or not world.planted:
		return
	if state == "live":
		_live_clock()  # rattrape d'abord les mois dus : l'horodatage enregistré est celui d'aujourd'hui
	var ok := store.save({"v": 1, "world": world.to_dict(), "clock": clock.to_dict(), "seen_ev": world.ev_total,
		"pop": world.population(), "cerne_seen": cerne_seen})
	if not ok:
		world.agent_note("ravaudeur", "n'a pas pu écrire la sauvegarde (mémoire pleine ?). Il réessaiera.")
	dirty = not ok
	_save_t = 0.0

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if state == "live":
				_live_clock()
				_save()
		NOTIFICATION_APPLICATION_RESUMED:
			if state == "live":
				var before: int = world.ev_total
				var pop: int = world.population()
				var n := clock.due(Time.get_unix_time_from_system())
				for i in n:
					world.tick()
				if n >= 2:
					seen_ev = before
					saved_pop = pop
					months_away = n
					load_report = []
					_after_ticks(true)
					_show_recap()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_back()

func _back() -> void:
	if modal != null and state != "title" and state != "setup":
		_close_modal()
	elif panel and panel.visible:
		_close_panel()
	elif card and card.visible:
		_hide_card()
	elif map and map.placing != "":
		_cancel_placing()
	else:
		_save()
		get_tree().quit()

# ------------------------------------------------------------------ boucle

func _process(delta: float) -> void:
	if map == null:
		return
	_toast_t -= delta
	if toast and toast.visible and _toast_t <= 0.0:
		toast.visible = false
	if state == "genesis":
		_gen_acc += delta * 4.0
		var n := 0
		while _gen_acc >= 1.0 and genesis_left > 0:
			_gen_acc -= 1.0
			genesis_left -= 1
			world.tick()
			n += 1
		if n > 0:
			_after_ticks(false)
		if genesis_left <= 0:
			_end_genesis()
	elif state == "live":
		_clock_t += delta
		if _clock_t >= 1.0:
			_clock_t = 0.0
			_live_clock()
		_save_t += delta
		if _save_t > 20.0 and dirty:
			_save()
		if hud_gauge:
			hud_gauge.queue_redraw()
	_ticker_t -= delta
	if ticker and ticker.visible and _ticker_t <= 0.0:
		ticker.visible = false

func _live_clock() -> void:
	var n := clock.due(Time.get_unix_time_from_system())
	for i in n:
		world.tick()
	if n > 0:
		dirty = true
		_after_ticks(n == 1)

func _after_ticks(announce: bool) -> void:
	map.l_life.queue_redraw()
	var s: int = map._season()
	if s != _last_season or world.month % 12 == 0:
		_last_season = s
		map.l_static.queue_redraw()
	_refresh_hud()
	if world.ev_total > _ticker_ev:
		var newest: Dictionary = world.chronicle[world.chronicle.size() - 1]
		if announce or state == "genesis":
			_show_ticker(String(newest["t"]))
			if sfx:
				sfx.play("chime" if newest["k"] in ["guerre", "alliance", "traite", "fondation", "schisme", "savoir", "bouture", "siecle", "oeuvre"] else "page")
		_ticker_ev = world.ev_total
	if state == "live" and world.age_over() and not cerne_seen:
		cerne_seen = true
		_show_cerne()
	if card and card.visible and map.selected >= 0:
		_show_card(map.selected, false)

# ------------------------------------------------------------------ construction de l'interface

func _build_ui() -> void:
	ui.layer = 10
	add_child(ui)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Style.theme()
	ui.add_child(root)
	_compute_margins()
	# haut gauche : nom, date, population
	var tl := PanelContainer.new()
	tl.position = Vector2(margins["l"], margins["t"])
	tl.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	tl.add_child(v)
	hud_name = Style.label("", 20, Style.INK, true)
	hud_name.autowrap_mode = TextServer.AUTOWRAP_OFF
	hud_date = Style.label("", 15, Style.CLAY.darkened(0.25))
	hud_date.autowrap_mode = TextServer.AUTOWRAP_OFF
	hud_pop = Style.label("", 15)
	hud_pop.autowrap_mode = TextServer.AUTOWRAP_OFF
	v.add_child(hud_name)
	v.add_child(hud_date)
	v.add_child(hud_pop)
	root.add_child(tl)
	# haut droite : Essence, souvenir, mois en cours
	var tr := PanelContainer.new()
	tr.mouse_filter = Control.MOUSE_FILTER_STOP
	hud_gauge = Control.new()
	hud_gauge.custom_minimum_size = Vector2(300, 64)
	hud_gauge.draw.connect(_draw_gauge)
	tr.add_child(hud_gauge)
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr.position = Vector2(-margins["r"], margins["t"])
	tr.offset_right = -margins["r"]
	tr.offset_top = margins["t"]
	root.add_child(tr)
	# barre du bas
	bar = HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 8)
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = margins["l"]
	bar.offset_right = -margins["r"]
	bar.offset_bottom = -margins["b"]
	bar.offset_top = -margins["b"] - 58
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for e in [["chronique", "Chronique", "livre"], ["peuples", "Peuples", "maisons"], ["agents", "Agents", "plume"],
			["agir", "Agir", "goutte"], ["boutures", "Boutures", "pousse"], ["options", "Options", "roue"]]:
		var b := Style.button(e[1], e[2], "accent" if e[0] == "agir" else "normal", 56)
		b.add_theme_font_size_override("font_size", 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 110
		b.name = "tab_" + e[0]
		b.pressed.connect(_open_panel.bind(e[0]))
		bar.add_child(b)
	root.add_child(bar)
	# bandeau d'événement
	ticker = PanelContainer.new()
	var tsb := Style.box(Color(Style.INK, 0.88), Style.CLAY, 2, 12)
	ticker.add_theme_stylebox_override("panel", tsb)
	ticker.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ticker.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ticker.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ticker.offset_bottom = -margins["b"] - 70
	ticker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticker_label = Style.label("", 16, Style.PARCH)
	ticker_label.custom_minimum_size.x = 560
	ticker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ticker.add_child(ticker_label)
	ticker.visible = false
	root.add_child(ticker)
	# panneau latéral
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -minf(470.0, root.get_viewport_rect().size.x * 0.55) - margins["r"]
	panel.offset_right = -margins["r"]
	panel.offset_top = margins["t"] + 84
	panel.offset_bottom = -margins["b"] - 66
	var pv := VBoxContainer.new()
	panel.add_child(pv)
	var head := HBoxContainer.new()
	panel_title = Style.label("", 22, Style.INK, true)
	panel_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(panel_title)
	var close := Style.button("", "fermer", "quiet", 48)
	close.custom_minimum_size.x = 52
	close.name = "Fermer"
	close.pressed.connect(_close_panel)
	head.add_child(close)
	pv.add_child(head)
	panel_scroll = ScrollContainer.new()
	panel_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_scroll.scroll_deadzone = 8
	panel_body = VBoxContainer.new()
	panel_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_scroll.add_child(panel_body)
	pv.add_child(panel_scroll)
	panel.visible = false
	root.add_child(panel)
	# fiche de ville
	card = PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.offset_left = margins["l"]
	card.offset_bottom = -margins["b"] - 70
	card.custom_minimum_size.x = 330
	card.visible = false
	root.add_child(card)
	# bandeau de placement
	banner = PanelContainer.new()
	banner.add_theme_stylebox_override("panel", Style.box(Style.PARCH, Style.TEAL, 3, 14, 6))
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.offset_top = margins["t"] + 84
	var bh := HBoxContainer.new()
	banner_label = Style.label("", 17)
	banner_label.custom_minimum_size.x = 380
	banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bh.add_child(banner_label)
	banner_btn = Style.button("Annuler", "", "quiet", 48)
	banner_btn.pressed.connect(_banner_pressed)
	bh.add_child(banner_btn)
	banner.add_child(bh)
	banner.visible = false
	root.add_child(banner)
	# message court
	toast = PanelContainer.new()
	toast.add_theme_stylebox_override("panel", Style.box(Style.CLAY, Style.INK, 3, 12, 5))
	toast.set_anchors_preset(Control.PRESET_CENTER)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.grow_vertical = Control.GROW_DIRECTION_BOTH
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label = Style.label("", 17)
	toast_label.custom_minimum_size.x = 420
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_child(toast_label)
	toast.visible = false
	root.add_child(toast)
	_refresh_hud()

func _compute_margins() -> void:
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	var k := 1.0
	if win.x > 0:
		k = root.get_viewport_rect().size.x / float(win.x)
	if win.x > 0 and safe.size.x > 0:
		margins["l"] = int(12 + safe.position.x * k)
		margins["r"] = int(12 + maxf(0, win.x - safe.end.x) * k)
		margins["t"] = int(10 + safe.position.y * k)
		margins["b"] = int(10 + maxf(0, win.y - safe.end.y) * k)

func _set_hud_visible(v: bool) -> void:
	for c in root.get_children():
		if c == toast or c == banner or c == modal:
			continue
		if c == panel or c == card or c == ticker:
			if not v:
				c.visible = false
			continue
		c.visible = v

func _refresh_hud() -> void:
	if hud_name == null:
		return
	hud_name.text = world.world_name
	if world.planted:
		hud_date.text = T.date(world.month) + ("  ·  Âge sans Fondateur" if world.age_over() else "")
		var tn: int = world.alive_towns().size()
		hud_pop.text = "%d âmes · %d ville%s · %d peuple%s" % [world.population(), tn, "s" if tn > 1 else "", world.alive_cultures().size(), "s" if world.alive_cultures().size() > 1 else ""]
	else:
		hud_date.text = "Avant le premier cerne"
		hud_pop.text = "Graine n° %d" % world.seed_value
	hud_gauge.queue_redraw()

func _draw_gauge() -> void:
	var g := hud_gauge
	var f := Style.title_font()
	# gouttes d'Essence
	var ess := int(world.founder["essence"]) if world else 0
	for i in 5:
		var c := Vector2(14 + i * 24, 22)
		var r := 9.0
		var pts := PackedVector2Array()
		for k in 13:
			var a := PI * k / 12.0
			pts.append(c + Vector2(cos(a) * r, r * 0.3 + sin(a) * r))
		pts.append(c + Vector2(0, -r * 1.5))
		if i < ess and not (world and world.age_over()):
			g.draw_colored_polygon(pts, Style.CLAY)
		pts.append(pts[0])
		g.draw_polyline(pts, Style.INK, 2.0, true)
	g.draw_string(ThemeDB.fallback_font, Vector2(4, 54), "Essence", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.INK)
	# souvenir du Fondateur
	var mem := float(world.founder["memory"]) / 100.0 if world else 0.0
	var bx := Rect2(Vector2(140, 34), Vector2(90, 12))
	g.draw_rect(bx, Color(Style.INK, 0.15))
	g.draw_rect(Rect2(bx.position, Vector2(bx.size.x * mem, bx.size.y)), Style.TEAL)
	g.draw_rect(bx, Style.INK, false, 1.5)
	g.draw_string(ThemeDB.fallback_font, Vector2(140, 24), "Souvenir de toi", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.INK)
	# cerne du mois en cours
	var cc := Vector2(270, 32)
	var frac := clock.month_fraction(Time.get_unix_time_from_system()) if state == "live" else 0.0
	g.draw_arc(cc, 24, 0, TAU, 40, Color(Style.INK, 0.15), 6.0, true)
	g.draw_arc(cc, 24, -PI * 0.5, -PI * 0.5 + TAU * frac, 40, Style.MOSS, 6.0, true)
	var yr := "%d" % (world.month / 12 + 1) if world and world.planted else "0"
	var ws := f.get_string_size(yr, HORIZONTAL_ALIGNMENT_LEFT, -1, 16) if f else Vector2(10, 10)
	if f:
		g.draw_string(f, cc + Vector2(-ws.x * 0.5, 6), yr, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Style.INK)

func _show_ticker(text: String) -> void:
	ticker_label.text = text
	ticker.visible = true
	ticker.reset_size()
	_ticker_t = 6.0

func _toast(text: String) -> void:
	toast_label.text = text
	toast.visible = true
	toast.reset_size()
	_toast_t = 3.5

# ------------------------------------------------------------------ fenêtres modales

func _open_modal(build: Callable, width := 560.0) -> void:
	_close_modal()
	modal = Control.new()
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color(Style.INK, 0.55)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.add_child(veil)
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.offset_top = margins["t"]
	sc.offset_bottom = -margins["b"]
	modal.add_child(sc)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(center)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = minf(width, root.get_viewport_rect().size.x - 40)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	center.add_child(p)
	build.call(v)
	root.add_child(modal)
	if not Style.reduced_motion:
		p.modulate.a = 0.0
		var tw := p.create_tween()
		tw.tween_property(p, "modulate:a", 1.0, 0.2)

func _close_modal() -> void:
	if modal != null:
		modal.queue_free()
		modal = null

func _emblem(size := 120.0) -> Control:
	var e := Control.new()
	e.custom_minimum_size = Vector2(size, size)
	e.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	e.draw.connect(func(): Style.draw_emblem(e, e.size * 0.5, size * 0.45))
	return e

func _show_title() -> void:
	state = "title"
	_set_hud_visible(false)
	_open_modal(func(v: VBoxContainer):
		v.add_child(_emblem(110))
		var t := Style.label(T.TITLE, 38, Style.INK, true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		var s := Style.label(T.SUBTITLE, 19, Style.CLAY.darkened(0.3))
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(s)
		var l := Style.label("Plante une goutte d'Essence. Des peuples naîtront, bâtiront, se feront la guerre et la paix, inventeront des fêtes et des légendes. Le monde vit sur ton téléphone, même application fermée, pendant cent ans. Ensuite, il continue sans toi.", 16)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		var b := Style.button("Fonder un monde", "pousse", "primary", 60)
		b.name = "Fonder"
		b.pressed.connect(_show_setup)
		v.add_child(b))

func _show_setup() -> void:
	state = "setup"
	_open_modal(func(v: VBoxContainer):
		v.add_child(Style.label("Fonder un monde", 26, Style.INK, true))
		v.add_child(Style.label("Nom du monde", 15, Style.CLAY.darkened(0.3)))
		var name := LineEdit.new()
		name.text = world.world_name
		name.max_length = 28
		name.custom_minimum_size.y = 52
		name.add_theme_font_size_override("font_size", 20)
		name.name = "Nom"
		v.add_child(name)
		v.add_child(Style.label("Rythme du temps", 15, Style.CLAY.darkened(0.3)))
		var row := HBoxContainer.new()
		var desc := Style.label("", 15)
		var btns := []
		for r in T.RHYTHMS:
			var b := Style.button(r[1], "", "primary" if clock.rhythm == r[0] else "quiet", 52)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btns.append(b)
			row.add_child(b)
		for i in btns.size():
			btns[i].pressed.connect(func():
				clock.rhythm = T.RHYTHMS[i][0]
				desc.text = T.RHYTHMS[i][3]
				_show_setup_keep(name.text))
		desc.text = T.RHYTHMS[_rhythm_index()][3]
		v.add_child(row)
		v.add_child(desc)
		var seed_row := HBoxContainer.new()
		var sl := Style.label("Graine n° %d : la carte derrière cette fenêtre." % world.seed_value, 15)
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seed_row.add_child(sl)
		var reroll := Style.button("Autre graine", "cernes", "quiet", 52)
		reroll.pressed.connect(func():
			var r := RandomNumberGenerator.new()
			r.randomize()
			var keep: String = name.text
			world = World.new()
			world.generate(r.randi() % 999999 + 1, keep if keep.strip_edges() != "" else "Monde")
			map.set_world(world)
			_refresh_hud()
			_show_setup_keep(keep))
		seed_row.add_child(reroll)
		v.add_child(seed_row)
		var go := Style.button("Planter la graine", "goutte", "primary", 60)
		go.name = "Planter"
		go.pressed.connect(func():
			var n: String = name.text.strip_edges()
			if n != "":
				world.world_name = n
			_close_modal()
			_start_planting())
		v.add_child(go))

func _rhythm_index() -> int:
	for i in T.RHYTHMS.size():
		if T.RHYTHMS[i][0] == clock.rhythm:
			return i
	return 0

func _show_setup_keep(n: String) -> void:
	world.world_name = n if n.strip_edges() != "" else world.world_name
	_show_setup()

func _start_planting() -> void:
	state = "plant"
	_set_hud_visible(true)
	bar.visible = false
	_refresh_hud()
	_show_banner("Touche une terre pour y planter la graine : prairie, forêt, grève ou collines.", "")

func _show_banner(text: String, button_text := "Annuler") -> void:
	banner_label.text = text
	banner_btn.visible = button_text != ""
	banner_btn.text = button_text
	banner.visible = true
	banner.reset_size()

func _banner_pressed() -> void:
	if state == "genesis":
		genesis_left = mini(genesis_left, 0)
		while world.month < GENESIS_MONTHS:
			world.tick()
		_after_ticks(false)
		_end_genesis()
	else:
		_cancel_placing()

func _cancel_placing() -> void:
	map.placing = ""
	banner.visible = false

func _begin_genesis() -> void:
	state = "genesis"
	genesis_left = GENESIS_MONTHS
	_gen_acc = 0.0
	_show_banner("Genèse : les dix premières années passent sous tes yeux.", "Passer")

func _end_genesis() -> void:
	state = "live"
	banner.visible = false
	bar.visible = true
	clock.last_real = 0.0
	clock.residual = 0.0
	clock.due(Time.get_unix_time_from_system())
	_refresh_hud()
	_save()
	var spm := Clock.seconds_per_month(clock.rhythm)
	_open_modal(func(v: VBoxContainer):
		v.add_child(Style.label("Le monde est planté", 26, Style.INK, true))
		v.add_child(Style.label("Dix ans ont passé. %s compte %d âmes. Désormais il vit à son rythme : un mois toutes les %s, que l'application soit ouverte ou non. Au retour, tout ce qui s'est passé est rattrapé." % [world.world_name, world.population(), _duration(spm)], 17))
		v.add_child(Style.label("Cinq agents veillent pendant ton absence : le Scribe, la Maçonne, le Conteur, le Cartographe et le Ravaudeur. Chaque nouvelle année te rend une goutte d'Essence pour agir. Après cent ans, le monde ne t'écoutera plus.", 16))
		var b := Style.button("Regarder vivre le monde", "oeil", "primary", 58)
		b.pressed.connect(_close_modal)
		v.add_child(b))

func _duration(sec: float) -> String:
	if sec < 3600.0:
		return "%d minutes" % int(sec / 60.0)
	if sec < 86400.0 * 2:
		return "%d heures" % int(sec / 3600.0)
	return "%d jours" % int(sec / 86400.0)

func _show_recap() -> void:
	var years := months_away / 12
	var rest := months_away % 12
	var span := ""
	if years > 0:
		span = "%d an%s" % [years, "s" if years > 1 else ""]
	if rest > 0:
		span += (" et " if span != "" else "") + "%d mois" % rest
	var fresh: Array = []
	var skip := ["carte", "proverbe", "doyen", "decennie"]
	var start := maxi(0, world.chronicle.size() - (world.ev_total - seen_ev))
	for i in range(start, world.chronicle.size()):
		if not world.chronicle[i]["k"] in skip:
			fresh.append(world.chronicle[i])
	_open_modal(func(v: VBoxContainer):
		v.add_child(Style.label("Pendant ton absence", 26, Style.INK, true))
		if months_away > 0:
			var dp: int = world.population() - saved_pop
			v.add_child(Style.label("%s ont passé dans %s. %d âmes vivent aujourd'hui (%s%d)." % [span.substr(0, 1).to_upper() + span.substr(1), world.world_name, world.population(), "+" if dp >= 0 else "", dp], 17))
		else:
			v.add_child(Style.label("Le monde t'attendait. Rien n'a bougé depuis ta dernière visite.", 17))
		var shown := 0
		for i in range(fresh.size() - 1, -1, -1):
			if shown >= 8:
				break
			var e: Dictionary = fresh[i]
			var rt := RichTextLabel.new()
			rt.bbcode_enabled = true
			rt.fit_content = true
			rt.scroll_active = false
			rt.add_theme_font_size_override("normal_font_size", 16)
			rt.text = "[color=#a5603a]%s[/color]  %s" % [T.date(int(e["m"])), e["t"]]
			v.add_child(rt)
			shown += 1
		if fresh.size() > 8:
			v.add_child(Style.label("… et %d autres événements dans la Chronique." % (fresh.size() - 8), 15, Style.CLAY.darkened(0.3)))
		for r in load_report:
			v.add_child(Style.label(r, 15, Style.TEAL.darkened(0.35)))
		var b := Style.button("Retrouver le monde", "oeil", "primary", 58)
		b.name = "Retrouver"
		b.pressed.connect(_close_modal)
		v.add_child(b))
	months_away = 0
	load_report = []

func _show_cerne() -> void:
	_save()
	_open_modal(func(v: VBoxContainer):
		v.add_child(_emblem(90))
		v.add_child(Style.label("Le Grand Cerne", 28, Style.INK, true))
		v.add_child(Style.label("Cent ans ont passé dans %s. %d âmes, %d villes, %d légendes. Tes gouttes d'Essence se sont taries : le monde ne t'écoute plus. Il continue pourtant, avec ses agents, aussi longtemps que ce téléphone le gardera." % [world.world_name, world.population(), world.alive_towns().size(), world.legends.size()], 17))
		v.add_child(Style.label("Tu peux encore le regarder, lire sa chronique et envoyer des boutures de ses peuples vers d'autres téléphones.", 16))
		var b := Style.button("Le laisser continuer", "oeil", "primary", 58)
		b.pressed.connect(_close_modal)
		v.add_child(b))

# ------------------------------------------------------------------ toucher sur la carte

func _on_tap(cell: Vector2i, town_id: int) -> void:
	if modal != null:
		return
	if state == "plant":
		var err: String = world.plant(cell.x, cell.y)
		if err != "":
			_toast(err)
			return
		if sfx:
			sfx.play("seed")
		map.refresh_all()
		map.focus(cell, 1.1)
		_ticker_ev = 0
		_after_ticks(true)
		_begin_genesis()
		return
	if state != "live":
		if town_id >= 0:
			_select(town_id)
		return
	match map.placing:
		"benir":
			_act_result(world.act_bless(cell.x, cell.y))
		"pierre":
			_act_result(world.act_stone(cell.x, cell.y))
		"songe":
			if town_id < 0:
				_toast("Touche une ville.")
				return
			_act_result(world.act_dream(town_id))
		_:
			if town_id >= 0:
				_select(town_id)
			else:
				_hide_card()
			return
	_cancel_placing()

func _act_result(err: String) -> void:
	if err != "":
		_toast(err)
		return
	if sfx:
		sfx.play("drop")
	dirty = true
	map.refresh_all()
	_after_ticks(true)
	_save()

func _select(id: int) -> void:
	if sfx:
		sfx.play("tap")
	map.selected = id
	_show_card(id, true)

func _hide_card() -> void:
	map.selected = -1
	card.visible = false

func _show_card(id: int, fresh: bool) -> void:
	var t: Dictionary = world.town(id)
	if t.is_empty():
		return
	for c in card.get_children():
		c.queue_free()
	var c: Dictionary = world.culture(int(t["c"]))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.custom_minimum_size.x = 320
	var head := HBoxContainer.new()
	var nm := Style.label(t["n"], 22, Style.INK, true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(nm)
	var x := Style.button("", "fermer", "quiet", 44)
	x.custom_minimum_size.x = 48
	x.pressed.connect(_hide_card)
	head.add_child(x)
	v.add_child(head)
	if not t["alive"]:
		v.add_child(Style.label("Abandonnée. Il n'en reste que des pierres.", 16))
	else:
		v.add_child(Style.label("%d âmes · les %s · fondée en l'an %d" % [int(t["p"]), c.get("n", "?"), int(t["f"]) / 12 + 1], 16))
		v.add_child(Style.label("Doyen : %s · humeur : %s" % [t["d"], _mood(float(t["mood"]))], 16))
		var ws: Array = []
		for w in world.works:
			if int(w.get("town", -1)) == id:
				ws.append(w["n"])
		if ws.size() > 0:
			v.add_child(Style.label("Œuvres : " + ", ".join(ws), 15, Style.CLAY.darkened(0.35)))
		var tt: Array = c.get("techs", [])
		v.add_child(Style.label("Savoirs : %d sur %d%s" % [tt.size(), T.TECHS.size(), (" · dernier : " + T.tech_name(tt[tt.size() - 1])) if tt.size() > 0 else ""], 15))
	card.add_child(v)
	card.visible = true
	_shrink_card.call_deferred()
	if fresh and not Style.reduced_motion:
		card.modulate.a = 0.0
		card.create_tween().tween_property(card, "modulate:a", 1.0, 0.15)

## Les Label à retour à la ligne demandent une première mise en page avant de connaître
## leur vraie hauteur : on ramène la fiche à sa taille minimale une fois celle-ci calculée.
func _shrink_card() -> void:
	await get_tree().process_frame
	if is_instance_valid(card):
		card.size = Vector2(card.size.x, 0)
		card.reset_size()

func _mood(m: float) -> String:
	if m > 0.75:
		return "radieuse"
	if m > 0.5:
		return "paisible"
	if m > 0.3:
		return "inquiète"
	return "éprouvée"

# ------------------------------------------------------------------ panneaux

func _open_panel(which: String) -> void:
	if modal != null:
		return
	if panel.visible and tab == which:
		_close_panel()
		return
	tab = which
	if sfx:
		sfx.play("page")
	panel_title.text = {"chronique": "Chronique", "peuples": "Peuples", "agents": "Les agents", "agir": "Agir",
		"boutures": "Boutures", "options": "Options"}[which]
	_fill_panel()
	panel.visible = true
	panel_scroll.scroll_vertical = 0
	_erase_armed = false

func _close_panel() -> void:
	panel.visible = false
	tab = ""

func _clear_body() -> void:
	for c in panel_body.get_children():
		panel_body.remove_child(c)
		c.queue_free()

func _fill_panel() -> void:
	_clear_body()
	match tab:
		"chronique":
			_panel_chronicle(false)
		"legendes":
			_panel_chronicle(true)
		"peuples":
			_panel_peoples()
		"agents":
			_panel_agents()
		"agir":
			_panel_act()
		"boutures":
			_panel_cuttings()
		"options":
			_panel_options()

func _rich(text: String, size := 16) -> RichTextLabel:
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.selection_enabled = false
	rt.mouse_filter = Control.MOUSE_FILTER_PASS
	rt.add_theme_font_size_override("normal_font_size", size)
	rt.add_theme_font_size_override("bold_font_size", size + 1)
	rt.add_theme_color_override("default_color", Style.INK)
	rt.text = text
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return rt

func _panel_chronicle(legends: bool) -> void:
	var row := HBoxContainer.new()
	var a := Style.button("Chronique", "livre", "quiet" if legends else "primary", 48)
	var b := Style.button("Légendes", "plume", "primary" if legends else "quiet", 48)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.pressed.connect(func():
		tab = "chronique"
		_fill_panel())
	b.pressed.connect(func():
		tab = "legendes"
		_fill_panel())
	row.add_child(a)
	row.add_child(b)
	panel_body.add_child(row)
	if not legends:
		var lines: Array = []
		var n: int = world.chronicle.size()
		for i in range(n - 1, maxi(-1, n - 160), -1):
			var e: Dictionary = world.chronicle[i]
			lines.append("[color=#a5603a]%s[/color]\n%s" % [T.date(int(e["m"])), String(e["t"]).replace("[", "(")])
		if lines.is_empty():
			lines.append("Rien n'est encore écrit.")
		panel_body.add_child(_rich("\n\n".join(lines)))
	else:
		if world.legends.is_empty():
			panel_body.add_child(Style.label("Aucune légende pour l'instant. Le Scribe attend un événement qui le mérite.", 16))
		for i in range(world.legends.size() - 1, -1, -1):
			var l: Dictionary = world.legends[i]
			var who: String = T.AGENTS.get(String(l.get("by", "scribe")), ["Le Scribe"])[0]
			panel_body.add_child(Style.label(String(l["title"]), 19, Style.INK, true))
			panel_body.add_child(_rich("%s\n[color=#a5603a]%s · %s[/color]" % [String(l["t"]).replace("[", "("), T.date(int(l["m"])), who]))

func _panel_peoples() -> void:
	var ac: Array = world.cultures.duplicate()
	ac.sort_custom(func(x, y): return _culture_pop(x) > _culture_pop(y))
	for c in ac:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", Style.box(Color("f7edd6") if c["alive"] else Color("ddd3bf"), Color(Style.INK, 0.6), 2, 12))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		var head := HBoxContainer.new()
		var sw := ColorRect.new()
		sw.color = Color(String(c["col"]))
		sw.custom_minimum_size = Vector2(22, 22)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(sw)
		head.add_child(Style.label("Les " + String(c["n"]), 19, Style.INK, true))
		v.add_child(head)
		if not c["alive"]:
			v.add_child(Style.label("Disparus. Leur langue ne se parle plus.", 15))
		else:
			var towns: Array = world.towns_of(int(c["id"]))
			v.add_child(Style.label("%d âmes · %d ville%s · éveillés en l'an %d" % [int(_culture_pop(c)), towns.size(), "s" if towns.size() > 1 else "", int(c["f"]) / 12 + 1], 15))
			var vals := Control.new()
			vals.custom_minimum_size = Vector2(0, 46)
			vals.draw.connect(func():
				var k := 0
				var wdt := vals.size.x / 4.0
				for key in ["partage", "memoire", "audace", "paix"]:
					var x0 := k * wdt
					vals.draw_string(ThemeDB.fallback_font, Vector2(x0, 14), T.VALUES[key][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.INK)
					var r := Rect2(Vector2(x0, 22), Vector2(wdt - 10, 12))
					vals.draw_rect(r, Color(Style.INK, 0.12))
					vals.draw_rect(Rect2(r.position, Vector2(r.size.x * float(c["val"][key]), r.size.y)), [Style.TEAL, Style.CLAY, Style.MOSS, Color("8fb3c9")][k])
					vals.draw_rect(r, Style.INK, false, 1.2)
					k += 1)
			v.add_child(vals)
			var tt: Array = c["techs"]
			var names := tt.map(func(k): return T.tech_name(k))
			v.add_child(Style.label("Savoirs (%d/%d) : %s" % [tt.size(), T.TECHS.size(), ", ".join(names) if names.size() > 0 else "aucun encore"], 15))
			if c["feasts"].size() > 0:
				v.add_child(Style.label("Fêtes : " + ", ".join(c["feasts"]), 15, Style.CLAY.darkened(0.35)))
			var rels: Array = []
			for key in world.relations:
				var ab := String(key).split(":")
				if str(int(c["id"])) in ab:
					var other: Dictionary = world.culture(int(ab[1]) if ab[0] == str(int(c["id"])) else int(ab[0]))
					if other.get("alive", false):
						rels.append("%s avec les %s" % [{"paix": "paix", "alliance": "alliance", "guerre": "guerre"}[world.relations[key]["s"]], other["n"]])
			if rels.size() > 0:
				v.add_child(Style.label("Relations : " + ", ".join(rels), 15))
			towns.sort_custom(func(x, y): return float(x["p"]) > float(y["p"]))
			var flow := HFlowContainer.new()
			for t in towns.slice(0, 8):
				var b := Style.button("%s · %d" % [t["n"], int(t["p"])], "", "quiet", 48)
				b.add_theme_font_size_override("font_size", 15)
				var tid := int(t["id"])
				var cell := Vector2i(int(t["x"]), int(t["y"]))
				b.pressed.connect(func():
					map.focus(cell, 1.4)
					_select(tid))
				flow.add_child(b)
			v.add_child(flow)
		box.add_child(v)
		panel_body.add_child(box)

func _culture_pop(c: Dictionary) -> float:
	var p := 0.0
	for t in world.towns_of(int(c["id"])):
		p += float(t["p"])
	return p

func _panel_agents() -> void:
	panel_body.add_child(Style.label("Ces agents ajoutent du contenu au monde sans toi. Quand l'application est fermée, rien ne se perd : à ton retour, les années manquantes sont rejouées et chacun fait son travail.", 15))
	var icons := {"scribe": "plume", "maconne": "maisons", "conteur": "livre", "cartographe": "roue", "ravaudeur": "aiguille"}
	for key in ["scribe", "maconne", "conteur", "cartographe", "ravaudeur"]:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", Style.box(Color("f7edd6"), Color(Style.INK, 0.6), 2, 12))
		var h := HBoxContainer.new()
		var ic := Control.new()
		ic.custom_minimum_size = Vector2(52, 52)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var kind: String = icons[key]
		ic.draw.connect(func():
			ic.draw_circle(ic.size * 0.5, 25, Style.INK)
			ic.draw_circle(ic.size * 0.5, 22, Style.CLAY)
			Style.draw_icon(ic, kind, Rect2(Vector2(10, 10), Vector2(32, 32)), Style.INK))
		h.add_child(ic)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var info: Dictionary = world.agents_log.get(key, {"n": 0, "log": []})
		v.add_child(Style.label("%s · %d contribution%s" % [T.AGENTS[key][0], int(info["n"]), "s" if int(info["n"]) > 1 else ""], 18, Style.INK, true))
		v.add_child(Style.label(T.AGENTS[key][1], 15))
		var log: Array = info["log"]
		var lines: Array = []
		for i in range(log.size() - 1, maxi(-1, log.size() - 6), -1):
			lines.append("· " + String(log[i]))
		if lines.is_empty():
			lines.append("· Rien encore.")
		v.add_child(Style.label("\n".join(lines), 14, Style.INK.lightened(0.15)))
		h.add_child(v)
		box.add_child(h)
		panel_body.add_child(box)

func _panel_act() -> void:
	if world.age_over():
		panel_body.add_child(Style.label("L'Âge sans Fondateur a commencé. Le monde ne t'écoute plus : il continue seul.", 17))
		return
	panel_body.add_child(Style.label("Essence : %d goutte%s. Une goutte revient à chaque année du monde (5 au plus). Souvenir de toi : %d sur 100." % [int(world.founder["essence"]), "s" if int(world.founder["essence"]) > 1 else "", int(world.founder["memory"])], 16))
	for a in T.ACTIONS:
		var key: String = a[0]
		var cost: int = a[2]
		var b := Style.button("%s  (%d)" % [a[1], cost], "goutte", "accent", 56)
		b.name = "act_" + key
		b.disabled = int(world.founder["essence"]) < cost
		panel_body.add_child(b)
		panel_body.add_child(Style.label(a[3], 15))
		match key:
			"benir", "pierre", "songe":
				b.pressed.connect(func():
					_close_panel()
					map.placing = key
					_show_banner({"benir": "Touche la terre à bénir.", "pierre": "Touche l'endroit où dresser la pierre.",
						"songe": "Touche la ville dont le doyen rêvera."}[key]))
			"apaiser":
				b.pressed.connect(func():
					_act_result(world.act_appease())
					_fill_panel())
			"loi":
				var row := HFlowContainer.new()
				row.visible = false
				for vk in T.VALUES:
					var vb := Style.button(T.VALUES[vk][0], "", "quiet", 48)
					vb.pressed.connect(func():
						_act_result(world.act_law(vk))
						_fill_panel())
					row.add_child(vb)
				b.pressed.connect(func(): row.visible = not row.visible)
				panel_body.add_child(row)

func _panel_cuttings() -> void:
	panel_body.add_child(Style.label("Ce monde n'a besoin d'aucun serveur : il vit sur les téléphones. Une bouture est un fragment de ton monde (son peuple le plus nombreux, sa langue, ses savoirs et une légende) qui voyage sous forme de texte. Envoie-la par message ; sur un autre téléphone, elle accostera comme un peuple venu de loin.", 15))
	panel_body.add_child(Style.label("Envoyer une bouture", 19, Style.INK, true))
	var out := TextEdit.new()
	out.editable = false
	out.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	out.custom_minimum_size.y = 110
	out.visible = false
	var mk := Style.button("Prélever une bouture", "pousse", "primary", 54)
	var cp := Style.button("Copier", "livre", "quiet", 50)
	cp.visible = false
	mk.pressed.connect(func():
		out.text = Bouture.make(world)
		out.visible = out.text != ""
		cp.visible = out.visible
		if out.text == "":
			_toast("Il faut un peuple vivant pour prélever une bouture."))
	cp.pressed.connect(func():
		DisplayServer.clipboard_set(out.text)
		_toast("Bouture copiée. Colle-la dans un message."))
	panel_body.add_child(mk)
	panel_body.add_child(out)
	panel_body.add_child(cp)
	panel_body.add_child(Style.label("Accueillir une bouture", 19, Style.INK, true))
	var inp := TextEdit.new()
	inp.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	inp.custom_minimum_size.y = 90
	inp.placeholder_text = "Colle ici le texte reçu (il commence par CQD1-)"
	inp.name = "BoutureIn"
	panel_body.add_child(inp)
	var row := HBoxContainer.new()
	var paste := Style.button("Coller", "livre", "quiet", 50)
	paste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paste.pressed.connect(func(): inp.text = DisplayServer.clipboard_get())
	var ok := Style.button("Accueillir", "pousse", "primary", 50)
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.name = "Accueillir"
	ok.pressed.connect(func():
		var d := Bouture.read(inp.text)
		if d.is_empty():
			_toast("Ce texte n'est pas une bouture, ou il s'est abîmé en route.")
			return
		var err: String = world.welcome(d)
		if err != "":
			_toast(err)
			return
		inp.text = ""
		_act_result("")
		_close_panel())
	row.add_child(paste)
	row.add_child(ok)
	panel_body.add_child(row)

func _panel_options() -> void:
	panel_body.add_child(Style.label("Rythme du temps", 19, Style.INK, true))
	var row := HBoxContainer.new()
	for r in T.RHYTHMS:
		var b := Style.button(r[1], "", "primary" if clock.rhythm == r[0] else "quiet", 50)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key: String = r[0]
		b.pressed.connect(func():
			_live_clock()
			clock.set_rhythm(key)
			dirty = true
			_save()
			_fill_panel())
		row.add_child(b)
	panel_body.add_child(row)
	panel_body.add_child(Style.label(T.RHYTHMS[_rhythm_index()][3], 15))
	var snd := Style.button("Sons : %s" % ("activés" if opts["sound"] else "coupés"), "soleil", "quiet", 52)
	snd.pressed.connect(func():
		opts["sound"] = not opts["sound"]
		_save_opts()
		_fill_panel())
	panel_body.add_child(snd)
	var mv := Style.button("Mouvement réduit : %s" % ("oui" if opts["reduced"] else "non"), "oeil", "quiet", 52)
	mv.pressed.connect(func():
		opts["reduced"] = not opts["reduced"]
		_save_opts()
		_fill_panel())
	panel_body.add_child(mv)
	var center := Style.button("Voir toute la carte", "cernes", "quiet", 52)
	center.pressed.connect(func(): map.fit())
	panel_body.add_child(center)
	panel_body.add_child(Style.label("Le Ravaudeur", 19, Style.INK, true))
	var report := Style.label("Sauvegarde : %s. Trois générations sont gardées ; si l'une s'abîme, elle est recousue depuis une autre." % {"ok": "saine", "repare": "recousue au dernier chargement", "aucune": "pas encore écrite", "perdue": "illisible au dernier chargement", "": "saine"}.get(store.last_status, "saine"), 15)
	panel_body.add_child(report)
	var rv := Style.button("Appeler le Ravaudeur", "aiguille", "quiet", 52)
	rv.name = "Ravaudeur"
	rv.pressed.connect(func():
		var fixes: Array = Agents.ravaudeur(world, true)
		for f in fixes:
			world.agent_note("ravaudeur", f)
		_save()
		report.text = "Le Ravaudeur a fait le tour du monde : rien n'était déchiré." if fixes.is_empty() else "Le Ravaudeur " + "\nLe Ravaudeur ".join(fixes)
		map.refresh_all())
	panel_body.add_child(rv)
	panel_body.add_child(Style.label("À propos", 19, Style.INK, true))
	panel_body.add_child(Style.label("\n".join(T.LORE), 15))
	panel_body.add_child(Style.label("Super Essence Studio · hors ligne, aucune donnée ne quitte le téléphone.", 14, Style.CLAY.darkened(0.35)))
	var er := Style.button("Effacer ce monde", "fermer", "danger", 52)
	er.pressed.connect(func():
		if not _erase_armed:
			_erase_armed = true
			er.text = "      Toucher encore : le monde sera perdu"
			return
		store.wipe()
		_close_panel()
		_hide_card()
		world = null
		_fresh_world()
		map.set_world(world)
		_last_season = map._season()
		_show_title())
	panel_body.add_child(er)
