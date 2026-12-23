extends CanvasLayer
## Intro Super Essence Studio (minutage imposé), puis écran de chargement du jeu.
signal fini
signal toucher
const COQ := Color("F2E3CB"); const PLUME := Color("120D10"); const CRETE := Color("B5121B"); const PAILLE := Color("E9B44C")
const LORE := ["Quelque chose a pondu l’univers. Il revient parfois voir s'il est mûr.", "Les anciennes l’ont toujours dit : on ne gratte pas sous le poulailler.", "Une graine noire ne pousse pas. Elle attend d’être mangée.", "Le renard compte les poules. Le fermier aussi. Toi, bientôt.", "On se demande depuis toujours qui était là d'abord."]
var progres := 0.0
var _vu := 0.0
var _studio: Control
var _charge: Control
var _passe := false
var _w: Tween
var _phrase := 0
var _lore: Label
var _pret: Label
var _t := 0.0
var pret := false
var _halo := GradientTexture2D.new()
var _titre: Font = preload("res://polices/Caprasimo-Regular.ttf")
var _texte: Font = preload("res://polices/texte.tres")

func _ready() -> void: layer = 100; process_mode = Node.PROCESS_MODE_ALWAYS

func studio() -> void:
	var s := get_viewport().get_visible_rect().size; _studio = Control.new(); _studio.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(_studio)
	var n := ColorRect.new(); n.color = Color.BLACK; n.set_anchors_preset(Control.PRESET_FULL_RECT); _studio.add_child(n)
	var L := minf(s.x * .56, 720.0); var H := L * 152.0 / 720.0; var o := (s - Vector2(L, H)) * .5 - Vector2(0, 14)
	var mot := _image("res://ui/mot.png", o, Vector2(L, H)); var point := _image("res://ui/point.png", o, Vector2(L, H)); mot.pivot_offset = Vector2(L, H) * .5; mot.modulate.a = 0; point.modulate.a = 0
	var mat := ShaderMaterial.new(); mat.shader = Shader.new(); mat.shader.code = "shader_type canvas_item; uniform float x = -1.0; void fragment(){ vec4 c = COLOR; float b = smoothstep(.09, .0, abs(UV.x + UV.y * .12 - x)); c.rgb = mix(c.rgb, vec3(1.0), b * .85); COLOR = c; }"; mot.material = mat
	var an := Control.new(); an.position = o + Vector2(L, H) * _centre_point(); _studio.add_child(an); var ray := [0.0, 0.0]; an.draw.connect(func(): if ray[1] > 0.0: an.draw_arc(Vector2.ZERO, ray[0], 0, TAU, 64, Color(Color("FCCC24"), ray[1]), 5.0, true))
	var st := Label.new(); st.text = "S T U D I O"; st.add_theme_font_override("font", _texte); st.add_theme_font_size_override("font_size", 24); st.add_theme_color_override("font_color", Color(1, 1, 1, .72)); st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; st.position = Vector2(0, o.y + H + 18); st.size = Vector2(s.x, 32); st.modulate.a = 0; _studio.add_child(st)
	_w = create_tween().set_parallel()
	_w.tween_property(mot, "modulate:a", 1.0, .12).set_delay(.15); _w.tween_property(mot, "scale", Vector2.ONE, .5).from(Vector2.ONE * .62).set_delay(.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); _w.tween_callback(func(): Son.joue("splash_pop", null, -3.0)).set_delay(.15)
	_w.tween_property(point, "modulate:a", 1.0, .05).set_delay(.72); _w.tween_property(point, "position:y", o.y, .55).from(o.y - s.y * .5).set_delay(.72).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT); _w.tween_callback(func(): Son.joue("splash_goutte", null, -2.0)).set_delay(.90)
	_w.tween_method(func(v: float): ray[0] = lerpf(10, 110, v); ray[1] = 1.0 - v; an.queue_redraw(), 0.0, 1.0, .6).set_delay(.92).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_w.tween_method(func(v: float): mat.set_shader_parameter("x", v), -.2, 1.3, .62).set_delay(1.05); _w.tween_callback(func(): Son.joue("splash_reflet", null, -6.0)).set_delay(1.05); _w.tween_property(st, "modulate:a", 1.0, .4).set_delay(1.1)
	_w.tween_property(_studio, "modulate", Color(0, 0, 0, 1), .35).set_delay(2.35)
	while _w.is_running() and not _passe: await get_tree().process_frame
	_w.kill(); _studio.queue_free(); _studio = null; Etat.reglages["intro_vue"] = true; Etat.sauve_reglages()

func _image(f: String, p: Vector2, t: Vector2) -> TextureRect:
	var i := TextureRect.new(); i.texture = load(f); i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT; i.position = p; i.size = t; _studio.add_child(i); return i
func _centre_point() -> Vector2:
	var im: Image = load("res://ui/point.png").get_image(); if im.is_compressed(): im.decompress()
	var r := im.get_used_rect(); return (Vector2(r.position) + Vector2(r.size) * .5) / Vector2(im.get_size())

