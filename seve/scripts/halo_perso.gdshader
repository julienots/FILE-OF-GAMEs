shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Halo doux autour des parties lumineuses des légendaires : cartes face à la caméra, un seul appel de dessin.
// Teinte à moitié couvrante : la lueur reste colorée même sur un sol clair.
uniform float rythme = 2.0;
uniform float dephasage = 0.0;
uniform float sursaut = 0.0;
uniform float voile = 1.0;
uniform float lueur = 1.0;
varying float souffle;
void vertex() {
	souffle = 1.0 + 0.24 * sin(TIME * rythme + dephasage + VERTEX.x * 3.0) + 0.5 * sursaut;
	vec4 c = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float r = COLOR.a * (0.88 + 0.12 * souffle);
	c.xy += UV * r;
	c.z -= r * 0.25;
	VERTEX = (inverse(MODELVIEW_MATRIX) * c).xyz;
}
void fragment() {
	float d = clamp(1.0 - length(UV), 0.0, 1.0);
	float a = min(d * d * (0.30 + 0.45 * d) * souffle * lueur, 0.75) * voile * voile;
	ALBEDO = COLOR.rgb;
	ALPHA = a;
}
