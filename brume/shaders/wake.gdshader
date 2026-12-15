shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/common.gdshaderinc"
// Same bubble network and drift as the water shader, sampled in world space so the
// wake foam stays put on the sea and matches the prop wash it continues.
global uniform float ocean_time;
uniform sampler2D foam_cells : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 wxz;
void vertex() {
	wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0); // 0 at the sides, 1 in the middle
	float life = COLOR.a; // 1 = fresh, 0 = dissolved
	float cell_a = texture(foam_cells, wxz * 0.38 + vec2(ocean_time * (4.0 / 600.0), 0.0)).r;
	float cell_b = texture(foam_cells, wxz * 0.83 + vec2(0.31, 0.31 - ocean_time * (7.0 / 600.0))).r;
	float patch_n = texture(foam_cells, wxz * 0.11).b;
	float bubbles = clamp(cell_a * 0.65 + cell_b * 0.5, 0.0, 1.0);
	// two diverging wake arms of broken foam, faint bubbly water between them
	float e = edge + (patch_n - 0.5) * 0.12;
	float arms = exp(-pow((e - 0.2) / 0.1, 2.0));
	float trail = smoothstep(0.35, 1.0, edge);
	float c = (arms * 0.75 + trail * 0.2) * life * (0.45 + 0.45 * patch_n);
	float t = 0.8 - 0.79 * c;
	float foam = smoothstep(t - 0.06, t + 0.06, bubbles) * smoothstep(0.0, 0.08, c);
	float day = mix(1.0, 0.15, night_amount);
	vec3 col = vec3(0.9, 0.95, 0.96) * (sun_color.rgb * 0.45 + sky_top.rgb * 0.45 + 0.2) * day;
	ALBEDO = col;
	ALPHA = clamp(foam * (0.35 + 0.55 * life) + trail * life * 0.06, 0.0, 0.85) * smoothstep(0.0, 0.1, edge);
}
