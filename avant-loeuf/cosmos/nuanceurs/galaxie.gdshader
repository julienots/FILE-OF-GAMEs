shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_front, fog_disabled;
// Une vraie galaxie en volume : on traverse un disque épais, un bulbe et une nappe de poussière. De face, de profil, de l'intérieur.
// La carte vient d'une photographie redressée ; l'épaisseur, la poussière et le bulbe sont calculés.
#include "commun.gdshaderinc"
uniform sampler2D carte : filter_linear_mipmap, repeat_disable; uniform sampler2D bruit : repeat_enable, filter_linear_mipmap; uniform float disque = 1.0;   // 0 : elliptique
uniform vec3 bulbe = vec3(1.0, .74, .46); uniform float force_bulbe = 1.0; uniform float gros = .16; uniform float force = 1.0; uniform float torsion = 0.0; uniform float eteint = 0.0; uniform int pas = 16; uniform vec3 teinte = vec3(1.0); uniform vec4 fil = vec4(0.0);
varying vec3 v_l; varying vec3 v_c;
void vertex() { v_l = VERTEX; v_c = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
void fragment() {
	vec3 o = v_c, d = normalize(v_l - v_c); float e = .30; float re = .98;                                          // boîte : |y| < e, sphère de rayon re
	float b = dot(o, d), c = dot(o, o) - re * re, q = b * b - c; if (q <= 0.0) discard; q = sqrt(q); float t0 = max(-b - q, 0.0), t1 = -b + q; float iy = 1.0 / (abs(d.y) < 1e-4 ? 1e-4 : d.y); float ya = (-e - o.y) * iy, yb = (e - o.y) * iy; t0 = max(t0, min(ya, yb)); t1 = min(t1, max(ya, yb)); if (t1 <= t0) discard;
	// Les pas se serrent autour du plan du disque : c'est là que tout se passe
	float tp = clamp(-o.y * iy, t0, t1); float g = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(.06711056, .00583715)))); vec3 L = vec3(0.0); float T = 1.0; float lod = clamp(log2(length(fwidth(o + d * tp).xz) * 1024.0 * .5), 0.0, 6.0); float N = float(pas); float pr = t0;
	for (int i = 0; i < 24; i++) {
		if (i >= pas) break; float u = (float(i) + g) / N * 2.0 - 1.0; float w = u * abs(u); float t = tp + (w > 0.0 ? w * (t1 - tp) : w * (tp - t0)); float dt = max(abs(u) * 2.0 / N * (u > 0.0 ? t1 - tp : tp - t0) * 1.0, (t1 - t0) * .0012 ); vec3 p = o + d * t; float r = length(p.xz); float bo = smoothstep(1.0, .8, length(p));
		float h = .014 + .020 * r; float y = abs(p.y); float z = exp(-y / h) * disque; vec3 k = vec3(0.0); float n = .5;
		if (z > .003) { float an = torsion * 3.0 * exp(-r * 2.5); vec2 m = vec2(cos(an) * p.x - sin(an) * p.z, sin(an) * p.x + cos(an) * p.z); k = lin(textureLod(carte, m * .5 + .5, lod).rgb); n = textureLod(bruit, m * 1.7 + p.y * 2.0, max(lod - 1.0, 0.0)).r; }
		vec3 em = k * teinte * z * (84.0 * (.55 + .9 * n)); float rb = length(p * vec3(1.0, 1.45, 1.0)); float bu = exp(-rb / gros * 3.4) * 9.0 + exp(-rb / gros * 11.0) * 42.0; if (disque < .5) bu = exp(-pow(rb * 3.4, .62) * 3.1) * 60.0; em += bulbe * bu * force_bulbe * bo;
		float l = dot(k, vec3(.33)); float po = exp(-y / .012) * disque * smoothstep(.96, .55, r) * smoothstep(.05, .20, r) * (3.0 + 13.0 * smoothstep(.45, .85, n)); float a = exp(-po * dt * 1.7); L += T * em * dt * mix(1.0, a, .5); T *= a;
	}
	vec3 rouge = mix(vec3(1.0, .55, .32), vec3(1.0), smoothstep(.0, .9, T)); float vie = force * (1.0 - eteint); vec3 s = L * mix(vec3(1.0), rouge, .5) * vie; float li = dot(s, vec3(.33)); s = mix(vec3(li), s, 1.02) / (1.0 + li * .30); s = max(s, 0.0); ALBEDO = s; ALPHA = clamp((1.0 - T) * .8 * (1.0 - eteint), 0.0, 1.0);
}
