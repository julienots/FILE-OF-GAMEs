shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 glow_color : source_color = vec3(1.0, 0.8, 0.5);
uniform float intensity = 1.0;
void fragment() {
	float rim = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	ALBEDO = glow_color * rim * intensity;
}
