// Ouverture de fumée entre l'œil et la Malnuit : les murs s'effacent devant elle.
// spectre : xyz position dans le monde, w rayon (0 : fermé).
global uniform vec4 spectre;
float coupe_bruit(vec2 p){return fract(52.9829189*fract(dot(p,vec2(0.06711056,0.00583715))));}
// Renvoie 0 loin du trou, 1 dedans. v : position du fragment dans l'espace de la vue.
float coupe(vec3 v, vec3 g, float r){
	if(r<=0.01||-v.z>-g.z-0.45) return 0.0;
	vec2 a=v.xy/max(-v.z,0.05);
	vec2 b=g.xy/max(-g.z,0.05);
	float k=max(-g.z,0.6);
	float ang=atan(a.y-b.y,a.x-b.x);
	float bord=r*(1.0+0.07*sin(ang*5.0+TIME*0.7)+0.05*sin(ang*11.0-TIME*1.1));
	return 1.0-smoothstep(bord*0.72,bord,length((a-b)*vec2(0.8,1.0))*k);
}

// Tranche : la pièce où se trouve la Malnuit est une boîte (centre + lacet, demi-tailles + marche).
// Tout ce qui est entre l'œil et l'entrée de la boîte s'efface, comme une maison de poupée.
global uniform vec4 tranche_c;
global uniform vec4 tranche_d;
vec3 tranche_loc(vec3 w){
	vec3 p=w-tranche_c.xyz; float s=sin(tranche_c.w),c=cos(tranche_c.w);
	return vec3(c*p.x-s*p.z,p.y,s*p.x+c*p.z);
}
bool tranche(vec3 w,vec3 oeil){
	if(tranche_d.w<.5) return false;
	vec3 o=tranche_loc(oeil), d=tranche_loc(w)-o, h=tranche_d.xyz;
	if(all(lessThan(abs(o),h))) return false;
	// Du côté par lequel l'œil est sorti, tout le pan de mur disparaît, pas seulement la découpe de la pièce.
	vec3 l=o+d;
	if(abs(o.x)>h.x&&l.x*sign(o.x)>h.x-.2||abs(o.z)>h.z&&l.z*sign(o.z)>h.z-.2) return true;
	vec3 i=1./(abs(d)+1e-5)*(step(0.,d)*2.-1.);
	vec3 a=(-h-o)*i,b=(h-o)*i;
	vec3 mi=min(a,b),ma=max(a,b);
	float e=max(max(mi.x,mi.y),mi.z),s=min(min(ma.x,ma.y),ma.z);
	return e<s&&e>.995;
}

// Vu du dehors, ce qui est au-dessus ou au-dessous de la pièce reste dans le noir.
float hors_tranche(vec3 w,vec3 oeil){
	if(tranche_d.w<.5) return 0.;
	vec3 o=tranche_loc(oeil),l=tranche_loc(w),h=tranche_d.xyz;
	if(abs(o.x)<h.x&&abs(o.z)<h.z) return 0.;
	return max(smoothstep(h.y,h.y+.05,l.y),smoothstep(h.y+.02,h.y+.12,-l.y));
}
