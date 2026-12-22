shader_type spatial;
render_mode cull_disabled, shadows_disabled, ambient_light_disabled;
// La Malnuit : noir qui boit la lumière, liseré froid, bas du suaire qui part en fumée.
uniform vec3 traine = vec3(0.0);      // vitesse opposée, repère local
uniform float voile = 0.0;            // 0 présente, 1 dissoute
uniform float colere = 0.0;           // 0..1 pendant l'apparition
uniform float etoffe = 1.0;
uniform vec3 oeil : source_color = vec3(0.80,0.90,1.0);
uniform vec3 lisere : source_color = vec3(0.20,0.27,0.40);
varying vec3 lp;
varying float souple;
varying float lueur;
varying float ao;
float h3(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x);vec3 f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),
mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}
void vertex(){
	lp=VERTEX;
	ao=COLOR.r; souple=COLOR.g; lueur=COLOR.b;
	float k=souple*souple*etoffe;
	float t=TIME;
	vec3 o=vec3(sin(t*1.3+VERTEX.y*4.0+VERTEX.x*3.0),0.3*sin(t*1.7+VERTEX.x*5.0),cos(t*1.1+VERTEX.y*3.4+VERTEX.z*4.0));
	VERTEX+=(traine*0.55+o*(0.05+0.05*length(traine)+0.12*colere))*k;
	VERTEX.xz*=1.0+colere*0.35*k;
	// Le hurlement : le bas du visage s'étire bien plus loin qu'une mâchoire ne peut aller.
	float vis=step(.9,souple)*(1.0-etoffe);
	float hz=1.0-2.0*UV.y;
	VERTEX.y-=vis*colere*.15*smoothstep(-.20,-.95,hz);
	VERTEX.y+=vis*colere*.05;
	VERTEX.z-=vis*colere*.055;
}
void fragment(){
	float n=n3(lp*vec3(9.0,6.0,9.0)+vec3(0.0,TIME*1.1,0.0))*0.65+n3(lp*23.0+vec3(0.0,TIME*2.3,0.0))*0.35;
	float bas=smoothstep(0.34,1.0,souple)*0.62*etoffe;
	float visage=souple*(1.0-etoffe);
	if(n<max(bas,voile*1.05)) discard;
	float bord=smoothstep(0.10,0.0,n-max(bas,voile*1.05));
	vec3 N=normalize(NORMAL)*(FRONT_FACING?1.0:-1.0);
	NORMAL=N;
	float f=pow(1.0-abs(dot(N,VIEW)),mix(2.6,3.4,1.0-etoffe));
	float dedans=FRONT_FACING?1.0:0.15;
	float trou=smoothstep(0.25,0.95,ao);
	ALBEDO=mix(vec3(0.010,0.011,0.014)*ao,vec3(0.115,0.108,0.105)*trou*(0.55+0.6*n3(lp*60.0)),visage);
	ROUGHNESS=mix(mix(0.38,0.75,visage),0.85,etoffe);
	SPECULAR=0.35*dedans;
	vec3 l=lisere*(f*0.85*ao*dedans+bord*0.25);
	l+=vec3(0.35,0.02,0.01)*colere*f*0.6*dedans;
	vec3 y=mix(oeil,vec3(1.0,0.86,0.80),colere)*pow(lueur,1.4)*(2.6+4.0*colere)*(0.9+0.1*sin(TIME*3.1));
	EMISSION=l*mix(1.0,0.6,visage)+y*(1.0-visage)+visage*trou*vec3(0.020,0.025,0.034)*(0.6+0.4*dot(N,vec3(0.0,0.6,0.8)))*(1.0+2.0*colere);
	if(visage>.5){
		vec2 q=vec2(UV.x*2.0-1.0,1.0-2.0*UV.y);
		float gr=n3(vec3(q*9.0,1.0))-.5;
		vec2 o=vec2((abs(q.x)-.41)/.25,(q.y-.07-.10*(abs(q.x)-.41))/(.20+.05*colere));
		float eo=length(o)+gr*.16;
		float orb=smoothstep(1.12,.72,eo);
		float mb=length(vec2(q.x/(.20+.13*colere),(q.y+.60+.03*colere)/(.055+.27*colere)))+gr*.18;
		float bou=smoothstep(1.08,.86,mb);
		// Sept fils cousent la bouche : un par maison.
		float fx=q.x/(.20+.13*colere)*3.5;
		float fil=smoothstep(.16+.02*colere,.05,abs(fract(fx+.5)-.5))*step(abs(fx),3.45)*smoothstep(1.35,1.15,mb);
		float cerne=smoothstep(1.7,.9,eo)*.55+smoothstep(1.8,1.0,mb)*.45;
		ALBEDO=mix(ALBEDO*(1.0-.75*cerne),vec3(.001),max(orb,bou));
		ALBEDO=mix(ALBEDO,vec3(.10,.065,.05)*(.4+.6*bou),fil);
		EMISSION=mix(EMISSION*(1.0-.7*cerne),vec3(0.0),max(orb,bou*(1.0-fil*.6)));
		SPECULAR*=1.0-max(orb,bou);
		float pt=exp(-dot(o,o)*mix(26.0,15.0,colere));
		EMISSION+=mix(oeil,vec3(1.0,.88,.80),colere)*(pt*(3.2+3.0*colere)+.05*orb*exp(-dot(o,o)*3.0))*(.9+.1*sin(TIME*3.1));
	}
}
