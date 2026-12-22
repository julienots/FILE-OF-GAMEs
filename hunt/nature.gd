extends MultiMeshInstance3D
## Herbe vivante du monde sauvage (Claude Inter, v9) : touffes qui ondulent au vent autour de la créature.
## Un seul appel de dessin : la grille suit la caméra par pas de 2 m ; le shader place chaque touffe
## d'après sa position dans le monde et la couche (hauteur nulle) sur les allées, dans le bourg, la ville,
## la rivière, le lac et les lieux dégagés. Plus haute et dorée dans les prairies du nord.

const WORLD = preload("res://world.gd")
const SIDE := 44
const SPACING := 0.8
const SNAP := 2.0

var follow: Node3D

func _ready() -> void:
	name = "Herbe"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _tuft()
	mm.instance_count = SIDE * SIDE
	var half := SIDE * SPACING * 0.5
	for i in SIDE:
		for j in SIDE:
			mm.set_instance_transform(i * SIDE + j, Transform3D(Basis.IDENTITY, Vector3(i * SPACING - half, 0, j * SPACING - half)))
	multimesh = mm
	var sh := Shader.new()
	sh.code = _code()
	var m := ShaderMaterial.new()
	m.shader = sh
	var holes := PackedVector4Array()
	for k in WORLD.ZONES:
		var z: Array = WORLD.ZONES[k]
		holes.append(Vector4(z[0].x, z[0].z, z[1] - 1.0, 0))
	holes.append(Vector4(WORLD.LAKE.x, WORLD.LAKE.z, 10.5, 0))
	holes.append(Vector4(WORLD.LAIR.x, WORLD.LAIR.z, 8.0, 0))
	m.set_shader_parameter("holes", holes)
	material_override = m

func _process(_dt: float) -> void:
	if follow:
		var p := follow.global_position
		global_position = Vector3(snappedf(p.x, SNAP), 0, snappedf(p.z, SNAP))

func _tuft() -> ArrayMesh:
	## Huit brins fins et courbés, sombres au pied, plus clairs à la pointe (alpha = hauteur relative).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 8:
		var a := TAU * k / 8.0 + 0.4 + 0.3 * (k % 2)
		var root := Vector3(cos(a), 0, sin(a)) * (0.05 + 0.06 * (k % 3))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.022
		var bend := Vector3(cos(a), 0, sin(a)) * (0.08 + 0.03 * k)
		var hgt := 0.22 + 0.07 * (k % 4)
		var mid := root + bend * 0.4 + Vector3.UP * hgt * 0.55
		var top := root + bend + Vector3.UP * hgt
		st.set_normal(Vector3.UP)
		st.set_color(Color(0.12, 0.17, 0.09, 0.0))
		st.add_vertex(root - side)
		st.add_vertex(root + side)
		st.set_color(Color(0.2, 0.27, 0.13, 0.55))
		st.add_vertex(mid + side * 0.6)
		st.set_color(Color(0.12, 0.17, 0.09, 0.0))
		st.add_vertex(root - side)
		st.set_color(Color(0.2, 0.27, 0.13, 0.55))
		st.add_vertex(mid + side * 0.6)
		st.add_vertex(mid - side * 0.6)
		st.add_vertex(mid - side * 0.6)
		st.add_vertex(mid + side * 0.6)
		st.set_color(Color(0.26, 0.33, 0.14, 1.0))
		st.add_vertex(top)
	return st.commit()

static func _code() -> String:
	return """shader_type spatial;
render_mode cull_disabled;
uniform vec4 holes[24];
varying float tip;
varying vec3 tint;
float h21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float river_x(float z){return -165.0+16.0*sin(z/37.0)+7.0*sin(z/13.0+1.0);}
void vertex(){
	vec3 base=(MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
	vec2 wp=base.xz;
	float r=h21(floor(wp*1.05));
	vec2 jit=vec2(h21(wp+3.1),h21(wp+7.7))-0.5;
	wp+=jit*0.9;
	float keep=1.0;
	if(min(abs(wp.x),abs(wp.y))<4.6) keep=0.0;
	if(abs(wp.x)<60.0&&abs(wp.y)<62.0) keep=0.0;
	if(abs(wp.x-178.0)<69.0&&abs(wp.y)<69.0) keep=0.0;
	if(abs(wp.x-river_x(wp.y))<6.0) keep=0.0;
	for(int i=0;i<24;i++){if(holes[i].z>0.0&&distance(wp,holes[i].xy)<holes[i].z) keep=0.0;}
	if(r<0.08) keep=0.0;
	float meadow=smoothstep(-125.0,-150.0,wp.y);
	float tall=(0.6+r*0.8)*(1.0+meadow*1.1)*keep;
	vec3 v=VERTEX;
	v.y*=tall;
	float sway=sin(TIME*1.7+wp.x*0.35+wp.y*0.21)*0.12+sin(TIME*3.1+wp.x)*0.04;
	v.xz+=vec2(sway,sway*0.6)*COLOR.a*tall;
	v.xz+=jit*0.9;
	VERTEX=v;
	tip=COLOR.a;
	float dry=h21(floor(wp*0.21));
	tint=mix(COLOR.rgb,vec3(0.34,0.3,0.12),dry*0.45*COLOR.a);
	tint=mix(tint,vec3(0.48,0.42,0.2),meadow*COLOR.a*0.85)*(0.75+r*0.4);
}
void fragment(){
	ALBEDO=tint;
	ROUGHNESS=0.9;
	SPECULAR=0.1;
}"""
