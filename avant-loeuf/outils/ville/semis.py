"""Arbres et mobilier : python3 outils/ville/semis.py <brut> <projet> (après ville.py, avant sol.py). Modèles obj_<nom>.bin et matieres_ville/semis.json.
Chaque objet : [genre, x, z, angle, échelle]. Les arbres viennent de matieres/arbres.glb (genres « a: »)."""
import sys, json, math
import numpy as np
import shapely
from shapely.geometry import Polygon, Point, LineString
from shapely.strtree import STRtree
import plan as P
from maille import *
BRUT, PROJ = sys.argv[1], sys.argv[2]; R = np.random.default_rng(77); u = lambda a, b: float(R.uniform(a, b))
FER, VERT, BOISC, BOISF, BLANC, ROUGE = (.10, .11, .11), (.10, .17, .13), (1.0, .92, .78), (.62, .52, .42), (.95, .93, .88), (.62, .12, .09)

# --- Modèles
class Objet(Maille):
	def tri(s, P_, N, F, couche, col, ao=1., drap=0):
		k = s.k
		for p, n in zip(P_, N): s.p.append(np.asarray(p, float)); s.n.append(n); s.t.append((0, 0)); s.t2.append((0, 0)); s.c.append((*col, ao)); s.c0.append((drap, couche, -1, ao))
		for a, b, c in F:
			g = np.cross(np.subtract(P_[b], P_[a]), np.subtract(P_[c], P_[a])); m = np.asarray(N[a]) + N[b] + N[c]; s.i += [k + a, k + b, k + c] if g @ m < 0 else [k + a, k + c, k + b]
		s.k += len(P_)
	def tour(s, pr, n, couche, col, c=(0, 0, 0), drap=0, dur=False, ao=1.):
		"""Solide de révolution : profil [(r, y)] de bas en haut."""
		for i in range(len(pr) - 1):
			(r0, y0), (r1, y1) = pr[i], pr[i + 1]; dn = nor((y1 - y0, r0 - r1, 0)); P_, N, F = [], [], []
			for j in range(n + 1): t = 2 * math.pi * j / n; ct, st = math.cos(t), math.sin(t); P_ += [(c[0] + r0 * ct, c[1] + y0, c[2] + r0 * st), (c[0] + r1 * ct, c[1] + y1, c[2] + r1 * st)]; N += [np.array([dn[0] * ct, dn[1], dn[0] * st])] * 2
			for j in range(n): a = j * 2; F += [(a, a + 1, a + 2), (a + 1, a + 3, a + 2)]
			s.tri(P_, N, F, couche, col, ao, drap)
	def barre(s, a, b, r, couche, col, n=5, r2=None, drap=0):
		a, b = np.asarray(a, float), np.asarray(b, float); d = nor(b - a); x = nor(np.cross(d, (0, 1, 0) if abs(d[1]) < .9 else (1, 0, 0))); y = np.cross(d, x); P_, N, F = [], [], []; r2 = r if r2 is None else r2
		for j in range(n + 1): t = 2 * math.pi * j / n; q = x * math.cos(t) + y * math.sin(t); P_ += [a + q * r, b + q * r2]; N += [q, q]
		for j in range(n): k = j * 2; F += [(k, k + 1, k + 2), (k + 1, k + 3, k + 2)]
		s.tri(P_, N, F, couche, col, 1., drap)
	def tole(s, P_, couche, col, drap=0):       # panneau vu des deux côtés
		P_ = [np.asarray(q, float) for q in P_]; n = nor(np.cross(P_[1] - P_[0], P_[2] - P_[0])); F = [(0, i, i + 1) for i in range(1, len(P_) - 1)]
		for g in (1, -1): s.tri(P_, [n * g] * len(P_), F, couche, col, 1., drap)
	def anneau(s, c, r, e, couche, col, n=14, axe=2):
		q = lambda t: np.array(c, float) + (np.array([math.cos(t) * r, math.sin(t) * r, 0]) if axe == 2 else np.array([math.cos(t) * r, 0, math.sin(t) * r]))
		for j in range(n): s.barre(q(2 * math.pi * j / n), q(2 * math.pi * (j + 1) / n), e, couche, col, 3)
