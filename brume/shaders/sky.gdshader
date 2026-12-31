shader_type sky;
render_mode use_half_res_pass;

#include "res://shaders/common.gdshaderinc"

uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
uniform float cloud_cover = 0.45;
uniform float time_s = 0.0;
uniform vec3 moon_dir = vec3(0.0, 0.5, -1.0);

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 dir = EYEDIR;
	vec3 col = atmo_sky(dir);
	float clear = 1.0 - gloom;
	if (!AT_HALF_RES_PASS) {
		// sun disc
		col += sun_color.rgb * atmo_sun_disc(dir) * 18.0 * (1.0 - night_amount) * clear;
	}
	// stars
	if (night_amount > 0.01 && dir.y > 0.0) {
		vec3 sp = floor(dir * 420.0);
		float st = step(0.9965, hash(sp));
		float tw = 0.6 + 0.4 * sin(time_s * 3.0 + hash(sp + 3.0) * 40.0);
		col += vec3(0.85, 0.9, 1.0) * st * tw * night_amount * clear * smoothstep(0.0, 0.25, dir.y) * 1.4;
	}
	// moon
	vec3 M = normalize(moon_dir);
	float md = dot(dir, M);
	col += vec3(0.75, 0.8, 0.9) * smoothstep(0.99935, 0.9996, md) * 2.4 * night_amount;
	col += vec3(0.25, 0.3, 0.42) * pow(max(md, 0.0), 30.0) * 0.4 * night_amount;

	if (dir.y > 0.0) {
		vec4 c = cloud_layer(cloud_tex, dir, time_s, cloud_cover, false);
		col = mix(col, c.rgb, c.a * 0.95);
	}
	// horizon haze blends into fog colour, warmer and brighter under the light
	vec3 L = normalize(sun_dir);
	float az = max(dot(normalize(dir.xz + 1e-5), normalize(L.xz + 1e-5)), 0.0);
	vec3 haze = fog_color_g.rgb + sun_color.rgb * pow(az, 6.0) * 0.12 * gloom;
	col = mix(col, haze, 1.0 - smoothstep(-0.02, mix(0.2, 0.26, gloom), dir.y));
	COLOR = col;
}