func chargement() -> void:
	_halo.width = 256; _halo.height = 256; _halo.fill = GradientTexture2D.FILL_RADIAL; _halo.fill_from = Vector2(.5, .5); _halo.fill_to = Vector2(1, .5); _halo.gradient = Gradient.new(); _halo.gradient.colors = [Color(CRETE, .34), Color(CRETE, .12), Color(CRETE, 0)]; _halo.gradient.offsets = [0, .45, 1]
	_charge = Control.new(); _charge.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(_charge); _charge.draw.connect(_dessine); _phrase = randi() % LORE.size()
	_lore = _label(_texte, 25, Color(COQ, .85)); _pret = _label(_titre, 34, COQ); _pret.modulate.a = 0; _place(); _lore.text = LORE[_phrase]; _pret.text = "Toucher pour jouer"

func _label(f: Font, t: int, c: Color) -> Label:
	var l := Label.new(); l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", t); l.add_theme_color_override("font_color", c); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _charge.add_child(l); return l
func _place() -> void:
	var s := get_viewport().get_visible_rect().size; _lore.position = Vector2(s.x * .5 - 420, s.y - 118); _lore.size = Vector2(840, 60); _pret.position = Vector2(s.x * .5 - 220, s.y - 206); _pret.size = Vector2(440, 64)

func _input(e: InputEvent) -> void:
	if not (e is InputEventScreenTouch and e.pressed): return
	if _studio and Etat.reglages["intro_vue"]: _passe = true
	elif pret: Son.joue("ui_touche"); toucher.emit()
func ferme() -> void:
	if _charge: var c := _charge; _charge = null; var w := create_tween(); w.tween_property(c, "modulate:a", 0.0, .7); w.tween_callback(c.queue_free)

func _process(dt: float) -> void:
	if _charge == null: return
	_vu = move_toward(_vu, progres, dt * maxf(.35, absf(progres - _vu) * 3.0)); _t += dt
	if _t > 4.2: _t = 0.0; _phrase = (_phrase + 1) % LORE.size(); var w := create_tween(); w.tween_property(_lore, "modulate:a", 0.0, .35); w.tween_callback(func(): if is_instance_valid(_lore): _lore.text = LORE[_phrase]); w.tween_property(_lore, "modulate:a", 1.0, .35)
	if progres >= 1.0 and _vu > .995 and not pret: pret = true
	_pret.modulate.a = move_toward(_pret.modulate.a, .78 + .22 * sin(Time.get_ticks_msec() * .004) if pret else 0.0, dt * 2.0); _charge.queue_redraw()

## L'emblème : l'oeuf, sa fêlure rouge qui avance avec le chargement.
func _dessine() -> void:
	var s := _charge.size; _charge.draw_rect(Rect2(Vector2.ZERO, s), PLUME); var c := Vector2(s.x * .5, s.y * .37); var R := s.y * .235; var pts := PackedVector2Array(); var cols := PackedColorArray()
	_charge.draw_texture_rect(_halo, Rect2(c - Vector2(R, R) * 3.0, Vector2(R, R) * 6.0), false)
	for i in 72: var a := TAU * i / 72.0; var u := Vector2(sin(a) * .765 * (1.0 + .12 * cos(a)), cos(a)); pts.append(c + u * R); cols.append(COQ.lerp(Color("8d5b3b"), clampf(.42 + .40 * u.y + .30 * u.x, 0, 1)))
	_charge.draw_polygon(pts, cols); pts.append(pts[0]); _charge.draw_polyline(pts, Color("5b3524"), 3.0, true)
	var z := PackedVector2Array()
	for i in 23: var t := clampf((i + .38 * sin(i * 5.7)) / 22.0, 0, 1); var y := .15 * sin(i * 2.05 + 1.3 * sin(i * .9)) * (.35 + .65 * absf(sin(i * 1.7))) - .05 + .10 * sin(t * 4.2); var dem := .765 * sqrt(maxf(0.0, 1.0 - y * y)) * (1.0 + .12 * y); z.append(c + Vector2(lerpf(-dem, dem, t), y) * R)
	var n := int(ceil(_vu * 22.0)); if n >= 1: var q := z.slice(0, n + 1); _charge.draw_polyline(q, Color("3a0508"), 9.0, true); _charge.draw_polyline(q, CRETE, 5.0, true); _charge.draw_polyline(q, Color("ff7a55"), 2.0, true)
	if not pret:
		var b := Rect2(s.x * .5 - 190, s.y - 178, 380, 12); _charge.draw_style_box(_boite(Color(COQ, .14)), b); if _vu > .03: _charge.draw_style_box(_boite(PAILLE), Rect2(b.position, Vector2(b.size.x * _vu, 12)))
	else: _charge.draw_style_box(_boite(Color(CRETE, .95), 32), Rect2(s.x * .5 - 200, s.y - 206, 400, 64))
func _boite(c: Color, r := 6) -> StyleBoxFlat: var b := StyleBoxFlat.new(); b.bg_color = c; b.set_corner_radius_all(r); b.anti_aliasing = true; return b
