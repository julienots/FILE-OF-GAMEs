shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Maelström : bras d'écume qui s'enroulent vers un œil noir
uniform float a = 1.0;
uniform float t = 0.0;
varying vec2 p;
void vertex() { p = VERTEX.xz; }
void fragment() {
	float r = length(p);
	float an = atan(p.y, p.x);
	float sp = an * 3.0 + 7.5 * pow(r + 0.02, 0.45) * 2.4 - t * 7.0;
	float bras = 0.5 + 0.5 * sin(sp + 0.6 * sin(an * 5.0 + t * 2.0));
	float fin = 0.5 + 0.5 * sin(sp * 2.0 + r * 14.0 + t * 3.0);
	vec3 fond = mix(vec3(0.01, 0.03, 0.10), vec3(0.03, 0.22, 0.46), smoothstep(0.08, 0.75, r));
	vec3 c = mix(fond, vec3(0.10, 0.55, 0.85), smoothstep(0.35, 0.8, bras) * smoothstep(0.1, 0.5, r));
	c = mix(c, vec3(0.82, 0.97, 1.0), smoothstep(0.80, 0.96, bras * 0.8 + fin * 0.25) * smoothstep(0.18, 0.55, r));
	float bord = 0.94 + 0.035 * sin(an * 9.0 + t * 4.0);
	c = mix(c, vec3(0.9, 1.0, 1.0), smoothstep(bord - 0.09, bord - 0.03, r));
	ALBEDO = c;
	ALPHA = (1.0 - smoothstep(bord - 0.02, bord, r)) * 0.93 * a;
}
