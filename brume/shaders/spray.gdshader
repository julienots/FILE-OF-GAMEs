shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/common.gdshaderinc"
// Billboard particles for thrown water, smoke and ink. Lit from the sky globals instead of the light
// loop: cheaper, always in tune with the sea, and free of the broken alpha of per-vertex lit sprites.
uniform sampler2D tex : filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(0.8, 0.84, 0.86, 0.8);
void vertex() {
	float a = INSTANCE_CUSTOM.x;
	float c = cos(a);
	float s = sin(a);
	vec2 sc = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec2 p = mat2(vec2(c, s), vec2(-s, c)) * (VERTEX.xy * sc);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(p, 0.0);
}
void fragment() {
	vec4 t = texture(tex, UV);
	vec3 light = sun_color.rgb * mix(0.55, 0.3, gloom) * mix(1.0, 0.35, night_amount) + sky_horizon.rgb * 0.6 + sky_top.rgb * 0.3;
	ALBEDO = tint.rgb * light;
	ALPHA = t.a * tint.a;
}
