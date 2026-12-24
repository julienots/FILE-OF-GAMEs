shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// Sous la croûte : la braise d'abord, puis le jaune, liquide et translucide. +Y local regarde la gueule.
#include "commun.gdshaderinc"
uniform samplerCube bruits : filter_linear_mipmap; uniform samplerCube craquelures : filter_linear_mipmap;
uniform vec3 soleil = vec3(.5, .4, .7);            // dans le repère du jaune
uniform float ouvert = 0.0; uniform float chaleur = 0.0; uniform float bu = 0.0; uniform float loin = 200.0; uniform float tire = 0.0;
varying vec3 v_d; varying vec3 v_n; varying vec3 v_v; varying float v_k;
float R() { return mix(94.0, 79.0, smoothstep(0.0, .7, ouvert)) * pow(max(1.0 - bu * .985, .004), .3333); }
vec3 forme(vec3 d) {
	float r = R(); float t = TIME * .10; float n1 = textureLod(bruits, autour_y(d, t), 3.5).r - .5, n2 = textureLod(bruits, autour_y(d.yzx, -t * 1.7), 3.0).r - .5; float am = smoothstep(.1, 1.0, ouvert);
	r += (n1 * 11.0 + n2 * 4.0) * am * (r / 79.0) + sin(d.y * 7.0 - TIME * 1.3) * .7 * am;
	float c0 = mix(.94, .30, sqrt(clamp(bu, 0.0, 1.0))); float k = clamp((d.y - c0) / (1.0 - c0), 0.0, 1.0); float creux = exp(-pow((d.y - c0) * 5.0, 2.0)) * tire * (.06 + .22 * bu); r *= 1.0 - creux;
	vec3 p = d * r; float e = tire * smoothstep(0.0, .06, k); float av = pow(k, .85); float cou = .035 + .30 * pow(1.0 - k, 2.6); float tor = TIME * -3.0 + k * 9.0; vec2 ser = vec2(sin(tor), cos(tor)) * .5 * k * (1.0 - k) * 4.0;
	p.y = mix(p.y, mix(p.y, loin, av), e); p.xz = mix(p.xz, p.xz * cou * (1.0 + .22 * sin(k * 34.0 - TIME * 9.0)) + ser * 2.0, e); p.y += smoothstep(.72, 1.0, bu) * (loin - p.y); p.xz *= 1.0 - smoothstep(.86, 1.0, bu); return p;
}
void vertex() {
	vec3 d = normalize(VERTEX); vec3 a = normalize(abs(d.y) < .99 ? cross(vec3(0, 1, 0), d) : vec3(1, 0, 0)); vec3 b = cross(d, a); float e = .035; vec3 p = forme(d); vec3 n = cross(forme(normalize(d + b * e)) - p, forme(normalize(d + a * e)) - p); n = length(n) > 1e-6 ? normalize(n) : d; if (dot(n, d) < 0.0) n = -n;
	v_d = d; v_n = n; v_k = tire * smoothstep(.0, 1.0, bu); VERTEX = p; NORMAL = n; v_v = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - p;
}
void fragment() {
	vec3 d = normalize(v_d), n = normalize(v_n), v = normalize(v_v); float niv = niveau(d); vec3 b1 = lis(bruits, autour_y(d, TIME * .02), niv).rgb, b2 = lis(bruits, autour_y(d.zxy, -TIME * .027), niv).rgb; vec3 cr = lis(craquelures, d.yzx, niv).rgb;
	n = normalize(n + (vec3(b1.r, b2.r, b1.g) - .5) * mix(.10, .035, ouvert)); float nv = clamp(dot(n, v), 0.0, 1.0), nl = dot(n, soleil);
	// Lave : croûte sombre, veines qui roulent
	float ve = smoothstep(.42, .95, b1.g * .6 + b2.g * .6); float T = clamp(.20 + .32 * chaleur + ve * .55 + .25 * smoothstep(.5, .95, cr.r), 0.0, 1.0); vec3 lave = braise(T) * (.55 + .7 * chaleur) * (.6 + .6 * b2.r);
	// Jaune : le Soleil le traverse, le bord s'assombrit en orange, la membrane brille
	float tr = clamp(nl * .60 + .40, 0.0, 1.0); float ma = b1.r * .6 + b2.r * .4; vec3 j = mix(vec3(.30, .035, .001), vec3(.98, .36, .012), tr); j = mix(j, vec3(1.05, .52, .035), pow(tr, 2.5) * (.35 + .65 * ma));
	j += vec3(.95, .34, .012) * pow(1.0 - nv, 2.4) * (.20 + .55 * tr); j *= .80 + .40 * ma; j = mix(j, j * vec3(.92, .62, .35), smoothstep(.55, 1.0, b2.g) * .35);
	vec3 h = normalize(soleil + v); float nh = max(dot(n, h), 0.0); float fr = .04 + .96 * pow(1.0 - nv, 5.0); j += vec3(1.0, .96, .88) * (pow(nh, 320.0) * 3.4 + pow(nh, 42.0) * .30) * smoothstep(-.1, .2, nl); j += vec3(.55, .62, .85) * fr * .30;
	ALBEDO = mix(lave, j, smoothstep(.05, .75, ouvert));
}
