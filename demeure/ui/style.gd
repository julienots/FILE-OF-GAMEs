extends RefCounted
## Identité de « Ce qui demeure » : cinq couleurs, un motif (les cernes), deux polices.
## Boutons en relief avec état appuyé, petit rebond et son ; icônes dessinées (aucun emoji).

const INK := Color("23314a")      # encre de nuit : contours, textes
const PARCH := Color("efe2c4")    # parchemin : fonds de panneaux
const MOSS := Color("4f7a5a")     # mousse : action principale
const CLAY := Color("d98b5f")     # argile : accents, dates, Essence
const TEAL := Color("5fa8a0")     # eau : liens, routes, sélection

const TITLE_FONT := "res://studio/fonts/ArchivoBlack.woff2"

static var sfx: Node = null
static var reduced_motion := false
static var _title_font: Font = null

static func title_font() -> Font:
	if _title_font == null and ResourceLoader.exists(TITLE_FONT):
		_title_font = load(TITLE_FONT)
	return _title_font

static func box(bg: Color, border: Color, width := 3, radius := 14, bottom := -1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	if bottom >= 0:
		s.border_width_bottom = bottom
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.anti_aliasing = true
	return s

static func panel_box() -> StyleBoxFlat:
	var s := box(PARCH, INK, 3, 18, 6)
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 4)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 14
	s.content_margin_bottom = 16
	return s

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 17
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())
	var le := box(Color("fff7e6"), INK, 2, 10)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", box(Color("fff7e6"), TEAL, 3, 10))
	t.set_color("font_color", "LineEdit", INK)
	t.set_stylebox("normal", "TextEdit", le)
	t.set_stylebox("focus", "TextEdit", box(Color("fff7e6"), TEAL, 3, 10))
	t.set_color("font_color", "TextEdit", INK)
	t.set_color("font_readonly_color", "TextEdit", INK)
	t.set_stylebox("read_only", "TextEdit", le)
	var grab := box(CLAY, INK, 2, 8)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	t.set_stylebox("scroll", "VScrollBar", box(Color(INK, 0.12), Color(0, 0, 0, 0), 0, 8))
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	return t

