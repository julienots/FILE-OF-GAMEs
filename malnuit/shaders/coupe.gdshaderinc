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
