shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Rubans lumineux : UV.x en travers, UV.y le long, COLOR porte teinte et intensité.
void fragment(){
	float x = abs(UV.x * 2.0 - 1.0); float c = pow(1.0 - x, 2.0); float n = smoothstep(0.30, 0.0, x);
	float b = smoothstep(0.0, 0.06, UV.y) * smoothstep(1.0, 0.94, UV.y);
	ALBEDO = (COLOR.rgb * c * 1.4 + vec3(n) * 0.8) * COLOR.a * b; ALPHA = clamp((c + n) * COLOR.a * b, 0.0, 1.0);
}
