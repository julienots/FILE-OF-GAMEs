shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// Rai de soleil entre les feuilles.
uniform vec3 couleur : source_color = vec3(1.0, 0.88, 0.55);
varying float phase;
void vertex() { phase = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z; }
void fragment() {
	float l = pow(sin(UV.x * 3.14159), 1.6);
	float h = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.55, UV.y);
	ALBEDO = couleur * l * h * (0.16 + 0.05 * sin(TIME * 0.5 + phase));
}
