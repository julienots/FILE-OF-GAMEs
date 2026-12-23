shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
uniform vec4 couleur : source_color = vec4(1.0, 0.75, 0.3, 0.5);
uniform float bat = 0.1;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float k = pow(clamp(1.0 - d, 0.0, 1.0), 2.4);
	ALBEDO = couleur.rgb * k * couleur.a * (1.0 + bat * sin(TIME * 2.7));
}
