#include "res://shaders/commun.gdshaderinc"
uniform sampler2D col : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D nor : hint_normal, filter_linear_mipmap; uniform sampler2D orm : filter_linear_mipmap; uniform sampler2D mas : hint_default_black, filter_linear_mipmap; uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec3 rune = vec3(0.3, 0.65, 1.0); uniform float runes = 0.0; uniform float arcs = 0.0; uniform float fiss = 0.0; uniform vec3 fcol = vec3(1.0, 0.1, 0.3); uniform vec3 yeux = vec3(0.4, 0.8, 1.0); uniform float oeil = 0.0; uniform vec3 teinte = vec3(1.0); uniform vec3 bord = vec3(0.0); uniform float choc = 0.0;
uniform float efface = 0.0; uniform float voile = 0.0; uniform float pierre = 0.0; uniform float dissout = 0.0; uniform vec3 dcol = vec3(0.6, 0.4, 1.0); uniform float esprit = 0.0; uniform float noirceur = 0.0; uniform float ech = 1.0;
varying vec3 wp; varying vec3 op;
void vertex() { op = VERTEX; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 a = texture(col, UV); vec3 o = texture(orm, UV).rgb; vec4 m = texture(mas, UV); vec3 vn = normalize(NORMAL); vec3 nt = texture(nor, UV).rgb;
#ifdef POILS
	if (a.a < 0.42) discard; if (efface > 0.5) { float lo = length(VERTEX); if (lo < 5.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) > smoothstep(1.6, 5.0, lo)) discard; } // un grand corps devant la caméra s'efface
	
#endif
	vec3 dp1 = dFdx(VERTEX); vec3 dp2 = dFdy(VERTEX); vec2 du1 = dFdx(UV); vec2 du2 = dFdy(UV); vec3 p2 = cross(dp2, vn); vec3 p1 = cross(vn, dp1); vec3 T = p2 * du1.x + p1 * du2.x; vec3 B = p2 * du1.y + p1 * du2.y; float im = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12)); vec2 tn = nt.rg * 2.0 - 1.0; vec3 no = normalize(vn - (T * tn.x - B * tn.y) * im * -1.0);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(no, 0.0)).xyz); vec3 c = a.rgb * teinte; float ro = o.g; float me = o.b; float ao = o.r; float fr = pow(1.0 - clamp(dot(no, VIEW), 0.0, 1.0), 3.0); float haut = smoothstep(-0.2, 0.6, nw.y);
	c *= mix(1.0, 0.8, mouille * 0.6); ro = mix(ro, max(0.16, ro * 0.62), mouille * 0.8); vec4 b = texture(bruit, op.xy * 0.55 / ech + op.zz * 0.3 / ech); vec4 b2 = texture(bruit, UV * 2.6 + vec2(temps * 0.05, 0.0));
	if (pierre > 0.0) { float g = dot(c, vec3(0.33)); c = mix(c, vec3(0.20, 0.205, 0.22) * (0.5 + b.r) + g * 0.25, pierre); ro = mix(ro, 0.95, pierre); me *= 1.0 - pierre; }
	c = mix(c, vec3(0.004, 0.004, 0.007), noirceur); ro = mix(ro, 0.35, noirceur * 0.6); vec3 e = vec3(0.0);
	e += rune * m.r * runes * (0.75 + 0.25 * sin(temps * 2.3 + op.y * 5.0)); e += yeux * m.b * oeil * 5.0;
	if (arcs > 0.0) { float s = floor(temps * 14.0); vec2 q = vec2(op.x + op.z, op.y) * 0.9 / ech + h12(s) * 7.0; float l = texture(bruit, q).b * 0.6 + texture(bruit, q * 2.3).b * 0.4; float z = texture(bruit, op.xy * 0.35 / ech + h12(s + 5.0)).r; e += rune * smoothstep(0.86, 0.985, l) * smoothstep(0.66 - arcs * 0.16, 0.84, z) * 3.2 * min(arcs, 1.3) * smoothstep(-22.0, -6.0, VERTEX.z); }
	if (fiss > 0.0) { float f = smoothstep(1.0 - fiss * 0.75, 1.02 - fiss * 0.55, m.g); vec2 su = SCREEN_UV * vec2(2.4, 1.2); vec3 et = pow(texture(bruit, su * 1.1 + temps * 0.004).ggg, vec3(22.0)) * 22.0; vec3 ga = mix(vec3(0.06, 0.01, 0.16), fcol, texture(bruit, su * 0.4 + temps * 0.01).r) + et * vec3(0.9, 0.85, 1.0); c = mix(c, vec3(0.0), f); e = mix(e, ga * 1.5, f); e += fcol * smoothstep(0.0, 0.5, f) * (1.0 - f) * 4.0; }
	e += bord * fr * (0.6 + 0.4 * b.r); e += choc * vec3(1.0, 0.95, 0.9) * (0.25 + fr);
	if (esprit > 0.0) { c = mix(c, vec3(0.0), esprit); e = mix(e, rune * (fr * 1.8 + 0.10 + b2.r * 0.16), esprit); float dz = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))); if (dz > mix(1.0, 0.35 + fr * 0.8 + b2.r * 0.35, esprit)) discard; }
	if (voile > 0.0) { float vis = clamp(dot(flash_col, vec3(0.5)) * 1.3 + fr * 0.10, 0.0, 1.0); float dz = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))); if (dz > mix(1.0, vis, voile)) discard; }
	if (dissout > 0.0) { float q = b.r * 0.55 + b.g * 0.2 + b.a * 0.25 - dissout * 1.15 + 0.12; if (q < 0.0) discard; e += dcol * smoothstep(0.09, 0.0, q) * 6.0; }
	ALBEDO = c; ROUGHNESS = clamp(ro, 0.08, 1.0); METALLIC = me * 0.9; NORMAL = FRONT_FACING ? no : -no; AO = ao; AO_LIGHT_AFFECT = 0.5; 
	RIM = 0.0; EMISSION = e + foudre(c * (1.0 + me * 1.5) + 0.02, nw, wp) * ao + c * haut * 0.10 * lum + vec3(0.05, 0.065, 0.09) * fr * haut * (1.0 - noirceur * 0.6);
}
