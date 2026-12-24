extends Node
## Ombres portées de toute la ville : une carte vue du dessus donne, en chaque point, la hauteur sous laquelle le soleil est caché.
## Elle est repeinte par bandes (rien de visible, coût constant) quand le soleil bouge ou qu'un bâtiment tombe. Tient aussi la carte des dégâts au sol.
const N := 1024
const BANDES := 8
var ville: Node3D
var hauteurs: Image                    # toits et relief, encodés sqrt((y + 12) / 230)
var tex_h: ImageTexture
var degats: Image                      # R gravats et brûlé, V réverbères éteints
var tex_degats: ImageTexture
var _vue: SubViewport
var _rect: ColorRect
var _mat: ShaderMaterial
var _dir := Vector3.UP
var _voulu := Vector3.UP
var _bande := -1
var _sale := false
var _sale_h := false
var _sale_d := false
var _attente := 0.0

func texture() -> Texture2D: return _vue.get_texture()
func _init() -> void:
	name = "Ombres"; hauteurs = load("res://matieres_ville/toits.res"); hauteurs = hauteurs.duplicate(); tex_h = ImageTexture.create_from_image(hauteurs)
	degats = Image.create_empty(512, 512, false, Image.FORMAT_RG8); tex_degats = ImageTexture.create_from_image(degats)
	_vue = SubViewport.new(); _vue.size = Vector2i(N, N); _vue.disable_3d = true; _vue.render_target_update_mode = SubViewport.UPDATE_DISABLED; _vue.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER; _vue.transparent_bg = false; add_child(_vue)
	_rect = ColorRect.new(); _rect.size = Vector2(N, N); _mat = ShaderMaterial.new(); _mat.shader = load("res://ville/ombres.gdshader"); _mat.set_shader_parameter("toits", tex_h); _rect.material = _mat; _vue.add_child(_rect)
func soleil(d: Vector3) -> void:
	_voulu = d
	if d.angle_to(_dir) > .012: _sale = true
## Peint tout d'un coup (chargement).
func tout() -> void: _dir = _voulu; _mat.set_shader_parameter("dir", _dir); _rect.position = Vector2.ZERO; _rect.size = Vector2(N, N); _mat.set_shader_parameter("bande", Vector2(0, 1)); _vue.render_target_update_mode = SubViewport.UPDATE_ONCE; _bande = -1; _sale = false
func _process(dt: float) -> void:
	_attente -= dt
	if _bande < 0 and _sale and _attente <= 0.0:
		_sale = false; _bande = 0; _attente = .25; var saut := _voulu.angle_to(_dir) > .25; _dir = _voulu; _mat.set_shader_parameter("dir", _dir)
		if _sale_h: _sale_h = false; tex_h.update(hauteurs)
		if saut: tout(); return
	if _bande >= 0:
		_rect.position = Vector2(0, _bande * N / float(BANDES)); _rect.size = Vector2(N, N / float(BANDES)); _mat.set_shader_parameter("bande", Vector2(_bande, 1) / BANDES); _vue.render_target_update_mode = SubViewport.UPDATE_ONCE; _bande += 1
		if _bande >= BANDES: _bande = -1
	elif _sale_d: _sale_d = false; tex_degats.update(degats)
static func code(y: float) -> float: return sqrt(clampf((y + 12.0) / 230.0, 0, 1))
## Un bâtiment est tombé : sa hauteur devient celle d'un tas de gravats, le sol autour se couvre de poussière et les réverbères s'éteignent.
func rase(p: PackedVector2Array, y: float) -> void:
	var r := Rect2(p[0], Vector2.ZERO)
	for q in p: r = r.expand(q)
	var f := N / 1200.0; var c := Color(code(y + 1.4), 0, 0)
	for j in range(maxi(0, int((r.position.y + 600) * f) - 1), mini(N, int((r.end.y + 600) * f) + 2)):
		for i in range(maxi(0, int((r.position.x + 600) * f) - 1), mini(N, int((r.end.x + 600) * f) + 2)):
			var q := Vector2((i + .5) / f - 600, (j + .5) / f - 600)
			if Geometry2D.is_point_in_polygon(q, p) or _bord(q, p) < 1.6: hauteurs.set_pixel(i, j, c)
	_sale = true; _sale_h = true; tache(Vector3(r.get_center().x, 0, r.get_center().y), r.size.length() * .5 + 5.0, .9, .8)
static func _bord(q: Vector2, p: PackedVector2Array) -> float:
	var d := 1e9
	for i in p.size(): d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, p[i], p[(i + 1) % p.size()])))
	return d
func tache(p: Vector3, r: float, gravats_: float, nuit_ := 0.0) -> void:
	var f := 512 / 1200.0; var x := (p.x + 600) * f; var y := (p.z + 600) * f; var k := r * f + .5
	for j in range(maxi(0, int(y - k)), mini(512, int(y + k) + 1)):
		for i in range(maxi(0, int(x - k)), mini(512, int(x + k) + 1)):
			var d := 1.0 - clampf(Vector2(i + .5 - x, j + .5 - y).length() / k, 0, 1); var c := degats.get_pixel(i, j); degats.set_pixel(i, j, Color(maxf(c.r, gravats_ * minf(1, d * 1.8)), maxf(c.g, nuit_ * minf(1, d * 2.5)), 0))
	_sale_d = true
func gravats(x: float, z: float) -> float: return degats.get_pixel(clampi(int((x + 600) * 512 / 1200.0), 0, 511), clampi(int((z + 600) * 512 / 1200.0), 0, 511)).r
