shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 beam_color : source_color = vec3(1.0, 0.86, 0.6);
uniform float intensity = 0.0;
varying float along;
void vertex() {
	along = clamp(0.5 - VERTEX.y / 140.0, 0.0, 1.0); // 0 at the lamp (narrow end), 1 at the far end
}
void fragment() {
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = pow(rim, 2.2);
	float fade = (1.0 - along) * (1.0 - along) * smoothstep(0.0, 0.03, along);
	ALBEDO = beam_color * core * fade * intensity * 0.55;
}
