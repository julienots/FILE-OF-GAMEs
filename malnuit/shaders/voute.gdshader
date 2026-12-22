shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, depth_draw_never;
// Voûte du rêve : la brume monte de l'horizon et des nuées lentes y tournent.
uniform vec3 bas : source_color;
uniform vec3 haut : source_color;
varying vec3 d;
float h(vec2 p){return fract(sin(dot(p,vec2(12.99,78.23)))*43758.5);}
float n(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
void vertex(){d=VERTEX;}
void fragment(){
	vec3 v=normalize(d);
	float y=max(v.y,0.);
	vec2 q=v.xz/(y+.22);
	float a=TIME*.03+length(q)*.5;
	q=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*q;
	float c=n(q*1.3)*.55+n(q*3.1+4.)*.3+n(q*7.)*.15;
	float k=exp(-y*5.5);
	vec3 o=mix(haut,bas,k);
	o+=bas*smoothstep(.45,.85,c)*.55*(1.-k)*smoothstep(1.,.2,y);
	ALBEDO=o+(h(FRAGCOORD.xy)-.5)*.006;
}
