shader_type spatial;
#include "res://shaders/coupe.gdshaderinc"
// Tout le bâti : une matière, 32 textures. UV en carreaux, UV2.x couche, COLOR teinte + occlusion.
uniform sampler2DArray couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap, repeat_enable;
uniform vec3 mean[32];
uniform float hold[32];
uniform float dehors = 0.0;
global uniform float wet;
varying flat float layer;
varying vec3 base;
varying vec3 wp;
varying float up;
varying vec3 gv;
float h3(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x);vec3 f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),
mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}
void vertex(){
	int id=int(UV2.x+.5);
	layer=float(id);
	base=mix(mean[id],pow(COLOR.rgb,vec3(2.2)),hold[id])/max(mean[id],vec3(.004));
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	up=normalize(mat3(MODEL_MATRIX)*NORMAL).y;
	gv=(VIEW_MATRIX*vec4(spectre.xyz,1.)).xyz;
}
void fragment(){
	if(tranche(wp,CAMERA_POSITION_WORLD)) discard;
	float k=tranche_d.w>.5?0.:coupe(VERTEX,gv,spectre.w);
	if(k>0.0&&coupe_bruit(FRAGCOORD.xy)<k) discard;
	vec3 a=texture(couleur,vec3(UV,layer)).rgb;
	vec3 nr=texture(relief,vec3(UV,layer)).rgb;
	vec3 c=a*base;
	float big=n3(wp*.55);
	c*=.7+.5*big;
	float rough=nr.b;
	if(dehors>.5){
		float foot=(1.-smoothstep(.0,.6+.6*big,wp.y))*(1.-smoothstep(.3,.9,abs(up)));
		c=mix(c,vec3(.04,.03,.02),foot*.65);
		float moss=smoothstep(.35,.9,up)*smoothstep(.5,.8,n3(wp*1.3+4.));
		c=mix(c,vec3(.03,.042,.016),moss*.7);
		float damp=wet*smoothstep(-.2,.5,up+.35);
		c*=1.-.4*damp;
		rough=mix(rough,.3,damp*.7);
	}
	float ao=COLOR.a;
	ALBEDO=c*mix(.35,1.,ao);
	AO=ao;
	AO_LIGHT_AFFECT=.35;
	ROUGHNESS=clamp(rough,.2,1.);
	METALLIC=(layer>15.5&&layer<16.5)?.5:0.;
	SPECULAR=.35;
	NORMAL_MAP=vec3(nr.rg,1.);
	NORMAL_MAP_DEPTH=1.1;
	// Liseré d'encre au bord de l'ouverture.
	EMISSION=vec3(.05,.07,.10)*smoothstep(.0,.5,k)*(1.-smoothstep(.5,1.,k));
	float nuit=1.-hors_tranche(wp,CAMERA_POSITION_WORLD);
	ALBEDO*=nuit; SPECULAR*=nuit; EMISSION*=nuit;
}
