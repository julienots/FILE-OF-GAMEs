shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, shadows_disabled, depth_draw_never, cull_disabled, world_vertex_coords;
// Lueur des phares posée sur la chaussée.
uniform float nuit = 0.0;
varying float d;
void vertex() { d = distance(VERTEX, CAMERA_POSITION_WORLD); VERTEX.y += 0.05 + d * 0.0015; }
void fragment() { vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y); float l = 0.22 + 0.75 * p.y, k = exp(-pow(abs(abs(p.x) - 0.16) / l, 2.0) * 5.0) * smoothstep(0.0, 0.10, p.y) * pow(1.0 - p.y, 1.4) * (1.0 - smoothstep(0.7, 1.0, abs(p.x))); ALBEDO = vec3(1.0, 0.82, 0.48) * k * 0.42 * nuit * (1.0 - smoothstep(120.0, 200.0, d)); }
