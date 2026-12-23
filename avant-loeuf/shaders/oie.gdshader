shader_type spatial;
render_mode cull_disabled;
uniform float dephase = 0.0;
void vertex() {
	float t = TIME * 5.2 + dephase; float a = COLOR.a;
	VERTEX.y += (sin(t - a * .9) * .42 + .06) * a * a + sin(t - a * .9) * .05 * a;
	VERTEX.x *= 1.0 - .10 * a * abs(sin(t)); VERTEX.y -= .02 * sin(t);
}
void fragment() { ALBEDO = COLOR.rgb; ROUGHNESS = .85; if (!FRONT_FACING) NORMAL = -NORMAL; }
