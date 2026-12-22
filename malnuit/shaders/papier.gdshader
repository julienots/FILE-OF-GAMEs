shader_type canvas_item;
// Un registre ouvert : papier chiffon, pliure, bords mangés.
uniform vec2 taille=vec2(1100.,660.);
float h(vec2 p){vec3 a=fract(vec3(p.xyx)*.1031);a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);}
float n(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
float fb(vec2 p){return n(p)*.5+n(p*2.1)*.28+n(p*4.3)*.14+n(p*9.1)*.08;}
void fragment(){
	vec2 p=UV*taille;
	float d=min(min(p.x,taille.x-p.x),min(p.y,taille.y-p.y));
	float bord=d-10.*fb(p*.03)-6.*fb(p*.12);
	float a=smoothstep(0.,2.,bord);
	float f=fb(p*.008);
	vec3 c=mix(vec3(.80,.72,.57),vec3(.90,.84,.70),f);
	c*=.93+.09*n(p*vec2(.9,.35))+.03*h(floor(p));
	c*=mix(.52,1.,smoothstep(0.,60.,bord+20.*f));
	float m=abs(p.x-taille.x*.5);
	c*=1.-.55*exp(-m/14.)-.18*exp(-m/70.);
	float tache=smoothstep(.66,.74,fb(p*.011+31.));
	c=mix(c,c*vec3(.82,.70,.52),tache*.6);
	COLOR=vec4(c*.92,a);
}
