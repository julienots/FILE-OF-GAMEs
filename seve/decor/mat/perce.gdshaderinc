// Trouée tramée autour des acteurs cachés derrière. À part : un "discard" empêche le tri rapide des petits GPU.
uniform vec3 ecran[8];
uniform int nb = 0;
bool perce(vec3 v, vec2 pix) {
	vec2 p = v.xy / -v.z;
	float t = 1.0;
	for (int i = 0; i < nb; i++) {
		if (-v.z < ecran[i].z - 0.3) t = min(t, smoothstep(0.035, 0.075, distance(p, ecran[i].xy)));
	}
	float b = fract(52.9829189 * fract(dot(floor(pix), vec2(0.06711056, 0.00583715))));
	return t < 0.99 && b > t + 0.14;
}
