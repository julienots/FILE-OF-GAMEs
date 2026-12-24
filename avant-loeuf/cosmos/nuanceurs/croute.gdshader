shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// La croûte : dessus (la Terre vue d'orbite), tranche (roche puis braise), dessous (la membrane de l'oeuf).
// Une seule surface de 632 plaques ; la texture `plaques` donne à chacune son décalage, sa rotation et sa chaleur.
#include "commun.gdshaderinc"
uniform sampler2D plaques : filter_nearest, repeat_disable;
uniform samplerCube jour : filter_linear_mipmap; uniform samplerCube relief : filter_linear_mipmap; uniform samplerCube divers : filter_linear_mipmap; uniform samplerCube craquelures : filter_linear_mipmap; uniform samplerCube bruits : filter_linear_mipmap;
uniform sampler2D bruit : repeat_enable, filter_linear_mipmap;
uniform vec4 impacts[24]; uniform int nb = 0;      // direction, rayon déjà fissuré (corde)
uniform vec4 ondes[4];                              // direction, âge en secondes (négatif : éteinte)
uniform vec3 soleil = vec3(.5, .4, .7);
uniform vec4 faible = vec4(0.0);                    // direction, force de la pulsation
uniform float tout = 0.0;                           // la coquille entière se fend
uniform float vent = 0.0;                           // rotation des nuages
uniform vec4 poule = vec4(0.0, 9999.0, 0.0, 1.0);   // centre et rayon, pour son ombre
varying vec3 v_d; varying vec3 v_s; varying vec3 v_v; varying vec3 v_n; varying vec3 v_p; varying vec4 v_c; varying vec3 v_f; varying float v_fi;

