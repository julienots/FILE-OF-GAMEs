extends RefCounted
## Matières scannées du bâti et du sol (tournant réaliste, 2026-12-21).
## Une seule matière pour tout le décor construit : un tableau de 32 textures (kit/tex, Poly Haven CC0). Chaque
## instance choisit sa couche par une donnée personnalisée, donc aucun appel de dessin de plus que l'ancien rendu.
## Les teintes d'origine (world.gd, manor.gd, town.gd) sont gardées : elles colorent la texture.

const COULEUR = preload("res://kit/tex/couleur.jpg")
const RELIEF = preload("res://kit/tex/relief.png")

enum {MADRIER, PLANCHE, CREPI, ENDUIT, TUILE, ARDOISE, MOELLON, MURET, PAVE, ROCHE, ECORCE, ECORCE_LISSE, PARQUET, PAPIER,
	TOILE, TAPIS, ROUILLE, CUIR, BRIQUE, DALLE, HERBE, FEUILLES, FEUILLES_MORTES, BOUE, TERRE, CAILLOUX, LABOUR, CHAUME,
	BOIS_MOUSSU, CENDRE, LAMBRIS, ENDUIT_MOUSSU}

## Couleur moyenne (linéaire) de chaque couche, écrite par tools/assets/pack_surfaces.py.
const MEAN := [Vector3(.1291, .1053, .0833), Vector3(.0725, .0517, .0393), Vector3(.1764, .1504, .1082), Vector3(.2157, .1775, .1238),
	Vector3(.2439, .069, .0221), Vector3(.2001, .172, .1336), Vector3(.2341, .1449, .0921), Vector3(.2311, .1764, .1209),
	Vector3(.2141, .1957, .1653), Vector3(.1335, .1278, .084), Vector3(.1158, .0743, .0456), Vector3(.0396, .027, .0179),
	Vector3(.0871, .0615, .0456), Vector3(.1813, .1449, .1109), Vector3(.2093, .2968, .4423), Vector3(.021, .0172, .0117),
	Vector3(.2874, .1999, .0941), Vector3(.0701, .0234, .005), Vector3(.2522, .1241, .0766), Vector3(.1762, .1613, .1334),
	Vector3(.1309, .1104, .0576), Vector3(.053, .0354, .0148), Vector3(.1336, .0807, .0322), Vector3(.1054, .0758, .0299),
	Vector3(.0715, .0438, .0248), Vector3(.1755, .1337, .0924), Vector3(.0731, .0389, .0169), Vector3(.0666, .0605, .0521),
	Vector3(.1056, .1364, .0194), Vector3(.0889, .0671, .0487), Vector3(.0224, .0074, .0057), Vector3(.236, .2155, .1785)]
## Taille d'un carreau de texture en mètres.
const TILE := [1.6, 1.8, 3.4, 3.2, 1.9, 2.2, 2.2, 2.4, 2.0, 2.0, 1.2, 1.0, 1.8, 2.0, .55, 1.2, 1.4, .8, 1.5, 1.6,
	2.4, 1.6, 1.8, 2.6, 2.0, 2.4, 2.4, 1.6, 1.4, 2.0, 1.4, 3.6]
## Part de la teinte d'origine dans la couleur finale (le reste vient de la photo).
const HOLD := [.55, .55, .5, .5, .85, .6, .85, .5, .5, .4, .4, .4, .5, .8, .93, .8, .8, 1., .7, .5, .3, .3, .3, .3, .3, .3, .3, .45, .5, .3, .5, .45]

## Teintes dont la matière est fixée à la main (le reste est deviné par pick).
const FORCED := {
	# Doublages intérieurs : tapisserie quelle que soit la taille du morceau.
	"5c3b3c": PAPIER, "3f4f4b": PAPIER, "8a8071": PAPIER, "4a3a2d": PAPIER, "6d7a8b": PAPIER, "6a5848": PAPIER, "7a6a51": PAPIER, "8a9a9b": PAPIER, "6a5a4b": PAPIER, "5a4a3f": PAPIER, "7c6a5a": PAPIER, "5f6a5c": PAPIER, "6a5f6c": PAPIER, "77684c": PAPIER,"ae8566": ENDUIT, "998478": ENDUIT_MOUSSU, "938170": ENDUIT, "78908b": ENDUIT_MOUSSU, "543d3a": TUILE, "384351": ARDOISE, "5a4440": CHAUME, "475555": CHAUME, "736762": MURET, "694c44": BRIQUE, "413536": DALLE,
	"766d62": CAILLOUX, "383942": ARDOISE, "3e3c42": ARDOISE, "1a1a1c": ROUILLE, "2a2a2e": ROUILLE, "2c2a2e": ROUILLE, "2c2a30": ROUILLE,
	"333235": ROUILLE, "3a3a40": ROUILLE, "4a4a50": ROUILLE, "6a6a70": ROUILLE, "9aa0a0": ROUILLE, "343038": ROUILLE, "2a2628": ROUILLE,
	"d8cbb0": ENDUIT, "7a1a16": ROCHE, "7a6a50": TOILE, "4a0508": CUIR, "3a0a0e": CUIR, "6b6862": MURET, "4d5a48": ENDUIT_MOUSSU, "2e2724": ECORCE,
	"2e2824": TERRE, "4a4440": MOELLON, "5f5852": MURET, "8b8378": ENDUIT_MOUSSU, "3a2c26": PLANCHE, "7a0c10": TOILE, "141214": CENDRE,
	"e0dccc": TOILE, "d8d8d0": TOILE, "e8e0c8": TOILE, "c8c2b4": TOILE}

