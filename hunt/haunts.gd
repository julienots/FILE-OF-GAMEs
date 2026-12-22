extends Node3D
## Hantises des terres lointaines (tournant réaliste, demande de Julien du 2026-12-21 : « que ça fasse peur », « plus
## vivant »). La créature est la terreur du Val, mais les huit lieux du bout du monde en cachent de plus vieilles.
## Chaque lieu a sa mise en scène, jouée la nuit et rejouée la nuit suivante. Les ombres ne se laissent jamais
## approcher. Trois dangers réels : les épouvantails qui avancent dans le dos, le train, et rester trop longtemps au fond
## de la mine. Un seul lieu calcule à la fois : celui où l'on se trouve.
const R = preload("res://hunt/rigmesh.gd")
const WORLD = preload("res://world.gd")
const NEAR := 62.0
const INK := Color("0b0c0e")
const STRAW := Color("8a743e")
const RAG := Color("4a4238")
const ROPE := Color("6b5a3e")
## Lampes des lieux (repère du lieu) : couleur et portée ; quatre vraies lumières suivent la créature.
const LAMPS := {
	"Abbaye de Roc-Noir": [[Vector3(0, 1.9, -8.8), Color("ffb060"), 8.0]],
	"Sanatorium Sainte-Agathe": [[Vector3(-11, 2.9, 0), Color("cfe0c8"), 8.0], [Vector3(0, 2.9, 0), Color("cfe0c8"), 8.0], [Vector3(11.5, 2.9, 0), Color("cfe0c8"), 8.0], [Vector3(14.2, 2.6, -3.4), Color("e8f0d8"), 6.0]],
	"Halte de Saint-Gral": [[Vector3(-4.6, 3.6, -5), Color("ffb060"), 9.0], [Vector3(-4.6, 3.6, 6), Color("ffb060"), 9.0]],
	"Foire Barnave": [[Vector3(0, 4.0, 17), Color("ff9050"), 9.0], [Vector3(0, 3.4, 4), Color("ff7038"), 12.0], [Vector3(-9, 3.2, -6), Color("ff8848"), 9.0]],
	"Mine du Fer-Rouge": [[Vector3(-1.2, 1.8, -8), Color("ff9040"), 8.0], [Vector3(1.2, 1.8, -18), Color("ff8038"), 8.0], [Vector3(0, 2.6, -28), Color("c02018"), 9.0]],
	"Marais des Pendus": [[Vector3(1.5, 2.0, -4.0), Color("ffb060"), 8.0]],
	"Maison du Passeur": [[Vector3(8.2, 2.3, .4), Color("8fd0b0"), 8.0], [Vector3(-.6, 1.5, -.3), Color("ffb060"), 7.0]],
}

var hunt: Node
var here := ""                    # lieu où se trouve la créature
var roots := {}                   # lieu -> Node3D des accessoires animés
var memory := {}                  # lieu -> état de la mise en scène de la nuit
var lights: Array[OmniLight3D] = []
var lamp_gain := 1.0
var _was_night := false
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _shade_mat: ShaderMaterial
var _crows: Array[Node3D] = []    # épouvantails
var _hung: Array[Node3D] = []
var _carousel: Node3D
var _horses: Array[Node3D] = []
var _spin := 0.0
var _chair: Node3D
var _figure: Node3D
var _train: Node3D
var _beam: SpotLight3D
var _walker: Node3D               # la silhouette des bois
var _walk_next := 50.0
var _walk_seen := 0.0
var _shades: Array[Node3D] = []
var _table: Array[Node3D] = []
var _eyes: Array[MeshInstance3D] = []

func _ready() -> void:
	name = "Hantises"
	_rng.seed = 50887
	for k in WORLD.ZONES:
		if WORLD.ZONES[k].size() < 4:
			continue
		var n := Node3D.new()
		n.transform = Transform3D(Basis(Vector3.UP, WORLD.ZONES[k][3]), WORLD.ZONES[k][0])
		n.visible = false
		add_child(n)
		roots[k] = n
	for i in 4:
		var l := OmniLight3D.new()
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
		lights.append(l)
	_build_abbey(roots["Abbaye de Roc-Noir"])
	_build_asylum(roots["Sanatorium Sainte-Agathe"])
	_build_farm(roots["Ferme des Aubrac"])
	_build_station(roots["Halte de Saint-Gral"])
	_build_fair(roots["Foire Barnave"])
	_build_mine(roots["Mine du Fer-Rouge"])
	_build_marsh(roots["Marais des Pendus"])
	_build_ferry(roots["Maison du Passeur"])
	_walker = shade(self)
	_walker.visible = false

# --- Figures --------------------------------------------------------------------------------------------------

func _shade_material() -> ShaderMaterial:
	if _shade_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode cull_disabled;
