// Ciel commun au dôme, aux reflets des vitres et à la mer : photos ramenées au soleil, étoiles, orage.
global uniform vec3 soleil;
global uniform vec4 ciel_mix;    // jour, couchant, voilé, orage
global uniform vec4 ciel_ho : source_color;
uniform sampler2D photo_jour : source_color, filter_linear, repeat_enable;
uniform sampler2D photo_soir : source_color, filter_linear, repeat_enable;
uniform sampler2D photo_voile : source_color, filter_linear, repeat_enable;
vec3 ciel_photo(vec3 d) {
	float az = atan(d.x, d.z) - atan(soleil.x, soleil.z); float y = clamp(d.y, 0.0, 1.0); float el = asin(y) / 1.5708;
	float u = 0.5 - az / 6.28319; vec3 c = vec3(0.0);
	if (ciel_mix.x > 0.004) { float se = clamp(asin(clamp(soleil.y, 0.0, 1.0)) / 1.5708, 0.12, 0.9); float e2 = el < se ? el / se * 0.35 : 0.35 + (el - se) / (1.0 - se) * 0.65; float haut = mix(e2, el, smoothstep(0.55, 1.6, abs(atan(sin(az), cos(az))))); vec3 a = texture(photo_jour, vec2(u, 1.0 - max(haut, 0.004))).rgb; float l = dot(a, vec3(0.33)); a = mix(vec3(l), a, 1.12) * vec3(1.02, 0.97, 1.08); c += ciel_mix.x * (a * a * 0.55 + a * 0.62) * 1.25; }
	if (ciel_mix.y > 0.004) { vec3 a = texture(photo_soir, vec2(u, 1.0 - max(el, 0.004))).rgb; c += ciel_mix.y * a * (0.75 + 0.6 * a) * vec3(1.02, 0.92, 0.88); }
	if (ciel_mix.z > 0.004) { vec3 a = texture(photo_voile, vec2(u, 1.0 - max(el, 0.004))).rgb; c += ciel_mix.z * a * 1.35; }
	float brume = exp(-y * 11.0); c = mix(c, ciel_ho.rgb, brume * 0.72);
	return c;
}
