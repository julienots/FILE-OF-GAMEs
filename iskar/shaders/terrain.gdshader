shader_type spatial;
uniform highp sampler2D relief : filter_nearest, repeat_disable;
uniform sampler2D biomes : filter_linear, repeat_disable;
uniform sampler2D herbe : filter_linear_mipmap, repeat_enable;
uniform sampler2D roche : filter_linear_mipmap, repeat_enable;
global uniform float nuit;
varying vec3 w;
varying float jupe;
float hh(ivec2 p){ return texelFetch(relief, clamp(p, ivec2(0), ivec2(512)), 0).r; }
void vertex(){
	jupe = VERTEX.y; vec3 v = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz;
	ivec2 p = ivec2(round((v.xz + 1024.0) / 4.0));
	VERTEX.y = hh(p) + jupe;
	NORMAL = normalize(vec3(hh(p - ivec2(1, 0)) - hh(p + ivec2(1, 0)), 8.0, hh(p - ivec2(0, 1)) - hh(p + ivec2(0, 1))));
	w = vec3(v.x, VERTEX.y, v.z);
}
float ligne(float d, float a, float b){ return smoothstep(a, b, d); }
void fragment(){
	vec4 b = texture(biomes, (w.xz + 1026.0) / 2052.0);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float g = texture(herbe, w.xz * 0.11).r, g2 = texture(herbe, w.xz * 0.013).r, r = texture(roche, w.xz * 0.045 + w.y * 0.02).r;
	float r2 = texture(roche, w.xz * 0.006).r;
	vec3 pre = mix(vec3(0.075, 0.105, 0.035), vec3(0.19, 0.20, 0.075), g * 0.7 + g2 * 0.5 - 0.1);
	pre = mix(pre, vec3(0.17, 0.13, 0.08), smoothstep(0.55, 0.75, g2) * 0.6);
	vec3 sab = mix(vec3(0.33, 0.25, 0.165), vec3(0.50, 0.40, 0.28), g2 + (sin(w.x * 2.1 + w.z * 0.9 + g2 * 14.0) * 0.5 + 0.5) * 0.16);
	vec3 nei = mix(vec3(0.40, 0.47, 0.58), vec3(0.66, 0.70, 0.76), g * 0.4 + g2 * 0.6);
	vec3 roc = mix(vec3(0.10, 0.095, 0.09), vec3(0.34, 0.32, 0.30), r * 0.7 + r2 * 0.4);
	vec3 c = mix(pre, sab, b.g); c = mix(c, nei, smoothstep(0.25, 0.65, b.r + (g - 0.5) * 0.3));
	float pente = smoothstep(0.80, 0.62, n.y + (r - 0.5) * 0.12) * (1.0 - b.g * 0.7);
	c = mix(c, roc, pente);
	float ro = mix(0.95, 0.75, b.r);
	// Sols construits : trottoirs, rues et marquages
	float asph = 0.0, trait = 0.0, tro = 0.0; vec3 bit = vec3(0.050, 0.052, 0.058) * (0.7 + 0.6 * g) * (0.8 + 0.4 * g2);
	if (b.b > 0.01) {
		float rr = length(w.xz);
		vec3 bet = vec3(0.30, 0.295, 0.285) * (0.72 + 0.4 * g) * (0.85 + 0.3 * r2);
		vec2 dal = abs(fract(w.xz / 2.0) - 0.5); bet *= 1.0 - 0.25 * smoothstep(0.48, 0.495, max(dal.x, dal.y));
		if (rr < 380.0) {
			vec2 q = abs(fract(w.xz / 80.0 + 0.5) - 0.5) * 80.0; float m = min(q.x, q.y), M = max(q.x, q.y);
			float place = smoothstep(77.0, 76.0, rr);
			asph = (1.0 - smoothstep(7.0, 7.12, m)) * (1.0 - place);
			tro = smoothstep(7.0, 7.1, m) * (1.0 - smoothstep(7.35, 7.45, m));
			float s = m == q.x ? w.z : w.x;
			trait = (1.0 - smoothstep(0.08, 0.14, m)) * step(0.45, fract(s / 6.0)) * step(11.0, M);
			trait = max(trait, step(8.0, M) * step(M, 10.6) * step(m, 6.4) * step(0.5, fract(m / 1.1 + 0.25)));
			trait *= asph;
			if (place > 0.5) { float a = atan(w.z, w.x); bet = mix(vec3(0.34, 0.31, 0.28), vec3(0.20, 0.19, 0.19), smoothstep(0.46, 0.5, abs(fract(rr / 9.0) - 0.5)) + 0.6 * step(0.9, fract(a * 24.0 / 6.2832 * step(20.0, rr)))) * (0.8 + 0.3 * g); }
		}
		c = mix(c, bet, b.b); ro = mix(ro, 0.82, b.b);
	}
	float d = b.a * 32.0; float rt = (1.0 - smoothstep(5.0, 5.5, d + (g - 0.5) * 0.5)) * step(b.a, 0.98) * (1.0 - step(length(w.xz), 372.0));
	asph = max(asph, rt); trait = max(trait, rt * smoothstep(4.75, 4.6, d) * smoothstep(4.35, 4.5, d));
	c = mix(c, mix(bit, nei * 0.8, b.r * 0.35), asph); c = mix(c, vec3(0.55), trait * (0.5 + 0.5 * g) * (1.0 - 0.9 * b.r)); c = mix(c, vec3(0.42), tro);
	ro = mix(ro, 0.62, asph);
	float bord = smoothstep(2.6, 0.6, w.y); c = mix(c, sab * 0.6, bord * (1.0 - b.b));
	if (nuit > 0.01 && length(w.xz) < 345.0) { // flaques de lumière sous les lampadaires (mêmes positions que Monde._ville)
		vec2 k = floor(w.xz / 80.0 + 0.5) * 80.0, e = w.xz - k; vec2 s36 = (fract(w.xz / 36.0) - 0.5) * 36.0;
		float l = 0.0; if (abs(e.x) < 26.0) l += exp(-(pow(abs(e.x) - 6.5, 2.0) + s36.y * s36.y) * 0.022); if (abs(e.y) < 26.0) l += exp(-(pow(abs(e.y) - 6.5, 2.0) + s36.x * s36.x) * 0.022);
		EMISSION = (c + 0.02) * vec3(1.0, 0.64, 0.33) * min(l, 1.3) * nuit * 1.7 * smoothstep(345.0, 320.0, length(w.xz)); }
	ALBEDO = c; ROUGHNESS = ro; SPECULAR = 0.3;
}
