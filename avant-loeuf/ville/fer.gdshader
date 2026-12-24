shader_type spatial;
render_mode unshaded, world_vertex_coords, shadows_disabled, cull_disabled;
// Garde-corps et grilles ajourés. Même chute que le bâtiment qui les porte.
#include "res://ville/lumiere_ville.gdshaderinc"
uniform sampler2D motif : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D etat : filter_nearest, repeat_disable;
varying vec3 wp; varying vec3 wn; varying float cou;
void vertex() {
	int i = int(CUSTOM0.x + 0.5); vec4 e = texelFetch(etat, ivec2(0, i), 0), p = texelFetch(etat, ivec2(4, i), 0); wn = NORMAL; cou = code(CUSTOM0.xy).y;
	for (int k = 1; k < 4; k++) { vec4 t = texelFetch(etat, ivec2(k, i), 0); if (t.w > 0.0 && distance(t.xyz, VERTEX) < t.w * 1.3) VERTEX = vec3(0.0, -90.0, 0.0); }
	if (e.x > 0.04) VERTEX = vec3(0.0, -90.0, 0.0); wp = VERTEX;
}
void fragment() {
	vec4 c = texture(motif, vec2(UV.x, (1.0 - clamp(UV.y, 0.0, 1.0) + floor(cou + 0.5)) / 3.0)); float d = length(CAMERA_POSITION_WORLD - wp); if (c.a < mix(0.5, 0.22, smoothstep(10.0, 60.0, d))) discard;
	vec3 n = FRONT_FACING ? wn : -wn; ALBEDO = eclaire(vec3(0.045, 0.05, 0.055) * (0.6 + c.r), n, n, wp, normalize(CAMERA_POSITION_WORLD - wp), 0.9, 0.35);
}
