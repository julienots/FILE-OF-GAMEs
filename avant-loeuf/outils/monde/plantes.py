"""Petites plantes et menus objets du sol, en vraie géométrie. python3 outils/monde/plantes.py <projet>
matieres/plantes.glb : COLOR.rgb couleur, COLOR.a souplesse (0 au pied, 1 au bout), UV2.x part d'ombre du pied."""
import sys, math
import numpy as np
import bpy
P_ = sys.argv[1]; R = np.random.default_rng(11); u = lambda a, b: float(R.uniform(a, b)); V = lambda *a: np.array(a, float)
def nor(v): return v / max(np.linalg.norm(v), 1e-9)
M = {}
class Me:
	def __init__(s, n): s.v, s.n, s.c, s.f = [], [], [], []; M[n] = s
	def poly(s, pts, cols, nn=None, flex=None):
		k = len(s.v); pts = [np.asarray(p, float) for p in pts]
		n = nor(np.cross(pts[1] - pts[0], pts[2] - pts[0])) if nn is None else nor(np.asarray(nn, float))
		if not hasattr(cols[0], '__len__'): cols = [cols] * len(pts)
		for i, (p, c) in enumerate(zip(pts, cols)): s.v.append(p); s.n.append(n); s.c.append((*c, max(0, p[1]) if flex is None else flex[i] if hasattr(flex, '__len__') else flex))
		for i in range(1, len(pts) - 1): s.f.append((k, k + i, k + i + 1))
	def lame(s, p, az, h, w, pli, c0, c1, seg=2, ferme=True, tw=0.):
		"""Brin d'herbe : ruban effilé qui se courbe. flex = hauteur relative."""
		d = V(math.cos(az), 0, math.sin(az)); c = V(-d[2], 0, d[0]) * math.cos(tw) + d * math.sin(tw); p = V(*p); q = []
		for i in range(seg + 1): t = i / seg; q.append((p + V(0, h * (t - .28 * pli * t * t * t), 0) + d * h * pli * t * t * .85, w * (1 - t) ** .62 * (1 if t else .75), t))
		n = nor(d * -1 * .8 + V(0, .55 + pli, 0)); col = lambda t: tuple(np.array(c0) * (1 - t) + np.array(c1) * t)
		for i in range(seg):
			(a, wa, ta), (b, wb, tb) = q[i], q[i + 1]
			if i == seg - 1: s.poly([a - c * wa / 2, a + c * wa / 2, b], [col(ta), col(ta), col(tb)], n, [ta, ta, tb])
			else: s.poly([a - c * wa / 2, a + c * wa / 2, b + c * wb / 2, b - c * wb / 2], [col(ta), col(ta), col(tb), col(tb)], n, [ta, ta, tb, tb])
VERT = [(.180, .215, .062), (.215, .235, .075), (.155, .195, .056), (.260, .250, .092), (.225, .210, .085)]; SEC = (.40, .33, .18)
def touffe(n, nb, ray, w, seg, pli=(.15, .75), sec=.22, h=(.55, 1.0)):
	m = Me(n)
	for k in range(nb):
		a = 2.4 * k + u(-.4, .4); r = ray * math.sqrt((k + .5) / nb); c = np.array(VERT[int(R.integers(5))]) if u(0, 1) > sec else np.array(SEC); m.lame((r * math.cos(a), 0, r * math.sin(a)), a + u(-1, 1), u(*h), w * u(.8, 1.25), u(*pli), c * .74, c * V(1.36, 1.30, 1.18), seg, tw=u(-.6, .6))
touffe('touffe_a', 6, .11, .0066, 2); touffe('touffe_b', 4, .17, .0175, 2, sec=.24); touffe('touffe_c', 10, .42, .054, 1, sec=.26); touffe('touffe_d', 9, 1.0, .17, 1, sec=.26)
# Gazon court entre les grands brins : des triangles simples
for n, nb, ray, w in (('touffe_a', 15, .17, .0066), ('touffe_b', 10, .24, .0165)):
	for k in range(nb): a = 2.4 * k + u(-.5, .5); r = ray * math.sqrt((k + .5) / nb); c = np.array(VERT[int(R.integers(5))]) if u(0, 1) > .28 else np.array(SEC); M[n].lame((r * math.cos(a), 0, r * math.sin(a)), a + u(-1.5, 1.5), u(.22, .55), w * u(.8, 1.3), u(.3, 1.1), c * .74, c * V(1.34, 1.28, 1.18), 1, tw=u(-1, 1))