OBJ = {}
def objet(nom, force): m = Objet(); OBJ[nom] = [m, force]; return m
m = objet("reverbere", 3.0); m.tour([(.24, 0), (.24, .10), (.17, .16), (.17, .62), (.20, .66), (.12, .74), (.075, .95), (.055, 3.1), (.09, 3.16), (.04, 3.24), (.04, 3.42)], 8, METAL, FER)
m.barre((-.30, 3.02, 0), (.30, 3.02, 0), .018, METAL, FER, 4); m.tour([(.10, 3.42), (.21, 3.98)], 6, LISSE, (1.0, .92, .70), drap=1); m.tour([(.24, 3.98), (.25, 4.02), (.12, 4.20), (.10, 4.28), (.03, 4.34), (.02, 4.46)], 6, METAL, FER); [m.barre((.10 * math.cos(t), 3.42, .10 * math.sin(t)), (.215 * math.cos(t), 3.99, .215 * math.sin(t)), .012, METAL, FER, 3) for t in np.arange(6) * math.pi / 3]
m = objet("lampe", 2.6); m.tour([(.13, 0), (.12, .3), (.075, 5.0), (.05, 5.4)], 7, BOIS, BOISF); m.barre((0, 5.0, 0), (0, 5.35, -.8), .025, METAL, FER, 5); m.barre((0, 5.35, -.8), (0, 5.25, -1.25), .025, METAL, FER, 5); m.tour([(.07, .10), (.30, -.10)], 9, METAL, BLANC, (0, 5.22, -1.25)); m.tour([(.0, -.17), (.08, -.12), (.10, -.04), (.05, .05)], 7, LISSE, (1.0, .92, .70), (0, 5.20, -1.25), drap=1)
m = objet("poteau", 3.2); m.tour([(.16, 0), (.10, 7.6), (.0, 7.7)], 7, BOIS, BOISF); [m.boite((0, y, 0), (1.5, .10, .10), BOIS, BOISF) for y in (7.2, 6.7)]; [m.tour([(.02, 0), (.045, .04), (.05, .12), (.03, .16), (0, .17)], 6, LISSE, (.85, .88, .86), (x, y + .05, 0)) for y in (7.2, 6.7) for x in (-.65, -.3, .3, .65)]
m = objet("banc", .9); [m.boite((0, .44, z), (1.7, .035, .075), BOIS, VERT) for z in (-.17, -.08, .01, .10)]; [m.boite((0, y, .20 + (y - .5) * .22), (1.7, .075, .03), BOIS, VERT) for y in (.60, .71, .82)]; [m.barre(a, b, .022, METAL, FER, 5) for x in (-.68, .68) for a, b in (((x, 0, -.18), (x, .42, -.12)), ((x, 0, .26), (x, .42, .10)), ((x, .42, .10), (x, .86, .28)), ((x, .42, -.20), (x, .42, .12)))]
m = objet("poubelle", .6); m.tour([(.20, 0), (.25, .56), (.27, .58), (.27, .62)], 11, ZINC, (.36, .38, .39)); m.tour([(.285, .60), (.285, .64), (.16, .72), (0, .74)], 11, ZINC, (.42, .44, .45)); m.barre((-.07, .76, 0), (.07, .76, 0), .018, ZINC, (.3, .32, .34), 4); [m.tour([(.215 + y * .09, y), (.228 + y * .09, y + .02), (.215 + y * .09 + .004, y + .04)], 11, ZINC, (.30, .32, .33)) for y in (.16, .36)]
m = objet("cloture", 1.0)
for i in range(13): x = -1.2 + i * .2; h = .92 + .03 * math.sin(i * 2.3); m.boite((x, h / 2, 0), (.085, h, .022), BOIS, BLANC, ao0=.7); m.tole([(x - .042, h, 0), (x + .042, h, 0), (x, h + .07, 0)], BOIS, BLANC)
[m.boite((0, y, .03), (2.5, .07, .03), BOIS, BLANC) for y in (.28, .72)]; [m.boite((x, .52, .06), (.09, 1.04, .09), BOIS, BLANC) for x in (-1.2,)]
m = objet("muret", 2.8); m.boite((0, .58, 0), (4.02, 1.2, .40), MOELLON, (.96, .92, .84), ao0=.6); m.boite((0, 1.23, 0), (4.02, .12, .52), PIERRE, (.86, .84, .78)); 
m = objet("tonneau", .7); m.tour([(.24, 0), (.30, .25), (.32, .42), (.30, .60), (.24, .84), (.22, .84), (.0, .82)], 11, BOIS, BOISF); [m.tour([(r, y), (r + .012, y + .025), (r, y + .05)], 11, METAL, (.35, .33, .31)) for r, y in ((.268, .10), (.312, .28), (.312, .52), (.268, .70))]
m = objet("cageot", .5); [m.boite((0, .06 + i * .11, z * .20), (.62, .08, .016), BOIS, BOISC) for i in range(3) for z in (-1, 1)]; [m.boite((x * .30, .06 + i * .11, 0), (.016, .08, .40), BOIS, BOISC) for i in range(3) for x in (-1, 1)]; m.boite((0, .02, 0), (.6, .02, .4), BOIS, BOISC)
for i in range(14): c = (u(-.24, .24), .26 + u(0, .06), u(-.14, .14)); m.tour([(0, -.05), (.05, -.02), (.05, .02), (0, .05)], 6, LISSE, [(.72, .16, .10), (.42, .55, .12), (.85, .48, .12)][i % 3], c)
m = objet("charrette", 1.5); m.boite((0, .78, 0), (1.3, .06, 2.3), BOIS, BOISF); [m.boite((x * .66, 1.02, 0), (.05, .42, 2.3), BOIS, BOISF) for x in (-1, 1)]; [m.boite((x * .5, .80, -1.95), (.07, .07, 1.7), BOIS, BOISF) for x in (-1, 1)]
for x in (-.82, .82):
	c = np.array([x, .58, .25]); [m.barre(c + (0, math.cos(t) * .56, math.sin(t) * .56), c + (0, math.cos(t + .4488) * .56, math.sin(t + .4488) * .56), .04, BOIS, BOISF, 4) for t in np.arange(14) * .4488]; [m.barre(c, c + (0, math.cos(t) * .55, math.sin(t) * .55), .022, BOIS, BOISF, 3) for t in np.arange(7) * .8976]
	m.barre(c - (.08, 0, 0), c + (.08, 0, 0), .09, BOIS, BOISF, 6)
