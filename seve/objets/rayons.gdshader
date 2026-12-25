shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled, depth_test_disabled;
// Éventail de lumière des cosses ouvertes : passe devant tout, tourne doucement.
uniform vec4 couleur : source_color = vec4(1.0, 0.75, 0.3, 0.5);
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]) * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1)); }
void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float d = length(q);
	float k = pow(clamp(1.0 - d, 0.0, 1.0), 2.4);
	float a = atan(q.y, q.x);
	float r = 0.5 + 0.5 * sin(a * 7.0 + TIME * 0.5) * sin(a * 5.0 - TIME * 0.7);
	k = mix(k, k * 0.55 + pow(clamp(1.0 - d, 0.0, 1.0), 1.5) * r * r * 1.1, 1.0);
	ALBEDO = couleur.rgb * k * couleur.a;
}
