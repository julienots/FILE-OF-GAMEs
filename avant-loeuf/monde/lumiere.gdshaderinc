// Lumière calculée au sommet pour la végétation : une seule passe de dessin (le moteur en ferait deux, plus les ombres).
// monde.gd recopie ici l'état de ciel.gd ; les ombres des bâtiments et des arbres proches sont des boîtes et des boules.
uniform vec3 l_dir = vec3(0.3, 0.8, 0.3);
uniform vec3 l_dir_c = vec3(1.0);          // direct
uniform vec3 l_haut = vec3(0.4);
uniform vec3 l_cote = vec3(0.4);
uniform vec3 l_bas = vec3(0.15);
uniform vec4 l_boite[3];                   // centre xz, demi-côtés
uniform vec4 l_boite_y[3];                 // bas, haut
uniform vec4 l_boule[8];                   // feuillages : centre, rayon
uniform vec4 l_lampe[2];                   // lanternes : position, portée
uniform vec3 l_lampe_c[2];
float soleil_vu(vec3 p) {
	float s = 1.0;
	for (int i = 0; i < 3; i++) {
		vec3 c = vec3(l_boite[i].x, (l_boite_y[i].x + l_boite_y[i].y) * 0.5, l_boite[i].y), h = vec3(l_boite[i].z, (l_boite_y[i].y - l_boite_y[i].x) * 0.5, l_boite[i].w);
		vec3 q = 1.0 / (l_dir + vec3(1e-4)), a = (c - h - p) * q, b = (c + h - p) * q, mi = min(a, b), ma = max(a, b);
		float t0 = max(max(mi.x, mi.y), mi.z), t1 = min(min(ma.x, ma.y), ma.z);
		if (t1 > max(t0, 0.0)) s *= 1.0 - smoothstep(0.0, 0.35, t1 - max(t0, 0.0));
	}
	for (int i = 0; i < 8; i++) if (l_boule[i].w > 0.0) {
		vec3 e = l_boule[i].xyz - p; float t = dot(e, l_dir);
		if (t > 0.0) s *= 0.18 + 0.82 * smoothstep(0.72, 1.05, length(e - l_dir * t) / l_boule[i].w);
	}
	return s;
}
vec3 lampes(vec3 p) {
	vec3 r = vec3(0.0);
	for (int i = 0; i < 2; i++) if (l_lampe[i].w > 0.0) { float d = distance(p, l_lampe[i].xyz), k = max(1.0 - pow(d / l_lampe[i].w, 4.0), 0.0); r += l_lampe_c[i] * k * k / max(d, 0.4) * 0.7; }
	return r;
}
// n et p dans le monde ; ao : part de ciel ; tr : part de lumière qui traverse
vec3 eclaire(vec3 a, vec3 n, vec3 p, vec3 oeil, float ao, float tr) {
	vec3 am = (n.y > 0.0 ? mix(l_cote, l_haut * 0.65 + l_cote * 0.35, n.y) : mix(l_cote, l_bas, -n.y)) * ao;
	float s = soleil_vu(p), nl = dot(n, l_dir), face = max(dot(normalize(p - oeil), l_dir), 0.0);
	vec3 d = l_dir_c * s * (max(nl, 0.0) + tr * (0.35 * max(-nl, 0.0) + 0.9 * face * face * face)) * mix(ao, 1.0, 0.35);
	vec3 r = pow(max(a * am, vec3(1e-5)), vec3(0.4545)) + pow(max(a * d, vec3(0.0)), vec3(0.4545)) + pow(max(a * lampes(p), vec3(0.0)), vec3(0.4545));
	return pow(r, vec3(2.2));              // le moteur additionne ses passes en sRGB : même chose ici
}
