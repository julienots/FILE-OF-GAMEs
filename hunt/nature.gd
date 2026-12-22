extends MultiMeshInstance3D
## Herbe vivante du monde sauvage (Claude Inter, v9) : touffes qui ondulent au vent autour de la créature.
## Touffes photographiées (kit/flora, atlas des feuilles) : rase en forêt, haute et sèche dans les prairies du nord.
## Un seul appel de dessin : la grille suit la caméra par pas de 2 m ; le shader place chaque touffe
## d'après sa position dans le monde et la couche (hauteur nulle) sur les allées, dans le bourg, la ville,
## la rivière, le lac et les lieux dégagés. Elle se couche sous les pas de la créature.
## Transmet aussi à la végétation (world/Flore) la qualité choisie et la position de la créature.

const WORLD = preload("res://world.gd")
const FLORA = preload("res://kit/flora/flora.gd")
const SIDE := 48
const SPACING := 0.74
const SNAP := 2.0

var follow: Node3D
var field: Node3D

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
	holes.append(Vector4(WORLD.MINE_ROOM.x, WORLD.MINE_ROOM.z, 8.5, 0))
	m.set_shader_parameter("holes", holes)
	m.set_shader_parameter("atlas", load("res://kit/flora/leaf_col.png"))
	var rects := PackedVector4Array()
	for n in ["herbe_rase", "herbe_haute", "herbe_seche"]:
		var r: Array = FLORA.under()["tuiles"][n]
		rects.append(Vector4(r[0], r[1], r[2], r[3]))
	m.set_shader_parameter("rects", rects)
	material_override = m

func _process(_dt: float) -> void:
	if follow:
		var p := follow.global_position
		global_position = Vector3(snappedf(p.x, SNAP), 0, snappedf(p.z, SNAP))
		# Au coeur du bourg et de la ville, toute la grille serait couchée : on ne la dessine pas.
		var bare: bool = (absf(p.x) < 40.0 and absf(p.z) < 42.0) or WORLD.in_town(p, 0.0)
		multimesh.visible_instance_count = 0 if bare else -1
		material_override.set_shader_parameter("walker", p)
		FLORA.step(p)
	if field == null and get_parent() and get_parent().get("world") is Node:
		field = get_parent().world.get_node_or_null("Flore")
	if field and get_parent().get("air") is Node:
		field.quality = get_parent().air.quality

func _tuft() -> ArrayMesh:
	## Trois images croisées et penchées (alpha de couleur = hauteur relative).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := PI * k / 3.0 + 0.3
		var side := Vector3(cos(a), 0, sin(a)) * 0.5
		var out := Vector3(-sin(a), 0, cos(a))
		var foot := out * (0.09 * (k - 1))
		var tilt := out * (0.16 if k % 2 == 0 else -0.16) + Vector3.UP
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
			st.set_normal((side * (c.x - 0.5) * 0.8 + out * 0.2 + Vector3.UP).normalized())
			st.set_uv(Vector2(c.x, 1.0 - c.y))
			st.set_color(Color(1, 1, 1, c.y))
			st.add_vertex(foot + side * (c.x * 2.0 - 1.0) + tilt * c.y)
	return st.commit()

static func _code() -> String:
	return """shader_type spatial;
render_mode cull_disabled;
uniform vec4 holes[24];
uniform vec4 rects[3];
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec3 walker = vec3(0.0, -99.0, 0.0);
global uniform float wind;
global uniform float wet;
varying float tip;
varying vec3 at;
varying flat vec3 tint;
varying flat float seen;
varying flat float cut;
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
	float meadow=smoothstep(-125.0,-150.0,wp.y);
	float deep=smoothstep(125.0,150.0,wp.y);
	// Plaques : l'herbe se serre par endroits et laisse la terre et les feuilles ailleurs.
	float patch=sin(wp.x*0.31+sin(wp.y*0.23)*2.0)*0.5+sin(wp.y*0.37+wp.x*0.11)*0.5;
	if(r<mix(0.18+0.34*deep-0.25*patch,0.04,meadow)) keep=0.0;
	float k=h21(floor(wp*0.93)+11.0);
	int id=meadow>k?(k<0.55?2:1):(k<0.86?0:1);
	vec4 rc=rects[id];
	vec2 size=id==0?vec2(1.15,0.36):(id==1?vec2(1.15,0.56):vec2(1.35,0.85));
	cut=id==0?0.6:0.5;
	float d=distance(wp,CAMERA_POSITION_WORLD.xz);
	seen=1.0-smoothstep(13.0,17.0,d);
	size*=keep*(0.75+0.55*r)*mix(0.6,1.0,seen);
	UV=mix(rc.xy,rc.zw,UV);
	float a=r*6.2832;
	vec3 v=VERTEX*vec3(size.x,size.y,size.x);
	v.xz=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*v.xz;
	tip=COLOR.a;
	float gust=wind*(0.7+0.6*sin(dot(wp,vec2(0.83,0.55))*0.35-TIME*1.6));
	float sway=gust*(0.22+0.12*sin(TIME*3.1+wp.x*2.0+r*6.0));
	v.xz+=vec2(0.83,0.55)*sway*tip*size.y;
	vec2 away=wp-walker.xz;
	float near=(1.0-smoothstep(0.2,1.0,length(away)))*step(abs(walker.y),2.0);
	v.xz+=normalize(away+vec2(0.001))*near*v.y*0.9;
	v.y*=1.0-0.75*near;
	v.xz+=jit*0.9;
	VERTEX=v;
	at=(MODEL_MATRIX*vec4(v,1.0)).xyz;
	float dry=h21(floor(wp*0.21));
	tint=mix(vec3(1.05,1.0,0.95),vec3(1.25,1.1,0.85),dry*0.55)*(0.75+r*0.4)*mix(vec3(1.0),vec3(0.72,0.72,0.86),meadow);
}
void fragment(){
	float grain=fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(0.06711056,0.00583715))));
	if(grain>=seen+0.001) discard;
	vec4 t=texture(atlas,UV,-0.8);
	// Le pied des brins se perd dans le sol : ni ligne droite, ni étoile.
	vec2 g=at.xz*17.0; vec2 gi=floor(g); vec2 gf=fract(g);
	float rag=mix(mix(h21(gi),h21(gi+vec2(1,0)),gf.x),mix(h21(gi+vec2(0,1)),h21(gi+vec2(1,1)),gf.x),gf.y);
	t.a*=smoothstep(-0.02,0.12,at.y-0.13*rag);
	if(t.a<cut) discard;
	// Le pied prend la couleur du sol : la touffe en sort au lieu d'être posée dessus.
	ALBEDO=mix(vec3(0.12,0.10,0.052),t.rgb*tint,smoothstep(0.0,0.45,tip))*mix(0.65,1.0,tip)*(1.0-0.25*wet);
	BACKLIGHT=ALBEDO*0.5;
	ROUGHNESS=mix(0.85,0.45,wet);
	SPECULAR=0.2;
	NORMAL=FRONT_FACING?NORMAL:-NORMAL;
}"""
