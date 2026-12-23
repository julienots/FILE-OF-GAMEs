shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled, depth_draw_never;
#include "ciel.gdshaderinc"
uniform sampler2D nuages : filter_linear_mipmap, repeat_enable;
global uniform float nuit;
varying vec3 dir;
float hs(vec3 p){ return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void vertex(){ dir = VERTEX; }
void fragment(){
	vec3 d = normalize(dir); float y = max(d.y, 0.0); vec3 c = ciel_photo(d); float or_ = ciel_mix.w;
	float n = 1.0 - clamp(ciel_mix.x + ciel_mix.y + ciel_mix.z, 0.0, 1.0);
	if (n > 0.01) { c += n * mix(vec3(0.075, 0.108, 0.190), vec3(0.026, 0.042, 0.096), pow(y, 0.6));
		vec3 V = normalize(vec3(0.55, 0.35, 0.76)); float vl = dot(d, V); vec2 vu = vec2(atan(d.x, d.y), vl) * vec2(0.9, 1.6); float vo = exp(-vl * vl * 26.0) * (0.35 + 1.3 * texture(nuages, vu * 0.6).r) * smoothstep(0.42, 0.62, texture(nuages, vu * 1.7 + 0.4).r * 0.6 + 0.3); c += n * vo * vec3(0.105, 0.115, 0.165) * smoothstep(0.02, 0.3, d.y); // Voie lactée
		vec3 g = d * 170.0, q = floor(g); float e = step(0.9965, hs(q)); float r = length(fract(g) - 0.5); float br = e * smoothstep(0.42, 0.05, r) * smoothstep(0.02, 0.25, d.y); c += n * br * mix(vec3(0.7, 0.82, 1.0), vec3(1.0, 0.86, 0.7), hs(q + 7.0)) * (0.8 + 2.6 * pow(hs(q + 3.0), 3.0)) * (0.8 + 0.2 * sin(TIME * 3.0 + q.x));
		vec3 L = normalize(vec3(-0.45, 0.5, -0.55)); float a = dot(d, L); float lu = smoothstep(0.99895, 0.99915, a); vec3 T = normalize(cross(L, vec3(0, 1, 0))), B = cross(T, L); vec2 m = vec2(dot(d, T), dot(d, B)) * 12.0; float cr = texture(nuages, m * 0.55 + 0.3).r; c += n * (vec3(0.95, 0.94, 0.90) * lu * mix(0.55, 1.35, smoothstep(0.35, 0.6, cr)) + vec3(0.30, 0.36, 0.48) * pow(max(a, 0.0), 90.0) * 0.30); }
	if (d.y > 0.008) { // cumulus en mouvement, éclairés par le soleil
		vec2 u = d.xz / (d.y + 0.16); float a = texture(nuages, u * 0.085 + TIME * 0.0006).r * 0.60 + texture(nuages, u * 0.23 - TIME * 0.0009).r * 0.28 + texture(nuages, u * 0.71 + TIME * 0.0016).r * 0.12; vec2 s2 = soleil.xz * 0.035; float b = texture(nuages, (u + s2 * 3.0) * 0.085 + TIME * 0.0006).r * 0.60 + texture(nuages, (u + s2 * 3.0) * 0.23 - TIME * 0.0009).r * 0.28 + 0.06;
		float se = mix(0.565, 0.30, or_); float m = smoothstep(se, se + 0.16, a) * smoothstep(0.01, 0.14, d.y); float ecl = clamp(0.62 + (a - b) * 5.0, 0.25, 1.15); float bd = 1.0 - smoothstep(se + 0.05, se + 0.30, a) * 0.45; float so = max(dot(d, soleil), 0.0);
		vec3 jourc = mix(vec3(0.58, 0.64, 0.74), vec3(1.42, 1.38, 1.30), ecl * bd); vec3 soirc = mix(vec3(0.30, 0.25, 0.34), vec3(1.25, 0.62, 0.38), ecl * bd * (0.35 + 0.65 * so)); vec3 k = jourc * ciel_mix.x + soirc * (ciel_mix.y + ciel_mix.z * 0.8) + vec3(0.075, 0.095, 0.145) * n * (0.5 + ecl); k += vec3(1.0, 0.8, 0.55) * pow(so, 24.0) * bd * (1.0 - n) * 0.7;
		k = mix(k, vec3(0.13, 0.145, 0.17) * (0.45 + ecl * 0.8) * (0.25 + 0.75 * (1.0 - n)), or_); c = mix(c, k, m * mix(0.86, 0.97, or_)); }
	float s = max(dot(d, soleil), 0.0); c += vec3(1.0, 0.92, 0.78) * (smoothstep(0.99985, 0.99994, s) * 9.0 + pow(s, 1400.0) * 1.6) * (ciel_mix.x + ciel_mix.z * 0.4) * (1.0 - or_);
	c = mix(c, ciel_ho.rgb, smoothstep(0.035, -0.01, d.y)); ALBEDO = c;
}
