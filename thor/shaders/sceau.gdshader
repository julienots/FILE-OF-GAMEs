shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/sol.gdshaderinc"
uniform float colle = 1.0;
// Marques lumineuses posées ou flottantes. genre 0 fissures, 1 cercle runique, 2 cible d'attaque, 3 anneau d'origine
uniform float genre = 0.0; uniform vec3 couleur = vec3(0.4, 0.7, 1.0); uniform float force = 1.0; uniform float k = 1.0; uniform float t = 0.0; uniform float graine = 0.0; uniform sampler2D bruit : repeat_enable, filter_linear_mipmap;
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = b - a; return length(p - a - q * clamp(dot(p - a, q) / dot(q, q), 0.0, 1.0)); }
float hh(float x) { return fract(sin(x * 91.7 + graine) * 4375.5); }
float glyphe(vec2 p, float n) { float e = seg(p, vec2(-0.12, -0.4), vec2(-0.12, 0.4)); float a = hh(n); float b = hh(n + 7.0); e = min(e, seg(p, vec2(-0.12, 0.4 - a * 0.5), vec2(0.22, 0.4 - b * 0.4))); e = min(e, seg(p, vec2(-0.12, -0.1 + b * 0.4), vec2(0.22, -0.3 + a * 0.5))); if (a > 0.5) e = min(e, seg(p, vec2(0.22, 0.4 - b * 0.4), vec2(0.22, -0.4))); return e; }
void vertex() { if (colle > 0.5) { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; w.y = max(Hs(w.xz), MODEL_MATRIX[3].y - 6.0) + 0.10; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; } }
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float an = atan(p.y, p.x); float a = 0.0;
	if (genre < 0.5) { float n = texture(bruit, p * 0.45 + graine).b; float m = texture(bruit, p * 1.2 + graine * 2.0).b; a = smoothstep(0.80, 0.97, max(n, m * 0.93)) * smoothstep(k, k * 0.35, r); } 
	else if (genre < 1.5) { float w = 0.0065; a = smoothstep(w, 0.0, abs(r - 0.96)) + smoothstep(w, 0.0, abs(r - 0.76)) + smoothstep(w, 0.0, abs(r - 0.34)); float b = an + t * 0.25; float q = b / 6.2832 * 16.0; float i = floor(q); vec2 g = vec2((fract(q) - 0.5) * 0.95, (r - 0.86) * -5.6); if (r > 0.76 && r < 0.96) a += smoothstep(0.055, 0.02, glyphe(g, mod(i, 16.0))) * 0.7; float c = an - t * 0.18; for (int j = 0; j < 3; j++) { float f = c + float(j) * 2.0944; vec2 z = vec2(cos(f), sin(f)) * r; a += smoothstep(w, 0.0, abs(z.x - 0.36)) * step(abs(z.y), 0.67) * step(0.34, r) * step(r, 0.76); } a += exp(-r * 3.0) * 0.12; a *= smoothstep(0.0, 0.02, k * 1.05 - fract(an / 6.2832 + 0.75)); } 
	else if (genre < 2.5) { a = smoothstep(0.03, 0.0, abs(r - 0.97)) * 0.9 + step(r, k) * (0.10 + 0.25 * smoothstep(k - 0.12, k, r)) * step(r, 0.97); a *= 0.8 + 0.2 * sin(t * 14.0); } 
	else { float q = an / 6.2832 * 24.0 + t * 0.4; float i = floor(q); vec2 g = vec2((fract(q) - 0.5) * 1.0, (r - 0.90) * -9.0); a = smoothstep(0.008, 0.0, abs(r - 0.975)) + smoothstep(0.008, 0.0, abs(r - 0.825)) + (r > 0.83 && r < 0.97 ? smoothstep(0.08, 0.02, glyphe(g, mod(i, 24.0))) : 0.0) + smoothstep(0.10, 0.0, abs(r - 0.9)) * 0.16; }
	ALBEDO = couleur * a * force * 2.2; ALPHA = 1.0;
}
