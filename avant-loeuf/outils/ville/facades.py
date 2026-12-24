"""Les travées de façade, dessinées en relief puis converties en couleur, pente et masques. python3 outils/ville/facades.py <téléchargements> <projet> [aperçu.png]
fac_col.webp (4 x 4 couches 1024 ; A = recouvrement du mur) ; fac_nor.webp (R,V pente, B bois à teinter, A vitre) ; enseignes.webp ; fer.webp ; ville.json reçoit les baies.
Chaque travée est un tableau de hauteurs en mètres : moulures, menuiseries, volets, ferronnerie. L'ombre propre (creux) est peinte par-dessus le mur."""
import sys, json, math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter as gf
DL, PROJ = sys.argv[1], sys.argv[2]; S = 1024
PIER = np.array([.80, .755, .675]); BOISC = np.array([.74, .74, .74]); VER = np.array([.10, .11, .12])
def tex(n, m=None):
	c = np.asarray(Image.open(f"{DL}/{n}_diff.jpg").convert("RGB").resize((S, S))).astype(np.float32) / 255; return c if m is None else np.clip(c * np.array(m) / c.mean((0, 1)), 0, 1)
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
class Toile:
	def __init__(s, W, H, g=0):
		s.W, s.H = W, H; y, x = np.mgrid[0:S, 0:S].astype(np.float32); s.x = (x + .5) / S * W - W / 2; s.y = H - (y + .5) / S * H; s.h = np.zeros((S, S), np.float32); s.c = np.zeros((S, S, 3), np.float32) + PIER; s.a = np.zeros((S, S), np.float32); s.p = s.a.copy(); s.v = s.a.copy(); s.r = np.random.default_rng(g); s.px = W / S
		b = s.r.normal(size=(S, S)).astype(np.float32); s.b = gf(b, 1.2, mode="wrap"); s.b /= s.b.std(); s.b2 = gf(b, 22, mode="wrap"); s.b2 /= s.b2.std(); s.fv = gf(b, (40, 1.2), mode="wrap"); s.fv /= s.fv.std(); s.fh = gf(b, (1.2, 40), mode="wrap"); s.fh /= s.fh.std(); s.baie = (0, 0, 0, 0)
	def R(s, x0, y0, x1, y1, r=0.):
		"""Distance signée à un rectangle (négative dedans)."""
		dx, dy = np.abs(s.x - (x0 + x1) / 2) - (x1 - x0) / 2 + r, np.abs(s.y - (y0 + y1) / 2) - (y1 - y0) / 2 + r; return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - r
	def C(s, x, y, r): return np.hypot(s.x - x, s.y - y) - r
	def met(s, d, h=None, col=None, p=0., v=0., a=1., ajoute=False):
		"""Pose une matière là où d < 0."""
		k = np.clip(.5 - d / s.px, 0, 1); 
		if h is not None: s.h = s.h * (1 - k) + k * ((s.h + h) if ajoute else h)
		if col is not None: s.c = s.c * (1 - k[..., None]) + np.asarray(col) * k[..., None]
		s.a = np.maximum(s.a, k * a) if a else s.a * (1 - k); s.p = s.p * (1 - k) + k * p; s.v = s.v * (1 - k) + k * v
	def pierre(s): return PIER * (1 + .025 * s.b + .03 * s.b2)[..., None]
	def moule(s, d, prof, col=None, p=0.):
		"""Moulure autour d'une forme : prof = [(distance dehors, hauteur)]."""
		xs, hs = zip(*prof); h = np.interp(d, xs, hs); s.met(np.maximum(-d + xs[0], d - xs[-1]), h, s.pierre() if col is None else col, p)
	def bande(s, y0, prof, x0=-9, x1=9, col=None, p=0.):
		"""Moulure horizontale : prof = [(hauteur au-dessus de y0, saillie)]."""
		ys, hs = zip(*prof); h = np.interp(s.y - y0, ys, hs); s.met(np.maximum(s.R(x0, y0 + ys[0], x1, y0 + ys[-1]), -9), h, s.pierre() if col is None else col, p)
	def panneau(s, x0, y0, x1, y1, prof=.018, larg=.045, base=0., bombe=True):
		"""Panneau de menuiserie à cadre."""
		d = s.R(x0, y0, x1, y1); h = np.interp(-d, [0, larg * .35, larg * .7, larg, larg * 1.6], [0, prof * .5, -prof, -prof, -prof if not bombe else 0]); k = d < 0; s.h[k] = base + h[k]
	def bois(s, k=1.): return BOISC * k * (1 + .018 * s.fv + .02 * s.b2)[..., None]
	def croisee(s, dl, y0, y1, imposte=None, soub=.0, carreaux=3, base=0., dorm=.05, bat=.055, p=1., vant=2, petit=.022):
		"""Fenêtre : dormant, vantaux, petits bois, soubassement plein, imposte."""
		s.met(s.R(-dl, y0, dl, y1), base, s.bois(), p); yi = imposte or y1; W = 2 * (dl - dorm) / vant
		zones = [(-dl + dorm + W * i, y0 + dorm, -dl + dorm + W * (i + 1), yi - (dorm if imposte is None else .03)) for i in range(vant)]
		if imposte: zones += [(-dl + dorm + W * i, imposte + .03, -dl + dorm + W * (i + 1), y1 - dorm) for i in range(vant)]
		for j, (a, b, c, d) in enumerate(zones):
			s.met(s.R(a + .004, b, c - .004, d), base + .022, s.bois(.99), p); vb = b + bat + (soub if j < vant else 0)
			if soub and j < vant: s.panneau(a + bat, b + bat, c - bat, b + soub, base=base + .022)
			g = s.R(a + bat, vb, c - bat, d - bat); s.met(g, base - .012, VER, 0, 1); n = carreaux if j < vant else 1
			for i in range(1, n): y = vb + (d - bat - vb) * i / n; s.met(np.maximum(s.R(a + bat, y - petit / 2, c - bat, y + petit / 2), -9), base + .012, s.bois(), p)
		if vant == 2: s.met(s.R(-.022, y0 + dorm, .022, yi - dorm, .01), base + .038, s.bois(), p); s.met(s.C(.0, y0 + (yi - y0) * .42, .022), base + .06, (.55, .42, .2), 0)
	def ouvre(s, dl, y0, y1, prof): s.baie = (dl / s.W, y0 / s.H, y1 / s.H, prof); s.met(s.R(-dl, y0, dl, y1), -.0, (.3, .28, .25))
	def appui(s, dl, y, e=.09, sail=.07): s.bande(y - e, [(0, 0), (.015, sail * .8), (e * .7, sail), (e, sail * .7), (e + .006, 0)], -dl, dl)
	def rend(s, saillie=1.):
		f = 1 / s.px; h = s.h; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2 * f; gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2 * f; gy[0] = gy[-1] = 0; gx[:, 0] = gx[:, -1] = 0; gx, gy = np.clip(gx, -1.5, 1.5) * saillie, np.clip(gy, -1.5, 1.5) * saillie; gx += .010 * s.b * (1 - s.v); q = 1 / np.sqrt(1 + gx * gx + gy * gy); N = np.stack([.5 - .5 * gx * q, .5 + .5 * gy * q], -1)
		o = np.ones((S, S), np.float32)
		for sg, k in ((.016, 2.2), (.05, 1.7), (.14, 1.0)): o *= np.clip(1 - k * np.maximum(gf(h, sg * f * .7, mode="nearest") - h, 0) / (sg * .75), .52, 1)
		# Ombre douce venue d'en haut : les saillies noircissent ce qu'elles couvrent
		for dy in (.03, .07, .13): o *= 1 - .30 * np.clip((np.roll(h, int(dy * f), 0) - h - dy * .28) / .06, 0, 1) * (s.y < s.H - dy - .02)
		o = np.where(s.v > .5, 1, o); c = s.c * o[..., None]; noir = (1 - o) * .85; a = s.a + (1 - s.a) * noir; c = np.where((s.a > .02)[..., None], c * s.a[..., None] / np.maximum(a, 1e-3)[..., None], 0); cr = np.clip(s.fv * .25 + s.b2 * .15 - .2, 0, 1)[..., None] * .16; c = c * (1 - cr * (s.v < .5)[..., None])
		return np.concatenate([np.clip(c, 0, 1), np.clip(a, 0, 1)[..., None]], -1), np.concatenate([N, s.p[..., None], s.v[..., None]], -1)

