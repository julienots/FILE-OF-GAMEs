shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
// Bulle de champ : l'air se plie à son bord.
uniform sampler2D ecran : hint_screen_texture, repeat_disable, filter_linear;
uniform float t = 0.0;
void fragment(){
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0); float bord = smoothstep(0.75, 0.2, nv) * smoothstep(0.0, 0.16, nv); float f = bord * (1.0 - t);
	vec2 d = -NORMAL.xy * f * 0.060; vec3 c = vec3(texture(ecran, SCREEN_UV + d * 1.05).r, texture(ecran, SCREEN_UV + d).g, texture(ecran, SCREEN_UV + d * 0.95).b);
	ALBEDO = c * (1.0 + f * 0.25); ALPHA = smoothstep(0.0, 0.05, f);
}