const CODE := """shader_type spatial;
uniform sampler2DArray couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap, repeat_enable;
uniform vec3 mean[32];
uniform float tile[32];
uniform float hold[32];
uniform int forme = 0;               // 0 boîte, 1 rond (UV du cylindre), 2 prisme
global uniform float wet;
varying flat float layer;
varying flat vec3 base;
varying flat vec3 mid;
varying flat float hash;
varying vec3 wp;
varying vec2 uv;
varying vec2 rim;                    // distance signée au bord (m), pour user les arêtes
varying flat vec2 reach;
varying float up;
float h3(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x);vec3 f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),
mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}
varying flat float dry;
varying float inn;                   // 1 dans une pièce de chaumière : le ciel n'y éclaire presque plus
void vertex(){
	dry=INSTANCE_CUSTOM.z;
	mat3 m=mat3(MODEL_MATRIX);
	vec3 s=max(vec3(length(m[0]),length(m[1]),length(m[2])),vec3(1e-4));
	mat3 r=mat3(m[0]/s.x,m[1]/s.y,m[2]/s.z);
	vec3 o=MODEL_MATRIX[3].xyz;
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 q=o*r+VERTEX*s;             // position dans le repère de l'objet : continue d'une pièce de mur à l'autre
	vec3 n=NORMAL/s;
	vec3 an=abs(n);
	int id=int(INSTANCE_CUSTOM.x+.5);
	layer=float(id);
	hash=fract(sin(dot(o,vec3(12.9898,78.233,37.719)))*43758.5453);
	mid=mean[id];
	base=mix(mean[id],pow(COLOR.rgb,vec3(2.2)),hold[id]);
	// Aucun mur ne renvoie plus de 17 % de la lumière, et les teintes peintes sont passées par les années.
	float lum=dot(base,vec3(.3,.59,.11));
	base=mix(vec3(lum),base,id==14||id==17||id==18||id==4?1.:.6)*min(1.,.175/max(lum,.01));
	vec3 u;vec3 v;
	vec2 hs;vec2 lo;
	if(an.x>=an.y&&an.x>=an.z){u=vec3(0,0,-sign(n.x));v=vec3(0,1,0);hs=s.zy;lo=VERTEX.zy;}
	else if(an.y>=an.z){u=vec3(1,0,0);v=vec3(0,0,-sign(n.y));hs=s.xz;lo=VERTEX.xz;}
	else{u=vec3(sign(n.z),0,0);v=vec3(0,1,0);hs=s.xy;lo=VERTEX.xy;}
	// Fil du bois : le grand axe de la pièce. Toits : les rangs suivent la pente.
	bool wood=(id<=1||id==12||id==27||id==28||id==10||id==11);
	bool roof=(id==4||id==5||id==27);
	bool spin=false;
	float lu=dot(abs(u),s);float lv=dot(abs(v),s);
	if(roof&&an.y>an.x&&an.y>an.z){spin=INSTANCE_CUSTOM.y>.5;}
	else if(wood&&!roof){spin=lu>lv;}
	if(id==12)spin=!spin;
	if(spin){vec3 k=u;u=v;v=-k;hs=hs.yx;lo=lo.yx;}
	float t=tile[id];
	uv=vec2(dot(q,u),-dot(q,v))/t;
	if(wood&&!roof&&min(lu,lv)<.6){uv+=vec2(hash*7.3,hash*3.1);}   // chaque poutre a son propre morceau de bois
	if(forme==3||(forme==1&&an.y<max(an.x,an.z))){
		float around=max(1.,floor(3.14159*(s.x+s.z)*.5/t+.5));
		uv=vec2(UV.x*around,-q.y/t);
		u=normalize(vec3(n.z,0.,-n.x)+vec3(1e-5,0.,0.));v=vec3(0,1,0);
	}
	reach=hs*.5;
	rim=lo*hs;
	TANGENT=u;
	BINORMAL=v;
	up=(r*normalize(n)).y;
	// Les seize maisons du bourg sont symétriques autour des allées : quatre carrés de 8 m suffisent.
	vec3 w=wp+r*normalize(n)*.3;
	vec2 h=abs(w.xz);
	vec2 k1=abs(h-vec2(10.,10.));vec2 k2=abs(h-vec2(10.,24.));vec2 k3=abs(h-vec2(23.,10.));vec2 k4=abs(h-vec2(35.,10.));
	float near=min(min(max(k1.x,k1.y),max(k2.x,k2.y)),min(max(k3.x,k3.y),max(k4.x,k4.y)));
	inn=near<4.3&&w.y>-.2&&w.y<3.75?1.:0.;
}
void fragment(){
	vec3 a=texture(couleur,vec3(uv,layer)).rgb;
	vec3 nr=texture(relief,vec3(uv,layer)).rgb;
	vec3 c=a/mid*base;
	float big=n3(wp*.45);
	float fine=n3(wp*3.1);
	c*=.74+.42*big+.12*fine;
	float rough=nr.b;
	bool metal=(layer>15.5&&layer<16.5);
	// Pied des murs : terre projetée et salpêtre. Coulures d'eau sous les rebords.
	float foot=(1.-smoothstep(.0,.55+.5*big,wp.y))*step(-.3,wp.y)*(1.-smoothstep(.3,.9,abs(up)));
	c=mix(c,vec3(.045,.033,.022),foot*.62);
	float streak=n3(vec3(wp.x*6.,wp.y*.35,wp.z*6.));
	c*=mix(1.,.66,smoothstep(.62,.9,streak)*(1.-abs(up))*.8);
	// Mousse sur les faces tournées vers le ciel, dehors et près du sol.
	float moss=smoothstep(.45,.9,up)*smoothstep(.56,.8,n3(wp*1.3+4.))*INSTANCE_DATA_MOSS*(1.-dry);
	c=mix(c,vec3(.03,.045,.014)*(.6+.9*fine),moss*.75);
	if(forme==0){
		// Arêtes usées : jamais une boîte parfaite.
		vec2 d=reach-abs(rim);
		float e=min(d.x,d.y)+ (fine-.5)*.02;
		float small=smoothstep(.02,.09,min(reach.x,reach.y));
		float edge=(1.-smoothstep(.0,.022,e))*small;
		c*=1.+edge*(metal?.5:.28);
		c*=mix(1.,.8,(1.-smoothstep(.02,.16,e))*small*(1.-edge));
	}
	if(layer>14.5&&layer<15.5&&forme==0&&up>.5&&min(reach.x,reach.y)>.3){
		// Tapis noué : franges, bordure à rosaces, champ en losanges, médaillon ; usé là où l'on marche.
		vec2 d=reach-abs(rim);
		float e=min(d.x,d.y);
		float small=min(reach.x,reach.y);
		float along=d.x<d.y?rim.y:rim.x;
		float knot=.82+.18*sin(rim.x*520.)*sin(rim.y*520.);
		vec3 red=c*vec3(.62,.5,.5);
		vec3 ink=vec3(.018,.022,.032);
		vec3 wool=vec3(.15,.115,.07);
		vec2 g=abs(fract(rim/.21)-.5);
		float loz=smoothstep(.05,.0,abs(g.x+g.y-.36))+smoothstep(.09,.05,g.x+g.y);
		vec3 pat=mix(red,mix(ink,wool,.45),clamp(loz,0.,1.)*.62);
		vec2 mq=rim/vec2(small*.62,small*.62*clamp(max(reach.x,reach.y)/small,1.,1.5));
		if(reach.x>reach.y)mq=rim/vec2(small*.62*clamp(reach.x/small,1.,1.5),small*.62);
		float md=length(mq)+.07*cos(atan(mq.y,mq.x)*12.);
		if(small>.7){pat=mix(pat,mix(ink,red,.25),smoothstep(1.02,.98,md));pat=mix(pat,wool,smoothstep(.05,.02,abs(md-.92))*.8);
			pat=mix(pat,red*1.1,smoothstep(.55,.5,md));pat=mix(pat,wool,smoothstep(.04,.01,abs(md-.5))*.7);}
		float band=min(.26,small*.42);
		vec2 bq=vec2(fract(along/band)-.5,(e-band*.5)/band);
		float rose=length(bq*vec2(1.,1.5))+.05*cos(atan(bq.y,bq.x)*6.);
		vec3 bord=mix(ink,red*.9,smoothstep(.36,.31,rose));
		bord=mix(bord,wool,smoothstep(.15,.11,rose));
		bord=mix(bord,wool,smoothstep(.012,.006,abs(e-band*.93))+smoothstep(.012,.006,abs(e-band*.12)));
		pat=e<band?bord:pat;
		if(e<.03)pat=wool*(.6+.5*step(.5,fract(along*70.)));
		float worn=smoothstep(.45,.85,n3(wp*1.7+9.));
		c=mix(pat,vec3(dot(pat,vec3(.4)))*vec3(1.1,1.,.85),.15+.4*worn)*knot*(.75+.35*big+.2*fine);
	}
	float damp=(1.-dry)*wet*smoothstep(-.2,.5,up+.35);
	c*=1.-.42*damp;
	rough=mix(rough,.24,damp*.8);
	ALBEDO=c;
	ROUGHNESS=clamp(rough,.12,1.);
	METALLIC=metal?.55:0.;
	SPECULAR=.42;
	AO=mix(1.,.42,inn);
	AO_LIGHT_AFFECT=0.;
	NORMAL_MAP=vec3(nr.rg,1.);
	NORMAL_MAP_DEPTH=1.15;
}"""