def noble():
	t = Toile(2.8, 3.65, 1); dl, y0, y1 = .62, .06, 2.72; d = np.maximum(np.abs(t.x) - dl, t.y - y1); t.moule(d, [(0, .02), (.012, .055), (.05, .055), (.06, .035), (.12, .035), (.13, .075), (.17, .08), (.185, 0)])
	for x in (-.80, .80): t.met(t.R(x - .13, .0, x + .13, 2.98), .03, t.pierre()); t.panneau(x - .09, .5, x + .09, 2.2, .014, .03, .03); 
	t.bande(2.90, [(0, 0), (.004, .035), (.20, .035), (.21, .06), (.24, .06), (.26, .10), (.30, .14), (.35, .20), (.38, .20), (.39, .0)], -1.06, 1.06)
	for x in (-.84, .84):       # consoles
		q = t.R(x - .075, 2.72, x + .075, 3.16, .02); t.met(q, .06 + .10 * ss(2.72, 3.16, t.y) + .012 * np.cos((t.x - x) / .15 * 6.28 * 1.5), t.pierre()); t.met(t.C(x, 2.80, .055), .13, t.pierre()); t.met(t.C(x, 2.80, .022), .15, t.pierre())
	k = np.maximum(np.abs(t.x) - (.10 + .05 * (t.y - 2.66)), np.maximum(2.64 - t.y, t.y - 3.10)); t.met(k, .10 + .03 * np.cos(t.x * 60) * ss(2.7, 2.9, t.y), t.pierre())
	for i in range(7): a = (i - 3) * .42; t.met(t.C(.17 * math.sin(a), 2.84 + .10 * math.cos(a), .034), .13, t.pierre())
	for x in np.arange(-1.0, 1.01, .075): t.met(t.R(x - .02, 3.13, x + .02, 3.175), .095, t.pierre())
	t.ouvre(dl, y0, y1, .30); t.croisee(dl, y0, y1, 2.22, .42, 3); return t
