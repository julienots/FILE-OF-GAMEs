shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.6, 0.3, 1.0);
uniform float t = 0.0;
void fragment(){
	vec2 p = UV * 2.0 - 1.0; float d = length(p); float a = atan(p.y, p.x);
	float r = 0.94; float w = mix(0.22, 0.05, t);
	float k = smoothstep(r - w, r, d) * smoothstep(r + 0.05, r, d);
	k *= 0.75 + 0.25 * sin(a * 23.0 + t * 14.0) * sin(a * 7.0 - t * 5.0);
	ALBEDO = col.rgb * k * (1.0 - t) * 0.95; ALPHA = clamp(k * (1.0 - t), 0.0, 1.0);
}
