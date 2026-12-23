shader_type sky;
// Ciels photographiques fondus selon l'heure ; soleil, lune, étoiles et voile d'horizon calculés.
uniform sampler2D jour : filter_linear, repeat_enable;
uniform sampler2D soir : filter_linear, repeat_enable;
uniform sampler2D aube : filter_linear, repeat_enable;
uniform sampler2D couvert : filter_linear, repeat_enable;
uniform vec4 parts;          // jour, soir, aube, nuit
uniform float couverture;
uniform float eclat = 1.0;
uniform vec3 teinte = vec3(1.0);
uniform vec3 soleil;         // direction vers le soleil
uniform vec3 lune;
uniform vec3 feu;            // couleur du disque solaire
uniform vec3 brume;          // couleur du brouillard : l'horizon s'y perd exactement
uniform vec3 halo;           // diffusion du soleil dans la brume (même loi que le brouillard du moteur)
uniform float voile = 0.2;   // hauteur du voile
uniform vec3 haut;           // éclairement ambiant : zénith, horizon, sol
uniform vec3 cote;
uniform vec3 bas;
uniform float derive;
uniform float eclair;
uniform float rouge;
vec3 pan(sampler2D t, vec3 r, vec3 s, float d) { float az = atan(r.x, -r.z) - atan(s.x, -s.z); vec3 c = textureLod(t, vec2(az / TAU + 0.5 + d, clamp(1.0 - 2.0 * asin(clamp(r.y, 0.0, 1.0)) / PI, 0.002, 0.994)), 0.0).rgb; return c * c * 4.0; }
float al(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float bv(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(al(i), al(i + vec2(1, 0)), f.x), mix(al(i + vec2(0, 1)), al(i + vec2(1, 1)), f.x), f.y); }
// Le rendu Compatibility attend du sRGB en sortie de ciel et le repasse lui-même en linéaire.
vec3 srvb(vec3 c) { return mix(1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308))); }
void sky() {
	vec3 r = EYEDIR;
	if (AT_CUBEMAP_PASS) {
		vec3 c = r.y > 0.0 ? mix(cote, haut, smoothstep(0.0, 0.7, r.y)) : mix(cote, bas, smoothstep(0.0, -0.25, r.y));
		COLOR = srvb(c + eclair * vec3(0.5, 0.58, 0.8));
	} else {
		float h = max(r.y, 0.0);
		vec3 q = normalize(vec3(r.x, h, r.z));
		vec3 c = vec3(0.0);
		if (parts.x > 0.002) c += parts.x * pan(jour, q, soleil, derive);
		if (parts.y > 0.002) c += parts.y * pan(soir, q, soleil, derive * 0.3);
		if (parts.z > 0.002) c += parts.z * pan(aube, q, soleil, derive * 0.3);
		if (couverture > 0.002 || eclair > 0.002) {
			vec3 k = pan(couvert, q, soleil, derive);
			c = mix(c, k * (1.0 - 0.45 * couverture) * (1.0 - parts.w * 0.86), couverture * 0.94);
		}
		if (parts.w > 0.002) {
			vec3 nu = pan(jour, q, lune, derive * 1.5);
			float g = smoothstep(0.35, 1.1, dot(nu, vec3(0.34)));
			g = mix(g, 1.0, couverture * 0.8);
			vec3 n = mix(vec3(0.010, 0.019, 0.040), vec3(0.026, 0.042, 0.070), pow(1.0 - h, 3.0));
			// Étoiles
			vec2 a = vec2(atan(q.x, -q.z) * 140.0 * max(sqrt(1.0 - h * h), 0.15), asin(h) * 140.0); vec2 ce = floor(a), f = fract(a) - 0.5;
			float t = al(ce); vec2 o = vec2(al(ce + 7.1), al(ce + 3.7)) * 0.6 - 0.3;
			float e = step(0.945, t) * smoothstep(0.15 + 0.13 * fract(t * 91.0), 0.0, length(f - o)) * (0.07 + 0.22 * fract(t * 231.0) + 1.5 * pow(fract(t * 517.0), 14.0));
			n += e * mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.86, 0.68), fract(t * 53.0)) * (1.0 - g) * smoothstep(0.06, 0.60, h);
			// Lune : disque aux mers sombres, halo dans les nuages
			vec3 lx = normalize(cross(lune, vec3(0.0, 1.0, 0.0))), ly = cross(lx, lune); vec2 m = vec2(dot(q, lx), dot(q, ly)) * step(0.0, dot(q, lune)) / 0.034 + step(dot(q, lune), 0.0) * 9.0; float d = length(m);
			float mers = 1.0 - 0.42 * smoothstep(0.42, 0.68, bv(m * 1.7 + 4.0)) - 0.16 * bv(m * 5.0);
			float mh = max(dot(q, lune), 0.0);
			n = mix(n, vec3(0.030, 0.043, 0.066) * (0.5 + 1.1 * dot(nu, vec3(0.34))) * (0.75 + 2.2 * pow(mh, 6.0)), g * 0.86);
			n += vec3(1.0, 0.95, 0.82) * 1.5 * mers * (1.0 - smoothstep(0.95, 1.0, d)) * (1.0 - 0.75 * g);
			n += vec3(0.36, 0.42, 0.50) * (0.30 * pow(mh, 90.0) + 0.10 * pow(mh, 9.0)) * (0.7 + 0.5 * g);
			c += n * parts.w;
		}
		c *= teinte * eclat;
		// Disque et couronne du soleil, percés par les nuages
		float s = max(dot(r, soleil), 0.0);
		c += feu * (smoothstep(0.99985, 0.99994, s) * 6.0 + 0.55 * pow(s, 700.0) + 0.16 * pow(s, 40.0)) * (1.0 - 0.95 * couverture);
		c += eclair * vec3(0.62, 0.70, 0.95) * (0.35 + 0.9 * dot(pan(couvert, q, soleil, derive), vec3(0.34)));
		c = mix(c, dot(c, vec3(0.42, 0.4, 0.18)) * vec3(1.9, 0.13, 0.07) + vec3(0.05, 0.0, 0.0), rouge * 0.94);
		vec3 b = brume + halo * pow(s, 8.0);
		COLOR = srvb(mix(c, b, (1.0 - smoothstep(0.0, voile, r.y)) * (r.y < 0.0 ? 1.0 : 0.97)));
	}
}