def etage():
	t = Toile(2.8, 3.25, 2); dl, y0, y1 = .58, .28, 2.46; d = np.maximum(np.maximum(np.abs(t.x) - dl, t.y - y1), y0 - .0 - t.y); t.moule(np.maximum(np.abs(t.x) - dl, np.maximum(t.y - y1, -9)) + np.where(t.y < y0, 9, 0), [(0, .02), (.014, .05), (.055, .05), (.065, .03), (.13, .03), (.145, .062), (.175, .062), (.19, 0)])
	for x in (-.70, .70): t.met(t.R(x - .12, 2.30, x + .12, 2.68, .01), .05, t.pierre())
	k = np.maximum(np.abs(t.x) - (.085 + .07 * (t.y - 2.42)), np.maximum(2.42 - t.y, t.y - 2.86)); t.met(k, .085, t.pierre()); t.met(np.maximum(k + .025, 0 * k - 1), .10, t.pierre()); t.met(t.C(0, 2.72, .045), .13, t.pierre())
	t.bande(2.70, [(0, 0), (.01, .04), (.05, .05), (.08, .11), (.11, .11), (.115, 0)], -.86, 0 - .09); t.bande(2.70, [(0, 0), (.01, .04), (.05, .05), (.08, .11), (.11, .11), (.115, 0)], .09, .86); t.appui(.80, y0, .10, .09); t.ouvre(dl, y0, y1, .28); t.croisee(dl, y0, y1, 2.05, .0, 3); return t
def simple():
	t = Toile(2.9, 3.2, 3); dl, y0, y1 = .52, .80, 2.42; t.moule(np.maximum(np.abs(t.x) - dl, t.y - y1) + np.where(t.y < y0, 9, 0), [(0, .02), (.10, .022), (.115, 0)]); t.appui(.68, y0, .08, .06); t.ouvre(dl, y0, y1, .22); t.croisee(dl, y0, y1, None, .0, 3, dorm=.045, bat=.05); return t
def boutique():
	t = Toile(2.8, 4.2, 4); w = t.bois(.95); t.met(t.R(-9, 0, 9, 3.72), .05, w, 1)
	for x in (-1.4, 1.4): t.met(t.R(x - .20, 0, x + .20, 3.02), .09, w, 1); t.panneau(x - .15, .55, x + .15, 2.7, .016, .035, .09); t.met(t.R(x - .24, 0, x + .24, .26), .11, w, 1); t.met(t.R(x - .24, 2.86, x + .24, 3.04), .12, w, 1)
	t.met(t.R(-9, 3.04, 9, 3.56), .07, w * .92, 1); t.bande(3.56, [(0, .07), (.02, .10), (.05, .11), (.08, .17), (.13, .24), (.17, .24), (.18, 0)], col=w, p=1); t.met(t.R(-9, 3.0, 9, 3.05), .10, w, 1)
	t.met(t.R(-9, 0, 9, .16), .10, (.36, .35, .34), 0)
	for i in range(2): a = -1.15 + i * 1.16; t.panneau(a + .05, .22, a + 1.09, .60, .02, .05, .05)
	t.ouvre(1.16, .66, 2.94, .10); t.met(t.R(-1.16, .66, 1.16, 2.94), 0, w, 1); t.met(t.R(-1.11, .72, 1.11, 2.40), -.02, VER, 0, 1)
	for i in range(3): a = -1.11 + i * .75; t.met(t.R(a, 2.47, a + .71, 2.89), -.02, VER, 0, 1)
	t.met(t.R(-.02, .72, .02, 2.42), .02, w, 1); return t
def cafe():
	t = Toile(2.8, 4.2, 5); w = t.bois(.9); t.met(t.R(-9, 0, 9, 3.72), .04, w, 1); t.met(t.R(-9, 3.04, 9, 3.56), .08, w * .9, 1); t.bande(3.56, [(0, .08), (.03, .10), (.10, .16), (.15, .16), (.16, 0)], col=w, p=1)
	for x in (-1.4, 1.4): t.met(t.R(x - .11, 0, x + .11, 3.0), .10, w, 1); t.panneau(x - .08, .4, x + .08, 2.8, .012, .025, .10)
	t.met(t.R(-9, 0, 9, .14), .09, (.36, .35, .34), 0); t.ouvre(1.27, .14, 2.98, .16); t.met(t.R(-1.27, .14, 1.27, 2.98), 0, w, 1)
	for i in range(3):
		a = -1.24 + i * .835; t.met(t.R(a, .16, a + .815, 2.32), .02, w, 1); t.panneau(a + .07, .24, a + .745, .66, .018, .04, .02); t.met(t.R(a + .07, .74, a + .745, 2.24), -.01, VER, 0, 1); t.met(t.R(a + .05, 2.40, a + .765, 2.93), -.01, VER, 0, 1)
		if i == 1: t.met(t.R(a + .66, 1.05, a + .69, 1.45, .01), .06, (.62, .48, .22), 0)
	return t
