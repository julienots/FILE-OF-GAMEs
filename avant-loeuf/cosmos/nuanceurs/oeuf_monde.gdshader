shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// L'oeuf : une coquille pâle qui devient translucide, et dedans des galaxies s'allument. Même membrane, mêmes vaisseaux, même rouge que dans le film du début.
#include "commun.gdshaderinc"
uniform sampler2D ga : filter_linear_mipmap, repeat_disable; uniform sampler2D gb : filter_linear_mipmap, repeat_disable; uniform sampler2D gc : filter_linear_mipmap, repeat_disable; uniform samplerCube bruits : filter_linear_mipmap; uniform samplerCube craquelures : filter_linear_mipmap; uniform samplerCube champ : filter_linear_mipmap;
uniform float x = 0.0; uniform float coeur = 0.0; uniform vec3 cle = vec3(-.5, .6, .6); uniform vec3 taille = vec3(4.9, 6.5, 4.9);
varying vec3 v_l; varying vec3 v_o; varying vec3 v_n; varying vec3 v_w;
void vertex() { v_l = VERTEX; v_o = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; v_n = NORMAL; v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 disque(sampler2D s, vec3 o, vec3 d, vec3 c, vec3 n, float r, float a, float f) {
	if (f <= 0.0) return vec3(0.0); vec3 u = normalize(cross(n, vec3(.3, .1, .9))), w = cross(n, u); float k = dot(d, n); float t = dot(c - o, n) / (abs(k) < .03 ? .03 : k); vec3 p = o + d * t - c; vec2 q = vec2(dot(p, u), dot(p, w)) / r; float ca = cos(a), sa = sin(a); q = vec2(ca * q.x - sa * q.y, sa * q.x + ca * q.y); float m = max(abs(q.x), abs(q.y)); vec3 h = c - o; float pr = length(h - d * dot(h, d)) / r; vec3 b = vec3(1.0, .80, .55) * (exp(-pr * 13.0) * 1.8 + exp(-pr * 42.0) * 5.0);
	vec3 g = m < 1.0 ? lin(textureLod(s, q * .5 + .5, 1.0).rgb) * 2.6 * smoothstep(.02, .22, abs(k)) : vec3(0.0); return (g + b) * f;
}
void fragment() {
	vec3 n = normalize(v_n), v = normalize(CAMERA_POSITION_WORLD - v_w), d = normalize(v_l - v_o), s = normalize(v_l); float nv = clamp(dot(n, normalize(v_o - v_l)), 0.0, 1.0); float niv = niveau(s); vec3 b = lis(bruits, s, niv), c2 = lis(craquelures, s, niv), b3 = lis(bruits, s.zxy, niv + 1.0);
	float e0 = smoothstep(.38, 1.0, x);
	// Coquille : crème, piquée, mate, un peu satinée
	vec3 nn = normalize(n + (b.rgb - .5) * .05 + (c2.b - .5) * .05); float l1 = max(dot(nn, normalize(cle)), 0.0), l2 = pow(1.0 - nv, 3.0); vec3 co = mix(vec3(.70, .56, .44), vec3(.88, .79, .68), b.r); co *= 1.0 - .42 * smoothstep(.86, .99, b3.g) * smoothstep(.45, .7, b3.r) * (1.0 - e0); co *= .93 + .12 * c2.b; vec3 ext = co * (vec3(.80, .88, 1.0) * l1 * .62 + .018) + vec3(.62, .76, 1.0) * l2 * .34 * smoothstep(-.6, .5, n.y + n.x * .4); ext += vec3(.8, .9, 1.0) * pow(max(dot(nn, normalize(normalize(cle) + normalize(v_o - v_l))), 0.0), 40.0) * .10;
	// Dedans
	float e = e0; float i1 = smoothstep(.42, .60, x), i2 = smoothstep(.52, .70, x), i3 = smoothstep(.60, .78, x), i4 = smoothstep(.68, .86, x), i5 = smoothstep(.74, .92, x), i6 = smoothstep(.80, .98, x), i7 = smoothstep(.84, 1.0, x); float t = TIME * .035; vec3 o = v_l; vec3 dr = normalize(mix(d, -n, .10)); vec3 g = vec3(0.0);
	g += disque(ga, o, dr, vec3(.3, .5, .2), normalize(vec3(.35, .85, -.62)), 3.1, t, i1 * (1.0 + .5 * coeur)); g += disque(gb, o, dr, vec3(-1.9, 2.7, .8), normalize(vec3(-.6, .4, .7)), 1.35, -t * 1.7, i2); g += disque(gc, o, dr, vec3(1.7, -2.6, -.6), normalize(vec3(.5, .3, .8)), 1.6, t * 1.4, i3); g += disque(gb, o, dr, vec3(-1.8, -2.2, -1.4), normalize(vec3(.1, .97, .25)), 1.1, t * 2.0, i4); g += disque(ga, o, dr, vec3(1.9, 2.4, -1.2), normalize(vec3(.7, .1, .7)), 1.0, -t * 2.2, i5); g += disque(gc, o, dr, vec3(.2, 4.4, .4), normalize(vec3(.2, .6, .8)), .75, t * 2.6, i6); g += disque(ga, o, dr, vec3(-.2, -4.6, .3), normalize(vec3(-.4, .8, .4)), .8, -t * 2.4, i7);
	// Les plus lointaines tapissent le fond de la coquille
	vec3 oq = o / taille, dq = dr / taille; vec3 fo = normalize(oq - dq * 2.0 * dot(oq, dq) / dot(dq, dq)); vec3 et = lis(champ, fo, niveau(fo)); g += et * et * 1.9 * e;
	// La lumière du dedans traverse la membrane : rouge chaud au bord, dorée au centre, vaisseaux en ombre
	float ve = smoothstep(.78, .97, b.g) * .75 + smoothstep(.86, 1.0, b3.g) * .45; float ch = e * (.80 + .28 * coeur); float ce = pow(nv, 1.7) * (.40 + .75 * b.r); vec3 pe = mix(vec3(.42, .018, .008), vec3(1.0, .30, .070), clamp(ce, 0.0, 1.0)); pe = mix(pe, vec3(1.0, .56, .22), pow(nv, 4.0) * .55 * b.r * 1.6); pe = mix(pe, pe * vec3(.40, .07, .06), ve * .85); pe *= .84 + .32 * c2.b; float voir = smoothstep(.10, .75, nv);
	vec3 inn = pe * ch * (.42 + .55 * nv) + g * .80 * mix(vec3(1.0, .60, .38), vec3(1.0, .95, .92), voir) * voir * (1.0 - .45 * ve) * 1.15; vec3 col = ext * mix(1.0, .30, e) + inn;
	// Tout à la fin, quelqu'un toque de l'intérieur : les fissures du film du début, vues du dehors
	float av = smoothstep(.90, 1.0, x); if (av > 0.0) {
		vec3 k0 = normalize(vec3(.72, .42, -.60)); vec3 ku = normalize(cross(vec3(0, 1, 0), k0)), kv = cross(k0, ku); vec2 q = vec2(dot(s, ku), dot(s, kv)); float l = length(q); float R = .42 * av;
		if (dot(s, k0) > 0.0 && l < R * 1.4) { vec3 bl = lis(bruits, s, niv + 3.0); float an = atan(q.y, q.x) + (bl.r - .5) * 1.1; float pas = l * 26.0; float cas = mix(hasard(floor(pas)), hasard(floor(pas) + 1.0), fract(pas)) - .5; an += cas * .42 * smoothstep(.01, .06, l); float kk = floor(an / 6.2832 * 7.0 + .5); float ec = abs(sin((an - kk * 6.2832 / 7.0) * .5)) * 2.0 * l; float lo = R * (.50 + .75 * hasard(mod(kk + 7.0, 7.0) + 3.0)); float la = .0075 * smoothstep(lo, 0.0, l) + fwidth(l) * .8; float f = smoothstep(la, la * .25, ec) * smoothstep(lo, lo * .6, l); col *= 1.0 - .55 * smoothstep(la * 3.5, la, ec) * smoothstep(lo, lo * .7, l); col += vec3(1.0, .50, .20) * (exp(-ec * 55.0) * .30 * smoothstep(lo * 1.2, 0.0, l) + exp(-l * 12.0) * .35 * av) * (.8 + .4 * coeur); col = mix(col, vec3(1.0, .93, .80) * 1.5, f); }
	}
	ALBEDO = col;
}
