// Shared atmosphere helpers. Uses global uniforms driven by scripts/weather.gd.
global uniform vec3 sun_dir;
global uniform vec4 sun_color;
global uniform vec4 sky_top;
global uniform vec4 sky_horizon;
global uniform vec4 fog_color_g;
global uniform float storm_amount;
global uniform float night_amount;
global uniform float gloom; // 0 clear weather .. 1 low storm ceiling (brume or storm)

vec3 atmo_sky(vec3 dir) {
	vec3 L = normalize(sun_dir);
	float h = clamp(dir.y, -1.0, 1.0);
	float up = pow(clamp(h, 0.0, 1.0), 0.42);
	vec3 col = mix(sky_horizon.rgb, sky_top.rgb, up);
	// below horizon: fade towards fog colour (seen in reflections at grazing angles)
	col = mix(col, fog_color_g.rgb, smoothstep(0.0, 0.25, -h));
	float sd = max(dot(dir, L), 0.0);
	// broad forward-scattering glow around the sun (strong at sunset)
	float glow = pow(sd, 6.0) * 0.35 + pow(sd, 48.0) * 0.6;
	col += sun_color.rgb * glow * (1.0 - gloom * 0.8);
	return col;
}

float atmo_sun_disc(vec3 dir) {
	float sd = max(dot(dir, normalize(sun_dir)), 0.0);
	return smoothstep(0.99955, 0.99975, sd);
}

// Cloud layer seen in direction dir (planar projection on a dome): rgb = lit colour, a = opacity.
// Shared by the sky and by its reflection in the sea. Drifts loop exactly with the 600 s ocean clock.
vec4 cloud_layer(sampler2D tex, vec3 dir, float t, float cover, bool mirror) {
	float y = max(dir.y, 0.0);
	vec2 uv = dir.xz / (y + 0.16) * 0.12;
	vec2 drift = vec2(t * (2.0 / 600.0), t * (1.0 / 600.0));
	float big = textureLod(tex, uv + drift, mirror ? 2.0 : 0.0).r;
	// the mirrored ceiling is broken up by the waves: the fine layer would not show
	float det = mirror ? 0.5 : textureLod(tex, uv * 3.0 + vec2(t * (5.0 / 600.0), t * (3.0 / 600.0)), 0.0).g;
	float dens = big + (det - 0.5) * 0.42;
	vec3 L = normalize(sun_dir);
	float sd = max(dot(dir, L), 0.0);
	// the light always finds a tear in the ceiling
	float tear = pow(sd, 22.0) * gloom;
	float th = mix(0.72, 0.18, max(cover, gloom)) + tear * 0.36;
	float a = smoothstep(th - 0.07, th + 0.2, dens);
	float thick = smoothstep(th, th + 0.42, dens);
	float ny = mix(1.0, 0.2, night_amount);
	vec3 fair = mix(mix(sky_horizon.rgb * 1.05, vec3(1.0), 0.35), vec3(0.5, 0.54, 0.6), thick * 0.7) * ny;
	// storm ceiling: slate bellies, paler where the cloud thins out
	vec3 belly = mix(sky_horizon.rgb * 1.02, sky_top.rgb * 0.62, thick);
	vec3 col = mix(fair, belly, smoothstep(0.0, 0.6, gloom));
	// light bleeding through thin edges, strongest around the hidden sun or moon
	col += sun_color.rgb * (pow(sd, 7.0) * 0.32 + pow(sd, 40.0) * 0.9) * (1.0 - thick * 0.85) * mix(0.8, 1.0, gloom);
	return vec4(col, a * smoothstep(0.0, 0.1, y));
}

// Drifting pools of light on the sea under a broken ceiling: 1 = full sun, ~0.05 = under thick cloud.
float light_pool(sampler2D tex, vec2 p, float t) {
	float c = textureLod(tex, p * (1.0 / 1150.0) + vec2(t * (2.0 / 600.0), t * (1.0 / 600.0)) + 0.21, 1.0).r;
	return mix(1.0, 0.05 + 0.95 * smoothstep(0.64, 0.46, c), gloom);
}