def cochere():
	t = Toile(2.8, 4.2, 6); dl, y1 = 1.05, 3.62; arc = lambda e: np.where(t.y > 2.55, np.hypot(t.x, t.y - 2.55) - dl - e, np.abs(t.x) - dl - e); t.moule(arc(0), [(0, .02), (.02, .07), (.09, .07), (.10, .045), (.20, .045), (.22, .09), (.27, .09), (.285, 0)])
	for i in range(-3, 4):
		if i: a = i * .4; d = np.abs((t.x) * math.cos(a) - (t.y - 2.55) * math.sin(a)); k = (d < .004) & (arc(0) > .02) & (arc(0) < .27) & (t.y > 2.6); t.h[k] -= .02
	k = np.maximum(np.abs(t.x) - (.13 + .09 * (t.y - 3.5)), np.maximum(3.52 - t.y, t.y - 4.05)); t.met(k, .14, t.pierre()); t.met(t.C(0, 3.80, .075), .19, t.pierre())
	t.baie = (dl / t.W, 0, 2.40 / t.H, .34); ins = arc(0) < 0; t.met(np.where(ins, -1., 1.), 0, t.bois(.92), 1); t.met(np.maximum(arc(-.07), 2.50 - t.y), -.02, VER, 0, 1)
	for i in range(1, 8): a = i * math.pi / 8 - math.pi / 2; d = np.abs(t.x * math.cos(a) - (t.y - 2.5) * math.sin(a)); t.met(np.maximum(np.maximum(d - .014, arc(-.05)), 2.5 - t.y), .02, t.bois(), 1)
	t.met(t.R(-dl, 2.40, dl, 2.54), .05, t.bois(.95), 1); t.met(np.maximum(np.hypot(t.x, t.y - 2.5) - .28, 2.5 - t.y), .03, t.bois(), 1)
	for s in (-1, 1):
		a, b_ = (.03, .98) if s > 0 else (-.98, -.03); t.met(t.R(a, .06, b_, 2.38), .03, t.bois(), 1); m = .07
		for y0_, y1_ in ((.18, .80), (.92, 1.72), (1.84, 2.28)): t.panneau(a + m, y0_, b_ - m, y1_, .03, .07, .03)
		t.met(t.C(s * .12, 1.32, .035), .09, (.58, .44, .2), 0); t.met(t.C(s * .5, 1.32, .16), .05, t.bois(), 1); t.met(np.abs(t.C(s * .5, 1.32, .11)) - .012, .075, t.bois(), 1)
	t.met(t.R(-dl, 0, dl, .07), .03, (.40, .39, .37)); return t
def entresol():
	t = Toile(2.8, 4.2, 7); t.met(t.R(-9, 0, 9, 3.95), .05, t.pierre())
	for i in range(11): y = i * .38; t.met(np.abs(t.y - y) - .016, .02, t.pierre() * .82)
	for i in range(10):
		for x in ((-1.4, 0, 1.4) if i % 2 else (-.7, .7)): t.met(np.maximum(np.abs(t.x - x) - .012, np.abs(t.y - (i + .5) * .38) - .175), .025, t.pierre() * .85)
	t.met(t.R(-9, 0, 9, .5), .09, t.pierre() * .9); dl, y0, y1 = .60, 1.15, 3.25; t.moule(np.maximum(np.abs(t.x) - dl, t.y - y1) + np.where(t.y < y0, 9, 0), [(0, .04), (.02, .08), (.10, .08), (.12, .05)])
	for i in range(-2, 3): k = np.maximum(np.abs(t.x - i * .26 - (t.y - 3.25) * i * .10) - .125, np.maximum(3.27 - t.y, t.y - 3.76)); t.met(k, .085 if i else .12, t.pierre())
	t.appui(.78, y0, .12, .12); t.ouvre(dl, y0, y1, .28); t.croisee(dl, y0, y1, 2.75, 0, 3)
	for x in np.arange(-.48, .49, .12): t.met(np.abs(t.x - x) + np.where((t.y > y0) & (t.y < 2.0), 0, 9) - .010, .10, (.05, .05, .055), 0)
	for y in (y0 + .12, 1.92): t.met(t.R(-dl, y - .012, dl, y + .012), .11, (.05, .05, .055), 0)
	return t
