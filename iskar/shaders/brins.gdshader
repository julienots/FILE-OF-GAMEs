shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Brins d'herbe : lames courbes d'un centimètre, vagues de vent, couchées sous les pas et par les pouvoirs. Les touffes se replient dans une dalle qui suit la caméra.
#include "parc.gdshaderinc"
#include "champs.gdshaderinc"
uniform highp sampler2D relief : filter_nearest, repeat_disable;
uniform sampler2D biomes : filter_linear, repeat_disable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec3 centre;
uniform vec3 oeil;
uniform vec3 pas;
uniform float cote = 19.0;
global uniform vec4 souffle;
varying vec3 te;
varying float ht;
float hh(ivec2 p){ return texelFetch(relief, clamp(p, ivec2(0), ivec2(512)), 0).r; }
void vertex(){
	vec2 b = MODEL_MATRIX[3].xz; vec2 x = b + floor((centre.xz - b) / cote + 0.5) * cote; vec4 r = INSTANCE_CUSTOM; vec4 bi = textureLod(biomes, (x + 1026.0) / 2052.0, 0.0);
	vec2 q = (x + 1024.0) / 4.0; ivec2 i = ivec2(floor(q)); vec2 f = fract(q); float a = hh(i), bb = hh(i + ivec2(1, 0)), c = hh(i + ivec2(0, 1)), e = hh(i + ivec2(1, 1)); bool ha = f.x > f.y; float g = ha ? a + (bb - a) * f.x + (e - bb) * f.y : a + (e - c) * f.x + (c - a) * f.y; vec2 pe = ha ? vec2(bb - a, e - bb) : vec2(e - c, c - a); pe *= 0.25;
	float n1 = textureLod(bruit, x * 0.019, 0.0).r, n2 = textureLod(bruit, x * 0.05 + 0.4, 0.0).r, n3 = textureLod(bruit, x * 0.0041 + 0.3, 0.0).r; float bois = sin(x.x * 0.017) + sin(x.y * 0.021 + 1.3) + sin((x.x + x.y) * 0.011) + (n1 - 0.5) * 1.6; float pa = parc(x);
	float ok = max(step(bi.b, 0.03) * step(bi.g + r.r * 0.25, 0.45) * step(bi.r, 0.32 + r.g * 0.2) * smoothstep(0.20, 0.27, bi.a) * step(3.0, g), pa) * step(max(abs(pe.x), abs(pe.y)), 0.75);
	vec3 cp = champ(x); float cu = step(0.15 + r.g * 0.5, cp.y), hc = 1.0; vec3 tc = vec3(0.0); if (cp.y < -3.4) cu = 0.0; else if (cu < 0.5 && cp.y > -3.0) bois = 0.0;
	if (cu > 0.5) { bois = 0.0; float s = rang(x, cp.z), si = 0.5 + 0.5 * cos(s * 7.854), ro = abs(abs(fract(s / 14.0) - 0.5) * 14.0 - 0.9); float tr = step(0.30, ro); if (cp.x == 1.0) { hc = 2.3 * tr; tc = vec3(0.40, 0.31, 0.12); } else if (cp.x == 3.0) { hc = 2.3 * step(0.55, si) * tr; tc = vec3(0.085, 0.19, 0.035); } else if (cp.x == 4.0) { hc = 2.2 * tr; tc = vec3(0.10, 0.17, 0.04); } else if (cp.x == 5.0) hc = 0.62; else if (cp.x == 6.0) { hc = 0.42 * tr; tc = vec3(0.34, 0.27, 0.13); } else if (cp.x == 7.0) hc = step(2.05, cp.y) * 0.45; else hc = 0.0; if (cp.x == 7.0 && hc > 0.0) tc = vec3(0.13, 0.16, 0.045); }
	float d = distance(x, centre.xz), de = distance(x, oeil.xz); float haut = mix(0.42, 1.0, smoothstep(0.30, 0.68, n2 * 0.7 + r.g * 0.3)) * (bois > 0.3 ? 0.55 : 1.0) * mix(1.0, 0.42, pa); float k = ok * smoothstep(cote * 0.5, cote * 0.32, d + r.a * 2.0) * (cu > 0.5 ? hc * (0.85 + 0.25 * r.g) : haut);
	ht = UV.y; mat3 M = mat3(MODEL_MATRIX); vec3 ra = M * vec3(COLOR.g - 0.5, 0.0, COLOR.b - 0.5) * 0.62; vec3 v = M * (VERTEX * vec3(1.0, k, 1.0)); float la = 1.0 + de * 0.13; vec3 wi = M * vec3(NORMAL.z, 0.0, -NORMAL.x); v += wi * (UV.x - 0.5) * 0.013 * la * (1.0 - ht * ht * 0.93);
	vec3 w = vec3(x.x, g - 0.02, x.y) + ra + v; w.y += dot(ra.xz + v.xz, pe);
	// Vent : risées qui traversent le pré, frisson propre à chaque brin
	float ri = textureLod(bruit, x * 0.013 - TIME * vec2(0.045, 0.021), 0.0).r; float fo = smoothstep(0.32, 0.72, ri); vec2 ve = vec2(0.90, 0.42) * (0.05 + 0.34 * fo) + vec2(sin(TIME * 5.3 + COLOR.r * 40.0 + x.x), cos(TIME * 4.1 + COLOR.r * 31.0)) * (0.018 + 0.05 * fo);
	float ds = distance(souffle.xyz, w); ve += normalize(w.xz - souffle.xz + 0.001) * souffle.w * smoothstep(22.0, 2.0, ds) * (0.9 + 0.25 * sin(TIME * 23.0 + COLOR.r * 50.0)); vec2 dp = w.xz - pas.xz; ve += normalize(dp + 0.001) * smoothstep(0.75, 0.15, length(dp)) * step(abs(pas.y - g), 0.6) * 1.1;
	float l = length(ve); ve *= min(l, 1.15) / max(l, 0.001); l = min(l, 1.15); float hv = v.y; w.xz += ve * ht * ht * k * 0.62; w.y -= hv * ht * l * l * 0.42; if (k < 0.04) w = vec3(x.x, -90.0, x.y);
	vec3 vert = mix(vec3(0.115, 0.170, 0.036), vec3(0.200, 0.205, 0.062), smoothstep(0.35, 0.7, n3)); vert = mix(vert, vec3(0.38, 0.32, 0.15), step(0.965 - 0.05 * n3, COLOR.r) * (1.0 - pa * 0.8)); vert = mix(vert, vec3(0.085, 0.150, 0.030), pa * 0.6); if (cu > 0.5 && cp.x != 5.0) vert = mix(tc, cp.x == 4.0 ? vec3(0.62, 0.50, 0.02) : tc * 1.35, smoothstep(0.6, 0.95, ht)); te = vert * (0.92 + 0.55 * r.r * COLOR.r + 0.28 * fo * ht);
	vec3 no = normalize(M * NORMAL + vec3(ve.x, 0.0, ve.y)); NORMAL = normalize(mix(no, vec3(-pe.x, 1.0, -pe.y), 0.62)); MODELVIEW_MATRIX = VIEW_MATRIX; MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX); VERTEX = w;
}
void fragment(){ float o = mix(0.42, 1.0, smoothstep(0.0, 0.6, ht)); ALBEDO = te * o * mix(1.0, 1.30, ht); AO = o; ROUGHNESS = 0.52; SPECULAR = 0.28; BACKLIGHT = te * vec3(1.05, 1.15, 0.45) * ht * 0.9; if (!FRONT_FACING) NORMAL = -NORMAL; }
