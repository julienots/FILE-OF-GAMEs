shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// Le Soleil vu de loin : disque brûlé, couronne, aigrettes d'objectif très discrètes. Carte posée à l'infini.
uniform vec3 vers = vec3(.5, .4, .7); uniform float taille = .30; uniform vec3 teinte = vec3(1.0, .93, .82); uniform float force = 1.0;
varying vec2 v_u;
void vertex() { v_u = VERTEX.xy * 2.0; vec3 c = mat3(VIEW_MATRIX) * normalize(vers) * 100.0; POSITION = PROJECTION_MATRIX * vec4(c + vec3(v_u * taille * 100.0, 0.0), 1.0); POSITION.z = -POSITION.w * .99998; if (c.z > 0.0) POSITION = vec4(0.0); }
void fragment() { float r = length(v_u); float an = atan(v_u.y, v_u.x); float d = smoothstep(.052, .044, r); float ai = pow(abs(cos(an * 3.0 + .4)), 60.0) * .5 + pow(abs(cos(an * 2.0 + 1.1)), 160.0) * .35; float h = exp(-r * 26.0) * 1.6 + exp(-r * 8.0) * .32 + exp(-r * 3.2) * .055 + ai * exp(-r * 9.0) * .22; ALBEDO = (vec3(1.0, .98, .94) * d * 4.0 + mix(teinte * vec3(1.0, .80, .58), teinte, exp(-r * 9.0)) * h) * smoothstep(1.0, .55, r) * force; ALPHA = 1.0; }
