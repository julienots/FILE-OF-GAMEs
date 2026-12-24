shader_type spatial;
render_mode world_vertex_coords;
// Le sol : une matière par région (triangulation de sol.py), herbe et terre mêlées, crasse des caniveaux, gravats, traces. Éclairé par le moteur pour porter l'ombre de la poule.
#include "res://ville/lumiere_ville.gdshaderinc"
uniform sampler2DArray sol_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray sol_nor : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform float wet;
varying vec3 wp; varying vec3 wn; varying flat float reg;
const float CAR[12] = {3.2, 2.2, 3.0, 2.6, 2.0, 2.4, 3.0, 1.6, 2.6, 3.0, 2.0, 2.0};
void vertex() { wp = VERTEX; wn = NORMAL; reg = floor(CUSTOM0.x + 0.5); }
void fragment() {
	float dist = length(CAMERA_POSITION_WORLD - wp); vec2 p = wp.xz; vec4 b = texture(bruit, p * 0.021), b2 = texture(bruit, p * 0.17), pl = texture(plan, sur_plan(p)), dg = texture(degats, sur_plan(p)); float hors = max(abs(p.x), abs(p.y)) > COTE - 1.0 ? 1.0 : 0.0;
	int r = int(reg); float c1 = r == 9 ? 9.0 : (r == 10 ? 4.0 : float(min(r, 8))); vec2 q = p; vec3 N = normalize(wn), T = vec3(1.0, 0.0, 0.0), B = vec3(0.0, 0.0, -1.0);
	if (r >= 12) { c1 = r == 12 ? 8.0 : 11.0; T = normalize(vec3(N.z, 0.0, -N.x)); B = vec3(0.0, 1.0, 0.0); q = vec2(UV.x, -wp.y); }
	float ca = CAR[int(c1)]; vec3 u = vec3(q / ca, c1); vec3 a = texture(sol_col, u).rgb, n = texture(sol_nor, u).rgb; float ru = 0.85;
	float loin = smoothstep(25.0, 110.0, dist); if (loin > 0.0 && r < 12) { vec3 a2 = texture(sol_col, vec3(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q / (ca * 4.3), c1)).rgb; a = mix(a, a2, loin * 0.55); }
	float bord = (pl.r - 0.5) * 16.0, mur = pl.g * 10.0, ao = r == 9 ? 0.6 : mix(0.52, 1.0, smoothstep(0.0, 1.0, pl.g + 0.06));
	if (r == 5 || r == 6 || r == 10) {              // herbe, terre et chemins fondus par le relief
		vec3 he = texture(sol_col, vec3(p / 2.4, 5.0)).rgb * mix(vec3(0.92, 0.92, 0.74), vec3(1.10, 1.00, 0.78), b.r), te = texture(sol_col, vec3(p / 3.0, 6.0)).rgb; vec3 hn = texture(sol_nor, vec3(p / 2.4, 5.0)).rgb, tn = texture(sol_nor, vec3(p / 3.0, 6.0)).rgb;
		if (r == 10) { te = a; tn = n; } float k = pl.a * 1.1 + (b2.g - 0.5) * 0.7 + (hn.b - tn.b) * 0.5; if (r == 5) k += 0.30 + 0.25 * smoothstep(1.0, 4.0, mur); if (r == 6) k -= 0.45; if (r == 10) k -= 0.62; if (hors > 0.5) k = 1.0;
		k = smoothstep(0.40, 0.60, k); a = mix(te, he, k); n = mix(tn, hn, k);
		if (r == 5) { float ch = smoothstep(430.0, 520.0, max(abs(p.x), p.y)) * smoothstep(0.42, 0.45, texture(bruit, floor(p / vec2(95.0, 70.0)) * 0.317).r); vec3 cul = mix(vec3(0.42, 0.36, 0.16), vec3(0.20, 0.27, 0.08), step(0.5, fract(floor(p.x / 95.0) * 0.37 + floor(p.y / 70.0) * 0.61))) * (0.85 + 0.15 * sin(p.x * 1.6)); a = mix(a, cul, ch * 0.75); a *= 0.85 + 0.35 * b.g; a = mix(a, vec3(dot(a, vec3(0.33))) * vec3(1.05, 1.03, 0.80), 0.30 + 0.35 * nuit) * mix(1.0, 1.9, nuit); }
	}
	a *= 0.80 + 0.40 * mix(b.g, b.r, 0.4); if (r <= 1) { a *= 1.0 - 0.30 * (1.0 - smoothstep(0.0, 1.4, bord)) * (0.5 + b2.r); ru = r == 0 ? 0.8 : 0.72; } if (r == 2) a *= 0.82; if (r == 2) a = mix(a, a * vec3(0.62, 0.58, 0.52), smoothstep(0.5, 0.8, b2.g) * 0.4 + 0.25 * (1.0 - smoothstep(0.0, 0.8, mur)));
	if (r == 13) { float jo = abs(fract(UV.x / 1.1) - 0.5) * 1.1; a = mix(a, a * 0.45, smoothstep(0.52, 0.545, jo)); a *= 1.12; } if (r == 12) { a *= 1.05; a = mix(a, vec3(0.10, 0.12, 0.06), (1.0 - smoothstep(-2.9, -1.6, wp.y + b2.r)) * 0.75); }
	float gr = smoothstep(0.25, 0.75, dg.r + (b2.b - 0.5) * 0.7 + (texture(sol_nor, vec3(p / 2.3, 10.0)).b - 0.5) * 0.5) * step(0.02, dg.r); a = mix(a, texture(sol_col, vec3(p / 2.3, 10.0)).rgb * vec3(0.92, 0.88, 0.82), gr); n = mix(n, texture(sol_nor, vec3(p / 2.3, 10.0)).rgb, gr); a *= 1.0 - 0.35 * smoothstep(0.8, 1.0, dg.r) * b2.r;
	a *= mix(0.66, 0.40, nuit); vec2 pn = (n.rg - 0.5) * 2.0; vec3 M = normalize(N + (T * pn.x + B * pn.y) * mix(1.0, 0.25, smoothstep(20.0, 90.0, dist))); float mo = max(wet * 0.8, r == 1 ? 0.12 : 0.0) * (r == 5 ? 0.2 : 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(M, 0.0)).xyz); ALBEDO = a * (1.0 - 0.3 * mo); ROUGHNESS = mix(ru, 0.35, mo * 0.8); SPECULAR = 0.35; AO = ao; AO_LIGHT_AFFECT = 0.25; EMISSION = a * mix(1.0, 3.0, nuit) * (reverbere(wp, N) + lampes(wp, M));
}
void light() {
	float s = LIGHT_IS_DIRECTIONAL ? soleil_vu(wp, wn) : 1.0, nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0); vec3 l = LIGHT_COLOR * ATTENUATION * s; l = mix(l, dot(l, vec3(0.3, 0.5, 0.2)) * vec3(0.80, 0.95, 1.18) * 0.7, nuit); DIFFUSE_LIGHT += l * nl / PI; vec3 h = normalize(VIEW + LIGHT); float e = mix(90.0, 8.0, ROUGHNESS); SPECULAR_LIGHT += l * pow(clamp(dot(NORMAL, h), 0.0, 1.0), e) * (1.0 - ROUGHNESS) * nl * 0.35;
}
