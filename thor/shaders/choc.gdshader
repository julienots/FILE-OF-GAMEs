shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Cône de condensation quand le mur du son cède
#include "res://shaders/commun.gdshaderinc"
uniform float k = 0.0; uniform vec3 couleur = vec3(0.5, 0.7, 1.0); uniform sampler2D bruit : repeat_enable; varying float h;
void vertex() { h = 0.5 - VERTEX.y; }
void fragment() { float n = texture(bruit, vec2(UV.x * 3.0, h * 0.5 - k * 0.4)).r; float a = smoothstep(0.05, 0.75, h) * smoothstep(1.0, 0.86, h) * (1.0 - k) * (1.0 - k) * (0.35 + n); ALBEDO = mix(vec3(0.75, 0.82, 0.92) * lum, couleur, 0.35) * a * 0.75; ALPHA = 1.0; }
