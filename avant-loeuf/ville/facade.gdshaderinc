// Façade ou matière simple. La travée : dessin composé (fac_col, A : recouvrement du mur), relief, V : bois peint à teinter, A : vitre.
uniform vec4 baie[16];                                          // ouverture de chaque type : demi-largeur, bas, haut (parts de la travée), profondeur du tableau (m)
const vec3 BOIS[8] = {vec3(0.80, 0.80, 0.76), vec3(0.62, 0.70, 0.70), vec3(0.30, 0.42, 0.36), vec3(0.34, 0.42, 0.52), vec3(0.42, 0.22, 0.18), vec3(0.70, 0.66, 0.54), vec3(0.24, 0.30, 0.26), vec3(0.52, 0.42, 0.30)};
vec3 facade(vec2 uv, vec2 ta, vec3 o, float dist, vec2 dx, vec2 dy) {
	vec3 N = normalize(wn), T = abs(N.y) > 0.98 ? vec3(1.0, 0.0, 0.0) : normalize(vec3(N.z, 0.0, -N.x)), B = cross(N, T); vec3 a, n, v = vec3(dot(-o, T), dot(-o, B), -dot(-o, N)); float br = 0.0, oc = ao;
	vec4 g = texture(bruit, vec2(dot(rep.xz, vec2(0.71, 0.70)) * 0.07, rep.y * 0.019)), gg = texture(bruit, rep.xz * 0.013 + rep.y * 0.017);
	bool trav = c0.z >= 0.0; vec2 mu = trav ? vec2(dot(rep, T), rep.y) / (c0.y < 0.5 ? 2.88 : (c0.y < 3.5 ? 2.2 : (c0.y < 4.5 ? 1.6 : 3.0))) : uv;
	mu.y = trav ? -mu.y : -mu.y;
	a = texture(mur_col, vec3(mu, c0.y)).rgb; n = texture(mur_nor, vec3(mu, c0.y)).rgb; float ru = n.b; vec2 pn = (n.rg - 0.5) * 2.0;
	a *= teinte; if (c0.y == 8.0) br = 0.35 * (1.0 - ru); else if (c0.y == 7.0) br = 0.12; else if (c0.y == 10.0) br = 0.25;
	// Patine : grandes nappes, coulures, pied sali par la rue
	float sale = clamp(c0.w * (0.45 + 1.1 * g.g) + 0.10 * (1.0 - smoothstep(0.0, 3.0, rep.y - pied.y)), 0.0, 1.0); a *= 0.84 + 0.24 * gg.b + 0.10 * (g.r - 0.5); a = mix(a, a * vec3(0.46, 0.42, 0.37), sale * 0.62);
	vec3 lum = vec3(0.0);
	if (!trav && abs(N.y) < 0.3 && c0.y > 0.5 && c0.y < 4.5 && dist < 260.0) {      // pignon aveugle : conduits de fumée, enduit tombé, vieille réclame, lierre
		float x = dot(rep - pied.xyz, T), y = rep.y - pied.y, s = h1(vec2(c0.x, floor(N.x * 3.0 + 9.0))); float grand = smoothstep(5.0, 7.0, pied.w);
		float xs = x + 0.35 * sin(y * 0.33 + s * 9.0); float co = floor(xs / 2.7); float cx = abs(fract(xs / 2.7) - 0.5) * 2.7; float con = step(0.45, h1(vec2(co, c0.x + 3.0))) * grand * smoothstep(2.0 + 5.0 * h1(vec2(co, c0.x)), 9.0, y);
		a *= 1.0 - con * (0.42 * (1.0 - smoothstep(0.10, 0.24, cx)) + 0.22 * (1.0 - smoothstep(0.02, 0.10, abs(cx - 0.26)))); a = mix(a, a * vec3(0.40, 0.36, 0.33), con * (1.0 - smoothstep(0.0, 0.6, cx)) * smoothstep(0.45, 0.75, g.r) * 0.8);
		float tr = smoothstep(0.66, 0.69, gg.g * 0.55 + texture(bruit, vec2(x, y) * 0.11 + s).r * 0.45); if (c0.y < 2.5) { a = mix(a, texture(mur_col, vec3(vec2(x, -y) / 1.6, 4.0)).rgb * 0.85, tr * grand); a *= 1.0 - 0.3 * tr * (1.0 - tr) * 4.0; }
		if (s > 0.62 && pied.w > 11.0) { vec2 e = vec2(x / 8.0 + 0.5, (y - pied.w * 0.52) / 1.9 + 0.5), bd = abs(e - 0.5) * vec2(8.0, 1.9); float cadre = max(bd.x - 4.6, bd.y - 1.5); if (cadre < 0.0) { float us = 0.35 + 0.65 * smoothstep(0.30, 0.62, texture(bruit, vec2(x, y) * 0.14).g); vec3 fo = mix(vec3(0.70, 0.62, 0.42), vec3(0.24, 0.36, 0.42), step(0.5, fract(s * 31.0))); if (cadre > -0.12) fo *= 0.5; a = mix(a, fo, 0.62 * us); if (e.x > 0.0 && e.x < 1.0 && e.y > 0.0 && e.y < 1.0) { vec3 t = texture(enseignes, vec2(e.x, (floor(fract(s * 57.0) * 15.99) + 1.0 - e.y) / 16.0)).rgb; a = mix(a, t, 0.68 * us); } } }
		float li = texture(bruit, vec2(x * 0.09 + s * 5.0, y * 0.05)).b * 1.1 + 0.25 * g.r - y / (7.0 + 9.0 * s) - 0.30 * step(s, 0.55); if (li > 0.30) { vec4 f1 = texture(bruit, vec2(x, y) * 0.9), f2 = texture(bruit, vec2(x, y) * 2.3 + 0.4); a = vec3(0.10, 0.155, 0.055) * (0.45 + 1.1 * f2.r) * (0.7 + 0.6 * f1.g); pn += (f2.gb - 0.5) * 1.6; oc *= 0.7 + 0.3 * f1.r; }
	}
	if (trav) {
		int k = int(c0.z); vec2 cel = floor(uv), f = fract(uv); float id = h1(cel + c0.x * 0.37), id2 = h1(cel.yx * 1.7 + c0.x); vec4 ba = baie[k]; vec2 m = vec2((f.x - 0.5) * ta.x, f.y * ta.y);
		// Tableau de la fenêtre : le rayon entre dans l'ouverture et touche le fond, une joue, l'appui ou le linteau
		vec2 m2 = m; float joue = 0.0; ba.xyz *= vec3(ta.x, ta.y, ta.y); float dl = ba.x;
		if (ba.w > 0.0 && dist < 160.0 && abs(m.x) < dl && m.y > ba.y && m.y < ba.z) {
			float vz = max(v.z, 0.05); vec2 p = m + v.xy / vz * ba.w; vec2 b0 = vec2(-dl, ba.y), b1 = vec2(dl, ba.z); vec2 tt = vec2(v.x > 0.0 ? (b1.x - m.x) / max(v.x, 1e-4) : (m.x - b0.x) / max(-v.x, 1e-4), v.y > 0.0 ? (b1.y - m.y) / max(v.y, 1e-4) : (m.y - b0.y) / max(-v.y, 1e-4)); float tm = min(tt.x, tt.y), tf = ba.w / vz;
			if (tm < tf) { joue = 1.0; vec3 nj = tt.x < tt.y ? -T * sign(v.x) : -B * sign(v.y); a = texture(mur_col, vec3((m + v.xy * tm + v.z * tm) * 0.5, 12.0)).rgb * teinte * (tt.y < tt.x && v.y < 0.0 ? 0.95 : 0.8); N = nj; T = vec3(0.0); B = vec3(0.0); pn = vec2(0.0); oc *= mix(0.9, 0.55, tm * vz / ba.w); br = 0.0; }
			else { m2 = p; oc *= 0.80; }
		}
		if (joue < 0.5) {
			vec2 q = vec2(m2.x / ta.x + 0.5, m2.y / ta.y); bool mir = fract(id * 17.0) > 0.5 && k != 3 && k != 4 && k != 9; if (mir) q.x = 1.0 - q.x; q.y = 1.0 - q.y;
			vec4 c = textureGrad(fac_col, vec3(q, float(k)), dx, dy); vec4 r = textureGrad(fac_nor, vec3(q, float(k)), dx, dy); float vit = r.a, pei = r.b; vec2 rn = (r.rg - 0.5) * 2.0; if (mir) rn.x = -rn.x;
			vec3 tb = BOIS[int(h1(vec2(c0.x, float(k > 2 && k < 5 ? int(cel.x / 2.0) : 0))) * 7.99)]; vec3 cc = c.rgb * mix(mix(vec3(1.0), teinte, 0.8), tb * 1.35, pei);
			a = mix(a, cc, c.a); pn = mix(pn, vec2(0.0), c.a * 0.85) + rn; br = max(br, pei * 0.12);
			if (k == 3 || k == 4) { vec2 en = vec2(m.x / 2.36 + 0.5, (m.y / ta.y * 4.2 - 3.07) / 0.45); if (en.x > 0.0 && en.x < 1.0 && en.y > 0.0 && en.y < 1.0) { float li = floor(h1(vec2(c0.x, floor(cel.x / 2.0))) * 15.99); a = textureLod(enseignes, vec2(en.x, (li + 1.0 - en.y) / 16.0), max(0.0, log2(dist / 4.0))).rgb * 1.3; } }
			// Vitre : pièce, rideaux, lampe, reflet
			if (vit > 0.02) {
				float casse = step(id2, et.z); float ecl = texture(bruit, m2 * 0.45 + id * 7.0).r + 0.35 * (1.0 - smoothstep(0.0, 0.55, abs(m2.x) / max(dl, 0.1))); float troue = casse * smoothstep(0.50, 0.53, ecl); float allu = step(h1(cel * 3.1 + c0.x * 0.71), k == 3 || k == 4 || k == 14 ? 0.8 : 0.42) * nuit * et.w;
				vec3 pc; float ri = 0.0; float bp = k == 3 || k == 4 || k == 14 ? 3.6 : 3.2;
				if (finesse > 0.5 && dist < 90.0) { float pr; vec4 p = piece(clamp(vec2(m2.x + ta.x * 0.5, m2.y), vec2(0.02), ta - 0.02), v, vec3(ta, bp), id, pr); pc = p.rgb * mix(0.34, 0.10, pr); lum = p.rgb * vec3(1.0, 0.62, 0.30) * mix(0.75, 1.15, pr) * allu; }
				else { pc = vec3(0.035, 0.032, 0.03); lum = vec3(1.0, 0.64, 0.32) * (0.45 + 0.75 * id) * allu; }
				if (k < 3 || (k > 5 && k < 13)) { float ouv = dl * (0.25 + 0.7 * id), pl = 0.80 + 0.20 * sin(m2.x * 46.0 + 2.0 * sin(m2.y * 3.0 + id * 9.0)); ri = smoothstep(ouv - 0.02, ouv + 0.03, abs(m2.x)) * step(0.2, id2) * (1.0 - troue); vec3 ti = mix(vec3(0.62, 0.59, 0.52), 0.35 + 0.4 * vec3(id, id2, fract(id * 5.0)), step(0.72, fract(id * 11.0))); pc = mix(pc, ti * pl * 0.42, ri); lum = mix(lum, ti * pl * vec3(1.0, 0.66, 0.36) * 0.55 * allu, ri); }
				pc *= ambiante(N) * oc + reverbere(wp, wn) * 0.3; vec3 nv = normalize(N + (T * (id - 0.5) + B * (id2 - 0.5)) * 0.05); vec3 rf = reflect(-o, nv); float toits = 0.16 + 0.10 * texture(bruit, vec2(atan(rf.x, rf.z) * 0.9, 0.3 + c0.x * 0.01)).r; vec3 refl = mix(l_cote * vec3(0.30, 0.28, 0.24) + l_dir_c * vec3(0.16, 0.14, 0.11) * smoothstep(-0.3, 0.4, -dot(wn, l_dir)), ciel_vu(rf), smoothstep(toits - 0.02, toits + 0.02, rf.y));
				float fr = 0.07 + 0.93 * pow(1.0 - max(dot(o, nv), 0.0), 4.5); fr = max(fr, 0.20); vec3 sol = l_dir_c * pow(max(dot(rf, l_dir), 0.0), 900.0) * 14.0 * (nuit < 0.5 ? soleil_vu(wp, wn) : 0.0);
				vec3 vv = pc * (1.0 - fr) + refl * fr + sol; vv = mix(vv, pc * 0.7, troue); vv += lum * (1.0 - 0.3 * fr);
				vec3 mu_ = eclaire(a * 0.60, normalize(N + T * pn.x + B * pn.y), wn, wp, o, oc, br); return mix(mu_, vv, vit);
			}
		}
	}
	float mo = smoothstep(0.35, 0.85, N.y) * smoothstep(0.56, 0.74, gg.r * 0.7 + g.a * 0.3) * (c0.y == 6.0 ? 0.6 : (c0.y == 7.0 ? 0.3 : 0.0)); a = mix(a, vec3(0.13, 0.14, 0.05) * (0.7 + 0.6 * g.b), mo);
	if (N.y > 0.4) { a *= 1.0 - 0.25 * wet; br = max(br, wet * 0.3); }
	a *= c0.y == 8.0 ? 0.40 : 0.60; if (c0.y == 8.0) { a = mix(a, vec3(dot(a, vec3(0.33))) * vec3(0.97, 1.0, 1.04), 0.55); br *= 0.6; }
	return eclaire(a, normalize(N + (T * pn.x + B * pn.y) * mix(1.1, 0.5, smoothstep(30.0, 150.0, dist))), wn, wp, o, oc, br) ;
}
