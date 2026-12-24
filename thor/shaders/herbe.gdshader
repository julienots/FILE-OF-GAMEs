shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled;
#include "res://shaders/commun.gdshaderinc"
uniform sampler2D haut : filter_nearest, repeat_disable; uniform sampler2D carte_n : filter_linear, repeat_disable; uniform float cell = 2.5; uniform float N = 1024.0; uniform vec3 cam; uniform float rayon = 42.0; uniform vec4 crat[12];
varying float hy; varying float te; varying vec3 wp;
float H(vec2 p) { return texelFetch(haut, ivec2(clamp(p, vec2(0.0), vec2(N - 1.0))), 0).r; }
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float P = rayon * 2.0; vec2 q = o.xz + floor((cam.xz - o.xz) / P + 0.5) * P; float d = distance(q, cam.xz); vec2 p = q / cell + N * 0.5; vec2 f = floor(p); vec2 a = p - f; float y = mix(mix(H(f), H(f + vec2(1, 0)), a.x), mix(H(f + vec2(0, 1)), H(f + vec2(1, 1)), a.x), a.y);
	float de = texture(carte_n, q / (cell * N) + 0.5).a; te = h11(q.x * 3.1 + q.y); float k = smoothstep(rayon, rayon * 0.6, d) * smoothstep(0.25, 0.7, de + te * 0.35 - 0.2); for (int i = 0; i < 12; i++) if (crat[i].z > 0.0 && distance(q, crat[i].xy) < crat[i].z * 1.5) k = 0.0;
	hy = VERTEX.y; mat3 m = mat3(MODEL_MATRIX); vec3 v = m * VERTEX * k * (0.7 + te * 0.8); float ph = temps * 2.1 + q.x * 0.21 + q.y * 0.17; v.xz += vent.xz * vent.w * hy * hy * 0.55 * (0.7 + 0.5 * sin(ph) + 0.2 * sin(ph * 2.9 + te * 6.0)); vec2 e = q - aura_pos.xz; float l = length(e); v.xz += e / max(l, 0.1) * max(0.0, 1.0 - l / 1.6) * hy * 0.6;
	if (k < 0.05) v = vec3(0.0, -50.0, 0.0); wp = vec3(q.x, y - 0.03, q.y) + v; VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz; NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
void fragment() { vec3 c = mix(vec3(0.05, 0.048, 0.035), mix(vec3(0.20, 0.175, 0.11), vec3(0.11, 0.125, 0.075), te), hy) * (1.0 - mouille * 0.3); ALBEDO = c; ROUGHNESS = 0.8; AO = 0.4 + 0.6 * hy; NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); EMISSION = foudre(c, vec3(0.0, 1.0, 0.0), wp) * (0.3 + hy); }
