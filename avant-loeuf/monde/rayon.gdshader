shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Rayon de soleil par les fenêtres du poulailler : la poussière s'allume. UV.x travers, UV.y le long du rayon.
uniform vec3 teinte = vec3(1.0);
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float b = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x), n = texture(bruit, wp.xy * 0.16 + vec2(TIME * 0.007, wp.z * 0.2 - TIME * 0.004)).g;
	vec2 g = wp.xy * 26.0 + vec2(sin(wp.z * 9.0) + TIME * 0.35, TIME * -0.22); vec2 c = floor(g), f = fract(g) - 0.5; float h = fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
	float grain = step(0.955, h) * smoothstep(0.16, 0.05, length(f)) * (0.5 + 0.5 * sin(TIME * (1.0 + h) + h * 60.0));
	ALBEDO = teinte * b * (1.0 - UV.y * 0.55) * smoothstep(0.0, 0.05, UV.y) * (0.45 + 0.8 * n + grain * 5.0);
	ALPHA = 1.0;
}
