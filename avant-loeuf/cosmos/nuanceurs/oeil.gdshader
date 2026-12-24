shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
// L'oeil, grand comme l'univers. Une seule carte : p est en rayons du globe. Tout est calculé comme un vrai volume : globe, iris en creux, cornée qui reflète, paupières d'écailles.
#include "commun.gdshaderinc"
uniform sampler2D iris : repeat_enable, filter_linear_mipmap; uniform sampler2D ecailles : repeat_enable, filter_linear_mipmap; uniform sampler2D bruit : repeat_enable, filter_linear_mipmap; uniform samplerCube champ : filter_linear_mipmap;
uniform float x = 0.0; uniform vec2 regard = vec2(0.0); uniform vec2 cadre = vec2(3.4, 2.1); uniform float clin = 0.0; uniform float pupille = .36; uniform float voile = 0.0;
varying vec2 v_p;
void vertex() { v_p = VERTEX.xy * 2.0 * cadre; }
void fragment() {
	vec2 p = v_p; float px1 = length(vec2(dFdx(p.x), dFdy(p.y))) * .7071; float nb = max(log2(px1 * 1024.0), 0.0); float r = length(p); float ou = x * (1.0 - clin); float T = TIME;
	// Fente des paupières : deux courbes qui s'écartent, coin intérieur (à droite) un peu plus bas, bord irrégulier
	float px = p.x * .955 - .02; float l = clamp(1.0 - px * px, 0.0, 1.0); float gr = textureLod(bruit, vec2(p.x * .33, .2), nb).r - .5; float gf = textureLod(bruit, vec2(p.x * 1.9, .7), nb).r - .5; float lig = -.10 + .05 * p.x - .05 * p.x * p.x;
	float yh = lig + pow(l, .58) * .93 * ou + (gr * .05 + gf * .016) * (1.0 - .4 * ou); float yb = lig - pow(l, .66) * .74 * ou + (gr * .05 + gf * .012) * (1.0 - .4 * ou); float aa = fwidth(p.y) * 1.2; float dh = p.y - yh, db = yb - p.y; float dedans = smoothstep(aa, -aa, max(dh, db)) * step(.0005, ou) * smoothstep(1.0, .985, abs(px));
	float ap = smoothstep(.0, .14, x); vec3 gl = vec3(0.0), sk = vec3(0.0); float hn = textureLod(bruit, p * 1.3, nb).r;
	if (dedans > 0.0) {
	// --- Le globe
	vec2 c = regard; vec2 q = p - c; float rq = length(q); float an = atan(q.y, q.x); float z = sqrt(max(1.0 - min(r * r * .80, .999), 0.0)); vec3 n = normalize(vec3(p * .90, z));
	float bat = .5 + .5 * sin(T * .55); float rp = pupille * (1.0 + .035 * bat + .02 * sin(T * 1.7)) * (1.0 + .010 * (textureLod(bruit, vec2(an / 6.28318 * 3.0, T * .01), 0.0).r - .5)); float ri = .925; float v = clamp((rq - rp) / (ri - rp), 0.0, 1.0);
	// Tout près du trou, les fibres tombent dedans : elles s'enroulent
	// Niveau de détail calculé : à la couture de l'angle, les dérivées automatiques tracent un trait
	float nl = max(log2(max(px1 * 512.0 / (ri - rp), px1 / max(rq, .05) / 6.28318 * 2048.0)), 0.0);
	float vr = exp(-v * 7.0); float u = an / 6.28318 + vr * vr * .10 + .012 * vr * sin(T * .3); vec3 f = textureLod(iris, vec2(u, mix(v, pow(v, .8), .5)), nl).rgb; vec3 f2 = textureLod(iris, vec2(u * 2.0 + .37, v * .9 + .05), nl).rgb; float re = textureLod(iris, vec2(u + .0015, v + .006), nl).r - f.r;
	float cr = f.g; float al = f.r * .72 + f2.r * .30; al *= 1.0 - .62 * cr; al *= .82 + .36 * f.b; al += re * 1.1; vec3 ir = mix(vec3(.20, .23, .28), vec3(.93, .95, .97), clamp(al, 0.0, 1.0)); ir = mix(ir, vec3(.62, .55, .47), .22 * smoothstep(.25, .0, v)); ir *= mix(1.0, .22, smoothstep(.72, 1.0, v)) * mix(.60, 1.0, smoothstep(.0, .10, v));
	// Creux de l'iris : lumière venue d'en haut à gauche, reprise en face par la réfraction
	vec2 li = normalize(vec2(-.55, .83)); float ca = dot(q / max(rq, .001), -li); ir *= .62 + .50 * (ca * .5 + .5) * smoothstep(.0, .9, v) + .32 * exp(-pow((v - .30) * 3.4, 2.0)); gl = ir * 1.18;
	// Anneau de lumière au bord de la pupille : ce qui tombe brille une dernière fois
	float bp = rq - rp; float ann = exp(-pow(bp * 95.0, 2.0)) * 1.1 + exp(-abs(bp) * 26.0) * .20; ann *= .45 + .75 * textureLod(bruit, vec2(an / 6.28318 * 2.0 - T * .02, .4), 0.0).r; gl *= smoothstep(-aa, aa * 1.5, bp); gl += vec3(1.0, .93, .82) * ann * step(0.0, bp + .012);
	gl = mix(gl, vec3(.045, .040, .042) * (.6 + f2.b), smoothstep(ri - .02, ri + .015, rq));                       // le blanc n'existe pas chez elle : un anneau sombre
	// Ombre des paupières, puis reflets sur la cornée : des étoiles mortes, étirées par la courbure
	float om = smoothstep(.0, .34, -dh) * smoothstep(.0, .16, -db); gl *= mix(.10, 1.0, om) * mix(1.0, .55, smoothstep(.55, 1.0, r)); vec3 rf = reflect(vec3(0, 0, -1), n); vec3 et = textureLod(champ, rf.zxy, nb + .4).rgb; et = mix(vec3(dot(et, vec3(.33))), et, .55); vec3 et2 = textureLod(champ, normalize(rf.yzx + .3), nb + .4).rgb; float ev = .35 + .65 * smoothstep(.35, .75, textureLod(bruit, rf.xy * .3 + T * .004, nb).r); float fr = .30 + .70 * pow(1.0 - n.z, 2.0); gl += (et * et * 2.6 + et2 * et2 * 1.6) * vec3(.80, .92, 1.15) * ev * fr * smoothstep(.02, .30, om);
	vec2 h = p - vec2(-.40, .43); h = vec2(h.x * .86 + h.y * .5, -h.x * .5 + h.y * .86); float ha = exp(-dot(h * vec2(4.2, 13.0), h * vec2(4.2, 13.0))) * .55; gl += vec3(.80, .88, 1.0) * ha * (.5 + .8 * hn) * om;
	float lar = exp(-pow((db + .016) * 90.0, 2.0)) * .55 + exp(-pow((dh + .010) * 120.0, 2.0)) * .10; gl += vec3(.70, .78, .90) * lar * smoothstep(1.0, .5, abs(p.x + .15)) * (.4 + hn) * smoothstep(.1, .5, ou);
	}
	if (dedans < 1.0) {
	// --- Les paupières : la peau suit le bord, ses écailles s'étirent en s'éloignant
	float haut = step(lig, p.y); float sg = haut > .5 ? 1.0 : -1.0; float H = (haut > .5 ? .93 : .74) * ou + .015; float e0 = haut > .5 ? 1.724 : 1.515; float Y = max(abs(p.y - lig - gr * .05) / H, 1e-3);
	// Distance à l'amande, continue autour des coins
	float F = px * px + pow(Y, e0) - 1.0; float t = max(F / length(vec2(1.91 * px, e0 / H * pow(Y, e0 - 1.0))), 0.0) * (1.0 + .5 * smoothstep(.1, .8, abs(p.y - lig))); float sd = clamp((p.y - lig) / H, -1.0, 1.0); float sl = clamp((p.y - lig) / .16, -1.0, 1.0); vec2 m = vec2(p.x + .05 * px * exp(-t * 3.0), p.y - sd * H * .50 * exp(-t * 1.6)); vec2 em = m * vec2(1.30, 1.55); vec3 e1 = textureLod(ecailles, em, nb + .5).rgb, e2 = textureLod(ecailles, em * 2.3 + .4, nb + 1.7).rgb; float pli = 0.0; vec2 pn = vec2(0.0); for (int i = 0; i < 3; i++) { float fi = float(i); float k = .115 + fi * .17 + .035 * gr * (fi + 1.0) + .02 * ou * fi; float dp = (t - k * (.75 + .5 * l)) * (17.0 - fi * 3.5); pli += exp(-dp * dp) * (.62 - .13 * fi); pn.y += dp * exp(-dp * dp) * 1.0; }
	vec2 g2 = (e1.rg * 2.0 - 1.0) * mix(.35, 1.0, smoothstep(.02, .22, t)) * .85 + (e2.rg * 2.0 - 1.0) * .32; float bour = exp(-pow((t - .035) * 26.0, 2.0)); vec3 np = normalize(vec3(-g2.x + p.x * .34, -g2.y + sl * (-.55 + 1.5 * smoothstep(0.0, .06, t) - .75 * smoothstep(.06, .5, t)) + pn.y * sl * .7 + p.y * .25, 1.15));
	vec3 lu = normalize(vec3(-.50, .62, .42)); float ra = max(dot(np, lu), 0.0); float sp = pow(max(dot(np, normalize(lu + vec3(0, 0, 1))), 0.0), 26.0); float loin = exp(-t * 2.1) * smoothstep(2.3, .7, length(p * vec2(.72, 1.0))); vec3 pe = mix(vec3(.030, .027, .031), vec3(.165, .140, .135), e1.b) * (1.0 - .72 * pli) * (.6 + .8 * textureLod(bruit, p * .7, nb).r);
	// La lumière de l'iris lèche le bord des paupières
	float di = smoothstep(.02, .55, ou) * exp(-t * 6.5) * exp(-p.x * p.x * 1.1); vec3 ne = normalize(vec3(-p.x * .5, -sg, .45)); float rl = max(dot(np, ne), 0.0); sk = pe * (vec3(.76, .84, 1.0) * ra * 4.2 * loin + vec3(.90, .93, 1.0) * rl * di * 6.0) + vec3(.66, .74, .92) * sp * e1.b * loin * .42 * (1.0 - pli); sk += pe * vec3(.50, .55, .66) * loin * (.10 + .30 * smoothstep(.0, .6, ou)); sk *= mix(.35, 1.0, smoothstep(0.0, .035, t));
	sk *= ap; float fen = exp(-abs(p.y - lig) * 60.0) * smoothstep(.95, .2, abs(p.x)) * smoothstep(.0, .05, x) * (1.0 - smoothstep(.05, .20, x)); sk += vec3(.80, .88, 1.0) * fen * .7;
	}
	vec3 col = mix(sk, gl, dedans); col *= smoothstep(cadre.x, cadre.x * .62, abs(p.x)) * smoothstep(cadre.y, cadre.y * .66, abs(p.y)); float gr2 = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5); col += (gr2 - .5) * .0035 * ap; ALBEDO = max(col, 0.0) * (1.0 - voile); ALPHA = clamp(smoothstep(cadre.x, cadre.x * .6, abs(p.x)) * smoothstep(cadre.y, cadre.y * .6, abs(p.y)) * ap, 0.0, 1.0);
}