const GROUND := """shader_type spatial;
uniform sampler2DArray couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap, repeat_enable;
uniform sampler2D carte : filter_linear, repeat_disable;   // R chemin, V ombre des murs, B champ, A brûlé
uniform float half_size = 400.;
global uniform float wet;
varying vec2 p;
float h2(vec2 q){vec3 a=fract(vec3(q.xyx)*.1031);a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);}
float n2(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y);}
void vertex(){p=VERTEX.xz;TANGENT=vec3(1,0,0);BINORMAL=vec3(0,0,-1);}
void fragment(){
	float big=n2(p*.043)*.6+n2(p*.11+7.)*.4;
	float mid=n2(p*.42);
	float fine=n2(p*2.7);
	vec2 q=p/2.6;
	// Zones : prairie au nord, bois profonds au sud, forêt entre les deux.
	float north=1.-smoothstep(-155.,-125.,p.y+big*22.);
	float south=smoothstep(125.,155.,p.y+big*22.);
	float la=22.;                                   // feuilles mortes
	float lb=20.;                                   // herbe rase
	if(south>.5){la=21.;}
	if(north>.5){la=20.;lb=23.;}
	float k=smoothstep(.36,.6,big*.75+mid*.35);
	vec3 ca=texture(couleur,vec3(q,la)).rgb;
	ca=mix(vec3(dot(ca,vec3(.35,.45,.2))),ca,south>.5?.8:.5)*.82;
	vec3 cb=texture(couleur,vec3(q*.83+3.1,lb)).rgb;
	cb*=vec3(.82,.88,.8);
	float da=dot(ca,vec3(.6)),db=dot(cb,vec3(.6));
	float w=smoothstep(-.09,.09,(k-.5)*.5+db-da);     // les plus hautes matières passent dessus
	vec3 c=mix(ca,cb,w);
	vec3 nr=mix(texture(relief,vec3(q,la)).rgb,texture(relief,vec3(q*.83+3.1,lb)).rgb,w);
	if(north>.0){c=mix(c,c*vec3(1.25,1.12,.62),north);}
	c*=mix(1.,.62,south);
	// Chemins de terre : ornières, cailloux, flaques.
	float axis=min(abs(p.x),abs(p.y));
	vec4 m=texture(carte,p/(half_size*2.)+.5);
	float path=max(1.-smoothstep(2.3,4.4,axis+(mid-.5)*2.2),m.r);
	vec2 tq=abs(p-vec2(178.,0.));
	float ring=max(tq.x,tq.y);
	float town=step(ring,47.);
	path*=1.-town;
	if(path>.01){
		vec3 cp=texture(couleur,vec3(q*.9,24.)).rgb;
		cp=mix(vec3(dot(cp,vec3(.4,.4,.2))),cp,.55)*vec3(1.12,1.,.86);
		vec3 cg=texture(couleur,vec3(q*1.1+1.7,25.)).rgb*.45;
		cp=mix(cp,cg,smoothstep(.42,.75,mid*.6+big*.5));
		vec3 np=texture(relief,vec3(q*.9,24.)).rgb;
		float rut=smoothstep(.4,.05,abs(axis-1.15+(big-.5)*.4));
		cp*=1.-.38*rut;
		float t=smoothstep(.2,.55,path+(da-.25)*.35);
		c=mix(c,cp,t);
		nr=mix(nr,np,t);
		float hole=smoothstep(.58,.72,n2(p*.31+11.)*.6+n2(p*.9)*.25+rut*.16)*t;
		float pud=hole*clamp(.25+wet,0.,1.);
		c=mix(c,vec3(.02,.017,.013),pud*.85);
		nr=mix(nr,vec3(.5,.5,.05),pud);
	}
	// Champs de Saint-Gral, puis pavés de la ville.
	float field=max(step(48.5,ring)*(1.-smoothstep(64.,69.,ring)),m.b)*(1.-path)*step(3.2,abs(p.x-178.));
	if(field>.01){
		vec2 cell=floor(p/vec2(11.,8.));
		float crop=h2(cell);
		float furrow=.5+.5*sin((tq.x>tq.y?p.y:p.x)*7.);
		vec3 fc=texture(couleur,vec3(q,26.)).rgb*(.5+.8*furrow);
		if(crop<.4)fc=mix(fc,vec3(.24,.17,.055)*(.55+.6*furrow)*(.7+.5*fine),.8);
		else if(crop>.7)fc=cb*vec3(.8,1.,.6);
		c=mix(c,fc,field);
	}
	if(town>.5){
		vec2 r=p/2.1;
		c=texture(couleur,vec3(r,8.)).rgb*mix(.42,.62,big);
		nr=texture(relief,vec3(r,8.)).rgb;
		float mud=smoothstep(.55,.8,n2(p*.35+2.)*.7+fine*.3);
		c=mix(c,vec3(.05,.037,.025),mud*.65);
	}
	if(m.a>.01){
		vec3 burn=texture(couleur,vec3(q,29.)).rgb*.55;
		c=mix(c,burn,smoothstep(.2,.7,m.a+(fine-.5)*.5));
	}
	c*=.66+.5*big+.14*fine;
	c*=1.-.55*m.g;
	float damp=wet*.85;
	c*=1.-.38*damp;
	ALBEDO=c;
	ROUGHNESS=clamp(mix(nr.b,nr.b*.45,damp),.05,1.);
	SPECULAR=.4;
	NORMAL_MAP=vec3(nr.rg,1.);
	NORMAL_MAP_DEPTH=1.3;
}"""

