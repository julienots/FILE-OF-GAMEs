"""Les bâtiments singuliers : église, mairie, ferme, gare, silo, cathédrale, grands magasins, immeubles de 1960, ponts, voies, grande tour de télévision.
Tout est inventé : aucun monument réel n'est copié. Même principe que bati.py (deux distances, un numéro par morceau qui tombe)."""
import math
import numpy as np
from shapely.geometry import Polygon, Point, LineString, box
import plan as P
from plan import u, R, relief
import bati as B
from bati import *

LIEUX = {}
MAGASINS = set()
CATHEDRALE = Polygon([(-112, -262), (-112, -214), (-28, -214), (-28, -262)])
TOUR = np.array([48., -520.])
SOL = lambda c: float(relief(np.array([c[0]]), np.array([c[1]]))[0])
def reserve():
	B.RES += [Polygon(rect((-40, 412), .12, 17, 42)), Polygon(rect((-72, 470), math.pi / 2, 20, 17)), Polygon(rect((214, 210), -math.pi / 2, 54, 20)), Polygon(rect((262, 172), 0, 26, 24)), Polygon(rect((158, 490), 0, 66, 40)), CATHEDRALE.buffer(4), P.PLACES[4][1].buffer(42)]
	for i, g in enumerate(P.ILOTS):
		if g.contains(Point(22, -226)) or g.contains(Point(50, -180)): MAGASINS.add(i)

# --- Volumes
def tube(M, c, y0, y1, r0, r1, m, couche, col, crasse=.2, a0=0., ao=1., lisse_=True):
	"""Cylindre ou cône ; lisse_ : normales continues."""
	e = ECH[couche]; q = (r0 - r1) / max(y1 - y0, .01); p = max(1, round(2 * math.pi * max(r0, r1) / e))
	N = lambda t: nor((math.cos(t), q, math.sin(t))); X = lambda t, r, y: V(c[0] + math.cos(t) * r, y, c[1] + math.sin(t) * r)
	for j in range(m):
		t0, t1 = a0 + 2 * math.pi * j / m, a0 + 2 * math.pi * (j + 1) / m; pts = [X(t0, r0, y0), X(t1, r0, y0), X(t1, r1, y1), X(t0, r1, y1)]; uv = [(j * p / m, y0 / e), ((j + 1) * p / m, y0 / e), ((j + 1) * p / m, y1 / e), (j * p / m, y1 / e)]
		if r1 < .02: pts, uv = pts[:3], uv[:3]
		n = np.array([N(t0), N(t1), N(t1), N(t0)][:len(pts)]) if lisse_ else N((t0 + t1) / 2); M.face(pts, n, uv, (0, 0), col, ao, couche, -1, crasse)
def disque(M, c, y, r, m, couche, col, haut=True, a0=0., ao=1., crasse=.2): M.pan([V(c[0] + math.cos(a0 + 2 * math.pi * j / m) * r, y, c[1] + math.sin(a0 + 2 * math.pi * j / m) * r) for j in range(m)], couche, col, ao, crasse, UP if haut else -UP)
def poutre(M, p, q, w, h, couche, col, f=True, ao=.95, crasse=.3, vers=None):
	"""Poutre entre deux points ; de loin, deux lames croisées."""
	p, q = np.asarray(p, float), np.asarray(q, float); d = q - p; L = np.linalg.norm(d)
	if L < .02: return
	d = d / L; a = np.cross(d, UP if vers is None else vers); a = V(1, 0, 0) if a @ a < 1e-4 else nor(a); b = nor(np.cross(d, a)); e = ECH[couche]; L /= e
	if f:
		for n, s, k, z in ((a, b, w, h), (-a, b, w, h), (b, a, h, w), (-b, a, h, w)): o = n * k / 2; M.face([p + o - s * z / 2, q + o - s * z / 2, q + o + s * z / 2, p + o + s * z / 2], n, [(0, 0), (0, L), (z / e, L), (z / e, 0)], (0, 0), col, ao, couche, -1, crasse)
	else:
		for n, s, z in ((a, b, h), (b, a, w)):
			for g in (1, -1): M.face([p - s * z / 2, q - s * z / 2, q + s * z / 2, p + s * z / 2], n * g, [(0, 0), (0, L), (z / e, L), (z / e, 0)], (0, 0), col, ao, couche, -1, crasse)
def cadre(c, a):
	"""Repère local d'un édifice : s le long de la façade, t vers le fond, depuis le milieu de la façade."""
	n = np.array([math.sin(a), math.cos(a)]); r = np.array([n[1], -n[0]]); c = np.asarray(c, float); return lambda s, t: c + r * s - n * t
def boucle(L, s0, s1, t0, t1): return [L(s0, t0), L(s1, t0), L(s1, t1), L(s0, t1)]
def pignon(M, q, y, h, couche, col, n):
	"""Triangle au-dessus du mur q[0] q[1]."""
	M.pan([pt(q[0], y), pt(q[1], y), pt((q[0] + q[1]) / 2, y + h)], couche, col, .95, .2, n)
def contrefort(M, p, a, y, h, l, prof, couche, col, f, dos=False):
	"""Contrefort à deux ressauts et glacis. p au nu du mur, a : direction sortante."""
	n = np.array([math.sin(a), math.cos(a)])
	for k, (h0, h1, d) in enumerate(((0, .58, 1.), (.58, 1., .66)) if f else ((0, 1., .85),)):
		c = p + n * prof * d / 2; M.boite((c[0], y + h * (h0 + h1) / 2 - (.6 if k == 0 else 0), c[1]), (l, h * (h1 - h0) + (1.2 if k == 0 else 0), prof * d), couche, col, a, 1., .35, "xXzZY" if dos else "xXZY", .7 if k == 0 else 1.)
def pinacle(M, c, y, l, h, col, f):
	tube(M, c, y, y + h * .35, l * .7, l * .62, 4, LISSE, col, .3, math.pi / 4, lisse_=False); tube(M, c, y + h * .35, y + h, l * .85 if f else l * .6, .01, 4, LISSE, col, .35, math.pi / 4, lisse_=False)