# Graminées montées en épi (hauteur 1)
m = Me('graminee')
for k in range(4):
	a = u(0, 6.28); r = u(0, .06); p = V(r * math.cos(a), 0, r * math.sin(a)); h = u(.8, 1.05); q = p + V(math.cos(a) * .22 * h, h * .94, math.sin(a) * .22 * h); c = V(-math.sin(a), 0, math.cos(a)); mid = p * .6 + q * .4 + V(0, .10 * h, 0); C0, C1 = (.13, .14, .045), (.42, .33, .17)
	m.poly([p - c * .003, p + c * .003, mid + c * .0025, mid - c * .0025], [C0, C0, C1, C1], (0, 1, .3), [0, 0, .45, .45]); m.poly([mid - c * .0025, mid + c * .0025, q], [C1] * 3, (0, 1, .3), [.45, .45, 1])
	d = nor(q - mid)
	for t, w in ((0, .0055), (.05, .005)): e = q - d * .13; m.poly([e, (e + q) / 2 + c * w, q + d * .02, (e + q) / 2 - c * w] if t == 0 else [e, (e + q) / 2 + np.cross(c, d) * w, q + d * .02, (e + q) / 2 - np.cross(c, d) * w], [(.40, .29, .18), (.50, .38, .24), (.46, .36, .22), (.38, .28, .17)], (0, 1, .4), [.8, .9, 1, .9])
def rosette(m, n, L, w, c0, c1, lev=.35):
	"""Feuilles à la base : étroites au pied, larges aux deux tiers, pliées sur la nervure."""
	for k in range(n):
		a = 2 * math.pi * k / n + u(-.25, .25); l = L * u(.75, 1.1); d = V(math.cos(a), 0, math.sin(a)); c = V(-d[2], 0, d[0]); H = l * lev * u(.7, 1.2); p1 = d * l * .6 + V(0, H, 0); p2 = d * l + V(0, H * .8, 0); hi = tuple(np.array(c1) * 1.2)
		nl = d * .3 + V(0, 1, 0); m.poly([V(0, .003, 0), p1 + c * w * .5, p1 - c * w * .5], [c0, c1, tuple(np.array(c1) * .85)], nl, [.1, .5, .5]); m.poly([p1 + c * w * .5, p2, p1 - c * w * .5], [c1, hi, tuple(np.array(c1) * .85)], nl + d * .3, [.5, .7, .5])
def corolle(m, o, n, r, c, cn, k=8, coupe=.0, rn=.25, cc=(.75, .48, .03), dome=0, ligule=0):
	o = V(*o); n = nor(V(*n)); a = nor(np.cross(n, V(.2, .1, 1))); b = np.cross(n, a)
	for i in range(k if ligule else 0):   # ligules étroites à bout rond autour d'un coeur bombé
		t = 2 * math.pi * i / k; e = a * math.cos(t) + b * math.sin(t); g = np.cross(n, e); l = r * (1 + .10 * math.sin(i * 2.4)); w = r * .19; z = n * r * (.05 + .07 * math.sin(i * 1.7)); m.poly([o + e * r * .2 - g * w * .5, o + e * l * .8 - g * w + z, o + e * l + z, o + e * l * .8 + g * w + z, o + e * r * .2 + g * w * .5], [cn, c, c, c, cn], n + V(0, .5, 0), 1)
	for i in range(0 if ligule else k):
		t0, t1 = 2 * math.pi * (i + .08) / k, 2 * math.pi * (i + .92) / k; q = lambda t, rr: o + (a * math.cos(t) + b * math.sin(t)) * rr; m.poly([q((t0 + t1) / 2, r * rn * .6), q(t0, r * .92) + n * coupe * r, q((t0 + t1) / 2, r) + n * coupe * r * 1.1, q(t1, r * .92) + n * coupe * r], [cn, c, c, c], n + V(0, .5, 0), 1)
	if dome:
		for i in range(k): t = 2 * math.pi * (i + .5) / k; e = a * math.cos(t) + b * math.sin(t); g = a * math.cos(t + .5) + b * math.sin(t + .5); h = a * math.cos(t - .5) + b * math.sin(t - .5); m.poly([o + n * r * .5 + e * r * .15, o + n * r * .42 + h * r * .62, o + n * r * .30 + e * r * .80, o + n * r * .42 + g * r * .62], [cc, c, c, c], n + e * .7, 1)
	if ligule:
		for i in range(6): t = i * math.pi / 3; e = (a * math.cos(t) + b * math.sin(t)) * r * rn; f = (a * math.cos(t + math.pi / 3) + b * math.sin(t + math.pi / 3)) * r * rn; m.poly([o + n * r * .30, o + e + n * r * .10, o + f + n * r * .10], [cc, tuple(np.array(cc) * .75), tuple(np.array(cc) * .75)], n + e / r, 1)
		return
	m.poly([o + n * (.003 + r * .5 * dome) + (a * math.cos(t) + b * math.sin(t)) * r * rn for t in np.arange(6) * math.pi / 3], [cc] * 6, n, 1)
