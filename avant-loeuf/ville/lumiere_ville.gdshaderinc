// Lumière de la ville : une seule passe de dessin pour tout le bâti. ville.gd recopie ici l'état de ciel.gd (lampe_ciel).
// Les ombres portées des bâtiments viennent d'une carte de hauteur d'ombre (ombres.gd) : au point xz, tout ce qui est sous la valeur lue est à l'ombre.
uniform vec3 l_dir = vec3(0.3, 0.8, 0.3);
uniform vec3 l_dir_c = vec3(1.0);
uniform vec3 l_haut = vec3(0.4);
uniform vec3 l_cote = vec3(0.4);
uniform vec3 l_bas = vec3(0.15);
uniform float nuit = 0.0;                  // 0 jour, 1 nuit : réverbères et fenêtres
uniform sampler2D ombres : filter_linear, repeat_disable;
uniform sampler2D plan : filter_linear, repeat_disable;       // R bord de chaussée, V distance aux murs, B réverbères, A végétation
uniform sampler2D degats : filter_linear, repeat_disable;     // R gravats et brûlé, V réverbères éteints
uniform vec4 l_poule[3];                   // la poule en trois boules : centre, rayon
uniform vec4 l_lampe[4];                   // feux, explosions, projecteurs : position, portée
uniform vec3 l_lampe_c[4];
const float COTE = 600.0;
vec2 sur_plan(vec2 p) { return p / (2.0 * COTE) + 0.5; }
float haut_ombre(vec2 p) { float r = texture(ombres, sur_plan(p)).r; return r * r * 230.0 - 12.0; }
float soleil_vu(vec3 p, vec3 n) {
	vec2 q = p.xz + n.xz * 1.9; float doux = 0.35 + 0.02 * max(p.y, 0.0);
	float s = max(abs(q.x), abs(q.y)) > COTE - 2.0 ? 1.0 : smoothstep(-doux, doux, p.y + 0.9 + 0.8 * abs(n.y) - haut_ombre(q));
	for (int i = 0; i < 3; i++) if (l_poule[i].w > 0.0) {
		vec3 e = l_poule[i].xyz - p; float t = dot(e, l_dir);
		if (t > 0.0) s *= 0.12 + 0.88 * smoothstep(0.80, 1.08, length(e - l_dir * t) / l_poule[i].w);
	}
	return s;
}
vec3 reverbere(vec3 p, vec3 n) {
	if (nuit <= 0.01) return vec3(0.0);
	vec2 u = sur_plan(p.xz + n.xz * 1.2); float l = texture(plan, u).b * (1.0 - texture(degats, u).g) + 0.075, h = p.y - 1.0;       // le terme constant : la lueur que toute la ville renvoie dans ses rues
	return vec3(1.0, 0.62, 0.29) * l * 1.9 * nuit * exp(-max(h - 2.5, 0.0) * 0.12) * (0.75 + 0.25 * abs(n.y));
}
vec3 lampes(vec3 p, vec3 n) {
	vec3 r = vec3(0.0);
	for (int i = 0; i < 4; i++) if (l_lampe[i].w > 0.0) { vec3 e = l_lampe[i].xyz - p; float d = length(e), k = max(1.0 - pow(d / l_lampe[i].w, 4.0), 0.0); r += l_lampe_c[i] * k * k * (0.25 + 0.75 * max(dot(n, e / max(d, 0.01)), 0.0)) / (1.0 + 12.0 * d * d / (l_lampe[i].w * l_lampe[i].w)); }
	if (nuit > 0.0 && l_poule[0].w > 0.0) { vec3 e = l_poule[0].xyz - p; float d = length(e), q = l_poule[0].w * 7.0 + 3.0, k = max(1.0 - d / q, 0.0); r += vec3(0.60, 0.13, 0.05) * k * k * (0.35 + 0.65 * max(dot(n, e / max(d, 0.01)), 0.0)) * nuit; }       // braise de la poule sur ce qui l'entoure
	return r;
}
vec3 ambiante(vec3 n) { return n.y > 0.0 ? mix(l_cote, l_haut * 0.65 + l_cote * 0.35, n.y) : mix(l_cote, l_bas, -n.y); }
vec3 ajoute(vec3 a, vec3 b, vec3 c) { return pow(pow(max(a, vec3(1e-5)), vec3(0.4545)) + pow(max(b, vec3(0.0)), vec3(0.4545)) + pow(max(c, vec3(0.0)), vec3(0.4545)), vec3(2.2)); }   // le moteur additionne ses passes en sRGB : même chose ici
// a : couleur, n et p dans le monde, ao : part de ciel vue, br : brillance 0..1, o : direction vers l'oeil
vec3 eclaire(vec3 a, vec3 n, vec3 ng, vec3 p, vec3 o, float ao, float br) {
	float s = dot(ng, l_dir) > -0.05 ? soleil_vu(p, ng) : 0.0, nl = max(dot(n, l_dir), 0.0) * mix(smoothstep(0.04, 0.26, dot(ng, l_dir)), 1.0, abs(ng.y)); vec3 h = normalize(o + l_dir);
	float sp = br > 0.02 ? pow(max(dot(n, h), 0.0), mix(12.0, 180.0, br)) * br * 1.6 : 0.0;
	return ajoute(a * ambiante(n) * ao, (a * nl + vec3(sp)) * l_dir_c * s * mix(ao, 1.0, 0.45), a * (reverbere(p, ng) + lampes(p, n)));
}
vec4 code(vec2 c) { float a = floor(c.y); return vec4(floor(c.x + 0.5), mod(a, 16.0), floor(a / 16.0) - 1.0, c.y - a); }       // CUSTOM0 : numéro, couche, type de travée ou -1, crasse
