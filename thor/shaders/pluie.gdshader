shader_type spatial;
render_mode fog_disabled, unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Rideau de gouttes, de neige ou de cendres autour de la caméra
#include "res://shaders/commun.gdshaderinc"
uniform float genre = 0.0; uniform vec3 couleur = vec3(0.35, 0.42, 0.5); uniform float dens = 1.0; uniform vec3 vcam = vec3(0.0); varying float al; varying vec2 u;
void vertex() {
	vec4 r = COLOR; vec3 B = genre < 0.5 ? vec3(22.0, 16.0, 22.0) : vec3(26.0, 14.0, 26.0); float vy = genre < 0.5 ? 24.0 : (genre < 1.5 ? 3.2 : 0.7); vec3 v = vec3(vent.x, 0.0, vent.z) * vent.w * (genre < 0.5 ? 3.0 : 4.5) + vec3(0.0, -vy * (genre > 1.5 ? -0.5 : 1.0), 0.0); vec3 p = r.rgb * B + v * temps * (0.8 + 0.4 * r.a); if (genre > 0.5) p += vec3(sin(temps * 1.3 + r.a * 30.0), sin(temps * 0.9 + r.r * 20.0) * 0.4, cos(temps * 1.1 + r.g * 30.0)) * 0.5; vec3 c = CAMERA_POSITION_WORLD; p = c + mod(p - c, B) - B * 0.5; vec3 cd = c - p; float d = length(cd); vec3 U; vec3 R; float w; if (genre < 0.5) { vec3 vr = v - vcam; U = normalize(vr) * clamp(length(vr) * 0.0175, 0.42, 1.5); w = 0.008; R = normalize(cross(U, cd)); } else { w = genre < 1.5 ? 0.028 : 0.018; R = INV_VIEW_MATRIX[0].xyz; U = INV_VIEW_MATRIX[1].xyz * w; } vec2 q = UV * 2.0 - 1.0; p += R * q.x * w * (0.7 + r.a * 0.8) + U * q.y; VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz; al = smoothstep(0.6, 2.0, d) * smoothstep(12.0, 7.0, d) * step(UV2.x, dens); u = q;
}
void fragment() { float m = genre < 0.5 ? (1.0 - u.x * u.x) * (1.0 - u.y * u.y) : pow(max(0.0, 1.0 - length(u)), 0.8); vec3 c = couleur * lum + flash_col * 0.5 + aura_col * 0.06; ALBEDO = c * m * al * (genre < 0.5 ? 0.42 : (genre < 1.5 ? 0.9 : 0.8)); ALPHA = 1.0; }
