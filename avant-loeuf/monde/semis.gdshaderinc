// Semis sans fin autour de l'oeil : un MultiMesh fixe par plante, répété sur des carreaux dont l'origine est donnée en
// uniforme. Le relief et les masques sont lus ici, dans le sommet : aucune donnée ne remonte par le processeur.
#include "res://monde/terrain.gdshaderinc"
uniform vec4 carreaux[128];                // xz origine, z tirage, w libre
uniform float cote = 4.0;
uniform vec4 portee = vec4(-2.0, -1.0, 20.0, 24.0);
uniform vec4 pa = vec4(0.0);               // densité = pa.masque_a + pb.masque_b + pm.masque_moy + p0
uniform vec4 pb = vec4(0.0);
uniform vec4 pm = vec4(0.0);
uniform float p0 = 0.0;
uniform vec4 taille = vec4(1.0, 0.0, 0.2, 0.0); // base, part de la hauteur d'herbe, hasard, étalement (0 : proportionnel)
uniform float incline = 0.0;               // 1 : épouse la pente du sol
uniform float souple = 1.0;
uniform float densite = 1.0;               // réglage de qualité
uniform vec4 marche[8];                    // xz, force, rayon : là où l'on passe, les tiges s'écartent
global uniform float wind;
global uniform float wet;
varying vec3 tint;                         // tirage, sécheresse, hauteur relative
varying float brou;
bool seme(inout vec3 v, inout vec3 n, vec4 tirage, float flex, vec3 oeil, int id, mat4 mm, float temps, out vec3 pied, out vec3 ti, out float br_) {
	pied = vec3(0.0); ti = vec3(0.0); br_ = 1.0;
	vec4 ca = carreaux[int(mm[3].y + 0.5)];
	vec3 l = mm[3].xyz;
	float k = floor(ca.z * 4.0);
	vec2 q = k < 1.0 ? l.xz : (k < 2.0 ? vec2(cote - l.z, l.x) : (k < 3.0 ? vec2(cote - l.x, cote - l.z) : vec2(l.z, cote - l.x)));
	highp vec2 p = ca.xy + q;
	pied = vec3(p.x, 0.0, p.y);
	float d = distance(p, oeil.xz);
	tirage.yzw = fract(tirage.yzw + ca.z * vec3(3.71, 5.37, 1.93));   // x reste : il classe les pieds du carreau
	float vu = smoothstep(portee.x, portee.y, d) * (1.0 - smoothstep(portee.z, portee.w, d)) * (1.0 - smoothstep(9.0, 16.0, oeil.y - hauteur(p)));   // vu d'en haut, le sol suffit
	if (vu <= 0.0) return false;
	vec4 mo = textureLod(m_moy, (p - MOY.xy) / MOY.z, 0.0), fa = vec4(0.0), fb;
	vec4 br = textureLod(bruit, p * 0.0083, 0.0), bm = textureLod(bruit, p * 0.061, 0.0);
	if (dans(p, FIN)) { vec2 u = (p - FIN.xy) / FIN.z; fa = textureLod(m_fin_a, u, 0.0); fb = textureLod(m_fin_b, u, 0.0); fb.g *= 1.0 - smoothstep(0.1, 0.5, mo.g); fb.g *= 1.0 - 0.9 * mo.r; }
	else fb = vec4(mo.b, (1.0 - 0.9 * mo.r) * (1.0 - smoothstep(0.1, 0.5, mo.g)) * (1.0 - mo.a) * smoothstep(0.02, 0.10, mo.b), 0.0, smoothstep(0.5, 0.9, bm.r));
	float dens = min(dot(fa, pa) + dot(fb, pb) + dot(mo, pm) + p0, 1.0) * densite;
	dens *= vu;
	if (tirage.x > dens) return false;
	float h = hauteur(p);
	pied.y = h;
	float ht = (taille.x + taille.y * fb.r) * (1.0 + taille.z * (tirage.y * 2.0 - 1.0));
	mat3 r = mat3(mm); v = r * v; n = r * n;
	vec3 loc = v * vec3(taille.w > 0.0 ? mix(1.0, ht, taille.w) : ht); loc.y = v.y * ht;
	float rel = v.y;
	if (incline > 0.0) { vec3 np = pente(p, 0.2); loc.y -= dot(loc.xz, np.xz) / np.y; n = normalize(n + vec3(np.x, 0.0, np.z) * 0.8); }
	// Vent : rafales qui courent sur le champ, frisson des pointes.
	float f2 = flex * flex * souple * min(ht, 1.2);
	vec2 dir = vec2(0.86, 0.51);
	float raf = textureLod(bruit, p * 0.019 - dir * temps * 0.045, 0.0).r;
	float g = wind * (0.25 + 1.5 * raf * raf);
	loc.xz += dir * f2 * g * 0.62 + f2 * wind * 0.09 * vec2(sin(temps * 3.1 + tirage.z * 30.0 + p.x), cos(temps * 2.7 + tirage.y * 30.0 + p.y));
	loc.y -= f2 * g * g * 0.20;
	// Passage de la poule
	if (d < 14.0) for (int i = 0; i < 8; i++) {
		vec2 e = p + loc.xz - marche[i].xy; float t = length(e);
		float c = (1.0 - smoothstep(marche[i].w * 0.35, marche[i].w, t)) * marche[i].z;
		if (c > 0.0) { loc.xz += e / max(t, 0.02) * c * min(rel * ht, 0.6) * 0.75; loc.y *= 1.0 - 0.62 * c * min(flex * 1.6, 1.0); }
	}
	loc *= smoothstep(0.0, 0.22, (dens - tirage.x) / max(dens / max(vu, 0.01), 0.05) + 0.05);
	v = pied + loc;
	ti = vec3(tirage.z, smoothstep(0.52, 0.85, br.r * 0.6 + bm.g * 0.4), rel);
	br_ = 0.74 + 0.34 * br.a + 0.22 * bm.r;
	br_ *= 1.0 - 0.22 * mo.r;           // sous les arbres
	return true;
}
