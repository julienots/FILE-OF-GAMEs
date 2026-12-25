shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, blend_mix;
uniform vec4 teinte : source_color = vec4(1.0);
uniform float force = 1.0;
varying float y;
void vertex() { y = VERTEX.y; }
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	float b = smoothstep(0.96, 1.0, sin(y * 7.0 - TIME * 3.5)) * 0.25;
	ALBEDO = mix(teinte.rgb, vec3(1.0), clamp(f * f * 0.8 + b, 0.0, 0.85));
	ALPHA = clamp((f * 0.85 + b + 0.06) * force, 0.0, 0.92);
}
