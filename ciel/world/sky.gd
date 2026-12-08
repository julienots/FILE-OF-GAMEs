extends Node3D
## Le plafond du quartier.
## Dessous (vu du sol) : un vrai ciel, calculé d'après la direction du regard comme un ciel à l'infini,
## avec brume et soleil bas de fin d'été. Les murs de fond du décor utilisent le même calcul :
## depuis le quartier, rien ne trahit la surface… sauf les anomalies choisies.
## Dessus (vu des coulisses) : panneaux, poutres, câbles, lumière qui filtre par les joints.
## Le dessous est une face simple : d'en haut, on voit à travers, ce qui fait la « fente ».
const Kit = preload("res://ciel/world/kit.gd")

const HEIGHT := 30.0
const X0 := -128.0
const X1 := 118.0
const Z0 := -72.0
const Z1 := 78.0
const SLIT := Rect2(12.0, 10.6, 3.2, 1.0)   # x, z, largeur, profondeur : au-dessus de la table du gâteau

var sky_mat := ShaderMaterial.new()
var dim := 1.0:
	set(v):
		dim = v
		sky_mat.set_shader_parameter("dim", v)
var painted_cloud: MeshInstance3D
var bird_shadow: MeshInstance3D

const SKY := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;
uniform vec3 horizon : source_color = vec3(0.96, 0.89, 0.82);
uniform vec3 zenith : source_color = vec3(0.62, 0.77, 0.87);
uniform vec3 sun_dir = vec3(-0.8, 0.25, 0.4);
uniform vec3 sun_col : source_color = vec3(1.0, 0.86, 0.66);
uniform float dim = 1.0;
varying vec3 wpos;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float a = 0.5; float s = 0.0; for (int i = 0; i < 4; i++) { s += a * n2(p); p *= 2.03; a *= 0.5; } return s; }
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 d = normalize(wpos - CAMERA_POSITION_WORLD);
	float e = max(d.y, 0.0);
	vec3 c = mix(horizon, zenith, pow(e, 0.55));
	vec2 uv = d.xz / max(d.y, 0.07);
	float cl = smoothstep(0.56, 0.78, fbm(uv * 0.55 + vec2(TIME * 0.004, 0.0)));
	cl *= smoothstep(0.03, 0.3, d.y);
	c = mix(c, vec3(1.0, 0.985, 0.96), cl * 0.8);
	float s = max(dot(d, normalize(sun_dir)), 0.0);
	c += sun_col * (pow(s, 900.0) * 1.2 + pow(s, 10.0) * 0.18);
	ALBEDO = c * dim;
}
"""

func build(kit: Kit, low: bool) -> void:
	var sh := Shader.new()
	sh.code = SKY
	sky_mat.shader = sh
	# Dessous du plafond : une seule face tournée vers le bas.
	_face(Vector3((X0 + X1) * 0.5, HEIGHT, (Z0 + Z1) * 0.5), Vector2(X1 - X0, Z1 - Z0), Basis(Vector3.RIGHT, PI * 0.5))
	# Murs de fond : faces tournées vers l'intérieur.
	var mid_y := HEIGHT * 0.5
	_face(Vector3((X0 + X1) * 0.5, mid_y, Z0), Vector2(X1 - X0, HEIGHT + 2), Basis.IDENTITY)
	_face(Vector3((X0 + X1) * 0.5, mid_y, Z1), Vector2(X1 - X0, HEIGHT + 2), Basis(Vector3.UP, PI))
	_face(Vector3(X0, mid_y, (Z0 + Z1) * 0.5), Vector2(Z1 - Z0, HEIGHT + 2), Basis(Vector3.UP, PI * 0.5))
	_face(Vector3(X1, mid_y, (Z0 + Z1) * 0.5), Vector2(Z1 - Z0, HEIGHT + 2), Basis(Vector3.UP, -PI * 0.5))
	_painted_hills(kit)
	_backstage(kit, low)
	_cloud_and_shadow()

func _face(center: Vector3, size: Vector2, b: Basis) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = sky_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_transform = Transform3D(b, center)

## Collines peintes sur des panneaux plats, comme au théâtre.
func _painted_hills(kit: Kit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1973
	var cols := [Color("8fa58a"), Color("a3b59a"), Color("b8c4ad")]
	for side in 4:
		var n := 9
		for i in n:
			var t := (i + 0.5) / n
			var hgt := rng.randf_range(6.0, 13.0)
			var w := rng.randf_range(34.0, 52.0)
			var c: Color = cols[i % 3]
			match side:
				0: kit.roof(Vector3(lerpf(X0, X1, t), hgt * 0.5, Z0 + 3.0 + i % 2), Vector3(w, hgt, 0.4), c)
				1: kit.roof(Vector3(lerpf(X0, X1, t), hgt * 0.5, Z1 - 3.0 - i % 2), Vector3(w, hgt, 0.4), c)
				2: kit.roof(Vector3(X0 + 3.0 + i % 2, hgt * 0.5, lerpf(Z0, Z1, t)), Vector3(w, hgt, 0.4), c, PI * 0.5)
				3: kit.roof(Vector3(X1 - 3.0 - i % 2, hgt * 0.5, lerpf(Z0, Z1, t)), Vector3(w, hgt, 0.4), c, PI * 0.5)

## Les coulisses au-dessus du ciel, autour de la zone accessible (passerelle).
func _backstage(kit: Kit, low: bool) -> void:
	var panel := Color("8b8d8f")
	var seam_mat := Kit.mat(Color("ffe6b8"), true, 1.0)
	# panneaux de 6 m, joints de 8 cm qui laissent filtrer la lumière du « jour » d'en dessous
	var x := -36.0
	while x < 48.0:
		var z := -24.0
		while z < 42.0:
			var r := Rect2(x, z, 6.0, 6.0)
			if not r.intersects(SLIT.grow(0.01)):
				kit.deco(Vector3(x + 3.0, HEIGHT + 0.06, z + 3.0), Vector3(5.92, 0.1, 5.92), panel.darkened(0.04 * (int(x + z) % 3)))
			else:
				_panel_with_slit(kit, r, panel)
			z += 6.0
		x += 6.0
	# lumière des joints : une grille de fines bandes lumineuses
	var seams := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var gx := -36.0
	while gx <= 48.0:
		_strip(im, Vector3(gx, HEIGHT + 0.012, -24.0), Vector3(gx, HEIGHT + 0.012, 42.0), 0.07)
		gx += 6.0
	var gz := -24.0
	while gz <= 42.0:
		_strip(im, Vector3(-36.0, HEIGHT + 0.012, gz), Vector3(48.0, HEIGHT + 0.012, gz), 0.07)
		gz += 6.0
	im.surface_end()
	seams.mesh = im
	seams.material_override = seam_mat
	add_child(seams)
	# poutres et câbles
	var steel := Color("5a5f66")
	for i in 8:
		var bx := -30.0 + i * 10.0
		kit.deco(Vector3(bx, HEIGHT + 0.5, 9.0), Vector3(0.3, 0.8, 66.0), steel)
		kit.deco(Vector3(bx, HEIGHT + 2.6, 9.0), Vector3(0.3, 0.3, 66.0), steel.darkened(0.2))
	for i in 6:
		var bz := -20.0 + i * 12.0
		kit.deco(Vector3(6.0, HEIGHT + 3.2, bz), Vector3(84.0, 0.4, 0.4), steel.darkened(0.25))
	for i in 5:
		var cz := -2.0 + i * 0.35
		kit.deco(Vector3(6.0, HEIGHT + 0.25, cz + 20.0), Vector3(70.0, 0.06, 0.06), Color("2b2b2b"))
	# toit réel des coulisses, sombre
	kit.deco(Vector3(6.0, HEIGHT + 4.6, 9.0), Vector3(90.0, 0.2, 72.0), Color("1d1f22"))
	if not low:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(8.0, HEIGHT + 2.4, 18.0)
		lamp.light_color = Color("ffd9a0")
		lamp.light_energy = 1.4
		lamp.omni_range = 18.0
		add_child(lamp)

func _panel_with_slit(kit: Kit, r: Rect2, panel: Color) -> void:
	# découpe : quatre morceaux autour de la fente
	var s := SLIT
	var y := HEIGHT + 0.06
	var parts := [Rect2(r.position.x, r.position.y, r.size.x, s.position.y - r.position.y),
		Rect2(r.position.x, s.end.y, r.size.x, r.end.y - s.end.y),
		Rect2(r.position.x, s.position.y, s.position.x - r.position.x, s.size.y),
		Rect2(s.end.x, s.position.y, r.end.x - s.end.x, s.size.y)]
	for p in parts:
		if p.size.x > 0.05 and p.size.y > 0.05:
			kit.deco(Vector3(p.get_center().x, y, p.get_center().y), Vector3(p.size.x - 0.04, 0.1, p.size.y - 0.04), panel)
	# lèvres de la fente, et la lumière qui monte
	var glow := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(s.size.x + 0.1, 0.02, 0.06)
	glow.mesh = b
	glow.material_override = Kit.mat(Color("fff1d6"), true)
	add_child(glow)
	glow.position = Vector3(s.get_center().x, y + 0.06, s.position.y - 0.03)
	var glow2 := glow.duplicate()
	add_child(glow2)
	glow2.position = Vector3(s.get_center().x, y + 0.06, s.end.y + 0.03)

func _strip(im: ImmediateMesh, a: Vector3, b: Vector3, w: float) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3.UP).normalized() * w * 0.5
	for v in [a - side, b - side, b + side, a - side, b + side, a + side]:
		im.surface_set_normal(Vector3.UP)
		im.surface_add_vertex(v)

## Un nuage peint sur la surface, au-dessus de l'immeuble, et l'ombre d'oiseau qui le traverse.
func _cloud_and_shadow() -> void:
	painted_cloud = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(28, 13)
	painted_cloud.mesh = q
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_back, blend_mix;
uniform float dim = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p * vec2(1.0, 1.35)) + (n2(UV * 6.0) - 0.5) * 0.35 + (n2(UV * 13.0) - 0.5) * 0.12;
	float a = smoothstep(0.95, 0.55, r);
	ALBEDO = vec3(1.0, 0.985, 0.965) * dim;
	ALPHA = a * 0.92;
}
"""
	m.shader = sh
	painted_cloud.material_override = m
	painted_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(painted_cloud)
	painted_cloud.global_transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(14.0, HEIGHT - 0.05, -64.0))
	bird_shadow = MeshInstance3D.new()
	var bq := QuadMesh.new()
	bq.size = Vector2(2.6, 1.1)
	bird_shadow.mesh = bq
	var bm := ShaderMaterial.new()
	var bsh := Shader.new()
	bsh.code = """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_back, blend_mix;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float body = smoothstep(0.32, 0.18, length(p * vec2(2.4, 1.4)));
	float wing = smoothstep(0.16, 0.02, abs(p.y + 0.35 * abs(p.x) - 0.08)) * step(abs(p.x), 0.98);
	ALBEDO = vec3(0.32, 0.33, 0.37);
	ALPHA = max(body, wing) * 0.55;
}
"""
	bm.shader = bsh
	bird_shadow.material_override = bm
	bird_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bird_shadow.visible = false
	add_child(bird_shadow)
	bird_shadow.global_transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(14.0, HEIGHT - 0.1, -64.0))
