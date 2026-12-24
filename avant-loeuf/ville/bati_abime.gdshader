shader_type spatial;
render_mode unshaded, world_vertex_coords, shadows_disabled, cull_disabled;
#define ABIME
#include "res://ville/bati_ville.gdshaderinc"
#include "res://ville/facade.gdshaderinc"
float d_trou(vec3 n3) { return min(distance(rep, t0.xyz) / max(t0.w, 0.001), min(distance(rep, t1.xyz) / max(t1.w, 0.001), distance(rep, t2.xyz) / max(t2.w, 0.001))) + (n3.g - 0.5) * 0.75 + (n3.b - 0.5) * 0.25; }
void fragment() {
	vec3 o = normalize(CAMERA_POSITION_WORLD - wp); float h = rep.y - pied.y; vec3 n3 = texture(bruit, rep.xz * 0.11 + rep.y * vec2(0.13, 0.07)).rgb;
	if (mode.y > 0.5) { if (et.x < 0.01 && d_trou(n3) < 0.55) discard; ALBEDO = facade(UV, UV2, o, length(CAMERA_POSITION_WORLD - wp), dFdx(UV), dFdy(UV)) * (FRONT_FACING ? 1.0 : 0.35); }
	else {
	if (et.x > 1.5) {             // ruine : ligne brisée, plus haute aux angles
		float l = 0.5 + 3.4 * smoothstep(0.35, 0.75, texture(bruit, rep.xz * 0.021 + c0.x * 0.13).r) * (0.4 + n3.g) + (n3.r - 0.5) * 1.6; l = floor(l / 0.3) * 0.3 + (n3.b - 0.5) * 0.25;
		if (wp.y - pied.y > min(l, 4.2)) discard;
	} else if (et.x > 0.0) { if (n3.r * 0.6 + n3.g * 0.4 < et.x * 0.72 - 0.12) discard; }
	float d = min(distance(rep, t0.xyz) / max(t0.w, 0.001), min(distance(rep, t1.xyz) / max(t1.w, 0.001), distance(rep, t2.xyz) / max(t2.w, 0.001))) + (n3.g - 0.5) * 0.75 + (n3.b - 0.5) * 0.25;
	vec3 N = normalize(wn);
	if (!FRONT_FACING) {          // envers des murs : brique et plâtre arraché
		vec2 q = abs(N.y) > 0.7 ? rep.xz : vec2(dot(rep.xz, vec2(-N.z, N.x)), rep.y); if (d < 1.0 && et.x < 0.5) discard;
		vec3 a = mix(texture(mur_col, vec3(q / 1.6, 4.0)).rgb, texture(mur_col, vec3(q / 2.2, 1.0)).rgb * 0.8, smoothstep(0.45, 0.55, n3.r)); ALBEDO = eclaire(a, -N, -N, wp, o, 0.45, 0.0);
	} else if (d < 1.0 && et.x < 1.0) {      // trou : on voit les pièces, les planchers coupés, la brique arrachée au bord
		vec2 hz = abs(N.y) > 0.95 ? vec2(0.0, 1.0) : normalize(N.xz); vec3 T = vec3(hz.y, 0.0, -hz.x), I = -vec3(hz.x, 0.0, hz.y); float he = UV2.y > 1.5 && UV2.y < 4.6 ? UV2.y : 3.1;
		vec3 v = vec3(dot(-o, T), -o.y, max(dot(-o, I), 0.02)); vec2 q = vec2(dot(rep.xz, T.xz), h); vec3 b = vec3(3.9, he, 4.6); vec2 id = floor(q / b.xy); vec2 w = q - id * b.xy; float pr; vec4 r = piece(w, v, b, h1(id + c0.x), pr);
		float bord = smoothstep(0.80, 0.97, d); vec3 a = r.rgb * mix(0.95, 0.30, pr) * (0.8 + 0.4 * n3.b);
		if (w.y < 0.22 || w.y > b.y - 0.06 || w.x < 0.14) { a = texture(mur_col, vec3(q / 1.4, w.x < 0.14 ? 15.0 : 13.0)).rgb * 0.85; bord = 0.6; }      // tranche des planchers et des cloisons
		a = mix(a, texture(mur_col, vec3(q / 1.6, 15.0)).rgb * 0.75, bord); ALBEDO = eclaire(a, normalize(mix(vec3(0.0, 1.0, 0.0), N, 0.5 + 0.5 * bord)), N, wp, o, mix(0.75, 0.9, bord) * mix(1.0, 0.45, pr * (1.0 - bord)), 0.0);
	} else {
		vec3 c = facade(UV, UV2, o, length(CAMERA_POSITION_WORLD - wp), dFdx(UV), dFdy(UV)); float s = (1.0 - smoothstep(1.0, 1.6, d)); ALBEDO = mix(c, c * vec3(0.42, 0.38, 0.35), s * (0.55 + 0.45 * n3.r));
	}
	}
}
