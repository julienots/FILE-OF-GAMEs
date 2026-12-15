// Shared atmosphere helpers. Uses global uniforms driven by scripts/weather.gd.
global uniform vec3 sun_dir;
global uniform vec4 sun_color;
global uniform vec4 sky_top;
global uniform vec4 sky_horizon;
global uniform vec4 fog_color_g;
global uniform float storm_amount;
global uniform float night_amount;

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
	col += sun_color.rgb * glow * (1.0 - storm_amount * 0.75);
	// storm: everything greyer
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum) * vec3(0.9, 0.95, 1.0), storm_amount * 0.55);
	return col;
}

float atmo_sun_disc(vec3 dir) {
	float sd = max(dot(dir, normalize(sun_dir)), 0.0);
	return smoothstep(0.99955, 0.99975, sd);
}
