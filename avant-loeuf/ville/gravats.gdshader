shader_type spatial;
render_mode unshaded, world_vertex_coords, shadows_disabled, cull_disabled;
// Tas de gravats : COLOR.r choix de matière (débris, brique, bois, pierre), COLOR.a creux. Matière projetée par le plan dominant.
#include "res://ville/lumiere_ville.gdshaderinc"
uniform sampler2DArray mur_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray mur_nor : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
varying vec3 wp; varying vec3 wn; varying vec3 te; varying flat float cou; varying float ao;
void vertex() { wp = VERTEX; wn = normalize(NORMAL); te = COLOR.rgb; vec4 c = code(CUSTOM0.xy); cou = c.y; ao = c.w; }
void fragment() {
	vec3 N = normalize(wn); if (!FRONT_FACING) N = -N; vec3 a = abs(N); vec2 q = a.y > max(a.x, a.z) ? wp.xz : (a.x > a.z ? wp.zy : wp.xy); vec3 c = texture(mur_col, vec3(q / 2.1, cou)).rgb, n = texture(mur_nor, vec3(q / 2.1, cou)).rgb;
	vec3 T = a.y > max(a.x, a.z) ? vec3(1.0, 0.0, 0.0) : (a.x > a.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0)), B = a.y > max(a.x, a.z) ? vec3(0.0, 0.0, -1.0) : vec3(0.0, 1.0, 0.0); vec4 b = texture(bruit, wp.xz * 0.05);
	c = mix(c * te, vec3(0.52, 0.48, 0.42), 0.30 + 0.35 * smoothstep(0.3, 0.8, N.y) * b.g); vec3 M = normalize(N + (T * (n.r - 0.5) + B * (n.g - 0.5)) * 1.8);
	ALBEDO = eclaire(c, M, N, wp, normalize(CAMERA_POSITION_WORLD - wp), ao, 0.0);
}