## Matière d'un maillage libre (repaire, lieux étranges) : projection sur trois plans, donc sans UV.
const DRAPE := """shader_type spatial;
render_mode CULL_MODE;
uniform sampler2DArray couleur : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap, repeat_enable;
uniform float layer=0.;
uniform vec3 tint : source_color=vec3(.2);
uniform float hold=.4;
uniform float tile=1.5;
uniform float moss=0.;
uniform float metal=0.;
uniform float fray=0.;                 // rayon où un disque de sol se défait en lambeaux (0 : aucun)
uniform vec3 emission : source_color=vec3(0.);
uniform float emission_energy=0.;
global uniform float wet;
varying vec3 wp;
varying vec3 wn;
varying vec3 lp;
float h3(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x);vec3 f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),
mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}
void vertex(){lp=VERTEX;wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;wn=normalize(mat3(MODEL_MATRIX)*NORMAL);}
void fragment(){
	vec3 n=normalize(wn)*(FRONT_FACING?1.:-1.);
	float big=n3(wp*.6);
	float fine=n3(wp*4.2);
	if(fray>0.&&length(lp.xz)>fray-1.3*n3(wp*1.4)-.35*n3(wp*7.)-.12*h3(floor(wp*60.)))discard;
	vec3 w=pow(abs(n),vec3(4.));
	w/=w.x+w.y+w.z;
	vec3 q=wp/tile;
	vec3 a=texture(couleur,vec3(q.zy,layer)).rgb*w.x+texture(couleur,vec3(q.xz,layer)).rgb*w.y+texture(couleur,vec3(q.xy,layer)).rgb*w.z;
	vec3 rx=texture(relief,vec3(q.zy,layer)).rgb;
	vec3 ry=texture(relief,vec3(q.xz,layer)).rgb;
	vec3 rz=texture(relief,vec3(q.xy,layer)).rgb;
	vec2 tx=rx.rg*2.-1.;vec2 ty=ry.rg*2.-1.;vec2 tz=rz.rg*2.-1.;
	n=normalize(n+1.1*(vec3(0.,tx.y,tx.x)*w.x+vec3(ty.x,0.,ty.y)*w.y+vec3(tz.x,tz.y,0.)*w.z));
	vec3 mean=max(textureLod(couleur,vec3(.5,.5,layer),12.).rgb,vec3(.01));   // moyenne lue dans la photo : même espace de couleur que a et tint
	vec3 grain=a/mean;
	grain=mix(vec3(dot(grain,vec3(.3,.59,.11))),grain,.4);      // le motif compte plus que ses écarts de teinte
	vec3 base=mix(mean,tint,hold);
	float lum=dot(base,vec3(.3,.59,.11));
	base=mix(vec3(lum),base,.75);
	vec3 c=grain*base;
	c*=.66+.5*big+.18*fine;
	float rough=rx.b*w.x+ry.b*w.y+rz.b*w.z;
	float m=smoothstep(.1,.75,wn.y)*smoothstep(.36,.66,n3(wp*1.3+4.))*moss;
	c=mix(c,vec3(.03,.045,.014)*(.5+1.1*fine),m*.85);
	rough=mix(rough,1.,m);
	float damp=wet*smoothstep(-.2,.5,wn.y+.35);
	ALBEDO=c*(1.-.4*damp);
	ROUGHNESS=clamp(mix(rough,.34,damp*.7*(1.-m)),.12,1.);
	METALLIC=metal;
	SPECULAR=mix(.16,.35,max(metal,damp*.5));      // sombre et mat : le reflet du ciel ne doit pas blanchir l'écorce
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	EMISSION=emission*emission_energy;
}"""