def volet(t, a, b, y0, y1, persienne, h=.045):
	w = t.bois(1.); t.met(t.R(a, y0, b, y1, .004), h, w, 1)
	if persienne:
		for u0, u1 in ((y0 + .08, y0 + (y1 - y0) * .5 - .04), (y0 + (y1 - y0) * .5 + .04, y1 - .08)): k = t.R(a + .07, u0, b - .07, u1); f = ((t.y - u0) / .042) % 1; t.met(k, h - .016 + .020 * f, w * (.55 + .45 * f)[..., None], 1)
	else:
		n = max(3, round((b - a) / .13))
		for i in range(1, n): x = a + (b - a) * i / n; t.met(np.maximum(np.abs(t.x - x) - .004, t.R(a, y0, b, y1)), h - .012, w * .6, 1)
		for y in (y0 + .22, y1 - .22): t.met(t.R(a + .02, y - .05, b - .02, y + .05), h + .022, w * 1.02, 1)
		y = lambda x: y0 + .27 + (x - a) / (b - a) * (y1 - y0 - .54); d = (t.y - y(t.x)) * .5; t.met(np.maximum(np.abs(d) - .045, t.R(a + .02, y0 + .27, b - .02, y1 - .27)), h + .022, w, 1)
	for y in (y0 + .22, y1 - .22): t.met(t.R(a, y - .012, b - .06, y + .012), h + .03, (.08, .08, .08), 0)
def chaine(t, dl, y0, y1, harpe=True):
	"""Encadrement de pierre harpé, blocs inégaux."""
	n = 6
	for s in (-1, 1):
		for i in range(n):
			a, b = y0 + (y1 - y0) * i / n, y0 + (y1 - y0) * (i + 1) / n; l = (.24 if (i % 2) else .14) if harpe else .15; x0, x1 = (dl, dl + l) if s > 0 else (-dl - l, -dl); t.met(t.R(x0, a + .006, x1, b - .006, .012), .022 + .01 * t.r.random(), t.pierre() * (.94 + .1 * t.r.random()))
	t.met(t.R(-dl - .20, y1, dl + .20, y1 + .22, .015), .028, t.pierre() * .98)
def volets(clos=False):
	t = Toile(2.8, 2.8, 8 + clos); dl, y0, y1 = .50, .85, 2.16; chaine(t, dl, y0, y1); t.appui(.64, y0, .09, .06); t.ouvre(dl, y0, y1, .24 if not clos else .10)
	if clos: volet(t, -.49, -.005, y0, y1, False, .0); volet(t, .005, .49, y0, y1, False, .0); return t
	t.croisee(dl, y0, y1, None, 0, 4, dorm=.04, bat=.045, petit=.026)
	for s in (-1, 1): a, b = (.53, 1.03) if s > 0 else (-1.03, -.53); volet(t, a, b, y0 - .02, y1 + .02, True); t.met(t.C(s * 1.0, y0 - .06, .018), .06, (.07, .07, .07), 0)
	return t
def porte():
	t = Toile(2.8, 2.8, 10); dl, y1 = .48, 2.18; chaine(t, dl, 0, y1); t.ouvre(dl, .0, y1, .26); w = t.bois(.98); t.met(t.R(-dl, 0, dl, y1), 0, w, 1); t.met(t.R(-dl + .05, .10, dl - .05, 1.82), .02, w, 1)
	for i in range(1, 6): x = -dl + .05 + i * .143; t.met(np.maximum(np.abs(t.x - x) - .004, t.R(-dl + .05, .10, dl - .05, 1.1)), .008, w * .6, 1)
	t.met(t.R(-.30, 1.18, .30, 1.72), 0, VER, 0, 1)
	for x in (-.1, .1): t.met(t.R(x - .012, 1.18, x + .012, 1.72), .02, w, 1)
	t.met(t.R(-.36, 1.10, .36, 1.17), .035, w, 1); t.met(t.R(-dl + .05, 1.88, dl - .05, y1 - .05), -.0, VER, 0, 1); t.met(t.R(.30, 1.0, .34, 1.08, .01), .05, (.5, .4, .2), 0); t.met(t.R(-dl, 0, dl, .10), .03, t.pierre() * .8); t.met(t.R(-.62, 0, .62, .05), .10, t.pierre() * .85); return t
def pavillon():
	t = Toile(3.3, 2.85, 11); dl, y0, y1 = .82, .88, 2.18
	for i in range(-7, 8): x = i * .137; k = np.maximum(np.abs(t.x - x - (t.y - y1) * i * .018) - .062, np.maximum(y1 - t.y, t.y - y1 - .24)); t.met(k, .02, np.array([.58, .34, .25] if i % 2 else [.80, .74, .62]) * (1 + .05 * t.b + .04 * t.b2)[..., None])
	for s in (-1, 1): a, b = (dl, dl + .11) if s > 0 else (-dl - .11, -dl); t.met(t.R(a, y0, b, y1), .02, t.pierre())
	t.appui(.98, y0, .08, .08); t.ouvre(dl, y0, y1, .20); t.met(t.R(-dl, y1 - .20, dl, y1), .03, t.bois(.92), 1); t.croisee(dl, y0, y1 - .19, None, 0, 1, dorm=.05, bat=.055, vant=3)
	for s in (-1, 1): a, b = (.95, 1.40) if s > 0 else (-1.40, -.95); volet(t, a, b, y0 - .02, y1 + .0, True, .035)
	return t
