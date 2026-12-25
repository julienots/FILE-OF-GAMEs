shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// Lucioles : points de lumière face caméra. INSTANCE_CUSTOM.x = éclat.
varying float e;
void vertex() {
	e = INSTANCE_CUSTOM.x;
	float t = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * t, INV_VIEW_MATRIX[1] * t, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = (COLOR.rgb * pow(clamp(1.0 - d, 0.0, 1.0), 2.2) + vec3(1.0) * smoothstep(0.17, 0.05, d)) * e;
}