static var _mats := {}

static func _setup(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("couleur", COULEUR)
	m.set_shader_parameter("relief", RELIEF)
	return m

static func material(shape := 0, outside := true) -> ShaderMaterial:
	var id := "%d%s" % [shape, outside]
	if not _mats.has(id):
		var sh := Shader.new()
		sh.code = CODE.replace("INSTANCE_DATA_MOSS", "1." if outside else "0.")
		var m := _setup(ShaderMaterial.new())
		m.shader = sh
		m.set_shader_parameter("mean", PackedVector3Array(MEAN))
		m.set_shader_parameter("tile", PackedFloat32Array(TILE))
		m.set_shader_parameter("hold", PackedFloat32Array(HOLD))
		m.set_shader_parameter("forme", shape)
		_mats[id] = m
	return _mats[id]

static func drape(layer: int, tint: String, moss := 0.0, tile := 0.0, two_sided := false) -> ShaderMaterial:
	## Matière sans UV pour un maillage libre. Chaque appel rend une matière distincte (MeshMerge regroupe par matière).
	var id := "drape%s" % two_sided
	if not _mats.has(id):
		var sh := Shader.new()
		sh.code = DRAPE.replace("CULL_MODE", "cull_disabled" if two_sided else "cull_back")
		_mats[id] = sh
	var m := _setup(ShaderMaterial.new())
	m.shader = _mats[id]
	m.set_shader_parameter("layer", float(layer))
	m.set_shader_parameter("tint", Color(tint))
	m.set_shader_parameter("hold", maxf(HOLD[layer], .8))
	m.set_shader_parameter("tile", tile if tile > 0.0 else TILE[layer])
	m.set_shader_parameter("moss", moss)
	return m

static func boulder(seed_value: int, size: Vector3, sides := 16) -> ArrayMesh:
	## Pierre brute, bosselée et cassée net par endroits ; size = demi-dimensions.
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = .9
	var cuts: Array[Vector3] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 5:
		cuts.append(Vector3(rng.randfn(), rng.randfn() * .6, rng.randfn()).normalized())
	var rows := sides * 5 / 8
	var at := func(i: int, j: int) -> Vector3:
		var a := TAU * (i % sides) / sides
		var e := PI * (float(j) / rows - .5)
		var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
		var k := 1.0 + .42 * noise.get_noise_3dv(d * 1.1) + .16 * noise.get_noise_3dv(d * 4.0)
		for c in cuts:
			k = minf(k, .86 / maxf(d.dot(c), .01))      # pans plats
		return d * k * size
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rows:
		for i in sides:
			for q in [[i, j], [i + 1, j + 1], [i, j + 1], [i, j], [i + 1, j], [i + 1, j + 1]]:
				st.add_vertex(at.call(q[0], q[1]))
	st.generate_normals()
	return st.commit()

static func window() -> ShaderMaterial:
	if not _mats.has("window"):
		var m := ShaderMaterial.new()
		m.shader = preload("res://kit/window.gdshader")
		_mats["window"] = m
	return _mats["window"]

static func water(forme := 0) -> ShaderMaterial:
	var id := "eau%d" % forme
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = preload("res://kit/water.gdshader")
		m.set_shader_parameter("forme", forme)
		_mats[id] = m
	return _mats[id]

static func mound() -> ArrayMesh:
	## Butte de terre et de roche : demi-dôme bosselé, base plate (rayon 0,5, hauteur 1).
	var noise := FastNoiseLite.new()
	noise.seed = 47
	noise.frequency = 1.35
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var at := func(i: int, j: int) -> Vector3:
		var a := TAU * (i % 28) / 28.0
		var e := PI * 0.5 * j / 9.0
		var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
		var k := 1.0 + 0.34 * noise.get_noise_3dv(d * 1.4) + 0.16 * noise.get_noise_3dv(d * 4.0)
		return Vector3(d.x * 0.5 * k, d.y * k, d.z * 0.5 * k)
	for j in 9:
		for i in 28:
			for q in [[i, j], [i + 1, j + 1], [i, j + 1], [i, j], [i + 1, j], [i + 1, j + 1]]:
				st.add_vertex(at.call(q[0], q[1]))
	st.generate_normals()
	return st.commit()

static func wheel() -> ArrayMesh:
	## Roue de charrette, axe le long de y, diamètre 1, épaisseur 1 (aplatie par l'échelle) : jante, moyeu, dix rayons.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := func(r0: float, r1: float, h: float, n: int) -> void:
		for i in n:
			var c := []
			for k in 2:
				var a := TAU * (i + k) / n
				var d := Vector3(cos(a), 0, sin(a))
				c.append([d * r0 + Vector3.UP * h, d * r1 + Vector3.UP * h, d * r1 - Vector3.UP * h, d * r0 - Vector3.UP * h])
			for q in 4:
				var p: Vector3 = c[0][q]
				var o: Vector3 = c[0][(q + 1) % 4]
				for v in [p, o, c[1][(q + 1) % 4], p, c[1][(q + 1) % 4], c[1][q]]:
					st.set_uv(Vector2(i / float(n), q * .25))
					st.add_vertex(v)
	st.set_smooth_group(-1)
	ring.call(.42, .5, .5, 28)
	ring.call(.02, .09, 1.1, 10)
	st.generate_normals()
	st.index()   # sinon append_from oublie les sommets déjà posés
	for k in 10:
		var b := Basis(Vector3.UP, TAU * k / 10.0)
		var box := BoxMesh.new()
		box.size = Vector3(.36, .5, .035)
		st.append_from(box, 0, Transform3D(b, b * Vector3(.25, 0, 0)))
	return st.commit()

static func _outline(wide: float, top: float) -> PackedVector2Array:
	## Contour d'ogive : pied droit puis deux arcs qui se croisent en pointe (demi-largeur, sommet).
	var out := PackedVector2Array([Vector2(wide, -.5), Vector2(wide, .1)])
	for k in range(1, 9):
		var a := k / 8.0 * PI / 3.0
		out.append(Vector2(-wide + 2.0 * wide * cos(a), .1 + (top - .1) * sin(a) / sin(PI / 3.0)))
	for k in range(out.size() - 2, -1, -1):
		out.append(Vector2(-out[k].x, out[k].y))
	return out

static func ogive(ring := false, shape := PackedVector2Array()) -> ArrayMesh:
	## Baie en arc brisé, 1 x 1 x 1 centrée, façade vers +Z. ring : encadrement seul (voussure), ouvert au pied.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var o := _outline(.5, .5) if shape.is_empty() else shape
	var n := o.size()
	var put := func(p: Vector2, z: float) -> void:
		st.set_uv(Vector2(p.x + .5, .5 - p.y))
		st.add_vertex(Vector3(p.x, p.y, z))
	var quad := func(a: Vector2, b: Vector2, za: float, zb: float) -> void:
		for v in [[a, za], [b, zb], [b, za], [a, za], [a, zb], [b, zb]]:
			put.call(v[0], v[1])
	if ring:
		var i := _outline(.4, .42)
		for k in n - 1:
			for v in [i[k], o[k + 1], o[k], i[k], i[k + 1], o[k + 1]]:
				put.call(v, .5)
			quad.call(o[k + 1], o[k], .5, -.5)
			quad.call(i[k], i[k + 1], .5, -.5)
	else:
		for k in n - 1:
			for v in [Vector2(0, -.5), o[k + 1], o[k]]:
				put.call(v, .5)
			quad.call(o[k + 1], o[k], .5, -.5)
	st.generate_normals()
	return st.commit()

static func stele() -> ArrayMesh:
	## Pierre tombale : épaulements, tête ronde, un éclat manquant. 1 x 1 x 1 centrée.
	var o := PackedVector2Array([Vector2(.47, -.5), Vector2(.5, .16), Vector2(.4, .2), Vector2(.38, .26)])
	for k in range(1, 12):
		var a := PI * k / 12.0
		var r := 1.0 if k != 4 else .9
		o.append(Vector2(cos(a) * .38 * r, .26 + sin(a) * .24 * r))
	o.append_array([Vector2(-.38, .26), Vector2(-.4, .2), Vector2(-.5, .15), Vector2(-.48, -.5)])
	return ogive(false, o)

static func cote() -> ArrayMesh:
	## Côte : part du sol à x = 0, s'écarte vers +x puis revient en pointe au-dessus de x = 0. Hauteur 1.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var at := func(i: int, j: int) -> Vector3:
		var t := j / 12.0
		var c := Vector3(.42 * sin(PI * minf(t * 1.04, 1.0)) * (1.0 - .15 * t), t - .12 * t * t * t, 0)
		var out := Vector3(cos(PI * t * .9), 0, 0) + Vector3.UP * -cos(PI * t) * .0
		var r := (.045 + .018 * sin(t * 9.0)) * (1.0 - .72 * t * t) * (1.35 if j == 0 else 1.0)
		var a := TAU * (i % 8) / 8.0
		return c + (Vector3(cos(a), sin(a) * .35 * absf(out.x), 0) * 1.25 + Vector3(0, 0, sin(a) * .8)) * r
	for j in 12:
		for i in 8:
			for q in [[i, j], [i + 1, j + 1], [i, j + 1], [i, j], [i + 1, j], [i + 1, j + 1]]:
				st.set_uv(Vector2(q[0] / 8.0, q[1] / 12.0))
				st.add_vertex(at.call(q[0], q[1]))
	st.generate_normals()
	return st.commit()

static func tente() -> ArrayMesh:
	## Tente de toile à faîtage (le long de z), pans qui pendent, pans d'entrée écartés côté +Z. Base y = 0, deux faces.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := func(i: int, j: int, s: float) -> Vector3:
		var u := i / 8.0          # 0 faîte, 1 sol
		var z := j / 8.0 - .5
		var sag := sin(PI * u) * .07 * (1.0 - 2.6 * z * z) + .012 * sin(j * 2.3 + i)
		var ridge := -.05 * (1.0 - 4.0 * z * z)
		return Vector3(s * (u * .5 - sag * .8), (1.0 + ridge) * (1.0 - u) - sag * .6 * (1.0 - u), z)
	var flap := func(i: int, j: int, s: float) -> Vector3:
		var u := i / 8.0
		var v := j / 4.0          # 0 bord extérieur, 1 bord libre
		var wide := .5 * u
		return Vector3(s * wide * (1.0 - v * .55), .99 * (1.0 - u), .49 + v * .16 * u + .02 * sin(j * 2.0 + i))
	var back := func(i: int, j: int, s: float) -> Vector3:
		var u := i / 8.0
		return Vector3(s * .5 * u * (1.0 - j / 4.0), .99 * (1.0 - u), -.49 - .03 * sin(PI * u))
	var group := 0
	for sheet in [[side, 8], [flap, 4], [back, 4]]:
		for s in [-1.0, 1.0]:
			for face in 2:
				group += 1
				st.set_smooth_group(group)
				for i in 8:
					for j in sheet[1]:
						var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]
						if face == 1:
							q.reverse()
						for k in q:
							st.set_uv(Vector2(k[1] / float(sheet[1]), k[0] / 8.0))
							# L'envers est décalé de quelques centimètres : deux faces confondues se feraient de l'ombre en damier.
							st.add_vertex(sheet[0].call(k[0], k[1], s) - (Vector3(s * .02, .02, 0) if face == 1 else Vector3.ZERO))
	st.generate_normals()
	return st.commit()