m.tour([(.95, 0), (1.0, .35), (.78, .72), (.40, .95), (0, 1.02)], 9, DEBRIS, (1.35, 1.12, .55), (0, .98, .1), drap=2)
m = objet("botte", 1.1); m.boite((0, .28, 0), (1.15, .54, .60), DEBRIS, (1.35, 1.12, .55), ao0=.6); [m.boite((x, .28, 0), (.03, .56, .62), BOIS, (.5, .4, .25)) for x in (-.3, .3)]
m = objet("cafe", .8); m.tour([(.24, 0), (.03, .05), (.03, .70)], 8, METAL, FER); m.tour([(.33, .70), (.34, .72), (.33, .735), (0, .735)], 14, LISSE, (.86, .84, .78))
for a in (0, 2.4):
	c = np.array([math.cos(a) * .72, 0, math.sin(a) * .72]); b = nor((c[0], 0, c[2])); t = np.array([-b[2], 0, b[0]]); m.tour([(.19, .44), (.20, .46), (0, .47)], 9, BOIS, (.72, .46, .22), c); [m.barre(c + (b * i + t * j) * .17, c + (b * i + t * j) * .14 + (0, .45, 0), .012, BOIS, BOISF, 4) for i in (-1, 1) for j in (-1, 1)]; q = [c + b * .17 + t * k * .16 + (0, .45, 0) for k in (-1, 1)]; m.barre(q[0], q[0] + b * .06 + (0, .40, 0), .012, BOIS, BOISF, 4); m.barre(q[1], q[1] + b * .06 + (0, .40, 0), .012, BOIS, BOISF, 4); m.barre(q[0] + b * .06 + (0, .40, 0), q[1] + b * .06 + (0, .40, 0), .02, BOIS, (.72, .46, .22), 4); m.barre(q[0] + b * .03 + (0, .22, 0), q[1] + b * .03 + (0, .22, 0), .012, BOIS, (.72, .46, .22), 4)
