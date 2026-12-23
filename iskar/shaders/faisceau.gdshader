shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Faisceau du phare : dense à la lanterne, dissous au loin.
global uniform float nuit;
varying float l;
void vertex(){ l = VERTEX.y / 190.0 + 0.5; }
void fragment(){ float f = abs(dot(normalize(NORMAL), VIEW)); ALBEDO = vec3(1.0, 0.86, 0.58) * pow(1.0 - l, 1.6) * f * f * 0.22 * nuit; }
