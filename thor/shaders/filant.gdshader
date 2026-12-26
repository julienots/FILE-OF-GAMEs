shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Air qui file : des traits fixes dans le monde, étirés par la vitesse, que la caméra traverse.
#include "res://shaders/commun.gdshaderinc"
uniform vec3 vit = vec3(0.0, 0.0, 1.0); uniform float force = 0.0; varying float al; varying vec2 u;
void vertex() {
	vec4 r = COLOR; vec3 B = vec3(30.0, 22.0, 30.0); vec3 c = CAMERA_POSITION_WORLD; vec3 p = c + mod(r.rgb * B * 3.0 - c, B) - B * 0.5; float s = length(vit); vec3 d = vit / max(s, 0.1); vec3 e = p - c; float ax = length(e - d * dot(e, d)); vec3 R = normalize(cross(d, e) + 0.0001); vec2 q = UV * 2.0 - 1.0; p += d * q.y * clamp(s * 0.035, 0.4, 3.6) * (0.5 + r.a) + R * q.x * 0.010 * (0.6 + r.a); VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz; al = smoothstep(1.8, 4.5, ax) * smoothstep(15.0, 9.0, length(e)); u = q;
}
void fragment() { ALBEDO = vec3(0.62, 0.72, 0.85) * lum * (1.0 - u.x * u.x) * pow(1.0 - abs(u.y), 1.4) * al * force * 0.42; ALPHA = 1.0; }
