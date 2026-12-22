shader_type spatial;
render_mode shadows_disabled, specular_disabled;
#include "res://shaders/coupe.gdshaderinc"
// Carreaux vus du dehors : rideaux, flamme qui vacille quand la pièce est éclairée, reflet du ciel sinon.
uniform float feu = 0.0;
uniform vec3 teinte : source_color = vec3(1.0,0.56,0.2);
global uniform vec4 ciel : source_color;
varying vec3 gv;
varying vec3 wp;
float h2(vec2 p){return fract(sin(dot(p,vec2(12.99,78.23)))*43758.5);}
float n2(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y);}
void vertex(){gv=(VIEW_MATRIX*vec4(spectre.xyz,1.)).xyz;wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	if(tranche(wp,CAMERA_POSITION_WORLD)||hors_tranche(wp,CAMERA_POSITION_WORLD)>.5) discard;
	float k=tranche_d.w>.5?0.:coupe(VERTEX,gv,spectre.w);
	if(k>0.0&&coupe_bruit(FRAGCOORD.xy)<k) discard;
	vec2 u=UV;
	vec2 g=abs(fract(u*vec2(2.0,3.0))-.5);
	float bois=1.-smoothstep(.0,.03,min(.5-g.x,(.5-g.y)*.8)-.035);
	float rideau=smoothstep(.16,.42,abs(u.x-.5)+.08*sin(u.y*5.+u.x*3.));
	float plis=.75+.25*sin(u.x*60.+2.*sin(u.y*3.));
	float vac=.86+.14*sin(TIME*7.3+wp.x*3.)*sin(TIME*4.1+wp.z);
	float lueur=mix(1.,.42*plis,rideau)*(1.1-.7*length(u-vec2(.5,.62)));
	vec3 chaud=teinte*lueur*vac*2.1*feu;
	float n=n2(u*vec2(3.,2.)+wp.xz);
	vec3 froid=ciel.rgb*(.25+.5*n)*(1.-.5*rideau);
	vec3 c=chaud+froid*(1.-.7*min(feu,1.));
	ALBEDO=vec3(.02);
	ROUGHNESS=.3;
	EMISSION=mix(c,vec3(.012,.009,.007)+ciel.rgb*.06,bois);
}