static func basin() -> ArrayMesh:
	## Margelle ronde moulurée, diamètre 1, hauteur 1.
	var prof := [[-.5, .5], [-.36, .5], [-.31, .475], [.26, .465], [.33, .49], [.5, .49], [.5, .41], [.3, .405], [-.4, .4]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in prof.size() - 1:
		for i in 28:
			for q in [[i, j], [i + 1, j + 1], [i, j + 1], [i, j], [i + 1, j], [i + 1, j + 1]]:
				var a: float = TAU * q[0] / 28.0
				st.set_uv(Vector2(q[0] / 28.0, prof[q[1]][0]))
				st.add_vertex(Vector3(cos(a) * prof[q[1]][1], prof[q[1]][0], sin(a) * prof[q[1]][1]))
	st.generate_normals()
	return st.commit()

static func auvent() -> ArrayMesh:
	## Toile d'étal tendue entre deux perches : elle pend au milieu, bord avant (+Z) festonné. 1 x 1 x 1, deux faces.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(i: int, j: int) -> Vector3:
		var x := i / 16.0 - .5
		if j == 7:   # lambrequin
			return Vector3(x, -.42 - .28 * absf(sin(i * PI / 4.0)) - .1 * (1.0 - 4.0 * x * x), .5)
		var z := j / 6.0 - .5
		return Vector3(x, .12 * sin(i * 1.9 + j) * .3 - .45 * (1.0 - 4.0 * x * x) * (1.0 - 3.4 * z * z), z)
	for side in 2:
		st.set_smooth_group(side + 1)
		for i in 16:
			for j in 7:
				var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]
				if side == 1:
					q.reverse()
				for k in q:
					st.set_uv(Vector2(k[0] / 16.0, k[1] / 7.0))
					st.add_vertex(at.call(k[0], k[1]) - (Vector3(0, .06, 0) if side == 1 else Vector3.ZERO))
	st.generate_normals()
	return st.commit()

