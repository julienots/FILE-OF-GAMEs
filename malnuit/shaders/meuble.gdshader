shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/coupe.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float cible = 0.0;    // 1 : objet que la Malnuit peut prendre
uniform float secousse = 0.0;
varying vec3 gv;
varying vec3 wp;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	gv=(VIEW_MATRIX*vec4(spectre.xyz,1.)).xyz;
	if(secousse>0.0) VERTEX.xz+=secousse*0.02*vec2(sin(TIME*61.0),cos(TIME*53.0))*smoothstep(0.0,0.4,VERTEX.y+0.1);
}
void fragment(){
	if(tranche(wp,CAMERA_POSITION_WORLD)||hors_tranche(wp,CAMERA_POSITION_WORLD)>.5) discard;
	float k=coupe(VERTEX,gv,spectre.w*0.8);
	if(spectre.w>.01) k=max(k,1.-smoothstep(.75,1.35,-VERTEX.z));
	if(k>0.0&&coupe_bruit(FRAGCOORD.xy)<k) discard;
	vec3 orm=texture(orm_tex,UV).rgb;
	ALBEDO=texture(albedo_tex,UV).rgb;
	NORMAL_MAP=texture(normal_tex,UV).xyz;
	AO=orm.r; AO_LIGHT_AFFECT=.35;
	ROUGHNESS=orm.g; METALLIC=orm.b;
	float f=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),2.2);
	EMISSION=vec3(.42,.62,.85)*cible*(f*1.3+.05)*(.75+.25*sin(TIME*4.0));
}
