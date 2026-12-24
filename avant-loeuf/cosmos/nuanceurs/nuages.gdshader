shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled;
// Nappe de nuages au-dessus de la croûte ; les ondes de choc la creusent et la roulent.
#include "commun.gdshaderinc"
uniform samplerCube divers : filter_linear_mipmap; uniform samplerCube bruits : filter_linear_mipmap;
uniform vec4 impacts[24]; uniform int nb = 0; uniform vec4 ondes[4];
uniform vec3 soleil = vec3(.5, .4, .7); uniform float vent = 0.0; uniform float reste = 1.0; uniform vec4 faible = vec4(0.0);
varying vec3 v_d; varying vec3 v_v; varying float v_t;
void vertex() { v_d = normalize(VERTEX); float t = 0.0; for (int i = 0; i < nb; i++) { t = max(t, clamp((impacts[i].w * .92 - distance(v_d, impacts[i].xyz)) * 9.0, 0.0, 1.0)); } v_t = t; v_v = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 d = normalize(v_d), v = normalize(v_v); vec3 l = d; float bo = 0.0; float niv = niveau(d);
	for (int i = 0; i < 4; i++) { float g = ondes[i].w; if (g >= 0.0) { vec3 e = d - ondes[i].xyz; float r = length(e); float x = (r - g * .62) * 13.0; float f = exp(-g * 1.05); l -= e / max(r, .01) * exp(-x * x) * .10 * f; bo += (exp(-x * x * 1.6) * 1.1 - exp(-(x + 1.7) * (x + 1.7) * .5) * .9) * f; } }
	float n0 = lis(divers, autour_y(l, vent), niv).g; vec3 b = lis(bruits, autour_y(l, -vent * .6), niv).rgb; float voile = smoothstep(.52, .95, b.r * .75 + b.g * .40) * .34; float a = clamp(pow(n0, .8) * (1.05 + .7 * (b.r - .5)) + (b.g - .55) * .35 * smoothstep(.02, .3, n0) + voile, 0.0, 1.0); a = a * a * (1.6 - .6 * a);
	a = clamp(a + bo * (.35 + .6 * b.r), 0.0, 1.0) * (1.0 - v_t * (.75 + .25 * b.r)) * reste * (1.0 - .8 * faible.w * smoothstep(.24, .08, distance(d, faible.xyz)));
	float h = dot(d, soleil), nv = max(dot(d, v), 0.0); vec3 e2 = d + (soleil - d * h) * .010; float om = lis(divers, autour_y(e2, vent), niv).g; float vol = clamp(.86 + (n0 - om) * 1.5, .35, 1.25);
	float jo = smoothstep(-.06, .30, h); vec3 lum = mix(vec3(1.0, .36, .13), vec3(1.0, .97, .93), smoothstep(-.02, .34, h)); vec3 c = lum * jo * (.30 + .95 * max(h, 0.0)) * vol * 1.75 + vec3(.012, .017, .030);
	float vo = 1.0 - exp(-.045 / (nv + .16)); c = mix(c, vec3(.34, .56, 1.0) * jo * 1.1, vo * .75);
	ALBEDO = c; ALPHA = a * smoothstep(.0, .12, nv) * .97;
}
