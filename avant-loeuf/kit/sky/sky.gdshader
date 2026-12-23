shader_type sky;
// Ciel photographique (Poly Haven, CC0) : jour couvert, crépuscule, nuit nuageuse, orage. Lune et étoiles calculées.
uniform sampler2D jour : source_color, filter_linear, repeat_enable;
uniform sampler2D crepuscule : source_color, filter_linear, repeat_enable;
uniform sampler2D nuit : source_color, filter_linear, repeat_enable;
uniform sampler2D orage : source_color, filter_linear, repeat_enable;
uniform float bright;
uniform float dusk;
uniform float overcast;
uniform float drift;
uniform float flash = 0.0;
uniform float dread = 0.0;
uniform vec3 moon_dir;
uniform vec3 haze;
float hash(vec2 p){return fract(sin(dot(p,vec2(12.451,91.174)))*1745.7);}
float vn(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
vec3 pan(sampler2D t,vec2 uv){return textureLod(t,uv,0.).rgb;}
void sky(){
	vec3 r=EYEDIR;
	float h=max(r.y,0.);
	vec2 uv=vec2(atan(r.x,-r.z)/TAU+.5+drift*.35,1.-2.*asin(clamp(h,0.,.9999))/PI);
	uv.y=min(uv.y,.992);
	vec3 d=pan(jour,uv)*.8;
	vec3 s=pan(orage,uv)*vec3(.36,.4,.45);
	d=mix(d,s,smoothstep(.15,.8,overcast));
	vec3 k=pan(crepuscule,uv)*vec3(.92,.74,.66);
	vec3 raw=pan(nuit,uv);
	float cloud=smoothstep(.12,.5,dot(raw,vec3(.333)));
	vec3 n=raw*raw*vec3(.15,.2,.29)*(1.-.45*dread);
	// Lune voilée : disque granuleux, halo dans les nuages, liseré qui éclaire leurs bords.
	float md=length(r-moon_dir);
	float veil=mix(1.,.24,cloud);
	vec2 mp=(r-moon_dir).xy*16.;
	float crater=.72+.38*vn(mp*2.6+3.)-.22*smoothstep(.45,.7,vn(mp*1.3+9.));
	vec3 moon=vec3(.92,.93,.86)*crater*(1.-smoothstep(.047,.0505,md));
	n+=moon*veil*1.7;
	n+=vec3(.2,.27,.36)*exp(-md*5.5)*(.35+.65*cloud)*.6;
	n+=vec3(.32,.4,.48)*exp(-md*20.)*.45;
	vec2 g=vec2(uv.x*760.,uv.y*250.);
	vec2 q=fract(g)-.5;
	float a=hash(floor(g));
	n+=vec3(step(.985,a)*(1.-smoothstep(.02,.2,length(q)))*(1.-cloud)*smoothstep(.08,.35,h)*.45*fract(a*97.));
	n=mix(n,s*.06,overcast*.8);
	n+=haze*(.2+.5*cloud)*(1.-.5*h)*(1.-.25*dread);
	vec3 c=mix(n,d,bright);
	c=mix(c,k*mix(.3,1.,bright),dusk*(1.-overcast*.7)*.85);
	c+=vec3(.55,.62,.8)*flash*(.25+.75*cloud);
	float fogband=1.-smoothstep(.0,mix(.42,.2+.12*overcast,bright),h);
	COLOR=mix(c,haze,fogband*fogband*.96);
}
