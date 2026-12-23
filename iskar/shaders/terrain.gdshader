shader_type spatial;
// Relief de l'île : matières photographiques par biome, mélangées par relief ; ville : bitume, dalles, bordures, flaques.
#include "parc.gdshaderinc"
#include "champs.gdshaderinc"
uniform highp sampler2D relief : filter_nearest, repeat_disable;
uniform sampler2D biomes : filter_linear, repeat_disable;
uniform sampler2DArray matieres : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray reliefs : filter_linear_mipmap, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform float nuit;
varying vec3 w;
varying float jupe;
float hh(ivec2 p){ return texelFetch(relief, clamp(p, ivec2(0), ivec2(512)), 0).r; }
// Distance à la route lissée en virgule flottante : le filtrage 8 bits du matériel fait des marches d'escalier.
float route(vec2 x){ vec2 q = clamp((x + 1024.0) / 4.0, vec2(0.0), vec2(511.99)); ivec2 i = ivec2(q); vec2 f = fract(q); return mix(mix(texelFetch(biomes, i, 0).a, texelFetch(biomes, i + ivec2(1, 0), 0).a, f.x), mix(texelFetch(biomes, i + ivec2(0, 1), 0).a, texelFetch(biomes, i + ivec2(1, 1), 0).a, f.x), f.y); }
void vertex(){
	jupe = VERTEX.y; vec3 v = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz;
	ivec2 p = ivec2(round((v.xz + 1024.0) / 4.0));
	VERTEX.y = hh(p) + jupe;
	NORMAL = normalize(vec3(hh(p - ivec2(1, 0)) - hh(p + ivec2(1, 0)), 8.0, hh(p - ivec2(0, 1)) - hh(p + ivec2(0, 1))));
	w = vec3(v.x, VERTEX.y, v.z);
}
void couche(inout vec3 C, inout vec3 Nn, inout vec3 q, float l, vec2 u, vec2 dx, vec2 dy, float k, vec3 t, float force){
	if (k < 0.015) return;
	vec4 a = textureGrad(matieres, vec3(u, l), dx, dy); vec3 n = textureGrad(reliefs, vec3(u, l), dx, dy).rgb;
	C += a.rgb * t * k; Nn += vec3((n.xy - 0.5) * 2.0 * force, 0.0) * k; q += vec3(a.a, n.b, 1.0) * k;
}
void fragment(){
	vec3 C = vec3(0.0), Nn = vec3(0.0), Q = vec3(0.0); float R = 0.0, plq = 0.0;
	vec4 b = texture(biomes, (w.xz + 1026.0) / 2052.0); vec2 x = w.xz, dx = dFdx(x), dy = dFdy(x);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float g = texture(bruit, x * 0.019).r, g2 = texture(bruit, x * 0.0041 + 0.3).r, g3 = texture(bruit, x * 0.13).r;
	float dist = length(VERTEX);
	float pente = smoothstep(0.84, 0.70, n.y + (g3 - 0.5) * 0.22) * (1.0 - b.g * 0.6);
	float ne = smoothstep(0.25, 0.60, b.r + (g3 - 0.5) * 0.35) * (1.0 - pente * 0.75);
	float bois = smoothstep(-0.25, 0.35, sin(x.x * 0.017) + sin(x.y * 0.021 + 1.3) + sin((x.x + x.y) * 0.011) + (g - 0.5) * 1.6) * 0.85;
	float bord = smoothstep(3.2, 0.9, w.y + (g - 0.5) * 2.0);
	b.a = route(x); float d = b.a * 32.0; float rt = (1.0 - smoothstep(4.9, 5.4, d + (g3 - 0.5) * 0.9)) * step(b.a, 0.98) * (1.0 - step(length(x), 372.0));
	float pq = rt < 0.5 && b.b > 0.01 ? parc(x) : 0.0; float batie = b.b * (1.0 - pq), rr = length(x);
	float flou = 1.0 + max(0.0, dist - 60.0) * 0.010; dx *= flou; dy *= flou; float sa = max(b.g, bord), nat = (1.0 - batie) * (1.0 - rt), acc = smoothstep(9.0, 5.0, d + g3 * 3.0) * (1.0 - step(rr, 372.0)); bois *= 1.0 - pq; sa *= 1.0 - pq;
	vec3 cp = nat > 0.5 && batie < 0.01 ? champ(x) : vec3(0.0, -9.0, 0.0); float cu = smoothstep(-0.35, 0.45, cp.y + (g3 - 0.5) * 1.3), her = smoothstep(-3.6, -0.6, cp.y + (g3 - 0.5) * 2.0); if (cp.x == 5.0) cu = 0.0; bois *= 1.0 - her;
	// Naturel
	if (nat > 0.01) {
		float k = nat * (1.0 - pente) * (1.0 - cu);
		vec3 th = mix(vec3(0.46, 0.66, 0.62), vec3(0.78, 0.76, 0.86), smoothstep(0.35, 0.7, g2)) * (0.80 + 0.45 * g);
		float kh = k * (1.0 - sa) * (1.0 - ne) * (1.0 - bois) * (1.0 - acc), lo = smoothstep(25.0, 90.0, dist) * 0.65; mat2 M2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)); vec2 x2 = M2 * x / 16.7; // au loin, une seconde maille tournée casse la répétition
		couche(C, Nn, Q, 0.0, x / 6.1, dx / 6.1, dy / 6.1, kh * (1.0 - lo), th, 0.9); couche(C, Nn, Q, 0.0, x2, M2 * dx / 16.7, M2 * dy / 16.7, kh * lo, th, 0.9);
		couche(C, Nn, Q, 1.0, x / 3.7, dx / 3.7, dy / 3.7, k * (1.0 - sa) * (1.0 - ne) * max(bois, acc), mix(vec3(0.44, 0.50, 0.48), vec3(0.50, 0.55, 0.58), acc) * (0.7 + 0.6 * g), 1.0);
		couche(C, Nn, Q, 4.0, x / 6.7, dx / 6.7, dy / 6.7, k * sa * (1.0 - ne), vec3(0.50, 0.58, 0.72) * (0.72 + 0.5 * g) * mix(0.55, 1.0, smoothstep(0.3, 1.6, w.y)), 1.0);
		couche(C, Nn, Q, 3.0, x / 5.3, dx / 5.3, dy / 5.3, k * ne, vec3(0.66, 0.69, 0.73), 1.0);
		if (nat * pente > 0.015) { vec2 q = abs(n.x) > abs(n.z) ? w.zy : w.xy; q = mix(q, x, step(0.80, n.y)); couche(C, Nn, Q, 2.0, q / 7.3, dFdx(q) / 7.3, dFdy(q) / 7.3, nat * pente, mix(vec3(0.75, 0.92, 1.25), vec3(1.0, 1.0, 1.05), b.g) * (0.62 + 0.7 * g2), 1.5); }
	}
	if (cu > 0.01) { // cultures : couleur, sillons et traces de tracteur
		float s = rang(x, cp.z), fw = fwidth(s), pr = 1.0 - smoothstep(0.12, 0.45, fw), mo = 1.0 - smoothstep(1.0, 4.0, fw); float ro = abs(fract(s / 14.0) - 0.5) * 14.0; float tr = (1.0 - smoothstep(0.22, 0.34, abs(ro - 0.9))) * (1.0 - smoothstep(0.25, 0.9, fw)); vec3 c; float si = 0.5 + 0.5 * cos(s * 6.2832 / 0.8);
		vec3 so = vec3(0.34, 0.27, 0.22);
		if (cp.x == 1.0) c = mix(vec3(0.66, 0.76, 0.50), vec3(0.86, 0.96, 0.62), g2) * (0.85 + 0.3 * g3); else if (cp.x == 2.0) c = so * mix(1.0, 0.55 + 0.75 * si, pr); else if (cp.x == 3.0) c = mix(so, vec3(0.20, 0.46, 0.14), mix(0.62, smoothstep(0.35, 0.65, si), pr)); else if (cp.x == 7.0) { float dc = 2.5 - cp.y; c = vec3(0.62, 0.76, 0.80) * (0.75 + 0.4 * g3); c = mix(c, vec3(0.42, 0.60, 0.30), (1.0 - smoothstep(0.35, 0.7, dc + (g3 - 0.5))) * 0.75); c *= 1.0 - 0.28 * smoothstep(0.55, 0.1, abs(dc - 1.15)); tr = 0.0; } else if (cp.x == 4.0) c = mix(vec3(0.84, 1.02, 0.18), vec3(0.62, 0.80, 0.18), smoothstep(0.4, 0.7, g) * 0.6); else c = mix(vec3(0.70, 0.80, 0.66), vec3(0.54, 0.62, 0.52), mix(0.5, step(0.5, fract(s / 6.0)), mo)) * mix(1.0, 0.78 + 0.35 * si, pr);
		c = mix(c, so * 0.9, tr * (cp.x == 2.0 ? 0.4 : 0.85)); vec2 v = vec2(-sin(cp.z), cos(cp.z)); float kc = nat * cu * (1.0 - pente);
		couche(C, Nn, Q, 1.0, x / 3.1, dx / 3.1, dy / 3.1, kc, c * (0.82 + 0.36 * g), 1.0); if (cp.x == 2.0 || cp.x == 3.0) Nn += vec3(v.x, -v.y, 0.0) * sin(s * 6.2832 / 0.8) * 0.5 * pr * kc;
	}
	// Construit
	float asph = rt, trait = rt * smoothstep(4.75, 4.6, d) * smoothstep(4.35, 4.5, d), bdr = 0.0, eau = 0.0, cote = 0.0;
	if (batie > 0.01) {
		float pl = 1.0; vec3 tp = vec3(1.0);
		if (rr < 380.0) {
			vec2 q = abs(fract(x / 80.0 + 0.5) - 0.5) * 80.0; float m = min(q.x, q.y), M = max(q.x, q.y); float place = smoothstep(77.0, 76.0, rr); float fm = max(fwidth(m), 0.004);
			asph = max(asph, (1.0 - smoothstep(7.0 - fm, 7.0 + fm, m)) * (1.0 - place)); bdr = smoothstep(7.0 - fm, 7.0 + fm, m) * (1.0 - smoothstep(7.32 - fm, 7.32 + fm, m)) * (1.0 - place);
			cote = smoothstep(5.6, 7.0, m) * step(m, 7.0) * (1.0 - place);
			float s = m == q.x ? w.z : w.x;
			float t = (1.0 - smoothstep(0.07 - fm, 0.09 + fm, m)) * step(0.45, fract(s / 6.0)) * step(11.0, M);
			t = max(t, step(8.0, M) * step(M, 10.6) * step(m, 6.4) * step(0.5, fract(m / 1.1 + 0.25))); t = max(t, (1.0 - smoothstep(0.05, 0.07 + fm, abs(m - 4.75))) * step(13.0, M) * step(0.5, fract(s / 1.0)) * 0.7); trait = max(trait, t * asph);
			if (place > 0.5) { float a = atan(w.z, w.x); float an = smoothstep(0.465, 0.485, abs(fract(rr / 9.0) - 0.5)); tp = mix(vec3(1.12, 1.02, 0.90), vec3(0.42, 0.42, 0.44), max(an, step(0.92, fract(a * 24.0 / 6.2832)) * step(20.0, rr))); }
		}
		float qu = smoothstep(376.0, 384.0, rr); float hu = smoothstep(0.52, 0.68, g3 * 0.45 + g * 0.6);
		couche(C, Nn, Q, 9.0, x / 6.5, dx / 6.5, dy / 6.5, batie * qu * (1.0 - asph), vec3(0.70, 0.69, 0.66) * (0.62 + 0.5 * g) * (1.0 - 0.45 * hu) * mix(1.0, 0.8, step(0.5, texture(bruit, floor(x / vec2(13.0, 6.5)) * 0.211).r)), 1.0);
		couche(C, Nn, Q, 6.0, x / 4.0, dx / 4.0, dy / 4.0, batie * (1.0 - qu) * (1.0 - asph) * (1.0 - bdr), tp * (0.62 + 0.40 * g), 0.9);
		couche(C, Nn, Q, 9.0, x / 4.0, dx / 4.0, dy / 4.0, batie * bdr, vec3(0.95), 0.4);
	}
	if (asph > 0.01) {
		float rep = step(0.80, texture(bruit, floor(x / vec2(5.0, 9.0)) * 0.173).r + 0.18) * step(rr, 372.0);
		couche(C, Nn, Q, 5.0, x / 5.0, dx / 5.0, dy / 5.0, asph, vec3(1.02, 1.02, 1.06) * (0.80 + 0.42 * g) * mix(1.0, 0.72, rep), 0.8);
		eau = asph * smoothstep(0.56, 0.66, g * 0.72 + cote * 0.14 + g2 * 0.12) * (1.0 - b.r) * smoothstep(0.985, 0.998, n.y) * (1.0 - smoothstep(60.0, 140.0, dist) * 0.6);
		float us = smoothstep(0.30, 0.62, g3 * 0.6 + g * 0.5); C = mix(C, vec3(0.52, 0.51, 0.48), trait * us * 0.92);
		if (rr < 372.0 && rr > 78.0) { vec2 c0 = (fract(x / 40.0 + 0.31) - 0.5) * 40.0; float r0 = length(c0); if (r0 < 0.42) { float mo = step(0.36, r0); C = mix(vec3(0.075) * (0.7 + 0.6 * step(0.5, fract((c0.x + c0.y) * 9.0)) * step(0.5, fract((c0.x - c0.y) * 9.0))), vec3(0.03), mo); plq = 1.0; } }
	}
	float ip = 1.0 / max(Q.z, 0.001); C *= ip; Nn *= ip; R = mix(Q.x * ip, 0.5, plq); float O = Q.y * ip;
	C *= mix(1.0, 0.42, eau * 0.9); R = mix(clamp(R, 0.35, 1.0), 0.06, eau); Nn *= 1.0 - eau;
	float fl = 1.0 - smoothstep(60.0, 220.0, dist); vec3 nm = normalize(n + vec3(Nn.x, 0.0, -Nn.y) * fl);
	if (nuit > 0.01 && rr < 345.0) { // flaques de lumière sous les lampadaires (mêmes positions que Monde._ville)
		vec2 k = floor(x / 80.0 + 0.5) * 80.0, e = x - k; vec2 s36 = (fract(x / 36.0) - 0.5) * 36.0;
		float l = 0.0; if (abs(e.x) < 26.0) l += exp(-(pow(abs(e.x) - 6.5, 2.0) + s36.y * s36.y) * 0.022); if (abs(e.y) < 26.0) l += exp(-(pow(abs(e.y) - 6.5, 2.0) + s36.x * s36.x) * 0.022);
		EMISSION = (C + 0.02) * vec3(1.0, 0.64, 0.33) * min(l, 1.3) * nuit * 1.5 * smoothstep(345.0, 320.0, rr); }
	NORMAL = normalize((VIEW_MATRIX * vec4(nm, 0.0)).xyz);
	ALBEDO = C * mix(1.0, O, 0.6); AO = mix(1.0, O, 0.7); ROUGHNESS = R; SPECULAR = mix(0.35, 0.6, eau);
}
