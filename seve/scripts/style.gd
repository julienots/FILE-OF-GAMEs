class_name Style
## Langage visuel de l'interface : galets, encre, polices.

const ENCRE := Color("16302b")
const CREME := Color("fff4dc")
const NUIT := Color("12302c")
const VERT := Color("6ecb3c")
const OR := Color("ffbe2e")
const BLEU := Color("35a7ff")
const CORAIL := Color("ff4d5a")
const LILAS := Color("9a7bff")
const BOIS := Color("b9814c")
const TEAL := Color("1f8f84")

static var _titre: Font
static var _texte: Font
static var _gras: Font
static var _ico := {}
static var _galets := {}
static var _boites := {}

static func titre() -> Font:
	if _titre == null: _titre = load("res://ui/BagelFatOne-Regular.ttf")
	return _titre

static func texte() -> Font:
	if _texte == null:
		var v := FontVariation.new()
		v.base_font = load("res://ui/Baloo2.ttf")
		v.variation_opentype = {"wght": 600}
		_texte = v
	return _texte

static func gras() -> Font:
	if _gras == null:
		var v := FontVariation.new()
		v.base_font = load("res://ui/Baloo2.ttf")
		v.variation_opentype = {"wght": 800}
		_gras = v
	return _gras

static func ico(n: String) -> Texture2D:
	if not _ico.has(n): _ico[n] = load("res://ui/ico/%s.svg" % n)
	return _ico[n]

## Contour de galet : rectangle très arrondi, bords légèrement vivants.
static func galet(r: Rect2, rayon: float, graine := 0, jeu := 2.5) -> PackedVector2Array:
	rayon = minf(rayon, minf(r.size.x, r.size.y) / 2)
	var cle := [r, rayon, graine, jeu]
	if _galets.has(cle): return _galets[cle]
	var l := PackedVector2Array()
	var o := [Vector2(r.end.x - rayon, r.position.y + rayon), Vector2(r.end.x - rayon, r.end.y - rayon), Vector2(r.position.x + rayon, r.end.y - rayon), Vector2(r.position.x + rayon, r.position.y + rayon)]
	for k in 4:
		for i in 10:
			var a := -PI / 2 + k * PI / 2 + PI / 2 * i / 9.0
			l.append(o[k] + Vector2(cos(a), sin(a)) * rayon)
		var x: Vector2 = l[l.size() - 1]
		var aa := (k + 1) * PI / 2 - PI / 2
		var y: Vector2 = o[(k + 1) % 4] + Vector2(cos(aa), sin(aa)) * rayon
		var n := int(x.distance_to(y) / 40.0)
		for i in range(1, n): l.append(x.lerp(y, float(i) / n))
	var c := r.get_center()
	for i in l.size():
		var q := l[i] - c
		var a := q.angle()
		l[i] += q.normalized() * jeu * (sin(a * 3.0 + graine * 1.7) + 0.6 * sin(a * 5.0 + graine * 2.9))
	if _galets.size() > 400: _galets.clear()
	_galets[cle] = l
	return l

static func plein(ci: CanvasItem, l: PackedVector2Array, haut: Color, bas: Color) -> void:
	var y0 := 1e9
	var y1 := -1e9
	for p in l:
		y0 = minf(y0, p.y)
		y1 = maxf(y1, p.y)
	var c := PackedColorArray()
	for p in l: c.append(haut.lerp(bas, (p.y - y0) / maxf(1.0, y1 - y0)))
	ci.draw_polygon(l, c)
	var f := l.duplicate()
	f.append(l[0])
	c.append(c[0])
	ci.draw_polyline_colors(f, c, 1.5, true)

static func decale(l: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var m := l.duplicate()
	for i in m.size(): m[i] += d
	return m

## Bouton ou panneau : ombre, tranche, face en dégradé, reflet.
static func bloc(ci: CanvasItem, r: Rect2, col: Color, rayon := 26.0, epais := 7.0, graine := 0, reflet := true) -> void:
	var f := galet(Rect2(r.position, r.size - Vector2(0, epais)), rayon, graine)
	plein(ci, decale(f, Vector2(0, epais + 5)), Color(0, 0.05, 0.05, 0.28), Color(0, 0.05, 0.05, 0.28))
	var t := col.darkened(0.38)
	if epais > 0.0:
		var g := galet(r, rayon, graine)
		plein(ci, g, t, t)
	plein(ci, f, col.lightened(0.16), col.darkened(0.05))
	if reflet and r.size.y > 34.0:
		var h := minf(r.size.y * 0.3, 20.0)
		var q := galet(Rect2(r.position + Vector2(rayon * 0.5, 5), Vector2(r.size.x - rayon, h)), h / 2, graine, 1.0)
		plein(ci, q, Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.02))

