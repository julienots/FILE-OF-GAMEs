class_name Banniere extends Control
## Grand mot de fin, avec feuilles et rayons.
var texte := ""
var sous := ""
var col := Color.WHITE
var t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	t += dt
	queue_redraw()

func _draw() -> void:
	var c := Vector2(size.x / 2, size.y * 0.15)
	var a := clampf(t * 4.0, 0.0, 1.0)
	for i in 14:
		var an := i * TAU / 14 + t * 0.12
		var l := 720.0 * a
		var w := 0.09
		draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(an - w) * l, c + Vector2.from_angle(an + w) * l]), Color(col, 0.09 * a))
	draw_texture_rect(FX.tex("doux"), Rect2(c - Vector2(620, 210), Vector2(1240, 470)), false, Color(0.02, 0.1, 0.1, 0.8 * a))
	for i in 18:
		var k := fmod(t * 0.28 + i * 0.137, 1.0)
		var x := size.x * fmod(i * 0.618, 1.0) + sin(t * 1.4 + i) * 40
		draw_set_transform(Vector2(x, -40 + k * (size.y + 80)), t * 1.3 + i, Vector2.ONE * (0.7 + 0.5 * fmod(i * 0.37, 1.0)))
		draw_texture_rect(FX.tex("petale" if i % 2 else "feuille"), Rect2(-20, -20, 40, 40), false, Color(col.lightened(0.2) if i % 2 else Color("8fdc5a"), 0.9 * a))
	draw_set_transform(Vector2.ZERO)
	var e := 1.0 + 0.9 * exp(-7.0 * t) * cos(15.0 * t)
	Style.ecrit(self, c + Vector2(0, 30), texte, int(118 * maxf(0.2, e)), col, 24, null, 1)
	if sous != "": Style.ecrit(self, c + Vector2(0, 84), sous, 32, Color(1, 1, 1, clampf(t * 3 - 1, 0, 1)), 8, Style.gras(), 1)
