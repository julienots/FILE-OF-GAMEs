shader_type spatial;
render_mode world_vertex_coords;
// Le sol : maillage à niveaux emboîtés dont les sommets glissent d'un niveau à l'autre (aucune fente, aucun saut),
// huit matières scannées mêlées par leur relief, deux à la fois, tirées à des endroits différents pour ne jamais se répéter.
#include "res://monde/terrain.gdshaderinc"
uniform sampler2DArray col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rel : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D m_loin : filter_linear_mipmap, repeat_disable;
uniform highp vec3 oeil;
uniform vec3 rebond = vec3(0.0);         // sous le poulailler
uniform float fin = 1.0;                 // 0 : téléphone lent, pas d'anti-répétition
global uniform float wet;
varying highp vec3 wp;
varying float loin;
const float PAS_M[8] = float[](1.7, 1.5, 1.5, 1.05, 1.9, 1.35, 1.9, 1.9);
const float RUDE[8] = float[](.95, .95, .62, .8, .92, .85, .95, .95);
// Teintes d'ensemble : la photo est ramenée à la palette de la ferme.
const vec3 TEINTE[8] = vec3[](vec3(.64, .665, .41), vec3(.98, .97, .98), vec3(.86, .74, .66), vec3(.94, .92, .90), vec3(.80, .75, .70), vec3(.42, .44, .42), vec3(1.05, 1.1, 1.1), vec3(.64, .63, .41));
void vertex() {
	float c = INSTANCE_CUSTOM.x;         // côté d'une maille
	float r = INSTANCE_CUSTOM.y;         // portée du niveau
	highp vec2 o = MODEL_MATRIX[3].xz;
	vec2 g = floor(UV * 8.0 + 0.5);
	highp vec2 p = o + g * c;
	vec2 d = abs(p - oeil.xz);
	float m = smoothstep(0.85, 0.99, max(d.x, d.y) / r);
	p -= fract(g * 0.5) * 2.0 * m * c;
	float e = max(c * (1.0 + m), 0.25);
	VERTEX = vec3(p.x, hauteur(p), p.y);
	NORMAL = pente(p, e);
	TANGENT = vec3(1.0, 0.0, 0.0); BINORMAL = vec3(0.0, 0.0, -1.0);
	wp = VERTEX;
	loin = distance(VERTEX, CAMERA_POSITION_WORLD);
}
void lame(int k, vec2 p, vec2 dx, vec2 dy, float tir, out vec3 a, out vec3 n) {
	float s = 1.0 / PAS_M[k];
	vec2 u = p * s; dx *= s; dy *= s;
	float i = floor(tir), f = smoothstep(0.35, 0.65, tir - i);
	vec2 o1 = sin(vec2(3.0, 7.0) * i) * 0.5, o2 = sin(vec2(3.0, 7.0) * (i + 1.0)) * 0.5;
	float q = float(k);
	if (f < 0.002 || fin < 0.5) { a = textureGrad(col, vec3(u + o1, q), dx, dy).rgb; n = textureGrad(rel, vec3(u + o1, q), dx, dy).rgb; }
	else if (f > 0.998) { a = textureGrad(col, vec3(u + o2, q), dx, dy).rgb; n = textureGrad(rel, vec3(u + o2, q), dx, dy).rgb; }
	else {
		vec3 n1 = textureGrad(rel, vec3(u + o1, q), dx, dy).rgb, n2 = textureGrad(rel, vec3(u + o2, q), dx, dy).rgb;
		f = smoothstep(0.0, 1.0, clamp(f + (n2.b - n1.b) * 0.6, 0.0, 1.0));
		a = mix(textureGrad(col, vec3(u + o1, q), dx, dy).rgb, textureGrad(col, vec3(u + o2, q), dx, dy).rgb, f); n = mix(n1, n2, f);
	}
	a *= TEINTE[k];
}
void fragment() {
	highp vec2 p = wp.xz;
	vec2 dx = dFdx(p), dy = dFdy(p);
	vec4 bl = texture(bruit, p * 0.0083), bm = texture(bruit, p * 0.061);
	float w[8] = float[](0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0);
	vec4 m = texture(m_moy, (p - MOY.xy) / MOY.z);
	float hum = 0.0;
	if (dans(p, FIN)) {
		vec4 a = texture(m_fin_a, (p - FIN.xy) / FIN.z);
		hum = texture(m_fin_b, (p - FIN.xy) / FIN.z).b;
		w[1] = a.r; w[2] = a.g * 1.15; w[3] = a.b * 1.25; w[4] = a.a; m.a = 0.0;
	}
	w[5] = m.r * 0.95; w[6] = m.g * 0.9; w[4] = max(w[4], m.a * 0.9); w[1] = max(w[1], m.a * 0.35);
	float reste = 1.0 - clamp(max(max(max(w[1], w[2]), max(w[3], w[4])), max(w[5], w[6])), 0.0, 1.0);
	// Prairie : herbe verte et plaques sèches.
	float sec = smoothstep(0.52, 0.85, bl.r * 0.6 + bm.g * 0.4);
	w[0] = reste * (1.0 - 0.75 * sec); w[7] = reste * sec * 0.9;
	int i1 = 0, i2 = 0; float v1 = -1.0, v2 = -1.0, v3 = -1.0;
	for (int k = 0; k < 8; k++) {
		float v = w[k];
		if (v > v1) { v3 = v2; v2 = v1; i2 = i1; v1 = v; i1 = k; }
		else if (v > v2) { v3 = v2; v2 = v; i2 = k; }
		else if (v > v3) v3 = v;
	}
	v1 -= max(v3, 0.0); v2 -= max(v3, 0.0);
	float tir = (bm.r * 0.75 + bl.g * 0.25) * 9.0;
	vec3 c1, n1; lame(i1, p, dx, dy, tir, c1, n1);
	float ru = RUDE[i1];
	if (v2 > 0.02) {
		vec3 c2, n2; lame(i2, p, dx, dy, tir + 0.37, c2, n2);
		float a1 = v1 + 0.45 * n1.b, a2 = v2 + 0.45 * n2.b, h = max(a1, a2) - 0.16;
		float b1 = max(a1 - h, 0.0) * smoothstep(0.0, 0.05, v1 + 0.02), b2 = max(a2 - h, 0.0) * smoothstep(0.02, 0.12, v2), t = b2 / (b1 + b2 + 1e-4);
		c1 = mix(c1, c2, t); n1 = mix(n1, n2, t); ru = mix(ru, RUDE[i2], t);
	}
	vec3 a = c1;
	a *= 1.0 - 0.18 * m.r;             // ombre de la forêt
	// Grandes variations, humidité, creux sombres.
	a *= 0.74 + 0.34 * bl.a + 0.22 * bm.r;
	a = mix(a, a * vec3(1.08, 1.0, 0.82), bl.g * 0.6 * (1.0 - m.r));
	float cr = 1.0 - n1.b;
	a *= 1.0 - 0.38 * cr * cr;
	float eau = clamp(hum * 1.25 + wet * 0.5 * (w[1] + w[2] + w[4]), 0.0, 1.0);
	a *= 1.0 - 0.45 * eau;
	float flaque = smoothstep(0.66, 1.02, hum + 0.42 * cr + (bm.b - 0.5) * 0.1) * smoothstep(0.985, 0.998, NORMAL.y * 0.0 + 1.0);
	a = mix(a, vec3(0.022, 0.017, 0.011), flaque * 0.75);
	float prof = 1.0 - smoothstep(18.0, 60.0, loin);
	vec3 nm = vec3(mix(n1.xy, vec2(0.5), flaque), 1.0);
	a = mix(a, vec3(0.36, 0.25, 0.10) * (0.75 + 0.5 * bm.g), smoothstep(0.3, 0.8, m.g) * max(smoothstep(45.0, 105.0, loin), smoothstep(8.0, 16.0, CAMERA_POSITION_WORLD.y - wp.y)));   // blé vu de loin
	// Au loin : le bocage peint d'avance.
	float t = smoothstep(150.0, 330.0, loin) * smoothstep(0.0, 1.0, max(abs(p.x), abs(p.y)) / 330.0);
	t = max(t, smoothstep(340.0, 380.0, max(abs(p.x), abs(p.y))));
	if (t > 0.0) {
		vec4 l = texture(m_loin, (p - LOIN.xy) / LOIN.z); vec3 lc = l.rgb * l.rgb * 0.4;
		lc *= 0.8 + 0.4 * texture(bruit, p * 0.021).g;
		a = mix(a, lc, t);
	}
	ALBEDO = a;
	EMISSION = a * rebond * max(smoothstep(3.3, 2.7, abs(p.x)) * smoothstep(2.4, 1.8, abs(p.y)), 6.0 * smoothstep(0.1, 0.7, m.r));   // jour qui filtre : sous le plancher, sous les arbres
	ROUGHNESS = mix(mix(ru, 0.5, eau * 0.6), 0.10, flaque);
	SPECULAR = mix(mix(0.22, 0.45, eau), 0.30, flaque);
	NORMAL_MAP = nm; NORMAL_MAP_DEPTH = 1.35 * mix(0.35, 1.0, prof);
}
