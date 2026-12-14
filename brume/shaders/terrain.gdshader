shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D rock_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sand_col : source_color = vec3(0.62, 0.56, 0.45);
uniform vec3 wet_col : source_color = vec3(0.3, 0.27, 0.22);
uniform vec3 grass_col : source_color = vec3(0.24, 0.31, 0.15);
uniform vec3 grass_col2 : source_color = vec3(0.4, 0.4, 0.2);
uniform vec3 rock_col : source_color = vec3(0.36, 0.35, 0.33);
uniform vec3 rock_col2 : source_color = vec3(0.2, 0.2, 0.21);
uniform vec3 seabed_col : source_color = vec3(0.32, 0.34, 0.26);

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// world-planar UVs: tangent along +X, binormal along +Z
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

void fragment() {
	float h = wp.y;
	float slope = 1.0 - wn.y;
	vec2 uvw = wp.xz;
	float r1 = texture(rock_tex, uvw * 0.06).r;
	float r2 = texture(rock_tex, uvw * 0.23).r;
	float g1 = texture(grass_tex, uvw * 0.09).r;
	float g2 = texture(grass_tex, uvw * 0.013).r;
	// triplanar-ish rock on cliffs (use xz + vertical projections)
	float rv = texture(rock_tex, vec2(wp.x + wp.z, wp.y) * 0.08).r;
	float rock_n = mix(r1 * 0.6 + r2 * 0.4, rv, smoothstep(0.3, 0.7, slope));
	vec3 rock = mix(rock_col2, rock_col, rock_n) * (0.8 + 0.4 * r2);
	// layered strata on cliffs
	rock *= 0.85 + 0.15 * sin(wp.y * 1.7 + rv * 4.0);
	vec3 grass = mix(grass_col, grass_col2, smoothstep(0.35, 0.75, g2)) * (0.75 + 0.5 * g1);
	vec3 sand = sand_col * (0.85 + 0.3 * r2);
	float wet = 1.0 - smoothstep(0.2, 1.5, h);
	sand = mix(sand, wet_col, wet * 0.85);
	vec3 col = sand;
	float grass_w = smoothstep(1.8, 3.6, h + g1 * 1.5) * (1.0 - smoothstep(0.28, 0.5, slope + g1 * 0.15));
	col = mix(col, grass, grass_w);
	float rock_w = smoothstep(0.32, 0.55, slope + r1 * 0.2);
	col = mix(col, rock, rock_w);
	// underwater
	col = mix(col, seabed_col * (0.7 + 0.5 * r1), smoothstep(-0.5, -3.0, h));
	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.45, wet * (1.0 - grass_w) * (1.0 - smoothstep(-0.2, -1.0, h)));
	vec3 nm = texture(rock_nrm, uvw * 0.12).xyz;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = mix(0.35, 1.2, rock_w);
}
