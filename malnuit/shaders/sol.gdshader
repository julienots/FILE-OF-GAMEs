shader_type spatial;
// Sol du bourg. COLOR : R pavés, G terre battue, B ombre au pied des murs.
uniform sampler2DArray couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap, repeat_enable;
global uniform float wet;
global uniform vec4 ciel : source_color;
varying vec2 p;
float h2(vec2 q){vec3 a=fract(vec3(q.xyx)*.1031);a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);}
float n2(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y);}
void vertex(){p=VERTEX.xz;TANGENT=vec3(1,0,0);BINORMAL=vec3(0,0,-1);}
void fragment(){
	float big=n2(p*.07)*.6+n2(p*.19+7.)*.4;
	float mid=n2(p*.6);
	float fin=n2(p*3.1);
	vec3 ch=texture(couleur,vec3(p/2.4,20.)).rgb*vec3(.72,.82,.66);
	vec3 cf=texture(couleur,vec3(p/1.9,22.)).rgb*.62;
	float kf=smoothstep(.45,.68,big*.6+mid*.45);
	vec3 c=mix(ch,cf,kf);
	vec3 nr=mix(texture(relief,vec3(p/2.4,20.)).rgb,texture(relief,vec3(p/1.9,22.)).rgb,kf);
	float bord=(fin-.5)*.35+(mid-.5)*.5;
	float terre=smoothstep(.35,.65,COLOR.g+bord);
	vec3 ct=mix(texture(couleur,vec3(p/2.1,24.)).rgb,texture(couleur,vec3(p/2.6,25.)).rgb*.5,smoothstep(.4,.7,mid));
	c=mix(c,ct,terre);
	nr=mix(nr,texture(relief,vec3(p/2.1,24.)).rgb,terre);
	float pave=smoothstep(.42,.58,COLOR.r+bord*.8);
	vec3 cp=texture(couleur,vec3(p/2.2,8.)).rgb*mix(.5,.78,big);
	vec3 np=texture(relief,vec3(p/2.2,8.)).rgb;
	float boue=smoothstep(.62,.85,n2(p*.45+2.)*.7+fin*.25);
	cp=mix(cp,vec3(.05,.038,.026),boue*.7);
	c=mix(c,cp,pave);
	nr=mix(nr,np,pave);
	float flaque=smoothstep(.60,.70,n2(p*.33+11.)*.65+n2(p*1.1)*.25+wet*.12)*max(pave,terre*.8);
	c=mix(c,vec3(.012,.012,.013),flaque*.85);
	nr=mix(nr,vec3(.5,.5,.04),flaque);
	c*=(.7+.45*big)*(1.-.6*COLOR.b);
	float damp=wet*.7;
	ALBEDO=c*(1.-.35*damp);
	ROUGHNESS=clamp(mix(nr.b,nr.b*.5,damp),.04,1.);
	float fr=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	EMISSION=ciel.rgb*flaque*(.05+.55*fr);
	SPECULAR=mix(.35,.6,flaque);
	NORMAL_MAP=vec3(nr.rg,1.);
	NORMAL_MAP_DEPTH=1.2;
}