static func fleur() -> ArrayMesh:
	## Touffe de cinq fleurs des champs, 1 unité de haut : tiges courbes, feuilles, six pétales, cœur sombre. Matière sans faces cachées.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face := func(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		var n := (c - a).cross(b - a).normalized()
		n = (n if n.y >= 0.0 else -n).lerp(Vector3.UP, .6).normalized()
		for v in [a, b, c]:
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(v)
	for f in 5:
		var a := f * 2.4 + .3
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * .06
		var top := out * (.14 + .07 * (f % 3)) + Vector3.UP * (1.0 - .13 * f)
		var mid := foot.lerp(top, .5) - out * .05
		var across := Vector3(-out.z, 0, out.x) * .012
		var stem := Color(.40, .50, .24)
		face.call(foot - across, mid, foot + across, stem)
		face.call(mid - across, top, mid + across, stem)
		for s in [-1, 1]:
			var root: Vector3 = foot.lerp(mid, .5 if s > 0 else .85)
			face.call(root, root + across * 14.0 * s + Vector3.UP * .16 - out * .02, root + across * 16.0 * s * .5 + Vector3.UP * .03 + out * .03, stem * .85)
		var axis := (Vector3.UP + out * .7).normalized()
		var u := axis.cross(Vector3.RIGHT).normalized()
		var v := axis.cross(u)
		for k in 6:
			var b := TAU * k / 6.0
			var ray := (u * cos(b) + v * sin(b))
			var side := (u * -sin(b) + v * cos(b)) * .036
			var tip := top + ray * .105 + axis * .012
			face.call(top, top + ray * .07 - side + axis * .02, tip, Color.WHITE)
			face.call(top, tip, top + ray * .07 + side + axis * .02, Color(.86, .84, .86))
		face.call(top + axis * .025 + u * .03, top + axis * .025 - u * .02 + v * .028, top + axis * .025 - u * .02 - v * .028, Color(.34, .24, .08))
	return st.commit()

