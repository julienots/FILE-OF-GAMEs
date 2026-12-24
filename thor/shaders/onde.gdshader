shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/sol.gdshaderinc"
uniform float colle = 1.0;
// Onde au sol : anneau qui épouse le relief (hauteurs passées par le script le long du disque)
uniform float k = 0.0; uniform vec3 couleur = vec3(0.4, 0.7, 1.0); uniform float force = 1.0; uniform sampler2D bruit : repeat_enable; uniform float monte = 1.0; varying vec2 p; varying float hy; varying float pr;
void vertex() { p = UV; hy = UV2.x; float r = length(UV); if (hy > 0.001) { VERTEX.xz *= k; VERTEX.y = monte * (1.0 - k * 0.6) * hy; } vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; if (colle > 0.5) { w.y = max(Hs(w.xz), MODEL_MATRIX[3].y - 6.0) + 0.14 + w.y - MODEL_MATRIX[3].y; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; } pr = distance(w, CAMERA_POSITION_WORLD); }
void fragment() { float r = length(p); float n = texture(bruit, normalize(p + 0.001) * 0.6 + r * 0.1).b; float a; if (hy > 0.001) { a = pow(max(1.0 - hy, 0.0), 2.6) * (1.0 - k) * (1.0 - k) * 0.55 * (0.2 + n * n * 1.6); } else { a = smoothstep(k - 0.16, k, r) * smoothstep(k + 0.03, k, r) * (1.0 - k) * (0.45 + n * 1.2); a += smoothstep(k, 0.0, r) * 0.10 * (1.0 - k) * n; } ALBEDO = couleur * a * force * 2.4 * mix(1.0, smoothstep(1.0, 9.0, pr), step(0.001, hy)); // le rideau s'efface devant la caméra
	 ALPHA = 1.0; }
