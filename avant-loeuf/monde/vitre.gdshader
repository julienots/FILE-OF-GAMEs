shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Carreau sale du poulailler : poussière dans les coins, coulures, un peu de reflet du ciel.
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec2 c = fract(UV * 2.0); float bord = 1.0 - min(min(c.x, 1.0 - c.x), min(c.y, 1.0 - c.y)) * 5.0;
	float s = clamp(bord, 0.0, 1.0) * 0.5 + texture(bruit, UV * 0.7).g * 0.45 + texture(bruit, UV * vec2(2.0, 0.3)).r * 0.25;
	ALBEDO = mix(vec3(0.20, 0.21, 0.19), vec3(0.36, 0.32, 0.24), s); ROUGHNESS = 0.12 + 0.5 * s; SPECULAR = 0.6;
	ALPHA = clamp(0.10 + 0.55 * s * s + 0.15 * clamp(bord, 0.0, 1.0), 0.0, 0.9);
}
