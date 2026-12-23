shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// La ville au loin : un dôme de lumière sale et des fenêtres qui tremblent sur la ligne d’horizon.
uniform float force = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
void fragment() {
	vec2 p = vec2((UV.x - .5) * 2.0, 1.0 - UV.y);
	float dome = exp(-p.x * p.x * 5.0 - p.y * 4.6) * (1.0 - smoothstep(.75, 1.0, abs(p.x))) * smoothstep(1.0, .6, p.y);
	vec2 g = vec2(UV.x * 420.0, p.y * 150.0); vec2 c = floor(g); vec2 f = fract(g) - .5;
	float toit = .012 + .075 * h(vec2(floor(UV.x * 90.0), 3.0)) * exp(-p.x * p.x * 9.0) + .05 * exp(-p.x * p.x * 40.0);
	float fen = step(.62, h(c)) * smoothstep(.34, .08, length(f)) * step(p.y, toit) * (.75 + .25 * sin(TIME * (1.0 + 3.0 * h(c + 7.0)) + h(c) * 40.0));
	ALBEDO = (vec3(1.0, .50, .20) * dome * .55 + mix(vec3(1.0, .72, .38), vec3(1.0, .93, .80), h(c + 2.0)) * fen * 1.3 * exp(-p.x * p.x * 6.0)) * force;
}
