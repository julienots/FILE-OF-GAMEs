shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// Le Soleil : cellules de granulation qui bouillonnent, filaments, taches, bord assombri et rougi. `x` : il s'aplatit, s'étire, disparaît.
#include "commun.gdshaderinc"
#include "aspire.gdshaderinc"
uniform samplerCube bruits : filter_linear_mipmap; uniform samplerCube craquelures : filter_linear_mipmap; uniform vec4 foyer = vec4(0, 1, 0, 0); uniform float x = 0.0; uniform float feu = 1.0;
varying vec3 v_d; varying vec3 v_n; varying vec3 v_w; varying float v_k;
vec3 plat(vec3 w) { vec3 a = normalize(gueule - centre + vec3(1e-4)); vec3 q = w - centre; float l = dot(q, a); float e = smoothstep(0.0, .28, x); return centre + (q - a * l) * mix(1.0, 1.16, e) + a * l * mix(1.0, .42, e); }
void vertex() {
	mat3 M = mat3(MODEL_MATRIX); vec3 c = MODEL_MATRIX[3].xyz; vec3 n = normalize(M * VERTEX); float hb = textureLod(bruits, autour_y(normalize(VERTEX), TIME * .01), 3.0).r - .5; float k, z; vec3 p = aspire(plat(c + n * rayon * (1.0 + hb * .012)), k);
	if (x > 0.0) { vec3 a = normalize(cross(n, abs(n.y) < .9 ? vec3(0, 1, 0) : vec3(1, 0, 0))); vec3 b = cross(n, a); vec3 q = cross(aspire(plat(c + normalize(n + a * .03) * rayon), z) - p, aspire(plat(c + normalize(n + b * .03) * rayon), z) - p); q = dot(q, q) > 1e-9 ? normalize(q) : n; n = dot(q, n) < 0.0 ? -q : q; }
	v_d = normalize(VERTEX); v_n = n; v_w = p; v_k = k; VERTEX = p; POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	vec3 d = normalize(v_d), v = normalize(CAMERA_POSITION_WORLD - v_w); float niv = niveau(d); float nv = clamp(dot(normalize(v_n), v), 0.0, 1.0); float t = TIME * .055; float f1 = fract(t), f2 = fract(t + .5); vec3 g = lis(bruits, autour_y(d, TIME * .003), niv + 2.0) - .5; vec3 l = (g - d * dot(g, d)) * .16;
	vec3 a = lis(bruits, normalize(d + l * f1), niv), b = lis(bruits, normalize(d.yzx + l.yzx * f2), niv); float w = abs(f1 * 2.0 - 1.0); float cel = mix(a.b, b.b, w), fil = mix(a.g, b.g, w), nua = mix(a.r, b.r, w); vec3 c2 = lis(bruits, normalize(d.zxy + l.zxy * f1 * .5), niv);
	float actif = smoothstep(.55, .85, lis(bruits, autour_y(d.yxz, .4), niv).r) * smoothstep(.75, .35, abs(d.y)); float T = .20 + .30 * cel + .30 * (fil - .5) + .26 * (nua - .5) + .14 * (c2.b - .5) + .42 * actif * smoothstep(.35, .9, fil);
	float ta = smoothstep(.76, .97, lis(bruits, normalize(autour_y(d.zyx, 1.1) + l * .10), niv).r) * smoothstep(.65, .3, abs(d.y)); T *= 1.0 - .78 * ta; float fs = smoothstep(.75, .97, c2.g) * smoothstep(.5, .25, nua); T -= fs * .20;
	float e = distance(d, foyer.xyz); float fo = foyer.w * exp(-e * e * 38.0); T += fo * (.5 + .9 * fil); T += foyer.w * .35 * exp(-pow((e - .32 * (1.0 - foyer.w)) * 18.0, 2.0));
	float bo = pow(nv, .42); T = T * mix(.52, 1.0, bo) + pow(1.0 - nv, 7.0) * .30; T *= feu; T += smoothstep(.15, 1.0, v_k) * .15;
	vec3 c = mix(vec3(.10, .004, .0), vec3(1.05, .17, .008), smoothstep(.02, .36, T)); c = mix(c, vec3(2.1, .86, .15), smoothstep(.30, .68, T)); c = mix(c, vec3(3.4, 2.3, 1.05), smoothstep(.66, 1.20, T)); ALBEDO = c * (.35 + .85 * feu);
}
