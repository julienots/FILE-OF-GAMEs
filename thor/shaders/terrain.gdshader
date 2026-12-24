shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
#include "res://shaders/commun.gdshaderinc"
uniform sampler2D haut : filter_nearest, repeat_disable; uniform sampler2D autre : filter_nearest, repeat_disable; uniform sampler2D carte_n : filter_linear_mipmap, repeat_disable; uniform sampler2D carte_s : filter_linear_mipmap, repeat_disable;
uniform sampler2DArray mats : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2DArray rels : filter_linear_mipmap, repeat_enable; uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float cell = 2.5; uniform float N = 1024.0; uniform float portee = 130.0; uniform vec3 cam; uniform int couches[6]; uniform vec4 crat[12]; uniform vec4 crat2[12]; uniform float plafond = 0.0; uniform float dessous = 0.0; uniform float eau_y = -999.0; uniform float grotte = 0.0; uniform vec3 lueur = vec3(0.3, 0.6, 1.0);
varying vec3 wp; varying float vc; varying vec3 dn; varying float epais; varying float vide_;
float A(vec2 p) { ivec2 i = ivec2(clamp(p, vec2(0.0), vec2(N - 1.0))); return texelFetch(autre, i, 0).r; }
float H(vec2 p) { ivec2 i = ivec2(clamp(p, vec2(0.0), vec2(N - 1.0))); return texelFetch(haut, i, 0).r; }
void vertex() {
	float t = MODEL_MATRIX[0][0]; float pas = t / 32.0; vec2 o = MODEL_MATRIX[3].xz; vec2 g = VERTEX.xz * 32.0; vec2 q = o + g * pas; float R = portee * pas / cell; float s = 1.0;
	for (int j = 0; j < 3; j++) { float d = distance(q, cam.xz); float k = smoothstep(R * 0.70, R * 0.95, d); g -= fract(g * 0.5 / s) * 2.0 * s * k; q = o + g * pas; if (k < 1.0) break; s *= 2.0; R *= 2.0; }
	vec2 p = q / cell + N * 0.5; vec2 f = floor(p); vec2 a = p - f; float y = mix(mix(H(f), H(f + vec2(1, 0)), a.x), mix(H(f + vec2(0, 1)), H(f + vec2(1, 1)), a.x), a.y);
	epais = 1.0; if (dessous > 0.5) { epais = y - mix(mix(A(f), A(f + vec2(1, 0)), a.x), mix(A(f + vec2(0, 1)), A(f + vec2(1, 1)), a.x), a.y); if (plafond > 0.5) epais = -epais; }
	vide_ = 99.0; if (grotte > 0.5) { vide_ = mix(mix(A(f), A(f + vec2(1, 0)), a.x), mix(A(f + vec2(0, 1)), A(f + vec2(1, 1)), a.x), a.y) - y; if (plafond > 0.5) vide_ = -vide_; }
	vc = 0.0; dn = vec3(0.0);
	if (plafond < 0.5) for (int i = 0; i < 12; i++) { vec4 c = crat[i]; if (c.z > 0.0) { vec2 v = q - c.xy; float u = length(v) / c.z; if (u < 2.2) { float b = max(0.0, 1.0 - u * u); float w = max(0.0, 1.0 - abs(u - 1.12) * 2.6); y += (-b * b + 0.22 * w * w) * c.w; dn.xz -= normalize(v + 0.001) * (b * u * 2.6 - (u - 1.12) * w * 1.6) * c.w / c.z; vc = max(vc, 1.0 - u / 2.2); } } }
	wp = vec3(q.x, y, q.y); VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz; NORMAL = vec3(0, 1, 0);
}
void fragment() {
	if (epais < 0.0) discard;
	vec2 un = wp.xz / (cell * N) + 0.5 + 0.5 / N; vec4 nn = texture(carte_n, un); vec4 s = texture(carte_s, un); vec4 b0 = texture(bruit, wp.xz * 0.013); vec4 b1 = texture(bruit, wp.xz * 0.11); vec3 n;
	if (plafond > 0.5) { n = -normalize(cross(dFdx(wp), dFdy(wp))); if (n.y > 0.0) n = -n; n = normalize(n + (b1.rgb - 0.5) * 0.5); } else { n = vec3(nn.x * 2.0 - 1.0, 0.0, nn.y * 2.0 - 1.0); n.y = sqrt(max(0.02, 1.0 - dot(n, n))); n = normalize(n + dn); }
	float dist = length(wp - CAMERA_POSITION_WORLD); float ce = smoothstep(0.26, 0.46, 1.0 - abs(n.y) + (b1.r - 0.5) * 0.22);
	float w[6]; w[1] = s.r; w[2] = s.g; w[3] = s.b; w[4] = s.a; w[0] = max(0.0, 1.0 - max(max(s.r, s.g), max(s.b, s.a))) + 0.08; w[5] = ce * 3.0; float g1 = -1.0; float g2 = -1.0; int i1 = 0; int i2 = 0;
	for (int i = 0; i < 6; i++) { if (w[i] > g1) { g2 = g1; i2 = i1; g1 = w[i]; i1 = i; } else if (w[i] > g2) { g2 = w[i]; i2 = i; } }
	vec2 up = wp.xz / 3.6; vec2 uc = (abs(n.x) > abs(n.z) ? wp.zy : wp.xy) / 6.5; vec2 ux = dFdx(wp.xz) / 3.6; vec2 uy = dFdy(wp.xz) / 3.6; vec2 cx = vec2(length(dFdx(wp)) / 6.5, 0.0); vec2 cy = vec2(0.0, length(dFdy(wp)) / 6.5);
	bool c1 = i1 == 5 || plafond > 0.5; vec3 k1 = vec3(c1 ? uc : up, float(couches[i1])); vec4 a1 = textureGrad(mats, k1, c1 ? cx : ux, c1 ? cy : uy); vec3 r1 = textureGrad(rels, k1, c1 ? cx : ux, c1 ? cy : uy).rgb;
	float t = g2 / max(g1 + g2, 0.001); if (t > 0.06) { bool c2 = i2 == 5 || plafond > 0.5; vec3 k2 = vec3(c2 ? uc : up * 1.13, float(couches[i2])); vec4 a2 = textureGrad(mats, k2, c2 ? cx : ux, c2 ? cy : uy); vec3 r2 = textureGrad(rels, k2, c2 ? cx : ux, c2 ? cy : uy).rgb; float m = smoothstep(0.36, 0.60, t + (b1.g - 0.5) * 0.35 + (r2.b - r1.b) * 0.35); a1 = mix(a1, a2, m); r1 = mix(r1, r2, m); }
	vec3 c = a1.rgb * mix(vec3(0.62, 0.66, 0.74), vec3(1.32, 1.24, 1.14), b0.r) * (0.75 + 0.5 * b1.a); float ro = a1.a; float ao = r1.b * nn.b; vec2 tn = (r1.rg * 2.0 - 1.0) * vec2(1.0, -1.0) * (1.0 - smoothstep(60.0, 220.0, dist) * 0.6);
	vec3 no = c1 ? normalize(n + (abs(n.x) > abs(n.z) ? vec3(0.0, tn.y, tn.x) : vec3(tn.x, tn.y, 0.0)) * 0.9) : normalize(n + vec3(tn.x, 0.0, tn.y) * 0.95);
	// eau de pluie : sombre, puis flaques
	float plat = smoothstep(0.80, 0.97, n.y); float mo = mouille * (1.0 - plafond); float fl = smoothstep(0.55, 0.66, b0.a * 0.45 + b0.r * 0.4 + (1.0 - r1.b) * 0.35) * plat * mo * step(float(i1 == 3), 0.5); c *= mix(1.0, 0.62, mo * 0.8 * (1.0 - fl * 0.2)); ro = mix(ro, ro * 0.52, mo); ro = mix(ro, 0.06, fl); 
	if (fl > 0.02 && dist < 40.0) { vec2 g = wp.xz * 2.6; vec2 ig = floor(g); float hh = h11(ig.x * 1.7 + ig.y * 57.3); float ph = fract(temps * 1.4 + hh); vec2 v = fract(g) - 0.5 - (h12(hh * 91.0) - 0.5) * 0.5; float l = length(v); no = normalize(mix(no, n + vec3(v.x, 0.0, v.y) / max(l, 0.01) * sin((l - ph * 0.5) * 60.0) * smoothstep(0.09, 0.0, abs(l - ph * 0.5)) * (1.0 - ph) * 0.35, fl)); } else no = normalize(mix(no, n, fl));
	if (eau_y > -900.0) { float ri = smoothstep(eau_y + 1.4, eau_y + 0.1, wp.y); c *= mix(1.0, 0.4, ri); ro = mix(ro, 0.12, ri * 0.9); }
	if (grotte > 0.5) { // grotte : paroi en strates, pénombre là où elle rejoint la voûte
		float mur = smoothstep(0.75, 0.35, abs(n.y)); float st = texture(bruit, vec2((wp.x + wp.z) * 0.011, wp.y * 0.055)).r; float st2 = texture(bruit, vec2((wp.x - wp.z) * 0.03, wp.y * 0.19 + st * 0.3)).g; c *= mix(1.0, mix(0.28, 1.5, smoothstep(0.30, 0.68, st * 0.65 + st2 * 0.35)), mur);
		float om = smoothstep(0.0, mix(13.0, 34.0, mur), vide_ + (b1.r - 0.5) * 5.0); c *= mix(0.08, 1.0, om) * mix(2.3, 0.75, mur); ro = max(ro, 0.30); ao *= mix(0.15, 1.0, om); }
	vec3 em = vec3(0.0);
	if (vc > 0.001) for (int i = 0; i < 12; i++) { vec4 q = crat[i]; if (q.z > 0.0) { vec2 v = wp.xz - q.xy; float u = length(v) / q.z; if (u < 2.2) { float an = atan(v.y, v.x); float br = texture(bruit, v / q.z * 0.42 + q.xy * 0.13).b; float bf = texture(bruit, v / q.z * 1.3 + q.yx * 0.07).b; float bu = smoothstep(1.9, 0.4, u + (b1.r - 0.5) * 0.8); c = mix(c, c * vec3(0.16, 0.15, 0.16) + 0.006, bu * 0.92); ro = mix(ro, 0.8, bu); float fi = smoothstep(0.80, 0.97, max(br, bf * 0.93)) * smoothstep(2.1, 0.7, u); c *= 1.0 - fi * 0.8; em += crat2[i].rgb * fi * crat2[i].a * (0.6 + 0.4 * sin(temps * 9.0 + u * 14.0 + an * 3.0)); } } }
	ALBEDO = c; ROUGHNESS = clamp(ro, 0.05, 1.0); SPECULAR = mix(0.5, 0.22, grotte) * mix(1.0, ao, grotte); NORMAL = normalize((VIEW_MATRIX * vec4(no, 0.0)).xyz); AO = ao; AO_LIGHT_AFFECT = 0.45; EMISSION = foudre(c, no, wp) * ao + em * 3.2;
}
