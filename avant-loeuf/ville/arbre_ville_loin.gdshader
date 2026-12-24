shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, skip_vertex_transform, shadows_disabled;
// Arbres au loin : un panneau tourné vers l'oeil, incliné quand on regarde de haut. INSTANCE_CUSTOM : tirage, espèce, largeur, hauteur.
#include "res://ville/lumiere_ville.gdshaderinc"
uniform sampler2D image : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 lum; varying vec2 uv;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz, e = CAMERA_POSITION_WORLD - o; float d = length(e.xz) + 0.01; vec3 f = vec3(e.x, 0.0, e.z) / d, r = vec3(f.z, 0.0, -f.x); float s = INSTANCE_CUSTOM.x < 0.5 ? -1.0 : 1.0, pl = clamp(e.y / length(e), 0.0, 1.0) * 0.75;
	vec3 h = normalize(vec3(0.0, 1.0, 0.0) * sqrt(1.0 - pl * pl) - f * pl); vec3 v = o + r * VERTEX.x * INSTANCE_CUSTOM.z + h * VERTEX.y * INSTANCE_CUSTOM.w + vec3(0.0, pl * INSTANCE_CUSTOM.w * 0.35, 0.0), n = normalize(r * VERTEX.x * 1.7 + f * 0.75 + vec3(0.0, VERTEX.y * 1.3 - 0.25, 0.0)); float k = INSTANCE_CUSTOM.y;
	uv = vec2((mod(k, 3.0) + 0.5 + VERTEX.x * s * 0.985) / 3.0, (floor(k / 3.0) + 1.0 - VERTEX.y * 0.985 - 0.007) / 2.0);
	lum = eclaire(vec3(1.0), n, vec3(0.0, 1.0, 0.0), o + vec3(0.0, VERTEX.y * INSTANCE_CUSTOM.w, 0.0), normalize(e), 0.70 + 0.30 * VERTEX.y, 0.0) * vec3(0.62, 0.66, 0.56) * mix(vec3(0.86, 0.95, 0.88), vec3(1.14, 1.03, 0.84), fract(INSTANCE_CUSTOM.x * 7.0)); VERTEX = (VIEW_MATRIX * vec4(v, 1.0)).xyz;
}
void fragment() { vec2 dx = dFdx(uv) * vec2(1020.0, 768.0), dy = dFdy(uv) * vec2(1020.0, 768.0); vec4 c = texture(image, uv); if (c.a * (1.0 + max(0.5 * log2(max(dot(dx, dx), dot(dy, dy))), 0.0) * 0.14) < 0.44) discard; ALBEDO = c.rgb * lum; }
