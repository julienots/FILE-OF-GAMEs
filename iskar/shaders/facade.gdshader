shader_type spatial;
// Façades : UV en mètres (périmètre, hauteur). INSTANCE_CUSTOM = (style, graine, dégâts, -). COLOR.r : 0 façade, 0.5 corniche, 1 toiture.
// Pierre, brique ou béton photographiés ; fenêtres en retrait (tableau, ombre du soleil), pièces derrière la vitre, ciel dans les reflets.
#include "ciel.gdshaderinc"
uniform sampler2DArray matieres : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray reliefs : filter_linear_mipmap, repeat_enable;
uniform sampler2D enseignes : filter_linear_mipmap, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform float nuit;
varying vec4 cu;
varying vec3 co;
varying vec2 m;
varying float bas;
varying flat vec2 gr;
varying vec3 wn;
varying vec3 wp;
void vertex(){ cu = INSTANCE_CUSTOM; co = COLOR.rgb; m = UV; bas = VERTEX.y; gr = vec2(floor(cu.g * 97.0), floor(cu.g * 991.0)); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
float h2(vec2 p){ vec3 q = fract(vec3(p.xyx + gr.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec3 reflet(vec3 r, float s){ // au-dessus : le ciel ; en dessous : la rue d'en face
	vec3 c = ciel_photo(vec3(r.x, max(r.y, 0.0), r.z)) * (1.0 - nuit * 0.9) + vec3(0.02, 0.028, 0.045) * nuit; c = mix(c, vec3(dot(c, vec3(0.33))) * 0.45, ciel_mix.w);
	float az = atan(r.x, r.z); float ligne = 0.10 + 0.22 * fract(sin(floor(az * 7.0 + s * 3.0) * 78.23) * 437.5); return mix(c, ciel_ho.rgb * vec3(0.20, 0.21, 0.23), smoothstep(ligne + 0.012, ligne - 0.012, r.y)); }
void fragment(){
	float s = floor(cu.r * 5.0 + 0.5); vec3 n = normalize(wn), V = normalize(CAMERA_POSITION_WORLD - wp); if (dot(n, V) < 0.0) n = n;
	vec3 T = normalize(vec3(n.z, 0.0, -n.x) + vec3(1e-5, 0.0, 0.0)); vec3 dwx = dFdx(wp), dwy = dFdy(wp); vec2 dmx = dFdx(m), dmy = dFdy(m); float sens = (dot(dwx, T) * dmx.x + dot(dwy, T) * dmy.x) < 0.0 ? -1.0 : 1.0; T *= sens;
	vec3 up = vec3(0.0, 1.0, 0.0); float dist = length(VERTEX);
	bool verre = s > 0.5 && s < 1.5 || s > 4.5;
	float la = s < 0.5 ? 8.0 : s < 1.5 ? 9.0 : s < 2.5 ? 8.0 : s < 3.5 ? 7.0 : 9.0; float ta = la == 8.0 ? 3.2 : la == 7.0 ? 2.6 : 4.0;
	vec3 mt = s < 0.5 ? vec3(1.05, 0.96, 0.84) : s < 1.5 ? vec3(0.42, 0.46, 0.52) : s < 2.5 ? vec3(1.55, 1.50, 1.38) : s < 3.5 ? mix(vec3(0.90, 0.95, 1.0), vec3(1.05, 1.25, 1.20), step(0.5, fract(cu.g * 5.7))) : s < 4.5 ? vec3(1.05, 1.06, 1.08) : vec3(0.30, 0.30, 0.32);
	mt *= 0.80 + 0.42 * fract(cu.g * 7.31);
	vec2 um = m / ta + gr * 0.37; vec4 tm; vec3 tn; float g = texture(bruit, m * vec2(0.021, 0.012) + gr * 0.13).r, coul = texture(bruit, vec2(m.x * 0.11, m.y * 0.008) + gr * 0.31).r;
	vec3 c; float met = 0.0, ro; vec3 em = vec3(0.0), nl = vec3(0.0); float ao = 1.0;
	if (co.r < 0.25) {
		tm = textureGrad(matieres, vec3(um.x, -um.y, la), vec2(dmx.x, -dmx.y) / ta, vec2(dmy.x, -dmy.y) / ta); tn = textureGrad(reliefs, vec3(um.x, -um.y, la), vec2(dmx.x, -dmx.y) / ta, vec2(dmy.x, -dmy.y) / ta).rgb;
		vec3 mur = tm.rgb * mt * (0.82 + 0.36 * g) * mix(1.0, 0.72, smoothstep(0.52, 0.78, coul) * 0.8) * mix(0.62, 1.0, smoothstep(0.0, 7.0, bas)); c = mur; ro = tm.a; nl = vec3(tn.xy * 2.0 - 1.0, 0.0); ao = tn.b;
		float bay = verre ? 1.6 : 3.0, et = 3.6; bool rdc = m.y < 4.6;
		vec2 ta2 = rdc ? vec2(verre ? 6.4 : 6.0, 4.6) : vec2(bay, et); vec2 q = rdc ? m / ta2 : vec2(m.x, m.y - 4.6) / ta2; vec2 id = floor(q), f = fract(q); vec2 fw = (abs(dmx) + abs(dmy)) / ta2 + 0.0001;
		vec2 a = verre ? vec2(0.045, 0.10) : vec2(0.27, 0.20), b2 = verre ? vec2(0.955, 0.97) : vec2(0.73, 0.84); if (rdc) { a = vec2(0.06, 0.09); b2 = vec2(0.94, 0.74); }
		float loin = clamp(max(fw.x, fw.y) * 1.8 - 0.1, 0.0, 1.0);
		vec2 wv = smoothstep(a - fw, a + fw, f) * (1.0 - smoothstep(b2 - fw, b2 + fw, f)); float v = mix(wv.x * wv.y, (b2.x - a.x) * (b2.y - a.y), loin);
		// Tableau : la vitre est en retrait de p mètres
		vec2 tl = (b2 - a) * ta2, pos = (f - a) * ta2; vec3 vt = vec3(dot(V, T), V.y, max(dot(V, n), 0.06)); vec3 st = vec3(dot(soleil, T), soleil.y, dot(soleil, n)); float p = verre ? 0.07 : rdc ? 0.45 : 0.24;
		vec2 gp = pos - vt.xy / vt.z * p * (1.0 - loin); vec2 de = max(-gp, gp - tl); float tab = step(0.0, max(de.x, de.y)) * v * (1.0 - loin); vec2 gq = clamp(gp, vec2(0.0), tl);
		float omb = 1.0; if (st.z > 0.02) { vec2 sp = gq + st.xy / st.z * p; vec2 sd = max(-sp, sp - tl); omb = 1.0 - smoothstep(-0.015, 0.015, max(sd.x, sd.y)) * (1.0 - loin); }
		float al = h2(id + 3.0), ri = h2(id + 9.0), r3 = h2(id + 31.0); float gomme = smoothstep(0.45, 0.95, loin); al = mix(al, 0.40 + 0.2 * step(0.5, h2(floor(id / 5.0))), gomme); ri = mix(ri, 0.5, gomme); r3 = mix(r3, 0.3, gomme); vec2 u = gq / tl;
		// Menuiseries
		float ep = verre ? 0.03 : 0.055; float cad = max(step(gq.x, ep) + step(tl.x - gq.x, ep), step(gq.y, ep) + step(tl.y - gq.y, ep)); cad = max(cad, verre ? 0.0 : step(abs(gq.x - tl.x * 0.5), ep * 0.55)); if (!verre && !rdc) cad = max(cad, step(abs(u.y - 0.68), ep * 0.45 / tl.y)); if (rdc) cad = max(cad, step(abs(u.x - 0.33), 0.012) + step(abs(u.x - 0.67), 0.012)); cad = min(cad, 1.0) * (1.0 - loin) * (1.0 - tab);
		vec3 bois = s < 0.5 ? vec3(0.62, 0.60, 0.55) : s < 2.5 ? vec3(0.10, 0.11, 0.12) : s < 3.5 ? vec3(0.55, 0.54, 0.50) : vec3(0.16, 0.17, 0.18);
		// Pièce derrière la vitre
		float lum = step(0.52 - 0.15 * float(rdc), al); vec3 cl = mix(vec3(1.0, 0.66, 0.36), vec3(0.74, 0.86, 1.0), step(verre ? 0.35 : 0.86, ri)) * (0.45 + 0.75 * r3);
		vec3 pi = vec3(0.045, 0.05, 0.055); vec3 pil = cl * 0.55;
		if (loin < 0.7 && dist < 130.0) {
			vec3 rd = vec3(-vt.xy, vt.z); vec2 di = vec2(rd.x > 0.0 ? tl.x + 0.5 - gq.x : gq.x + 0.5, rd.y > 0.0 ? tl.y + 0.35 - gq.y : gq.y + 0.7) / max(abs(rd.xy), vec2(0.001)); float dz = 4.2 / rd.z; float tt = min(min(di.x, di.y), dz); vec3 hp = vec3(gq, 0.0) + rd * tt; float fz = hp.z / 4.2;
			vec3 tint = mix(vec3(0.55, 0.50, 0.42), mix(vec3(0.42, 0.47, 0.50), vec3(0.56, 0.38, 0.28), r3), ri); vec3 k;
			if (rdc && tt != di.y && h2(vec2(id.x, 88.0)) < 0.62) { // boutique : rayonnages garnis
				vec2 sh = vec2((tt == dz ? hp.x : hp.z) / 0.24, hp.y / 0.50), sf = fract(sh), si = floor(sh); float hb = h2(si + id * 7.0 + 0.5), hd = h2(si * 1.7 + 3.0); vec3 ar = hd < 0.2 ? vec3(0.50, 0.19, 0.13) : hd < 0.4 ? vec3(0.72, 0.62, 0.42) : hd < 0.6 ? vec3(0.18, 0.30, 0.42) : hd < 0.8 ? vec3(0.80, 0.78, 0.72) : vec3(0.24, 0.36, 0.20);
				float et_ = step(sf.y, 0.30 + 0.50 * hb) * step(0.10, sf.x) * step(sf.x, 0.92) * step(0.25, hb) * step(hp.y, 2.4) * (1.0 - smoothstep(18.0, 45.0, dist)); k = mix(tint * 1.25, ar, max(et_, 0.35 * smoothstep(18.0, 45.0, dist))); k *= 1.0 - 0.55 * step(0.93, sf.y) * step(hp.y, 2.6); }
			else if (tt == dz) { k = tint; vec2 h = hp.xy; k *= 1.0 - 0.6 * step(abs(h.x - tl.x * (0.2 + 0.6 * r3)), 0.42) * step(h.y, 1.55) * step(0.4, al); k = mix(k, vec3(0.30, 0.18, 0.10), step(abs(h.x - tl.x * ri), 0.35) * step(abs(h.y - 1.5), 0.24) * step(0.5, r3)); }
			else if (tt == di.y) k = rd.y > 0.0 ? vec3(0.75) + 2.5 * step(abs(hp.x - tl.x * 0.5), 0.25) * step(abs(fz - 0.45), 0.16) * lum * max(nuit, float(rdc)) : vec3(0.26, 0.17, 0.10);
			else if (tt != dz) k = tint * 0.85;
			pi = k * mix(0.30, 0.055, sqrt(fz)); pil = k * cl * (1.25 - 0.55 * fz); }
		float rid = verre ? 0.0 : step(0.35, r3); float ed = 0.10 + 0.22 * fract(r3 * 9.7); float pli = 0.72 + 0.28 * sin(u.x * tl.x * 46.0); float ri_ = rid * max(step(u.x, ed), step(1.0 - ed, u.x)) * float(!rdc); vec3 tis = mix(vec3(0.62, 0.59, 0.53), vec3(0.45, 0.30, 0.24), step(0.8, al)) * pli; pi = mix(pi, tis * 0.40, ri_); pil = mix(pil, tis * cl * 0.7, ri_);
		float sto = step(0.72, ri) * (rdc ? 0.0 : 1.0); float hs = 1.0 - 0.75 * fract(ri * 13.7); float st_ = sto * step(hs, u.y); vec3 la_ = vec3(0.62, 0.61, 0.57) * (0.78 + 0.22 * step(0.4, fract(gq.y * 18.0))); la_ = mix(la_, vec3(0.55), smoothstep(20.0, 45.0, dist)); pi = mix(pi, la_ * 0.45, st_); pil = mix(pil, la_ * cl * 0.55, st_);
		// Reflet : vitres légèrement voilées
		vec3 nv = normalize(n + (T * (h2(id + 41.0) - 0.5) + up * (h2(id + 47.0) - 0.5)) * 0.045 * (1.0 - gomme) + T * (texture(bruit, m * 0.09).r - 0.5) * 0.02); vec3 rf = reflect(-V, nv); float fr = mix(verre ? 0.30 : 0.10, 1.0, pow(1.0 - clamp(dot(nv, V), 0.0, 1.0), 4.0)); vec3 re = reflet(rf, cu.g * 9.0); vec3 tv = s > 4.5 ? vec3(0.70, 0.62, 0.55) : s > 0.5 && s < 1.5 ? vec3(0.72, 0.88, 1.0) : vec3(0.95);
		if (rdc) { pi = pi * 1.6 + pil * 0.30 * step(0.25, al); } vec3 vit = pi * (1.0 - fr) * mix(0.35, 1.0, 1.0 - nuit); vec3 ev = re * tv * fr * 0.92 + pil * (lum * nuit * 0.85 + (rdc ? 0.42 * step(0.16, al) * (1.0 - nuit) : 0.0)) * (1.0 - fr); float so = pow(max(dot(rf, soleil), 0.0), 500.0) * ciel_mix.x; ev += vec3(1.0, 0.9, 0.75) * so * 3.0;
		vec3 cg = mix(vit, bois * mix(0.42, 1.0, omb), cad); vec3 mj = mur * (de.y > de.x ? (gp.y > 0.0 ? 0.42 : 1.05) : 0.72) * mix(0.55, 1.0, step(0.0, st.z)); cg = mix(cg, mj, tab); float vi = v * (1.0 - cad) * (1.0 - tab);
		if (!rdc && !verre) { // appui, linteau, coulure sous l'appui
			float ap = step(a.y * et - 0.12, f.y * et) * step(f.y * et, a.y * et) * step(a.x * bay - 0.08, f.x * bay) * step(f.x * bay, b2.x * bay + 0.08) * (1.0 - loin); float li = step(b2.y * et, f.y * et) * step(f.y * et, b2.y * et + 0.22) * step(a.x * bay - 0.10, f.x * bay) * step(f.x * bay, b2.x * bay + 0.10) * (1.0 - loin) * step(2.5, s) * step(s, 3.5);
			float cs = smoothstep(a.y, 0.02, f.y) * step(f.y, a.y) * step(a.x, f.x) * step(f.x, b2.x) * smoothstep(0.35, 0.65, texture(bruit, vec2(m.x * 0.4, id.y * 0.37)).r); c = mix(c, vec3(0.42, 0.40, 0.36) * mix(0.6, 1.15, float(ap > 0.0)), max(ap, li)); c *= 1.0 - 0.32 * cs * (1.0 - loin); nl *= 1.0 - max(ap, li); float od = smoothstep(a.y * et - 0.24, a.y * et - 0.12, f.y * et) * step(f.y * et, a.y * et - 0.12) * step(a.x * bay - 0.08, f.x * bay) * step(f.x * bay, b2.x * bay + 0.08); c *= 1.0 - 0.45 * od * (1.0 - loin); }
		if (s < 0.5 || s > 1.5 && s < 2.5) { float ba = abs(fract((m.y - 4.6) / et + 0.02) - 0.02); float b_ = step(4.4, m.y) * smoothstep(0.045, 0.035, ba) * (1.0 - loin); c = mix(c, mur * 1.22, b_); }
		c = mix(c, cg, v); em = ev * vi; ro = mix(ro, 0.08, vi); nl *= 1.0 - v; ao = mix(ao, 1.0, v);
		if (rdc) { // boutiques : enseigne, vitrine, store de toile
			float hc = h2(vec2(id.x, 5.0)), bo = step(0.40, h2(vec2(id.x, 77.0))); vec3 ce = hc < 0.25 ? vec3(0.42, 0.06, 0.045) : hc < 0.45 ? vec3(0.04, 0.15, 0.11) : hc < 0.62 ? vec3(0.50, 0.33, 0.12) : hc < 0.80 ? vec3(0.05, 0.09, 0.20) : vec3(0.42, 0.40, 0.36);
			float en = step(0.785, f.y) * step(f.y, 0.93) * step(0.05, f.x) * step(f.x, 0.95) * bo; vec2 lt = vec2((f.x - 0.5) * sens / 0.72 + 0.5, (f.y - 0.80) / 0.115); vec2 ca = vec2(floor(h2(vec2(id.x, 60.0)) * 4.0), floor(h2(vec2(id.x, 61.0)) * 8.0)); vec2 lb = clamp(lt, 0.0, 1.0); float le = textureGrad(enseignes, (ca + vec2(lb.x, 1.0 - lb.y)) / vec2(4.0, 8.0), dmx / ta2 * vec2(0.34, 1.0), dmy / ta2 * vec2(0.34, 1.0)).r * step(0.0, lt.y) * step(lt.y, 1.0);
			c = mix(c, mix(ce, vec3(0.80, 0.76, 0.66), le), en); ro = mix(ro, 0.45, en); nl *= 1.0 - en; em += mix(ce * 0.4, vec3(1.0, 0.85, 0.6), le) * en * nuit * 0.8;
			float sb = step(m.y, 0.42) * (1.0 - v); c = mix(c, vec3(0.16, 0.155, 0.15), sb); }
	} else if (co.r < 0.75) { tm = texture(matieres, vec3(m / 3.0, verre ? 9.0 : 8.0)); c = tm.rgb * (verre ? vec3(0.42, 0.44, 0.48) : mix(vec3(1.05, 1.0, 0.92), mt, 0.4)) * (0.85 + 0.3 * g); ro = tm.a; if (co.g > 0.9) { float lv = step(0.42, fract(m.y / 0.55)); c *= mix(0.35, 1.0, lv); em = vec3(1.0, 0.52, 0.22) * (1.0 - lv) * (0.05 + nuit * 1.8); } }
	else { if (co.g > 0.5) { float jt = smoothstep(0.03, 0.0, abs(fract(m.x / 0.62) - 0.5) - 0.46); c = vec3(0.115, 0.125, 0.14) * (0.75 + 0.5 * g) * mix(0.55, 1.0, jt); ro = 0.42; met = 0.4; } else { vec2 ut = wp.xz / 3.0; tm = texture(matieres, vec3(ut, 11.0)); c = tm.rgb * (0.75 + 0.5 * g); ro = 0.92; } }
	em += c * vec3(1.0, 0.62, 0.30) * nuit * (0.62 * exp(-bas * 0.16) + 0.045);
	float dg = cu.b; if (dg > 0.01) { float k = smoothstep(0.02, -0.02, texture(bruit, m * 0.045 + gr * 0.17).r + 0.12 * texture(bruit, m * 0.31).r - 0.14 - dg * 0.62); c = mix(c, vec3(0.022, 0.020, 0.018), k * 0.88); em *= 1.0 - k; em += vec3(1.0, 0.28, 0.07) * k * smoothstep(0.62, 0.75, texture(bruit, m * 0.12 + 0.5).r) * (0.5 + 0.5 * sin(TIME * 7.0 + m.x)) * 0.9; ro = mix(ro, 0.95, k); }
	float fl = 1.0 - smoothstep(25.0, 90.0, dist); vec3 nm = normalize(n + (T * nl.x + up * nl.y) * fl * 0.9);
	NORMAL = normalize((VIEW_MATRIX * vec4(nm, 0.0)).xyz); ALBEDO = c * mix(0.62, 1.0, co.b) * mix(1.0, ao, 0.6); AO = mix(0.75, 1.0, co.b); EMISSION = em; ROUGHNESS = ro; METALLIC = met; SPECULAR = 0.4;
}
