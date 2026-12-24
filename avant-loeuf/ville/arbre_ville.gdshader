shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, skip_vertex_transform, shadows_disabled;
// Arbres de la ville (maillages du lot Monde) : rameaux découpés, écorce claire de platane par plaques. UV2 = (souplesse, sorte : 0 feuilles, 1 écorce). INSTANCE_CUSTOM.x : tirage.
#include "res://ville/lumiere_ville.gdshaderinc"
uniform sampler2D feuillage : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform float wind;
varying vec3 lum; varying float sorte; varying float pied;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz, v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, n = normalize(mat3(MODEL_MATRIX) * NORMAL); float t = INSTANCE_CUSTOM.x * 6.28, h = max(v.y - o.y, 0.0), f = UV2.x; sorte = UV2.y; pied = h;
	v.xz += (0.3 + wind) * (vec2(0.86, 0.51) * (0.008 * h * (0.6 + 0.4 * sin(TIME * 0.9 + t)) + f * 0.06 * sin(TIME * 1.9 + v.x * 0.9 + t)) + f * 0.03 * vec2(sin(TIME * 5.1 + v.y * 5.0 + v.z * 4.0), cos(TIME * 4.3 + v.x * 5.0)));
	vec3 e = normalize(CAMERA_POSITION_WORLD - v), te = mix(vec3(0.86, 0.95, 0.88), vec3(1.14, 1.03, 0.84), fract(INSTANCE_CUSTOM.x * 7.0));
	lum = (eclaire(vec3(1.0), n, vec3(0.0, 1.0, 0.0), v, e, COLOR.a, 0.0) + (sorte < 0.5 ? l_dir_c * soleil_vu(v, vec3(0.0, 1.0, 0.0)) * pow(max(dot(-e, l_dir), 0.0), 3.0) * 0.5 : vec3(0.0))) * COLOR.rgb * 1.6 * (sorte < 0.5 ? te * vec3(0.50, 0.54, 0.46) : vec3(0.70));
	VERTEX = (VIEW_MATRIX * vec4(v, 1.0)).xyz;
}
void fragment() {
	vec3 a;
	if (sorte < 0.5) { vec2 dx = dFdx(UV) * 1024.0, dy = dFdy(UV) * 1024.0; float l = max(0.5 * log2(max(dot(dx, dx), dot(dy, dy))), 0.0); vec4 c = texture(feuillage, UV); if (c.a * (1.0 + l * 0.30) < 0.46) discard; a = c.rgb; }
	else { vec4 b = texture(bruit, UV * vec2(0.6, 0.35)); a = mix(vec3(0.30, 0.27, 0.20), vec3(0.52, 0.52, 0.40), smoothstep(0.42, 0.58, b.g)) * (0.65 + 0.6 * b.r); a *= mix(0.6, 1.0, smoothstep(0.0, 0.5, pied)); }
	ALBEDO = a * lum;
}
