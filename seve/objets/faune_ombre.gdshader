shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// Tache d'ombre douce sous chaque bête : dit la hauteur des volants, un seul appel pour toutes.
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.06, 0.07, 0.16);
	ALPHA = smoothstep(1.0, 0.25, d) * COLOR.a;
}