m = objet("parasol", 1.1); m.tour([(.22, 0), (.22, .08), (.025, .10), (.025, 2.35), (0, 2.5)], 7, METAL, BLANC)
for i in range(8): a, b = i * math.pi / 4, (i + 1) * math.pi / 4; col = ROUGE if i % 2 else BLANC; m.tole([(0, 2.42, 0), (math.cos(a) * 1.25, 1.98, math.sin(a) * 1.25), (math.cos(b) * 1.25, 1.98, math.sin(b) * 1.25)], LISSE, col, 2); m.tole([(math.cos(a) * 1.25, 1.98, math.sin(a) * 1.25), (math.cos(b) * 1.25, 1.98, math.sin(b) * 1.25), (math.cos(b) * 1.27, 1.80, math.sin(b) * 1.27), (math.cos(a) * 1.27, 1.80, math.sin(a) * 1.27)], LISSE, col, 2)
m = objet("colonne", 3.0); m.tour([(.72, 0), (.72, .20), (.62, .28), (.62, .42)], 16, METAL, VERT); m.tour([(.60, .42), (.60, 2.75)], 16, LISSE, (.80, .76, .66)); m.tour([(.66, 2.75), (.80, 2.88), (.80, 2.96), (.66, 3.02), (.60, 3.25), (.34, 3.62), (.10, 3.78), (.06, 4.0), (0, 4.1)], 16, METAL, VERT)
for i in range(11): t = i * 2.4; h, w = u(.5, .9), u(.18, .30); y = u(.6, 1.7); col = [(.62, .15, .10), (.12, .24, .42), (.80, .62, .16), (.82, .78, .68), (.14, .34, .26)][i % 5]; [m.tri([(math.cos(a) * .612, yy, math.sin(a) * .612) for a, yy in ((t - w, y), (t, y), (t, y + h), (t - w, y + h))], [np.array([math.cos(t), 0, math.sin(t)])] * 4, [(0, 1, 2), (0, 2, 3)], LISSE, col), m.tri([(math.cos(a) * .612, yy, math.sin(a) * .612) for a, yy in ((t, y), (t + w, y), (t + w, y + h), (t, y + h))], [np.array([math.cos(t), 0, math.sin(t)])] * 4, [(0, 1, 2), (0, 2, 3)], LISSE, tuple(c * .9 for c in col))]
m = objet("kiosque", 3.4); m.tour([(1.25, 0), (1.25, .95)], 6, BOIS, VERT); m.tour([(1.18, .95), (1.18, 2.25)], 6, LISSE, (.30, .24, .16), drap=1); [m.barre((math.cos(t) * 1.22, 0, math.sin(t) * 1.22), (math.cos(t) * 1.22, 2.3, math.sin(t) * 1.22), .06, METAL, VERT, 4) for t in np.arange(6) * math.pi / 3]; m.tour([(1.62, 2.18), (1.62, 2.30), (1.30, 2.44), (.95, 2.95), (.40, 3.25), (.12, 3.32), (.10, 3.6), (0, 3.75)], 6, ZINC, (.62, .74, .68)); m.boite((0, 1.0, 1.25), (1.5, .05, .55), BOIS, VERT)
for i in range(12): m.boite((-.62 + i % 6 * .25, 1.08 + (i // 6) * .32, 1.22 - i // 6 * .10), (.20, .28, .02), LISSE, [(.85, .82, .74), (.60, .16, .12), (.18, .30, .46)][i % 3])
m = objet("boite", .9); m.boite((0, .75, 0), (.42, .72, .34), METAL, (.78, .60, .12)); m.tour([(.05, 0), (.05, .42)], 6, METAL, FER); m.boite((0, 1.13, 0), (.48, .05, .40), METAL, (.70, .54, .10)); m.boite((0, .98, -.175), (.26, .035, .01), LISSE, (.05, .05, .05))
m = objet("velo", .7)
for z in (-.52, .52): m.anneau((0, .34, z), .33, .017, LISSE, (.06, .06, .06), 14, 2) if False else [m.barre((0, .34 + math.cos(t) * .33, z + math.sin(t) * .33), (0, .34 + math.cos(t + .4488) * .33, z + math.sin(t + .4488) * .33), .017, LISSE, (.06, .06, .06), 3) for t in np.arange(14) * .4488]
[m.barre(a, b, .015, METAL, (.12, .24, .30), 4) for a, b in (((0, .34, .52), (0, .30, .05)), ((0, .30, .05), (0, .82, .22)), ((0, .34, .52), (0, .78, .20)), ((0, .30, .05), (0, .80, -.34)), ((0, .78, .20), (0, .84, -.34)), ((0, .92, -.36), (0, .34, -.52)), ((-.24, .98, -.30), (0, .94, -.38)), ((.24, .98, -.30), (0, .94, -.38)))]; m.boite((0, .88, .24), (.13, .05, .24), LISSE, (.22, .13, .07))
m = objet("borne", .7); m.tour([(.13, 0), (.13, .08), (.09, .14), (.075, .72), (.11, .76), (.11, .82), (.06, .92), (0, .94)], 8, METAL, FER)
m = objet("etal", 1.4); m.boite((0, .80, 0), (2.4, .06, 1.1), BOIS, BOISC); [m.boite((x, .40, z), (.07, .8, .07), BOIS, BOISC) for x in (-1.1, 1.1) for z in (-.48, .48)]; [m.barre((x, 0, z), (x, 2.25 - (z > 0) * .35 * 0, z), .025, METAL, (.6, .6, .58), 4) for x in (-1.2, 1.2) for z in (-.6, .6)]
for i in range(8): x = -1.35 + i * .3375; col = BLANC if i % 2 else [ROUGE, (.14, .34, .24)][0]; m.tole([(x, 2.35, .55), (x + .3375, 2.35, .55), (x + .3375, 2.05, -.95), (x, 2.05, -.95)], LISSE, col, 2); m.tole([(x, 2.05, -.95), (x + .3375, 2.05, -.95), (x + .3375, 1.86, -.98), (x, 1.86, -.98)], LISSE, col, 2)
for i in range(5):
	x = -.95 + i * .47; m.boite((x, .90, -.10), (.42, .16, .72), BOIS, BOISC); col = [(.72, .16, .10), (.42, .55, .12), (.85, .48, .12), (.80, .72, .30), (.30, .42, .14)][i]
	for k in range(9): m.tour([(0, -.06), (.062, -.02), (.062, .02), (0, .06)], 5, LISSE, tuple(c * u(.85, 1.1) for c in col), (x - .13 + k % 3 * .13, 1.0 + u(0, .03), -.36 + k // 3 * .24))
m = objet("fontaine", 4.2); m.tour([(2.3, 0), (2.3, .12), (2.05, .16), (2.05, .62), (2.18, .68), (2.18, .80), (1.85, .80), (1.85, .45)], 8, PIERRE, (.90, .87, .80)); m.tour([(1.86, .62), (0, .62)], 8, LISSE, (.10, .16, .17), drap=3); m.tour([(.50, .4), (.50, 1.1), (.40, 1.2), (.30, 2.0), (.36, 2.1), (.95, 2.32), (1.0, 2.42), (.85, 2.42), (.2, 2.34), (.18, 2.9), (.26, 3.0), (.14, 3.35), (0, 3.5)], 10, PIERRE, (.88, .85, .78)); [m.barre((math.cos(t) * .35, 1.55, math.sin(t) * .35), (math.cos(t) * .62, 1.50, math.sin(t) * .62), .03, METAL, (.45, .38, .22), 5) for t in np.arange(4) * math.pi / 2]
m = objet("statue", 5.0); m.boite((0, .3, 0), (3.4, .6, 3.4), PIERRE, (.9, .87, .8)); m.boite((0, .75, 0), (2.6, .3, 2.6), PIERRE, (.9, .87, .8)); m.boite((0, 2.2, 0), (1.7, 2.6, 1.7), PIERRE, (.94, .9, .82), ao0=.7); m.boite((0, 3.6, 0), (2.1, .25, 2.1), PIERRE, (.9, .87, .8)); BR = (.22, .34, .28)
m.tour([(.62, 3.7), (.60, 4.4), (.42, 5.0), (.46, 5.5), (.52, 5.85), (.30, 6.05), (.13, 6.12)], 11, METAL, BR); m.tour([(.12, 6.1), (.19, 6.22), (.22, 6.38), (.18, 6.54), (0, 6.62)], 9, METAL, BR); m.barre((.45, 5.75, 0), (.85, 6.35, -.35), .13, METAL, BR, 6, .10); m.barre((.85, 6.35, -.35), (1.0, 7.1, -.5), .10, METAL, BR, 6, .07); m.barre((-.48, 5.75, 0), (-.68, 5.0, -.1), .13, METAL, BR, 6, .09); m.tour([(.05, 0), (.10, .12), (.22, .20), (.06, .48), (0, .6)], 7, METAL, (.85, .65, .25), (1.02, 7.1, -.52)); m.tole([(-.5, 5.7, .32), (.5, 5.7, .32), (.72, 3.8, .85), (-.72, 3.8, .85)], METAL, BR)
infos = {}
for n, (m, f) in OBJ.items(): t = m.ecrit("%s/obj_%s.bin" % (BRUT, n)); X = np.array(m.p); infos[n] = {"force": f, "h": round(float(X[:, 1].max()), 2), "r": round(float(np.abs(X[:, [0, 2]]).max()), 2), "tris": t}; print(n, t, end="  ")

# --- Placement
V_ = json.load(open(PROJ + "/matieres_ville/ville.json")); BATI = [Polygon(b["p"]).buffer(0) for b in V_["batiments"]]; arb = STRtree(BATI); poses = []; cases = {}; vides = [(47, 588, 3.5), (12, 320, 6), (-62, -110, 9), (-32, -392, 20)]
def pose(g, x, z, a=0., e=1., r=None, mur=None, force=False):
	"""Pose si la place est libre : r rayon propre, mur distance voulue aux bâtiments."""
	i = infos.get(g); r = (i["r"] * .8 if i else {"a:platane": 1.2, "a:chene": 2.0, "a:pommier": 1.6, "a:peuplier": 1.4, "a:buisson": .8, "a:sapin": 1.6}[g]) if r is None else r
	if abs(x) > 590 or abs(z) > 596: return False
	p = Point(x, z)
	if not force:
		if any((x - a_) ** 2 + (z - b_) ** 2 < (c_ + r) ** 2 for a_, b_, c_ in vides) or P.riviere.distance(p) < .4 + r * .3: return False
		q = arb.query_nearest(p, return_distance=True); d = q[1][0] if len(q[1]) else 99
		if d < (r if mur is None else mur): return False
		c = (int(x // 6), int(z // 6))
		for i_ in range(-1, 2):
			for j_ in range(-1, 2):
				for x2, z2, r2 in cases.get((c[0] + i_, c[1] + j_), []):
					if (x - x2) ** 2 + (z - z2) ** 2 < (r + r2) ** 2 * .8: return False
	cases.setdefault((int(x // 6), int(z // 6)), []).append((x, z, r)); poses.append((g, round(x, 2), round(z, 2), round(a % (2 * math.pi), 2), round(e, 2))); return True
def le_long(l, pas, ecart, d0=0.):
	"""Points des deux côtés d'une ligne : (x, z, angle de la rue, côté)."""
	s = d0
	while s < l.length: p, q = l.interpolate(s), l.interpolate(min(s + 1, l.length)) if s + 1 < l.length else l.interpolate(s); b = l.interpolate(max(s - 1, 0)); t = math.atan2(q.y - b.y, q.x - b.x); yield p.x, p.y, t, s; s += pas
carref = P.chaussee
def hors_chaussee(x, z, d=.3): return not P.chaussee.buffer(d).contains(Point(x, z)) if False else carref.distance(Point(x, z)) >= d
dansville = lambda x, z: abs(x) < 430 and -560 < z < 600
lampes = []
AR = {"boulevard": 9.5, "avenue_tour": 9.5, "bd_est": 10, "bd_ouest": 10, "avenue_faubourg": 11, "quai_nord": 11, "quai_sud": 12, "rue_gare": 14}
for n, l in P.LIGNES.items():
	w, t, rev, z = P.INFO[n]; k = 0
	for x, y, a, s in le_long(l, {"c": 13., "f": 15., "v": 14.}[z], 0, 6.):
		k += 1; c = 1 if k % 2 else -1; nx, ny = -math.sin(a) * c, math.cos(a) * c; d = w / 2 + min(.55, t * .4) if t > 0 else w / 2 + .8; X, Z = x + nx * d, y + ny * d
		if not dansville(X, Z): continue
		ang = math.atan2(-ny, nx) + math.pi / 2
		if t > 0 and hors_chaussee(X, Z, .25):
			g = "reverbere" if z == "c" or n in ("avenue_faubourg", "rue_gare", "quai_sud", "rue_eglise") else "lampe"
			if pose(g, X, Z, math.atan2(nx, ny) if g == "lampe" else a, 1., .3): d2 = 0 if g == "reverbere" else 1.25; lampes.append([round(X - nx * d2, 1), round(Z - ny * d2, 1), 3.7 if g == "reverbere" else 5.1])
	if n in AR:
		for c in (-1, 1):
			for x, y, a, s in le_long(l, AR[n], 0, 4 + (c > 0) * 3):
				nx, ny = -math.sin(a) * c, math.cos(a) * c; d = w / 2 + 1.1; X, Z = x + nx * d, y + ny * d
				if dansville(X, Z) and hors_chaussee(X, Z, .7): pose("a:platane", X, Z, u(0, 6), u(.62, .80), 1.2, 3.0)
	if t > 1.3:
		for c in (-1, 1):
			for x, y, a, s in le_long(l, 7.0, 0, u(2, 7)):
				nx, ny = -math.sin(a) * c, math.cos(a) * c; q = u(0, 1); face = math.atan2(nx, ny)
				if not dansville(x, y): continue
				if q < .10: X, Z = x + nx * (w / 2 + .9), y + ny * (w / 2 + .9); pose("banc", X, Z, face + math.pi, 1.) if hors_chaussee(X, Z, .5) else 0
				elif q < .34: X, Z = x + nx * (w / 2 + t - .45), y + ny * (w / 2 + t - .45); [pose("poubelle", X + k * math.cos(a) * .62, Z + k * math.sin(a) * .62, u(0, 6), u(.9, 1.1), .28, .30) for k in range(int(u(1, 3.6)))] if hors_chaussee(X, Z) else 0
				elif q < .40: X, Z = x + nx * (w / 2 + t - .5), y + ny * (w / 2 + t - .5); [pose("cageot", X + math.cos(a) * k * .7, Z + math.sin(a) * k * .7, -a + u(-.2, .2), 1., .3, .3) for k in range(3)] if hors_chaussee(X, Z) else 0
				elif q < .43 and z == "c": X, Z = x + nx * (w / 2 + .8), y + ny * (w / 2 + .8); pose("boite", X, Z, face, 1., .4) if hors_chaussee(X, Z, .3) else 0
				elif q < .47: X, Z = x + nx * (w / 2 + t - .3), y + ny * (w / 2 + t - .3); pose("velo", X, Z, -a + math.pi / 2, 1., .5, .25) if hors_chaussee(X, Z) else 0
				elif q < .60 and z == "c" and t > 2.4: [pose("cafe", x + nx * (w / 2 + t - 1.0) + math.cos(a) * k * 1.9, y + ny * (w / 2 + t - 1.0) + math.sin(a) * k * 1.9, u(0, 6), 1., .8, .5) for k in range(3)] if hors_chaussee(x + nx * (w / 2 + t - 1.), y + ny * (w / 2 + t - 1.), .8) else 0
				elif q < .625 and z == "c" and t > 2.6: pose("colonne", x + nx * (w / 2 + 1.1), y + ny * (w / 2 + 1.1), u(0, 6)) if hors_chaussee(x + nx * (w / 2 + 1.1), y + ny * (w / 2 + 1.1), .7) else 0
				elif q < .64 and z == "c" and t > 3: pose("kiosque", x + nx * (w / 2 + 1.7), y + ny * (w / 2 + 1.7), face + math.pi, 1., 1.4) if hors_chaussee(x + nx * (w / 2 + 1.7), y + ny * (w / 2 + 1.7), 1.2) else 0
# Quais : rangée de bornes et d'arbres côté eau
for sg in (-1, 1):
	b = P.axe_riv.offset_curve(sg * (P.LARG_RIV / 2 + 1.0))
	for x, y, a, s in le_long(b, 4.0, 0): 
		if abs(x) < 420 and all(abs(x - p[1][0]) > 9.5 for p in P.PONTS): pose("borne", x, y, 0, 1., .2)
	b = P.axe_riv.offset_curve(sg * (P.LARG_RIV / 2 + 4.0))
	for x, y, a, s in le_long(b, 10.0, 0, 3):
		if abs(x) < 430 and hors_chaussee(x, y, .9) and all(abs(x - p[1][0]) > 11 for p in P.PONTS): pose("a:platane" if u(0, 1) < .8 else "banc", x, y, u(0, 6), u(.66, .85), 1.2, 3.0) if u(0, 1) < .93 else pose("banc", x, y, -a, 1.)
# Village : place, marché, jardins
pose("fontaine", -27, 477, .3, 1., 2.5, 2.0)
for i in range(8): t = i / 8 * 2 * math.pi + .2; pose("a:platane", -25 + math.cos(t) * 17, 474 + math.sin(t) * 14, u(0, 6), u(.62, .74), 1.4, 3.2)
for i in range(9): pose("etal", -44 + (i % 5) * 3.6, 462 + (i // 5) * 6.0, (i // 5) * math.pi + .1, 1., 1.3, 1.2)
for i in range(14): pose("cageot" if i % 3 else "tonneau", u(-46, -28), u(458, 472), u(0, 6), 1., .35, .4)
for x, z in ((-12, 486), (-38, 488), (-8, 470), (-45, 480)): pose("banc", x, z, u(0, 6))
for ax, az, bx, bz, nx, nz, k in V_["jardins"]:
	a, b = np.array([ax, az]), np.array([bx, bz]); d = b - a; L = math.hypot(*d); d /= max(L, .1); n = np.array([nx, nz]); n = -n if P.voirie.distance(Point(*((a + b) / 2 - n * 3))) < P.voirie.distance(Point(*((a + b) / 2 + n * 3))) else n; ang = math.atan2(-d[1], d[0]); mur = u(0, 1) < .6 and k == 0; pas = 4.0 if mur else 2.4; m_ = max(1, int(L // pas)); trou = int(u(0, m_)) if m_ > 1 else 9
	for i in range(m_):
		if i == trou and not mur: continue
		p = a + d * (i + .5) * L / m_ - n * .45; pose("muret" if mur else "cloture", *p, ang, 1. if mur else L / m_ / 2.4, .9 if not mur else 1.6, .5)
	for i in range(int(L // 2.6)): p = a + d * u(0, L) - n * u(1.2, 3.2 if k else 9); pose("a:buisson", *p, u(0, 6), u(.32, .62), .7, 1.0)
	for i in range(2 if k == 0 else 1): p = a + d * u(1, max(L - 1, 1.1)) - n * u(4, 12) if k == 0 else a + d * u(0, L) - n * u(2, 4); pose("a:pommier", *p, u(0, 6), u(.75, 1.05) if k == 0 else u(.6, .8), 1.8, 2.4)
	if k == 0 and u(0, 1) < .5: p = a + d * L / 2 - n * 3; pose(["botte", "charrette", "tonneau"][int(u(0, 3))], *p, u(0, 6))
# Route d'arrivée : clôtures, poubelles, bottes de paille, peupliers
l = P.LIGNES["grand_route"]
for x, y, a, s in le_long(l, 2.45, 0, 2):
	for c in (-1, 1):
		nx, ny = -math.sin(a) * c, math.cos(a) * c
		if y < 606 and u(0, 1) < .86: pose("cloture", x + nx * 6.2, y + ny * 6.2, -a, 1., .9, 1.0)
		if s % 17 < 2.45: pose("a:peuplier", x + nx * 9.5, y + ny * 9.5, u(0, 6), u(.6, .85), 1.4, 3)
for i in range(16): pose(["poubelle", "botte", "cageot", "tonneau", "poubelle"][i % 5], 47 + u(-9, 7), 588 - u(5, 34), u(0, 6), 1., .4, .6)
for i in range(26): t = u(0, 6.28); r = u(9, 55); pose(["botte", "cageot", "tonneau", "poubelle"][i % 4], -24 + math.cos(t) * r, 470 + math.sin(t) * r, u(0, 6), 1., .4, .7) if hors_chaussee(-24 + math.cos(t) * r, 470 + math.sin(t) * r, .3) else 0
# Lignes électriques du village aux faubourgs
for n in ("rue_lavoir", "chemin_champs", "rue_usines", "rue_jardins"):
	w, t, *_ = P.INFO[n]
	for x, y, a, s in le_long(P.LIGNES[n], 34, 0, 10): pose("poteau", x - math.sin(a) * (w / 2 + t + .5), y + math.cos(a) * (w / 2 + t + .5), -a + math.pi / 2, 1., .3, .8) if dansville(x, y) else 0
# Places de la capitale, esplanade, jardin public
pose("statue", 48, -286, .4, 1.25, 2.4)
for i in range(16): t = i / 16 * 2 * math.pi; pose("borne", 48 + math.cos(t) * 6, -286 + math.sin(t) * 6)
pose("fontaine", -140, -238, 0, 1.3, 3)
for i in range(8): t = i / 8 * 2 * math.pi; pose("banc", -140 + math.cos(t) * 6.5, -238 + math.sin(t) * 6.5, -t - math.pi / 2)
g = next(q for q in P.ILOTS if q.contains(Point(-30, -395))); x0, z0, x1, z1 = g.bounds
for x in np.arange(x0, x1, 9.5):
	for z in np.arange(z0, z1, 9.5):
		p = Point(x + u(-2, 2), z + u(-2, 2))
		if g.buffer(-3).contains(p): pose(["a:chene", "a:platane", "a:platane", "a:sapin"][int(u(0, 3.4))], p.x, p.y, u(0, 6), u(.7, 1.05), 2.0, 3)
for i in range(70): p = Point(u(x0, x1), u(z0, z1)); pose(["a:buisson", "banc", "a:buisson"][i % 3], p.x, p.y, u(0, 6), u(.4, .8) if i % 3 != 1 else 1.) if g.buffer(-1.5).contains(p) else 0
for i in range(44): t = i / 44 * 2 * math.pi; pose("a:platane" if i % 2 else "a:buisson", 48 + math.cos(t) * 57, -520 + math.sin(t) * 57, u(0, 6), u(.7, .85) if i % 2 else .5, 1.2, 2) if abs(math.cos(t) * 57) > 9 or math.sin(t) < 0 else 0
# Cours des îlots, friches et campagne
for g in P.ILOTS:
	c = g.centroid
	if c.y < 330 and 1500 < g.area < 12000:
		for i in range(int(g.area / 420)):
			x0, z0, x1, z1 = g.bounds; p = Point(u(x0, x1), u(z0, z1))
			if g.buffer(-12).contains(p): q = u(0, 1); pose("a:chene" if q < .22 else "a:pommier" if q < .4 else "a:buisson" if q < .6 else ["tonneau", "poubelle", "cageot", "velo"][int(u(0, 4))], p.x, p.y, u(0, 6), u(.5, .75) if q < .6 else 1., None, 1.6 if q < .4 else .5)
	elif g.area >= 12000:
		x0, z0, x1, z1 = g.bounds
		for i in range(int(g.area / 520)):
			p = Point(u(x0, x1), u(z0, z1))
			if g.buffer(-3).contains(p) and P._bruit(np.array([p.x]), np.array([p.y]), 1 / 70., 3)[0] > .1: q = u(0, 1); pose("a:chene" if q < .45 else "a:peuplier" if q < .6 else "a:sapin" if q < .66 else "a:buisson" if q < .9 else "botte" if p.y > 330 else "a:pommier", p.x, p.y, u(0, 6), u(.7, 1.1), None, 3.0)
noms = sorted(set(p[0] for p in poses)); c = {n: sum(p[0] == n for p in poses) for n in noms}; print("\n", len(poses), c, "lampes", len(lampes))
json.dump({"genres": infos, "lampes": lampes, "noms": noms, "poses": [[noms.index(p[0]), *p[1:]] for p in poses]}, open(PROJ + "/matieres_ville/semis.json", "w"), separators=(",", ":"))