def tige(m, p, q, w, c):
	p, q = V(*p), V(*q); k = V(1, 0, .3) * w / 2; mi = (p + q) / 2 + V(.008, 0, .006); m.poly([p - k, p + k, mi + k, mi - k], [c] * 4, (0, 1, .5), [0, 0, .5, .5]); m.poly([mi - k, mi + k, q + k * .8, q - k * .8], [c] * 4, (0, 1, .5), [.5, .5, 1, 1])
# Fleurs : taille réelle en mètres
m = Me('pissenlit'); rosette(m, 9, .10, .026, (.10, .15, .040), (.155, .215, .055))
for h, x, z in ((.13, .01, .02), (.09, -.03, .0), (.16, .02, -.03)): tige(m, (0, 0, 0), (x, h, z), .005, (.16, .18, .07)); corolle(m, (x, h, z), (x * 3, 1, z * 3), .024, (.95, .62, .02), (.85, .42, .01), 9, .25, .45, (.95, .55, .01), 1)
m = Me('aigrette'); rosette(m, 7, .10, .020, (.10, .15, .040), (.155, .215, .055)); tige(m, (0, 0, 0), (.015, .21, .01), .0045, (.20, .19, .10))
for k in range(12): a = 2.4 * k; y = 1 - 2 * (k + .5) / 12; r = math.sqrt(1 - y * y); d = V(r * math.cos(a), y, r * math.sin(a)); c = nor(np.cross(d, V(.1, 1, .2))); o = V(.015, .225, .01); m.poly([o + d * .021 + c * .0085, o + d * .021 - c * .0085, o + d * .004], [(.80, .79, .74), (.80, .79, .74), (.4, .36, .28)], d + V(0, .6, 0), 1)
m = Me('paquerette'); rosette(m, 7, .04, .013, (.10, .15, .040), (.155, .215, .055), .2)
for k in range(4): a = 1.6 * k + u(-.3, .3); h = u(.05, .10); x, z = .035 * math.cos(a), .035 * math.sin(a); tige(m, (0, 0, 0), (x, h, z), .0035, (.12, .16, .05)); corolle(m, (x, h, z), (x * 4, 1, z * 4), .0135, (.84, .83, .79), (.70, .70, .60), 13, .04, .36, (.80, .52, .03), 0, 1)
m = Me('bouton_or')
for k in range(4): a = 1.7 * k; h = u(.22, .42); x, z = .09 * math.cos(a), .09 * math.sin(a); tige(m, (x * .2, 0, z * .2), (x, h, z), .004, (.10, .14, .04)); corolle(m, (x, h, z), (x * 2, 1, z * 2), .014, (.88, .62, .02), (.80, .50, .01), 5, .5, .3, (.6, .5, .05))
rosette(m, 6, .09, .024, (.10, .15, .040), (.155, .215, .055), .8)
m = Me('ortie')   # touffe d'orties : tiges droites, étages serrés de feuilles pointues opposées en croix
for k in range(3):
	a = 2.1 * k + u(-.3, .3); r = u(.03, .10); h = u(.55, .95); p = V(r * math.cos(a), 0, r * math.sin(a)); q = p * 1.8 + V(0, h, 0); w = V(.003, 0, .001); C = (.16, .19, .07); m.poly([p - w, p + w, q + w * .4, q - w * .4], [C] * 4, (0, 1, .4), [.2, .2, 1, 1])
	for i in range(9):
		t = .16 + .84 * i / 8; o = p + (q - p) * t; L = .135 * (1.12 - t) ** .8 + .018
		for sg in (0, math.pi):
			b = a + (i % 2) * 1.57 + sg + u(-.25, .25); d = V(math.cos(b), u(-.55, -.15) + .5 * t, math.sin(b)); s = V(-d[2], 0, d[0]) * L * .27; g = u(.85, 1.15); c0, c1 = (.10 * g, .16 * g, .05 * g), (.19 * g, .275 * g, .085 * g); mi = o + d * L * .40 + V(0, L * .10, 0); e = o + d * L - V(0, L * .12, 0); f = .45 + .55 * t; m.poly([o, mi + s, e, mi - s], [c0, c1, c1, tuple(np.array(c1) * .82)], d * .25 + V(0, 1, 0), [f, f, f, f])
