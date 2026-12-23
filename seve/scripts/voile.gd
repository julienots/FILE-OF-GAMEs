class_name Voile extends Control
## Transition : des feuilles recouvrent l'écran, avec le nom du lieu et une astuce.
var k := 1.0
var but := 1.0
var titre := ""
var astuce := ""
var t := 0.0
signal fait

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS

func plein(a: String, b: String) -> void:
	titre = a
	astuce = b
	k = 1.0
	but = 1.0

func ferme(a: String, b: String) -> void:
	titre = a
	astuce = b
	but = 1.0
	visible = true
	if k < 1.0: await fait
	await get_tree().process_frame

func ouvre() -> void: but = 0.0

func _process(dt: float) -> void:
	t += dt
	dt = minf(dt, 0.04)
	if k != but:
		k = move_toward(k, but, dt * 2.4)
		if k == but: fait.emit()
	visible = k > 0.0
	queue_redraw()

func _draw() -> void:
	var e := k * k * (3 - 2 * k)
	var tex := FX.tex("feuille")
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.17, 0.15, clampf(e * 2.2 - 1.2, 0, 1)))
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 90:
		var p := Vector2((i % 15 + r.randf()) / 15.0 * size.x, (i / 15 + r.randf()) / 6.0 * size.y)
		var d := clampf(e * 1.7 - (p.x / size.x) * 0.7, 0.0, 1.0)
		if d <= 0.0: continue
		var c := Color("1c5a45").lerp(Color("2f7a4e"), r.randf())
		draw_set_transform(p + Vector2((1.0 - d) * -260, (1.0 - d) * -120), r.randf() * TAU + (1.0 - d) * 2.0 + sin(t + i) * 0.05, Vector2.ONE * d * (2.4 + r.randf() * 1.6))
		draw_texture_rect(tex, Rect2(-64, -64, 128, 128), false, c)
	draw_set_transform(Vector2.ZERO)
	var a := clampf(e * 4.0 - 3.0, 0.0, 1.0)
	if a <= 0.0 or titre == "": return
	draw_texture_rect(FX.tex("doux"), Rect2(size / 2 - Vector2(700, 300), Vector2(1400, 600)), false, Color(0.02, 0.1, 0.09, 0.8 * a))
	Style.ecrit(self, size / 2 + Vector2(0, 0), titre, 110 if titre == "Sève" else 78, Color(Style.OR if titre == "Sève" else Style.CREME, a), 20, null, 1)
	for i in 3:
		var q := size / 2 + Vector2((i - 1) * 46, 64)
		var z := 30.0 + 9.0 * maxf(0.0, sin(t * 5.0 - i * 0.9))
		Style.image(self, "goutte", q, z, Color(1, 1, 1, a))
	if astuce != "": Style.ecrit(self, Vector2(size.x / 2, size.y - 70), astuce, 26, Color(1, 1, 1, 0.9 * a), 6, Style.gras(), 1)
