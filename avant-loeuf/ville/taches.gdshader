shader_type spatial;
render_mode unshaded, blend_mul, world_vertex_coords, skip_vertex_transform, shadows_disabled, depth_draw_never, fog_disabled;
// Ombre au sol des petites choses : un disque sous les pieds et une traînée douce à l'opposé du soleil. INSTANCE_CUSTOM = (demi-largeur, demi-longueur, hauteur, force)
#include "res://ville/lumiere_ville.gdshaderinc"
varying vec2 q; varying flat vec3 d; varying flat float lon; varying float fo;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz; vec2 s = -l_dir.xz / max(l_dir.y, 0.22); float l = min(length(s) * INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.z * 3.0); vec2 u = length(s) > 0.01 ? normalize(s) : vec2(1.0, 0.0), v = vec2(-u.y, u.x);
	float r = max(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y) * 1.25; vec2 k = VERTEX.xz * 2.0; vec2 w = u * (k.x > 0.0 ? l + r : -r) + v * k.y * r; float dist = distance(c, CAMERA_POSITION_WORLD);
	vec3 p = c + vec3(w.x, 0.03 + dist * 0.0012, w.y); mat2 m = mat2(vec2(MODEL_MATRIX[0].x, MODEL_MATRIX[0].z), vec2(MODEL_MATRIX[2].x, MODEL_MATRIX[2].z)); q = w * m; d = vec3(INSTANCE_CUSTOM.xy, length(l_dir_c) * soleil_vu(c + vec3(0.0, 0.4, 0.0), vec3(0.0, 1.0, 0.0))); lon = l; vec2 e = (u * l) * m; fo = INSTANCE_CUSTOM.w * (1.0 - smoothstep(90.0, 240.0, dist));
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz; COLOR.xy = e;
}
float boite(vec2 p, vec2 b, float f) { vec2 g = abs(p) - b * 0.8; float x = length(max(g, 0.0)) + min(max(g.x, g.y), 0.0); return 1.0 - smoothstep(-f * 0.25, f, x); }
void fragment() {       // un arbre (aussi large que long) : une tache ronde et douce ; une voiture, un banc : un rectangle fondu
	float f = min(d.x, d.y) * 0.55, t = clamp(dot(q, COLOR.xy) / max(dot(COLOR.xy, COLOR.xy), 1e-4), 0.0, 1.0), rond = step(0.8, d.x) * step(abs(d.x - d.y), 0.01), jour = clamp(d.z * 0.6, 0.0, 1.0);
	float pied = mix(boite(q, d.xy, f) * 0.62, (1.0 - smoothstep(0.1, 1.25, length(q) / d.x)) * 0.42, rond) * mix(0.55, 1.0, jour);
	float om = mix(boite(q - COLOR.xy * t, d.xy * 0.85, f * (0.7 + t)), 1.0 - smoothstep(0.35, 1.2, length(q - COLOR.xy) / d.x), rond) * (1.0 - 0.55 * t * (1.0 - rond)) * 0.62 * jour; ALBEDO = vec3(1.0 - max(pied, om) * fo);
}
