shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// Rochers en essaim (une seule surface pour tous). mode 0 : arrachés à la croûte puis mis en orbite ; 1 : ceinture ; 2 : débris qui filent vers la gueule.
#include "commun.gdshaderinc"
#include "aspire.gdshaderinc"
uniform int mode = 0; uniform float temps = 0.0; uniform samplerCube bruits : filter_linear_mipmap; uniform vec3 soleil = vec3(.5, .4, .7); uniform vec3 astre = vec3(0.0); uniform bool ponctuel = false; uniform vec3 teinte = vec3(.30, .26, .22); uniform vec3 lueur = vec3(0.0); uniform float eclat = 2.8;
varying vec3 v_d; varying vec3 v_n; varying vec3 v_s; varying float v_g; varying float v_c;
void vertex() {
	vec4 c = INSTANCE_CUSTOM; float g = c.y; v_g = g; vec3 o = MODEL_MATRIX[3].xyz; mat3 B = mat3(MODEL_MATRIX); float age = temps - c.x; vec3 l = B * VERTEX; vec3 n = normalize(B * NORMAL); vec3 p; v_c = 0.0;
	vec3 ax = normalize(vec3(hasard(g + .1), hasard(g + .2), hasard(g + .3)) - .5); float to = temps * (.25 + 1.6 * hasard(g + .4)); l = autour(l, ax, to); n = autour(n, ax, to);
	if (mode == 0) {
		float vu = step(0.0, age) * step(c.x, 1e8); vec3 d = normalize(o); vec3 t = normalize(cross(d, ax)); float r = 100.0 + c.z * (1.0 - exp(-age * .55)) + 2.0; float an = (.05 + .10 * hasard(g + .5)) * age * (1.0 - exp(-age * .4)); vec3 ec = d + (ax - d * dot(ax, d)) * .22 * (1.0 - exp(-age * .8)) * hasard(g + .7); p = autour(normalize(ec), cross(d, t), an) * r + l * smoothstep(0.0, .15, age) * vu; v_c = exp(-age * .22);
	} else if (mode == 1) { float k; vec3 w = o + l + vec3(sin(temps * .11 + g * 40.0), sin(temps * .13 + g * 70.0), cos(temps * .09 + g * 30.0)) * 2.0; vec3 cc = o; float av = clamp(avale * 1.5 - c.z * .5, 0.0, 1.0); float kk = av * av * av; p = mix(w, gueule, kk); p += l * -kk; vec3 e = cross(normalize(gueule - o + .001), ax) * sin(av * 3.14159) * 30.0 * hasard(g + .6); p += e;
	} else {
		float av = clamp((avale * 1.35 - c.z * .35), 0.0, 1.0); float on = step(.001, avale) * step(avale, .999) * step(.001, av) * step(av, .999); vec3 de = centre + normalize(o) * rayon * (1.0 + .12 * hasard(g + .8)); float kk = av * av * (1.4 - .4 * av); vec3 e = cross(normalize(gueule - centre + .001), normalize(o)) * sin(kk * 3.14159) * rayon * .55; p = mix(de, gueule, kk) + e * (hasard(g + .9) - .3) + l * on * (1.0 - kk * .85); v_c = .35 + .3 * (1.0 - av);
	}
	v_d = VERTEX; v_n = n; v_s = ponctuel ? normalize(astre - p) : soleil; VERTEX = p; POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() { vec3 b = texture(bruits, normalize(v_d) + v_g).rgb; float nl = max(dot(normalize(normalize(v_n) + (b - .5) * .55), v_s), 0.0); vec3 c = teinte * (.55 + .85 * b.r) * (nl * eclat + .035); c += lueur * v_c * smoothstep(.55, .95, b.g) * 2.0; ALBEDO = c; }
