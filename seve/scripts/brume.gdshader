shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, blend_mix;
// Nappe de brume autour d'un cercle sûr.
uniform vec2 centre = vec2(0.0);
uniform float rayon = 10.0;
varying vec2 m;
void vertex() { m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float n = bruit(m * 0.45 + vec2(TIME * 0.35, TIME * 0.12)) * 0.65 + bruit(m * 1.1 - vec2(TIME * 0.4, -TIME * 0.2)) * 0.35;
	float d = length(m - centre) - rayon + (n - 0.5) * 1.1;
	float k = smoothstep(0.0, 1.6, d);
	float bord = 1.0 - smoothstep(0.0, 0.5, abs(d - 0.15));
	vec3 c = mix(vec3(0.36, 0.26, 0.66), vec3(0.66, 0.62, 0.95), n);
	ALBEDO = mix(c, vec3(0.93, 0.85, 1.0), bord * 0.7);
	ALPHA = clamp(k * (0.5 + 0.35 * n) + bord * 0.5, 0.0, 0.9);
}
