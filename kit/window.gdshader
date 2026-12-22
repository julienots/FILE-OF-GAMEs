shader_type spatial;
render_mode unshaded, shadows_disabled;
// Fenêtre éclairée vue du dehors : rideaux, silhouettes de meubles, flamme qui vacille. Petites pièces : lanterne.
varying vec3 lp;
varying flat vec3 sc;
varying flat float hash;
varying vec3 nl;
float h2(vec2 p){return fract(sin(dot(p,vec2(12.99,78.23)))*43758.5);}
float n2(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y);}
void vertex(){lp=VERTEX;nl=abs(NORMAL);sc=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	hash=h2(MODEL_MATRIX[3].xz);}
void fragment(){
	vec2 p=nl.z>.5?vec2(lp.x*sc.x,lp.y*sc.y):vec2(lp.z*sc.z,lp.y*sc.y);
	vec2 s=(nl.z>.5?vec2(sc.x,sc.y):vec2(sc.z,sc.y));
	vec2 u=p/s;                                  // -0,5..0,5
	vec3 c=pow(COLOR.rgb,vec3(2.2));
	float fl=.86+.14*n2(vec2(TIME*3.1+hash*40.,hash*9.))+.05*sin(TIME*17.+hash*30.);
	if(min(s.x,s.y)<.13&&max(s.x,s.y)>.5){
		c=vec3(.018,.012,.008);                  // tranche du cadre : du bois, pas de la lumière
	}else if(min(s.x,s.y)>.45){
		// Chaleur venue du bas de la pièce, rideaux plissés, croisillons, crasse aux angles.
		float glow=exp(-length((u-vec2((hash-.5)*.5,-.18))*vec2(1.3,1.7))*1.9);
		c=mix(vec3(.12,.035,.01),vec3(1.,.5,.16),glow)*1.15;
		float open=.17+.2*hash;
		float fold=.6+.4*sin(p.x*34.+sin(p.y*5.)*1.2);
		float cur=smoothstep(open,open+.03,abs(u.x)+.05*u.y);
		c=mix(c,c*vec3(.55,.34,.24)*fold,cur);
		float shape=smoothstep(.02,.0,abs(u.x-(hash-.5)*.4)-.09)*smoothstep(-.12,-.16,u.y);
		c*=1.-.6*shape*(1.-cur);
		vec2 g=abs(fract(vec2(p.x/.42,p.y/.5)+.5)-.5);
		c*=smoothstep(.025,.05,g.x)*smoothstep(.02,.045,g.y);
		c*=.6+.4*n2(p*9.+hash*30.);
		c*=smoothstep(.5,.42,abs(u.x))*smoothstep(.5,.42,abs(u.y))*.65+.35;
	}else{
		float core=exp(-dot(u,u)*7.);
		c=mix(c*.45,vec3(1.,.8,.5)*1.5,core);
	}
	ALBEDO=c*fl;
}
