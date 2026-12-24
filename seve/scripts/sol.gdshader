shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Formes au sol : 0 ligne, 1 éventail, 2 disque, 3 anneau d'équipe, 4 onde, 5 feu, 6 menace, 7 racines du dépôt
uniform int forme = 0;
uniform vec2 taille = vec2(1.0);
uniform vec4 teinte : source_color = vec4(1.0);
uniform float a = 0.5;   // demi-largeur / demi-ouverture / progression
uniform float t = 0.0;
varying vec2 p;
void vertex() { p = VERTEX.xz * taille; }
float lis(float e0, float e1, float x) { return smoothstep(e0, e1, x); }
void fragment() {
	float r = length(p);
	float al = 0.0;
	vec3 c = teinte.rgb;
	if (forme == 0) {
		float L = taille.y;
		float x = abs(p.x), z = p.y + L;
		float d = max(x - a, max(-z, z - 2.0 * L));
		float bout = length(vec2(p.x, z - 2.0 * L + a)) - a;
		if (z > 2.0 * L - a) d = bout;
		al = (1.0 - lis(-0.02, 0.03, d)) * mix(0.16, 0.34, z / (2.0 * L));
		al += (1.0 - lis(0.02, 0.07, abs(d + 0.05))) * 0.55;
		al *= lis(0.3, 1.0, z);
	} else if (forme == 1) {
		float an = abs(atan(p.x, p.y));
		float R = taille.x;
		float d = max(r - R + 0.03, (an - a) * r);
		al = (1.0 - lis(-0.02, 0.03, d)) * mix(0.12, 0.36, r / R) + (1.0 - lis(0.02, 0.07, abs(d + 0.05))) * 0.55;
		al *= lis(0.3, 1.0, r);
	} else if (forme == 2) {
		float R = taille.x * 0.96;
		al = (1.0 - lis(R - 0.03, R, r)) * (0.08 + 0.2 * r * r / (R * R)) + (1.0 - lis(0.03, 0.09, abs(r - R + 0.07))) * 0.7;
	} else if (forme == 3) {
		float R = taille.x * 0.8;
		al = (1.0 - lis(0.035, 0.075, abs(r - R))) * 0.95 + (1.0 - lis(R - 0.1, R, r)) * 0.2;
		if (a > 0.5) { float k = abs(p.x) + (p.y - R) * 0.75; if (p.y > R + 0.02) al = max(al, 1.0 - lis(0.13, 0.17, k)); }
	} else if (forme == 4) {
		float R = taille.x * mix(0.15, 0.97, 1.0 - pow(1.0 - a, 3.0));
		float e = mix(0.55, 0.05, a);
		al = (1.0 - lis(0.0, e, R - r)) * (1.0 - lis(R - 0.02, R + 0.03, r)) * (1.0 - a * a);
		c = mix(c, vec3(1.0), 0.35 * (1.0 - a));
	} else if (forme == 5) {
		float an = atan(p.x, p.y);
		float R = taille.x * (0.8 + 0.09 * sin(an * 5.0 + t * 5.0) + 0.07 * sin(an * 8.0 - t * 7.0));
		float k = r / R;
		al = (1.0 - lis(0.92, 1.0, k)) * a;
		c = mix(vec3(1.0, 0.93, 0.5), c, lis(0.25, 0.75, k + 0.12 * sin(r * 9.0 - t * 9.0)));
		c = mix(c, c * 0.72, lis(0.8, 0.86, k));
		al *= 0.88;
	} else if (forme == 6) {
		float R = taille.x * 0.97;
		al = (1.0 - lis(R - 0.03, R, r)) * 0.2 + (1.0 - lis(0.03, 0.09, abs(r - R + 0.07))) * 0.9;
		al += (1.0 - lis(R * a - 0.03, R * a, r)) * 0.32;
	} else if (forme == 8) {
		// cercle de lune : bord net, vagues lentes, étoiles
		float R = taille.x * 0.97 * (0.3 + 0.7 * a);
		float an = atan(p.x, p.y);
		al = (1.0 - lis(R - 0.03, R, r)) * (0.14 + 0.16 * r * r / (R * R));
		al += (1.0 - lis(0.05, 0.12, abs(r - R + 0.12))) * 0.9;
		al += (1.0 - lis(0.02, 0.06, abs(r - R * 0.78))) * 0.45 * step(0.0, sin(an * 16.0 + t * 1.2));
		float o = fract(t * 0.35);
		al += (1.0 - lis(0.0, 0.35, abs(r - R * o))) * 0.22 * (1.0 - o) * step(r, R);
		al *= a;
	} else {
		float R = taille.x * 0.97;
		float an = atan(p.x, p.y);
		float onde = R - 0.12 + 0.07 * sin(an * 14.0 + t * 1.5);
		al = (1.0 - lis(0.04, 0.09, abs(r - onde))) * (0.55 + 0.45 * sin(an * 3.0 - t * 3.0)) * a;
		al += (1.0 - lis(R - 0.5, R, r)) * 0.1 * a;
	}
	ALBEDO = c;
	ALPHA = clamp(al, 0.0, 1.0) * teinte.a;
}
