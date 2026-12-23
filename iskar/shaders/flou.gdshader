shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// Profondeur de champ des gros plans : un voile tendu derrière le sujet montre l'arrière-plan flouté. Pas de lecture de profondeur, donc sûr sur téléphone.
uniform sampler2D ecran : hint_screen_texture, repeat_disable, filter_linear;
uniform float r = 0.010;
void fragment(){
	vec3 c = texture(ecran, SCREEN_UV).rgb; float n = 1.0; float a0 = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) * 6.283; vec2 as = vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * r;
	for (int i = 0; i < 16; i++) { float a = a0 + float(i) * 2.39996; float q = sqrt((float(i) + 0.5) / 16.0); vec3 s = min(texture(ecran, SCREEN_UV + vec2(cos(a), sin(a)) * q * as).rgb, vec3(6.0)); float w = 1.0 + 1.5 * smoothstep(0.7, 1.2, max(s.r, max(s.g, s.b))); c += s * w; n += w; }
	ALBEDO = c / n; ALPHA = 1.0;
}