instance uniform float fade = 0.0;
varying vec3 w;
float h(vec3 p){ return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 43758.5); }
void vertex(){ w = VERTEX; VERTEX.x += sin(TIME * 1.3 + VERTEX.y * 3.) * .012 * VERTEX.y; }
void fragment(){
	if (h(w * 42. + vec3(0., floor(TIME * 9.), 0.)) < fade + smoothstep(.28, 0., w.y) * .75) discard;
	ALBEDO = COLOR.rgb * mix(.55, 1., clamp(w.y * .5, 0., 1.));
	ROUGHNESS = .95; SPECULAR = .1;
}"""
		_shade_mat = ShaderMaterial.new()
		_shade_mat.shader = sh
	return _shade_mat

func shade(parent: Node3D, kneel := false, sit := false) -> Node3D:
	## Une ombre d'en bas : longue cape trempée, tête penchée, mains trop longues. Regarde vers +z.
	var n := Node3D.new()
	parent.add_child(n)
	var st := R.begin()
	var drop := 0.55 if kneel or sit else 0.0
	var hip := Vector3(0, 0.95 - drop, 0)
	var neck := Vector3(0, 1.52 - drop, 0.05)
	if sit:
		for s in [-1, 1]:
			R.rod(st, hip + Vector3(s * .12, .02, 0), Vector3(s * .16, .46, .45), .11, .09, INK, 8)
			R.rod(st, Vector3(s * .16, .46, .45), Vector3(s * .16, .02, .5), .08, .05, INK, 8)
	else:
		R.rod(st, Vector3(0, 0, .3 if kneel else 0.0), hip, .33, .2, INK, 11, .8)
	R.rod(st, hip, hip.lerp(neck, .7), .2, .23, INK, 11, .7)
	R.rod(st, hip.lerp(neck, .7), neck, .23, .08, INK, 11, .7)
	for s in [-1, 1]:
		var sh := neck + Vector3(s * .19, -.1, 0)
		var el := sh + Vector3(s * .07, -.33, .08 if not kneel else .24)
		var hand := el + Vector3(-s * .02, -.36, .1) if not kneel else Vector3(s * .04, neck.y - .22, .34)
		R.rod(st, sh, el, .07, .05, INK, 7)
		R.rod(st, el, hand, .05, .025, INK, 7)
		for f in 3:
			R.rod(st, hand, hand + Vector3((f - 1) * .025, -.13, .02) if not kneel else hand + Vector3(0, .13, .02), .012, .004, Color("3a3c3a"), 4)
	R.part(n, st, Vector3.ZERO, _shade_material())
	var head := Node3D.new()
	head.name = "Tete"
	head.position = neck
	head.rotation = Vector3(.32, 0, .16)
	n.add_child(head)
	var hs := R.begin()
	R.rod(hs, Vector3(0, .0, 0), Vector3(0, .13, .02), .06, .1, Color("8b9088"), 10, .9)
	R.rod(hs, Vector3(0, .13, .02), Vector3(0, .24, .01), .1, .06, Color("8b9088"), 10, .9)
	for k in 12:
		var a := PI + (k - 5.5) * .27
		R.rod(hs, Vector3(sin(a) * .07, .25, cos(a) * .07), Vector3(sin(a) * .15, -.16 - .03 * (k % 3), cos(a) * .12), .035, .008, INK, 4)
	for s in [-1, 1]:
		R.rod(hs, Vector3(s * .038, .145, .09), Vector3(s * .038, .145, .112), .021, .014, Color("050505"), 7)
	R.rod(hs, Vector3(0, .07, .085), Vector3(0, .055, .108), .024, .018, Color("050505"), 7)
	R.part(head, hs, Vector3.ZERO, _shade_material())
	return n

func fade(n: Node3D, k: float) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		m.set_instance_shader_parameter("fade", k)
	n.visible = k < 0.98

func _face(n: Node3D, target: Vector3, dt: float, speed := 2.0) -> void:
	var d := target - n.global_position
	var want := atan2(d.x, d.z)
	n.global_rotation.y = lerp_angle(n.global_rotation.y, want, minf(1.0, dt * speed))

func seen(p: Vector3) -> bool:
	## La créature regarde-t-elle ce point (à l'écran et sans mur entre les deux) ?
	var cam := get_viewport().get_camera_3d()
	if cam == null or not cam.is_position_in_frustum(p):
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# --- Construction ---------------------------------------------------------------------------------------------

func _build_abbey(n: Node3D) -> void:
	for i in 7:
		var s := shade(n, true)
		s.position = Vector3((-1 if i % 2 else 1) * (1.2 + .5 * (i % 3)), .06, -4.6 + (i / 2) * 2.4)
		s.rotation.y = PI
		s.visible = false
		_shades.append(s)

func _build_asylum(n: Node3D) -> void:
	_chair = Node3D.new()
	_chair.position = Vector3(-12, .08, 0)
	n.add_child(_chair)
	var st := R.begin()
	var iron := Color("35343a")
	var cloth := Color("4b3b30")
	R.rod(st, Vector3(0, .5, -.22), Vector3(0, .5, .24), .27, .27, cloth, 4, .16)
	R.rod(st, Vector3(0, .5, -.24), Vector3(0, 1.12, -.34), .27, .25, cloth, 4, .16)
	for s in [-1, 1]:
		for k in 18:
			var a := TAU * k / 18.0
			var b := TAU * (k + 1) / 18.0
			R.rod(st, Vector3(s * .33, .33 + sin(a) * .32, cos(a) * .32 - .06), Vector3(s * .33, .33 + sin(b) * .32, cos(b) * .32 - .06), .014, .014, iron, 5)
			if k % 3 == 0:
				R.rod(st, Vector3(s * .33, .33, -.06), Vector3(s * .33, .33 + sin(a) * .32, cos(a) * .32 - .06), .005, .005, iron, 3)
		R.rod(st, Vector3(s * .29, .74, -.28), Vector3(s * .29, .74, .2), .022, .022, iron, 5)
		R.rod(st, Vector3(s * .27, 1.08, -.33), Vector3(s * .27, 1.1, -.5), .016, .02, iron, 5)
		R.rod(st, Vector3(s * .2, .5, .24), Vector3(s * .2, .12, .48), .014, .014, iron, 5)
		R.rod(st, Vector3(s * .2, .12, .42), Vector3(s * .2, .12, .6), .05, .05, iron, 4, .2)
	R.part(_chair, st)
	_figure = shade(n)
	_figure.position = Vector3(15.6, .08, 0)
	_figure.visible = false

func _build_farm(n: Node3D) -> void:
	for i in 8:
		var c := Node3D.new()
		c.position = Vector3(-12.5 + (i % 4) * 8.2 + (i / 4) * 2.4, 0, 6.5 + (i / 4) * 9.0 + (i % 3) * 1.2)
		c.rotation.y = _rng.randf() * TAU
		n.add_child(c)
		c.set_meta("home", c.position)
		var st := R.begin()
		R.rod(st, Vector3.ZERO, Vector3(0, 1.95, 0), .055, .045, Color("3b2d21"), 6)
		R.rod(st, Vector3(-.85, 1.5, 0), Vector3(.85, 1.56, 0), .04, .035, Color("3b2d21"), 6)
		var coat: Color = [Color("3b3a3e"), Color("4a3a2e"), Color("3a4038"), Color("50453a")][i % 4]
		R.rod(st, Vector3(0, .72, 0), Vector3(0, 1.3, .01), .3, .2, coat, 10, .62)
		R.rod(st, Vector3(0, 1.3, .01), Vector3(0, 1.64, 0), .2, .1, coat, 10, .62)
		for s in [-1, 1]:
			R.rod(st, Vector3(s * .12, 1.54, 0), Vector3(s * .7, 1.5, .02), .1, .12, coat, 8)
			for f in 9:
				var a := TAU * f / 9.0
				R.rod(st, Vector3(s * .7, 1.5, .02), Vector3(s * (.95 + .05 * (f % 3)), 1.47 + sin(a) * .1, .02 + cos(a) * .1), .013, .004, STRAW, 3)
		for f in 16:
			var a := TAU * f / 16.0
			R.rod(st, Vector3(cos(a) * .24, .76, sin(a) * .15), Vector3(cos(a) * .33, .5 + .07 * (f % 3), sin(a) * .22), .02, .004, RAG if f % 3 else STRAW, 4)
		# Sac de toile cousu en guise de tête, bouche recousue, chapeau.
		R.rod(st, Vector3(0, 1.66, 0), Vector3(0, 1.8, .02), .08, .15, Color("8d7a58"), 11)
		R.rod(st, Vector3(0, 1.8, .02), Vector3(0, 1.98, .02), .15, .1, Color("8d7a58"), 11)
		for s in [-1, 1]:
			R.rod(st, Vector3(s * .055, 1.85, .13), Vector3(s * .055, 1.85, .165), .03, .024, Color("080606"), 7)
		for k in 6:
			R.rod(st, Vector3(-.075 + k * .03, 1.735, .14), Vector3(-.07 + k * .03, 1.775, .148), .005, .005, Color("1c1410"), 3)
		R.rod(st, Vector3(-.05, 1.755, .143), Vector3(.085, 1.755, .143), .005, .005, Color("1c1410"), 3)
		R.rod(st, Vector3(0, 1.95, .01), Vector3(0, 1.97, .01), .28, .26, Color("2c241d"), 13)
		R.rod(st, Vector3(0, 1.97, .01), Vector3(.02, 2.15, -.02), .13, .1, Color("2c241d"), 11)
		R.part(c, st)
		_crows.append(c)

func _build_station(n: Node3D) -> void:
	_train = Node3D.new()
	_train.visible = false
	n.add_child(_train)
	var warm := R.glow(Color("ffb468"), 1.6)
	for car in 5:
		for k in 5:
			for s in [-1, 1]:
				var st := R.begin()
				R.rod(st, Vector3(0, -.35, 0), Vector3(0, .35, 0), .5, .5, Color.WHITE, 4, .03)
				var m := R.part(_train, st, Vector3(s * 1.3, 2.2, -8.0 - car * 10.5 - k * 1.7), warm)
				m.rotation.y = PI * .5
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Les voyageurs : des têtes noires derrière les vitres, toutes tournées du même côté.
		var ps := R.begin()
		for k in 5:
			R.rod(ps, Vector3(.6, 1.75, -8.0 - car * 10.5 - k * 1.7), Vector3(.6, 2.2, -8.0 - car * 10.5 - k * 1.7), .24, .13, INK, 8)
			R.rod(ps, Vector3(.6, 2.2, -8.0 - car * 10.5 - k * 1.7), Vector3(.6, 2.44, -8.0 - car * 10.5 - k * 1.7), .11, .08, INK, 8)
		R.part(_train, ps)
	_beam = SpotLight3D.new()
	_beam.light_color = Color("ffe2b0")
	_beam.light_energy = 14.0
	_beam.spot_range = 70.0
	_beam.spot_angle = 22.0
	_beam.position = Vector3(0, 2.6, 0)
	_beam.rotation.y = PI
	_train.add_child(_beam)
	var eye := R.begin()
	R.rod(eye, Vector3(0, 2.6, .0), Vector3(0, 2.6, .1), .35, .35, Color.WHITE, 14)
	R.part(_train, eye, Vector3.ZERO, R.glow(Color("ffe2b0"), 6.0))

func _build_fair(n: Node3D) -> void:
	_carousel = Node3D.new()
	_carousel.position = Vector3(0, 0, 4)
	n.add_child(_carousel)
	var st := R.begin()
	var red := Color("6e1a1a")
	var cream := Color("b8a888")
	R.rod(st, Vector3(0, .02, 0), Vector3(0, .36, 0), 4.4, 4.3, Color("4a3426"), 28)
	R.rod(st, Vector3(0, .36, 0), Vector3(0, 3.7, 0), .7, .62, cream, 14)
	for k in 28:
		var a := TAU * k / 28.0
		var b := TAU * (k + 1) / 28.0
		var pa := Vector3(cos(a) * 4.5, 3.7, sin(a) * 4.5)
		var pb := Vector3(cos(b) * 4.5, 3.7, sin(b) * 4.5)
		var col := red if k % 2 else cream
		st.set_color(col)
		R._tri(st, pa, Vector3(0, 5.3, 0), pb)
		R._tri(st, pa, pb, pb + Vector3.DOWN * .5)
		R._tri(st, pa, pb + Vector3.DOWN * .5, pa + Vector3.DOWN * .5)
	R.part(_carousel, st)
	for k in 8:
		var a := TAU * k / 8.0
		var h := Node3D.new()
		h.position = Vector3(cos(a) * 3.2, 0, sin(a) * 3.2)
		h.rotation.y = -a
		_carousel.add_child(h)
		var s := R.begin()
		var coat: Color = [Color("a89c86"), Color("3a3230"), Color("7a5a44"), Color("8a8478")][k % 4]
		R.rod(s, Vector3(0, -1.0, 0), Vector3(0, 2.8, 0), .03, .03, Color("8a6a34"), 6)
		R.rod(s, Vector3(0, .05, -.45), Vector3(0, .1, .0), .22, .25, coat, 11, .85)
		R.rod(s, Vector3(0, .1, 0), Vector3(0, .12, .45), .25, .2, coat, 11, .85)
		R.rod(s, Vector3(0, .15, .4), Vector3(0, .62, .72), .17, .1, coat, 10, .7)
		R.rod(s, Vector3(0, .62, .68), Vector3(0, .42, 1.06), .115, .06, coat, 10, .8)
		for e in [-1, 1]:
			R.rod(s, Vector3(e * .05, .7, .7), Vector3(e * .07, .86, .7), .03, .006, coat, 5)
			R.rod(s, Vector3(e * .085, .6, .8), Vector3(e * .1, .6, .81), .022, .016, Color("0a0505"), 7)
		for e in 5:
			R.rod(s, Vector3(0, .3 + e * .1, .42 + e * .06), Vector3(0, .34 + e * .09, .24 + e * .06), .035, .01, Color("1c1614"), 5)
		for g in [[-.12, .4, .35], [.12, .45, .15], [-.12, -.4, -.3], [.12, -.45, -.12]]:
			var knee := Vector3(g[0], -.22, g[1] + g[2] * .6)
			R.rod(s, Vector3(g[0], .02, g[1]), knee, .085, .05, coat, 7)
			R.rod(s, knee, knee + Vector3(0, -.33, -g[2] * .5), .045, .035, coat, 7)
		R.rod(s, Vector3(0, .12, -.6), Vector3(0, -.4, -.85), .07, .01, Color("1c1614"), 6)
		R.rod(s, Vector3(0, .32, -.18), Vector3(0, .34, .2), .2, .18, red, 9, .4)
		R.part(h, s)
		_horses.append(h)

func _build_mine(n: Node3D) -> void:
	# Le filon ouvre les yeux.
	for i in 14:
		var a := .3 + i * .19
		for s in [-1, 1]:
			var st := R.begin()
			R.rod(st, Vector3.ZERO, Vector3(0, 0, .02), .045, .03, Color.WHITE, 8, .6)
			var m := R.part(n, st, Vector3(cos(a) * 4.55 + s * .1, 1.0 + 1.9 * absf(sin(i * 2.3)), -28.0 - sin(a) * 4.6), R.glow(Color("ff3a18"), 3.0))
			m.visible = false
			_eyes.append(m)

func _build_marsh(n: Node3D) -> void:
	for i in 6:
		var a := TAU * i / 6.0 + .25
		var d := 7.0 if i % 2 else 11.0
		var h := Node3D.new()
		h.position = Vector3(cos(a) * d + 1.0, 5.4, sin(a) * d)
		n.add_child(h)
		var st := R.begin()
		R.rod(st, Vector3.ZERO, Vector3(0, -2.4, 0), .02, .02, ROPE, 5)
		# Corps enveloppé dans son drap, sanglé ; les pieds à un mètre de l'eau.
		var sheet := [Color("7d7866"), Color("6a6454"), Color("585a4c")][i % 3] as Color
		R.rod(st, Vector3(0, -2.4, .02), Vector3(0, -2.68, .04), .07, .12, sheet, 10)
		R.rod(st, Vector3(0, -2.68, .04), Vector3(0, -3.05, 0), .12, .22, sheet, 10, .75)
		R.rod(st, Vector3(0, -3.05, 0), Vector3(0, -3.7, 0), .22, .17, sheet, 10, .75)
		R.rod(st, Vector3(0, -3.7, 0), Vector3(0, -4.4, .02), .17, .07, sheet, 10, .75)
		for k in 4:
			var y := -2.9 - k * .42
			R.rod(st, Vector3(0, y, 0), Vector3(0, y - .05, 0), .215 - k * .02, .215 - k * .02, ROPE, 10, .76)
		for k in 5:
			R.rod(st, Vector3(-.05 + k * .025, -4.38, 0), Vector3(-.09 + k * .045, -4.75 - .06 * (k % 2), .02), .018, .004, sheet, 4)
		R.part(h, st)
		_hung.append(h)

func _build_ferry(n: Node3D) -> void:
	for k in 4:
		var s := shade(n, false, true)
		s.position = Vector3(-1.7 + (k % 3) * 1.1, .02, .5 + (k / 3) * .8)
		s.rotation.y = PI
		s.visible = false
		_table.append(s)

# --- Vie ------------------------------------------------------------------------------------------------------

func place_at(p: Vector3) -> String:
	var best := ""
	var near := NEAR
	for k in roots:
		var d := Vector2(p.x - WORLD.ZONES[k][0].x, p.z - WORLD.ZONES[k][0].z).length()
		if d < near:
			near = d
			best = k
	return best

func reset() -> void:
	memory.clear()
	for s in _shades + _table + [_figure, _walker]:
		s.visible = false
	for c in _crows:
		c.position = c.get_meta("home")
	for e in _eyes:
		e.visible = false
	_chair.position = Vector3(-12, .08, 0)
	_train.visible = false
	lamp_gain = 1.0

func _process(dt: float) -> void:
	if hunt == null or hunt.player == null or hunt.lore.playing or hunt.ui.page != "play":
		return
	dt = minf(dt, 0.1)
	_t += dt
	var p: Vector3 = hunt.player.global_position
	var night: bool = hunt.air.night > 0.45
	if night != _was_night:
		_was_night = night
		if not night:
			reset()
	var now := place_at(p)
	if now != here:
		if roots.has(here):
			roots[here].visible = false
		here = now
		if now != "":
			roots[now].visible = true
	if here != "":
		var local: Vector3 = roots[here].global_transform.affine_inverse() * p
		if not memory.has(here):
			memory[here] = {"step": 0, "t": 0.0}
		var m: Dictionary = memory[here]
		m["t"] += dt
		match here:
			"Abbaye de Roc-Noir": _abbey(dt, local, p, m, night)
			"Sanatorium Sainte-Agathe": _asylum(dt, local, p, m, night)
			"Ferme des Aubrac": _farm(dt, local, p, m, night)
			"Halte de Saint-Gral": _station(dt, local, p, m, night)
			"Foire Barnave": _fair(dt, local, p, m, night)
			"Mine du Fer-Rouge": _mine(dt, local, p, m, night)
			"Marais des Pendus": _marsh(dt, local, p, m, night)
			"Maison du Passeur": _ferry(dt, local, p, m, night)
	_lamps(p, night)
	_forest(dt, p, night)

func _lamps(p: Vector3, night: bool) -> void:
	var list: Array = LAMPS.get(here, [])
	var on := night or here in ["Mine du Fer-Rouge", "Sanatorium Sainte-Agathe"]
	for i in lights.size():
		var l := lights[i]
		l.visible = i < list.size() and on
		if not l.visible:
			continue
		l.global_position = roots[here].global_transform * (list[i][0] as Vector3)
		l.light_color = list[i][1]
		l.omni_range = list[i][2]
		var wave := .82 + .12 * sin(_t * 11.0 + i * 3.0) + .06 * sin(_t * 27.0 + i)
		var gain := lamp_gain
		if here == "Mine du Fer-Rouge":
			gain = 0.0 if i < int(memory.get(here, {}).get("out", 0)) else 1.0
		l.light_energy = 2.4 * wave * gain

func _say(kind: String, at: Vector3, db := 0.0) -> void:
	hunt.dread.play_at(kind, at, db)

func _vanish(list: Array, k: float) -> void:
	for s in list:
		fade(s, k)

func _abbey(dt: float, l: Vector3, p: Vector3, m: Dictionary, night: bool) -> void:
	## Une messe pour les noyés. Les fidèles prient dos tourné ; à l'autel, ils se retournent tous ensemble.
	var root: Node3D = roots[here]
	if not night or m["step"] == 3:
		return
	match m["step"]:
		0:
			if absf(l.x) < 6.5 and l.z > 7.0 and l.z < 22.0:
				m["step"] = 1
				m["t"] = 0.0
				_vanish(_shades, 0.0)
				_say("choir", root.global_transform * Vector3(0, 2, -9), 2.0)
		1:
			if m["t"] > 11.0:
				m["t"] = 0.0
				_say("choir", root.global_transform * Vector3(0, 2, -9), 2.0)
			var close := l.z < -6.5
			for s in _shades:
				close = close or s.global_position.distance_to(p) < 1.9
			if close:
				m["step"] = 2
				m["t"] = 0.0
				_say("breath", p + Vector3.UP, 4.0)
		2:
			for s in _shades:
				_face(s, p, dt, 14.0)
				s.get_node("Tete").rotation = s.get_node("Tete").rotation.lerp(Vector3(-.2, 0, .5), dt * 6.0)
			if m["t"] > 1.1:
				_vanish(_shades, clampf((m["t"] - 1.1) * 1.6, 0.0, 1.0))
				lamp_gain = 0.0
			if m["t"] > 1.9:
				m["step"] = 3
				_say("bell", root.global_transform * Vector3(-10, 13, 8), 6.0)
				hunt.dread.sting()
				lamp_gain = .25

func _asylum(dt: float, l: Vector3, p: Vector3, m: Dictionary, night: bool) -> void:
	## Le fauteuil roule tout seul ; au bout du couloir, quelqu'un avance d'un pas à chaque battement de lampe.
	var inside := absf(l.x) < 16.8 and absf(l.z) < 5.9
	if not inside:
		return
	var gap := l.x - _chair.position.x
	if absf(l.z) < 1.2 and absf(gap) > 1.7 and absf(gap) < 13.0 and m["step"] < 4:
		if not m.has("roll"):
			m["roll"] = 0.0
			m["wait"] = 1.2
		m["wait"] -= dt
		if m["wait"] < 0.0:
			_chair.position.x += signf(gap) * dt * 1.15
			_chair.rotation.y = lerp_angle(_chair.rotation.y, PI * .5 * signf(gap), dt * 3.0)
			m["roll"] -= dt
			if m["roll"] <= 0.0:
				m["roll"] = 1.6
				_say("branch", _chair.global_position, 1.0)
	if not night or m["step"] >= 4 or absf(l.z) > 1.15:
		return
	var far := 15.6 if l.x < 4.0 else -15.6
	if m["step"] == 0:
		m["step"] = 1
		m["t"] = 0.0
		m["side"] = far
	if m["t"] > 3.2:
		# Noir d'un quart de seconde, puis elle est plus près.
		lamp_gain = 0.0
		if m["t"] > 3.5:
			m["t"] = 0.0
			lamp_gain = 1.0
			m["step"] += 1
			var k: float = [0.0, 0.0, .3, .58, .84][mini(m["step"], 4)]
			_figure.position = Vector3(lerpf(m["side"], l.x, k), .08, 0)
			fade(_figure, 0.0)
			_say("knock", _figure.global_position, 2.0)
			if m["step"] == 4:
				_figure.position.x = l.x + signf(m["side"] - l.x) * 1.5
				_face(_figure, p, 1.0, 99.0)
				hunt.dread.sting()
				_say("howlscream", _figure.global_position, 5.0)
				hunt.player.shake = maxf(hunt.player.shake, .5)
				get_tree().create_timer(.55, false).timeout.connect(func(): _figure.visible = false)
	_face(_figure, p, dt, 3.0)

func _farm(dt: float, _l: Vector3, p: Vector3, m: Dictionary, night: bool) -> void:
	## Huit épouvantails. Ils ne bougent que lorsqu'on ne les regarde pas. Au contact, ils frappent.
	if not night:
		return
	m["move"] = float(m.get("move", 0.0)) - dt
	for c in _crows:
		var d: Vector3 = p - c.global_position
		d.y = 0
		var len := d.length()
		if len > 34.0 or seen(c.global_position + Vector3.UP * 1.6):
			continue
		_face(c, p, dt, 9.0)
		if len > 1.5:
			var step: Vector3 = d.normalized() * minf(dt * 2.1, len - 1.4)
			c.global_position += step
			if m["move"] <= 0.0:
				m["move"] = _rng.randf_range(1.6, 3.4)
				_say("straw", c.global_position + Vector3.UP, -1.0)
		elif m["t"] > 6.0:
			m["t"] = 0.0
			c.position = c.get_meta("home")
			hunt.dread.sting()
			_say("howlscream", p, 2.0)
			hunt.hurt(14.0, "Des mains de paille se referment sur toi.")

func _station(dt: float, l: Vector3, p: Vector3, m: Dictionary, night: bool) -> void:
	## L'express du 12 novembre passe encore, chaque nuit, à travers l'épave et tout ce qui se tient sur la voie.
	if not night or m["step"] == 3:
		return
	match m["step"]:
		0:
			if Vector2(l.x, l.z).length() < 26.0 and m["t"] > 4.0:
				m["step"] = 1
				m["t"] = 0.0
				_say("train", p + Vector3(0, 2, -14), 4.0)
				hunt.ui.toast("Les rails vibrent.")
		1:
			hunt.player.shake = maxf(hunt.player.shake, .05 + .03 * m["t"])
			lamp_gain = .35 + .65 * _rng.randf()
			if m["t"] > 4.2:
				m["step"] = 2
				m["t"] = 0.0
				_train.position = Vector3(0, 0, -105)
				_train.visible = true
		2:
			_train.position.z += dt * 27.0
			var z := _train.position.z
			hunt.player.shake = maxf(hunt.player.shake, clampf(.5 - absf(z - l.z) * .012, 0.0, .5))
			if absf(l.x) < 1.7 and l.z < z + 1.0 and l.z > z - 55.0 and not m.has("hit"):
				m["hit"] = true
				hunt.hurt(35.0, "Le train te traverse. Tous les voyageurs te regardent.")
				hunt.dread.sting()
			if z > 170.0:
				_train.visible = false
				m["step"] = 3
				lamp_gain = 1.0

func _fair(dt: float, l: Vector3, p: Vector3, m: Dictionary, night: bool) -> void:
	## Le manège se réveille quand on entre, et s'arrête net quand on le touche. Les chevaux regardent.
	var d := Vector2(l.x, l.z - 4.0).length()
	var want := 0.0
	if night and m["step"] < 2:
		want = .75 if d < 24.0 else 0.0
		if d < 24.0 and m["step"] == 0:
			m["step"] = 1
			m["t"] = 99.0
		if m["step"] == 1 and m["t"] > 14.0 and d < 26.0:
			m["t"] = 0.0
			_say("musicbox", _carousel.global_position + Vector3.UP * 3.0, 3.0)
		if d < 5.4 and m["step"] == 1:
			m["step"] = 2
			m["t"] = 0.0
			_spin = 0.0
			lamp_gain = 0.0
			_say("knock", _carousel.global_position, 5.0)
			hunt.dread.play_far("breath", p + Vector3(0, 1, 1.4))
	if m["step"] == 2 and m["t"] > 2.4:
		m["step"] = 3
		lamp_gain = 1.0
		hunt.dread.sting()
	_spin = move_toward(_spin, want, dt * .25)
	_carousel.rotation.y += _spin * dt
	for i in _horses.size():
		var h := _horses[i]
		h.position.y = 1.35 + .28 * sin(_carousel.rotation.y * 3.0 + i * 1.7)
		if m["step"] >= 3:
			_face(h, p, dt, 6.0)
		else:
			h.rotation.y = -TAU * i / 8.0 + PI

func _mine(dt: float, l: Vector3, p: Vector3, m: Dictionary, _night: bool) -> void:
	## Les lampes s'éteignent derrière soi. Au fond, le filon bat, puis il ouvre les yeux.
	var deep := -l.z if absf(l.x) < 5.2 else 0.0
	var out := 0
	if deep > 11.0: out = 1
	if deep > 21.0: out = 2
	if out > int(m.get("out", 0)):
		m["out"] = out
		_say("knock", p + roots[here].global_transform.basis * Vector3(0, 1, 6), 3.0)
	elif deep < 2.0:
		m["out"] = 0
		m["deep"] = 0.0
	if deep > 23.0:
		m["deep"] = float(m.get("deep", 0.0)) + dt
		m["beat"] = float(m.get("beat", 0.0)) - dt
		if m["beat"] <= 0.0:
			m["beat"] = maxf(.45, 1.5 - m["deep"] * .07)
			_say("heart", roots[here].global_transform * Vector3(0, 1.5, -32), 8.0)
			hunt.dread.pulse = 1.0
		var open := int(clampf((m["deep"] - 5.0) * 2.4, 0.0, _eyes.size()))
		for i in _eyes.size():
			_eyes[i].visible = i < open and fmod(_t + i * .7, 4.1) > .16
		if m["deep"] > 14.0 and _t > float(m.get("bite", 0.0)):
			m["bite"] = _t + 1.6
			hunt.hurt(9.0, "Le fer rouge boit ton sang. Sors d'ici.")
	else:
		for e in _eyes:
			e.visible = false

func _marsh(dt: float, _l: Vector3, p: Vector3, m: Dictionary, night: bool) -> void:
	## Les pendus se balancent sans vent. Dès qu'on détourne le regard, ils se tournent vers vous.
	for i in _hung.size():
		var h := _hung[i]
		h.rotation.x = .05 * sin(_t * .9 + i * 1.3)
		h.rotation.z = .04 * sin(_t * .7 + i * 2.1)
		if night and not seen(h.global_position + Vector3.DOWN * 3.0):
			_face(h, p, dt, 1.5)
	m["rope"] = float(m.get("rope", 3.0)) - dt
	if m["rope"] <= 0.0:
		m["rope"] = _rng.randf_range(3.0, 7.0)
		_say("branch", _hung[_rng.randi() % _hung.size()].global_position, -1.0)
	if night and m["step"] == 0:
		for h in _hung:
			var q: Vector3 = h.global_position
			if Vector2(q.x - p.x, q.z - p.z).length() < 2.6:
				m["step"] = 1
				m["fall"] = h
				m["t"] = 0.0
				hunt.dread.sting()
	elif m["step"] == 1:
		var h: Node3D = m["fall"]
		h.position.y = maxf(3.75, 5.4 - 4.9 * m["t"] * m["t"])
		if h.position.y <= 3.76:
			m["step"] = 2
			_say("splash", h.global_position + Vector3.DOWN * 4.0, 4.0)
			hunt.player.shake = maxf(hunt.player.shake, .25)
			hunt.ui.toast("La corde a lâché.")

func _ferry(_dt: float, l: Vector3, p: Vector3, m: Dictionary, night: bool) -> void:
	## Chez toi. Par la fenêtre, quatre ombres attendent autour de la table. La cinquième chaise est vide.
	var d := Vector2(l.x, l.z).length()
	if not night:
		return
	if m["step"] == 0 and d < 26.0:
		m["step"] = 1
		_vanish(_table, 0.0)
		_say("hum", roots[here].global_transform * Vector3(0, 1.2, 0), 1.0)
	elif m["step"] == 1 and d < 3.7:
		m["step"] = 2
		m["t"] = 0.0
		_say("breath", p + Vector3.UP, 0.0)
	elif m["step"] == 2:
		_vanish(_table, clampf(m["t"] * 1.4, 0.0, 1.0))
		if m["t"] > 1.0:
			m["step"] = 3

func _forest(dt: float, p: Vector3, night: bool) -> void:
	## Dans les bois, la nuit, quelqu'un se tient parfois entre deux troncs. Il n'attend pas qu'on arrive.
	if _walker.visible:
		var eye := _walker.global_position + Vector3.UP * 1.4
		var d := _walker.global_position.distance_to(p)
		if seen(eye):
			_walk_seen += dt
		if _walk_seen > 1.6 or d < 11.0 or d > 45.0 or not night:
			_walk_seen += dt
			fade(_walker, clampf((_walk_seen - 1.6) * 1.8, 0.0, 1.0) if _walk_seen > 1.6 else 0.0)
			if d < 11.0:
				_walk_seen = maxf(_walk_seen, 1.6)
			if not night or d > 45.0:
				_walker.visible = false
			if not _walker.visible and night:
				hunt.dread.play_far("breath", p + Vector3(_rng.randf_range(-1, 1), 1.2, _rng.randf_range(-1, 1)).normalized() * 1.6)
		return
	if not night or here != "" or hunt.village.inside(p) >= 0 or Vector2(p.x, p.z).length() < 48.0 or WORLD.in_town(p, 8.0):
		return
	_walk_next -= dt
	if _walk_next > 0.0:
		return
	_walk_next = _rng.randf_range(55.0, 120.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var f := -cam.global_transform.basis.z
	var a := atan2(f.x, f.z) + (1.0 if _rng.randf() < .5 else -1.0) * _rng.randf_range(.9, 1.5)
	var q := p + Vector3(sin(a), 0, cos(a)) * _rng.randf_range(19.0, 27.0)
	q.y = 0.0
	if maxf(absf(q.x), absf(q.z)) > WORLD.WIDE_EDGE - 4.0 or WORLD.in_river(q, 1.0):
		return
	_walk_seen = 0.0
	_walker.global_position = q
	fade(_walker, 0.0)
	_face(_walker, p, 1.0, 99.0)
