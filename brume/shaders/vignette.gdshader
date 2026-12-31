shader_type canvas_item;
render_mode blend_mix;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.15, 1.0);
	COLOR = vec4(0.004, 0.008, 0.013, smoothstep(0.38, 0.9, length(p)) * 0.42);
}
