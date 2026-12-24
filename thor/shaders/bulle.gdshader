shader_type spatial;
render_mode fog_disabled, unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Bouclier, champ de gravité, faille : enveloppe énergétique
uniform vec3 couleur = vec3(1.0, 0.75, 0.3); uniform float force = 1.0; uniform float t = 0.0; uniform float choc = 0.0; uniform sampler2D bruit : repeat_enable; varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() { float f = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.2); vec2 u = vec2(atan(op.z, op.x) * 0.32, op.y * 0.5); float b = texture(bruit, u + vec2(t * 0.03, -t * 0.05)).b; float c = texture(bruit, u * 2.1 - vec2(t * 0.05, 0.0)).a; ALBEDO = couleur * (f * 0.9 + smoothstep(0.86, 1.0, b) * 0.8 + smoothstep(0.14, 0.0, c) * 0.25 + choc) * force; ALPHA = 1.0; }
