shader_type spatial;
render_mode cull_disabled;
// Tapis d'herbe qui suit la caméra : chaque touffe se replie dans une dalle, se pose sur le relief et disparaît hors des prés.
#include "champs.gdshaderinc"
uniform highp sampler2D relief : filter_nearest, repeat_disable;
uniform sampler2D biomes : filter_linear, repeat_disable;
uniform sampler2D feuilles : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec3 centre;
uniform float cote = 60.0;
uniform vec3 oeil;
global uniform vec4 souffle;
varying vec3 te;
varying float ht;
float hh(ivec2 p){ return texelFetch(relief, clamp(p, ivec2(0), ivec2(512)), 0).r; }
float haut(vec2 x){ vec2 q = (x + 1024.0) / 4.0; ivec2 i = ivec2(floor(q)); vec2 f = fract(q); float a = hh(i), b = hh(i + ivec2(1, 0)), c = hh(i + ivec2(0, 1)), d = hh(i + ivec2(1, 1)); return f.x > f.y ? a + (b - a) * f.x + (d - b) * f.y : a + (d - c) * f.x + (c - a) * f.y; }
void vertex(){
	vec2 b = MODEL_MATRIX[3].xz; vec2 x = b + floor((centre.xz - b) / cote + 0.5) * cote; float g = haut(x); vec4 bi = textureLod(biomes, (x + 1026.0) / 2052.0, 0.0); vec4 r = INSTANCE_CUSTOM;
	float dx = haut(x + vec2(1.5, 0.0)) - g, dz = haut(x + vec2(0.0, 1.5)) - g; float n1 = textureLod(bruit, x * 0.019, 0.0).r, n2 = textureLod(bruit, x * 0.05 + 0.4, 0.0).r; float d = distance(x, centre.xz);
	float bois = sin(x.x * 0.017) + sin(x.y * 0.021 + 1.3) + sin((x.x + x.y) * 0.011) + (n1 - 0.5) * 1.6;
	float ok = step(bi.b, 0.03) * step(bi.g + r.r * 0.25, 0.45) * step(bi.r, 0.32 + r.g * 0.2) * smoothstep(0.20, 0.30, bi.a) * step(max(abs(dx), abs(dz)), 1.15) * step(3.4, g) * step(0.26 + r.a * 0.22, n2 + (bois > 0.2 ? -0.05 : 0.08)); ok *= step(bois > 0.1 ? 0.45 : 0.86, r.b) * step(0.5, bois > 0.1 ? 1.0 : r.b); vec3 cp = champ(x); if (cp.x != 5.0) ok *= step(cp.y, -1.0); else ok *= step(0.7, r.b); float k = ok * smoothstep(cote * 0.5, cote * 0.36, d) * smoothstep(4.0, 9.0, distance(x, oeil.xz)) * mix(0.55, 1.25, r.g);
	float sp = bois > 0.1 ? (r.b > 0.45 ? 2.0 : 0.0) : (r.b > 0.90 ? 1.0 : r.b < 0.04 ? 3.0 : 0.0); if (sp == 3.0) k *= 1.5; if (sp == 0.0) k *= bois > 0.1 ? 0.6 : 0.9;
	vec2 at = sp < 0.5 ? vec2(0.5, 0.5) : sp < 1.5 ? vec2(0.75, 0.5) : sp < 2.5 ? vec2(0.5, 0.75) : vec2(0.75, 0.75); UV = at + (UV * 0.984 + 0.008) * 0.25; ht = VERTEX.y;
	vec3 v = mat3(MODEL_MATRIX) * VERTEX * k * vec3(1.0, sp == 2.0 ? 0.75 : 1.0, 1.0); vec3 w = vec3(x.x, g - 0.03, x.y) + v; w.y += (v.x * dx + v.z * dz) / 1.5; float t = TIME * 1.7 + x.x * 0.35 + x.y * 0.21; vec2 ve = vec2(sin(t) + 0.5 * sin(t * 2.3), cos(t * 0.8)) * 0.075 * ht; float ds = distance(souffle.xyz, w); ve += normalize(w.xz - souffle.xz + 0.001) * (souffle.w * smoothstep(22.0, 3.0, ds) * 0.7 + smoothstep(1.1, 0.2, distance(w.xz, centre.xz)) * 0.3) * ht; w.xz += ve; w.y -= length(ve) * 0.35 * ht; if (k < 0.05) w = vec3(x.x, -90.0, x.y);
	te = mix(vec3(0.62, 0.86, 0.66), vec3(0.92, 0.92, 0.66), smoothstep(0.35, 0.7, textureLod(bruit, x * 0.0041 + 0.3, 0.0).r)) * (0.50 + 0.34 * r.r); NORMAL = normalize(vec3(-dx, 1.9, -dz)); MODELVIEW_MATRIX = VIEW_MATRIX; MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX); VERTEX = w;
}
void fragment(){ vec4 t = texture(feuilles, UV); vec2 dx = dFdx(UV) * 2048.0, dy = dFdy(UV) * 2048.0; float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy)))); if (t.a * (1.0 + lod * 0.16) < 0.42) discard; vec3 co = mix(t.rgb, dot(t.rgb, vec3(0.3, 0.6, 0.1)) * vec3(1.02, 0.96, 0.60), 0.45); ALBEDO = co * te * mix(0.42, 1.0, ht); ROUGHNESS = 0.85; SPECULAR = 0.15; BACKLIGHT = co * vec3(0.16, 0.18, 0.06) * ht; if (!FRONT_FACING) NORMAL = -NORMAL; }
