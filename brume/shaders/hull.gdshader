shader_type spatial;
render_mode diffuse_burley, cull_back;

uniform sampler2D wood_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 paint_top : source_color = vec3(0.09, 0.2, 0.23);
uniform vec3 paint_stripe : source_color = vec3(0.85, 0.82, 0.74);
uniform vec3 paint_bottom : source_color = vec3(0.42, 0.12, 0.08);
uniform vec3 wood_col : source_color = vec3(0.55, 0.38, 0.22);
uniform float is_inside = 0.0;
uniform float wear = 0.35;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	// UV.x: along hull (m), UV.y: girth from keel (m)
	float planks = 7.0;
	float g = UV.y * planks / 1.25;
	float seam = smoothstep(0.0, 0.05, fract(g)) * (1.0 - smoothstep(0.95, 1.0, fract(g)));
	vec3 grain = texture(wood_tex, vec2(UV.x * 0.35, UV.y * 2.0 + floor(g) * 0.37)).rgb;
	vec3 col;
	float rough = 0.8;
	if (is_inside > 0.5) {
		col = wood_col * (grain * 1.1) * (0.75 + 0.25 * seam);
		rough = 0.85;
	} else {
		// painted planks: antifouling below waterline, stripe, top colour
		float y = lp.y;
		col = paint_top;
		col = mix(col, paint_stripe, smoothstep(0.30, 0.32, y) * (1.0 - smoothstep(0.37, 0.39, y)));
		col = mix(col, paint_bottom, 1.0 - smoothstep(-0.02, 0.0, y));
		// worn paint shows the wood
		float w = smoothstep(0.62, 0.8, grain.r + (1.0 - seam) * 0.2) * wear;
		col = mix(col, wood_col * grain, w);
		col *= 0.72 + 0.28 * seam;
		rough = mix(0.55, 0.85, w);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
}
