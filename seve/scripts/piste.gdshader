shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// La piste du Grand bal : quartiers de couleur qui s'allument en cadence
uniform float a = 1.0;
uniform float t = 0.0;
varying vec2 p;
void vertex() { p = VERTEX.xz; }
vec3 teinte(float k) { return 0.62 + 0.38 * cos(6.2832 * (k + vec3(0.0, 0.33, 0.67))); }
void fragment() {
	float r = length(p);
	float an = atan(p.y, p.x) / 6.2832 + 0.5 + t * 0.05;
	float n = r < 0.36 ? 5.0 : r < 0.68 ? 9.0 : 13.0;
	float ring = r < 0.36 ? 0.0 : r < 0.68 ? 1.0 : 2.0;
	float q = an * n * (ring == 1.0 ? -1.0 : 1.0) + ring * 0.37;
	float id = floor(q);
	float f = abs(fract(q) - 0.5) * 2.0;
	float temps = floor(t * 4.0);
	float al = fract(sin((mod(id, n) + ring * 17.0 + temps * 5.3) * 12.9898) * 43758.5453);
	float batt = 1.0 - fract(t * 4.0);
	vec3 c = teinte(al * 0.55 + 0.88);
	float joint = smoothstep(0.98, 0.90, f) * smoothstep(0.0, 0.03, abs(r - 0.36)) * smoothstep(0.0, 0.03, abs(r - 0.68)) * smoothstep(1.0, 0.95, r);
	ALBEDO = mix(c, vec3(1.0, 0.97, 0.85), 0.45 * batt * step(0.55, al));
	ALPHA = joint * a * (0.26 + 0.42 * batt * step(0.55, al));
}
