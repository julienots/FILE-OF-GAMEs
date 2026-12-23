shader_type spatial;
render_mode unshaded;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float elan = 0.0;
void fragment() {
	float r = length(UV);
	float a = atan(UV.y, UV.x);
	float s = texture(grain, vec2(a / 6.2832 * 2.0 + r * 0.6 - TIME * 0.05, r * 0.7 - TIME * 0.09)).g;
	vec3 c = mix(vec3(0.98, 0.5, 0.08), vec3(1.0, 0.86, 0.42), smoothstep(0.38, 0.66, s));
	c = mix(c, vec3(1.0, 0.98, 0.84), smoothstep(0.45, 0.0, r) * (0.55 + 0.45 * elan));
	c *= smoothstep(0.78, 0.6, r) * 0.45 + 0.55;
	ALBEDO = c * c;
}
