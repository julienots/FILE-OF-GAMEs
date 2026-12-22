shader_type spatial;
// Flamme de foyer : une carte par langue de feu, tournée vers la caméra autour de la verticale, bruit qui monte.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying float seed;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	seed = fract(dot(MODEL_MATRIX[3].xyz, vec3(3.17, 1.3, 7.71)));
	vec3 side = normalize(cross(vec3(0, 1, 0), INV_VIEW_MATRIX[2].xyz));
	float w = length(MODEL_MATRIX[0].xyz), h = length(MODEL_MATRIX[1].xyz);
	vec3 p = MODEL_MATRIX[3].xyz + side * VERTEX.x * w + vec3(0, 1, 0) * VERTEX.y * h;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}
void fragment() {
	vec2 u = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = TIME * 1.5 + seed * 40.0;
	float n = noise(vec2(u.x * 2.2 + seed * 9.0, u.y * 2.6 - t * 1.6)) * 0.65 + noise(vec2(u.x * 5.0, u.y * 6.0 - t * 2.7)) * 0.35;
	float x = u.x + (n - 0.5) * 0.9 * u.y;
	float body = 1.0 - smoothstep(0.0, 1.0, abs(x) / (0.72 * pow(1.0 - u.y, 0.6) + 0.02));
	float f = body * smoothstep(0.0, 0.12, u.y) * (1.0 - smoothstep(0.35, 0.95, u.y + (n - 0.5) * 0.7));
	vec3 c = mix(vec3(0.9, 0.16, 0.02), vec3(1.0, 0.55, 0.12), smoothstep(0.1, 0.55, f));
	ALBEDO = mix(c, vec3(1.0, 0.88, 0.55), smoothstep(0.55, 0.95, f)) * f * 1.5;
	ALPHA = clamp(f * 1.6, 0.0, 1.0);
}
