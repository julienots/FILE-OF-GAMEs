shader_type spatial;
render_mode cull_back;
#include "res://shaders/commun.gdshaderinc"
uniform sampler2DArray mats : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2DArray rels : filter_linear_mipmap, repeat_enable; uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float vegetal = 0.0; uniform vec3 emi = vec3(0.0); uniform float veines = 0.0; uniform float fantome = 0.0;
varying vec3 wp; varying vec3 wn; varying vec4 co;
void vertex() {
	co = COLOR; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (vegetal > 0.0) { float k = max(0.0, VERTEX.y) * max(0.0, VERTEX.y) * 0.0009 * vegetal; vec3 o = MODEL_MATRIX[3].xyz; float ph = temps * 1.3 + o.x * 0.11 + o.z * 0.07; vec3 d = vent.xyz * vent.w * k * (0.6 + 0.4 * sin(ph) + 0.18 * sin(ph * 3.7 + VERTEX.y)); wp += d; VERTEX += (inverse(MODEL_MATRIX) * vec4(d, 0.0)).xyz; }
}
void fragment() {
	int la = int(floor(co.g * 255.0 / 8.0 + 0.5)); vec3 k = vec3(UV, float(la)); vec4 a = texture(mats, k); vec3 r = texture(rels, k).rgb; vec4 b0 = texture(bruit, wp.xz * 0.045 + wp.y * 0.031); vec3 n = normalize(wn); 
	vec3 dp1 = dFdx(VERTEX); vec3 dp2 = dFdy(VERTEX); vec2 du1 = dFdx(UV); vec2 du2 = dFdy(UV); vec3 vn = normalize(NORMAL); vec3 p2 = cross(dp2, vn); vec3 p1 = cross(vn, dp1); vec3 T = p2 * du1.x + p1 * du2.x; vec3 B = p2 * du1.y + p1 * du2.y; float im = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-9)); vec2 tn = r.rg * 2.0 - 1.0; vec3 no = normalize(vn + (T * tn.x + B * tn.y) * im * 1.05);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(no, 0.0)).xyz); vec3 c = a.rgb * mix(vec3(0.66, 0.70, 0.78), vec3(1.28, 1.2, 1.1), b0.r); float ro = a.a; float ao = r.b * co.r;
	bool fer = la == 8 || la == 11; float me = fer ? (la == 11 ? 0.95 : 0.7) : 0.0; float us = smoothstep(0.35, 0.9, co.b * (0.5 + b0.g)); c = mix(c, c * (fer ? vec3(1.6, 1.5, 1.45) : vec3(1.22, 1.24, 1.26)), us); if (fer) ro = mix(ro, ro * 0.7, us);
	c = mix(c, c * vec3(0.55, 0.62, 0.42), smoothstep(0.52, 0.75, b0.a) * max(n.y, 0.0) * (fer ? 0.0 : 0.7)); c *= mix(1.0, 0.66, mouille * 0.85); ro = mix(ro, ro * 0.5, mouille);
	float ne = smoothstep(neige_alt, neige_alt + 45.0, wp.y + (b0.r - 0.5) * 60.0) * smoothstep(0.35, 0.72, nw.y + (r.b - 0.5) * 0.4); c = mix(c, vec3(0.62, 0.68, 0.76), ne); ro = mix(ro, 0.75, ne); me *= 1.0 - ne;
	vec3 em = emi; if (veines > 0.0) { float ve = texture(bruit, UV * 0.55 + 0.13).b; em *= smoothstep(0.86, 0.97, ve) * (0.7 + 0.3 * sin(temps * 1.4 + wp.x * 0.3)) * veines + 0.02; } if (la == 13) em += vec3(0.25, 0.02, 0.01) * (1.0 - r.b) * (0.6 + 0.4 * sin(temps * 1.7 + wp.y)); if (la == 15) em += vec3(0.05, 0.02, 0.12) * pow(1.0 - max(dot(vn, VIEW), 0.0), 3.0);
	ALBEDO = c; ROUGHNESS = clamp(ro, 0.06, 1.0); METALLIC = me; NORMAL = no; AO = ao; AO_LIGHT_AFFECT = 0.5; EMISSION = foudre(c * (1.0 + me), nw, wp) * ao + em; 
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
