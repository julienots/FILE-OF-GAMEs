shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// Tous les astres avalables. genre 0 : roche nue (Lune, Mercure), 1 : roche avec un peu d'air (Mars), 2 : nuages (Vénus, géantes).
#include "commun.gdshaderinc"
#include "aspire.gdshaderinc"
uniform int genre = 0; uniform samplerCube couleur : filter_linear_mipmap; uniform samplerCube relief : filter_linear_mipmap; uniform samplerCube craquelures : filter_linear_mipmap; uniform samplerCube bruits : filter_linear_mipmap;
uniform sampler2D anneaux : filter_linear_mipmap, repeat_disable; uniform vec4 anneau = vec4(0.0, 1.0, 0.0, 0.0);   // axe (monde), 1 s'il y a des anneaux
uniform vec3 astre = vec3(0.0); uniform vec3 lumiere = vec3(3.0); uniform vec3 air = vec3(0.0); uniform float bosses = 1.0; uniform float vents = 0.0; uniform vec3 coeur = vec3(1.0, .42, .08); uniform float gain = 1.0;
varying vec3 v_d; varying vec3 v_n; varying vec3 v_w; varying vec3 v_o; varying float v_k; varying mat3 v_m;
void vertex() {
	mat3 M = mat3(MODEL_MATRIX); vec3 c = MODEL_MATRIX[3].xyz; vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float k, z; vec3 p = aspire(w, k); vec3 n = normalize(M * VERTEX); v_o = w;
	if (avale > 0.0) { vec3 a = normalize(cross(n, abs(n.y) < .9 ? vec3(0, 1, 0) : vec3(1, 0, 0))); vec3 b = cross(n, a); float e = rayon * .04; vec3 pa = aspire(c + normalize(n + a * .04) * rayon, z) - p, pb = aspire(c + normalize(n + b * .04) * rayon, z) - p; vec3 q = cross(pa, pb); q = dot(q, q) > 1e-9 ? normalize(q) : n; n = normalize(mix(n, dot(q, n) < 0.0 ? -q : q, smoothstep(0.0, .1, avale))); }
	v_d = normalize(VERTEX); v_n = n; v_w = p; v_k = k; v_m = mat3(normalize(M[0]), normalize(M[1]), normalize(M[2])); VERTEX = p; POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	vec3 d = normalize(v_d), v = normalize(CAMERA_POSITION_WORLD - v_w), n = normalize(v_n), s = normalize(astre - v_w); float niv = niveau(d); vec3 al; float h = dot(n, s);
	if (genre < 2) {
		al = lin(lis(couleur, d, niv)); vec3 re = lis(relief, d, niv); vec2 p = (re.rg * 2.0 - 1.0) * bosses; vec3 e = est(d); n = normalize(n - v_m * (e * p.x + cross(d, e) * p.y));
	} else {
		// Vents : chaque bande file à sa vitesse. Deux lectures décalées dans le temps se relaient, le dessin ne se déchire jamais.
		float la = asin(clamp(d.y, -1.0, 1.0)); float u = (sin(la * 11.0 + .6) * .6 + sin(la * 23.0) * .4) * cos(la) * vents; float t = TIME * .035; float f1 = fract(t), f2 = fract(t + .5); vec3 w = (lis(bruits, autour_y(d * vec3(1.0, 1.0, 1.0), TIME * .004), niv) - .5) * .030 * vents;
		vec3 a = lis(couleur, autour_y(normalize(d + w * (f1 - .5)), u * (f1 - .5) * .22), niv), b = lis(couleur, autour_y(normalize(d + w * (f2 - .5)), u * (f2 - .5) * .22), niv); al = lin(mix(a, b, abs(f1 * 2.0 - 1.0)));
	}
	float nl = dot(n, s), nv = max(dot(normalize(v_n), v), 0.0); float dif;
	if (genre == 0) { float l = max(nl, 0.0); dif = mix(l, 1.15 * l / (l + nv + .12) , .55) * smoothstep(-.015, .05, h); }          // poussière lunaire : presque plate face au Soleil
	else if (genre == 1) dif = max(nl, 0.0) * smoothstep(-.03, .10, h);
	else dif = pow(clamp(h * .92 + .08, 0.0, 1.0), .85) * mix(.55, 1.0, pow(nv, .5));                                      // nuages : la lumière contourne un peu
	// Ombre des anneaux sur la planète
	if (anneau.w > .5) { float dn = dot(s, anneau.xyz); float t = -dot(v_o - centre, anneau.xyz) / (abs(dn) < 1e-4 ? 1e-4 : dn); float r = length(v_o + s * t - centre) / rayon; float o = t > 0.0 && r > 1.11 && r < 2.35 ? textureLod(anneaux, vec2((r - 1.11) / 1.24, .5), 2.0).a : 0.0; dif *= 1.0 - .86 * o * (1.0 - smoothstep(0.0, .4, avale)); }
	vec3 col = al * gain * (lumiere * dif + vec3(.010, .013, .022));
	float ep = pow(1.0 - nv, 3.0); float jo = smoothstep(-.18, .35, h); col += air * lumiere * (ep * 1.1 + .05) * jo; if (genre == 2) col += air * lumiere * pow(1.0 - nv, 6.0) * jo * .8;
	// Avalé : la croûte se fend, le dedans luit, l'arrière s'assombrit
	if (avale > 0.0) { vec3 cr = lis(craquelures, d.zxy, niv); float f = smoothstep(0.0, .35, avale) * (.45 + .55 * smoothstep(0.0, .5, v_k)); float z = max(smoothstep(1.0 - .42 * f, 1.0 - .20 * f, cr.r), smoothstep(1.0 - .30 * f, 1.0 - .12 * f, cr.g) * .7) * smoothstep(.0, .12, avale); col *= 1.0 - .55 * smoothstep(1.0 - .75 * f, 1.0, cr.r) * step(.02, avale); vec3 fe = coeur * (coeur * 1.6 + .25); col = mix(col, fe * (.9 + .8 * cr.b), z); col += fe * smoothstep(.25, 1.0, v_k) * .35; }
	ALBEDO = col;
}
