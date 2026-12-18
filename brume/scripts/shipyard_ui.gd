class_name ShipyardUI
extends Control
## Ysolde's shipyard at Port-Vesper: buy / choose boats, upgrades, hull repair.
## Talks to main.gd through shipyard_* calls; rebuilds itself from Game.state on refresh().

signal closed

var main: Node
var hud: CanvasLayer
var _coins: Label
var _cards: HBoxContainer
var _ups: VBoxContainer
var _repair: Button
var _info: Label
var _title_font: Font
var _bold: Font

const GOLD := Color(0.95, 0.78, 0.4)
const INK := Color(0.94, 0.91, 0.84)

func build(title_font: Font, bold: Font) -> void:
	_title_font = title_font
	_bold = bold
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.025, 0.035, 0.86)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 60)
	margin.add_theme_constant_override("margin_top", 34)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	margin.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var t := Label.new()
	t.text = "Chantier d'Ysolde"
	t.add_theme_font_override("font", _title_font)
	t.add_theme_font_size_override("font_size", 54)
	head.add_child(t)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_coins = Label.new()
	_coins.add_theme_font_override("font", _bold)
	_coins.add_theme_font_size_override("font_size", 32)
	_coins.add_theme_color_override("font_color", GOLD)
	head.add_child(_coins)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 16)
	_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_cards)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 22)
	vb.add_child(bottom)
	var up_panel := PanelContainer.new()
	up_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(up_panel)
	_ups = VBoxContainer.new()
	_ups.add_theme_constant_override("separation", 6)
	up_panel.add_child(_ups)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 12)
	side.custom_minimum_size = Vector2(380, 0)
	bottom.add_child(side)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_font_size_override("font_size", 20)
	_info.custom_minimum_size = Vector2(380, 70)
	side.add_child(_info)
	_repair = _btn(side, "Réparer", func(): _do(func(): return main.shipyard_repair()))
	_btn(side, "Reprendre la mer", func():
		visible = false
		closed.emit())

func _btn(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(360, 66)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(func():
		if main and main.has_method("ui_click"):
			main.ui_click()
		cb.call())
	parent.add_child(b)
	return b

func _do(cb: Callable) -> void:
	var ok: bool = cb.call()
	if not ok and hud:
		hud.toast("Pas assez de couronnes.", 2.0)
	refresh()

func open() -> void:
	refresh()
	visible = true

func refresh() -> void:
	_coins.text = "%d couronnes" % Game.coins()
	for c in _cards.get_children():
		c.queue_free()
	for id in Game.BOAT_ORDER:
		_cards.add_child(_card(id))
	for c in _ups.get_children():
		c.queue_free()
	var act := Game.active_boat()
	var ht := Label.new()
	ht.text = "Améliorations — " + String(Game.boat_def(act)["name"])
	ht.add_theme_font_override("font", _title_font)
	ht.add_theme_font_size_override("font_size", 30)
	_ups.add_child(ht)
	for kind in Game.UPGRADE_KINDS:
		_ups.add_child(_upgrade_row(act, kind))
	var rc := Game.repair_cost()
	_repair.disabled = rc <= 0
	_repair.text = "Coque intacte" if rc <= 0 else "Réparer la coque — %d" % rc
	_info.text = "Coque : %d / %d   ·   %s" % [int(Game.hull_hp()), Game.boat_max_hp(act), String(Game.WEAPONS[Game.weapon_id(act)]["name"])]

func _card(id: String) -> Control:
	var d: Dictionary = Game.BOATS[id]
	var owned := Game.owns(id)
	var active := Game.active_boat() == id
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.09, 0.85) if not active else Color(0.14, 0.12, 0.07, 0.92)
	sb.set_corner_radius_all(22)
	sb.border_color = GOLD if active else Color(1, 1, 1, 0.08)
	sb.set_border_width_all(2)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)
	var thumb_path := "res://textures/ui/boat_%s.webp" % id
	if ResourceLoader.exists(thumb_path):
		var tr := TextureRect.new()
		tr.texture = load(thumb_path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(0, 120)
		vb.add_child(tr)
	var n := Label.new()
	n.text = String(d["name"])
	n.add_theme_font_override("font", _title_font)
	n.add_theme_font_size_override("font_size", 32)
	vb.add_child(n)
	var k := Label.new()
	k.text = String(d["kind"])
	k.add_theme_font_size_override("font_size", 18)
	k.modulate = Color(1, 1, 1, 0.7)
	vb.add_child(k)
	vb.add_child(_stat("Vitesse", float(d["speed"]) / 1.4))
	vb.add_child(_stat("Coque", float(d["hp"]) / 420.0))
	var wpn := String(d["weapon"])
	vb.add_child(_stat(String(Game.WEAPONS[wpn]["name"]), 0.15 if wpn == "flare" else (0.55 if wpn == "harpoon" else 1.0)))
	var desc := Label.new()
	desc.text = String(d["desc"])
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 16)
	desc.modulate = Color(1, 1, 1, 0.75)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.custom_minimum_size = Vector2(200, 0)
	vb.add_child(desc)
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 60)
	b.add_theme_font_size_override("font_size", 22)
	if active:
		b.text = "À bord"
		b.disabled = true
	elif owned:
		b.text = "Prendre la barre"
		b.pressed.connect(func():
			main.ui_click()
			_do(func(): return main.shipyard_select(id)))
	else:
		b.text = "Acheter — %d" % int(d["price"])
		b.disabled = Game.coins() < int(d["price"])
		b.pressed.connect(func():
			main.ui_click()
			_do(func(): return main.shipyard_buy(id)))
	vb.add_child(b)
	return p

