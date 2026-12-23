shader_type spatial;
render_mode cull_disabled;
// Ornements d'immeubles vus de près. COLOR.r × 15 : matière ; COLOR.g : tirage propre à la pièce ; COLOR.b : ombre. UV en mètres. INSTANCE_CUSTOM = celui de la façade.
#include "ciel.gdshaderinc"
uniform sampler2DArray matieres : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform float nuit;
varying vec3 wp;
varying vec3 wn;
varying flat vec4 cu;
varying flat vec3 co;
varying float bas;
void vertex(){ cu = INSTANCE_CUSTOM; co = COLOR.rgb; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); bas = VERTEX.y; }
void fragment(){
	int m = int(co.r * 15.0 + 0.5); float s = floor(cu.r * 5.0 + 0.5); vec2 u = UV; vec3 n = normalize(wn), V = normalize(CAMERA_POSITION_WORLD - wp); if (dot(n, V) < 0.0) n = -n; float dist = length(VERTEX);
	vec2 dx = dFdx(u), dy = dFdy(u); float px = length(dx) + length(dy); float g = texture(bruit, u * 0.07 + co.g).r; float mp = mix(0.80, 1.22, fract(cu.g * 7.31));
	vec3 c = vec3(0.5), em = vec3(0.0); float ro = 0.7, me = 0.0; bool trou = false;
	float la = m == 6 || m == 1 ? 9.0 : 8.0; vec2 ut = abs(n.y) > 0.6 ? wp.xz : u; vec3 t = textureGrad(matieres, vec3(ut / 3.2, la), dx / 3.2, dy / 3.2).rgb;
	if (m == 0) c = t * (s < 1.5 ? vec3(1.10, 1.02, 0.91) : s < 2.5 ? vec3(1.55, 1.50, 1.38) : s < 4.5 ? vec3(1.18, 1.14, 1.06) : vec3(0.9)) * mp;
	else if (m == 10) c = t * vec3(1.42, 1.32, 1.16) * mix(0.9, 1.1, co.g * 0.4 + 0.3);
	else if (m == 6) c = t * vec3(1.15, 1.15, 1.13) * mp;
	else if (m == 1) { c = vec3(0.030, 0.032, 0.035); ro = 0.42; }
	else if (m == 2) { float j = smoothstep(0.03, 0.0, abs(fract(u.x / 0.62) - 0.5) - 0.46); c = vec3(0.115, 0.125, 0.14) * (0.75 + 0.5 * g) * mix(0.6, 1.0, j); ro = 0.42; me = 0.4; }
	else if (m == 3) { float al = step(0.55, co.g); vec3 r = reflect(-V, n); vec3 ci = ciel_photo(vec3(r.x, max(r.y, 0.0), r.z)) * (1.0 - nuit * 0.9); float f = mix(0.12, 1.0, pow(1.0 - clamp(dot(n, V), 0.0, 1.0), 4.0)); c = vec3(0.03, 0.034, 0.038); em = ci * f * 0.8 + vec3(1.0, 0.68, 0.38) * 0.55 * al * nuit; ro = 0.08; }
	else if (m == 4) c = vec3(0.60, 0.58, 0.53);
	else if (m == 5) { vec3 k = co.g < 0.22 ? vec3(0.36, 0.035, 0.03) : co.g < 0.42 ? vec3(0.025, 0.12, 0.085) : co.g < 0.62 ? vec3(0.03, 0.06, 0.15) : co.g < 0.80 ? vec3(0.50, 0.44, 0.34) : vec3(0.42, 0.20, 0.05); float ra = step(0.5, fract(u.x / 0.44)) * step(0.5, fract(co.g * 7.0)); c = mix(k, vec3(0.66, 0.62, 0.54), ra) * (0.78 + 0.35 * g); ro = 0.92; em = c * nuit * 0.25; if (u.y > 1.5 && fract(u.x / 0.22) > 0.92 - (u.y - 1.7) * 2.0 && u.y > 1.68) trou = true; }
	else if (m == 7 || m == 8) { // ferronnerie : barreaux, volutes, lisses
		c = vec3(0.022, 0.024, 0.027); ro = 0.38; float pas = m == 7 ? 0.115 : 0.14; float f = abs(fract(u.x / pas) - 0.5) * pas; float a = step(f, 0.010); vec2 q = vec2(fract(u.x / 0.46) - 0.5, (u.y - 0.44) / 0.46);
		if (m == 7) { float r1 = length(q - vec2(0.0, 0.18)), r2 = length(q + vec2(0.0, 0.18)), r3 = length(vec2(abs(q.x) - 0.34, q.y)); a = max(step(f, 0.0085) * (step(u.y, 0.16) + step(0.72, u.y)), max(max(step(abs(r1 - 0.17), 0.020), step(abs(r2 - 0.17), 0.020)), step(abs(r3 - 0.13), 0.020)) * step(abs(q.y), 0.62)); a = max(a, step(abs(u.y - 0.15), 0.012) + step(abs(u.y - 0.74), 0.012)); a = max(a, step(abs(q.x), 0.018)); }
		a = max(a, step(u.y, 0.03) + step(abs(u.y - 0.06), 0.010)); float moy = m == 7 ? 0.42 : 0.22; float ig = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))); a = mix(a, step(ig, moy), smoothstep(0.012, 0.030, px)); trou = a < 0.5; }
	else if (m == 9) { c = vec3(0.30, 0.31, 0.33) * (s > 4.5 ? vec3(0.42, 0.38, 0.34) : vec3(1.0)); ro = 0.36; me = 0.55; }
	else if (m == 11) { c = vec3(0.52, 0.53, 0.52) * (0.7 + 0.5 * g); vec2 q = fract(u / vec2(0.82, 0.60)) - vec2(0.42, 0.5); float r = length(q * vec2(0.82, 0.6)); if (r < 0.22) c *= 0.18 + 0.25 * step(0.6, fract(r * 40.0)); }
	else if (m == 12) c = vec3(0.40, 0.17, 0.10) * (0.7 + 0.6 * co.g);
	else if (m == 13) { vec3 r = reflect(-V, n); vec3 ci = ciel_photo(vec3(r.x, abs(r.y), r.z)) * (1.0 - nuit * 0.92); float f = 0.16 + 0.7 * pow(1.0 - clamp(dot(n, V), 0.0, 1.0), 3.0); c = vec3(0.20, 0.25, 0.25); em = ci * f * 0.55; ro = 0.12; if (abs(fract(u.x / 1.5) - 0.5) > 0.492) { c = vec3(0.4); em *= 0.2; } }
	else if (m == 14) { float k = texture(bruit, u * 0.9).r + texture(bruit, u * 2.9).r * 0.6; trou = k < 0.55 + max(0.0, u.y - 0.55) * 1.2; c = mix(vec3(0.03, 0.075, 0.018), vec3(0.14, 0.22, 0.05), clamp(k - 0.4 + u.y * 0.4, 0.0, 1.0)); ro = 0.8; }
	if (trou) discard;
	if (m == 0 || m == 6 || m == 10) { c *= 0.80 + 0.40 * texture(bruit, wp.xz * 0.09 + wp.y * 0.05).r; c *= mix(0.72, 1.0, smoothstep(0.0, 7.0, bas)); c *= mix(1.0, 0.62, smoothstep(0.55, 0.8, texture(bruit, vec2(u.x * 0.9, u.y * 0.12)).r) * step(abs(n.y), 0.5) * 0.7); }
	em += c * vec3(1.0, 0.62, 0.30) * nuit * 0.50 * exp(-bas * 0.22); c *= 1.0 - 0.85 * smoothstep(0.1, 0.9, cu.b);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); ALBEDO = c * co.b; AO = co.b; EMISSION = em; ROUGHNESS = ro; METALLIC = me; SPECULAR = 0.4;
}
