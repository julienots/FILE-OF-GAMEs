shader_type spatial;
render_mode unshaded, world_vertex_coords, shadows_disabled;
// La rivière : rides croisées, reflet du ciel et des quais, soleil qui scintille, réverbères la nuit.
#include "res://ville/lumiere_ville.gdshaderinc"
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform sampler2D ciel_img : source_color, filter_linear_mipmap, repeat_enable;
global uniform float wind;
varying vec3 wp;
void vertex() { wp = VERTEX; }
float h(vec2 p) { float g = texture(bruit, p * vec2(0.023, 0.041) + TIME * vec2(0.006, 0.002)).g; return g + texture(bruit, p.yx * vec2(0.093, 0.061) + g * 0.1 - TIME * vec2(0.004, 0.011)).r * 0.5 + texture(bruit, p * vec2(0.27, 0.31) + TIME * vec2(-0.013, 0.019)).g * 0.2; }
void fragment() {
	vec3 o = normalize(CAMERA_POSITION_WORLD - wp); float d = length(CAMERA_POSITION_WORLD - wp), e = 0.12 + d * 0.004, a = h(wp.xz), f = (0.30 + 0.5 * wind) / (1.0 + d * 0.012);
	vec3 n = normalize(vec3((a - h(wp.xz + vec2(e, 0.0))) * f / e, 1.0, (a - h(wp.xz + vec2(0.0, e))) * f / e)), r = reflect(-o, n); r.y = abs(r.y);
	vec2 u = vec2(atan(r.x, -r.z) / 6.2832 + 0.5, acos(clamp(r.y, -1.0, 1.0)) / 3.1416); vec3 ci = mix(l_cote, l_haut, smoothstep(0.0, 0.7, r.y)) * (0.55 + 0.9 * dot(textureLod(ciel_img, u, 2.0).rgb, vec3(0.33)));
	// Reflet des quais et des façades : on suit le rayon jusqu'à la rive et on compare à la hauteur des toits
	float m = 0.0; vec2 dd = normalize(r.xz + 1e-4); for (int i = 1; i < 7; i++) { float t = float(i) * 9.0; if (haut_ombre(wp.xz + dd * t) - 1.0 > wp.y + t * r.y / max(length(r.xz), 0.05)) { m = 1.0; break; } }
	vec3 rive = ambiante(vec3(0.0, 0.0, 1.0)) * vec3(0.26, 0.24, 0.20) + vec3(1.0, 0.6, 0.26) * nuit * 0.10; float fr = 0.03 + 0.97 * pow(1.0 - max(dot(o, n), 0.0), 5.0), s = soleil_vu(wp, vec3(0.0, 1.0, 0.0));
	vec3 fond = vec3(0.060, 0.075, 0.052) * (l_haut + l_dir_c * s * max(l_dir.y, 0.0) * 1.2);
	ALBEDO = mix(fond, mix(ci, rive, m * 0.85), fr) + l_dir_c * s * pow(max(dot(r, l_dir), 0.0), 500.0) * 3.0;
}
