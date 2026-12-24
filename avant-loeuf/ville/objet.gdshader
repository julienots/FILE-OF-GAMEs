shader_type spatial;
render_mode unshaded, world_vertex_coords, skip_vertex_transform, shadows_disabled;
// Mobilier. CUSTOM0 : emploi (0 rien, 1 lampe, 2 toile, 3 eau), couche. Matière projetée dans le repère de l'objet. INSTANCE_CUSTOM : (éteint, tirage, ., .)
#include "res://ville/lumiere_ville.gdshaderinc"
uniform sampler2DArray mur_col : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
varying vec3 wp; varying vec3 wn; varying vec3 op; varying vec3 on; varying vec3 te; varying flat vec4 c0; varying float ao; varying flat float feu;
void vertex() { c0 = code(CUSTOM0.xy); op = VERTEX; on = abs(NORMAL); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; if (c0.x == 2.0) wp.y += sin(TIME * 2.1 + wp.x * 2.0 + wp.z) * 0.015; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); te = COLOR.rgb * 2.0; ao = COLOR.a * mix(0.6, 1.0, smoothstep(0.0, 0.7, VERTEX.y)); feu = 1.0 - INSTANCE_CUSTOM.x; VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz; NORMAL = wn; }
void fragment() {
	vec2 q = on.y > max(on.x, on.z) ? op.xz : (on.x > on.z ? op.zy : op.xy); if (c0.y == 11.0 && on.y <= max(on.x, on.z)) q = q.yx; float l = c0.y == 10.0 ? 12.0 : c0.y; vec3 c = texture(mur_col, vec3(q * (c0.y == 3.0 ? 0.6 : 1.1), l)).rgb; float g = texture(bruit, wp.xz * 0.23 + wp.y * 0.11).g;
	vec3 a = (c0.y == 10.0 || c0.y == 12.0 ? vec3(0.62 + 0.2 * g) : c * 1.05) * te * (0.86 + 0.22 * g) * 0.78, N = normalize(wn), o = normalize(CAMERA_POSITION_WORLD - wp); float br = c0.y == 10.0 ? 0.35 : (c0.y == 8.0 ? 0.25 : 0.0); if (c0.x == 3.0) { N = normalize(N + 0.12 * vec3(sin(wp.x * 9.0 + TIME * 3.0), 0.0, sin(wp.z * 8.0 - TIME * 2.6))); br = 0.8; a += l_haut * 0.25; }
	vec3 r = eclaire(a, N, N, wp, o, ao, br); if (c0.x == 1.0) r += te * vec3(1.0, 0.72, 0.36) * 2.0 * nuit * feu; ALBEDO = r;
}
