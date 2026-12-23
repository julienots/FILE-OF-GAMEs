shader_type spatial;
render_mode cull_disabled;
// Lourde étoffe noire doublée de rouge : surface lissée et plissée ici, à partir de la nappe simulée. Lames d'acier cousues en haut, ourlet brûlé.
const int C = 9;
const int R = 11;
uniform vec3 pts[99];
uniform vec4 dehors : source_color = vec4(0.03, 0.03, 0.034, 1.0);
uniform vec4 dedans : source_color = vec4(0.30, 0.012, 0.008, 1.0);
uniform vec4 ourlet : source_color = vec4(0.28, 0.29, 0.31, 1.0);
uniform vec4 lueur : source_color = vec4(1.0, 0.40, 0.12, 1.0);
uniform float dechire = 1.0;
uniform float lames = 1.0;
uniform float force = 0.7;
global uniform float nuit;
global uniform vec4 teinte_ciel : source_color;
uniform float pli = 1.0;
varying float creux;
float h(vec2 p){ return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p){ vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex(){
	vec2 g = UV * vec2(float(C - 1), float(R - 1)); ivec2 i = ivec2(min(floor(g), vec2(float(C - 2), float(R - 2)))); vec2 f = g - vec2(i); vec2 f2 = f * f, f3 = f2 * f;
	vec4 wx = 0.5 * vec4(-f3.x + 2.0 * f2.x - f.x, 3.0 * f3.x - 5.0 * f2.x + 2.0, -3.0 * f3.x + 4.0 * f2.x + f.x, f3.x - f2.x); vec4 wy = 0.5 * vec4(-f3.y + 2.0 * f2.y - f.y, 3.0 * f3.y - 5.0 * f2.y + 2.0, -3.0 * f3.y + 4.0 * f2.y + f.y, f3.y - f2.y);
	vec4 dx = 0.5 * vec4(-3.0 * f2.x + 4.0 * f.x - 1.0, 9.0 * f2.x - 10.0 * f.x, -9.0 * f2.x + 8.0 * f.x + 1.0, 3.0 * f2.x - 2.0 * f.x); vec4 dy = 0.5 * vec4(-3.0 * f2.y + 4.0 * f.y - 1.0, 9.0 * f2.y - 10.0 * f.y, -9.0 * f2.y + 8.0 * f.y + 1.0, 3.0 * f2.y - 2.0 * f.y);
	vec3 P = vec3(0.0), U = vec3(0.0), V = vec3(0.0);
	for (int b = 0; b < 4; b++) { vec3 l = vec3(0.0), d = vec3(0.0); int y = clamp(i.y + b - 1, 0, R - 1) * C; for (int a = 0; a < 4; a++) { vec3 q = pts[y + clamp(i.x + a - 1, 0, C - 1)]; l += q * wx[a]; d += q * dx[a]; } P += l * wy[b]; U += d * wy[b]; V += l * dy[b]; }
	U *= float(C - 1); V *= float(R - 1); vec3 N = normalize(cross(V, U) + vec3(0.0, 1e-6, 0.0));
	// Plis verticaux partis des épaules, plus amples vers le bas
	float A = pli * (0.005 + 0.026 * smoothstep(0.05, 0.8, UV.y)); float p1 = UV.x * 29.0 + 1.3 * sin(UV.y * 2.6 + UV.x * 3.0) + 0.7 * sin(TIME * 0.9 + UV.y * 4.0); float p2 = UV.x * 47.0 - UV.y * 2.0 + 1.7;
	float hh = sin(p1) + 0.35 * sin(p2); float du = (cos(p1) * (29.0 + 3.9 * cos(UV.y * 2.6 + UV.x * 3.0)) + 0.35 * cos(p2) * 47.0) * A; creux = hh;
	VERTEX = P + N * (hh + 1.32) * A; // plis toujours vers le dehors : jamais dans le corps
	 NORMAL = normalize(N - U * du / max(dot(U, U), 0.02));
}
void fragment(){
	vec2 u = UV; float dc = abs(u.x - 0.5); float bas = 0.965 - 0.12 * dechire * n(vec2(u.x * 9.0, 2.0)) - 0.09 * dechire * n(vec2(u.x * 31.0, 7.0)) - dechire * 0.16 * smoothstep(0.62, 0.95, n(vec2(u.x * 14.0 + 3.0, 11.0))); if (u.y > bas) discard;
	float cote = min(u.x, 1.0 - u.x) - 0.012 * dechire * n(vec2(u.y * 26.0, 5.0)); if (cote < 0.0) discard;
	float bd = min(cote * 1.1, bas - u.y); vec2 w = u * vec2(210.0, 240.0); float d = clamp(1.0 - length(fwidth(w)) * 0.6, 0.0, 1.0);
	float fil = 0.5 + 0.5 * sin(w.x * 6.283) * sin(w.y * 6.283); float us = n(u * vec2(22.0, 30.0)); float gr = n(u * vec2(6.0, 5.0));
	vec3 c = (FRONT_FACING ? dehors.rgb : dedans.rgb) * (0.60 + 0.35 * mix(0.5, fil, d) + 0.5 * us * gr) * (0.86 + 0.14 * clamp(creux, -1.0, 1.0)); float m = 0.0, r = (FRONT_FACING ? 0.80 : 0.62) - 0.14 * us; float ht = 0.0; float em = 0.0;
	if (FRONT_FACING) {
		// Écailles de fer en pointe, de plus en plus rares vers le bas
		float la = mix(1.0, 1.75, u.y); vec2 q = vec2((u.x - 0.5) * la * 24.0, u.y * 26.0); float ra = floor(q.y); float reste = 0.0; float pres = 1.0 - smoothstep(0.05, 0.16, fwidth(q.x) + fwidth(q.y) * 0.5);
		for (int k = 0; k < 2; k++) { float l = ra - float(k); vec2 z = vec2(q.x + mod(l, 2.0) * 0.5, 0.0); float ci = floor(z.x); float x = fract(z.x) - 0.5; float y = q.y - l; float al = h(vec2(ci, l)); float lon = 1.25 + 0.6 * al; float forme = 0.52 - abs(x) - 0.52 * smoothstep(0.55, lon, y); float ici = step(0.0, forme) * step(l / 26.0 + 0.16 * al, 0.36 * lames - 0.28 * dc * lames) * (1.0 - reste);
			if (ici > 0.5) { reste = 1.0; float ar = smoothstep(0.09, 0.02, forme) * pres + 0.12 * (1.0 - pres); c = mix(vec3(0.075, 0.078, 0.088) * (0.6 + 0.8 * mix(0.5, al, pres)), vec3(0.42, 0.44, 0.48), ar * (0.4 + 0.6 * us)); m = 0.92; r = 0.36 + 0.22 * us - 0.1 * ar + 0.22 * (1.0 - pres); ht = ((0.35 - abs(x)) * 0.010 + y * 0.005) * pres; em = smoothstep(0.93, 0.97, al) * ar * 0.6; } }
		c *= 1.0 - 0.45 * (1.0 - reste) * smoothstep(0.42 * lames + 0.001, 0.0, u.y);
	}
	float g = smoothstep(0.026, 0.022, bd) * smoothstep(0.012, 0.015, bd) * step(0.5, fract(u.x * 0.0 + 0.75)); c = mix(c, ourlet.rgb * (0.5 + 0.6 * us), g * (1.0 - 0.8 * dechire)); m = mix(m, 0.9, g * (1.0 - 0.8 * dechire));
	float br = dechire * smoothstep(0.030, 0.002, bas - u.y) ; c *= 1.0 - 0.7 * dechire * smoothstep(0.09, 0.0, bas - u.y); em += br * smoothstep(0.35, 0.8, n(vec2(u.x * 40.0, TIME * 0.7)));
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 sx = dFdx(VERTEX), sy = dFdy(VERTEX); vec3 r1 = cross(sy, NORMAL), r2 = cross(NORMAL, sx); float de = dot(sx, r1); vec3 gd = sign(de) * (dFdx(ht) * r1 + dFdy(ht) * r2) * d; NORMAL = normalize(abs(de) * NORMAL - gd + NORMAL * 1e-9);
	ALBEDO = c; METALLIC = m; ROUGHNESS = r; SPECULAR = 0.35; BACKLIGHT = FRONT_FACING ? dedans.rgb * 0.25 * (1.0 - m) : dehors.rgb; EMISSION = lueur.rgb * em * force + teinte_ciel.rgb * (c * 0.25 + pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.6) * 0.055 + 0.006) + vec3(0.10, 0.15, 0.26) * nuit * (pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5) * 0.9 + 0.035);
}