m = Me('trefle')
for k in range(16):
	a, r = 2.4 * k, .13 * math.sqrt((k + .5) / 16); x, z = r * math.cos(a), r * math.sin(a); h = u(.035, .07); m.poly([(x * .9, 0, z * .9), (x + .0015, h, z), (x - .0015, h, z)], [(.10, .13, .04)] * 3, (0, 1, 0), [0, .3, .3]); f = u(0, 2)
	for j in range(3): t = f + 2.094 * j; d = V(math.cos(t), u(-.1, .25), math.sin(t)); c = V(-d[2], 0, d[0]); o = V(x, h, z); g = u(.85, 1.2); m.poly([o, o + d * .011 + c * .0085, o + d * .019, o + d * .011 - c * .0085], [(.075 * g, .14 * g, .035 * g), (.10 * g, .185 * g, .045 * g), (.14 * g, .23 * g, .06 * g), (.10 * g, .185 * g, .045 * g)], (d[0] * .2, 1, d[2] * .2), .3)
for x, z, h in ((.05, .03, .10), (-.06, .02, .085)):
	tige(m, (x * .7, 0, z * .7), (x, h, z), .003, (.12, .15, .05))
	for k in range(7): a = 2.4 * k; y = .2 + .8 * k / 7; r = .010 * math.sqrt(1 - y * y * .8); o = V(x, h + .010 * y, z); d = V(math.cos(a), .5, math.sin(a)); c = V(-d[2], 0, d[0]) * .005; m.poly([o - c, o + c, o + d * (r + .006)], [(.62, .50, .50), (.62, .50, .50), (.80, .72, .70)], d + V(0, .5, 0), .6)
