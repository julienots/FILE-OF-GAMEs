// Tout finit dans la gueule : l'avant part d'abord, l'arrière suit, le reste s'étire en fil.
uniform vec3 gueule = vec3(0.0); uniform float avale = 0.0; uniform vec3 centre = vec3(0.0); uniform float rayon = 1.0;
vec3 aspire(vec3 w, out float k) {
	k = 0.0; if (avale <= 0.0) return w;
	vec3 v = gueule - centre; float D = max(length(v), .001); vec3 a = v / D; vec3 q = w - centre; float l = dot(q, a); vec3 t = q - a * l; float s = clamp(.5 - .5 * l / rayon, 0.0, 1.0);
	float u = clamp(avale * 1.8 - s * .8, 0.0, 1.0); k = u * u * (1.35 * u + .65) * .5; k = u >= 1.0 ? 1.0 : clamp(k * (1.0 + .35 * u), 0.0, 1.0);
	float serre = mix(1.0, .15, smoothstep(0.0, .62, u)) * (1.0 - smoothstep(.72, 1.0, k)); float an = u * u * 3.0; float c = cos(an), n = sin(an); t = t * c + cross(a, t) * n;
	return centre + a * mix(l, D, k) + t * serre;
}