static func ecrit(ci: CanvasItem, p: Vector2, t: String, taille: int, col := Color.WHITE, contour := 6, f: Font = null, align := 0, enc := ENCRE) -> void:
	if f == null: f = titre()
	var l := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	if align == 1: p.x -= l / 2
	elif align == 2: p.x -= l
	if contour > 0:
		ci.draw_string_outline(f, p + Vector2(0, contour * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, contour, enc)
	ci.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, col)

## Texte grossi par transformation : une seule taille de police en mémoire.
static func anime(ci: CanvasItem, p: Vector2, k: float, t: String, taille: int, col := Color.WHITE, contour := 6, f: Font = null, align := 0, enc := ENCRE) -> void:
	ci.draw_set_transform(p, 0.0, Vector2.ONE * k)
	ecrit(ci, Vector2.ZERO, t, taille, col, contour, f, align, enc)
	ci.draw_set_transform(Vector2.ZERO)

static func largeur(t: String, taille: int, f: Font = null) -> float:
	return (f if f else titre()).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x

static func image(ci: CanvasItem, n: String, c: Vector2, t: float, col := Color.WHITE) -> void:
	ci.draw_texture_rect(ico(n), Rect2(c - Vector2(t, t) / 2, Vector2(t, t)), false, col)

## Une cosse surprise peinte, telle qu'elle est en 3D.
static func cosse(ci: CanvasItem, k: int, c: Vector2, t: float, col := Color.WHITE) -> void:
	var n := "coffre_%d" % k
	if not _ico.has(n): _ico[n] = load("res://ui/portraits/%s.webp" % n)
	ci.draw_texture_rect(_ico[n], Rect2(c - Vector2(t, t) / 2, Vector2(t, t)), false, col)

static func barre(ci: CanvasItem, r: Rect2, k: float, col: Color, fond := Color(0.05, 0.12, 0.12, 0.85), bord := 3.0) -> void:
	ci.draw_style_box(_boite(fond, int(r.size.y / 2 + bord)), r.grow(bord))
	k = clampf(k, 0.0, 1.0)
	if k <= 0.0: return
	var l := maxf(r.size.y, r.size.x * k)
	ci.draw_style_box(_boite(col, int(r.size.y / 2)), Rect2(r.position, Vector2(l, r.size.y)))
	if r.size.y >= 9.0:
		ci.draw_style_box(_boite(Color(1, 1, 1, 0.32), int(r.size.y / 6)), Rect2(r.position + Vector2(r.size.y * 0.35, r.size.y * 0.16), Vector2(maxf(1.0, l - r.size.y * 0.7), r.size.y * 0.26)))

static func _boite(col: Color, rayon: int) -> StyleBoxFlat:
	var cle := Vector2i(col.to_rgba32(), rayon)
	if _boites.has(cle): return _boites[cle]
	if _boites.size() > 300: _boites.clear()
	var b := StyleBoxFlat.new()
	b.bg_color = col
	b.set_corner_radius_all(rayon)
	b.anti_aliasing_size = 0.8
	_boites[cle] = b
	return b

## Étiquette de texte à retours à la ligne
static func etiquette(t: String, taille: int, col := CREME, f: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, contour := 0) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", f if f else texte())
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", col)
	if contour > 0:
		l.add_theme_color_override("font_outline_color", ENCRE)
		l.add_theme_constant_override("outline_size", contour)
	l.add_theme_constant_override("line_spacing", -int(taille * 0.22))
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Ruban large et lisse, découpé en petits morceaux.
static func ruban(ci: CanvasItem, l: PackedVector2Array, col: Color, w: float) -> void:
	var i := 0
	while i < l.size() - 1:
		ci.draw_polyline(l.slice(i, mini(i + 9, l.size())), col, w, true)
		i += 8
	for p in [l[0], l[l.size() - 1]]: ci.draw_circle(p, w / 2, col, true, -1, true)
