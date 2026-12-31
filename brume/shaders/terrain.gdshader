shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D rock_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sand_col : source_color = vec3(0.5, 0.45, 0.37);
uniform vec3 wet_col : source_color = vec3(0.2, 0.18, 0.15);
uniform vec3 grass_col : source_color = vec3(0.2, 0.25, 0.13);
uniform vec3 grass_col2 : source_color = vec3(0.34, 0.32, 0.18);
uniform vec3 rock_col : source_color = vec3(0.4, 0.385, 0.36);
uniform vec3 rock_col2 : source_color = vec3(0.13, 0.13, 0.14);
uniform vec3 seabed_col : source_color = vec3(0.32, 0.34, 0.26);
global uniform float wetness;

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 gn = normalize(wn);
	float h = wp.y;
	float slope = 1.0 - gn.y;
	vec2 uvw = wp.xz;
	float g1 = texture(grass_tex, uvw * 0.09).r;
	float g2 = texture(grass_tex, uvw * 0.013).r;
	// two-plane rock mapping: from above on flats, from the side on cliffs (blocks stretched into beds)
	float side = smoothstep(0.18, 0.5, slope);
	vec2 hd = normalize(vec2(-gn.z, gn.x) + 1e-4);
	bool xface = abs(gn.x) > abs(gn.z);
	vec2 vuv = vec2(xface ? wp.z : wp.x, -wp.y);
	vec2 uvs = mix(uvw, vuv, step(0.32, slope));
	float r1 = texture(rock_tex, uvs * vec2(0.021, 0.034)).r;
	float r2 = texture(rock_tex, uvs * 0.11).r;
	vec3 n1 = texture(rock_nrm, uvs * vec2(0.021, 0.034)).xyz * 2.0 - 1.0;
	vec3 n2 = texture(rock_nrm, uvs * 0.11).xyz * 2.0 - 1.0;
	float rock_n = clamp((r1 - 0.5) * 1.5 + (r2 - 0.5) * 0.9 + 0.5, 0.0, 1.0);
	vec3 rock = mix(rock_col2, rock_col, rock_n);
	// beds, and dark water streaks running down the face
	rock *= 0.86 + 0.14 * sin(wp.y * 0.9 + r1 * 5.0);
	float run = texture(rock_tex, vec2(dot(wp.xz, hd) * 0.05, wp.y * 0.004)).r;
	rock *= mix(1.0, 0.62, side * smoothstep(0.52, 0.38, run));
	vec3 grass = mix(grass_col, grass_col2, smoothstep(0.35, 0.75, g2)) * (0.7 + 0.55 * g1);
	vec3 sand = sand_col * (0.75 + 0.45 * r2);
	float wet = 1.0 - smoothstep(0.4, 3.2, h + r2 * 1.2);
	sand = mix(sand, wet_col, wet * 0.85);
	vec3 col = sand;
	float grass_w = smoothstep(1.8, 3.6, h + g1 * 1.5) * (1.0 - smoothstep(0.14, 0.27, slope + g1 * 0.1 - (r1 - 0.5) * 0.15));
	col = mix(col, grass, grass_w);
	float rock_w = smoothstep(0.16, 0.3, slope + r1 * 0.12 - 0.05);
	col = mix(col, rock, rock_w);
	// black tidal band of weed and wet rock
	col = mix(col, rock_col2 * vec3(0.5, 0.55, 0.48), rock_w * wet * 0.8);
	col = mix(col, seabed_col * (0.7 + 0.5 * r1), smoothstep(0.5, 3.0, -h));
	col *= mix(1.0, 0.72, wetness);
	ALBEDO = col;
	float w2 = max(wet * (1.0 - smoothstep(0.2, 1.0, -h)), wetness * 0.7);
	ROUGHNESS = mix(0.93, 0.42, w2 * (1.0 - grass_w * 0.7));
	// world-space normal: rock relief laid on the mapped plane
	vec2 d = n1.xy * 1.1 + n2.xy * 0.7;
	vec3 tx = slope > 0.32 ? (xface ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0)) : vec3(1.0, 0.0, 0.0);
	vec3 ty = slope > 0.32 ? vec3(0.0, -1.0, 0.0) : vec3(0.0, 0.0, 1.0);
	vec3 nn = normalize(gn + (tx * d.x + ty * d.y) * mix(0.25, 0.95, rock_w));
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}
