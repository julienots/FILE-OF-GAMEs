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
	if (!AT_HALF_RES_PASS) {
		// sun disc
		col += sun_color.rgb * atmo_sun_disc(dir) * 18.0 * (1.0 - night_amount) * (1.0 - storm_amount);
	}
	// stars
	if (night_amount > 0.01 && dir.y > 0.0) {
		vec3 sp = floor(dir * 420.0);
		float st = step(0.9965, hash(sp));
		float tw = 0.6 + 0.4 * sin(time_s * 3.0 + hash(sp + 3.0) * 40.0);
		col += vec3(0.85, 0.9, 1.0) * st * tw * night_amount * (1.0 - storm_amount) * smoothstep(0.0, 0.25, dir.y) * 1.4;
	}
	// moon
	vec3 M = normalize(moon_dir);
	float md = dot(dir, M);
	col += vec3(0.75, 0.8, 0.9) * smoothstep(0.99935, 0.9996, md) * 2.4 * night_amount * (1.0 - storm_amount);
	col += vec3(0.25, 0.3, 0.42) * pow(max(md, 0.0), 30.0) * 0.4 * night_amount;

	// clouds: planar projection on a dome
	if (dir.y > 0.0) {
		vec2 cuv = dir.xz / (dir.y + 0.12) * 0.32;
		vec2 drift = vec2(time_s * (3.0 / 600.0), time_s * (1.0 / 600.0)); // loops exactly with the 600 s ocean clock
		float c1 = texture(cloud_tex, cuv + drift).r;
		float c2 = texture(cloud_tex, cuv * 2.3 + vec2(time_s * (-5.0 / 600.0), time_s * (-2.0 / 600.0))).r;
		float dens = c1 * 0.7 + c2 * 0.35;
		float cover = mix(cloud_cover, 0.95, storm_amount);
		float c = smoothstep(1.0 - cover, 1.0 - cover + 0.35, dens);
		c *= smoothstep(0.0, 0.18, dir.y);
		vec3 L = normalize(sun_dir);
		float silver = pow(max(dot(dir, L), 0.0), 8.0);
		vec3 lit = mix(sky_horizon.rgb * 1.05, vec3(1.0), 0.35) * mix(1.0, 0.18, night_amount);
		vec3 shade = mix(lit, lit * vec3(0.55, 0.58, 0.64), smoothstep(0.4, 1.0, dens));
		shade += sun_color.rgb * silver * 0.5 * (1.0 - night_amount);
		shade = mix(shade, vec3(0.2, 0.22, 0.25) * mix(1.0, 0.2, night_amount), storm_amount * 0.7);
		col = mix(col, shade, c * 0.92);
	}
	// horizon haze blends into fog colour
	col = mix(col, fog_color_g.rgb, (1.0 - smoothstep(-0.02, 0.22, dir.y)) * 0.85);
	COLOR = col;
}
