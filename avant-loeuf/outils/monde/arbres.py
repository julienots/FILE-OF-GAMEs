"""Arbres, haies et leur semis. python3 outils/monde/arbres.py <projet> <dossier brut>
matieres/feuillage.png (rameaux dessinés), matieres/arbres.glb (près, milieu), matieres/arbres.json (emplacements).
COLOR.rgb teinte / 1,6, COLOR.a part de ciel ; UV rameau ou écorce ; UV2.x souplesse, UV2.y 0 feuille, 1 écorce, 2 pomme."""
import sys, math, json, os
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
import bpy
P_, BRUT = sys.argv[1], sys.argv[2]; R = np.random.default_rng(5); u = lambda a, b: float(R.uniform(a, b)); V = lambda *a: np.array(a, float)
def nor(v): return v / max(np.linalg.norm(v), 1e-9)
def pas01(t): t = min(1, max(0, t)); return t * t * (3 - 2 * t)

# ---------- rameaux : 4 cases de 512, dessinées en 1024 ----------
S = 1024
def feuille(d, p, a, L, w, c, ner):
	"""Limbe denté, dégradé du pétiole à la pointe, deux moitiés inégalement éclairées, nervures fines."""
	co, si = math.cos(a), math.sin(a); f = lambda t, k: (p[0] + co * t * L - si * k * w, p[1] + si * t * L + co * k * w); g = lambda m, x=0.: tuple(int(max(0, min(255, v * m * (1 + x * q)))) for v, q in zip(c, (.9, .25, -.6))) + (255,)
	larg = lambda t: .5 * math.sin(math.pi * min(1, max(0, t)) ** .78) ** .82; N = 11; jau = u(-.02, .11); cb = u(-.05, .05)
	for sg, cl in ((1, 1.12), (-1, .84)):
		B = [f(0, 0)]
		for i in range(1, N): t = i / N; B += [f(t - .018, sg * larg(t) * .90 + cb * t), f(t + .012, sg * larg(t) * 1.02 + cb * t)]
		B.append(f(1, cb)); d.polygon(B + [f(.5, cb * .5)], fill=g(cl))
		for i in range(6):   # intervalles entre nervures : bombés, donc clairs au milieu
			t = .10 + .14 * i; k = larg(t + .10); d.polygon([f(t + .03, sg * .03), f(t + .17, sg * k * .80), f(t + .22, sg * k * .62), f(t + .13, sg * .03)], fill=g(cl * (1.10 + .10 * (i % 2)), jau))
	for i in range(6):
		t = .08 + .14 * i; k = larg(t + .13)
		for sg in (1, -1): d.line([f(t, 0), f(t + .07, sg * k * .45), f(t + .16, sg * k * .92)], fill=g(1.34 if sg > 0 else 1.10, .25), width=2)
	d.line([f(-.10, 0), f(.5, cb * .4), f(.97, cb)], fill=tuple(int(min(255, x * 1.12)) for x in ner) + (255,), width=4)
def rameau(L, w, pal, ouvre, br=(92, 70, 46), dense=.5):
	im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); F = []
	def brin(p, a, l, e, o):
		k = max(3, int(l / 46)); q = tuple(p)
		for i in range(k):
			a += u(-.16, .16); r = (q[0] + math.cos(a) * l / k, q[1] + math.sin(a) * l / k); d.line([q, r], fill=br + (255,), width=max(2, int(e * (1 - .7 * i / k)))); q = r
			if o == 0 and i > 0: brin(q, a + (1 if i % 2 else -1) * u(.5, 1.0), l * u(.42, .62) * (1 - .3 * i / k), e * .6, 1)
			if o or i > k * dense:
				for s in (-1, 1): F.append((q, a + s * u(.45, 1.35) * ouvre, u(.7, 1.1)))
		F.append((q, a + u(-.2, .2), 1.05))
	brin((S / 2, S - 6), -math.pi / 2, S * .74, 13, 0); F = [F[i] for i in R.permutation(len(F))]
	for i, (p, a, k) in enumerate(F): t = i / len(F); c = np.array(pal[int(R.integers(len(pal)))], float) * (.62 + .45 * t) * u(.9, 1.1); feuille(d, p, a, L * k, w * k, c, c * (1.28 if t > .4 else 1))
	return im
