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
	float cell_a = texture(foam_cells, wxz * 0.17 + vec2(ocean_time * (2.0 / 600.0), 0.0)).r;
	float cell_b = texture(foam_cells, wxz * 0.41 + vec2(0.31, 0.31 - ocean_time * (4.0 / 600.0))).r;
	float patch_n = texture(foam_cells, wxz * 0.11).b;
	float bubbles = cell_a * 0.6 + cell_b * 0.4;
	// two diverging wake arms of broken foam, faint bubbly water between them
	float e = edge + (patch_n - 0.5) * 0.12;
	float arms = exp(-pow((e - 0.2) / 0.1, 2.0));
	float trail = smoothstep(0.35, 1.0, edge);
	float c = (arms * 0.75 + trail * 0.2) * life * (0.45 + 0.45 * patch_n);
	float foam = smoothstep(-0.05, 0.3, bubbles - (1.0 - c)) * smoothstep(0.0, 0.1, c);
	ALBEDO = vec3(0.7, 0.75, 0.77) * (sun_color.rgb * 0.45 * mix(1.0, 0.55, gloom) + sky_horizon.rgb * 0.5 + sky_top.rgb * 0.35);
	ALPHA = clamp(foam * (0.35 + 0.55 * life) + trail * life * 0.06, 0.0, 0.85) * smoothstep(0.0, 0.1, edge);
}
