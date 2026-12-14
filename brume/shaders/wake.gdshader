shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/common.gdshaderinc"
uniform sampler2D foam_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
void fragment() {
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0);
	// two foam lanes (V-wake edges) + turbulent centre
	// bright churn right behind the prop, thinning into two diverging foam lines
	float age = 1.0 - COLOR.a;
	float lane_w = mix(0.07, 0.22, age);
	float lines = exp(-pow((edge - 0.18) / lane_w, 2.0));
	float churn = smoothstep(0.35, 1.0, edge) * (1.0 - smoothstep(0.0, 0.1, age)) * 0.8;
	float f = texture(foam_tex, vec2(UV.x * 1.3, UV.y * 0.6)).r;
	float f2 = texture(foam_tex, vec2(UV.x * 0.7 + 0.3, UV.y * 0.25)).r;
	float tex = smoothstep(0.3, 0.8, f * 0.7 + f2 * 0.5);
	float foam = tex * (lines * 0.8 + churn) * smoothstep(0.0, 0.08, edge);
	float day = mix(1.0, 0.15, night_amount);
	vec3 col = vec3(0.9, 0.95, 0.96) * (sun_color.rgb * 0.5 + sky_top.rgb * 0.5 + 0.2) * day;
	ALBEDO = col;
	ALPHA = clamp(foam * COLOR.a * 0.6, 0.0, 0.8);
}
