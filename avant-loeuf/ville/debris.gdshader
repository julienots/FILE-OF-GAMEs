shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, skip_vertex_transform, shadows_disabled;
// Morceaux projetés : trajectoire balistique calculée ici, rebond amorti, puis enfoncement. Colonne 0 = vitesse, 1 = (taille x y z), 2 = (sol, tirage, couche), INSTANCE_CUSTOM = (naissance, durée, ., sorte : 0 maçonnerie, 1 verre)
#include "res://ville/lumiere_ville.gdshaderinc"
uniform sampler2DArray mur_col : source_color, filter_linear_mipmap, repeat_enable;
uniform float horloge = 0.0;
varying vec3 lum; varying vec3 q; varying flat float cou; varying flat float ve;
void vertex() {
	vec3 vi = MODEL_MATRIX[0].xyz, ta = MODEL_MATRIX[1].xyz, d = MODEL_MATRIX[2].xyz, o = MODEL_MATRIX[3].xyz; float age = mod(horloge - INSTANCE_CUSTOM.x + 1000.0, 1000.0), t = age / max(INSTANCE_CUSTOM.y, 0.01);
	if (t >= 1.0 || INSTANCE_CUSTOM.y <= 0.0) { VERTEX = vec3(0.0, 0.0, 9e4); }
	else {
		float g = 11.0, h = max(o.y - d.x, 0.0), t1 = (vi.y + sqrt(max(vi.y * vi.y + 2.0 * g * h, 0.0))) / g, ta2 = age, vy = abs(vi.y - g * t1) * 0.28, t2 = 2.0 * vy / g; vec3 p; float tour = 5.0 * (0.4 + d.y);
		if (ta2 < t1) p = o + vi * ta2 - vec3(0.0, 0.5 * g * ta2 * ta2, 0.0); else { float b = min(ta2 - t1, t2); p = o + vi * t1; p.xz += vi.xz * 0.35 * b; p.y = d.x + vy * b - 0.5 * g * b * b; tour *= (t1 + 0.4 * b) / ta2; }
		p.y -= max(age - INSTANCE_CUSTOM.y * 0.7, 0.0) * 0.5; vec3 ax = normalize(vec3(sin(d.y * 40.0), cos(d.y * 23.0), sin(d.y * 71.0)) + 0.01); float a = tour * age, c = cos(a), s = sin(a); vec3 v = VERTEX * ta, n = normalize(NORMAL / ta); q = v + d.y * 9.0;
		v = v * c + cross(ax, v) * s + ax * dot(ax, v) * (1.0 - c); n = n * c + cross(ax, n) * s + ax * dot(ax, n) * (1.0 - c); vec3 w = p + v; cou = d.z; ve = INSTANCE_CUSTOM.w; vec3 e = normalize(CAMERA_POSITION_WORLD - w); lum = eclaire(vec3(1.0), n, vec3(0.0, 1.0, 0.0), w, e, 0.9, 0.0); if (ve > 0.5) lum = lum * 0.35 + (l_dir_c * pow(max(dot(reflect(-e, n), l_dir), 0.0), 20.0) * 4.0 + l_haut * 0.25);
		VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	}
}
void fragment() { ALBEDO = (ve > 0.5 ? vec3(0.55, 0.66, 0.68) : texture(mur_col, vec3(q.xy * 0.4 + q.z * 0.3, cou)).rgb * 0.75) * lum; }
