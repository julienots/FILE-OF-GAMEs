shader_type canvas_item;
// Fond des menus : encre qui coule depuis les bords, la scène reste devinée derrière.
uniform float force = 0.8;
float h(vec2 p){vec3 a=fract(vec3(p.xyx)*.1031);a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);}
float n(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
void fragment(){
	vec2 p=UV*vec2(1.78,1.);
	float t=TIME*.05;
	float a=n(p*3.+vec2(t,-t))*.5+n(p*7.-vec2(t*1.4,t))*.3+n(p*17.+t)*.2;
	float g=1.-smoothstep(.0,.95,UV.x)*(1.-smoothstep(.6,1.,force));
	float b=length((UV-.5)*vec2(1.1,1.2));
	float k=clamp(force*(.55+.6*g)+(a-.5)*.45+b*.25-.12,0.,mix(.93,.99,force));
	COLOR=vec4(vec3(.008,.009,.014)+vec3(.012,.013,.018)*a,k);
}