def bande():
	t = Toile(3.6, 2.9, 12); g = np.array([.62, .64, .65]) * (1 + .02 * t.fh)[..., None]; dl, y0, y1 = 1.58, .98, 2.52; t.met(t.R(-1.62, .18, 1.62, .94), .015, t.bois(.98), 1)
	for x in (-.54, .54): t.met(t.R(x - .008, .18, x + .008, .94), .0, (.25, .25, .25), 0)
	t.bande(.94, [(0, .02), (.015, .06), (.04, .06), (.05, 0)], -1.64, 1.64, g); t.ouvre(dl, y0, y1, .16); t.met(t.R(-dl, y0, dl, y1), 0, g)
	for i in range(3):
		a = -1.55 + i * 1.04; o = (i == 1) * .03; t.met(t.R(a, y0 + .03, a + 1.02, y1 - .03), .012 + o, g); t.met(t.R(a + .055, y0 + .085 + (.42 if i != 1 else 0), a + .965, y1 - .085), -.01, VER, 0, 1)
		if i != 1: t.met(t.R(a + .055, y0 + .085, a + .965, y0 + .45), -.01, VER, 0, 1)
	return t
def loggia():
	t = Toile(3.6, 2.9, 13); g = np.array([.66, .67, .67]) * (1 + .02 * t.fv)[..., None]; dl, y0, y1 = 1.66, .14, 2.66; t.ouvre(dl, y0, y1, 1.15); t.met(t.R(-dl, y0, dl, y1), 0, np.array([.70, .69, .66]) * (1 + .02 * t.b2)[..., None]); t.met(t.R(-1.5, y0, .62, 2.42), .02, g)
	for i in range(2): a = -1.46 + i * 1.03; t.met(t.R(a, y0 + .06, a + 1.0, 2.36), .0, VER, 0, 1); t.met(t.R(a, 1.06, a + 1.0, 1.10), .02, g)
	t.met(t.R(.85, 1.0, 1.45, 2.3), .02, g); t.met(t.R(.90, 1.05, 1.40, 2.25), .0, VER, 0, 1); return t
def atelier():
	t = Toile(3.8, 5.0, 14); dl, y0, y1 = 1.32, 1.15, 3.95; fe = np.array([.20, .23, .22])
	def arc(e): return np.maximum(np.abs(t.x) - dl - e, np.where(t.y > 3.55, np.hypot(t.x, t.y - 1.37) - 2.55 - e, -9))
	for i in range(-9, 10): a = i * .062; k = np.maximum(np.abs(t.x * math.cos(a) - (t.y - 1.37) * math.sin(a)) - .072, np.maximum(2.55 - np.hypot(t.x, t.y - 1.37), np.hypot(t.x, t.y - 1.37) - 2.86)); t.met(np.where(t.y > 3, k, 1), .025, np.array([.60, .37, .28]) * (.9 + .2 * t.r.random()) * (1 + .05 * t.b)[..., None])
	t.appui(1.46, y0, .11, .08); t.baie = (dl / t.W, y0 / t.H, 3.54 / t.H, .16); b = (np.abs(t.x) < dl) & (t.y > y0) & (t.y < 3.94); ins = b & (arc(0) <= 0); t.met(np.where(ins, -1., 1.), -.01, VER, 0, 1)
	for i in range(7): x = -dl + i * dl / 3; t.met(np.where(ins, np.abs(t.x - x) - (.028 if i % 2 == 0 else .014), 1), .012, fe, .6)
	for i in range(9): y = y0 + .02 + i * .345; t.met(np.where(ins, np.abs(t.y - y) - .014, 1), .012, fe, .6)
	g = np.random.default_rng(3)
	for i in range(6):
		for j in range(8):
			if g.random() < .10: t.met(np.where(ins, t.R(-dl + i * dl / 3 + .02, y0 + .035 + j * .345, -dl + (i + 1) * dl / 3 - .02, y0 + .35 + j * .345), 1), 0, (.42, .42, .38), 0, .15)
	return t
