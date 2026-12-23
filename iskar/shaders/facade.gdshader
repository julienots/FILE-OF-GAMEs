shader_type spatial;
// Façades : UV en mètres (périmètre, hauteur). INSTANCE_CUSTOM = (style, graine, dégâts, largeur de travée). COLOR.r : 0 façade, 0.5 corniche, 1 toiture.
global uniform float nuit;
global uniform vec4 teinte_ciel : source_color;
varying vec4 cu;
varying vec3 co;
varying vec2 m;
varying float bas;
varying flat vec2 gr;
void vertex(){ cu = INSTANCE_CUSTOM; co = COLOR.rgb; float sy = length(MODEL_MATRIX[1].xyz); m = vec2(UV.x, UV.y * sy); bas = VERTEX.y * sy; gr = vec2(floor(cu.g * 97.0), floor(cu.g * 991.0)); }
float h2(vec2 p){ vec3 q = fract(vec3(p.xyx + gr.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment(){
	float s = floor(cu.r * 5.0 + 0.5);
	vec3 mur = s < 0.5 ? vec3(0.36, 0.33, 0.29) : s < 1.5 ? vec3(0.13, 0.15, 0.18) : s < 2.5 ? vec3(0.52, 0.49, 0.43) : s < 3.5 ? vec3(0.23, 0.12, 0.085) : s < 4.5 ? vec3(0.40, 0.42, 0.44) : vec3(0.10, 0.095, 0.10);
	mur *= 0.85 + 0.35 * fract(cu.g * 7.31);
	float sale = 0.82 + 0.18 * h2(floor(m * vec2(0.7, 0.25))) - 0.22 * smoothstep(9.0, 0.0, bas);
	float met = 0.0, ro = 0.85; vec3 c = mur * sale, em = vec3(0.0);
	if (co.r < 0.25) {
		bool verre = s > 0.5 && s < 1.5 || s > 4.5; float bay = verre ? 1.6 : 3.0, et = 3.6; bool rdc = m.y < 4.6;
		vec2 q = rdc ? vec2(m.x / 5.2, m.y / 4.6) : vec2(m.x / bay, (m.y - 4.6) / et); vec2 id = floor(q), f = fract(q); vec2 fw = fwidth(q) + 0.0001;
		vec2 a = verre ? vec2(0.05, 0.10) : vec2(0.24, 0.20); vec2 b2 = verre ? vec2(0.95, 0.97) : vec2(0.76, 0.86); if (rdc) { a = vec2(0.07, 0.08); b2 = vec2(0.93, 0.76); }
		vec2 w = smoothstep(a - fw, a + fw, f) * (1.0 - smoothstep(b2 - fw, b2 + fw, f)); float v = w.x * w.y; float loin = clamp(max(fw.x, fw.y) * 1.6, 0.0, 1.0); v = mix(v, (b2.x - a.x) * (b2.y - a.y), loin);
		vec2 g = (f - a) / (b2 - a); float cadre = step(abs(g.x - 0.5), 0.035) * step(s, 0.5) + step(abs(g.y - 0.62), 0.025) * step(2.0, s); cadre *= 1.0 - loin;
		float al = h2(id + 3.0), ri = h2(id + 9.0); vec3 V = VIEW; float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		vec3 int_ = mix(vec3(0.02, 0.025, 0.03), vec3(0.16, 0.14, 0.12), step(0.62, ri) * step(g.y, 0.4 + ri * 0.6)); vec3 vi = mix(int_, teinte_ciel.rgb * (0.30 + 0.25 * al), 0.28 + 0.6 * fr);
		float l = step(0.52 - 0.15 * step(m.y, 4.6), al) * nuit; vec3 cl = mix(vec3(1.0, 0.66, 0.34), vec3(0.72, 0.84, 1.0), step(0.86, ri)) * (0.4 + 0.8 * h2(id + 21.0)) * (0.65 + 0.35 * g.y);
		c = mix(c, mix(vi * mix(1.0, 0.35, nuit), mur * 0.5, cadre), v); em = cl * v * l * (1.0 - cadre) * (rdc ? 0.9 : 0.62); ro = mix(ro, 0.12, v * (1.0 - cadre)); met = v * 0.25;
		if (!rdc && !verre) { float app = smoothstep(a.y - 0.07, a.y - 0.05, f.y) * step(f.y, a.y) * step(a.x - 0.03, f.x) * step(f.x, b2.x + 0.03); c = mix(c, mur * 1.35, app * (1.0 - loin)); }
		if (rdc) { float en = step(0.80, f.y) * step(0.12, f.x) * step(f.x, 0.88) * step(0.45, h2(vec2(id.x, 77.0))); float hc = h2(vec2(id.x, 5.0)); vec3 ce = hc < 0.3 ? vec3(0.55, 0.10, 0.07) : hc < 0.5 ? vec3(0.07, 0.22, 0.17) : hc < 0.7 ? vec3(0.62, 0.44, 0.20) : hc < 0.85 ? vec3(0.10, 0.16, 0.30) : vec3(0.60, 0.58, 0.52); c = mix(c, ce * 0.35, en); em += ce * en * nuit * 0.9; }
	} else if (co.r < 0.75) { c = mur * 1.25 * sale; ro = 0.7; em = vec3(1.0, 0.5, 0.2) * step(0.9, co.g) * (0.3 + nuit * 1.6); }
	else { c = mix(vec3(0.10, 0.105, 0.115), vec3(0.17, 0.16, 0.15), h2(floor(m * 0.4))) ; ro = 0.8; if (co.g > 0.5) { c = vec3(0.075, 0.085, 0.10) * (0.8 + 0.3 * step(0.5, fract(m.y * 2.2))); ro = 0.5; met = 0.3; } }
	em += c * vec3(1.0, 0.62, 0.30) * nuit * 0.55 * exp(-bas * 0.22);
	float dg = cu.b; if (dg > 0.01) { float k = step(h2(floor(m * 0.33)), dg * 0.9); c = mix(c, vec3(0.03, 0.028, 0.026), k * 0.85); em *= 1.0 - k; em += vec3(1.0, 0.3, 0.08) * k * step(0.82, h2(floor(m * 0.33) + 5.0)) * (0.5 + 0.5 * sin(TIME * 7.0 + m.x)) * 0.8; }
	ALBEDO = c * mix(0.6, 1.0, co.b); EMISSION = em; ROUGHNESS = ro; METALLIC = met; SPECULAR = 0.5;
}
