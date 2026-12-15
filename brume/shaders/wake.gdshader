shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/common.gdshaderinc"
uniform sampler2D foam_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
void fragment() {
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0); // 0 at the sides, 1 in the middle
	float life = COLOR.a; // 1 = fresh, 0 = dissolved
	float f = texture(foam_tex, vec2(UV.x * 1.1, UV.y * 0.55)).r;
	float f2 = texture(foam_tex, vec2(UV.x * 0.6 + 0.3, UV.y * 0.21)).r;
	float tex = smoothstep(0.35, 0.85, f * 0.65 + f2 * 0.55);
	// two diverging foam lines + a short churn right behind the propeller
	float lines = exp(-pow((edge - 0.22) / 0.12, 2.0));
	float churn = smoothstep(0.3, 1.0, edge) * smoothstep(0.9, 1.0, life);
	float foam = tex * (lines * 0.75 + churn) * smoothstep(0.0, 0.12, edge);
	float day = mix(1.0, 0.15, night_amount);
	vec3 col = vec3(0.9, 0.95, 0.96) * (sun_color.rgb * 0.45 + sky_top.rgb * 0.45 + 0.2) * day;
	ALBEDO = col;
	ALPHA = clamp(foam * life * life * 0.55, 0.0, 0.7);
}
