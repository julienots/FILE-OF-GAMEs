// Tout le bâti : murs, toits, façades à travées, intérieurs vus par les trous. L'état de chaque bâtiment est lu dans une texture, au sommet.
// CUSTOM0 : numéro, couche, type de travée ou -1, crasse. UV en travées et UV2 = taille de la travée (m), ou UV en carreaux et UV2 = 0.
#include "res://ville/lumiere_ville.gdshaderinc"
uniform sampler2DArray mur_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray mur_nor : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray fac_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray fac_nor : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D enseignes : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform sampler2D ciel_img : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D etat : filter_nearest, repeat_disable;       // 6 x n : (chute, sens, vitres, courant) trou trou trou (x, y, z, H) (rayon, genre, ., .)
uniform float finesse = 1.0;                                    // 0 : pas d'intérieurs derrière les vitres
global uniform float wet;
varying vec3 wp; varying vec3 wn; varying vec3 teinte; varying float ao; varying vec3 rep;       // rep : position au repos
varying flat vec4 c0; varying flat vec4 et; varying flat vec4 pied; varying flat vec4 mode;       // mode : rayon, 1 = charpente qui bascule d'un bloc, hauteur de l'assise au-dessus du sol
#ifdef ABIME
varying flat vec4 t0; varying flat vec4 t1; varying flat vec4 t2;
#endif
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	c0 = code(CUSTOM0.xy); int i = int(c0.x);
	et = texelFetch(etat, ivec2(0, i), 0); pied = texelFetch(etat, ivec2(4, i), 0);
#ifdef ABIME
	t0 = texelFetch(etat, ivec2(1, i), 0); t1 = texelFetch(etat, ivec2(2, i), 0); t2 = texelFetch(etat, ivec2(3, i), 0);
