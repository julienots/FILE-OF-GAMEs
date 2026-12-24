shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// La dernière étoile : minuscule, seule, elle tremble.
uniform float force = 1.0; uniform float taille = 150.0;
varying vec2 v_u; varying float v_t;
void vertex() { vec3 o = MODEL_MATRIX[3].xyz; float t = TIME; float f = .72 + .16 * sin(t * 9.1) * sin(t * 3.7) + .10 * sin(t * 23.0 + sin(t * 5.0) * 2.0); f *= 1.0 - .55 * smoothstep(.86, 1.0, sin(t * 1.27) * sin(t * .83 + 1.0)); v_t = f; vec4 v = VIEW_MATRIX * vec4(o + vec3(sin(t * 17.0), cos(t * 13.0), 0.0) * .14, 1.0); float e = length(MODEL_MATRIX[0].xyz); v.xy += VERTEX.xy * taille * max(1.0, length(v.xyz) / 260.0) * e * (.85 + .3 * f); POSITION = PROJECTION_MATRIX * v; v_u = VERTEX.xy * 2.0; }
void fragment() { float r = length(v_u); vec2 a = abs(v_u); float c = exp(-r * r * 5200.0) * 12.0 + exp(-r * 34.0) * 1.3 + exp(-r * 8.0) * .13; float x = exp(-a.y * 170.0) * exp(-a.x * 7.0) + exp(-a.x * 170.0) * exp(-a.y * 7.0); vec2 b = abs(vec2(v_u.x + v_u.y, v_u.x - v_u.y)) * .7071; float y = exp(-b.y * 210.0) * exp(-b.x * 15.0) + exp(-b.x * 210.0) * exp(-b.y * 15.0); ALBEDO = (vec3(.92, .95, 1.0) * c + vec3(.70, .82, 1.0) * (x * .55 + y * .20)) * v_t * force * smoothstep(1.0, .6, r); ALPHA = 1.0; }