m = Me('coquelicot')
for k in range(3): a = 2.1 * k; h = u(.45, .68); x, z = .10 * math.cos(a), .10 * math.sin(a); tige(m, (x * .3, 0, z * .3), (x, h, z), .005, (.10, .13, .05)); corolle(m, (x, h, z), (x * 3, 1, z * 3 + .3), .042, (.72, .035, .015), (.30, .012, .010), 4, .38, .22, (.03, .03, .02))
rosette(m, 7, .15, .022, (.10, .15, .040), (.155, .215, .055), 1.1)
m = Me('bleuet')
for k in range(3): a = 2.1 * k + 1; h = u(.45, .7); x, z = .08 * math.cos(a), .08 * math.sin(a); tige(m, (x * .3, 0, z * .3), (x, h, z), .004, (.13, .16, .09)); corolle(m, (x, h, z), (x * 3, 1, z * 3), .021, (.09, .15, .72), (.13, .07, .45), 8, .45, .3, (.14, .05, .35))
# Blé mûr, hauteur 1 m : chaume, feuilles sèches, épi barbu
def epi(m, p, a, h, det):
	d = V(math.cos(a), 0, math.sin(a)); c = V(-d[2], 0, d[0]); g = u(.82, 1.15); T0, T1, E0, E1 = [tuple(np.array(k) * g) for k in ((.30, .24, .10), (.60, .46, .22), (.52, .37, .15), (.78, .59, .29))]; p = V(*p); q = p + V(0, h, 0) + d * u(.02, .09); w = .0045
	if det:
		mi = p * .5 + q * .5 - d * .015; m.poly([p - c * w / 2, p + c * w / 2, mi + c * w / 2, mi - c * w / 2], [T0, T0, T1, T1], d + V(0, .5, 0), [0, 0, .5, .5]); m.poly([mi - c * w / 2, mi + c * w / 2, q + c * w / 3, q - c * w / 3], [T1] * 4, d + V(0, .5, 0), [.5, .5, 1, 1])
	else: m.poly([p - c * w, p + c * w, q + c * w * .7, q - c * w * .7], [T0, T0, T1, T1], d + V(0, .5, 0), [0, 0, 1, 1])
	pen = nor(V(0, 1, 0) + d * u(.35, 1.2)); L = u(.080, .105); f = nor(np.cross(c, pen)); e0 = q; e1 = q + pen * L * .38; e2 = q + pen * L; r = .0062 if det else .009
	if det:
		S = [c, f, -c, -f]
		for i in range(4): s0, s1 = S[i], S[(i + 1) % 4]; m.poly([e0, e1 + s0 * r, e1 + s1 * r], [E0, E1, E0], s0 + s1 + V(0, .5, 0), 1); m.poly([e1 + s0 * r, e2, e1 + s1 * r], [E1, E1, E0], s0 + s1 + V(0, .5, 0), 1)
		for i in range(6): s0 = math.cos(i * 1.05) * c + math.sin(i * 1.05) * f; b = e0 + pen * L * (.25 + .12 * i); t = b + pen * u(.07, .10) + s0 * u(.025, .04); m.poly([b - c * .0011, b + c * .0011, t], [E1, E1, (.90, .70, .36)], pen + V(0, .5, 0), 1)
		y = u(.35, .6); b = p * (1 - y) + q * y; a2 = a + u(1, 5); dd = V(math.cos(a2), 0, math.sin(a2)); cc = V(-dd[2], 0, dd[0]) * .0032; m.poly([b - cc, b + cc, b + dd * .08 + V(0, .05, 0) + cc, b + dd * .08 + V(0, .05, 0) - cc], [T1] * 4, dd + V(0, 1, 0), [y, y, y + .1, y + .1]); m.poly([b + dd * .08 + V(0, .05, 0) - cc, b + dd * .08 + V(0, .05, 0) + cc, b + dd * .19 + V(0, .015, 0)], [T1] * 3, dd + V(0, 1, 0), [y + .1, y + .1, y])
	else:
		for s in ((c, f) if det is None else (c,)): m.poly([e0, e1 + s * r, e2 + pen * .05, e1 - s * r], [E0, E1, (.88, .68, .34), E0], np.cross(s, pen) + V(0, .8, 0), 1)
m = Me('ble_a'); [epi(m, (.13 * math.sqrt((k + .5) / 5) * math.cos(2.4 * k), 0, .13 * math.sqrt((k + .5) / 5) * math.sin(2.4 * k)), u(0, 6.28), u(.78, .93), True) for k in range(5)]
m = Me('ble_b'); [epi(m, (.20 * math.sqrt((k + .5) / 7) * math.cos(2.4 * k), 0, .20 * math.sqrt((k + .5) / 7) * math.sin(2.4 * k)), u(0, 6.28), u(.76, .95), None if k % 2 else False) for k in range(7)]
def peigne(n, larg, dents, bas):   # au loin : rideau d'épis, le bas en quelques bandes inégales
	m = Me(n); a = .3; c = V(math.cos(a), 0, math.sin(a)); nn = V(-c[2], .8, c[0]); lo = [(.20, .15, .065)] * 2 + [(.58, .44, .20)] * 2
	for k in range(bas): x = ((k + .5) / bas - .5) * larg; w = larg / bas * u(.30, .42); h = u(.70, .86); x += u(-.1, .1) * larg / bas; d = c * u(-.04, .04) + V(0, h, 0); m.poly([c * (x - w), c * (x + w), c * (x + w * .9) + d, c * (x - w * .9) + d], lo, nn, [0, 0, .8, .8])
	for k in range(dents): x = (k + .5) / dents - .5; g = u(.8, 1.15); w = larg / dents * .5; b = c * larg * x + V(0, u(.70, .82), 0); m.poly([b - c * w, b + c * w, b + c * u(-.05, .05) + V(0, u(.14, .28), 0)], [(.54 * g, .39 * g, .16 * g)] * 2 + [(.86 * g, .67 * g, .35 * g)], nn, [.8, .8, 1])