static func petals() -> StandardMaterial3D:
	if not _mats.has("fleur"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = .85
		_mats["fleur"] = m
	return _mats["fleur"]

static func stained(forme := 0) -> ShaderMaterial:
	var id := "vitrail%d" % forme
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = preload("res://kit/rosace.gdshader")
		m.set_shader_parameter("forme", forme)
		_mats[id] = m
	return _mats[id]

static func shroud() -> ArrayMesh:
	## Corps pendu cousu dans sa toile : nuque cassée, épaules, bras liés, pieds joints. Hauteur 1, tête en haut.
	var rings := [[-.5, .0, .0], [-.495, .05, .035], [-.44, .062, .05], [-.3, .075, .06], [-.12, .1, .075], [.02, .115, .085], [.15, .125, .085], [.26, .14, .08],
		[.315, .115, .07], [.345, .05, .045], [.37, .045, .045], [.4, .06, .066], [.445, .066, .074], [.485, .045, .05], [.5, .0, .0]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var at := func(i: int, j: int) -> Vector3:
		var a := TAU * (i % 16) / 16.0
		var y: float = rings[j][0]
		var f := 1.0 + .07 * sin(a * 5.0 + y * 9.0) + .05 * sin(a * 3.0 - y * 23.0)
		var bend := .06 * smoothstep(.33, .45, y)
		return Vector3(cos(a) * rings[j][1] * f + bend, y - bend * .4, sin(a) * rings[j][2] * f)
	for j in rings.size() - 1:
		for i in 16:
			for q in [[i, j], [i + 1, j + 1], [i, j + 1], [i, j], [i + 1, j], [i + 1, j + 1]]:
				st.set_uv(Vector2(q[0] / 16.0, rings[q[1]][0]))
				st.add_vertex(at.call(q[0], q[1]))
	st.generate_normals()
	return st.commit()

static func rock() -> ArrayMesh:
	## Rocher : boule bosselée et cassée, 1 m de côté, posée comme l'ancien caillou (centre à l'origine).
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 1.1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(i: int, j: int) -> Vector3:
		var a := TAU * (i % 11) / 11.0
		var e := PI * (float(j) / 6.0 - 0.5)
		var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
		var k := 0.5 * (1.0 + 0.5 * noise.get_noise_3dv(d * 1.2) + 0.25 * noise.get_noise_3dv(d * 3.4))
		return Vector3(d.x, clampf(d.y, -.8, .82), d.z) * k
	for j in 6:
		for i in 11:
			for q in [[i, j], [i + 1, j + 1], [i, j + 1], [i, j], [i + 1, j], [i + 1, j + 1]]:
				st.add_vertex(at.call(q[0], q[1]))
	st.generate_normals()
	return st.commit()

static func ground(map: Texture2D) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = GROUND
	var m := _setup(ShaderMaterial.new())
	m.shader = sh
	m.set_shader_parameter("carte", map)
	return m

static func pick(kind: String, tint: Color, size: Vector3, indoor := false) -> int:
	## Matière d'une pièce d'après sa forme, sa teinte et sa taille.
	var key := tint.to_html(false)
	if kind in ["auvent", "tente"]:
		return TOILE
	if kind == "cote":
		return ENDUIT
	if kind == "stele":
		return ENDUIT_MOUSSU if tint.g > tint.r else MURET
	if FORCED.has(key):
		return FORCED[key]
	# Mince, large et teint : un tapis posé sur le plancher.
	if kind == "box" and size.y < .045 and minf(size.x, size.z) > .75 and maxf(size.x, size.z) < 6.5 and tint.s > .12:
		return TAPIS
	if kind == "rock":
		return CHAUME if tint.s > .3 else ROCHE
	if kind == "wheel":
		return MADRIER
	if kind in ["arche", "basin"]:
		return MURET
	if kind == "ogive":
		return PLANCHE if tint.s > .2 else CENDRE
	if kind in ["shroud", "auvent"]:
		return TOILE
	if kind == "mound":
		return HERBE if tint.g > tint.r else (TERRE if tint.v < .25 else ROCHE)
	if kind == "cone":
		return ECORCE if size.x < 1.3 and size.y > 2.5 else (ARDOISE if tint.v < .5 else ROUILLE)
	if kind == "prism":
		return PLANCHE if warm_dark(tint) else ENDUIT
	if kind == "roof":
		return TUILE if tint.h < .09 and tint.s > .28 else ARDOISE
	if kind in ["masonry", "drum"]:
		return MURET if tint.get_luminance() > .36 else MOELLON
	if kind == "barrel":
		return PLANCHE
	var sorted := [size.x, size.y, size.z]
	sorted.sort()
	var thin: bool = sorted[1] < .45
	var broad: bool = sorted[1] > 1.4
	var warm: bool = tint.h > .015 and tint.h < .13
	if tint.s < .13:
		if tint.v < .32:
			return ROUILLE if thin else CENDRE
		return ENDUIT if tint.v > .6 else MURET
	if (tint.h > .9 or tint.h < .02) and tint.s > .4:
		return CUIR if tint.v < .5 and not broad else TOILE
	if warm and tint.v < .58:
		if size.y < .25 and broad:
			return PARQUET
		if broad and indoor:
			return PAPIER
		return MADRIER if thin else PLANCHE
	if warm:
		return (ENDUIT if thin == false else MADRIER)
	if broad and indoor:
		return PAPIER
	return ENDUIT_MOUSSU if broad else TOILE

static func warm_dark(tint: Color) -> bool:
	return tint.s > .2 and tint.v < .45

static func custom(kind: String, tint: Color, basis: Basis, indoor := false, dry := false) -> Color:
	var size := basis.get_scale().abs()
	var layer := pick(kind, tint, size, indoor)
	# y : le grand pan de toit descend selon x (1) ou z (0).
	var slope := 1.0 if absf(basis.x.y) > absf(basis.z.y) else 0.0
	return Color(layer, slope, 1.0 if dry or indoor else 0.0, 0)   # b : à l'abri, ni mousse ni pluie

static func shape_of(kind: String) -> int:
	return 1 if kind in ["drum", "barrel", "cone"] else 3 if kind in ["shroud", "basin", "cote"] else (2 if kind in ["prism", "auvent", "tente", "stele"] else 0)

const MAP_SIZE := 800
static func paths_map(world: GDScript, extra: Array = []) -> ImageTexture:
	## Carte du sol, 1 pixel par mètre : R sentiers, G clairières, B champs, A terre brûlée.
	var img := Image.create_empty(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for k in world.ZONES:
		var z: Array = world.ZONES[k]
		_stroke(img, z[2], z[0], 1.5, 0)
	for e in extra:
		_stroke(img, e[0], e[1], e[2], e[3])
	for f: Transform3D in world.house_frames():
		_stroke(img, f * Vector3(0, 0, -2.2), f * Vector3(0, 0, 2.2), 3.4, 1)
	_stroke(img, Vector3(-4, 0, 46), Vector3(4, 0, 46), 6.0, 1)
	return ImageTexture.create_from_image(img)

static func _stroke(img: Image, a: Vector3, b: Vector3, radius: float, channel: int) -> void:
	var h := MAP_SIZE * 0.5
	var p := Vector2(a.x, a.z)
	var q := Vector2(b.x, b.z)
	var r := radius + 2.0
	for y in range(maxi(0, int(minf(p.y, q.y) - r + h)), mini(MAP_SIZE, int(maxf(p.y, q.y) + r + h) + 1)):
		for x in range(maxi(0, int(minf(p.x, q.x) - r + h)), mini(MAP_SIZE, int(maxf(p.x, q.x) + r + h) + 1)):
			var t := Vector2(x + .5 - h, y + .5 - h)
			var d := t.distance_to(Geometry2D.get_closest_point_to_segment(t, p, q))
			var v := 1.0 - smoothstep(radius - .6, radius + 1.6, d)
			if v > 0.0:
				var c := img.get_pixel(x, y)
				c[channel] = maxf(c[channel], v)
				img.set_pixel(x, y, c)

static func dress_ground(world: Node3D, extra: Array = []) -> void:
	## Remplace la matière du grand plan de sol.
	for child in world.get_children():
		if child is MeshInstance3D and child.name != "LaVive":
			var mi := child as MeshInstance3D
			if mi.mesh and mi.mesh.get_surface_count() > 0 and mi.mesh.get_aabb().size.x > 300.0:
				mi.mesh.surface_set_material(0, ground(paths_map(world.get_script(), extra)))
