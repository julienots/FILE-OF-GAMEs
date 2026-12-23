shader_type spatial;
render_mode cull_disabled;
// Drapeaux de Concorde : le vent les gonfle, l'attache reste tenue.
instance uniform int teinte = 0;
varying float o;
void vertex(){ float x = UV.x; vec3 c0 = MODEL_MATRIX[3].xyz; float p = x * 7.0 - TIME * 5.2 + c0.x * 0.7 + c0.z; float a = x * 0.34; VERTEX.z += sin(p) * a + sin(p * 0.47 + UV.y * 2.0) * a * 0.7; VERTEX.y += -x * x * 0.32 + sin(p * 0.8 + 1.0) * a * 0.18; o = cos(p); NORMAL = normalize(vec3(-cos(p) * 0.8 * x - 0.1, 0.0, 1.0)); }
void fragment(){ vec2 u = UV; vec3 a = teinte == 0 ? vec3(0.055, 0.10, 0.21) : vec3(0.70, 0.66, 0.56), b = teinte == 0 ? vec3(0.70, 0.66, 0.56) : vec3(0.48, 0.17, 0.05); vec3 c = mix(a, b, step(0.38, u.y) * step(u.y, 0.62)); vec2 e = (u - vec2(0.30, 0.5)) * vec2(1.58, 1.0); float r = length(e); c = mix(c, vec3(0.62, 0.40, 0.12), step(r, 0.24) * step(0.17, r)); c = mix(c, vec3(0.62, 0.40, 0.12), step(abs(e.x) + abs(e.y), 0.11)); ALBEDO = c * (0.82 + 0.18 * o); ROUGHNESS = 0.85; BACKLIGHT = c * 0.45; if (!FRONT_FACING) NORMAL = -NORMAL; }