void vertex() {
	ivec2 k = ivec2(int(CUSTOM0.x + .5), 0); vec4 a = texelFetch(plaques, k, 0); vec4 q = texelFetch(plaques, k + ivec2(0, 1), 0); vec4 c = texelFetch(plaques, k + ivec2(0, 2), 0);
	v_d = normalize(VERTEX); float f = tout * (.12 + .75 * smoothstep(.45, .8, textureLod(bruits, v_d.yxz, 2.0).r));
	for (int i = 0; i < nb; i++) { float e = distance(v_d, impacts[i].xyz); f = max(f, clamp((impacts[i].w - e) / (.07 + impacts[i].w * .8), 0.0, 1.0)); }
	float o = 0.0; for (int i = 0; i < 4; i++) { float g = ondes[i].w; if (g >= 0.0) { float e = distance(c.xyz, ondes[i].xyz) - g * .62; o += exp(-e * e * 260.0) * 1.7 * exp(-g * 2.2); } }
	v_fi = f; v_f = vec3(CUSTOM0.z, CUSTOM0.w, a.w); v_c = vec4(CUSTOM0.y, smoothstep(.6, 3.0, length(a.xyz)), 0.0, 0.0);
	vec3 p = c.xyz * 100.0 + tourne(q, (VERTEX - c.xyz * 100.0) * c.w) + a.xyz + c.xyz * o; vec4 iq = vec4(-q.xyz, q.w);
	v_s = tourne(iq, soleil); v_n = NORMAL; vec3 w = (MODEL_MATRIX * vec4(p, 1.0)).xyz; v_p = w; v_v = tourne(iq, CAMERA_POSITION_WORLD - w); VERTEX = p; NORMAL = tourne(q, NORMAL);
}
void fragment() {
	vec3 d = normalize(v_d), s = v_s, v = normalize(v_v); float chaud = v_f.z; vec3 col; float niv = niveau(d);
	float ch = clamp(chaud, 0.0, 1.0);
	if (v_f.x < .5) {
		vec3 re = lis(relief, d, niv).rgb; vec3 di = lis(divers, d, niv).rgb; vec3 cr = lis(craquelures, d, niv).rgb; vec3 al = lin(lis(jour, d, niv).rgb); float eau = smoothstep(.35, .65, re.b);
		vec3 n = releve(d, (re.rg * 2.0 - 1.0) * mix(1.05, .06, eau)); float nl = dot(n, s), h = dot(d, s), nv = max(dot(d, v), 0.0);
		// Ombre des nuages, décalée vers le Soleil, et la leur propre
		vec3 dn = autour_y(d + (s - d * h) * .014, vent); float om = lis(divers, dn, niv).g; om = smoothstep(.12, .85, om);
		vec3 ob = poule.xyz - v_p; float lo = dot(ob, soleil); float po = smoothstep(poule.w * .55, poule.w * 1.15, length(ob - soleil * lo)); po = lo > 0.0 ? po : 1.0;
		float jo = smoothstep(-.02, .22, h); vec3 lum = mix(vec3(1.0, .42, .16), vec3(1.0, .965, .90), smoothstep(0.0, .38, h)) * 3.0; float dif = max(nl, 0.0) * jo * (1.0 - .72 * om) * mix(.18, 1.0, po);
		al = mix(al * vec3(1.18, 1.04, .94) * (.86 + .9 * exp(-dot(al, vec3(7.0)))), al * vec3(1.0, 1.35, 1.45) + vec3(.002, .010, .017), eau); col = al * (lum * dif + vec3(.030, .045, .085) * smoothstep(-.12, .3, h));
		// Reflet du Soleil sur la mer : une nappe large, un coeur plus vif, ridés par la houle
		vec3 r = normalize(s + v); vec3 ho = lis(bruits, d.zxy, niv) - .5; vec3 nm = normalize(d + ho * .045); float nh = max(dot(nm, r), 0.0); float sp = pow(nh, 60.0) * .16 + pow(nh, 420.0) * .75; float fr = .06 + .94 * pow(1.0 - max(dot(v, r), 0.0), 5.0);
		col += eau * sp * (.35 + 2.2 * fr) * lum * jo * (1.0 - .85 * om) * po * smoothstep(0.0, .1, h);
		// Nuit : les villes, sous les nuages, éteintes là où la croûte a cédé
		float nu = smoothstep(.06, -.16, h); float vi = di.r; col += (vec3(1.0, .56, .20) * vi * 1.5 + vec3(1.0, .86, .62) * vi * vi * vi * 3.2) * nu * (1.0 - .8 * om) * (1.0 - smoothstep(.0, .5, v_fi));
		// L'air au-dessus du sol : voile bleu, plus épais vers le bord, orangé au terminateur
		float ep = 1.0 / (nv + .16); float vo = 1.0 - exp(-.105 * ep); vec3 air = mix(vec3(1.0, .40, .14) * .5, mix(vec3(.24, .47, .95), vec3(.56, .74, 1.0), smoothstep(.45, .85, vo)), smoothstep(-.02, .30, h)) * smoothstep(-.10, .28, h) * 1.25; col = mix(col, air, clamp(vo * 1.25, 0.0, .92) * smoothstep(-.18, .1, h));
		// Point fragile : l'or respire dessous, on le devine dans les fentes
if (faible.w > .001) {
			float e = distance(d, faible.xyz); float pu = .5 + .5 * sin(TIME * 2.4 - e * 22.0); float z = smoothstep(.20, .03, e) * faible.w; float px = fwidth(v_c.x) + 1e-4; float ar = smoothstep(max(.16, px), 0.0, v_c.x + (cr.b - .5) * .10) * .9 + exp(-v_c.x * 1.1) * .30; float fi2 = smoothstep(.80, .99, cr.r) * .45 + smoothstep(.86, 1.0, cr.g) * .22;
			col *= 1.0 - z * .38 * (.5 + cr.b); col += vec3(1.0, .50, .10) * (ar * (.25 + 1.5 * cr.b * cr.b) + fi2) * z * (.45 + 1.25 * pu); col += vec3(1.0, .42, .07) * z * z * (.05 + .16 * pu);
		}
		// Fissures : le bord des plaques, puis la craquelure fine ; largeur en unités, jamais sous le pixel
		if (v_fi > .001) {
			float fi = v_fi; float e = max(v_c.x + (cr.b - .5) * .34, 0.0); float px = fwidth(v_c.x) + 1e-4; float ir = lis(craquelures, d.yzx, niv).b; float la = (.02 + .46 * fi * fi) * (.25 + 1.6 * ir * ir); float L = max(la, px * .8); float tr = smoothstep(L, L * .35, e) * min(1.0, la / L * 1.2);
			float f2 = smoothstep(.25, .9, fi); float fine = max(smoothstep(1.0 - .10 * f2, 1.0 - .03 * f2, cr.r) * f2, smoothstep(1.0 - .13 * f2 * f2, 1.0 - .03 * f2, cr.g) * f2 * .75);
			float suie = clamp(exp(-e * 1.1) * .75 * fi + fine * .5 + .28 * fi * fi * cr.b, 0.0, .9); float g0 = dot(col, vec3(.33)); col = mix(col, vec3(g0) * vec3(.42, .30, .24), suie);
			float bat = .86 + .14 * sin(TIME * 1.9 + cr.b * 9.0); float T = clamp(.40 + .5 * ch + .25 * fi, 0.0, 1.0) * bat;
			float vif = smoothstep(.16, .62, fi + (ir - .5) * .35); col = mix(col, mix(vec3(.012, .008, .008), braise(T) * 1.05, vif * (1.0 - .80 * v_c.y)), tr * (1.0 - .35 * v_c.y)); col += braise(T * .82) * fine * .85 * vif * (1.0 - .35 * v_c.y); col += vec3(1.0, .26, .035) * exp(-e * .75) * fi * vif * (.10 + .50 * ch) * bat;
		}
	} else if (v_f.x < 1.5) {
		// Tranche : terre, granit strié, puis la roche qui fond
		float z = v_f.y; vec2 u = vec2(v_c.x * .055, z * .34); float b1 = texture(bruit, u).r, b2 = texture(bruit, u * vec2(3.1, 5.0) + .3).g; float st = texture(bruit, vec2(u.x * .3, z * 1.6 + b1 * .12)).r;
		vec3 ro = mix(vec3(.16, .115, .085), vec3(.36, .30, .25), st) * (.45 + .9 * b2); ro = mix(vec3(.10, .062, .035), ro, smoothstep(.02, .12, z + (b1 - .5) * .08)); float nl = max(dot(normalize(v_n), s), 0.0);
		col = ro * (nl * 2.6 * vec3(1.0, .95, .88) + .055); float T = clamp(smoothstep(.34, 1.12, z + (b1 - .5) * .60) * (.40 + .60 * max(ch * .7, tout)), 0.0, 1.0); float ve = smoothstep(.72, .97, b2 + z * .16); col *= 1.0 - .55 * T; col += braise(T * (.52 + .48 * b1)) * (.65 + .8 * ve);
	} else {
		// Dessous : la même membrane que dans le film, rouge chaud, veinée, éclairée par le jaune
		vec3 cr = lis(craquelures, d, niv), n = lis(bruits, d, niv); float ve = smoothstep(.72, .98, n.g); vec3 pe = mix(vec3(.72, .50, .36), vec3(.96, .86, .74), smoothstep(.2, .8, n.r)); pe = mix(pe, vec3(.55, .055, .025), ve * .60); pe *= .90 + .14 * cr.b; float fac = max(dot(normalize(v_n), v), 0.0);
		col = pe * vec3(1.0, .80, .58) * (.12 + .75 * tout) * (.55 + .45 * fac) + vec3(.5, .08, .01) * smoothstep(.5, 1.0, cr.r) * .25;
	}
	ALBEDO = col;
}