def magasin():
	t = Toile(4.0, 4.0, 15); w = np.array([.30, .36, .33]) * (1 + .03 * t.b2)[..., None]
	for x in (-2, 2): t.met(t.R(x - .30, 0, x + .30, 4), .10, t.pierre()); t.panneau(x - .22, .3, x + .22, 3.2, .03, .06, .10); t.met(t.C(x, 3.55, .15), .15, t.pierre()); t.met(np.abs(t.C(x, 3.55, .10)) - .02, .18, t.pierre()); 
	t.bande(3.70, [(0, .10), (.03, .14), (.12, .15), (.2, .24), (.27, .24), (.28, .08)]); t.ouvre(1.70, .10, 3.55, .30); t.met(t.R(-1.7, .1, 1.7, 3.55), 0, w); t.met(t.R(-1.62, .55, 1.62, 2.55), -.02, VER, 0, 1); t.met(t.R(-1.7, .1, 1.7, .5), .02, w); 
	for i in range(4): t.panneau(-1.62 + i * .82, .16, -.85 + i * .82, .46, .02, .04, .02)
	for x in (-.56, .56): t.met(t.R(x - .03, .5, x + .03, 2.6), .04, w)
	for i in range(3):
		c = -1.10 + i * 1.10; t.met(np.maximum(np.hypot((t.x - c) / .5, (t.y - 2.64) / .80) * .5 - .5, 2.64 - t.y), -.02, VER, 0, 1)
		for a in (-.7, 0, .7): d = np.abs((t.x - c) * math.cos(a) - (t.y - 2.64) * math.sin(a)); t.met(np.maximum(np.maximum(d - .014, np.hypot((t.x - c) / .5, (t.y - 2.64) / .80) * .5 - .5), 2.64 - t.y), .02, w)
	return t
def ogive():
	t = Toile(3.0, 6.6, 16); pi = t.pierre()
	def og(cx, w, ys): r = w * 2.0; return np.where(t.y > ys, np.maximum(np.hypot(t.x - cx + (r - w), t.y - ys), np.hypot(t.x - cx - (r - w), t.y - ys)) - r, np.abs(t.x - cx) - w)
	d = np.maximum(og(0, .95, 4.05), .85 - t.y); t.moule(d, [(-.16, -.20), (-.10, -.12), (-.09, -.05), (-.03, -.05), (0, .0), (.02, .06), (.08, .07), (.10, .03), (.15, .03), (.17, .10), (.22, .10), (.24, 0)]); t.met(d + .16, -.22, pi * .85)
	vit = np.minimum(np.minimum(np.maximum(og(-.41, .33, 3.55), 1.0 - t.y), np.maximum(og(.41, .33, 3.55), 1.0 - t.y)), np.minimum.reduce([t.C(.21 * math.sin(a), 4.72 + .21 * math.cos(a), .16) for a in (0, 2.094, 4.189)])); g = np.random.default_rng(6); q = np.minimum.reduce([np.hypot(t.x - a, t.y - b) for a, b in zip(g.uniform(-.8, .8, 2), g.uniform(1, 5, 2))]); ix, iy = np.floor(t.x / .11 + .35 * np.sin(t.y * 9)), np.floor(t.y / .15); hh = np.modf(np.abs(np.sin(ix * 12.98 + iy * 78.2) * 43758.5))[0]; pal = np.array([[.05, .08, .26], [.26, .04, .05], [.06, .20, .12], [.30, .22, .06], [.05, .06, .16], [.14, .16, .30]]); co = pal[(hh * 5.99).astype(int)]
	t.moule(vit, [(0, -.17), (.03, -.10), (.055, -.10), (.075, -.17)], pi); t.met(vit, -.26, co, 0, .35); fx, fy = (t.x / .11 + .35 * np.sin(t.y * 9)) % 1, (t.y / .15) % 1; t.met(np.maximum(vit, np.minimum(np.minimum(fx, 1 - fx) * .11, np.minimum(fy, 1 - fy) * .15) - .006), -.25, (.03, .03, .03), 0, 0); t.bande(.72, [(0, 0), (.02, .06), (.10, .12), (.13, .12), (.15, 0)], -1.15, 1.15); return t
TYPES = [noble, etage, simple, boutique, cafe, cochere, entresol, volets, lambda: volets(True), porte, pavillon, bande, loggia, atelier, magasin, ogive]
NOMS = ["BOULANGERIE", "CAFÉ", "PHARMACIE", "LIBRAIRIE", "QUINCAILLERIE", "BOUCHERIE", "ÉPICERIE", "CHAPEAUX", "COIFFEUR", "FLEURS", "TAILLEUR", "HORLOGER", "BRASSERIE", "MERCERIE", "CHAUSSURES", "ŒUFS & VOLAILLES"]
def enseignes():
	im = Image.new("RGB", (1024, 2048)); d = ImageDraw.Draw(im); pol = [PROJ + "/polices/" + f for f in sorted(os.listdir(PROJ + "/polices")) if f.endswith(".ttf")] + [q for q in ("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf") if os.path.exists(q)]
	fo = [((26, 44, 36), (214, 178, 92)), ((60, 16, 18), (226, 196, 120)), ((225, 214, 188), (40, 50, 60)), ((22, 30, 48), (222, 206, 160)), ((34, 30, 28), (210, 170, 80)), ((196, 180, 140), (90, 24, 20))]
	for i, n in enumerate(NOMS):
		f, c = fo[(i * 5 + 1) % 6]; y = i * 128; d.rectangle([0, y, 1024, y + 127], fill=f); d.rectangle([14, y + 12, 1009, y + 115], outline=c, width=3); t = 78
		while True:
			po = ImageFont.truetype(pol[i % len(pol)], t); b = d.textbbox((0, 0), n, font=po)
			if b[2] - b[0] < 900: break
			t -= 4
		x, yy = 512 - (b[0] + b[2]) / 2, y + 64 - (b[1] + b[3]) / 2; d.text((x + 3, yy + 3), n, font=po, fill=tuple(int(v * .5) for v in f)); d.text((x, yy), n, font=po, fill=c)
	a = np.asarray(im).astype(np.float32); g = np.random.default_rng(2).normal(size=a.shape[:2]); u = gf(g, (3, 60)); u /= u.std(); a *= (.93 + .05 * u)[..., None]; Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize((512, 1024), Image.LANCZOS).save(PROJ + "/matieres_ville/enseignes.webp", quality=88)
