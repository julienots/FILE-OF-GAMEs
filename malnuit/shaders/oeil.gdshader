shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, blend_add;
// Un oeil immense dans le ciel du rêve : fermé, puis entrouvert, puis grand ouvert.
uniform float ouverture = 0.0;
uniform vec3 iris : source_color = vec3(0.9,0.5,0.2);
uniform vec2 regard = vec2(0.0);
float h(vec2 p){return fract(sin(dot(p,vec2(12.99,78.23)))*43758.5);}
float n(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
void fragment(){
	vec2 p=(UV-.5)*vec2(2.4,2.4);
	float o=ouverture*(.94+.06*sin(TIME*.9))*(1.-.95*smoothstep(.97,1.,sin(TIME*.63)));
	float paup=.62*o*max(0.,1.-p.x*p.x);
	float d=abs(p.y)-paup;
	float fente=exp(-abs(d)*mix(60.,26.,o))*smoothstep(1.05,.6,abs(p.x));
	float dans=smoothstep(.02,-.05,d);
	vec2 q=p-regard*.16;
	float r=length(q), a=atan(q.y,q.x);
	float fib=n(vec2(a*14.,r*5.))*.6+n(vec2(a*37.,r*11.))*.4;
	float ir=smoothstep(.47,.42,r)*smoothstep(.12,.19,r);
	float veine=pow(n(vec2(a*9.,r*4.+3.)),5.)*smoothstep(.4,.9,r);
	vec3 c=vec3(.20,.17,.15)*dans*(1.-smoothstep(.40,.48,r)*.0)*(1.-smoothstep(.2,1.1,r));
	c=mix(c,iris*(.25+1.1*fib),ir*dans);
	c+=vec3(.35,.02,.01)*veine*dans;
	c*=mix(1.,.0,smoothstep(.17,.13,r)*dans);
	c+=iris*fente*.35;
	c+=iris*.05*smoothstep(1.2,.2,length(p))*o;
	ALBEDO=c*smoothstep(1.2,.9,length(p));
}