peigne('ble_c', .62, 6, 5); peigne('ble_d', 1.7, 7, 3)
# Menus objets de la cour
m = Me('paille')
for k in range(9):
	a, r = u(0, 6.28), .22 * math.sqrt(u(0, 1)); p = V(r * math.cos(a), u(.004, .014), r * math.sin(a)); t = u(0, 6.28); L = u(.05, .17); d = V(math.cos(t), u(-.02, .12), math.sin(t)); c = V(-d[2], 0, d[0]) * u(.0016, .0028); g = u(.6, 1.1); q = p + d * L / 2 + V(0, u(0, .012), 0); e = p + d * L; C = (.62 * g, .46 * g, .20 * g); m.poly([p - c, p + c, q + c, q - c], [C] * 4, (0, 1, 0), 0); m.poly([q - c, q + c, e + c, e - c], [C] * 4, (0, 1, 0), 0)
m = Me('cailloux')
for k in range(4):
	a, r = u(0, 6.28), .20 * math.sqrt(u(0, 1)); o = V(r * math.cos(a), 0, r * math.sin(a)); s = u(.010, .030); T = V(s * u(.8, 1.4), s * u(.5, .8), s); g = u(.7, 1.2); C = (.17 * g, .145 * g, .115 * g); n = 6; ph = u(0, 1); L0 = [o + V(math.cos(2 * math.pi * i / n + ph), -.2, math.sin(2 * math.pi * i / n + ph)) * T * u(.85, 1.1) for i in range(n)]; L1 = [o + V(math.cos(2 * math.pi * i / n + ph) * .68, .75, math.sin(2 * math.pi * i / n + ph) * .68) * T * u(.85, 1.1) for i in range(n)]
	for i in range(n): j = (i + 1) % n; m.poly([L0[j], L0[i], L1[i], L1[j]], [C] * 4, (L0[i] + L0[j]) / 2 - o + V(0, s * .3, 0), 0)
	m.poly(L1[::-1], [tuple(np.array(C) * 1.1)] * n, (u(-.2, .2), 1, u(-.2, .2)), 0)
m = Me('plume')
for i in range(4):
	t0, t1 = i / 4, (i + 1) / 4; f = lambda t: V(-.045 + .09 * t, .004 + .016 * math.sin(math.pi * t) + .008 * t, .012 * math.sin(2.2 * t)); w = lambda t: .0115 * math.sin(math.pi * min(1, .16 + .86 * t)) ** .7
	for sg in (-1, 1): c0, c1 = V(0, .35, sg) * w(t0), V(0, .35, sg) * w(t1); C = (.52, .34, .17) if t0 > .3 else (.78, .72, .62); m.poly([f(t0), f(t1), f(t1) + c1, f(t0) + c0], [C, C, tuple(np.array(C) * .72), tuple(np.array(C) * .72)], (0, 1, 0), 0)
m = Me('feuilles_mortes')
for k in range(4): a, r = u(0, 6.28), .28 * math.sqrt(u(0, 1)); o = V(r * math.cos(a), .006, r * math.sin(a)); t = u(0, 6.28); d, c = V(math.cos(t), .1, math.sin(t)) * .035, V(-math.sin(t), .25, math.cos(t)) * .018; C = [(.30, .17, .06), (.24, .12, .04), (.36, .25, .08), (.16, .09, .04)][k]; m.poly([o - d, o + c, o + d, o], [C] * 4, (.2, 1, 0), 0); m.poly([o - d, o, o + d, o - c * V(1, -1, 1)], [C] * 4, (-.2, 1, 0), 0)

bpy.ops.wm.read_factory_settings(use_empty=True)
for n, m in M.items():
	P, N, F = np.array(m.v), np.array(m.n), np.array(m.f); c = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); inv = np.einsum('ij,ij->i', c, N[F].mean(1)) < 0; F[inv] = F[inv][:, [0, 2, 1]]
	me = bpy.data.meshes.new(n); me.from_pydata(P.tolist(), [], F.tolist()); q = np.array([l.vertex_index for l in me.loops]); C = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); C.data.foreach_set('color', np.clip(np.array(m.c, np.float32), 0, 1)[q].ravel()); me.color_attributes.active_color = C
	me.normals_split_custom_set(N[q].tolist()); bpy.context.scene.collection.objects.link(bpy.data.objects.new(n, me)); print(n, len(F))
bpy.ops.export_scene.gltf(filepath=P_ + '/matieres/plantes.glb', export_yup=False, export_materials='NONE', export_vertex_color='ACTIVE', export_texcoords=False, export_all_vertex_colors=False, export_animations=False)
