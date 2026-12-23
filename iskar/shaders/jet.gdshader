shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;
// Nappe d'eau d'une fontaine : filets qui se déchirent en tombant.
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
varying vec3 k;
void vertex(){ k = COLOR.rgb; VERTEX.xz *= 1.0 + 0.03 * sin(TIME * 7.0 + UV.x * 40.0 + UV.y * 9.0) * UV.y; }
void fragment(){ float a = texture(bruit, vec2(UV.x * 7.0, UV.y * 0.35 - TIME * 0.95)).r, b = texture(bruit, vec2(UV.x * 19.0 + 0.3, UV.y * 0.8 - TIME * 1.7)).r; float f = smoothstep(0.42, 0.72, a * 0.6 + b * 0.5 - UV.y * 0.10); ALBEDO = vec3(0.78, 0.86, 0.90); ROUGHNESS = 0.15; SPECULAR = 0.6; ALPHA = clamp(f * k.r * 1.5 + 0.10, 0.0, 0.85) * smoothstep(0.0, 0.08, UV.y); }