## Bouton en relief : bordure basse épaisse, qui s'écrase quand on appuie.
static func button(text: String, icon := "", kind := "normal", min_h := 56) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.focus_mode = Control.FOCUS_NONE
	var bg := PARCH
	var fg := INK
	match kind:
		"primary":
			bg = MOSS
			fg = PARCH
		"accent":
			bg = CLAY
			fg = INK
		"quiet":
			bg = Color("e4d4b0")
		"danger":
			bg = Color("b5523b")
			fg = PARCH
	var n := box(bg, INK, 3, 14, 7)
	var p := box(bg.darkened(0.12), INK, 3, 14, 3)
	p.content_margin_top = 12
	var d := box(bg.lerp(Color("bbb2a0"), 0.6), Color(INK, 0.5), 3, 14, 4)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", n)
	b.add_theme_stylebox_override("focus", n)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("hover_pressed", p)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_focus_color", fg)
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.45))
	b.add_theme_font_size_override("font_size", 18)
	if icon != "":
		var ic := Control.new()
		ic.custom_minimum_size = Vector2(28, 28)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.draw.connect(func(): draw_icon(ic, icon, Rect2(Vector2.ZERO, ic.size), fg))
		b.add_child(ic)
		b.resized.connect(func():
			if text == "":
				ic.position = (b.size - Vector2(28, 28)) * 0.5 - Vector2(0, 2)
			else:
				ic.position = Vector2(12, (b.size.y - 28) * 0.5 - 2))
		if text != "":
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_theme_constant_override("h_separation", 0)
			b.text = "      " + text
	b.button_down.connect(func():
		if sfx:
			sfx.play("press")
		if not reduced_motion:
			b.pivot_offset = b.size * 0.5
			var tw := b.create_tween()
			tw.tween_property(b, "scale", Vector2(0.95, 0.95), 0.06))
	b.button_up.connect(func():
		if not reduced_motion and b.is_inside_tree():
			var tw := b.create_tween()
			tw.tween_property(b, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	return b

static func label(text: String, size := 17, color := INK, title := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if title and title_font():
		l.add_theme_font_override("font", title_font())
	return l

## Icônes dessinées dans le style du jeu (traits ronds, deux tons).
static func draw_icon(ci: CanvasItem, kind: String, r: Rect2, col: Color) -> void:
	var c := r.get_center()
	var s := minf(r.size.x, r.size.y) * 0.5
	var w := maxf(2.0, s * 0.16)
	match kind:
		"livre":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.85, -s * 0.6), Vector2(s * 0.8, s * 1.2)), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(s * 0.05, -s * 0.6), Vector2(s * 0.8, s * 1.2)), col, false, w)
			ci.draw_line(c + Vector2(-s * 0.6, -s * 0.2), c + Vector2(-s * 0.25, -s * 0.2), col, w * 0.7)
			ci.draw_line(c + Vector2(s * 0.3, -s * 0.2), c + Vector2(s * 0.65, -s * 0.2), col, w * 0.7)
		"maisons":
			for k in [-1, 1]:
				var o := c + Vector2(k * s * 0.42, s * 0.15)
				ci.draw_rect(Rect2(o + Vector2(-s * 0.32, -s * 0.1), Vector2(s * 0.64, s * 0.55)), col, false, w)
				ci.draw_polyline(PackedVector2Array([o + Vector2(-s * 0.42, -s * 0.05), o + Vector2(0, -s * 0.5), o + Vector2(s * 0.42, -s * 0.05)]), col, w)
		"plume":
			ci.draw_line(c + Vector2(-s * 0.7, s * 0.75), c + Vector2(s * 0.55, -s * 0.6), col, w)
			ci.draw_arc(c + Vector2(s * 0.15, -s * 0.2), s * 0.55, -PI * 0.25, PI * 0.75, 12, col, w)
			ci.draw_line(c + Vector2(-s * 0.85, s * 0.85), c + Vector2(s * 0.3, s * 0.85), col, w * 0.7)
		"goutte":
			var pts := PackedVector2Array()
			for i in 17:
				var a := PI * i / 16.0
				pts.append(c + Vector2(cos(a) * s * 0.55, s * 0.25 + sin(a) * s * 0.55))
			pts.append(c + Vector2(0, -s * 0.85))
			pts.append(pts[0])
			ci.draw_polyline(pts, col, w, true)
		"pousse":
			ci.draw_line(c + Vector2(0, s * 0.85), c + Vector2(0, -s * 0.2), col, w)
			ci.draw_arc(c + Vector2(-s * 0.35, -s * 0.2), s * 0.35, -PI, 0.2, 10, col, w)
			ci.draw_arc(c + Vector2(s * 0.35, -s * 0.45), s * 0.35, PI - 0.2, TAU, 10, col, w)
			ci.draw_line(c + Vector2(-s * 0.6, s * 0.85), c + Vector2(s * 0.6, s * 0.85), col, w)
		"roue":
			ci.draw_arc(c, s * 0.6, 0, TAU, 20, col, w)
			ci.draw_arc(c, s * 0.2, 0, TAU, 10, col, w)
			for i in 6:
				var a := TAU * i / 6.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * s * 0.6, c + Vector2(cos(a), sin(a)) * s * 0.85, col, w)
		"fermer":
			ci.draw_line(c + Vector2(-s, -s) * 0.5, c + Vector2(s, s) * 0.5, col, w * 1.2)
			ci.draw_line(c + Vector2(s, -s) * 0.5, c + Vector2(-s, s) * 0.5, col, w * 1.2)
		"oeil":
			ci.draw_arc(c + Vector2(0, s * 0.55), s * 0.95, -PI * 0.78, -PI * 0.22, 14, col, w)
			ci.draw_arc(c - Vector2(0, s * 0.55), s * 0.95, PI * 0.22, PI * 0.78, 14, col, w)
			ci.draw_circle(c, s * 0.22, col)
		"cernes":
			for k in 3:
				ci.draw_arc(c, s * (0.3 + k * 0.28), 0, TAU, 24, col, w * 0.8)
			ci.draw_circle(c, s * 0.12, col)
		"pierre":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.35, s * 0.8), c + Vector2(-s * 0.4, -s * 0.4), c + Vector2(0, -s * 0.85), c + Vector2(s * 0.38, -s * 0.35), c + Vector2(s * 0.35, s * 0.8)]), col)
		"aiguille":
			ci.draw_line(c + Vector2(-s * 0.7, s * 0.7), c + Vector2(s * 0.6, -s * 0.6), col, w)
			ci.draw_arc(c + Vector2(s * 0.5, -s * 0.5), s * 0.16, 0, TAU, 10, col, w * 0.7)
			ci.draw_arc(c + Vector2(-s * 0.1, -s * 0.1), s * 0.65, PI * 0.1, PI * 0.9, 12, col, w * 0.6)
		"soleil":
			ci.draw_circle(c, s * 0.4, col)
			for i in 8:
				var a := TAU * i / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * s * 0.6, c + Vector2(cos(a), sin(a)) * s * 0.9, col, w)

## L'emblème du jeu : les cernes d'un arbre autour d'une goutte.
static func draw_emblem(ci: CanvasItem, c: Vector2, r: float, t := 0.0) -> void:
	ci.draw_circle(c, r * 1.08, INK)
	ci.draw_circle(c, r, PARCH)
	var cols := [MOSS, CLAY, TEAL, MOSS, CLAY]
	for k in 5:
		var rr := r * (0.92 - k * 0.16)
		var wob := 0.04 * sin(t * 0.8 + k)
		ci.draw_arc(c, rr * (1.0 + wob), 0, TAU, 48, cols[k], maxf(2.0, r * 0.05), true)
	var pts := PackedVector2Array()
	var dr := r * 0.16
	for i in 17:
		var a := PI * i / 16.0
		pts.append(c + Vector2(cos(a) * dr, dr * 0.4 + sin(a) * dr))
	pts.append(c + Vector2(0, -dr * 1.7))
	ci.draw_colored_polygon(pts, CLAY)
	pts.append(pts[0])
	ci.draw_polyline(pts, INK, maxf(2.0, r * 0.03), true)