#endif
	mode = texelFetch(etat, ivec2(5, i), 0); rep = VERTEX; wn = NORMAL; teinte = COLOR.rgb * 2.0; ao = COLOR.a;
	float h = VERTEX.y - pied.y;
	if (mode.y > 0.5) {                                         // jambes et fût de la grande tour : ça plie au pied, ça se couche de tout son long et ça s'écrase
		if (et.x > 0.0) {
			float t = min(et.x, 1.0), an = 1.5708 * pow(t, 2.4); vec3 s = vec3(cos(et.y), 0.0, sin(et.y)), k = VERTEX - pied.xyz; float av = dot(k, s), z = floor(h / 9.0), g = h1(vec2(z, c0.x)) - 0.5, a = an * (1.0 - 0.22 * clamp(h / pied.w, 0.0, 1.0) * (1.0 - t)); vec3 lat = k - s * av - vec3(0.0, k.y, 0.0);
			float c = cos(a), si = sin(a), sol = pied.y - mode.z, y = pied.y - mode.z * smoothstep(0.45, 1.0, t) + h * c - av * si, x = av * c + h * si; float ec = smoothstep(0.93, 1.0, t);
			y = max(y, sol + (y - sol) * 0.12 + 0.25); y = mix(y, sol + (y - sol) * (0.55 + 0.35 * g), ec); lat += vec3(-s.z, 0.0, s.x) * g * 2.6 * ec; VERTEX = vec3(pied.x, 0.0, pied.z) + s * x + lat + vec3(0.0, y, 0.0);
			float ns = dot(wn, s); wn += s * (ns * c + wn.y * si - ns) + vec3(0.0, wn.y * c - ns * si - wn.y, 0.0);
		}
	}
	else if (et.x > 1.5) VERTEX.y = pied.y + min(h, 4.4);            // ruine : il reste le bas des murs, rogné au fragment
	else if (et.x > 0.0) {                                      // effondrement : les étages s'écrasent par le bas, l'ensemble penche et se disloque
		float t = et.x, H = pied.w, d = H * t * t * 1.12, a = h - d; vec2 s = vec2(cos(et.y), sin(et.y));
		vec3 m = floor(rep / vec3(3.7, 3.3, 3.7)); float g = h1(m.xz + m.y * 3.1), g2 = h1(m.zy + m.x * 1.7);
		float bas = 0.4 + 1.6 * g, ec = (1.0 - smoothstep(-6.0, 2.0, a)); a -= (g - 0.3) * 5.0 * t * t * smoothstep(0.0, 6.0, h);
		vec2 k = VERTEX.xz - pied.xz; float penche = 0.28 * t * t * (H > 14.0 ? 1.0 : 0.6);
		VERTEX.xz += s * max(a, 0.0) * penche + k * (ec * 0.22 + 0.10 * t * t * g2) + (vec2(g, g2) - 0.5) * 3.2 * t * t;
		VERTEX.y = pied.y + max(a, bas * smoothstep(0.0, 3.0, h) * (1.0 - 0.5 * t)) - length(k) * penche * 0.10;
	}
	wp = VERTEX;
}
vec3 ciel_vu(vec3 r) {       // reflet du ciel de l'heure, avec les nuages de la photo et la ligne des toits d'en face
	vec3 c = mix(l_cote, l_haut, smoothstep(0.0, 0.7, r.y)) * 1.25; vec2 u = vec2(atan(r.x, -r.z) / 6.2832 + 0.5, acos(clamp(r.y, -1.0, 1.0)) / 3.1416);
	float g = dot(textureLod(ciel_img, u, 1.0).rgb, vec3(0.33)); return c * (0.55 + 0.9 * g);
}
// Pièces vues par une ouverture : boîte de l x h x p mètres, q = position dans la pièce (m) sur le plan d'entrée, v = rayon entrant (u, haut, profondeur)
vec4 piece(vec2 q, vec3 v, vec3 b, float g, out float prof) {
	vec3 iv = 1.0 / (abs(v) + 1e-4); float tx = (v.x > 0.0 ? b.x - q.x : q.x) * iv.x, ty = (v.y > 0.0 ? b.y - q.y : q.y) * iv.y, tz = b.z * iv.z, t = min(min(tx, ty), tz);
	vec3 p = vec3(q, 0.0) + v * t; prof = p.z / b.z; vec3 papier = 0.30 + 0.32 * vec3(fract(g * 7.3), fract(g * 13.7), fract(g * 5.1)); papier = mix(vec3(dot(papier, vec3(0.33))), papier, 0.75) * vec3(1.08, 0.98, 0.86); vec3 c;
	if (t == ty) c = v.y > 0.0 ? vec3(0.62, 0.60, 0.55) : texture(mur_col, vec3(p.xz / 1.6, 14.0)).rgb * 0.8;
	else { vec2 w = t == tz ? p.xy : p.zy; float ray = 0.90 + 0.10 * step(0.5, fract(w.x * (2.0 + floor(g * 5.0)))); c = papier * ray; if (w.y < 0.9) c *= 0.72; if (w.y < 0.14 || abs(w.y - 0.9) < 0.03) c = vec3(0.42, 0.38, 0.32);
		if (t == tz) { vec2 d = abs(w - vec2(b.x * (0.3 + 0.4 * fract(g * 3.3)), 1.05)) - vec2(0.45, 1.05); if (max(d.x, d.y) < 0.0) c = vec3(0.20, 0.14, 0.09) * (max(d.x, d.y) > -0.07 ? 1.5 : 1.0); else { d = abs(w - vec2(b.x * fract(g * 9.1), 1.65)) - vec2(0.32, 0.24); if (max(d.x, d.y) < 0.0) c = max(d.x, d.y) > -0.04 ? vec3(0.34, 0.24, 0.10) : vec3(0.16, 0.18, 0.14); } } }
	float coin = min(min(q.x + v.x * t, b.x - q.x - v.x * t), min(q.y + v.y * t, b.y - q.y - v.y * t)); return vec4(c * (0.62 + 0.38 * smoothstep(0.0, 0.7, max(coin, t == ty ? 0.7 : coin))), t);
}