def fer():
	"""Trois garde-corps de 1 m de haut, raccordables : volutes, losanges, barreaux."""
	N = 512; o = np.zeros((3 * N, N, 4), np.uint8); y, x = np.mgrid[0:N, 0:N].astype(np.float32) / N; y = 1 - y; px = 1 / N
	for k in range(3):
		d = np.minimum(np.abs(y - .955) - .024, np.abs(y - .06) - .014); d = np.minimum(d, np.abs(y - .85) - .009); s = lambda q, w: np.abs(q) - w
		if k == 0:
			for i in range(5): d = np.minimum(d, np.maximum(s(x - i * .25, .010), y - .955))
			for i in range(4):
				cx = .125 + i * .25
				for cy, sg in ((.62, 1), (.29, -1)):
					r = np.hypot(x - cx, y - cy); a = np.arctan2((y - cy) * sg, x - cx); d = np.minimum(d, np.maximum(np.abs(r - .045 - .014 * (a + math.pi)) - .008, r - .118)); 
				d = np.minimum(d, np.hypot(x - cx, y - .455) - .028); d = np.minimum(d, s(np.hypot(x - cx, y - .90) - .030, .007))
		elif k == 1:
			for i in range(9): d = np.minimum(d, np.maximum(s(x - i * .125, .007), y - .955))
			for i in range(3):
				for sg in (-1, 1): d = np.minimum(d, np.maximum(np.abs((x - .5 * i) * .86 + sg * (y - .45) * .5) - .008, np.abs(y - .45) - .39))
			d = np.minimum(d, s(np.hypot(x - .25, y - .45) - .10, .010)); d = np.minimum(d, s(np.hypot(x - .75, y - .45) - .10, .010))
		else:
			for i in range(9): d = np.minimum(d, np.maximum(s(x - i * .125, .008), y - .955)); d = np.minimum(d, np.hypot(x - i * .125, (y - .45) * .7) - .018)
			for i in range(8): d = np.minimum(d, np.maximum(s(np.hypot(x - .0625 - i * .125, y - .79) - .055, .006), .79 - y))
		a = np.clip(.5 - d / px / 1.2, 0, 1); g = np.clip(-d / .012, 0, 1); o[k * N:(k + 1) * N, :, 3] = (a * 255).astype(np.uint8); o[k * N:(k + 1) * N, :, :3] = (90 + 130 * np.sqrt(np.clip(g, 0, 1)))[..., None].astype(np.uint8)
	Image.fromarray(o).save(PROJ + "/matieres_ville/fer.webp", lossless=True)
if __name__ == "__main__":
	A = np.zeros((4 * S, 4 * S, 4), np.uint8); B = A.copy(); ba = []
	for k, f in enumerate(TYPES): t = f(); c, n = t.rend(); j, i = k // 4 * S, k % 4 * S; A[j:j + S, i:i + S] = c * 255 + .5; B[j:j + S, i:i + S] = np.clip(n, 0, 1) * 255 + .5; ba.append([round(float(v), 4) for v in t.baie]); print(k, ba[-1], flush=True)
	Image.fromarray(A).save(PROJ + "/matieres_ville/fac_col.webp", quality=90, method=3, exact=True); Image.merge("RGBA", [c.resize((c.width // 2, c.height // 2), Image.BOX) for c in Image.fromarray(B).split()]).save(PROJ + "/matieres_ville/fac_nor.webp", quality=92, method=3, exact=True); json.dump(ba, open(PROJ + "/outils/ville/baies.json", "w")); enseignes(); fer()
	if len(sys.argv) > 3:
		m = np.array([200, 190, 170]); a = A[..., 3:] / 255.; c = A[..., :3] * a + m * (1 - a); l = np.clip((B[..., 0:1] / 127.5 - 1) * -.6 + (B[..., 1:2] / 127.5 - 1) * .7 + .85, .1, 1.6); c = c * l; c = np.where(B[..., 3:] > 128, [60, 80, 100], c); Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).resize((1600, 1600), Image.LANCZOS).save(sys.argv[3])
