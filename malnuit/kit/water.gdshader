shader_type spatial;
// Eau noire : rives irrégulières, rides poussées par le vent, ciel reflété aux angles rasants, écume de vase.
// forme 0 : nappe rectangulaire (instance), 1 : disque ou maillage libre, 2 : rivière (UV.x en travers).
global uniform float wind;
global uniform vec4 ciel : source_color;
uniform int forme = 0;
uniform vec3 fond : source_color = vec3(.035, .06, .06);
uniform vec3 vase : source_color = vec3(.17, .14, .1);
varying vec3 w;
varying vec2 local;
varying vec2 demi;
varying vec2 bord;
float h2(vec2 p){ p = fract(p * vec2(.1031, .1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f);
	return mix(mix(h2(i), h2(i+vec2(1,0)), f.x), mix(h2(i+vec2(0,1)), h2(i+vec2(1,1)), f.x), f.y); }
float ride(vec2 p, float t){
	vec2 pousse = forme == 2 ? vec2(0., -1.4) : vec2(.25, .12);
	return vn(p*1.7 + pousse*t) * .55 + vn(p*4.3 - pousse.yx*t*.8 + 7.) * .3 + vn(p*9.1 + pousse*t*1.6) * .15; }
void vertex(){
	w = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	vec2 s = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	local = VERTEX.xz * s;
	demi = s * .5;
	bord = UV;
}
void fragment(){
	float d = 3.;
	float irr = vn(w.xz * .55) * .7 + vn(w.xz * 1.9) * .3;
	if (forme == 0) {
		float m = min(demi.x, demi.y);
		float r = m * .55;
		vec2 q = abs(local) - demi + r;
		d = -(length(max(q, 0.)) + min(max(q.x, q.y), 0.) - r) - irr * min(m * .5, 1.8);
	} else if (forme == 2) {
		d = (.5 - abs(bord.x - .5)) * 10. - irr * 1.5;
	}
	if (d < 0.) discard;
	float force = forme == 2 ? .13 + .16 * wind : .014 + .05 * wind;   // eau morte : un miroir à peine troublé
	float e = .09;
	float a = ride(w.xz, TIME), bx = ride(w.xz + vec2(e, 0.), TIME), bz = ride(w.xz + vec2(0., e), TIME);
	float loin = 1. - smoothstep(6., 38., -VERTEX.z);
	vec3 n = normalize(vec3((a - bx) / e * force * loin, 1., (a - bz) / e * force * loin));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.)).xyz);
	float fres = .03 + .97 * pow(1. - clamp(dot(NORMAL, VIEW), 0., 1.), 4.);
	float profond = smoothstep(0., 1.3, d);
	float ecume = smoothstep(.62, .72, vn(w.xz * .8 + 3.) * .7 + vn(w.xz * 5.) * .3) * (forme == 2 ? 0. : 1.);
	float mousse = forme == 2 ? smoothstep(.7, .8, a) * smoothstep(.55, .8, vn(vec2(w.x * 2.2, w.z * .5 + TIME * 1.1))) : 0.;
	vec3 col = mix(vase * .5, fond, profond);
	col = mix(col, vec3(.07, .085, .035), ecume * .75);
	ALBEDO = col + mousse * .28;
	EMISSION = ciel.rgb * fres * (1. - ecume * .8) * .85;
	ROUGHNESS = mix(.12, .75, max(ecume, 1. - profond));
	SPECULAR = .55;
}