def sapin():
	im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
	def brin(p, a, l, e, o):
		k = int(l / 7); q = list(p)
		for i in range(k):
			a += u(-.02, .02); q[0] += math.cos(a) * 7; q[1] += math.sin(a) * 7; t = i / k
			if o == 0 and i % 9 == 4: s = 1 if (i // 9) % 2 else -1; brin(q, a + s * u(.75, 1.0), l * .52 * (1 - .75 * t) + 20, e * .5, 1); brin(q, a - s * u(.7, .95), l * .48 * (1 - .75 * t) + 16, e * .5, 1)
			for s in (-1, 1): g = u(.6, 1.15); b = a + s * u(.5, .95); m = 34 * (1 - .45 * t) * (1 if o else .8); d.line([tuple(q), (q[0] + math.cos(b) * m, q[1] + math.sin(b) * m)], fill=(int(62 * g), int(84 * g), int(48 * g), 255), width=4)
			d.ellipse([q[0] - e / 2, q[1] - e / 2, q[0] + e / 2, q[1] + e / 2], fill=(78, 58, 40, 255))
	brin((S / 2, S - 4), -math.pi / 2, S * .93, 9, 0); return im
C1 = [(104, 128, 52), (118, 140, 58), (92, 118, 48), (128, 142, 62)]; C2 = [(96, 124, 58), (110, 136, 64), (84, 112, 52), (122, 142, 66)]; C3 = [(116, 136, 60), (128, 146, 64), (100, 124, 54), (134, 148, 70)]
C4 = [(96, 118, 52), (112, 130, 56), (84, 106, 50), (126, 136, 62), (102, 124, 66)]
AT = Image.new('RGBA', (1024, 1024))
for i, im in enumerate([rameau(150, 62, C1, 1.0), rameau(118, 60, C2, 1.1), sapin(), rameau(92, 66, C4, 1.15, dense=.12)]):
	# Couleur étalée hors des feuilles, pour des bords propres à toutes les distances
	im = im.resize((512, 512), Image.BOX); a = np.asarray(im, np.float32) / 255; gr = gaussian_filter(R.normal(0, 1, (512, 512)), 1.1); gr2 = gaussian_filter(R.normal(0, 1, (512, 512)), 9); a = np.concatenate([np.clip(a[..., :3] * (1 + .07 * gr / gr.std() + .10 * gr2 / gr2.std())[..., None], 0, 1), a[..., 3:]], -1).astype(np.float32); al = a[..., 3:]; x = a[..., :3] * al; fond = x.sum((0, 1)) / al.sum(); r, rw = x.copy(), al.copy(); fl = gaussian_filter
	for s in (2, 6, 18, 50): bx = np.stack([fl(x[..., k], s) for k in range(3)], -1); bw = fl(al[..., 0], s)[..., None]; m = np.clip(1 - rw, 0, 1); r = r + m * bx; rw = rw + m * bw
	c = np.where(rw > 1e-3, r / np.maximum(rw, 1e-3), fond); AT.paste(Image.fromarray((np.clip(np.concatenate([c, al], -1), 0, 1) * 255).astype(np.uint8)), ((i % 2) * 512, (i // 2) * 512))
AT.save(P_ + '/matieres/feuillage.png')

# ---------- maillages ----------
M = {}
class Me:
	def __init__(s, n): s.v, s.n, s.c, s.t, s.k, s.f = [], [], [], [], [], []; M[n] = s
	def quad(s, P, N, C, T, K):
		k = len(s.v)
		for i in range(4): s.v.append(P[i]); s.n.append(nor(N[i])); s.c.append(C[i]); s.t.append(T[i]); s.k.append(K[i])
		s.f += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
	def tube(s, pts, ray, cot, c, a0=1., souple=(0, 0)):
		"""Tronc ou branche : anneaux le long d'une ligne, écorce à l'échelle."""
		k = len(s.v); L = 0; n = len(pts)
		for i, (p, r) in enumerate(zip(pts, ray)):
			d = nor(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]); a = nor(np.cross(d, V(.3, .1, 1))); b = np.cross(d, a); L += np.linalg.norm(p - pts[i - 1]) if i else 0; t = i / (n - 1)
			for j in range(cot + 1): h = 2 * math.pi * j / cot; e = a * math.cos(h) + b * math.sin(h); s.v.append(p + e * r); s.n.append(e); s.c.append((*c, a0 * (.6 + .4 * min(1, i * .8)))); s.t.append((j / cot * max(1, round(ray[0] * 6.28 / .6)), L / .9)); s.k.append((souple[0] * (1 - t) + souple[1] * t, 1))
		for i in range(n - 1):
			for j in range(cot): o = k + i * (cot + 1) + j; s.f += [(o, o + cot + 1, o + 1), (o + 1, o + cot + 1, o + cot + 2)]
	def souche(s, r, haut, cot, c, nb=5):
		"""Pied du tronc : côtes de racines qui s'écartent et plongent."""
		k = len(s.v); H = (-.30, -.02, .10, .28, .60, 1.05); E = (2.5, 2.05, 1.62, 1.34, 1.14, .88); ph = u(0, 6); L = [(j / cot * max(1, round(r * 1.45 * 6.28 / .6))) for j in range(cot + 1)]
		for y, e in zip(H, E):
			for j in range(cot + 1): h = 2 * math.pi * j / cot; q = V(math.cos(h), 0, math.sin(h)); lob = (.5 + .5 * math.cos(nb * h + ph + .7 * math.sin(h))) ** 1.4; ra = r * (1.04 + (e - 1.04) * (.35 + .95 * lob if e > 1.04 else 1)); s.v.append(q * ra + V(0, y * haut, 0)); s.n.append(nor(q + V(0, .45 * (e - 1), 0))); s.c.append((*c, .8 * (.45 + .55 * min(1, max(0, y * 2.5 + .2))))); s.t.append((L[j], y * haut / .9)); s.k.append((0, 1))
		for i in range(len(H) - 1):
			for j in range(cot): o = k + i * (cot + 1) + j; s.f += [(o, o + cot + 1, o + 1), (o + 1, o + cot + 1, o + cot + 2)]
def courbe(p, d, L, n, tire, gig):
	q = [p]; d = nor(d)
	for i in range(n): d = nor(d + tire + V(u(-gig, gig), u(-gig, gig), u(-gig, gig))); q.append(q[-1] + d * L / n)
	return q
def carte(m, p, d, n, l, w, case, c, cen, ray, ao):
	"""Rameau : panneau du point p vers d. Normale de la couronne, ombre au coeur et dessous."""
	d = nor(d); s = nor(np.cross(d, n)); x, y = (case % 2) * .5, (case // 2) * .5; e = .006; q = [p - s * w / 2, p + s * w / 2, p + d * l + s * w / 2, p + d * l - s * w / 2]; T = [(x + e, y + .5 - e), (x + .5 - e, y + .5 - e), (x + .5 - e, y + e), (x + e, y + e)]
	m.quad(q, [nor((k - cen) / ray) * .85 + V(0, .35, 0) + nor(k - p + V(0, .001, 0)) * .15 for k in q], [(*c, min(1, max(.16, ao(k)))) for k in q], T, [(.25, 0), (.25, 0), (1, 0), (1, 0)])
def pomme(m, o, r, ph, ao=.9):
	an = [(-.86, .55), (-.2, 1.0), (.5, .88), (.86, .42), (.70, .08)]; cot = 6; k = len(m.v)
	for y, s in an:
		for j in range(cot + 1): h = 2 * math.pi * j / cot; e = V(math.cos(h) * s, y, math.sin(h) * s); rg = .5 + .5 * math.cos(h - ph); c = np.array((.62, .10, .045)) * rg + np.array((.62, .46, .10)) * (1 - rg); m.v.append(o + e * r); m.n.append(nor(e)); m.c.append((*c, ao)); m.t.append((0, 0)); m.k.append((.3, 2))
	for i in range(len(an) - 1):
		for j in range(cot): q = k + i * (cot + 1) + j; m.f += [(q, q + cot + 1, q + 1), (q + 1, q + cot + 1, q + cot + 2)]
def feuillu(nom, H, h0, ray, nb, L, case, tr, charp, tein, forme=1., pommes=0, brun=(.95, .84, .72)):
	"""Arbre à feuilles : tronc, charpentières, rameaux posés dans une couronne bosselée. Deux finesses."""
	cen = V(0, (H + h0) / 2 + .04 * H, 0); rr = V(ray, (H - h0) / 2, ray); bos = [(nor(V(u(-1, 1), u(-.6, 1), u(-1, 1))), u(.5, .85)) for _ in range(9)]
	bord = lambda d: .70 + .38 * max(max(0, float(np.dot(d, k))) ** 6 * f for k, f in bos)
	ax = courbe(V(0, -.25, 0), V(u(-.06, .06), 1, u(-.06, .06)), H * .80, 7, V(0, .05, 0), .07); BR = []; CA = []
	for k in range(charp): t = (.28 + .62 * k / charp) if h0 < H * .5 else (.5 + .4 * k / charp); t = min(.95, max(t, (h0 + .1) / (H * .8) * .92)); i = min(6, int(t * 7)); p = ax[i] * (1 - t * 7 + i) + ax[i + 1] * (t * 7 - i); a = 2.4 * k + u(-.3, .3); d = V(math.cos(a) * .72, u(-.25, .55), math.sin(a) * .72); q = cen + d * rr; mi = p * .45 + q * .55 + V(0, -.10 * ray, 0); BR.append(([(1 - v) ** 2 * p + 2 * v * (1 - v) * mi + v * v * q + V(u(-.04, .04), u(-.04, .04), u(-.04, .04)) * ray * (0 < v < 1) for v in (0, .25, .5, .75, 1)], tr * (.52 - .3 * t)))
	for k in range(nb):
		y = 1 - 2 * (k + .5) / nb; a = 2.39996 * k; s = math.sqrt(1 - y * y); d = V(s * math.cos(a), y, s * math.sin(a)); r = bord(d) * (.55 + .45 * u(0, 1) ** .55); q = cen + d * rr * r; q[1] = max(q[1], h0 * .82 + u(0, .3)); CA.append((q, nor(d * .9 + V(u(-.7, .7), u(-.35, .7), u(-.7, .7))), u(.78, 1.18)))
	ao = lambda k: (.30 + .75 * min(1.1, np.linalg.norm((k - cen) / rr)) ** 1.8) * (.70 + .30 * pas01((k[1] - h0 * .7) / (H - h0)))
	for niv, pasn, gr, cot in (('pres', 1, 1., 9), ('milieu', 4, 1.85, 4)):
		pr = niv == 'pres'; m = Me(f'{nom}_{niv}'); ra = [tr * (1.45 if i == 0 else 1.05 - .13 * i) for i in range(7)]; m.tube(ax[:7] if pr else ax[:7:2], [q / 1.35 if i == 0 else q for i, q in enumerate(ra)] if pr else ra[::2], cot, brun, .8, (0, .1)); pr and m.souche(tr, min(1.3, .5 + tr * 2.2), 15, brun)
		for b, r0 in BR[::1 if pr else 2]: b2 = b if pr else b[::2]; m.tube(b2, [max(.012, r0 * (1 - .8 * i / (len(b2) - 1))) for i in range(len(b2))], 5 if pr else 3, brun, .6, (.05, .3))
		for q, out, g in CA[::pasn]: n = nor(np.cross(out, V(u(-1, 1), u(-1, 1), u(-1, 1)))); l = L * gr * u(.85, 1.2); carte(m, q - out * l * .55, out, n, l, l * .95, case, tuple(np.array(tein) * g * (.92 + .16 * R.uniform(0, 1, 3))), cen, rr, ao)
		if pr:
			for k in range(pommes): q, out, g = CA[int(R.integers(len(CA)))]; o = q - V(0, .10, 0) + out * .05; pomme(m, o, .036, u(0, 6))
	print(nom, len(M[nom + '_pres'].f), len(M[nom + '_milieu'].f))
def conif(nom, H, ray, tiers, br, tein):
	st = [(k, j, u(-.25, .25), u(.7, 1.2), u(.8, 1.15)) for k in range(tiers) for j in range(br)]
	for niv in ('pres', 'milieu'):
		pr = niv == 'pres'; m = Me(f'{nom}_{niv}'); m.tube([V(0, -.3, 0), V(0, H * .3, 0), V(0, H * .98, 0)], [.02 * H, .014 * H, .01], 8 if pr else 4, (.85, .74, .64), .6); pr and m.souche(.0175 * H, .9, 13, (.85, .74, .64))
		for k, j, da, l, g in st:
			if not pr and (k % 2 or j % 2): continue
			t = k / (tiers - 1); y = H * (.09 + .89 * t ** .92) + da * .5; L = ray * (1 - t) ** .78 * l + .35; W = L * .62 * (1.6 if pr else 2.5); a = 2 * math.pi * (j + .5 * (k % 2)) / br + da; d = nor(V(math.cos(a), -.32 + .75 * t, math.sin(a))); s = V(-math.sin(a), 0, math.cos(a)); A = V(0, y, 0); B = A + d * L; f = V(0, -W * .34, 0); e = .006; c = tuple(np.array(tein) * g)
			for sg in (-1, 1): n0 = V(d[0] * .6, .75, d[2] * .6); xa, xb = .25, .25 + sg * (.25 - e); m.quad([A, A + s * sg * W / 2 + f, B + s * sg * W / 2 + f, B], [n0, n0 + s * sg * .4, n0 + s * sg * .4 + d * .5, n0 + d * .5], [(*c, .24), (*c, .45), (*c, .95), (*c, 1.)], [(xa, 1 - e), (xb, 1 - e), (xb, .5 + e), (xa, .5 + e)], [(.05, 0), (.1, 0), (.5, 0), (.5, 0)])
	print(nom, len(M[nom + '_pres'].f), len(M[nom + '_milieu'].f))
def buisson(nom, H, ray, nb, L, case, tein):
	cen = V(0, H * .35, 0); rr = V(ray, H * .68, ray); CA = []
	for k in range(nb): a = 2.39996 * k; y = u(-.52, 1); s = math.sqrt(max(0, 1 - y * y)); d = V(s * math.cos(a), y, s * math.sin(a)); CA.append((cen + d * rr * u(.45, .85), nor(d + V(u(-.5, .5), u(0, .9), u(-.5, .5))), u(.78, 1.18)))
	ao = lambda k: (.28 + .8 * min(1.1, np.linalg.norm((k - cen) / rr)) ** 1.6) * (.52 + .48 * pas01(k[1] / H * 1.6))
	for niv, pasn, gr in (('pres', 1, 1.), ('milieu', 4, 1.75)):
		m = Me(f'{nom}_{niv}')
		if niv == 'pres':
			for k in range(9): h = 2.4 * k + u(-.3, .3); d = V(math.cos(h) * u(.35, .9), 1, math.sin(h) * u(.35, .9)); q = courbe(V(.10 * math.cos(h), -.1, .10 * math.sin(h)), d, H * u(.55, .85), 4, V(0, .03, 0), .16); m.tube(q, [.022, .017, .013, .009, .005], 4, (.9, .82, .72), .55, (0, .5))
		for q, out, g in CA[::pasn]: n = nor(np.cross(out, V(u(-1, 1), u(-1, 1), u(-1, 1)))); l = L * gr * u(.85, 1.2); carte(m, q - out * l * .5, out, n, l, l * .95, case, tuple(np.array(tein) * g), cen, rr, ao)
	print(nom, len(M[nom + '_pres'].f), len(M[nom + '_milieu'].f))
feuillu('pommier', 4.3, 1.55, 2.15, 330, .62, 1, .15, 7, (1.0, 1.0, .92), 1.3, 34)
feuillu('chene', 11.5, 3.0, 4.6, 460, 1.45, 0, .36, 9, (.90, .92, .82), 1.1)
feuillu('hetre', 13.5, 4.0, 3.9, 440, 1.40, 1, .27, 9, (1.05, 1.02, .82), .9, brun=(1.1, 1.06, 1.0))
feuillu('peuplier', 17.0, 1.8, 1.75, 420, 1.15, 3, .24, 10, (.98, 1.0, .88), .35, brun=(1.05, 1.0, .9))
conif('sapin', 15.0, 3.0, 26, 7, (.95, 1.0, .95))
buisson('buisson', 2.3, 1.55, 200, .66, 3, (.90, .92, .82))
pomme(Me('pomme'), V(0, .028, 0), .036, 1.)
m = Me('roseau')
for k in range(16):
	a = u(0, 6.28); r = u(0, .22); p = V(r * math.cos(a), 0, r * math.sin(a)); d = V(math.cos(a), 0, math.sin(a)); s = V(-d[2], 0, d[0]) * u(.006, .011); h = u(1.2, 2.0); pl = u(.1, .5); q = p + V(0, h * .6, 0) + d * h * pl * .25; e = p + V(0, h * (1 - .3 * pl), 0) + d * h * pl; g = u(.8, 1.2); c = [(.10 * g, .13 * g, .04 * g, .35), (.20 * g, .23 * g, .075 * g, .8), (.34 * g, .31 * g, .13 * g, 1.)]; n = V(d[0] * -.5, .8, d[2] * -.5)
	m.quad([p - s, p + s, q + s, q - s], [n] * 4, [c[0], c[0], c[1], c[1]], [(0, 0)] * 4, [(0, 2), (0, 2), (.5, 2), (.5, 2)]); m.quad([q - s, q + s, e + s * .1, e - s * .1], [n] * 4, [c[1], c[1], c[2], c[2]], [(0, 0)] * 4, [(.5, 2), (.5, 2), (1, 2), (1, 2)])
for k in range(3): a = 2.1 * k; o = V(.10 * math.cos(a), 0, .10 * math.sin(a)); h = u(1.5, 1.9); m.tube([o, o * 1.5 + V(0, h, 0)], [.005, .004], 3, (.24, .22, .09), 1., (0, .7)); m.tube([o * 1.5 + V(0, h, 0), o * 1.5 + V(0, h + .02, 0), o * 1.5 + V(0, h + .17, 0), o * 1.5 + V(0, h + .19, 0)], [.004, .014, .014, .003], 5, (.13, .065, .025), 1.4, (.7, .75))
m.k = [(x, 2) for x, _ in m.k]
bpy.ops.wm.read_factory_settings(use_empty=True)
for n, m in M.items():
	P, N, F = np.array(m.v), np.array(m.n), np.array(m.f); me = bpy.data.meshes.new(n); me.from_pydata(P.tolist(), [], F.tolist()); q = np.array([l.vertex_index for l in me.loops])
	for nm, t in (('UVMap', m.t), ('UV2', m.k)): w = np.array(t, np.float32)[q]; w[:, 1] = 1 - w[:, 1]; me.uv_layers.new(name=nm).data.foreach_set('uv', w.ravel())
	C = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); c = np.array(m.c, np.float32); c[:, :3] /= 1.6; C.data.foreach_set('color', np.clip(c, 0, 1)[q].ravel()); me.color_attributes.active_color = C
	me.normals_split_custom_set(N[q].tolist()); bpy.context.scene.collection.objects.link(bpy.data.objects.new(n, me))
bpy.ops.export_scene.gltf(filepath=P_ + '/matieres/arbres.glb', export_yup=False, export_materials='NONE', export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False)

# ---------- emplacements : [x, z, espèce, taille, tour] ----------
src = open(os.path.dirname(os.path.abspath(__file__)) + '/terrain.py').read().split('def grille(g)')[0].replace("OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)", ""); T = {}; exec(src, T); rx = T['route_x']
R = np.random.default_rng(77)     # le semis ne dépend pas des dessins qui précèdent
ESP = ['pommier', 'chene', 'hetre', 'peuplier', 'sapin', 'buisson']; A = []
def pose(x, z, e, s, r=None): A.append([round(float(x), 2), round(float(z), 2), ESP.index(e), round(float(s), 3), round(u(0, 6.28) if r is None else r, 2)])
libre = lambda x, z, d: all((a[0] - x) ** 2 + (a[1] - z) ** 2 > d * d for a in A)
dr = lambda x, z: float(np.ravel(T['d_route'](V(x), V(z)))[0]); df = lambda x, z: float(np.ravel(T['d_foret'](V(x), V(z)))[0])
pose(-8.5, 5.5, 'pommier', 1.0, .6)
for x, z, e, s in ((-20, 17, 'pommier', 1.05), (-25, 24, 'pommier', .92), (-17, 27, 'pommier', 1.1), (43, -3, 'chene', 1.0), (45, -17, 'hetre', .95), (33, -23, 'chene', .82), (6, -37, 'chene', 1.08), (-9, -34, 'hetre', .9), (33, -48, 'hetre', 1.0), (8, -50, 'chene', .9), (47, 12, 'chene', .9), (-3, 30, 'chene', 1.0)): pose(x, z, e, s)
for x, z in ((41.5, -10), (41, 3), (30.5, -32), (31, -35), (9.2, -41), (9.4, -36.5), (-15.8, -13), (-15.4, -16), (15.6, -14.2), (39.8, -17), (-16.4, 13.5), (15.8, 14.4), (13.8, -46), (27, -45.8), (42, 8)): pose(x, z, 'buisson', u(.5, .95))
for k in range(26):   # peupliers et haie le long de la route
	z = 26 + k * 13 + u(-2, 2)
	if k % 7 < 5: pose(rx(z) + 7.5 + u(-.5, .5), z, 'peuplier', u(.85, 1.1))
for k in range(150):
	z = 18 + k * 2.4; x = rx(z) - 7.2 + u(-.5, .5)
	if u(0, 1) < .8 and libre(x, z, 1.5): pose(x, z, 'buisson', u(.6, 1.1))
	if k % 11 == 5: pose(x - 1, z, ['chene', 'hetre'][k % 2], u(.7, 1.0))
for k in range(9):
	a = .9 + k * .52; x, z = -70 + 1.25 * 25 * math.cos(a), 90 + 25 * math.sin(a)
	if libre(x, z, 6): pose(x, z, ['peuplier', 'hetre', 'chene'][k % 3], u(.7, 1.0)); pose(x + 2, z + 1.5, 'buisson', u(.6, 1))
for ax, az, bx, bz, p in ((62, -60, 66, 140, .75), (66, 40, 250, 52, .7), (64, -40, 260, -58, .7), (180, 48, 188, 220, .6), (-30, 66, -262, 70, .6), (-270, -80, -268, 200, .6), (-20, 120, 14, 124, .6), (60, 140, 300, 160, .6)):   # haies du bocage
	L = math.hypot(bx - ax, bz - az)
	for k in range(int(L / 2.6)):
		t = (k + u(.2, .8)) * 2.6 / L; x, z = ax + (bx - ax) * t + u(-.8, .8) + 3 * math.sin(t * 9), az + (bz - az) * t + u(-.8, .8) + 3 * math.cos(t * 11)
		if dr(x, z) < 5: continue
		if u(0, 1) < p: pose(x, z, 'buisson', u(.7, 1.35))
		if k % 6 == 3 and u(0, 1) < .8: pose(x, z, ['chene', 'hetre', 'chene'][int(R.integers(3))], u(.65, 1.1))
n0 = len(A)
for x in np.arange(-380, 380, 5.6):   # la forêt : grille secouée, lisière feuillue et fournie, coeur mêlé de sapins
	for z in np.arange(-380, -50, 5.6):
		a, b = x + u(-2.3, 2.3), z + u(-2.3, 2.3); d = df(a, b)
		if d > -1 or (d < -90 and u(0, 1) < .45): continue
		pose(a, b, 'sapin' if u(0, 1) < .10 + .5 * pas01(-d / 40) else ['chene', 'hetre'][int(u(0, 1) < .55)], u(.8, 1.25))
		if d > -9 and u(0, 1) < .75: pose(a + u(-2.5, 2.5), b + u(1, 3.5), 'buisson', u(.6, 1.3))
n1 = len(A); ml = np.fromfile(BRUT + '/m_loin.bin', np.uint8).reshape(1024, 1024, 4)[..., 3]   # bois et haies du lointain
for x in np.arange(-1000, 1000, 11.):
	for z in np.arange(-1000, 1000, 11.):
		a, b = x + u(-5, 5), z + u(-5, 5); r = math.hypot(a, b)
		if (abs(a) < 384 and abs(b) < 384) or r > 1000 or u(0, 1) < (r - 400) / 900: continue
		if ml[min(1023, int((b + 2048) / 4)), min(1023, int((a + 2048) / 4))] > 120: pose(a, b, ['chene', 'hetre', 'chene', 'sapin'][int(R.integers(4))], u(1.0, 1.5) * (1 + .4 * pas01((r - 400) / 400)))
json.dump({'especes': ESP, 'a': A}, open(P_ + '/matieres/arbres.json', 'w'), separators=(',', ':')); print('arbres', len(A), 'ferme', n0, 'foret', n1 - n0, 'loin', len(A) - n1)