# --- Église du village
def eglise():
	L = cadre((-37.5, 432.5), .12); an = .12; zone = "village"; C = (1.05, .98, .86); tu = (.96, .88, .80); y = SOL(L(0, 18)) + .2
	nef = Polygon(boucle(L, -8, 8, 6, 40)); clo = Polygon(boucle(L, -3.6, 3.6, 0, 7.2)); i0 = declare(nef, zone, "maison", 16., y); i1 = declare(clo, zone, "maison", 38., y); fin, loin, _ = pate("eglise")
	for f, M in ((True, fin), (False, loin)):
		M.id = i0; q = boucle(L, -5, 5, 6, 31); ch = [L(-8, 6), L(8, 6)]
		murs(M, [L(5, 6), L(5, 31)], y + 5.4, [(OGIVE, 4.6, 1)], MOELLON, C, 5., (.9, 1.), .25); murs(M, [L(-5, 31), L(-5, 6)], y + 5.4, [(OGIVE, 4.6, 1)], MOELLON, C, 5., (.9, 1.), .25)
		murs(M, [L(8, 6), L(8, 29)], y, [(OGIVE, 4.6, 1)], MOELLON, C, 4.6, (.65, 1.), .3); murs(M, [L(-8, 29), L(-8, 6)], y, [(OGIVE, 4.6, 1)], MOELLON, C, 4.6, (.65, 1.), .3); murs(M, [L(-8, 6), L(8, 6)], y, [(-1, 4.6, 1)], MOELLON, C, 5, (.65, 1.), .3); murs(M, [L(8, 29), L(-8, 29)], y, [(-1, 4.6, 1)], MOELLON, C, 5, (.65, 1.), .3)
		M.mur(L(-5, 6), L(5, 6), y + 4.6, y + 10, MOELLON, C)
		for s in (1, -1): M.pan([pt(L(8.4 * s, 5.8), y + 4.4), pt(L(8.4 * s, 29.3), y + 4.4), pt(L(5 * s, 29.3), y + 6.9), pt(L(5 * s, 5.8), y + 6.9)], TUILE, tu, 1, .3, V(0, 1, 0) + pt(L(s, 0) - L(0, 0), 0) * .6); M.pan([pt(L(5 * s, 29), y + 4.6), pt(L(8 * s, 29), y + 4.6), pt(L(5 * s, 29), y + 6.8)], MOELLON, C, .9, .3, pt(L(0, 1) - L(0, 0), 0)); M.pan([pt(L(5 * s, 6), y + 4.6), pt(L(8 * s, 6), y + 4.6), pt(L(5 * s, 6), y + 6.8)], MOELLON, C, .9, .3, pt(L(0, 0) - L(0, 1), 0))
		toit(M, q, y + 10, 1.15, .45, TUILE, tu, 0, f, MOELLON, C)
		# Chœur à trois pans
		ab = [L(5, 31), L(5, 35), L(2.4, 39), L(-2.4, 39), L(-5, 35), L(-5, 31)]; murs(M, ab, y, [(OGIVE, 9., 1)], MOELLON, C, 4.4, (.65, 1.), .3); K = pt(L(0, 33), y + 14.6); K2 = pt(L(0, 30.8), y + 14.6); ob = decale(ab, .4)
		for k in range(5): M.pan([pt(ob[k], y + 8.9), pt(ob[k + 1], y + 8.9), K] if 0 < k < 4 else [pt(ob[k], y + 8.9), pt(ob[k + 1], y + 8.9)] + ([K, K2] if k == 0 else [K2, K]), TUILE, tu, 1, .3, None if False else nor(pt((ob[k] + ob[k + 1]) / 2 - L(0, 33), 5.)))
		for t in (10.6, 15.2, 19.8, 24.4):
			for s in (1, -1): contrefort(M, L(8 * s, t), an + s * math.pi / 2, y, 4.2, .8, 1.1, PIERRE, C, f)
		# Clocher
		M.id = i1; cl = boucle(L, -3.6, 3.6, 0, 7.2); cl2 = cl + [cl[0]]; H = 19.5
		if f: socle(M, cl2, y, 1.4); socle(M, [L(-8, 6), L(-8, 29), L(8, 29), L(8, 6)][::-1], y, 1.4)
		murs(M, cl2, y, [(-1, 13., 1), (OGIVE, 5.5, 1), (-1, 1., 1)], MOELLON, C, 3.4, (.65, 1.), .3); corniche(M, cl, y + H - .3, [(0, 0), (.2, .1), (.28, .3), (.1, .45)], LISSE, C, ferme=True); corniche(M, cl, y + 12.7, [(0, 0), (.14, .05), (.14, .22), (0, .3)], LISSE, C, ferme=True)
		cc = L(0, 3.6); tube(M, cc, y + H + .1, y + H + 3.2, 5.0, 3.1, 4, ARDOISE, (.95, .97, 1.), .2, math.pi / 4 - an, lisse_=False); tube(M, cc, y + H + 2.4, y + 38, 3.05, .05, 8, ARDOISE, (.92, .95, 1.), .15, math.pi / 8 - an, lisse_=False)
		if f:
			for s in (-3.2, 3.2):
				for t in (.4, 6.8): contrefort(M, L(s * 1.1, t), an + (math.pi / 2 if s > 0 else -math.pi / 2), y, 12.6, .9, 1.0, PIERRE, C, f)
			n = L(0, -1) - L(0, 0); p = L(0, -.05); por = [(-1.7, 0), (1.7, 0), (1.7, 2.9), (.9, 4.3), (0, 5.), (-.9, 4.3), (-1.7, 2.9)]
			M.pan([pt(L(s, -.10), y + h) for s, h in por], LISSE, tuple(v * 1.02 for v in C), 1, .2, pt(n, 0)); M.pan([pt(L(s * .72, -.16), y + h * .86) for s, h in por], BOIS, (.42, .28, .18), .8, .5, pt(n, 0))
			tube(M, cc, y + 38, y + 40.2, .05, .04, 5, METAL, (.3, .3, .3)); poutre(M, pt(cc, y + 39.4) - V(.5, 0, 0), pt(cc, y + 39.4) + V(.5, 0, 0), .07, .07, METAL, (.3, .3, .3))
		for k, (s, t, a) in enumerate(((0, -.12, an), (3.72, 3.6, an + math.pi / 2), (-3.72, 3.6, an - math.pi / 2))): horloge(M, L(s, t), a, y + 11.2, 1.15, f)
	P_ = L(0, -14); LIEUX["eglise"] = [float(P_[0]), float(P_[1])]
def horloge(M, c, a, y, r, f):
	n, d = np.array([math.sin(a), math.cos(a)]), 14 if f else 8; X = V(n[1], 0, -n[0]); N = V(n[0], 0, n[1]); c = pt(c, y); cer = lambda rr, z: [c + N * z + X * math.cos(2 * math.pi * k / d) * rr + UP * math.sin(2 * math.pi * k / d) * rr for k in range(d)]
	M.pan(cer(r * 1.14, .02), METAL, (.18, .16, .12), .9, .2, N); M.pan(cer(r, .06), LISSE, (1.5, 1.45, 1.25), 1., .05, N)
	if f:
		for k in range(12): t = math.pi * k / 6; e = X * math.cos(t) + UP * math.sin(t); s = np.cross(N, e); w = .05 * r; M.pan([c + N * .09 + e * r * .80 - s * w, c + N * .09 + e * r * .96 - s * w, c + N * .09 + e * r * .96 + s * w, c + N * .09 + e * r * .80 + s * w], METAL, (.08, .08, .1), 1, 0, N)
		for t, l, w in ((1.2, .5, .07), (2.75, .8, .045)): e = X * math.cos(t) + UP * math.sin(t); s = np.cross(N, e); M.pan([c + N * .11 - e * .1 - s * w * r, c + N * .11 + e * l * r - s * w * r * .4, c + N * .11 + e * l * r + s * w * r * .4, c + N * .11 - e * .1 + s * w * r], METAL, (.07, .07, .09), 1, 0, N)

