shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, skip_vertex_transform, shadows_disabled, depth_draw_never;
// Poussière, fumée, flammes : panneaux tournés vers l'oeil, mouvement calculé ici. Rien n'est créé en jeu : un anneau d'exemplaires réécrits.
// Transformée : colonne 0 = vitesse, colonne 1 = (taille au départ, taille finale, tirage), colonne 2 = (montée, frein, couleur/feu), origine. INSTANCE_CUSTOM = (naissance, durée, opacité, sorte : 0 poussière, 1 fumée, 2 flamme, 3 éclair)
#include "res://ville/lumiere_ville.gdshaderinc"
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float horloge = 0.0;
varying vec2 uv; varying vec3 lum; varying vec4 st;
void vertex() {
	vec3 vi = MODEL_MATRIX[0].xyz, ta = MODEL_MATRIX[1].xyz, mo = MODEL_MATRIX[2].xyz, o = MODEL_MATRIX[3].xyz; float age = mod(horloge - INSTANCE_CUSTOM.x + 1000.0, 1000.0), t = age / max(INSTANCE_CUSTOM.y, 0.01), s = INSTANCE_CUSTOM.w;
	if (t >= 1.0 || INSTANCE_CUSTOM.y <= 0.0) { VERTEX = vec3(0.0, 0.0, 9e4); }
	else {
		float f = (1.0 - exp(-mo.y * age)) / max(mo.y, 0.01); vec3 p = o + vi * f + vec3(0.35, 1.0, 0.2) * vec3(mo.x * age * 0.4 * step(0.5, s), mo.x * age, mo.x * age * 0.3 * step(0.5, s)); float g = mix(ta.x, ta.y, s == 2.0 ? sin(min(t * 1.4, 1.0) * 3.14159) : 1.0 - (1.0 - t) * (1.0 - t));
		vec3 e = normalize(CAMERA_POSITION_WORLD - p), r = normalize(cross(vec3(0.0, 1.0, 0.0), e)), h = cross(e, r); float a = ta.z * 6.28 + age * (ta.z - 0.5) * 0.5; if (s == 2.0) a = (ta.z - 0.5) * 0.5; vec2 k = VERTEX.xy * 2.0; k = vec2(cos(a) * k.x - sin(a) * k.y, sin(a) * k.x + cos(a) * k.y);
		vec3 w = p + (r * k.x + h * k.y * (s == 2.0 ? 1.5 : 1.0)) * g; w.y = max(w.y, o.y - g * 0.5); uv = VERTEX.xy; st = vec4(t, ta.z, s, INSTANCE_CUSTOM.z * (s < 1.5 ? smoothstep(0.0, s < 0.5 ? 0.06 : 0.2, t) * pow(1.0 - t, 1.3) : 1.0 - t) * smoothstep(g * 0.35, g * 1.2 + 0.5, distance(CAMERA_POSITION_WORLD, p)));
		vec3 n = normalize(r * k.x * 0.8 + h * k.y * 0.8 + e * 0.5); lum = eclaire(s < 0.5 ? vec3(0.50, 0.45, 0.38) * mo.z : vec3(0.10, 0.095, 0.09) * mo.z, n, vec3(0.0, 1.0, 0.0), w, e, 1.0, 0.0) + vec3(0.9, 0.35, 0.10) * (s == 1.0 ? (1.0 - smoothstep(0.0, 0.35, t)) * 0.25 * nuit : 0.0);
		VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	}
}
void fragment() {
	vec2 p = uv * 2.0; float r = length(p), b = texture(bruit, uv * 0.42 + st.y * 7.0 + vec2(0.0, st.x * 0.12)).g * 0.6 + texture(bruit, uv * 0.95 - st.y * 5.0 + st.x * 0.1).r * 0.4;
	if (st.z < 1.5) { float a = (1.0 - smoothstep(0.25, 1.0, r + (b - 0.5) * 1.1)); ALBEDO = lum * (0.72 + 0.55 * b); ALPHA = a * st.w; }
	else if (st.z < 2.5) { vec2 q = vec2(uv.x, uv.y + 0.5); float f = texture(bruit, vec2(q.x * 0.8 + st.y * 9.0, q.y * 0.5 - horloge * 0.9)).r * 0.6 + texture(bruit, vec2(q.x * 1.9, q.y * 1.1 - horloge * 1.7) + st.y).g * 0.4, k = (1.0 - q.y) * 1.25 - abs(q.x) * 2.3 + (f - 0.5) * 1.5 - 0.25; k *= smoothstep(0.0, 0.12, q.y) * (1.0 - smoothstep(0.36, 0.5, abs(q.x))); float i = smoothstep(0.0, 0.5, k); ALBEDO = mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.78, 0.30), i) * (0.6 + 1.7 * i); ALPHA = smoothstep(0.0, 0.18, k) * min(st.w * 3.0, 1.0); }
	else { float k = (1.0 - smoothstep(0.0, 1.0, r + (b - 0.5) * 0.7 + st.x * 0.4)); ALBEDO = mix(vec3(1.0, 0.28, 0.05), vec3(1.0, 0.92, 0.65), k * (1.0 - st.x)) * 1.9; ALPHA = k * st.w; }
}