func _stat(label: String, v: float) -> Control:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(130, 0)
	l.add_theme_font_size_override("font_size", 16)
	h.add_child(l)
	var bar := StatBar.new()
	bar.value = clampf(v, 0.0, 1.0)
	bar.custom_minimum_size = Vector2(90, 22)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(bar)
	return h

func _upgrade_row(id: String, kind: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var l := Label.new()
	l.text = String(Game.UPGRADE_NAMES[kind])
	if kind == "weapon":
		l.text = String(Game.WEAPONS[Game.weapon_id(id)]["name"])
	l.custom_minimum_size = Vector2(220, 0)
	l.add_theme_font_size_override("font_size", 22)
	h.add_child(l)
	var pips := Pips.new()
	pips.level = Game.upgrade_level(id, kind)
	pips.custom_minimum_size = Vector2(130, 40)
	h.add_child(pips)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	var c := Game.upgrade_cost(id, kind)
	var b := Button.new()
	b.custom_minimum_size = Vector2(230, 54)
	b.add_theme_font_size_override("font_size", 20)
	if c < 0:
		b.text = "Maximum"
		b.disabled = true
	else:
		b.text = "Améliorer — %d" % c
		b.disabled = Game.coins() < c
		b.pressed.connect(func():
			main.ui_click()
			_do(func(): return main.shipyard_upgrade(kind)))
	h.add_child(b)
	return h

class StatBar extends Control:
	var value := 0.5
	func _draw() -> void:
		var r := Rect2(Vector2(0, size.y * 0.3), Vector2(size.x, size.y * 0.4))
		draw_rect(r, Color(1, 1, 1, 0.12))
		draw_rect(Rect2(r.position, Vector2(r.size.x * value, r.size.y)), Color(0.95, 0.78, 0.4, 0.9))

class Pips extends Control:
	var level := 0
	func _draw() -> void:
		for i in Game.UPGRADE_MAX:
			var c := Vector2(18 + i * 40, size.y * 0.5)
			draw_circle(c, 12.0, Color(1, 1, 1, 0.12))
			if i < level:
				draw_circle(c, 9.0, Color(0.95, 0.78, 0.4))