def mairie():
	a = math.pi / 2; L = cadre((-63.5, 470), a); zone = "village"; C = (1.02, .95, .82); q = boucle(L, -9.5, 9.5, 0, 11.5); poly = Polygon(q); y = pts_sol(poly)[1] + .55; id = declare(poly, zone, "maison", 13.5, y); fin, loin, fer = pate("mairie"); ch = q + [q[0]]; ct = (.93, .95, 1.)
	for f, M in ((True, fin), (False, loin)):
		M.id = id; murs(M, ch, y, [(NOBLE, 4.4, 1), (ETAGE, 3.8, 1)], PIERRE, C, 3.1, (.68, 1.), .15, types_rdc=lambda i, nb: COCHERE if i == nb // 2 and nb > 5 else ENTRESOL)
		if f: socle(M, ch, y, 2.)
		corniche(M, q, y + 7.9, [(0, 0), (.1, .05), (.12, .2), (.45, .35), (.5, .55), (0, .6)], LISSE, C, ferme=True); corniche(M, q, y + 4.3, [(0, 0), (.12, .04), (.12, .24), (0, .3)], LISSE, C, ferme=True)
		toit(M, q, y + 8.4, 1.05, .2, ARDOISE, ct, 4.6, f, PIERRE, C)
		# Fronton et campanile
		fr = [L(-3.2, -.35), L(3.2, -.35), L(3.2, 1.2), L(-3.2, 1.2)]; M.mur(fr[0], fr[1], y, y + 10.4, PIERRE, C, ao0=.8); M.mur(fr[1], fr[2], y, y + 10.4, PIERRE, C); M.mur(fr[3], fr[0], y, y + 10.4, PIERRE, C); toit(M, [fr[1], L(3.2, 3.5), L(-3.2, 3.5), fr[0]], y + 10.4, .55, .3, ARDOISE, ct, 0, f, PIERRE, C); horloge(M, L(0, -.40), a, y + 9.2, .95, f)
		murs(M, [L(-2.6, -.38), L(2.6, -.38)], y, [(COCHERE, 4.3, 1), (NOBLE, 3.6, 1)], PIERRE, C, 2.7, (.85, 1.), .1)
		c = L(0, 5.7); tube(M, c, y + 13.2, y + 16.2, 1.3, 1.15, 8, LISSE, C, .2, lisse_=False); tube(M, c, y + 16.1, y + 18.6, 1.6, .05, 8, ARDOISE, ct, .2, lisse_=False); tube(M, c, y + 18.5, y + 21.5, .05, .04, 5, METAL, (.4, .4, .4))
		if f:
			for k in range(3): M.boite((*(L(0, -.9 - k * .35)[:1]), y - .1 - k * .17, L(0, -.9 - k * .35)[1]), (5.4 + k * .7, .17, 1.4 + k * .7), PIERRE, (.95, .92, .85), a, 1, .3)
			corniche(M, [L(-3.0, -.4), L(3.0, -.4)], y + 4.25, [(0, -.02), (.9, .02), (.95, .14), (.95, .26), (0, .26)], LISSE, C); ex = [L(-3, -1.3), L(3, -1.3)]; grille(fer, ex[0], ex[1], y + 4.5, 1., 1, id=id); grille(fer, L(-3, -.4), ex[0], y + 4.5, 1., 1, id=id); grille(fer, ex[1], L(3, -.4), y + 4.5, 1., 1, id=id)

def ferme():
	for c, a, w, d, g in (((132, 478), .1, 13, 8.4, 2), ((160, 497), 0, 24, 11, 1), ((184, 482), -math.pi / 2, 20, 9, 1)): q = rect(c, a, w, d); maison("ferme", q, "village", ne=g, croupe=False)
	c = np.array([172., 474.]); y = SOL(c); id = declare(Point(*c).buffer(2.4, 4), "village", "maison", 9.5, y); fin, loin, _ = pate("ferme")
	for f, M in ((True, fin), (False, loin)): M.id = id; m = 14 if f else 8; tube(M, c, y - .5, y + 7.2, 2.3, 2.3, m, TOLE, (.92, .92, .9), .35); tube(M, c, y + 7.2, y + 9., 2.5, .3, m, TOLE, (.8, .82, .82), .3)

def gare():
	a = -math.pi / 2; L = cadre((204.5, 210), a); zone = "faubourgs"; C = (1.0, .92, .80); ct = (.94, .96, 1.); fin, loin, fer = pate("gare"); Y = pts_sol(Polygon(boucle(L, -27, 27, 0, 17)))[1] + .2
	cen = Polygon(boucle(L, -9, 9, -1.5, 16)); ids = [declare(cen, zone, "immeuble", 20, Y)] + [declare(Polygon(boucle(L, min(s * 9, s * 27), max(s * 9, s * 27), 0, 13)), zone, "maison", 12, Y) for s in (-1, 1)]
	for f, M in ((True, fin), (False, loin)):
		for k, s in enumerate((-1, 1)):
			M.id = ids[1 + k]; q = boucle(L, min(s * 9, s * 27), max(s * 9, s * 27), 0, 13); ch = q + [q[0]]; murs(M, ch, Y, [(CAFE, 4.4, 1), (ETAGE, 3.5, 1)], BRIQUE, C, 3., (.68, 1.), .3); corniche(M, q, Y + 7.6, [(0, 0), (.1, .06), (.4, .3), (.45, .5), (0, .55)], LISSE, (1, .96, .88), ferme=True); corniche(M, q, Y + 4.2, [(0, 0), (.1, .04), (.1, .22), (0, .26)], LISSE, (1, .96, .88), ferme=True); toit(M, q, Y + 8.1, .7, .2, ARDOISE, ct, 4., f, BRIQUE, C)
			if f: socle(M, ch, Y, 1.5)
		M.id = ids[0]; q = boucle(L, -9, 9, -1.5, 16); ch = q + [q[0]]; murs(M, ch, Y, [(COCHERE, 5., 1), (MAGASIN, 7.5, 1), (-1, 1.5, 1)], PIERRE, (1.02, .96, .84), 4.5, (.7, 1.), .2)
		if f: socle(M, ch, Y, 1.5)
		corniche(M, q, Y + 13.3, [(0, 0), (.1, .06), (.55, .4), (.6, .7), (0, .75)], LISSE, (1.02, .96, .84), ferme=True); toit(M, [q[1], q[2], q[3], q[0]], Y + 14, .62, .3, ZINC, (.86, .9, .95), 0, f, PIERRE, (1.02, .96, .84)); horloge(M, L(0, -1.62), a, Y + 16., 1.7, f)
		# Marquise des voyageurs, côté place
		for k in range(7): s = -9 + 3 * k; p = L(s, -1.5); e = L(s, -5.2); poutre(M, pt(p, Y + 5.2), pt(e, Y + 4.6), .10, .22, METAL, (.22, .30, .27), f); poutre(M, pt(p, Y + 6.6), pt(e, Y + 4.7), .05, .05, METAL, (.22, .30, .27), f)
		for g in (1, -1): M.pan([pt(L(-9.6, -1.5), Y + 5.3), pt(L(9.6, -1.5), Y + 5.3), pt(L(9.6, -5.5), Y + 4.7), pt(L(-9.6, -5.5), Y + 4.7)], TOLE, (.75, .8, .8), .9, .4, UP * g)
	# Abris de quai : poteaux de fonte, toit en papillon
	for k, (i, j) in enumerate(((0, 1), (1, 2))):
		la, lb = LineString(P.lisse(P.RAILS[i])), LineString(P.lisse(P.RAILS[j])); pt_ = [((np.array(la.interpolate(d).coords[0]) + np.array(lb.interpolate(d).coords[0])) / 2) for d in np.arange(4, 70, 6)]; ab = Polygon(np.vstack([decale(pt_, 1.6), decale(pt_, -1.6)[::-1]])); y = pts_sol(ab)[1] + .6; id = declare(ab, zone, "maison", 5, y)
		for f, M in ((True, fin), (False, loin)):
			M.id = id
			for n in range(len(pt_) - 1):
				q = pt_[n], pt_[n + 1]; d = dehors(*q)
				for s in (1, -1): M.boite((*(q[0] + d * 0)[:1], 0, 0), (0, 0, 0), METAL) if False else None; M.pan([pt(q[0], y + 3.5), pt(q[1], y + 3.5), pt(q[1] + d * 2.6 * s, y + 4.1), pt(q[0] + d * 2.6 * s, y + 4.1)], TOLE, (.72, .72, .68), .95, .5, UP); M.pan([pt(q[0], y + 3.44), pt(q[1], y + 3.44), pt(q[1] + d * 2.6 * s, y + 4.04), pt(q[0] + d * 2.6 * s, y + 4.04)], BOIS, (.75, .72, .62), .55, .3, -UP); M.mur(*((q[0] + d * 2.6 * s, q[1] + d * 2.6 * s) if s > 0 else (q[1] - d * 2.6, q[0] - d * 2.6)), y + 3.72, y + 4.14, BOIS, (.35, .48, .42), ao0=1)
			for p in pt_: tube(M, p, y - .1, y + 3.5, .11, .08, 7 if f else 4, METAL, (.22, .32, .28)); 
			e0, e1 = decale(pt_, 1.7), decale(pt_, -1.7)
			for n in range(len(pt_) - 1): M.pan([pt(e0[n], y), pt(e0[n + 1], y), pt(e1[n + 1], y), pt(e1[n], y)], PIERRE, (.85, .84, .8), 1, .4, UP); M.mur(e0[n], e0[n + 1], y - 1.4, y, PIERRE, (.8, .78, .74), ao0=.6); M.mur(e1[n + 1], e1[n], y - 1.4, y, PIERRE, (.8, .78, .74), ao0=.6)

def silo():
	L = cadre((262, 183), 0); zone = "faubourgs"; C = (1.0, .98, .92); Y = pts_sol(Polygon(boucle(L, -11, 11, 0, 20)))[1] + .1; fin, loin, _ = pate("silo"); corps = declare(Polygon(boucle(L, -9.4, 9.4, 2, 20)), zone, "immeuble", 30, Y); t = declare(Polygon(boucle(L, 9.6, 15.2, 6, 14)), zone, "immeuble", 38, Y)
	for f, M in ((True, fin), (False, loin)):
		M.id = corps; m = 20 if f else 10
		for s in (-4.7, 4.7):
			for v in (6.6, 15.6): c = L(s, v); tube(M, c, Y - 1, Y + 25, 4.55, 4.55, m, BETON, C, .45); tube(M, c, Y + 25, Y + 25.8, 4.8, 4.8, m, BETON, C, .3); disque(M, c, Y + 25.8, 4.8, m, BETON, (.7, .7, .68))
		q = boucle(L, -7, 9.8, 4, 18); murs(M, q + [q[0]], Y + 25.8, [(ATELIER, 3.4, 1)], BETON, C, 3.6, (.9, 1.), .3); toit(M, q, Y + 29.2, .25, .3, TOLE, (.8, .8, .78), 0, f, BETON, C)
		M.id = t; q = boucle(L, 9.8, 15, 6, 14); murs(M, q + [q[0]], Y, [(-1, 4, 1), (ATELIER, 4.2, 7)], BETON, C, 3.4, (.7, 1.), .4); corniche(M, q, Y + 33.4, [(0, 0), (.25, .05), (.25, .6), (0, .65)], BETON, C, ferme=True); toit(M, q, Y + 33.9, .3, .3, TOLE, (.8, .8, .78), 0, f, BETON, C)
		if f:
			for k in range(16): p = pt(L(12.4, 5.9), Y + 1.5 + k * 2); M.boite(p, (.7, .06, .5), METAL, (.4, .3, .22), 0, 1, .5, "xXZYy")
			poutre(M, pt(L(9.9, 3), Y + 1), pt(L(9.9, 3), Y + 34), .35, .35, METAL, (.45, .36, .28)); poutre(M, pt(L(13, 6), Y + 33), pt(L(4, -6), Y + 4), .5, .5, TOLE, (.8, .78, .72))
	atelier("silo", [np.array(z) for z in rect((236, 176), .1, 17, 14)])

# --- Cathédrale : façade à deux tours à l'ouest, vaisseau à arcs-boutants, transept, flèche au croisement, chevet à pans
def cathedrale():
	a = -math.pi / 2; L = cadre((-111, -238), a); zone = "capitale"; C = (.98, .93, .82); G = tuple(v * .9 for v in C); ar = (.90, .95, 1.); pl = (.62, .74, .72); fin, loin, fer = pate("cathedrale"); Y = pts_sol(Polygon(boucle(L, -20, 20, 0, 82)))[1] + .5
	H, HB = 27., 11.; ids = {"t-": declare(Polygon(boucle(L, -17, -6.2, 0, 11)), zone, "immeuble", 49, Y), "t+": declare(Polygon(boucle(L, 6.2, 17, 0, 11)), zone, "immeuble", 49, Y), "nef": declare(Polygon(boucle(L, -15, 15, 11, 42)), zone, "immeuble", 36, Y), "tr": declare(Polygon(boucle(L, -21, 21, 42, 54)), zone, "immeuble", 78, Y), "ch": declare(Polygon(boucle(L, -15, 15, 54, 80)), zone, "immeuble", 36, Y)}
	def facade_mur(M, q0, q1, y, h, f, bw=4.2, typ=OGIVE, cr=.3): murs(M, [q0, q1], y, [(typ, h, 1)], PIERRE, C, bw, (.72 if y < Y + 2 else .95, 1.), cr)
	for f, M in ((True, fin), (False, loin)):
		for s in (-1, 1):       # tours
			M.id = ids["t-" if s < 0 else "t+"]; q = boucle(L, 6.2, 17, 0, 11) if s > 0 else boucle(L, -17, -6.2, 0, 11); ch = q + [q[0]]; yy = Y
			if f: socle(M, ch, Y, 2.2, PIERRE)
			for k, (ty, h, bw) in enumerate(((-1, 9., 5.4), (OGIVE, 9., 5.4), (OGIVE, 8., 2.7), (OGIVE, 14., 5.4), (-1, 2.4, 5.4))):
				murs(M, ch, yy, [(ty, h, 1)], PIERRE, C, bw, (.7 if k == 0 else .95, 1.), .32); yy += h; corniche(M, q, yy - .3, [(0, 0), (.22, .1), (.34, .3), (.34, .5), (0, .62)] if f else [(0, 0), (.34, .4), (0, .6)], LISSE, G, ferme=True)
			c = L(11.6 * s, 5.5)
			for i, k in enumerate(q):
				d = nor(pt(k - c, 0)); d = np.array([d[0], d[2]]); aa = math.atan2(d[0], d[1]); hc = 0
				for h0, h1, l in ((0, 18, 1.9), (18, 34, 1.5), (34, 42, 1.1)): z = k + d * (l * .25); M.boite((z[0], Y + (h0 + h1) / 2, z[1]), (l * 1.15, h1 - h0, l * 1.15), PIERRE, C, a, 1, .35, "xXzZY", .75 if h0 == 0 else 1.)
				pinacle(M, k + d * .3, Y + 42, 1.1, 7.5, G, f)
			# balustrade
			for i in range(4): grille(fer, ch[i], ch[i + 1], yy + .2, 1.1, 1, col=(.5, .5, .5), id=M.id) if f else None
			M.pan([pt(k, yy + .1) for k in q], ZINC, (.6, .65, .68), .8, .4, UP)
		M.id = ids["nef"]; n = pt(L(0, -1) - L(0, 0), 0); w = [L(-6.4, .8), L(6.4, .8)]; M.mur(w[0], w[1], Y, Y + 30, PIERRE, C, ao0=.75, crasse=.25)
		# Trois portails en ébrasement, rose, galerie
		for s, l, h in ((-11.6, 2.1, 6.6), (0, 2.7, 8.4), (11.6, 2.1, 6.6)):
			t = .8 if s == 0 else 0.
			for k in range(4 if f else 2):
				e = 1.35 - k * (.16 if f else .4); z = t - .72 - k * .05; arc = [(-l * e, 0), (l * e, 0)] + [(l * e * math.cos(x) * 1.0, h * .52 * e + h * .52 * e * math.sin(x) ** .85) for x in np.linspace(0, math.pi, 9)]; po = [pt(L(s + x, z), Y + yy_) for x, yy_ in arc]; M.id = ids["nef"] if s == 0 else ids["t-" if s < 0 else "t+"]; dernier = k == (3 if f else 1); M.pan(po, BOIS if dernier else LISSE, (.34, .20, .12) if dernier else tuple(v * (1.05, .62, .92, 1.)[k] for v in C), 1 - .10 * k, .3, n)
		M.id = ids["nef"]; m = 24 if f else 12; cr = pt(L(0, .8), Y + 19.5); X = pt(L(1, 0) - L(0, 0), 0); rr = lambda r, z: [cr + n * z + X * math.cos(2 * math.pi * k / m) * r + UP * math.sin(2 * math.pi * k / m) * r for k in range(m)]
		M.pan(rr(5.4, .10), LISSE, G, 1, .3, n); M.pan(rr(4.9, .14), LISSE, (.10, .13, .22), .8, .1, n)
		for k in range(12):
			t = math.pi * k / 6; e = X * math.cos(t) + UP * math.sin(t); poutre(M, cr + n * .2 + e * .9, cr + n * .2 + e * 4.9, .22, .3, LISSE, C, f)
			if f:
				t2 = t + math.pi / 12; e2 = X * math.cos(t2) + UP * math.sin(t2); z = cr + n * .18 + e2 * 3.9; kk = [z + (X * math.cos(j * math.pi / 3) + UP * math.sin(j * math.pi / 3)) * .62 for j in range(6)]; M.pan(kk, LISSE, [(.42, .12, .10), (.12, .22, .46), (.44, .34, .10)][k % 3], .9, .05, n)
		if f:
			for r in (.9, 2.9, 4.8):
				for k in range(m): t0, t1 = 2 * math.pi * k / m, 2 * math.pi * (k + 1) / m; poutre(M, cr + n * .2 + (X * math.cos(t0) + UP * math.sin(t0)) * r, cr + n * .2 + (X * math.cos(t1) + UP * math.sin(t1)) * r, .2, .28, LISSE, C)
		for k in range(9): s = -5.6 + 1.4 * k; tube(M, L(s, .45), Y + 26.4, Y + 29.4, .16, .16, 6 if f else 4, LISSE, C, .2)
		corniche(M, w, Y + 25.8, [(0, 0), (.7, .15), (.7, .55), (0, .6)], LISSE, G); corniche(M, w, Y + 29.5, [(0, 0), (.7, .15), (.7, .65), (0, .7)], LISSE, G); corniche(M, w, Y + 10.6, [(0, 0), (.3, .15), (.3, .5), (0, .6)], LISSE, G)
		# Vaisseaux : bas-côtés, claire-voie, combles
		for nom, t0, t1 in (("nef", 11, 42), ("ch", 54, 70)):
			M.id = ids[nom]; nb = round((t1 - t0) / 5.2)
			for s in (1, -1):
				o = lambda x: L(x * s, t0) if s > 0 else L(x * s, t1); e = lambda x: L(x * s, t1) if s > 0 else L(x * s, t0)
				murs(M, [o(15), e(15)], Y, [(OGIVE, HB, 1)], PIERRE, C, 5.2, (.65, 1.), .35); murs(M, [o(7.2), e(7.2)], Y + HB + 3, [(OGIVE, H - HB - 3, 1)], PIERRE, C, 5.2, (.92, 1.), .25); corniche(M, [o(15), e(15)], Y + HB - .2, [(0, 0), (.3, .15), (.35, .5), (0, .55)], LISSE, G, bouts=False); corniche(M, [o(7.2), e(7.2)], Y + H - .3, [(0, 0), (.3, .15), (.4, .6), (0, .65)], LISSE, G, bouts=False)
				M.pan([pt(L(15.3 * s, t0), Y + HB + .2), pt(L(15.3 * s, t1), Y + HB + .2), pt(L(7.2 * s, t1), Y + HB + 3.4), pt(L(7.2 * s, t0), Y + HB + 3.4)], ZINC, (.72, .78, .80), .9, .3, V(0, 2, 0) + pt(L(s, 0) - L(0, 0), 0))
				if f: socle(M, [o(15), e(15)], Y, 2., PIERRE)
				for k in range(nb + 1):
					t = t0 + (t1 - t0) * k / nb
					if nom == "ch" and k == 0 or nom == "nef" and k == nb: continue
					an = a + s * math.pi / 2; contrefort(M, L(15 * s, t), an, Y, 17.5, 1.25, 2.9, PIERRE, C, f); pinacle(M, L(16.6 * s, t), Y + 17.4, 1.0, 5.2, G, f); p0, p1 = pt(L(15.6 * s, t), Y + 16.6), pt(L(7.3 * s, t), Y + 22.6); ns = 5 if f else 2
					for z in range(ns): g = lambda x: p0 + (p1 - p0) * x - UP * 1.7 * math.sin(x * math.pi) * .6; poutre(M, g(z / ns), g((z + 1) / ns), .7, .75, PIERRE, C, f)
			toit(M, [L(7.2, t0), L(7.2, t1), L(-7.2, t1), L(-7.2, t0)], Y + H + .3, 1.25, .3, ARDOISE, ar, 0, f, PIERRE, C, nom == "nef")
		M.id = ids["tr"]     # transept et flèche
		for s in (1, -1):
			for t, r in ((42, -1), (54, 1)): z = [L(7.2 * s, t), L(20.5 * s, t)]; z = z if (s > 0) == (r < 0) else z[::-1]; murs(M, z, Y, [(-1, 4, 1), (OGIVE, 10, 1), (OGIVE, H - 14, 1)], PIERRE, C, 4.6, (.7, 1.), .3)
			z = [L(20.5 * s, 42), L(20.5 * s, 54)]; z = z if s > 0 else z[::-1]; murs(M, z, Y, [(COCHERE, 7, 1), (OGIVE, H - 7, 1)], PIERRE, C, 4, (.7, 1.), .3); corniche(M, z, Y + H - .3, [(0, 0), (.3, .15), (.4, .6), (0, .65)], LISSE, G)
			for t in (42, 54): pinacle(M, L(20.6 * s, t), Y + H, 1.5, 9, G, f); contrefort(M, L(20.5 * s, t), a + s * math.pi / 2, Y, 24, 1.8, 2.4, PIERRE, C, f)
		toit(M, [L(-20.6, 42), L(20.6, 42), L(20.6, 54), L(-20.6, 54)], Y + H + .3, 1.4, .3, ARDOISE, ar, 0, f, PIERRE, C); c = L(0, 48); tube(M, c, Y + 34, Y + 44, 2.7, 2.4, 8, ZINC, pl, .3, lisse_=False); tube(M, c, Y + 43.6, Y + 78, 3.0, .05, 8, ZINC, pl, .25, lisse_=False)
		for k in range(8): t = math.pi / 4 * k; pinacle(M, c + np.array([math.cos(t), math.sin(t)]) * 2.9, Y + 41, .5, 7, pl, f)
		if f: tube(M, c, Y + 77.5, Y + 81, .06, .05, 5, METAL, (.5, .42, .2)); poutre(M, pt(c, Y + 80) - V(.8, 0, 0), pt(c, Y + 80) + V(.8, 0, 0), .1, .1, METAL, (.5, .42, .2))
		# Chevet
		M.id = ids["ch"]; ab = [L(7.2, 70), L(6.4, 74.5), L(2.9, 77.4), L(-2.9, 77.4), L(-6.4, 74.5), L(-7.2, 70)]; ba = [L(15, 70), L(13.2, 76.8), L(6, 81.5), L(-6, 81.5), L(-13.2, 76.8), L(-15, 70)]; murs(M, ba, Y, [(OGIVE, HB, 1)], PIERRE, C, 5., (.65, 1.), .35); murs(M, ab, Y + HB + 2, [(OGIVE, H - HB - 2, 1)], PIERRE, C, 5., (.9, 1.), .25); nappe(M, [(ba, Y + HB), (ab, Y + HB + 3)], [ZINC], [(.72, .78, .8)]); K = pt(L(0, 70), Y + H + 9.3)
		for k in range(5): M.pan([pt(ab[k], Y + H), pt(ab[k + 1], Y + H), K], ARDOISE, ar, 1, .2, nor(pt((ab[k] + ab[k + 1]) / 2 - L(0, 70), 4.)))
		for k in range(1, 5): d = ba[k] - L(0, 70); an = math.atan2(d[0], d[1]); contrefort(M, ba[k], an, Y, 17, 1.2, 2.4, PIERRE, C, f, True); d = d / math.hypot(*d); pinacle(M, ba[k] + d * 1.4, Y + 17, 1., 5, G, f); poutre(M, pt(ba[k] + d * .6, Y + 16.4), pt(ab[k], Y + 22.4), .7, .75, PIERRE, C, f)
	LIEUX["parvis"] = [-138, -238]

# --- Grands magasins : îlot haussmannien à grandes baies, dômes de zinc et verre aux angles
def magasin(nom, g):
	for f, b, coin in lots(g, 12.5, (14, 17)):
		id = haussmann(nom, f, b, coin=coin, etages=5); 
		if not coin or len(f) < 3: continue
		m = len(f) // 2; c = (f[m] + f[m - 1]) / 2 if len(f) % 2 == 0 else f[m]; d = c - (b[0] + b[-1]) / 2; c = c - d / max(math.hypot(*d), .1) * 4.6; y = BAT[id]["y"] + BAT[id]["h"] - 3.4; fin, loin, fer = pate(nom)
		for q, M in ((True, fin), (False, loin)):
			M.id = id; n = 16 if q else 8; tube(M, c, y - 1, y + 3.4, 4.3, 4.2, n, PIERRE, (1., .96, .88), .15)
			for k in range(n // 2): t = 4 * math.pi * k / n; e = np.array([math.cos(t), math.sin(t)]); p = c + e * 4.32; M.boite((p[0], y + 1.6, p[1]), (1.0, 2.4, .1), METAL, (.18, .22, .26), math.atan2(e[0], e[1]), 1, .1, "xXZ")
			pr = [(4.7, 3.4), (4.6, 4.6), (4.0, 6.4), (2.9, 8.), (1.4, 9.2), (.9, 9.5)] if q else [(4.7, 3.4), (3.6, 7.), (.9, 9.5)]
			for (r0, h0), (r1, h1) in zip(pr, pr[1:]): tube(M, c, y + h0, y + h1, r0, r1, n, ZINC, (.62, .76, .74), .2)
			tube(M, c, y + 9.4, y + 11.6, .85, .8, 8, LISSE, (1, .95, .8), .1); tube(M, c, y + 11.5, y + 13.4, 1.1, .05, 8, ZINC, (.62, .76, .74), .2); tube(M, c, y + 13.3, y + 17., .06, .04, 4, METAL, (.4, .4, .4))

# --- La grande tour : six jambes, une soucoupe, un fût de treillis à six pans, une lanterne, un mât
FER, ROUGE, BLANC = (.50, .56, .53), (.78, .20, .13), (1.25, 1.2, 1.1)
def grande_tour():
	Y = max(SOL(TOUR + np.array([math.cos(t), math.sin(t)]) * 40) for t in np.linspace(0, 6.28, 24)) + .3; h1 = 46.; fin, loin, fer = pate("tour_a"); f2, l2, fe2 = pate("tour_b"); ray = lambda h: 12.5 + 32. * (1 - h / h1) ** 1.9
	pol = lambda t, r: TOUR + np.array([math.cos(t), math.sin(t)]) * r
	pieds = []
	for k in range(6):
		t = math.pi / 6 + k * math.pi / 3; e = np.array([math.cos(t), math.sin(t)]); w = np.array([-e[1], e[0]]); pied = Polygon([pol(t, 47) + w * 4.5, pol(t, 47) - w * 4.5, pol(t, 26) - w * 3.5, pol(t, 26) + w * 3.5]); id = declare(pied, "tour", "immeuble", h1 + 3, Y, tour="pied", sens=round(t, 3), v=9000); pieds.append(id)
		for f, M in ((True, fin), (False, loin)):
			M.id = id; n = 9 if f else 5; S = []
			for i in range(n + 1):
				h = h1 * (i / n) ** .92; r = ray(h); q = 1 - i / n; ep, la = 2.2 + 4.2 * q, 2.4 + 3.4 * q; S.append([pt(TOUR + e * (r + x * ep / 2) + w * z * la / 2, Y + h) for x, z in ((1, 1), (1, -1), (-1, -1), (-1, 1))])
			c = pol(t, ray(0)); M.boite((c[0], Y + .2, c[1]), (8.4, 3.2, 9.6), PIERRE, (.95, .92, .86), -t + math.pi / 2, 1, .35, "xXzZY", .7); M.boite((c[0], Y + 2.1, c[1]), (7.4, .6, 8.6), LISSE, (.9, .88, .82), -t + math.pi / 2, 1, .3, "xXzZY")
			for i in range(n):
				a, b = S[i], S[i + 1]
				for j in range(4):
					g = (j + 1) % 4; vers = np.cross(a[g] - a[j], b[j] - a[j]); poutre(M, a[j], b[j], .62, .62, METAL, FER, f, crasse=.35); poutre(M, b[j], b[g], .26, .32, METAL, FER, f, vers=vers)
					if f or j % 2 == 0: poutre(M, a[j], b[g], .2, .3, METAL, FER, f, vers=vers); poutre(M, a[g], b[j], .2, .3, METAL, FER, f, vers=vers)
			# Arc entre deux jambes
			tt = t + math.pi / 3; A, B_ = 24 if f else 10, []
			for i in range(A + 1): x = i / A; h = 17 + 13 * math.sin(math.pi * x) ** .8; ang = t + .10 + (tt - t - .20) * x; B_.append((pt(pol(ang, ray(h) + 1.4), Y + h), pt(pol(ang, ray(h + 2.4) + 1.4), Y + h + 2.4)))
			for i in range(A):
				(p, q), (p2, q2) = B_[i], B_[i + 1]; poutre(M, p, p2, .3, .4, METAL, FER, f); poutre(M, q, q2, .3, .4, METAL, FER, f)
				if f: poutre(M, p if i % 2 else q, q2 if i % 2 else p2, .16, .2, METAL, FER, True); poutre(M, p, q, .14, .16, METAL, FER, True)
	b0 = Y + h1 - 3; H = 180 - h1 + 3; id = declare(Point(*TOUR).buffer(16, 3), "tour", "immeuble", H, b0, tour="corps", assise=round(b0 - Y, 2), v=90000)
	for f, M in ((True, f2), (False, l2)):
		M.id = id; m = 36 if f else 16
		pr = [(12.5, 0), (13.6, .6), (17.5, 3.4), (19.2, 4.2)]      # dessous de la soucoupe
		for (r0, h0), (r1, h1_) in zip(pr, pr[1:]):
			for j in range(m): t0, t1 = 2 * math.pi * j / m, 2 * math.pi * (j + 1) / m; M.pan([pt(pol(t0, r0), b0 + h0), pt(pol(t1, r0), b0 + h0), pt(pol(t1, r1), b0 + h1_), pt(pol(t0, r1), b0 + h1_)], TOLE, BLANC, .8, .25, nor(pt(pol((t0 + t1) / 2, 1) - TOUR, -1.1)))
		disque(M, TOUR, b0 + .02, 12.5, m, TOLE, (.6, .62, .62), False, ao=.6); ch = [pol(2 * math.pi * j / m, 19.2) for j in range(m, -1, -1)]; murs(M, ch, b0 + 4.2, [(BANDE, 3.4, 1), (-1, .5, 1), (BANDE, 3.2, 1)], TOLE, BLANC, 19.2 * 2 * math.pi / m, (.95, 1.), .1)
		corniche(M, ch[:-1], b0 + 4., [(0, 0), (.5, .05), (.5, .35), (0, .4)], TOLE, ROUGE, ferme=True); corniche(M, ch[:-1], b0 + 11.2, [(0, 0), (.7, .1), (.7, .5), (0, .9)], TOLE, ROUGE, ferme=True); q = [(19.2, 12.), (13., 13.6), (6.8, 14.2)]
		for (r0, h0), (r1, h1_) in zip(q, q[1:]): tube(M, TOUR, b0 + h0, b0 + h1_, r0, r1, m, ZINC, (.72, .78, .78), .25)
		if f:
			for j in range(m): t0, t1 = 2 * math.pi * j / m, 2 * math.pi * (j + 1) / m; grille(fe2, pol(t1, 19.6), pol(t0, 19.6), b0 + 12., 1.3, 0, id=id)
		def treillis(y0, y1, r0, r1, n, s, d, col):
			S = [[pt(pol(math.pi / 3 * j, r0 + (r1 - r0) * i / n), y0 + (y1 - y0) * i / n) for j in range(6)] for i in range(n + 1)]
			for i in range(n):
				co = col(i) if callable(col) else col
				for j in range(6):
					g = (j + 1) % 6; a, b, c_, d_ = S[i][j], S[i][g], S[i + 1][j], S[i + 1][g]; v_ = np.cross(b - a, c_ - a); poutre(M, a, c_, s, s, METAL, co, f); poutre(M, c_, d_, d, d * 1.2, METAL, co, f, vers=v_)
					if f or (i + j) % 2 == 0: poutre(M, a, d_, d * .8, d, METAL, co, f, vers=v_)
					if f or (i + j) % 2: poutre(M, b, c_, d * .8, d, METAL, co, f, vers=v_)
		treillis(b0 + 13.6, b0 + 74, 6.8, 3.3, 11 if f else 7, .52, .24, FER)
		tube(M, TOUR, b0 + 12, b0 + 74, 1.5, 1.3, 10 if f else 5, TOLE, (.75, .77, .75), .35)      # cage d'ascenseur
		for y_, r in ((36., 6.6), (55., 5.4)): tube(M, TOUR, b0 + y_, b0 + y_ + .5, r, r, m // 2, TOLE, ROUGE, .2); disque(M, TOUR, b0 + y_ + .5, r, m // 2, TOLE, (.6, .62, .62)); disque(M, TOUR, b0 + y_, r, m // 2, TOLE, (.5, .5, .5), False, ao=.6)
		l = 24 if f else 10; tube(M, TOUR, b0 + 72, b0 + 74.5, 3.4, 6.4, l, TOLE, BLANC, .2, ao=.75); cl = [pol(2 * math.pi * j / l, 6.4) for j in range(l, -1, -1)]; murs(M, cl, b0 + 74.5, [(BANDE, 3.3, 2)], TOLE, BLANC, 6.4 * 2 * math.pi / l, (.95, 1.), .1); corniche(M, cl[:-1], b0 + 74.2, [(0, 0), (.3, .05), (.3, .3), (0, .35)], TOLE, ROUGE, ferme=True); tube(M, TOUR, b0 + 81.1, b0 + 84.5, 6.8, 2.2, l, ZINC, (.72, .78, .78), .2)
		zebre = lambda i: ROUGE if i % 2 == 0 else BLANC
		treillis(b0 + 84, b0 + 114, 1.9, 1.0, 8 if f else 6, .26, .12, zebre)
		for i in range(5): tube(M, TOUR, b0 + 114 + i * 4, b0 + 118 + i * 4, .42 - i * .05, .37 - i * .05, 7 if f else 4, METAL, zebre(i), .2)
		if f:
			for i in range(4):
				for t in (0, math.pi / 2, math.pi, 3 * math.pi / 2): o = pt(TOUR, b0 + 116 + i * 4); e = pt(np.array([math.cos(t), math.sin(t)]), 0); poutre(M, o, o + e * (2.2 - i * .3), .08, .08, METAL, (.4, .42, .42)); poutre(M, o + e * (2.2 - i * .3) - UP * .9, o + e * (2.2 - i * .3) + UP * .9, .07, .07, METAL, (.4, .42, .42))
			for k, (h, t, r) in enumerate(((36.5, .4, 1.6), (36.5, 2.6, 1.3), (55.5, 1.5, 1.4), (55.5, 4.4, 1.7), (36.5, 4.9, 1.5))):      # paraboles
				c = pt(pol(t, 6.0 if h < 50 else 4.9), b0 + h + 1.9); n = nor(pt(np.array([math.cos(t), math.sin(t)]), .1)); X = nor(np.cross(UP, n)); Z = np.cross(n, X); co = lambda rr, z: [c + n * z + (X * math.cos(math.pi * j / 6) + Z * math.sin(math.pi * j / 6)) * rr for j in range(12)]; o, i_ = co(r, .7), co(r * .45, .15)
				for j in range(12): g = (j + 1) % 12; M.pan([o[j], o[g], i_[g], i_[j]], TOLE, BLANC, .85, .1, n * 1.5 - (o[j] + o[g] - 2 * c - n * 1.4) * .4); M.pan([o[j], o[g], i_[g], i_[j]], TOLE, (.8, .8, .78), .8, .2, -n * 1.5 + (o[j] + o[g] - 2 * c - n * 1.4) * .4)
				M.pan(i_, TOLE, BLANC, .7, .1, n); poutre(M, c, c + n * 1.7, .06, .06, METAL, (.3, .3, .3)); poutre(M, c - n * .8, c + n * .15, .3, .3, METAL, FER)

# --- Maison de la télévision : deux croissants modernes autour de l'esplanade
def croissants():
	pol = lambda t, r: TOUR + np.array([math.sin(t), -math.cos(t)]) * r
	for cote in (1, -1):
		for k in range(4):
			t0, t1 = .74 + k * .36, .74 + (k + 1) * .36; ne = 5 if k in (1, 2) else 4; n = 6; r0, r1 = 73., 86.; av = [pol(cote * (t0 + (t1 - t0) * i / n), r0) for i in range(n + 1)]; ar = [pol(cote * (t0 + (t1 - t0) * i / n), r1) for i in range(n + 1)]
			if cote > 0: av, ar = av[::-1], ar[::-1]
			if dehors(av[0], av[1]) @ (TOUR - av[0]) < 0: av, ar = av[::-1], ar[::-1]
			poly = Polygon(np.vstack([av, ar[::-1]])).buffer(0); y = pts_sol(poly)[1] + .15; H = 4.6 + 3.1 * ne; id = declare(poly, "tour", "immeuble", H + .8, y); fin, loin, fer = pate("croissant%d%d" % (cote > 0, k // 2)); C = (1.02, .99, .93)
			for f, M in ((True, fin), (False, loin)):
				M.id = id; a = np.array(av); b = np.array(ar)
				murs(M, a, y, [(CAFE, 4.6, 1), (BANDE, 3.1, ne)], BETON, C, 3.4, (.7, 1.), .2); murs(M, b[::-1], y, [(CAFE, 4.6, 1), (LOGGIA, 3.1, ne)], BETON, C, 3.6, (.7, 1.), .2, v0=30); M.mur(a[-1], b[-1], y - 1, y + H, BETON, C, crasse=.3); M.mur(b[0], a[0], y - 1, y + H, BETON, C, crasse=.3)
				if f: socle(M, a, y); socle(M, b[::-1], y)
				for i in range(n): M.pan([pt(a[i], y + H + .05), pt(a[i + 1], y + H + .05), pt(b[i + 1], y + H + .05), pt(b[i], y + H + .05)], BETON, (.55, .55, .54), .9, .6, UP)
				for ch in (a, b[::-1]): corniche(M, ch, y + H - .1, [(0, 0), (.45, .05), (.45, .8), (-.2, .8), (-.2, .1)] if f else [(0, 0), (.45, .8), (-.2, .8)], BETON, C)
				if f:
					for t in range(ne): corniche(M, a, y + 4.55 + 3.1 * t, [(0, -.05), (.5, 0), (.5, .22), (0, .26)], BETON, tuple(v * 1.04 for v in C), bouts=False)
					for i in range(n): p = a[i] + dehors(a[0], a[-1]) * 1.5; tube(M, p, y - .5, y + 4.5, .28, .28, 8, BETON, C, .3)
				q = (a[3] + b[3]) / 2; M.boite((q[0], y + H + 1.4, q[1]), (7, 2.8, 5), BETON, C, u(0, 3), 1, .3)
				if f: poutre(M, pt(q, y + H + 2.8), pt(q, y + H + 9), .12, .12, METAL, ROUGE)

# --- Ouvrages sans numéro (ils ne tombent pas) : ponts, parapets des quais, voies ferrées. Matière projetée (objet.gdshader).
def ouvrages(brut):
	M = Maille(); C = (.92, .88, .79); Z = 1e-3
	hp = lambda p0, p1, t: max(SOL(p0 + (p1 - p0) * t), 0.) + 1.5 * math.sin(math.pi * t) * smooth_(0, .12, min(t, 1 - t)) + .02
	riv = P.riviere
	for _, p0, p1, l in P.PONTS:
		p0, p1 = np.array(p0, float), np.array(p1, float); L = math.hypot(*(p1 - p0)); d = (p1 - p0) / L; w = np.array([-d[1], d[0]]); it = LineString([p0, p1]).intersection(riv); t0, t1 = (LineString([p0, p1]).project(Point(c)) / L for c in (it.coords[0], it.coords[-1])); t0, t1 = min(t0, t1), max(t0, t1); na = 3; A = lambda t, s, y: V(*(p0 + d * L * t + w * s)[:1], y, (p0 + d * L * t + w * s)[1]); fl = P.LIT
		N = 48; ts = np.linspace(0, 1, N + 1); de = 7.55
		for s in (1, -1):
			for i in range(N):
				a, b = ts[i], ts[i + 1]; ya, yb = hp(p0, p1, a), hp(p0, p1, b); n = pt(w * s, 0)
				def dessous(t):       # intrados des arches
					if t <= t0 or t >= t1: return P.LIT
					x = (t - t0) / (t1 - t0) * na; k = x - math.floor(x); pile = .10; q = min(max((k - pile) / (1 - 2 * pile), 0), 1); return P.LIT + (0 if k < pile or k > 1 - pile else 2.6 + 3.6 * math.sin(math.pi * q) ** .55)
				pr = 4
				for j in range(pr):
					u0, u1 = a + (b - a) * j / pr, a + (b - a) * (j + 1) / pr; h0, h1 = ya + (yb - ya) * j / pr, ya + (yb - ya) * (j + 1) / pr; b0, b1 = min(dessous(u0 + 1e-4), h0 - .7), min(dessous(u1 - 1e-4), h1 - .7); M.pan([A(u0, de * s, b0), A(u1, de * s, b1), A(u1, de * s, h1 - .05), A(u0, de * s, h0 - .05)], PIERRE, C, [.7, .7, 1, 1], .4, n)
					if s > 0 and t0 < (u0 + u1) / 2 < t1: M.pan([A(u0, de, b0), A(u1, de, b1), A(u1, -de, b1), A(u0, -de, b0)], PIERRE, C, .45, .5, V(0, -1, 0) if abs(b1 - b0) < .8 else nor(pt(d * (1 if b1 > b0 else -1) * -1, -.3)))
				for c0, c1, h0, h1, col in ((de - .42, de + .12, -.05, .12, C), (de - .34, de, .12, .92, C), (de - .44, de + .10, .92, 1.10, tuple(v * 1.06 for v in C))):      # plinthe, parapet, tablette
					M.pan([A(a, s * c1, ya + h0), A(b, s * c1, yb + h0), A(b, s * c1, yb + h1), A(a, s * c1, ya + h1)], PIERRE, col, 1, .3, n); M.pan([A(a, s * c0, ya + h0), A(b, s * c0, yb + h0), A(b, s * c0, yb + h1), A(a, s * c0, ya + h1)], PIERRE, col, .9, .3, -n); M.pan([A(a, s * c0, ya + h1), A(b, s * c0, yb + h1), A(b, s * c1, yb + h1), A(a, s * c1, ya + h1)], PIERRE, col, 1, .3, UP)
			for k in range(na + 1):       # becs des piles
				t = t0 + (t1 - t0) * k / na; q = p0 + d * L * t + w * s * de; y = hp(p0, p1, t); tube(M, q, P.LIT - .5, y - 1.2, 1.9, 1.7, 10, PIERRE, C, .5, ao=.8); tube(M, q, y - 1.2, y - .3, 1.9, .3, 10, PIERRE, C, .3)
	# Parapets des quais
	for r in (P.riviere.buffer(.55).exterior,):
		c = [p for p in P.lisse(P.RIV)]
		for s in (1, -1):
			q = decale(c, s * (P.LARG_RIV / 2 + .5)); q = q if s > 0 else q[::-1]
			for i in range(len(q) - 1):
				a, b = q[i], q[i + 1]; m = (a + b) / 2
				if abs(m[0]) > 590 or any(abs(m[0] - p[1][0]) < 10.5 for p in P.PONTS): continue
				n = dehors(a, b); ya, yb = SOL(a) + .12, SOL(b) + .12
				for c0, c1, h0, h1 in ((-.2, .2, -.2, .78), (-.28, .28, .78, .95)):
					for z, g in ((c0, -1), (c1, 1)): M.pan([pt(a + n * z, ya + h0), pt(b + n * z, yb + h0), pt(b + n * z, yb + h1), pt(a + n * z, ya + h1)], PIERRE, C, [.75, .75, 1, 1], .3, pt(n * g, 0))
					M.pan([pt(a + n * c0, ya + h1), pt(b + n * c0, yb + h1), pt(b + n * c1, yb + h1), pt(a + n * c1, ya + h1)], PIERRE, C, 1, .3, UP)
	n1 = M.ecrit(brut + "/obj_ouvrages.bin")
	M = Maille()
	for r in P.RAILS:
		l = LineString(P.lisse(r, 4.)); D = np.arange(0, min(l.length, 420), 1.1); pts = [np.array(l.interpolate(x).coords[0]) for x in D]
		for i in range(len(pts) - 1):
			a, b = pts[i], pts[i + 1]
			if abs(a[0]) > 598: break
			n = dehors(a, b); y = SOL(a) + .10; y2 = SOL(b) + .10; an = math.atan2(-(b - a)[1], (b - a)[0]); M.boite((a[0], y + .06, a[1]), (.24, .16, 2.5), BOIS, (.42, .34, .28), an, .9, .5, "xXY")
			for s in (-.72, .72):
				p, q = a + n * s, b + n * s; e = n * .04
				M.pan([pt(p - e, y + .29), pt(q - e, y2 + .29), pt(q + e, y2 + .29), pt(p + e, y + .29)], METAL, (.9, .88, .85), 1, .1, UP)
				for g in (1, -1): M.pan([pt(p + e * g, y + .12), pt(q + e * g, y2 + .12), pt(q + e * g, y2 + .29), pt(p + e * g, y + .29)], METAL, (.40, .28, .20), .8, .5, pt(n * g, 0))
	print("ouvrages :", n1, "voies :", M.ecrit(brut + "/obj_voies.bin"))
def smooth_(a, b, x): t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t)

def batit(): eglise(); mairie(); ferme(); gare(); silo(); cathedrale(); grande_tour(); croissants()
def modernes():
	for k, (c, a, w, d, n, l) in enumerate([((-318, -170), 1.2, 42, 13, 14, 1), ((-330, -250), 1.45, 36, 13, 17, 0), ((-262, -372), .5, 40, 13, 12, 1), ((-150, -470), .3, 46, 13, 16, 0), ((160, -478), -.4, 40, 13, 18, 1), ((262, -420), -.7, 34, 14, 20, 0), ((330, -300), 1.5, 44, 13, 13, 1), ((318, -190), 1.4, 30, 15, 19, 0), ((345, -120), 1.3, 38, 13, 12, 1)]): tour60("m%d" % (k // 2), c, a, w, d, n, l, "tour" if c[1] < -455 else "capitale")
