"""Les constructions de la ferme, planche par planche. python3 outils/blender/batiments.py <projet> [noms] [vite]
Sortie : matieres/batiments.glb (un maillage par morceau) et matieres/batiments.json (boîtes de collision, points utiles).
Repère de Godot (Y haut, -Z nord), mètres. Par sommet : COLOR = teinte (rvb) et lumière du ciel reçue (a), UV2 = (couche du tableau bati_col, crasse).
Chaque planche reçoit une seule lame de la texture scannée (table LAMES) : les joints de la photo ne traversent jamais une pièce."""
import sys, os, json, math
import numpy as np
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

PROJ = sys.argv[1]; VITE = 'vite' in sys.argv; SEULS = [a for a in sys.argv[2:] if a != 'vite']
BRUN, GRIS, BLEU, SOMBRE, TUILE, PIERRE, CREPI, TOLE, ROUILLE, FER, PAILLE, ECORCE, FOIN, JUTE, BRIQUE, BOUT = range(16)
# Bords des lames dans chaque texture (pixels sur 1024) et taille du carreau (m).
_b = [40, 118, 197, 276, 355, 434, 512, 590, 669, 748, 826, 906, 986]
LAMES = {BRUN: [(a + 5, b - 5) for a, b in zip(_b, _b[1:])], GRIS: [(a + 8, b - 8) for a, b in zip([21, 167, 321, 467, 611, 757], [167, 321, 467, 611, 757, 899])],
	BLEU: [(a + 13, b - 13) for a, b in zip([112, 285, 458, 627, 793], [285, 458, 627, 793, 962])], SOMBRE: [(a + 7, b - 7) for a, b in zip([62, 172, 286, 402, 516, 631, 746, 861], [172, 286, 402, 516, 631, 746, 861, 973])]}
ECH = {BRUN: 1.8, GRIS: 2.0, BLEU: 1.0, SOMBRE: 1.8, TUILE: 2.6, PIERRE: 2.0, CREPI: 2.0, TOLE: 1.8, ROUILLE: 1.0, FER: 1.0, PAILLE: 1.05, ECORCE: .7, FOIN: .9, JUTE: .5, BRIQUE: 1.0, BOUT: 1.0}
R = np.random.default_rng(7)
u = lambda a, b: float(R.uniform(a, b))
V = lambda *a: np.array(a, float)
def nor(v): v = np.asarray(v, float); return v / max(np.linalg.norm(v), 1e-9)
def rot(axe, a):
	x, y, z = nor(axe); c, s = math.cos(a), math.sin(a); d = 1 - c
	return np.array([[c + x * x * d, x * y * d - z * s, x * z * d + y * s], [y * x * d + z * s, c + y * y * d, y * z * d - x * s], [z * x * d - y * s, z * y * d + x * s, c + z * z * d]])
def base(long, face):
	"""Colonnes : largeur, longueur, épaisseur (face visible)."""
	l = nor(long); f = nor(np.asarray(face, float) - np.dot(face, l) * l); return np.stack([np.cross(l, f), l, f], 1)
def alea(x, z, g=0): # bruit doux
	i, j = math.floor(x), math.floor(z); f, h = x - i, z - j; f, h = f * f * (3 - 2 * f), h * h * (3 - 2 * h)
	q = lambda a, b: (math.sin(a * 127.1 + b * 311.7 + g * 74.7) * 43758.5453) % 1
	return ((q(i, j) * (1 - f) + q(i + 1, j) * f) * (1 - h) + (q(i, j + 1) * (1 - f) + q(i + 1, j + 1) * f) * h) * 2 - 1
def fb(x, z, g=0): return (alea(x, z, g) + .5 * alea(2.1 * x, 2.1 * z, g + 1) + .25 * alea(4.3 * x, 4.3 * z, g + 2)) / 1.75

TOUS = {}
COL = []; PTS = {}
def boite_col(nom, c, t, b=None): COL.append({'n': nom, 'c': [round(float(v), 4) for v in c], 't': [round(float(v), 4) for v in t], 'b': [round(float(v), 5) for v in (np.eye(3) if b is None else b).T.reshape(-1)]})

class M:
	def __init__(s, nom, ao=True): s.nom, s.ao = nom, ao; s.p, s.n, s.uv, s.l, s.c, s.f, s.pr = [], [], [], [], [], [], []; TOUS[nom] = s; s.k = 0; s.o = V(0, 0, 0); s.r = np.eye(3)
	def place(s, o, r=None): s.o = V(*o); s.r = np.eye(3) if r is None else r; return s
	def face(s, pts, uvs, couche, teinte=(1, 1, 1), crasse=0., normales=None):
		pts = [np.asarray(q, float) for q in pts]
		if normales is None:
			n = np.zeros(3)
			for i in range(1, len(pts) - 1): n += np.cross(pts[i] - pts[0], pts[i + 1] - pts[0])
			normales = [nor(n)] * len(pts)
		cr = crasse if hasattr(crasse, '__len__') else [crasse] * len(pts)
		for q, n, t, c in zip(pts, normales, uvs, cr): s.p.append(s.r @ q + s.o); s.n.append(s.r @ np.asarray(n, float)); s.uv.append(t); s.l.append((couche, c)); s.c.append(teinte)
		for i in range(1, len(pts) - 1): s.f.append((s.k, s.k + i, s.k + i + 1))
		s.k += len(pts)
	def planche(s, a, b, face, larg, ep, couche, teinte=None, crasse=0., cg=None, seg=.6, bh=0., arrond=0.004, jeu=1., lame=None, coupe=(0, 0), coupe0=(0, 0)):
		"""De a à b, la face vers `face`. coupe : décalage en longueur des coins gauche/droit au bout b (pignons) ; coupe0 au bout a. crasse peut dépendre du point (fonction)."""
		a, b = V(*a), V(*b); L = np.linalg.norm(b - a); B = base(b - a, face)
		if teinte is None: g = u(.80, 1.12); teinte = (g * u(.97, 1.03), g, g * u(.96, 1.03))
		w, e, r = larg / 2, ep / 2, min(arrond, ep * .3, larg * .3)
		sec = [(-w, -e), (-w, e - r), (-w + r, e), (w - r, e), (w, e - r), (w, -e)]     # chanfreins du côté vu seulement
		n = max(1, round(L / seg / 1.35)) if seg else 1; ech = ECH[couche]
		if couche in LAMES:
			q = LAMES[couche]; x0, x1 = q[int(R.integers(len(q))) if lame is None else lame % len(q)]; x0, x1 = x0 / 1024, x1 / 1024; dv = u(0, 1)
			if u(0, 1) < .5: x0, x1 = x1, x0
			us = lambda x: x0 + (x1 - x0) * min(max((x + w) / (2 * w), 0), 1)
		else: x0 = u(0, 1); dv = u(0, 1); us = lambda x: x0 + x / ech
		dl = u(-1, 1) * bh; ph = u(0, 3); jx, jz = u(-1, 1) * bh * .6, u(-1, 1) * bh
		def pt(t, x, z):
			y = t * L
			if t == 1: y += coupe[0] * (1 - (x + w) / (2 * w)) + coupe[1] * (x + w) / (2 * w)
			if t == 0: y += coupe0[0] * (1 - (x + w) / (2 * w)) + coupe0[1] * (x + w) / (2 * w)
			cb = math.sin(t * math.pi + ph * .2) * bh * .5 * math.sin(ph)
			return a + B @ V(x + jx * t, y, z + cb + jz * (t - .3)), y
		# Pans : flanc, chanfrein, face, chanfrein, flanc, dos. La face suit la longueur de près, le dos de loin.
		fin = r > .0015 and larg > .03
		for k, (ka, kb, uv, te_, nk) in enumerate(((0, 1, (-w * .7, -w * .98), .86, 1), (1, 2, (-w * .98, -w + r), 1.12, n), (2, 3, None, 1., n), (3, 4, (w - r, w * .98), 1.12, n), (4, 5, (w * .98, w * .7), .86, 1), (5, 0, None, .95, max(1, n // 2)))):
			if not fin and k in (1, 3): continue
			(xa, za), (xb, zb) = sec[ka], sec[kb]
			if not fin: za, zb = max(za, e - r) if za > 0 else za, max(zb, e - r) if zb > 0 else zb; xa, xb = (-w if xa < 0 else w), (-w if xb < 0 else w)
			ua, ub = (us(xa), us(xb)) if uv is None else (us(uv[0]), us(uv[1])); te = tuple(v * te_ for v in teinte)
			for i in range(nk):
				P = [pt(i / nk, xa, za), pt(i / nk, xb, zb), pt((i + 1) / nk, xb, zb), pt((i + 1) / nk, xa, za)]; T = [(q, 1 - (P[l][1] / ech + dv)) for l, q in enumerate((ua, ub, ub, ua))]
				q = [p for p, _ in P]; s.face(q, T, couche, te, [crasse(p) for p in q] if callable(crasse) else crasse)
		for t, S in ((0, ((-w, e), (-w, -e), (w, -e), (w, e))), (1, ((w, e), (w, -e), (-w, -e), (-w, e)))):
			s.face([pt(t, *c)[0] for c in S], [(us(c[0]), dv + c[1] / ech * .5) for c in S], couche, tuple(v * .62 for v in teinte), .3)
	def boite(s, c, t, couche, B=None, teinte=(1, 1, 1), crasse=0., ech=None, faces='xXyYzZ'):
		"""Boîte à texture en mètres (pierre, dalle)."""
		c, t = V(*c), V(*t) / 2; B = np.eye(3) if B is None else B; e = ech or ECH[couche]; ox, oy = u(0, 1), u(0, 1)
		for nm, n, a, b in (('X', (1, 0, 0), (0, 0, -1), (0, 1, 0)), ('x', (-1, 0, 0), (0, 0, 1), (0, 1, 0)), ('Y', (0, 1, 0), (1, 0, 0), (0, 0, -1)), ('y', (0, -1, 0), (1, 0, 0), (0, 0, 1)), ('Z', (0, 0, 1), (1, 0, 0), (0, 1, 0)), ('z', (0, 0, -1), (-1, 0, 0), (0, 1, 0))):
			if nm not in faces: continue
			n, a, b = V(*n), V(*a), V(*b); q = [n + x * a + y * b for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
			P = [c + B @ (k * t) for k in q]; s.face(P, [(np.dot(k * t, a) / e + ox, -np.dot(k * t, b) / e + oy) for k in q], couche, teinte, crasse)
	def pierre(s, c, t, couche=PIERRE, B=None, teinte=None, crasse=0., usure=.06):
		"""Bloc de pierre taillé à la main : coins rognés et irréguliers (24 faces)."""
		c, t = V(*c), V(*t) / 2; B = np.eye(3) if B is None else B; e = ECH[couche] * 1.0; g = u(.78, 1.15); teinte = teinte or (g, g * u(.96, 1.0), g * u(.90, 1.0)); ox, oy = u(0, 1), u(0, 1)
		r = min(t) * usure * 5; G = {}
		for x in (-1, 1):
			for y in (-1, 1):
				for z in (-1, 1): G[x, y, z] = V(x, y, z) * t * (1 + np.array([u(-usure, usure) for _ in range(3)]))
		def co(k, ax):  # sommet du coin k pour la face d'axe ax : seules les arêtes debout sont rognées
			p = G[k].copy(); i = 2 - ax
			if usure > .05: p[i] -= k[i] * r
			return p
		uvp = lambda p, ax: ((p[(ax + 1) % 3] if ax != 1 else p[0]) / e + ox, -(p[1] if ax != 1 else p[2]) / e + oy) if ax != 0 else (p[2] / e + ox, -p[1] / e + oy)
		def f(P, ax, te=1.):
			P = [np.asarray(p) for p in P]; n = np.cross(P[1] - P[0], P[2] - P[0])
			if np.dot(n, sum(P)) < 0: P = P[::-1]
			s.face([c + B @ p for p in P], [uvp(p, ax) for p in P], couche, tuple(v * te for v in teinte), crasse)
		c4 = ((-1, -1), (1, -1), (1, 1), (-1, 1))
		for sg in (-1, 1): f([co(k, 0) for k in ((sg, -1, -1), (sg, -1, 1), (sg, 1, 1), (sg, 1, -1))], 0); f([co(k, 2) for k in ((-1, -1, sg), (1, -1, sg), (1, 1, sg), (-1, 1, sg))], 2)
		if usure > .05:
			for a_, b_ in c4: f([co((a_, -1, b_), 0), co((a_, 1, b_), 0), co((a_, 1, b_), 2), co((a_, -1, b_), 2)], 0, 1.1)
			f([q for a_, b_ in c4 for q in ((co((a_, 1, b_), 0), co((a_, 1, b_), 2)) if a_ * b_ > 0 else (co((a_, 1, b_), 2), co((a_, 1, b_), 0)))], 1, 1.05)
		else: f([G[a_, 1, b_] for a_, b_ in c4], 1, 1.05)
	def tube(s, pts, ray, couche, seg=8, teinte=(1, 1, 1), crasse=0., bouts=True, ech=None, bout=None, facettes=False):
		pts = [V(*p) for p in pts]; ray = ray if hasattr(ray, '__len__') else [ray] * len(pts); e = ech or ECH[couche]
		tr = max(1, round(2 * math.pi * max(ray) / e)) if couche != FER else 1; ox, oy = u(0, 1), u(0, 1); y = 0; C = []
		h = V(0, 1, 0) if abs(nor(pts[-1] - pts[0])[1]) < .9 else V(1, 0, 0)
		for i, p in enumerate(pts):
			d = nor(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]); a = nor(np.cross(h, d)); b = np.cross(d, a)
			if i: y += np.linalg.norm(p - pts[i - 1])
			C.append([(p + (a * math.cos(t) + b * math.sin(t)) * ray[i], a * math.cos(t) + b * math.sin(t), (tr * k / seg + ox, -y / e + oy)) for k, t in ((k, 2 * math.pi * k / seg) for k in range(seg + 1))])
		for i in range(len(pts) - 1):
			for k in range(seg):
				q = [C[i][k], C[i][k + 1], C[i + 1][k + 1], C[i + 1][k]]; s.face([a[0] for a in q], [a[2] for a in q], couche, teinte, crasse, None if facettes else [a[1] for a in q])
		if bouts:
			for i, sg in ((0, -1), (len(pts) - 1, 1)):
				if bouts == 'haut' and i == 0: continue
				q = [a[0] for a in C[i][:-1]]; q = q if sg > 0 else q[::-1]; T = [(.5 + .47 * math.cos(2 * math.pi * k / seg), .5 + .47 * math.sin(2 * math.pi * k / seg)) for k in range(seg)]
				s.face(q, T, couche if bout is None else bout, teinte if bout is None else (1, 1, 1), crasse)
	def tour(s, c, prof, couche, seg=20, teinte=(1, 1, 1), crasse=0., ech=None, lisse=True):
		"""Solide de révolution autour de Y : prof = [(rayon, hauteur)] de l'extérieur, sens montant."""
		c = V(*c); e = ech or ECH[couche]; y = 0; tr = max(1, round(2 * math.pi * max(r for r, _ in prof) / e))
		for i in range(len(prof) - 1):
			(r0, h0), (r1, h1) = prof[i], prof[i + 1]; d = math.hypot(r1 - r0, h1 - h0); nr, nh = (h1 - h0) / max(d, 1e-6), -(r1 - r0) / max(d, 1e-6)
			for k in range(seg):
				t0, t1 = 2 * math.pi * k / seg, 2 * math.pi * (k + 1) / seg; q = []
				for t, r, h in ((t1, r0, h0), (t0, r0, h0), (t0, r1, h1), (t1, r1, h1)): q.append((c + V(math.cos(t) * r, h, math.sin(t) * r), V(math.cos(t) * nr, nh, math.sin(t) * nr)))
				s.face([a[0] for a in q], [(tr * (k + 1) / seg, -y / e), (tr * k / seg, -y / e), (tr * k / seg, -(y + d) / e), (tr * (k + 1) / seg, -(y + d) / e)], couche, teinte, crasse, [a[1] for a in q])
			y += d
	def nappe(s, x0, x1, z0, z1, pas, h, couche, teinte=(1, 1, 1), crasse=0., ech=None, garde=None):
		"""Surface y = h(x, z) (litière, tas) ; les mailles entièrement sous `garde` sont omises."""
		nx, nz = max(1, round((x1 - x0) / pas)), max(1, round((z1 - z0) / pas)); e = ech or ECH[couche]; H = {}
		for i in range(-1, nx + 2):
			for j in range(-1, nz + 2): x, z = x0 + (x1 - x0) * i / nx, z0 + (z1 - z0) * j / nz; H[i, j] = V(x, h(x, z), z)
		N = lambda i, j: nor(np.cross(H[i, j + 1] - H[i, j - 1], H[i + 1, j] - H[i - 1, j]))
		for i in range(nx):
			for j in range(nz):
				q = [(i, j + 1), (i + 1, j + 1), (i + 1, j), (i, j)]; P = [H[a] for a in q]
				if garde is not None and max(p[1] - garde(p[0], p[2]) for p in P) < 0: continue
				s.face(P, [(p[0] / e, p[2] / e) for p in P], couche, teinte, [crasse(p) for p in P] if callable(crasse) else crasse, [N(*a) for a in q])
	def brin(s, p, a, L, teinte=None, tilt=0., larg=.0045, courbe=.1, normale=(0, 1, 0)):
		"""Un brin de paille en relief : ruban plié en toit, 4 triangles."""
		d = V(math.cos(a) * math.cos(tilt), math.sin(tilt), math.sin(a) * math.cos(tilt)); n = nor(V(*normale)); c = nor(np.cross(d, n)) * larg / 2; p = V(*p); g = u(.75, 1.15); teinte = teinte or (g * 1.05, g, g * u(.85, 1))
		m = p + d * L / 2 + n * courbe * L * .25; q = p + d * L; x = u(0, 1); y = u(0, 1)
		for A, B_ in ((p, m), (m, q)):
			s.face([A - c, B_ - c, B_ + c, A + c][::-1], [(x, y), (x, y + .08), (x + .004, y + .08), (x + .004, y)][::-1], PAILLE, teinte, 0, [n] * 4)
	def clou(s, p, n, r=.0045):
		n = nor(V(*n)); a = nor(np.cross(n, V(.3, 1, .2))); b = np.cross(n, a); p = V(*p) + n * .0012
		s.face([p + (a * math.cos(t) + b * math.sin(t)) * r for t in np.arange(5) * 2 * math.pi / 5], [(.3 + .01 * k, .3) for k in range(5)], FER, (.55, .55, .6), 0)

def tole(m, o, ul, vl, nx, ny, W=.90, L=1.6, couche=TOLE, amp=.011, teinte=None, seg=3):
	"""Couverture en feuilles de tôle ondulée : o coin bas gauche, ul sens de la largeur, vl vers le faîte. Vraies ondes, recouvrements, feuilles un peu de travers."""
	ul, vl = nor(ul), nor(vl); n = np.cross(ul, vl); P = 1.8 / 16; on = round(W / P)
	for j in range(ny):
		for i in range(nx):
			if teinte is None: g = u(.78, 1.08); te = (g, g * u(.96, 1), g * u(.92, 1))
			else: te = teinte
			a = u(-.006, .006); du, dv, dz = nor(ul + vl * a), nor(vl - ul * a), .008 + .016 * j + .006 * (i % 2) + u(0, .004); q = V(*o) + ul * (i * (W - P * .7)) + vl * (j * (L - .14) + u(-.02, .02)) + n * dz; x0 = u(0, 1); y0 = u(0, 1); v2 = [0, 1]
			fl = u(-.01, .012)
			def pt(k, t):
				x = k / seg * P; ph = 2 * math.pi * k / seg; return q + du * x + dv * (t * L) + n * (amp * math.sin(ph) + fl * math.sin(t * math.pi)), nor(n - du * amp * 2 * math.pi / P * math.cos(ph))
			for t0, t1 in zip(v2, v2[1:]):
				for k in range(on * seg):
					Q = [pt(k, t0), pt(k + 1, t0), pt(k + 1, t1), pt(k, t1)]; m.face([a[0] for a in Q], [((k + b) / seg / 16 + round(x0 * 16) / 16, -(t * L / 1.8 + y0)) for b, t in ((0, t0), (1, t0), (1, t1), (0, t1))], couche, te, .12 + .3 * (t0 < .1), [a[1] for a in Q])

def tuiles(m, o, ul, vl, larg, haut, teinte=(1, 1, 1), pureau=.325, ep=.03, seg=1.0):
	"""Rangs de tuiles plates en vraie marche : chaque rang est une bande inclinée dont le chant se voit, avec un léger flottement."""
	ul, vl = nor(ul), nor(vl); n = np.cross(ul, vl); nb = math.ceil(haut / pureau); nx = max(1, round(larg / seg)); o = V(*o)
	for j in range(nb):
		y0, y1 = j * pureau, min((j + 1) * pureau + .02, haut); dx = u(0, 1); g = u(.86, 1.08)
		fl = [u(-.007, .007) - .035 * math.sin(math.pi * k / nx) * math.sin(math.pi * j / nb) for k in range(nx + 1)]
		for k in range(nx):
			x0, x1 = larg * k / nx, larg * (k + 1) / nx; f0, f1 = fl[k], fl[k + 1]; v0 = j / 8.; cr = .10 + .5 * max(0, fb(x0 * .5, j * .4, 5)); te = tuple(t * g * u(.95, 1.05) for t in teinte)
			A, B_, C, D = o + ul * x0 + vl * y0 + n * (ep + f0), o + ul * x1 + vl * y0 + n * (ep + f1), o + ul * x1 + vl * y1 + n * (.004 + f1), o + ul * x0 + vl * y1 + n * (.004 + f0)
			T = [(x0 / 2.6 + dx, -v0 + .004), (x1 / 2.6 + dx, -v0 + .004), (x1 / 2.6 + dx, -v0 - .121), (x0 / 2.6 + dx, -v0 - .121)]; m.face([A, B_, C, D], T, TUILE, te, cr)
			m.face([A - n * (ep + .004), B_ - n * (ep + .004), B_, A], [T[0], T[1], (T[1][0], T[1][1] - .012), (T[0][0], T[0][1] - .012)], TUILE, tuple(t * .7 for t in te), .3)

def mur(m, a, b, h0, h1, ep, couche, trous=(), pas=.55, teinte=(1, 1, 1), pignon=None, crasse=None, bosses=.012, retour=PIERRE, dos=True):
	"""Mur de a à b (x, z), face extérieure à droite de la marche a->b… normale = (dz, -dx). Trous (s0, s1, y0, y1). pignon(s) = hauteur du haut."""
	a, b = V(a[0], 0, a[1]), V(b[0], 0, b[1]); L = np.linalg.norm(b - a); d = (b - a) / L; n = V(-d[2], 0, d[0]); e = ECH[couche]; ox = u(0, 1)
	S = sorted(set([0, L] + [t for h in trous for t in h[:2]])); S = [x for p, q in zip(S, S[1:]) for x in np.linspace(p, q, max(1, round((q - p) / pas)) + 1)[:-1]] + [L]
	haut = max(h1, max((pignon(x) for x in S), default=h1)) if pignon else h1
	Y = sorted(set([h0, haut, h1] + [t for h in trous for t in h[2:]])); Y = [x for p, q in zip(Y, Y[1:]) for x in np.linspace(p, q, max(1, round((q - p) / pas)) + 1)[:-1]] + [haut]
	cr = crasse or (lambda p: .75 * max(0, 1 - (p[1] - h0) / .7) ** 1.5)
	def P(x, y, f): return a + d * x + V(0, y, 0) + n * (f * ep / 2 + (bosses * fb((a[0] + d[0] * x) * 1.3 + a[2], y * 1.3 + (a[2] + d[2] * x), 3) if 0 < x < L else 0) * (1 if f > 0 else .5))
	for i in range(len(S) - 1):
		for j in range(len(Y) - 1):
			x0, x1, y0, y1 = S[i], S[i + 1], Y[j], Y[j + 1]
			if any(x0 >= h[0] - 1e-6 and x1 <= h[1] + 1e-6 and y0 >= h[2] - 1e-6 and y1 <= h[3] + 1e-6 for h in trous): continue
			ya0, ya1, yb0, yb1 = y0, y1, y0, y1
			if pignon:
				t0, t1 = pignon(x0), pignon(x1)
				if y0 >= max(t0, t1): continue
				ya0, ya1, yb0, yb1 = min(y0, t0), min(y1, t0), min(y0, t1), min(y1, t1)
			for f in ((1, -1) if dos else (1,)):
				q = [(x0, ya0), (x1, yb0), (x1, yb1), (x0, ya1)]; q = q if f > 0 else q[::-1]; pts = [P(x, y, f) for x, y in q]
				m.face(pts, [((x * f) / e + ox, -y / e) for x, y in q], couche, teinte, [cr(p) for p in pts], [n * f] * 4)
	for h in trous:   # tableaux
		x0, x1, y0, y1 = h; q = lambda x, y, f: a + d * x + V(0, y, 0) + n * f * ep / 2
		for A, B_, nn in (((x0, y0), (x0, y1), d), ((x1, y1), (x1, y0), -d), ((x0, y1), (x1, y1), V(0, -1, 0)), ((x1, y0), (x0, y0), V(0, 1, 0))):
			l = math.hypot(B_[0] - A[0], B_[1] - A[1]); m.face([q(*A, -1), q(*A, 1), q(*B_, 1), q(*B_, -1)], [(0, 0), (ep / e, 0), (ep / e, l / e), (0, l / e)], retour, teinte, .15, [nn] * 4)

def dans(L, g=1.): return lambda p: 0
def crasse_bois(bas, h=.5, f=.8): return lambda p: max(0., min(1., f * (1 - (p[1] - bas) / h))) if p[1] < bas + h else 0.

# ------------------------------------------------------------------ le poulailler
SOLP = .70; EAVE = 2.66; FAITE = 3.78
def pente(z): return FAITE - (FAITE - EAVE) * abs(z) / 2.03
def poulailler():
	m = M('poulailler'); d = M('poulailler_detail'); L = M('litiere')
	# Piles de pierres sèches
	for x in (-2.85, -.95, .95, 2.85):
		for z in (-1.85, 0, 1.85):
			y = -.12
			while y < .54:
				h = min(u(.11, .19), .555 - y); h = .555 - y if .555 - y - h < .07 else h
				if u(0, 1) < .45: w = u(.13, .2); m.pierre((x - .17 + w / 2, y + h / 2, z + u(-.01, .01)), (w, h, u(.28, .33)), teinte=(.62, .60, .56), crasse=.35, B=rot((0, 1, 0), u(-.08, .08))); m.pierre((x + .17 - (.34 - w) / 2, y + h / 2, z + u(-.01, .01)), (.335 - w, h, u(.28, .33)), teinte=(.72, .69, .64), crasse=.35, B=rot((0, 1, 0), u(-.08, .08)))
				else: m.pierre((x + u(-.01, .01), y + h / 2, z + u(-.01, .01)), (u(.31, .36), h, u(.29, .34)), teinte=(.68, .65, .60), crasse=.35, B=rot((0, 1, 0), u(-.1, .1)))
				y += h
			boite_col('pile', (x, .2, z), (.33, .72, .33))
	# Sablières et solives (bas à 0,555)
	for z in (-1.97, 0, 1.97): m.planche((-3.06, .615, z), (3.06, .615, z), (0, 0, 1 if z > 0 else -1), .115, .11, SOMBRE, crasse=.25, arrond=.01, bh=.01)
	for k in range(13):
		x = -3.0 + .5 * k; m.planche((x, .618, -1.92), (x, .618, 1.92), (1, 0, 0), .11, .065, SOMBRE, (.8, .78, .75), .2, arrond=.008)
	for x in (-3.03, 3.03): m.planche((x, .615, -2.02), (x, .615, 2.02), (1 if x > 0 else -1, 0, 0), .115, .08, SOMBRE, crasse=.25, arrond=.01)
	# Plancher : lames en long, joints décalés
	z = -1.985
	while z < 1.97:
		w = min(u(.135, .175), 1.99 - z); j = u(-1.6, 1.6)
		for a, b in ((-3.0, j - .0015), (j + .0015, 3.0)): m.planche((a, SOLP - .0135 + u(-.0015, .0015), z + w / 2), (b, SOLP - .0135, z + w / 2), (0, 1, 0), w - u(.003, .007), .025, GRIS, crasse=lambda p: .30 + .25 * fb(p[0] * 2, p[2] * 2, 8), seg=.5, bh=.0015)
		for x in np.arange(-3.0, 3.01, .5):
			for q in (.25, .75): d.clou((x + u(-.012, .012), SOLP, z + w * q), (0, 1, 0))
		z += w
	boite_col('plancher', (0, SOLP - .07, 0), (6.1, .14, 4.1))
	# Ossature
	P0 = .67
	def poteau(x, z, h=EAVE - .05): m.planche((x, P0, z), (x, h, z), (1 if x > 0 else -1, 0, 0), .085, .085, SOMBRE, arrond=.008, bh=.006)
	for x in (-2.945, -1.5, -.88, .06, .66, 1.40, 2.35, 2.945): poteau(x, 1.945)
	for x in (-2.945, -1.8, -.6, .6, 1.8, 2.945): poteau(x, -1.945)
	for x in (-2.945, 2.945):
		for z in (-.7, .16 if x > 0 else .0, .94 if x > 0 else .8): poteau(x, z, pente(z) - .1)
	for z in (-1.945, 1.945): m.planche((-3.2, EAVE - .02, z), (3.2, EAVE - .02, z), (0, 0, 1), .10, .10, SOMBRE, arrond=.01)   # sablières hautes
	for y in (1.36,):
		m.planche((-2.9, y, -1.955), (2.9, y, -1.955), (0, 0, 1), .07, .045, SOMBRE)
		for x in (-2.955, 2.955): m.planche((x, y, -1.9), (x, y, 1.9), (1, 0, 0), .07, .045, SOMBRE)
	for a, b in ((-2.9, -1.5), (-.88, .06), (.66, 1.40), (2.35, 2.9)): m.planche((a, 1.50, 1.955), (b, 1.50, 1.955), (0, 0, 1), .07, .045, SOMBRE)
	for x in (-1.2, 1.2): m.planche((x, EAVE - .02, -1.98), (x, EAVE - .02, 1.98), (0, 1, 0), .09, .11, SOMBRE, arrond=.012, bh=.02); m.planche((x, EAVE, 0), (x, FAITE - .16, 0), (1, 0, 0), .08, .08, SOMBRE)   # entraits et poinçons
	m.planche((-3.32, FAITE - .12, 0), (3.32, FAITE - .12, 0), (0, 0, 1), .13, .07, SOMBRE, arrond=.01)
	for k in range(10):
		x = -3.24 + .72 * k
		for s in (-1, 1): m.planche((x, pente(2.36) - .075, s * 2.36), (x, FAITE - .075, 0), (0, 0, s), .055, .085, SOMBRE, crasse=.1)
	for s in (-1, 1):
		for z in (.18, .85, 1.5, 2.2): m.planche((-3.36, pente(z) - .012, s * z), (3.36, pente(z) - .012, s * z), (0, 1, s * .55), .06, .034, SOMBRE, bh=.006)
	# Bardage : planches verticales, joints ouverts, quelques couvre-joints
	def bardage(o, dx, n, L, trous, haut, bas=.56):
		o, dx, n = V(*o), V(*dx), V(*n); x = 0.
		while x < L - .02:
			w = min(u(.13, .19), L - x); w = L - x if L - x - w < .06 else w; j = u(.002, .006); c = x + w / 2; g = u(.72, 1.1); te = (g, g * u(.97, 1.0), g * u(.92, 1.0)); T = [h for h in trous if h[0] < c < h[1]]
			mo = lambda t: o + dx * t; hg, hd = haut(mo(x)), haut(mo(x + w)); hm = (hg + hd) / 2; b0 = bas + u(-.03, .012); tranches = []
			y = b0
			for h in sorted(T, key=lambda t: t[2]): tranches.append((y, h[2], 0)); y = h[3]
			tranches.append((y, hm, 1)); la = int(R.integers(12)); z = u(-.0025, .0035); inc = u(-.004, .004)
			for y0, y1, fin in tranches:
				if y1 - y0 < .04: continue
				B = base((0, 1, 0), n); sg = 1 if np.dot(B[:, 0], dx) > 0 else -1; cp = ((hg - hm, hd - hm) if sg > 0 else (hd - hm, hg - hm)) if fin else (0, 0)
				m.planche(o + dx * c + V(0, y0, 0) + n * z, o + dx * (c + inc * (y1 - y0)) + V(0, y1, 0) + n * z, n, w - j, .020, BRUN, te, crasse_bois(.56, .55, .85), seg=.45, bh=.004, lame=la, coupe=cp)
				for r in (.62, 1.36 if abs(n[0]) + (n[2] < 0) else 1.50, EAVE - .03):
					if y0 < r < y1:
						for q in (-.3, .3): d.clou(o + dx * (c + q * w) + V(0, r + u(-.008, .008), 0) + n * (z + .0102), n)
			if u(0, 1) < .34 and not any(h[0] - .06 < x + w < h[1] + .06 for h in trous) and x + w < L - .05:
				m.planche(o + dx * (x + w) + V(0, b0 + .02, 0) + n * .0165, o + dx * (x + w) + V(0, min(hg, hd) - .02 if abs(n[0]) < .5 else hd - .03, 0) + n * .0165, n, .042, .014, BRUN, tuple(t * .9 for t in te), crasse_bois(.56, .5), seg=.6)
			x += w
	TR = (-1.43, -.95, SOLP, SOLP + .60); PO = (1.45, 2.31, SOLP, SOLP + 1.80); FS = (.12, .60, 1.72, 2.20); FE = (.20, .90, 1.62, 2.20)
	bardage((-3.055, 0, 2.0), (1, 0, 0), (0, 0, 1), 6.11, [(t[0] + 3.055, t[1] + 3.055, t[2] if t is not PO else .5, t[3]) for t in (TR, PO, FS)], lambda p: EAVE + .02)
	bardage((3.055, 0, -2.0), (-1, 0, 0), (0, 0, -1), 6.11, [], lambda p: EAVE + .02)
	bardage((3.0 + .01, 0, 1.99), (0, 0, -1), (1, 0, 0), 3.98, [(1.99 - FE[1], 1.99 - FE[0], FE[2], FE[3])], lambda p: pente(p[2]) - .02)
	bardage((-3.01, 0, -1.99), (0, 0, 1), (-1, 0, 0), 3.98, [], lambda p: pente(p[2]) - .02)
	for x, z in ((-3.06, 2.012), (3.06, 2.012), (-3.06, -2.012), (3.06, -2.012)):   # planches d'angle
		sx, sz = (1 if x > 0 else -1), (1 if z > 0 else -1); m.planche((x + sx * -.04, .55, z + sz * .012), (x - sx * .04, EAVE - .0, z + sz * .012), (0, 0, sz), .115, .02, BRUN, None, crasse_bois(.56)); m.planche((x + sx * -.025, .55, z - sz * .05), (x - sx * .025, EAVE, z - sz * .05), (sx, 0, 0), .115, .02, BRUN, None, crasse_bois(.56))
	# murs (collision) : panneaux entre les ouvertures
	def pan(x0, x1, y0, y1): boite_col('mur', ((x0 + x1) / 2, (y0 + y1) / 2, 1.985), (x1 - x0, y1 - y0, .10))
	pan(-3.06, TR[0], .6, 2.7); pan(TR[1], PO[0], .6, 2.7); pan(PO[1], 3.06, .6, 2.7); pan(TR[0], TR[1], TR[3], 2.7); pan(PO[0], PO[1], PO[3], 2.7)
	boite_col('mur', (0, 1.65, -1.985), (6.12, 2.1, .10)); boite_col('mur', (-2.985, 1.9, 0), (.10, 2.7, 4.0)); boite_col('mur', (2.985, 1.9, 0), (.10, 2.7, 4.0))
	for s in (-1, 1): a = math.atan2(FAITE - EAVE, 2.03); boite_col('toit', (0, (pente(1.2)), s * 1.2), (6.9, .08, 2.85), rot((1, 0, 0), s * a))
	# Toit : tôle ondulée usée, faîtière
	for s in (-1, 1):
		bas = V(-3.40 * -s * -1, 0, 0); o = V(-3.42 if s > 0 else 3.42, pente(2.44) + .012, s * 2.44); v = V(0, FAITE - pente(2.44), -s * 2.44); tole(m, o, (s, 0, 0), v, 8, 2, .90, 1.44)
	for k in range(4):
		x0, x1 = -3.44 + 1.72 * k, -3.44 + 1.72 * (k + 1) + .06
		for s in (-1, 1): h = lambda z: FAITE + .062 - abs(z) * .50; q = [(x0, h(0), 0), (x1, h(0), 0), (x1, h(.17), s * .17), (x0, h(.17), s * .17)]; q = q if s < 0 else q[::-1]; m.face(q, [(p[0] / 1.8, p[2] * .5 + .03) for p in q], ROUILLE, (.55, .52, .5), .4)
	# planches de rive des pignons
	for sx in (-1, 1):
		for s in (-1, 1): m.planche((sx * 3.40, pente(2.42) - .045, s * 2.42), (sx * 3.40, FAITE - .045, 0), (sx, 0, 0), .15, .02, BRUN, (.8, .78, .74), .15, seg=.5)
		
	# Fenêtres : dormants, petits bois, vitres sales (matière à part), appuis
	V_ = M('vitres_poulailler', False)
	def fenetre(c, dx, n, w, h, nx, ny):
		c, dx, n = V(*c), V(*dx), V(*n); y = V(0, 1, 0); tb = (.82, .80, .74)
		for s in (-1, 1):
			m.planche(c + dx * s * (w / 2 + .02) - y * (h / 2 + .05) + n * .012, c + dx * s * (w / 2 + .02) + y * (h / 2 + .05) + n * .012, n, .06, .05, GRIS, tb); m.planche(c - dx * (w / 2 + .06) + y * s * (h / 2 + .02) + n * .013, c + dx * (w / 2 + .06) + y * s * (h / 2 + .02) + n * .013, n, .06, .05, GRIS, tb)
		m.planche(c - dx * (w / 2 + .09) - y * (h / 2 + .055) + n * .04, c + dx * (w / 2 + .09) - y * (h / 2 + .055) + n * .04, (n * .25 + y), .10, .022, GRIS, tb, .2)
		for k in range(1, nx): m.planche(c + dx * (k / nx - .5) * w - y * h / 2, c + dx * (k / nx - .5) * w + y * h / 2, n, .022, .026, GRIS, tb)
		for k in range(1, ny): m.planche(c - dx * w / 2 + y * (k / ny - .5) * h, c + dx * w / 2 + y * (k / ny - .5) * h, n, .022, .024, GRIS, tb)
		q = [(-1, -1), (1, -1), (1, 1), (-1, 1)]; V_.face([c + dx * a * w / 2 + y * b * h / 2 for a, b in q], [(.5 + a * .5, .5 - b * .5) for a, b in q], 0, normales=[n] * 4)
	fenetre((.36, 1.96, 2.0), (1, 0, 0), (0, 0, 1), .48, .48, 2, 2); fenetre((3.0, 1.91, .55), (0, 0, -1), (1, 0, 0), .70, .58, 2, 2)
	# Encadrement de la porte et de la trappe
	for x in (PO[0] - .035, PO[1] + .035): m.planche((x, SOLP - .12, 2.022), (x, PO[3] + .05, 2.022), (0, 0, 1), .08, .026, BRUN, (.85, .82, .78), crasse_bois(.6))
	m.planche((PO[0] - .09, PO[3] + .05, 2.026), (PO[1] + .09, PO[3] + .05, 2.026), (0, 0, 1), .10, .026, BRUN, (.85, .82, .78)); m.planche((PO[0] - .02, SOLP - .02, 2.02), (PO[1] + .02, SOLP - .02, 2.02), (0, 1, 0), .12, .035, GRIS, None, .4)
	for x in (TR[0] - .025, TR[1] + .025):
		m.planche((x, SOLP - .03, 2.035), (x, SOLP + 1.24, 2.035), (0, 0, 1), .045, .045, BRUN, (.8, .77, .72), crasse_bois(.6, .3)); 
		xs = x + (-.012 if x < -1.1 else .012); m.planche((xs, SOLP - .03, 2.064), (xs, SOLP + 1.24, 2.064), (0, 0, 1), .068, .014, BRUN, (.86, .82, .76), crasse_bois(.6, .3))
	m.planche((TR[0] - .06, SOLP + 1.26, 2.045), (TR[1] + .06, SOLP + 1.26, 2.045), (0, 0, 1), .06, .06, BRUN, (.8, .77, .72)); m.planche((TR[0], SOLP - .01, 2.03), (TR[1], SOLP - .01, 2.03), (0, 1, 0), .09, .025, GRIS, None, .5)
	m.tube([(-1.19, SOLP + 1.30, 2.06), (-1.19, SOLP + 1.30, 2.12)], .012, FER, 6); m.tour((-1.19, SOLP + 1.27, 2.095), [(.0, -.012), (.03, -.012), (.022, 0), (.03, .012), (0, .012)], FER, 10)
	# Trappe à guillotine (objet mobile, origine au bas du panneau)
	t = M('trappe'); 
	for k in range(3): w = .47 / 3; t.planche((-.235 + w * (k + .5), 0, 0), (-.235 + w * (k + .5), .60, 0), (0, 0, 1), w - .003, .018, GRIS, crasse=.3, seg=.3)
	for y in (.12, .48): t.planche((-.225, y, .016), (.225, y, .016), (0, 0, 1), .05, .014, GRIS, seg=.3)
	t.tube([(0, .50, .024), (0, .53, .03), (0, .56, .024)], .006, FER, 5); t.tube([(0, .56, .02), (0, 1.27, .055)], .004, JUTE, 4, (.7, .65, .55)); PTS['trappe_pos'] = [-1.19, SOLP + .004, 2.032]
	# Rampe à tasseaux
	r0, r1 = V(-1.19, SOLP - .02, 2.09), V(-1.19, -.02, 3.50); rn = nor(np.cross(V(1, 0, 0), r1 - r0)); rn = rn if rn[1] > 0 else -rn
	for x in (-.10, .10): m.planche(r0 + V(x, 0, 0), r1 + V(x, 0, 0), rn, .195, .026, GRIS, crasse=lambda p: .25 + .5 * max(0, 1 - p[1] / .4), seg=.35)
	for k in range(9): p = r0 + (r1 - r0) * (.08 + .105 * k) + rn * .021; m.planche(p - V(.18, 0, 0), p + V(.18 + u(-.01, .01), u(-.004, .004), 0), rn, .032, .018, BRUN, crasse=.35, seg=0)
	for x in (-.13, .13): m.planche(r0 + (r1 - r0) * .05 + V(x, -.035, 0), r0 + (r1 - r0) * .9 + V(x, -.035, 0), (1, 0, 0), .045, .035, SOMBRE, crasse=.4)
	L_ = np.linalg.norm(r1 - r0); boite_col('rampe', (r0 + r1) / 2 - rn * .02 + (r1 - r0) / L_ * .06, (.40, .07, L_ + .16), np.stack([V(1, 0, 0), rn, (r1 - r0) / L_ * 1.0], 1))
	# Marches de la porte
	for k, (y, z) in enumerate(((.47, 2.24), (.235, 2.50))):
		for q in (-.075, .075): m.planche((1.40, y, z + q), (2.36, y, z + q), (0, 1, 0), .145, .035, GRIS, crasse=.35)
		boite_col('marche', (1.88, y - .06, z), (.96, .16, .30))
	for x in (1.46, 2.30): m.planche((x, .60, 2.10), (x, -.05, 2.72), (1 if x > 2 else -1, 0, 0), .20, .035, SOMBRE, crasse=.5)
	# Porte (objet mobile, charnière à droite : origine sur l'axe)
	p = M('porte'); w0 = -.845; n_ = 6; w = .835 / n_
	for k in range(n_): p.planche((w0 + w * (k + .5), .015, 0), (w0 + w * (k + .5), 1.785 + u(-.004, .004), 0), (0, 0, 1), w - u(.002, .005), .022, BLEU if False else GRIS, (.95, .93, .9), lambda q: .7 * max(0, 1 - q[1] / .5), seg=.45, bh=.003)
	for y in (.28, 1.50): p.planche((w0 + .02, y, -.022), (-.03, y, -.022), (0, 0, -1), .11, .022, GRIS)
	p.planche((-.08, .34, -.023), (w0 + .07, 1.44, -.023), (0, 0, -1), .10, .02, GRIS)
	for y in (.28, 1.50):
		p.planche((-.55, y, .0135), (.012, y, .0135), (0, 0, 1), .042, .005, FER, (.8, .75, .75), arrond=.001, seg=0); p.tube([(.012, y - .035, .012), (.012, y + .035, .012)], .010, FER, 6)
		for x in (-.5, -.35, -.18): p.clou((x, y, .016), (0, 0, 1), .009)
	p.planche((-.80, .93, .022), (-.62, .93, .022), (0, 0, 1), .045, .018, SOMBRE, seg=0); p.tube([(-.70, .80, .012), (-.70, .82, .045), (-.70, .98 - .1, .045), (-.70, .90, .012)], .007, FER, 6); PTS['porte_pos'] = [PO[1] - .005, SOLP + .004, 2.012]
	# Pondoirs : quatre caisses au mur nord
	N0, NW, NY = -2.72, .52, SOLP + .22
	for k in range(5): x = N0 + NW * k; m.planche((x, NY - .0, -1.70), (x, NY + .46, -1.70), (1, 0, 0), .46, .018, GRIS, coupe=(.10, -.10), seg=.25); boite_col('cloison', (x, NY + .22, -1.70), (.02, .48, .46))
	for z in (-1.86, -1.70, -1.545): m.planche((N0, NY - .01, z), (N0 + 4 * NW, NY - .01, z), (0, 1, 0), .152, .018, GRIS, seg=.5)
	m.planche((N0, NY + .035, -1.468), (N0 + 4 * NW, NY + .035, -1.468), (0, 0, 1), .11, .018, BRUN, seg=.5); m.planche((N0, NY + .24, -1.915), (N0 + 4 * NW, NY + .24, -1.915), (0, 0, 1), .5, .014, SOMBRE, seg=.5)
	for z, y in ((-1.80, .515), (-1.60, .425)): m.planche((N0 - .03, NY + y, z), (N0 + 4 * NW + .03, NY + y, z), (0, 1, .45), .21, .018, BRUN, seg=.5)
	boite_col('nids', (N0 + 2 * NW, NY - .02, -1.69), (4 * NW, .04, .50)); boite_col('nids', (N0 + 2 * NW, NY + .035, -1.468), (4 * NW, .10, .02)); boite_col('nids', (N0 + 2 * NW, NY + .50, -1.69), (4 * NW + .06, .05, .50), rot((1, 0, 0), .42))
	m.planche((N0, NY - .03, -1.375), (N0 + 4 * NW, NY - .03, -1.375), (0, 1, 0), .16, .022, GRIS, crasse=.3, seg=.5); boite_col('nids', (N0 + 2 * NW, NY - .03, -1.375), (4 * NW, .024, .17))
	a0, a1 = V(0, NY - .035, -1.30), V(0, SOLP, -.93); nn = nor(V(0, a1[2] - a0[2], a0[1] - a1[1]))
	for k in range(4): x = N0 + NW * (k + .5); m.planche(a0 + V(x, 0, 0), a1 + V(x, 0, 0), nn, .20, .018, GRIS, crasse=.35, seg=.2); [m.planche(a0 + (a1 - a0) * t + V(x - .09, 0, 0) + nn * .014, a0 + (a1 - a0) * t + V(x + .09, 0, 0) + nn * .014, nn, .022, .012, BRUN, seg=0) for t in (.25, .55, .85)]
	e = np.linalg.norm(a1 - a0); boite_col('rampe_nid', (a0 + a1) / 2 + V(N0 + 2 * NW, 0, 0) - nn * .012, (4 * NW, .03, e + .03), np.stack([V(1, 0, 0), nn, (a1 - a0) / e], 1))
	for k in range(4): m.planche((N0 + NW * k + (.02 if k else -.0), SOLP + .09, -1.31), (N0 + NW * k + (.02 if k else 0), SOLP + .19, -1.31), (0, 0, 1), .05, .03, SOMBRE, seg=0)
	for k in range(4):
		cx, cz = N0 + NW * (k + .5), -1.70; f = lambda x, z: NY + .012 + .085 * min(1, (math.hypot((x - cx) / .24, (z - cz) / .21)) ** 2) + .018 * fb(x * 14, z * 14, k) - (.09 if max(abs(x - cx) / .255, abs(z - cz) / .235) > 1 else 0)
		L.nappe(cx - .25, cx + .25, cz - .225, cz + .225, .075, f, PAILLE, (1.04, 1, .92), .05, ech=.8)
		for _ in range(42 if not VITE else 12): x, z = cx + u(-.23, .23), cz + u(-.2, .22); L.brin((x, f(x, z) + .004, z), math.atan2(z - cz, x - cx) + 1.57 + u(-.7, .7), u(.07, .2), tilt=u(-.05, .25))
		PTS['nid_%d' % (k + 1)] = [cx, NY + .03, cz]
	# Perchoir : échelle inclinée, quatre barres rondes
	B4 = [(SOLP + .42, -.55), (SOLP + .80, -.95), (SOLP + 1.17, -1.35), (SOLP + 1.52, -1.74)]; PTS['perchoir'] = []
	for x in (-.36, 2.72): a, b = V(x, SOLP, -.10), V(x, SOLP + 1.62, -1.86); m.planche(a, b, (1, 0, 0), .075, .04, SOMBRE, bh=.004)
	for i, (y, z) in enumerate(B4):
		q = [(-.46 + 3.28 * t, y + .012 * math.sin(3 * t + i), z + .010 * math.sin(5 * t + i * 2)) for t in np.linspace(0, 1, 7)]; m.tube(q, [.024 + u(-.0015, .0025) for _ in q], GRIS, 8, (1.0, .95, .86), .12, ech=.5, bout=BOUT)
		boite_col('perchoir', (1.18, y - .003, z), (3.28, .044, .046)); PTS['perchoir'] += [[x, y + .025, z] for x in (.1, .75, 1.4, 2.05)]
	# Mangeoire suspendue
	f = V(-.25, SOLP + .13, .62); G = (.95, .95, .95)
	m.tour(f, [(.0, 0), (.185, .0), (.20, .012), (.205, .055), (.198, .057), (.192, .018), (.10, .02)], TOLE, 18, G, .2, ech=1.2); m.tour(f, [(.118, .035), (.118, .36), (.125, .365), (.118, .372), (.0, .43)], ROUILLE, 16, (.75, .75, .75), .15, ech=1.2)
	L.nappe(f[0] - .2, f[0] + .2, f[2] - .2, f[2] + .2, .08, lambda x, z: f[1] + (.040 + .006 * fb(x * 30, z * 30) if math.hypot(x - f[0], z - f[2]) < .19 else -.02), PAILLE, (.9, .68, .38), .1, ech=.25, garde=lambda x, z: f[1] + .0)
	m.tube([f + V(0, .42, 0), V(-.25, EAVE - .06, .62)], .005, JUTE, 4, (.6, .55, .45)); m.planche((-1.2, EAVE - .02, .62), (1.2, EAVE - .02, .62), (0, 1, 0), .06, .05, SOMBRE); boite_col('mangeoire', f + V(0, .2, 0), (.27, .42, .27))
	# Litière : nappe bosselée qui plonge sous le plancher là où il est nu, et brins en relief
	def lit(x, z):
		e = max(min((3 - abs(x)) / .25, 1), 0) ; h = -.012 + .050 * (fb(x * 1.3 + 3, z * 1.3, 11) + .35) + .012 * fb(x * 9, z * 9, 14) + .035 * math.exp(-((2 - abs(z)) / .28) ** 2) + .03 * math.exp(-((3 - abs(x)) / .3) ** 2)
		h -= .05 * math.exp(-(((x - 1.88) / .5) ** 2 + ((z - 1.6) / .5) ** 2)) + .035 * math.exp(-(((x + 1.19) / .3) ** 2 + ((z - 1.6) / .5) ** 2))
		return SOLP + max(min(h, .075), -.006)
	L.nappe(-2.97, 2.97, -1.97, 1.97, .16 if not VITE else .3, lit, PAILLE, (.92, .88, .82), lambda p: .22 + .3 * max(0, fb(p[0] * 1.7, p[2] * 1.7, 21)), garde=lambda x, z: SOLP - .001)
	for _ in range(1050 if not VITE else 150):
		x, z = u(-2.95, 2.95), u(-1.95, 1.95); h = max(lit(x, z), SOLP) + u(.002, .012); L.brin((x, h, z), u(0, 6.28), u(.05, .22), tilt=u(-.04, .10) + (u(0, .5) if u(0, 1) < .08 else 0))
	for _ in range(160 if not VITE else 20): t = u(0, 1); q = r0 + (r1 - r0) * t; L.brin(q + V(u(-.18, .18), .012, 0) + rn * .014, u(0, 6.28), u(.05, .14), normale=rn, tilt=0 if u(0, 1) < .7 else -.45)
	# Toile d'araignée, corde, vieille lanterne au clou : la vie
	d.tube([(-2.6, 2.1, 1.92), (-2.55, 1.75, 1.93), (-2.45, 1.68, 1.93), (-2.36, 1.76, 1.93), (-2.33, 2.1, 1.92), (-2.42, 2.16, 1.93), (-2.52, 2.16, 1.93), (-2.6, 2.1, 1.92)], .011, JUTE, 6, (.8, .72, .55)); PTS['lanterne_poulailler'] = [1.2, EAVE - .1, .3]
	PTS['graine'] = [.35, 0, -.75]

# ------------------------------------------------------------------ outils communs
def botte(m, c, ang=0., t=(.92, .36, .46), tilt=0., vu=('x', 'X', 'Y', 'z', 'Z')):
	"""Botte de foin rectangulaire : flancs bombés, deux ficelles, brins qui dépassent."""
	B = rot((0, 1, 0), ang) @ rot((1, 0, 0), tilt); c = V(*c); h = V(*t) / 2; g = u(.85, 1.12); te = (g * 1.08, g, g * .82); s = int(R.integers(99))
	coul = [(k, sg) for k, q in enumerate('xyz') for sg, l in ((-1, q), (1, q.upper())) if l in vu]
	for ax in range(3):
		a, b = [(2, 1), (0, 2), (0, 1)][ax]; na, nb = max(2, round(t[a] / .31)), max(1, round(t[b] / .3))
		for sg in (-1, 1):
			if (ax, sg) not in coul: continue
			def P(i, j):
				q = np.zeros(3); q[a], q[b] = (2 * i / na - 1), (2 * j / nb - 1); q[ax] = sg; d = np.zeros(3); d[ax] = sg * (.014 * (1 - q[a] ** 4) * (1 - q[b] ** 4) + .010 * fb(q[0] * 3 + s, q[1] * 3 + q[2] * 4, s)); r = 1 - .03 * (abs(q[a]) > .99) * (abs(q[b]) > .99); return c + B @ (q * h * r + d), ((q[a] * h[a]) / .9 + s * .37, (q[b] * h[b]) / .9 + s * .11)
			for i in range(na):
				for j in range(nb):
					Q = [P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)]; m.face([p[0] for p in Q], [p[1] for p in Q], FOIN if ax != 0 else PAILLE, te, .1)
	for x in (-.22, .22) if len(coul) > 1 or 'Y' in vu else (): e = [(x * t[0] / .92, sy * (h[1] + .008), sz * (h[2] + .008)) for sy, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))]; m.tube([c + B @ V(*p) for p in e], .005, JUTE, 3, (.95, .5, .25), bouts=False)
	for _ in range(2 * len(coul) if not VITE else 1):
		n = V(u(-1, 1), u(-.3, 1), u(-1, 1)); k, sg = coul[int(R.integers(len(coul)))]; q = V(u(-1, 1), u(-1, 1), u(-1, 1)) * h; q[k] = sg * h[k]; nn = np.zeros(3); nn[k] = sg; m.brin(c + B @ q, u(0, 6.28), u(.06, .16), tilt=u(-.3, .6), normale=B @ nn)
def simple(m, a, b, face, larg, ep, couche, teinte, crasse, coupe=(0, 0), lame=None):
	"""Planche allégée (4 pans, sans chanfrein) pour les grandes façades."""
	a, b = V(*a), V(*b); L = np.linalg.norm(b - a); B = base(b - a, face); q = LAMES[couche]; x0, x1 = q[int(R.integers(len(q))) if lame is None else lame % len(q)]; x0, x1 = x0 / 1024, x1 / 1024; e = ECH[couche]; dv = u(0, 1); n = max(1, round(L / 1.3)); w = larg / 2
	for (xa, za, ua), (xb, zb, ub), t, nk in (((-w, ep / 2, x0), (w, ep / 2, x1), 1, n), ((w, ep / 2, x1), (w, -ep / 2, x1 - .01), .7, 1), ((w, -ep / 2, x1), (-w, -ep / 2, x0), .9, 1), ((-w, -ep / 2, x0 + .01), (-w, ep / 2, x0), .7, 1)):
		for i in range(nk):
			y0, y1 = L * i / nk, L * (i + 1) / nk; k0, k1 = (coupe if i == nk - 1 else (0, 0))
			ca = lambda x: k0 * (1 - (x + w) / (2 * w)) + k1 * (x + w) / (2 * w); P = [a + B @ V(xa, y0, za), a + B @ V(xb, y0, zb), a + B @ V(xb, y1 + ca(xb), zb), a + B @ V(xa, y1 + ca(xa), za)]
			m.face(P, [(ua, 1 - (y0 / e + dv)), (ub, 1 - (y0 / e + dv)), (ub, 1 - (y1 / e + dv)), (ua, 1 - (y1 / e + dv))], couche, tuple(v * t for v in teinte), [crasse(p) for p in P])

def baie(m, vit, c, dx, n, w, h, volets=(1.0, 1.0), ep=.5, nx=2, ny=3, linteau=True):
	"""Fenêtre de maison : bâti, petits bois, vitre en retrait, appui de pierre, linteau de chêne, volets bleus."""
	c, dx, n = V(*c), V(*dx), V(*n); y = V(0, 1, 0); r = c + n * (ep / 2 - .20); tb = (1.25, 1.22, 1.15)
	for s in (-1, 1): m.planche(r + dx * s * (w / 2 - .03) - y * h / 2, r + dx * s * (w / 2 - .03) + y * h / 2, n, .07, .06, GRIS, tb, .1); m.planche(r - dx * w / 2 + y * s * (h / 2 - .03), r + dx * w / 2 + y * s * (h / 2 - .03), n, .07, .06, GRIS, tb, .1)
	m.planche(r - y * h / 2 + n * .008, r + y * h / 2 + n * .008, n, .075, .06, GRIS, tb, .1)
	for k in range(1, ny): m.planche(r - dx * w / 2 + y * (k / ny - .5) * h, r + dx * w / 2 + y * (k / ny - .5) * h, n, .025, .035, GRIS, tb, .05, seg=0)
	q = [(-1, -1), (1, -1), (1, 1), (-1, 1)]; vit.face([r - n * .012 + dx * a * w / 2 + y * b * h / 2 for a, b in q], [(.5 + a * .5, .5 - b * .5) for a, b in q], round(u(0, 9)), normales=[n] * 4)
	m.pierre(c + n * (ep / 2 - .06) - y * (h / 2 + .06), (w + .30, .12, .34) if abs(n[2]) > .5 else (.34, .12, w + .30), PIERRE, teinte=(1.0, .97, .9), crasse=.2, usure=.02)
	if linteau: m.planche(c + n * (ep / 2 - .055) + y * (h / 2 + .10) - dx * (w / 2 + .20), c + n * (ep / 2 - .055) + y * (h / 2 + .10) + dx * (w / 2 + .20), n, .22, .16, SOMBRE, (1.1, 1.02, .95), .1, arrond=.015, bh=.01)
	for s, o in zip((-1, 1), volets):
		if o is None: continue
		p = c + dx * s * (w / 2 + .01) + n * (ep / 2 + .035); a = (1 - o) * 1.5; d = dx * s * math.cos(a) + n * math.sin(a); f = nor(n * math.cos(a) - dx * s * math.sin(a)); lv = w / 2 - .01
		for k in range(3): m.planche(p + d * lv * (k + .5) / 3 - y * (h / 2 + .02), p + d * lv * (k + .5) / 3 + y * (h / 2 + .02), f, lv / 3 - .004, .024, BLEU, (1.15, 1.1, 1.05), .12, seg=.7)
		for t in (-.33, .33): m.planche(p + d * .02 + y * h * t + f * .022, p + d * (lv - .02) + y * h * t + f * .022, f, .09, .018, BLEU, (1.05, 1.0, .95), .1, seg=0); m.planche(p - d * .02 + y * h * t + f * .034, p + d * (lv * .75) + y * h * t + f * .034, f, .03, .005, FER, (.6, .6, .65), seg=0, arrond=.001)

def maison():
	m = M('maison'); vit = M('vitres_maison', False); X0, X1, Z0, Z1, E = 30., 38., -15., -1., 3.25; T = .88; F = E + 4.25 * T; ep = .5; x0, x1, z0, z1 = X0 + ep / 2, X1 - ep / 2, Z0 + ep / 2, Z1 - ep / 2; LL = z1 - z0
	s = lambda z: z - z0; W = [(-12.6, 1.05, 1.35), (-10.4, 1.05, 1.35), (-5.6, 1.05, 1.35), (-3.3, 1.05, 1.35)]; H = 1.65
	mur(m, (x0, z0), (x0, z1), -.35, E, ep, CREPI, [(s(z) - w / 2, s(z) + w / 2, H - h / 2, H + h / 2) for z, w, h in W] + [(s(-8.55), s(-7.45), -.35, 2.18)], .95, dos=False)
	mur(m, (x1, z1), (x1, z0), -.35, E, ep, CREPI, [(3.3, 4.4, H - .67, H + .68), (8.8, 9.9, H - .67, H + .68)], 1.1, dos=False)
	lar = x1 - x0; pg = lambda t: E + (min(t, lar - t) + ep / 2) * T
	mur(m, (x0, z1), (x1, z1), -.35, E, ep, CREPI, [(1.6, 2.7, H - .67, H + .68), (3.45, 4.05, 4.45, 5.25)], 1.1, pignon=pg, dos=False); mur(m, (x1, z0), (x0, z0), -.35, E, ep, CREPI, [(4.8, 5.8, H - .67, H + .68), (3.45, 4.05, 4.45, 5.25)], 1.1, pignon=pg, dos=False)
	vo = [(1, 1), (1, .93), (.96, 1), (1, .72)]
	for (z, w, h), v in zip(W, vo): baie(m, vit, (x0, H, z), (0, 0, 1), (-1, 0, 0), w, h, v)
	for t in (3.85, 9.35): baie(m, vit, (x1, H, z1 - t), (0, 0, -1), (1, 0, 0), 1.1, 1.35, (1, 1))
	baie(m, vit, (x0 + 2.15, H, z1), (1, 0, 0), (0, 0, 1), 1.1, 1.35, (1, .9)); baie(m, vit, (x0 + 3.75, 4.85, z1), (1, 0, 0), (0, 0, 1), .6, .8, (None, None), ny=2); baie(m, vit, (x1 - 5.3, H, z0), (-1, 0, 0), (0, 0, -1), 1.0, 1.35, (1, 1)); baie(m, vit, (x1 - 3.75, 4.85, z0), (-1, 0, 0), (0, 0, -1), .6, .8, (None, None), ny=2)
	# Chaînes d'angle
	for cx, cz in ((X0, Z0), (X0, Z1), (X1, Z0), (X1, Z1)):
		y = -.3; k = 0; sx, sz = (1 if cx > 34 else -1), (1 if cz > -8 else -1)
		while y < E - .12: h = u(.24, .34); a, b = (.62, .36) if k % 2 else (.36, .62); m.pierre((cx - sx * (a / 2 - .035), y + h / 2, cz - sz * (b / 2 - .035)), (a, h - .008, b), PIERRE, teinte=(1.05, 1.0, .92), crasse=.5 * max(0, 1 - y), usure=.025); y += h; k += 1
	# Porte d'entrée
	for a in (-8.6, -7.4): 
		y = -.05
		while y < 2.15: h = u(.28, .42); h = 2.2 - y if 2.2 - y - h < .15 else h; m.pierre((X0 + .10, y + h / 2, a), (.30, h - .008, u(.20, .27)), PIERRE, teinte=(1.08, 1.02, .94), usure=.025, crasse=.3 * max(0, 1 - y)); y += h
	m.planche((X0 + .10, 2.33, -8.95), (X0 + .10, 2.33, -7.05), (-1, 0, 0), .26, .30, SOMBRE, (1.1, 1.02, .95), arrond=.02, bh=.012); r = x0 - .02
	for k in range(6): m.planche((r, .03, -8.42 + .168 * k), (r, 2.18, -8.42 + .168 * k), (-1, 0, 0), .164, .04, BLEU, (.95, .92, .9), lambda p: .6 * max(0, 1 - p[1] / .5), seg=.7)
	for y in (.45, 1.70): m.planche((r - .03, y, -8.45), (r - .03, y, -7.80), (-1, 0, 0), .05, .008, FER, (.6, .6, .65), seg=0)
	m.tube([(r - .03, 1.02, -7.66), (r - .08, 1.04, -7.66), (r - .08, 1.04, -7.76)], .010, FER, 6)
	m.pierre((X0 - .30, .03, -8.0), (.70, .18, 1.6), PIERRE, teinte=(.95, .92, .86), crasse=.3, usure=.02); m.pierre((X0 + .22, .06, -8.0), (.45, .14, 1.05), PIERRE, teinte=(.9, .87, .82), crasse=.3, usure=.01); boite_col('marche', (X0 - .12, -.0, -8.0), (.72, .24, 1.6)); PTS['maison_porte'] = [X0 - .7, 0, -8.0]
	# Marquise de bois et tuiles sur la porte
	for z in (-8.85, -7.15): m.planche((X0, 2.75, z), (X0 - .85, 2.62, z), (0, 0, 1), .08, .08, SOMBRE); m.planche((X0 - .02, 2.2, z), (X0 - .62, 2.63, z), (0, 0, 1), .07, .07, SOMBRE); m.planche((X0 - .02, 2.1, z), (X0 - .02, 2.95, z), (-1, 0, 0), .09, .05, SOMBRE)
	tuiles(m, (X0 - .98, 2.66, -9.1), (0, 0, 1), (1, .36, 0), 2.2, 1.04, (.92, .9, .88)); m.planche((X0 - .92, 2.655, -9.05), (X0 - .92, 2.655, -6.95), (-1, 0, 0), .07, .05, SOMBRE)
	# Toit
	dv = V(1, T, 0); deb = .42; o = V(X0 - deb, E - .02 - (deb - 0) * T + .20, Z0 - .28); lg = Z1 - Z0 + .56; hh = (4 + deb) * math.hypot(1, T)
	tuiles(m, o, (0, 0, 1), dv, lg, hh, (.90, .86, .84)); tuiles(m, V(X1 + deb, o[1], Z1 + .28), (0, 0, -1), V(-1, T, 0), lg, hh, (.84, .82, .80)); yf = o[1] + (4 + deb) * T
	for k in range(38): z = Z0 - .28 + k * lg / 38; m.tube([(34, yf - .05 + u(-.01, .01), z), (34, yf - .045, z + lg / 38 + .03)], [.125, .108], TUILE, 8, (.8 * u(.9, 1.1), .78, .76), .2, bouts=False)
	for sx, xx in ((-1, X0), (1, X1)):
		for k in range(24): z = Z0 - .1 + k * (Z1 - Z0 + .2) / 23; m.planche((xx - sx * .05, E + .13 + .05 * T, z), (xx + sx * (deb - .04), E + .13 - (deb - .04) * T, z), (0, 0, 1), .11, .08, SOMBRE, seg=0)
		for zz in (Z0 - .25, Z1 + .25): m.planche((xx + sx * deb, o[1] - .05, zz), (34, yf - .06, zz), (0, 0, 1 if zz > -8 else -1), .16, .03, SOMBRE, (1.05, 1, .95), seg=1.5)
		gx = xx + sx * (deb + .05); gy = o[1] - .05   # gouttière
		for k in range(8):
			a0, a1 = math.pi * k / 8, math.pi * (k + 1) / 8; P = lambda a, z: V(gx - math.cos(a) * .065, gy - math.sin(a) * .065 + .02, z)
			for i in range(4): za, zb = Z0 - .3 + lg * i / 4, Z0 - .3 + lg * (i + 1) / 4; m.face([P(a0, za), P(a1, za), P(a1, zb), P(a0, zb)], [(a0 / 6, 0), (a1 / 6, 0), (a1 / 6, 1), (a0 / 6, 1)], ROUILLE, (.55, .6, .64), .15)
		m.tube([(gx, gy - .04, Z1 + .1), (gx, gy - .2, Z1 + .1), (xx + sx * .07, gy - .55, Z1 - .15), (xx + sx * .07, .25, Z1 - .15), (xx + sx * .20, .1, Z1 - .15)], .045, ROUILLE, 8, (.55, .6, .64), .2, ech=1)
	# Cheminées de brique
	for z, h in ((Z1 - .55, 1.35), (Z0 + .6, 1.1)):
		m.boite((34, yf + h / 2 - .35, z), (.95, h + .7, .55), BRIQUE, crasse=.35, faces='xXzZ'); m.boite((34, yf + h + .04, z), (1.08, .12, .68), BRIQUE, crasse=.5); m.boite((34, yf + h + .13, z), (.98, .07, .58), PIERRE, crasse=.6)
		for q in (-.22, .22): m.tour((34 + q, yf + h + .15, z), [(.12, 0), (.10, .3), (.125, .32), (.125, .36), (.085, .36), (.08, .1)], TUILE, 12, (.9, .85, .8), .5)
	PTS['fumee'] = [34, yf + 1.75, Z1 - .55]
	# Lierre et treille : supports ; banc de pierre
	m.pierre((X0 - .32, .40, -4.45), (.42, .13, 1.7), PIERRE, crasse=.1, usure=.02, teinte=(1, .97, .9)); [m.pierre((X0 - .32, .15, z), (.34, .42, .26), PIERRE, crasse=.3) for z in (-5.0, -3.9)]; boite_col('banc', (X0 - .32, .2, -4.45), (.42, .52, 1.7))
	boite_col('maison', (34, 1.5, -8), (8, 4, 14)); boite_col('maison', (34, 4.6, -8), (5, 3, 14)); PTS['fenetres'] = [[X0 - .1, H, z] for z, _, _ in W]

def grange():
	m = M('grange'); f = M('grange_foin'); X0, X1, Z0, Z1, S, E = 12., 28., -43., -33., 1.15, 4.25; T = .80; F = E + 5 * T; ep = .5; x0, x1, z0, z1 = X0 + ep / 2, X1 - ep / 2, Z0 + ep / 2, Z1 - ep / 2; D0, D1, DH = 18.1, 21.9, 3.75
	mur(m, (x0, z1), (D0 - .15, z1), -.35, S, ep, PIERRE, pas=.6); mur(m, (D1 + .15, z1), (x1, z1), -.35, S, ep, PIERRE, pas=.6); mur(m, (x1, z1), (x1, z0), -.35, S, ep, PIERRE, pas=.7); mur(m, (x1, z0), (x0, z0), -.35, S, ep, PIERRE, pas=.9); mur(m, (x0, z0), (x0, z1), -.35, S, ep, PIERRE, pas=.7)
	for a, b, c, d in ((X0, D0 - .15, Z1 - ep, Z1), (D1 + .15, X1, Z1 - ep, Z1), (X0, X1, Z0, Z0 + ep), (X0, X0 + ep, Z0, Z1), (X1 - ep, X1, Z0, Z1)):   # couvertine
		m.boite(((a + b) / 2, S + .02, (c + d) / 2), (b - a + .04, .07, d - c + .04), PIERRE, teinte=(.95, .92, .86), crasse=.25)
	cr = lambda p: .55 * max(0, 1 - (p[1] - S) / .6) + .25 * max(0, fb(p[0] * .8 + p[2], p[1] * .5, 6))
	def pan(o, dx, n, L, trous, haut):
		o, dx, n = V(*o), V(*dx), V(*n); x = 0
		while x < L - .03:
			w = min(u(.17, .24), L - x); w = L - x if L - x - w < .09 else w; c = x + w / 2; g = u(.70, 1.18); g *= 1.45; te = (g * 1.04, g, g * u(.90, .98)); y0 = S + .05 + u(-.02, .02)
			for h in trous:
				if h[0] < c < h[1]: y0 = h[2] if h[2] > y0 else y0
			p = o + dx * c; hg, hd = haut(o + dx * x), haut(o + dx * (x + w)); hm = (hg + hd) / 2; B = base((0, 1, 0), n); sg = np.dot(B[:, 0], dx) > 0; cp = (hg - hm, hd - hm) if sg else (hd - hm, hg - hm); z = u(-.006, .006)
			if hm - y0 > .1 and u(0, 1) > .012: simple(m, p + V(0, y0, 0) + n * z, p + dx * u(-.01, .01) + V(0, hm, 0) + n * z, n, w - u(.004, .014), .028, SOMBRE, te, cr, cp)
			x += w
	yh = lambda p: E + .05 + (5 - abs(p[2] + 38)) * T
	pan((X0, 0, Z1 - .12), (1, 0, 0), (0, 0, 1), 16, [(D0 - X0, D1 - X0, DH)], lambda p: E + .1); pan((X1, 0, Z0 + .12), (-1, 0, 0), (0, 0, -1), 16, [], lambda p: E + .1); pan((X1 - .12, 0, Z1), (0, 0, -1), (1, 0, 0), 10, [], yh); pan((X0 + .12, 0, Z0), (0, 0, 1), (-1, 0, 0), 10, [], yh)
	# Charpente
	for x in (12.35, 16.2, 23.8, 27.65) + ((D0 - .12), (D1 + .12)): 
		for z in (Z0 + .35, Z1 - .35): m.planche((x, -.1, z), (x, E, z), (0, 0, 1), .20, .20, SOMBRE, (.95, .9, .85), arrond=.02, seg=1.2, bh=.02)
	for x in (12.35, 16.2, 20.0, 23.8, 27.65):
		m.planche((x, E, Z0 + .1), (x, E, Z1 - .1), (1, 0, 0), .24, .18, SOMBRE, (.95, .9, .85), arrond=.02, seg=1.5, bh=.03); m.planche((x, E, -38), (x, F - .2, -38), (1, 0, 0), .18, .18, SOMBRE, seg=1.5)
		for s_ in (-1, 1): m.planche((x, E - .1, -38 + s_ * 5.0), (x, F - .15, -38), (1, 0, 0), .20, .14, SOMBRE, (.95, .9, .85), seg=1.6, bh=.02); m.planche((x, E + .2, -38 + s_ * .2), (x, E + 1.9, -38 + s_ * 2.3), (1, 0, 0), .13, .11, SOMBRE, seg=1.5)
	for z, y in ((-38, F - .12), (-40.6, E + 2.4 * T + .02), (-35.4, E + 2.4 * T + .02), (Z0 + .2, E + .1), (Z1 - .2, E + .1)): m.planche((X0 - .3, y, z), (X1 + .3, y, z), (0, 0, 1), .20, .16, SOMBRE, arrond=.02, seg=2, bh=.02)
	m.planche((D0 - .3, DH + .1, Z1 - .13), (D1 + .3, DH + .1, Z1 - .13), (0, 0, 1), .26, .24, SOMBRE, (1.05, .98, .9), arrond=.02, bh=.02)
	# Toit de vieilles tuiles et volige visible dessous
	deb = .5; oy = E + .28 - deb * T; hh = (5 + deb) * math.hypot(1, T); lg = X1 - X0 + .8
	tuiles(m, V(X0 - .4, oy, Z1 + deb), (1, 0, 0), V(0, T, -1), lg, hh, (.74, .72, .72), pureau=.36, seg=1.6); tuiles(m, V(X1 + .4, oy, Z0 - deb), (-1, 0, 0), V(0, T, 1), lg, hh, (.70, .69, .69), pureau=.36, seg=1.6)
	for s_ in (-1, 1):
		a = V(0, oy - .05, -38 + s_ * (5 + deb)); b = V(0, oy - .05 + (5 + deb) * T, -38)
		for k in range(10): t0, t1 = k / 10, (k + 1) / 10; p, q = a + (b - a) * t0, a + (b - a) * (t1 - .008); xs = np.linspace(X0 - .38, X1 + .38, 6); [m.face([V(xa, 0, 0) + p, V(xa, 0, 0) + q, V(xb, 0, 0) + q, V(xb, 0, 0) + p][::s_], [(LAMES[SOMBRE][k % 8][0] / 1024, xa / 1.8), (LAMES[SOMBRE][k % 8][1] / 1024, xa / 1.8), (LAMES[SOMBRE][k % 8][1] / 1024, xb / 1.8), (LAMES[SOMBRE][k % 8][0] / 1024, xb / 1.8)][::s_], SOMBRE, (.75, .7, .66), .1) for xa, xb in zip(xs, xs[1:])]
		for x in (X0 - .39, X1 + .39): m.planche(V(x, -.02, 0) + a, V(x, -.02, 0) + b, (1 if x > 20 else -1, 0, 0), .20, .035, SOMBRE, seg=1.5)
	yf = oy + (5 + deb) * T
	for k in range(36): x = X0 - .4 + k * lg / 36; m.tube([(x, yf - .03 + u(-.02, .02), -38), (x + lg / 36 + .03, yf - .025, -38)], [.14, .12], TUILE, 7, (.7 * u(.85, 1.1), .66, .66), .3, bouts=False)
	# Grandes portes ouvertes
	for s_, ax, an in ((-1, D0, 2.05), (1, D1, -1.85)):
		d = V(-s_, 0, 0); d = rot((0, 1, 0), an * 1.0) @ d; n = nor(np.cross(d, V(0, 1, 0))) * (1 if s_ > 0 else -1); o = V(ax, .06, Z1 + .04); l = 1.86
		for k in range(8): m.planche(o + d * l * (k + .5) / 8, o + d * l * (k + .5) / 8 + V(0, DH - .1 + u(-.01, .01), 0), n, l / 8 - .006, .03, BRUN, (.92, .88, .82), lambda p: .8 * max(0, 1 - p[1] / .7), seg=1.0)
		for y in (.4, 1.9, 3.3): m.planche(o + V(0, y, 0) + n * .03, o + V(0, y, 0) + d * l + n * .03, n, .16, .03, BRUN, seg=1); m.planche(o + V(0, y, 0) + n * .05, o + V(0, y, 0) + d * l * .7 + n * .05, n, .05, .007, FER, (.7, .65, .65), arrond=.002, seg=0)
		m.planche(o + V(0, .5, 0) + n * .03, o + V(0, 1.8, 0) + d * l * .95 + n * .03, n, .13, .028, BRUN, seg=1); c = o + d * l / 2 + V(0, 1.8, 0); boite_col('battant', c, (l, 3.6, .10), np.stack([d, V(0, 1, 0), np.cross(d, V(0, 1, 0))], 1))
	# Collisions
	for a, b, c, d in ((X0, D0, Z1 - ep, Z1), (D1, X1, Z1 - ep, Z1), (X0, X1, Z0, Z0 + ep), (X0, X0 + ep, Z0, Z1), (X1 - ep, X1, Z0, Z1)): boite_col('grange', ((a + b) / 2, 2.2, (c + d) / 2), (b - a, 5, d - c))
	# Fenil, échelle, bottes
	for k in range(30): m.planche((23.0 + .165 * k, 2.55, Z0 + .5), (23.0 + .165 * k, 2.55, Z1 - .5), (0, 1, 0), .16, .035, SOMBRE, (.95, .92, .88), .15, seg=2.5) if 23 + .165 * k < 27.5 else None
	for z in (-41.5, -38, -34.6): m.planche((22.9, 2.42, z), (27.6, 2.42, z), (0, 0, 1), .2, .16, SOMBRE, seg=2)
	for z in (-41.5, -38, -34.6): m.planche((23.05, -.05, z), (23.05, 2.4, z), (-1, 0, 0), .17, .17, SOMBRE, arrond=.02, seg=1.2); boite_col('poteau', (23.05, 1.2, z), (.17, 2.6, .17))
	for x in (22.45, 22.85): m.planche((x, 0, -36.2), (x + 0, 3.2, -36.95), (0, 0, 1), .05, .07, GRIS, seg=1)
	for k in range(9): y = .3 + .33 * k; m.tube([(22.45, y, -36.2 - .75 * y / 3.2), (22.85, y, -36.2 - .75 * y / 3.2)], .017, GRIS, 6)
	def pile(x0_, z0_, nx, nz, H, y0=0., ang=0.):
		for j in range(H):
			for i in range(nx - (j // 2)):
				for k in range(nz - (j % 3 == 2)):     # seules les faces du dehors
					bi, bk = i == nx - (j // 2) - 1, k == nz - (j % 3 == 2) - 1; vu = ''.join(l for l, o in (('x', i == 0), ('X', bi), ('z', k == 0), ('Z', bk), ('Y', j == H - 1 or i == 0 or bi or (bk and j % 3 == 1))) if o)
					if vu: botte(f, (x0_ + .96 * i + .48 * (j % 2) * .4, y0 + .18 + .365 * j, z0_ + .49 * k + u(-.02, .02)), ang + u(-.05, .05), vu=vu)
		boite_col('bottes', (x0_ + .96 * (nx - 1) / 2, y0 + .365 * H / 2, z0_ + .49 * (nz - 1) / 2), (.96 * nx, .365 * H, .49 * nz))
	pile(13.2, -42.1, 3, 6, 6); pile(13.2, -38.9, 2, 4, 3); pile(24.0, -42.0, 4, 6, 3, 2.57); pile(24.6, -36.4, 3, 2, 3); botte(f, (17.2, .18, -36.0), .7); botte(f, (17.0, .19, -34.6), -.4); botte(f, (22.0, .22, -39.0), 1.9, tilt=.3); boite_col('botte', (17.2, .18, -36.0), (.92, .36, .46), rot((0, 1, 0), .7)); boite_col('botte', (17.0, .19, -34.6), (.92, .36, .46), rot((0, 1, 0), -.4)); boite_col('botte', (22, .2, -39), (.92, .4, .46), rot((0, 1, 0), 1.9))
	f.nappe(12.6, 27.4, -42.4, -33.6, .5, lambda x, z: -.05 + .10 * (fb(x * .6, z * .6, 31) + .45), PAILLE, (.95, .9, .82), .2); 
	for _ in range(260 if not VITE else 30): x, z = u(13, 27), u(-42, -32); f.brin((x, .06 + .06 * fb(x * .6, z * .6, 31), z), u(0, 6.28), u(.08, .25), tilt=u(0, .25))
	PTS['grange'] = [20, 0, -34.5]

def cloture():
	m = M('cloture'); g = M('grillage', False); X, Z = 13., 10.; HOLE = (-11.76, -11.06); GATE = (2.42, 3.58)
	def cote(a, b, trou=None):
		a, b = V(a[0], 0, a[1]), V(b[0], 0, b[1]); L = np.linalg.norm(b - a); d = (b - a) / L; n = V(-d[2], 0, d[0]); S = [0.]
		while S[-1] < L - 2.6: S.append(S[-1] + u(1.75, 2.25))
		S.append(L)
		if len(S) > 2: k = (L - S[-3]) / 2 + S[-3]; S[-2] = k
		if trou: S = [x for x in S if not (trou[0] - .5 < x < trou[1] + .5)] + [trou[0], trou[1]]; S.sort()
		T = []
		for i, x in enumerate(S):
			h = u(1.24, 1.44); p = a + d * x + V(0, -.3, 0); q = a + d * (x + u(-.05, .05)) + n * u(-.05, .05) + V(0, h, 0); r = u(.036, .052); ang = u(0, 1)
			if not (trou and x in trou): pass
			m.tube([p + (q - p) * t + V(u(-.006, .006), 0, u(-.006, .006)) for t in (0, .5, 1)], [r * 1.05, r, r * .88], GRIS, 6, (u(.85, 1.1),) * 3, .15, ech=.55, bout=BOUT, bouts='haut'); T.append((q, h))
			if i % 4 == 0 and 0 < i < len(S) - 1: m.tube([a + d * (x + .7) - n * .02 + V(0, -.1, 0), a + d * (x + .03) + V(0, h * .8, 0)], .03, GRIS, 6, (.9, .88, .85), .2, ech=.5, bout=BOUT)
		def panneau(s0, s1, y0, y1, nx, ny, ph):
			def P(i, j): x = s0 + (s1 - s0) * i / nx; y = y0 + (y1 - y0) * j / ny; bd = min(i, nx - i) / nx * 2; return a + d * x + n * (.045 + .035 * bd * fb(x * 1.3, y * 2 + ph, 9)) + V(0, y + (-.05 * bd * (j / ny) ** 2) + .02 * fb(x * 2, ph, 3) * bd, 0)
			for i in range(nx):
				for j in range(ny): q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]; g.face([P(*k) for k in q], [((s0 + (s1 - s0) * k[0] / nx) / .4, -(y0 + (y1 - y0) * k[1] / ny) / .4) for k in q], 0)
		for i in range(len(S) - 1):
			s0, s1 = S[i], S[i + 1]
			if trou and abs(s0 - trou[0]) < 1e-6:
				panneau(s0, s1, .46, 1.12, 2, 2, i); m.planche(a + d * (s0 - .1) + n * .07 + V(0, .50, 0), a + d * (s1 + .12) + n * .07 + V(0, .47, 0), n, .11, .02, GRIS, None, .2, seg=.4); continue
			panneau(s0, s1, -.05, 1.12, 3, 2, i)
			for y, r in ((1.12, .0028), (.55, .002)): q = [a + d * (s0 + (s1 - s0) * t) + n * .05 + V(0, y - .05 * math.sin(math.pi * t) * (y > 1), 0) for t in (0, .33, .67, 1)]; m.tube(q, r, FER, 3, (.55, .55, .58), 0, bouts=False)
			if u(0, 1) < .22: m.planche(a + d * (s0 + .05) + n * .075 + V(0, u(.06, .1), 0), a + d * (s1 - .05) + n * .075 + V(0, u(.06, .1), 0), n, u(.14, .19), .02, GRIS, None, lambda p: .7 - p[1] * 2, seg=.6, bh=.01)
		if trou: boite_col('cloture', (a + b) / 2 * 0 + a + d * (trou[0]) / 2 + V(0, .75, 0), (trou[0], 1.7, .08), np.stack([d, V(0, 1, 0), np.cross(d, V(0, 1, 0))], 1)); boite_col('cloture', a + d * (trou[1] + L) / 2 + V(0, .75, 0), (L - trou[1], 1.7, .08), np.stack([d, V(0, 1, 0), np.cross(d, V(0, 1, 0))], 1)); boite_col('cloture', a + d * (trou[0] + trou[1]) / 2 + V(0, 1.03, 0), (trou[1] - trou[0], 1.14, .08), np.stack([d, V(0, 1, 0), np.cross(d, V(0, 1, 0))], 1))
		else: boite_col('cloture', (a + b) / 2 + V(0, .75, 0), (L, 1.7, .08), np.stack([d, V(0, 1, 0), np.cross(d, V(0, 1, 0))], 1))
	cote((X, -Z), (-X, -Z), (X - HOLE[1], X - HOLE[0])); cote((-X, -Z), (-X, Z)); cote((-X, Z), (X, Z)); cote((X, Z), (X, GATE[1])); cote((X, GATE[0]), (X, -Z))
	PTS['trou'] = [-11.41, 0, -10.0]
	# Grillage arraché qui pend au trou, poteau de portail plus gros
	for z in GATE: m.tube([(X, -.3, z), (X + .01, .6, z), (X, 1.55, z)], [.075, .07, .068], GRIS, 10, (.95, .92, .88), .15, ech=.55, bout=BOUT); boite_col('poteau', (X, .7, z), (.14, 1.7, .14))
	p = M('portail'); w = GATE[1] - GATE[0] - .16   # origine : charnière au sud, le battant va vers le nord (-Z)
	for y in (.12, .66, 1.18): p.planche((0, y, 0), (0, y, -w), (1, 0, 0), .09, .028, GRIS, None, .15, seg=.4)
	for z in (-.045, -w + .045): p.planche((.028, .07, z), (.028, 1.24, z), (1, 0, 0), .09, .028, GRIS, None, .2, seg=.4)
	p.planche((.028, .16, -.1), (.028, 1.14, -w + .1), (1, 0, 0), .08, .022, GRIS, None, .15, seg=.4); gp = M('grillage_portail', False); gp.face([(-.018, .08, 0), (-.018, .08, -w), (-.018, 1.22, -w), (-.018, 1.22, 0)], [(0, 0), (w / .4, 0), (w / .4, -1.14 / .4), (0, -1.14 / .4)], 0)
	for y in (.2, 1.1): p.planche((.045, y, .03), (.045, y, -.45), (1, 0, 0), .04, .006, FER, (.7, .65, .65), seg=0, arrond=.001)
	p.tube([(.05, .95, -w - .02), (.055, .95, -w + .14)], .010, FER, 6); PTS['portail_pos'] = [X, 0, GATE[1] - .08]; PTS['portail'] = [X, 0, (GATE[0] + GATE[1]) / 2]
	t = M('planche_trou'); [t.planche((-.40, y, 0), (.40, y + d, 0), (0, 0, -1), .185, .022, GRIS, None, .4, seg=.25, bh=.012) for y, d in ((.10, .02), (.31, -.025))]; t.planche((-.27, .0, .02), (-.27, .42, .02), (0, 0, 1), .06, .02, GRIS, seg=0); t.planche((.29, .0, .02), (.28, .42, .02), (0, 0, 1), .06, .02, GRIS, seg=0)

def cour():
	m = M('puits'); eau = M('eaux', False)
	# Puits
	P = V(27, 0, -19); 
	for k in range(5):
		n = 11; y = -.12 + .2 * k
		for i in range(n): a = 2 * math.pi * (i + .5 * (k % 2)) / n; m.pierre(P + V(math.cos(a) * .80, y + .1, math.sin(a) * .80), (.27, .195, .47), PIERRE, rot((0, 1, 0), -a), crasse=.45 * max(0, 1 - y / .5), usure=.05)
	for i in range(9): a = 2 * math.pi * i / 9; m.pierre(P + V(math.cos(a) * .80, .92, math.sin(a) * .80), (.40, .10, .60), PIERRE, rot((0, 1, 0), -a), teinte=(1.02, .98, .9), usure=.03)
	m.tour(P, [(.66, .85), (.66, -2.0)], PIERRE, 16, (.55, .52, .48), .6); eau.face([P + V(math.cos(t) * .67, -.55, -math.sin(t) * .67) for t in np.arange(12) * math.pi / 6], [(0, 0)] * 12, 1)
	for s in (-1, 1): m.planche(P + V(s * .82, .6, 0), P + V(s * .82, 2.25, 0), (s, 0, 0), .12, .12, SOMBRE, arrond=.01); m.planche(P + V(s * .82, 1.75, 0), P + V(s * .82, 2.32, .52), (s, 0, 0), .07, .06, SOMBRE, seg=0); m.planche(P + V(s * .82, 1.75, 0), P + V(s * .82, 2.32, -.52), (s, 0, 0), .07, .06, SOMBRE, seg=0)
	m.tube([P + V(-.98, 1.45, 0), P + V(1.0, 1.45, 0)], .022, FER, 8); m.tube([P + V(-.62, 1.45, 0), P + V(.62, 1.45, 0)], .085, GRIS, 10, bout=BOUT, ech=.5); m.tube([P + V(1.0, 1.45, 0), P + V(1.02, 1.2, .1), P + V(1.18, 1.2, .1)], .014, FER, 6)
	m.tube([P + V(-.1 + .028 * (k // 6) + .0, 1.45 + .098 * math.sin(k * math.pi / 3), .098 * math.cos(k * math.pi / 3)) for k in range(37)], .012, JUTE, 5, (.85, .75, .6)); m.tube([P + V(.07, 1.45, .098), P + V(.07, 1.02, .10)], .012, JUTE, 5, (.85, .75, .6))
	m.planche(P + V(-1.1, 2.72, 0), P + V(1.1, 2.72, 0), (0, 0, 1), .10, .08, SOMBRE); [tuiles(m, P + V(-s * 1.1, 2.27, s * .66), (s, 0, 0), (0, .47, -s * .66), 2.2, .81, (.85, .82, .8), pureau=.27) for s in (-1, 1)]
	boite_col('puits', P + V(0, .45, 0), (1.55, 1.1, 1.55)); boite_col('puits', P + V(0, .45, 0), (1.55, 1.1, 1.55), rot((0, 1, 0), math.pi / 4)); PTS['puits'] = [27, 0, -17.6]
	# Auge de pierre au puits
	c = V(25.3, .18, -20.2); [m.pierre(c + V(*q), t, PIERRE, usure=.02, crasse=.3) for q, t in (((0, 0, .27), (1.5, .5, .12)), ((0, 0, -.27), (1.5, .5, .12)), ((-.69, 0, 0), (.12, .5, .44)), ((.69, 0, 0), (.12, .5, .44)))]; eau.face([c + V(*q) for q in ((-.64, .15, .22), (.64, .15, .22), (.64, .15, -.22), (-.64, .15, -.22))], [(0, 0)] * 4, 0); boite_col('auge', c, (1.5, .5, .66))
	m = M('cour')
	# Mangeoire de la cour : auge de planches et son grain
	c = V(3.5, 0, 5.5); B = rot((0, 1, 0), .25); m.place(c, B)
	m.planche((-.75, .065, 0), (.75, .065, 0), (0, 1, 0), .17, .02, GRIS, None, .3)
	for s in (-1, 1): m.planche((-.75, .125, s * .105), (.75, .125, s * .105), (0, .35, s), .14, .018, GRIS, None, .3); m.planche((s * .76, .125, -.14), (s * .76, .125, .14), (s, 0, 0), .15, .02, GRIS, None, .3, seg=0); m.planche((s * .55, .03, -.17), (s * .55, .03, .17), (0, 1, 0), .06, .05, SOMBRE, None, .4, seg=0); m.planche((s * .76, .17, 0), (s * .76, .40, 0), (s, 0, 0), .05, .02, GRIS, seg=0)
	m.tube([(-.78, .385, 0), (.78, .385, 0)], .014, GRIS, 7, bout=BOUT, ech=.5); m.nappe(-.74, .74, -.09, .09, .045, lambda x, z: .118 + .012 * fb(x * 6, z * 20, 2) - .02 * abs(z) / .09, PAILLE, (.95, .70, .36), .05, ech=.22); m.place((0, 0, 0)); PTS['mangeoire'] = [3.5, 0, 5.5]; boite_col('mangeoire', c + V(0, .1, 0), (1.55, .2, .26), B)
	# Abreuvoir : tronc creusé
	c = V(-3, 0, 6.5); B = rot((0, 1, 0), -.35); m.place(c, B)
	for s in (-1, 1): m.planche((-.55, .13, s * .15), (.55, .13, s * .15), (0, .15, s), .22, .045, SOMBRE, None, .5, arrond=.012); m.planche((s * .55, .13, -.13), (s * .55, .13, .13), (s, 0, 0), .22, .045, SOMBRE, None, .5, arrond=.012, seg=0)
	m.planche((-.55, .04, 0), (.55, .04, 0), (0, 1, 0), .28, .03, SOMBRE, None, .5); eau.face([c + B @ V(*q) for q in ((-.53, .195, .13), (.53, .195, .13), (.53, .195, -.13), (-.53, .195, -.13))], [(0, 0)] * 4, 0); m.place((0, 0, 0)); boite_col('abreuvoir', c + V(0, .1, 0), (1.15, .24, .36), B); PTS['abreuvoir'] = [-3, 0, 6.5]; PTS['poussiere'] = [7.5, 0, 5]
	# Tas de compost entre trois claies
	c = V(10.6, 0, -7.6)
	for (x0, z0), (x1, z1), n in (((-1.5, -1.4), (1.5, -1.4), (0, 0, 1)), ((-1.5, -1.4), (-1.5, .7), (1, 0, 0)), ((1.5, -1.4), (1.5, .7), (-1, 0, 0))):
		for y in (.12, .34, .57, .80): m.planche(c + V(x0, y + u(-.02, .02), z0), c + V(x1, y + u(-.02, .02), z1), n, .15, .022, GRIS, None, lambda p: .8 - p[1] * .5, bh=.01)
		for t in (.04, .5, .96): p = c + V(x0 + (x1 - x0) * t, 0, z0 + (z1 - z0) * t) - V(*n) * .045; m.planche(p - V(0, .2, 0), p + V(0, u(.92, 1.05), 0), n, .08, .06, SOMBRE, None, .5)
		boite_col('fumier', c + V((x0 + x1) / 2, .45, (z0 + z1) / 2), (max(abs(x1 - x0), .06), .95, max(abs(z1 - z0), .06)))
	h = lambda x, z: -.06 + .78 * max(0, 1 - ((x - 10.6) / 1.62) ** 4) * max(0, 1 - max(0, (z + 8.6) / 2.4) ** 1.6) * (1 + .16 * fb(x * 1.6, z * 1.6, 41)) + .05 * fb(x * 6, z * 6, 44)
	m.nappe(9.12, 12.08, -8.98, -6.0, .12, h, FOIN, (.42, .33, .26), lambda p: .45 + .4 * max(0, fb(p[0] * 2, p[2] * 2, 45)), ech=.7); boite_col('fumier', (10.6, .22, -8.1), (2.9, .5, 1.7)); boite_col('fumier', (10.6, .10, -7.0), (2.6, .42, 1.2), rot((1, 0, 0), .42)); PTS['fumier'] = [10.6, 0, -5.9]
	for _ in range(110 if not VITE else 20): x, z = u(9.2, 12), u(-8.9, -6.0); m.brin((x, h(x, z) + .005, z), u(0, 6.28), u(.06, .2), tilt=u(-.1, .4), teinte=(lambda g: (g, g * .85, g * .6))(u(.4, .9)))
	m = M('bois')
	# Tas de bois contre le pignon nord de la maison
	for j in range(8):
		for i in range(22 - (j % 2)):
			if u(0, 1) < .03 + (.4 if j == 7 else 0): continue
			x = 31.6 + .17 * i + .085 * (j % 2); y = .10 + .148 * j; r = u(.066, .086); a = u(-.03, .03); L = u(.42, .50)
			m.tube([(x, y, -15.42 - L + u(-.03, .03)), (x + a * .3, y, -15.42 + .0)], [r, r * u(.92, 1)], ECORCE, 6, (u(1.6, 2.4),) * 3, .1, bout=BOUT)
	for x in (31.4, 35.45): m.planche((x, -.1, -15.65), (x, 1.5, -15.65), (0, 0, -1), .09, .09, SOMBRE)
	boite_col('bois', (33.4, .6, -15.67), (4.2, 1.3, .6)); tole(m, V(35.75, 1.42, -16.25), (-1, 0, 0), (0, .22, 1), 5, 1, .9, 1.05)
	for k in range(6): a = u(0, 3); r = u(.06, .09); c = V(u(29.6, 31), r * .9, u(-17.4, -16.3)); m.tube([c, c + V(math.cos(a), 0, math.sin(a)) * .45], r, ECORCE, 7, (1.9, 1.9, 1.9), .2, bout=BOUT)
	m.tube([(30.4, -.05, -15.9), (30.4, .52, -15.9)], [.24, .22], ECORCE, 14, (1.7, 1.7, 1.7), .3, bout=BOUT); boite_col('billot', (30.4, .25, -15.9), (.4, .56, .4))
	m = M('charrette')
	# Charrette
	c = V(11.0, 0, -27.0); B = rot((0, 1, 0), .5); m.place(c, B); 
	for s in (-1, 1):
		o = V(s * .82, .62, 0); m.tube([o + V(-.10, 0, 0), o + V(.10, 0, 0)], .09, SOMBRE, 10, bout=BOUT); n = 14
		for k in range(n):
			a0, a1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n; q = lambda a, r, x: o + V(x, math.sin(a) * r, math.cos(a) * r)
			for (r0, xa), (r1, xb), co, te in (((.62, -.04), (.62, .04), FER, (.8, .7, .65)), ((.53, .04), (.53, -.04), GRIS, (.8, .8, .8)), ((.62, .04), (.53, .04), GRIS, (.95, .9, .85)), ((.53, -.04), (.62, -.04), GRIS, (.95, .9, .85))): m.face([q(a0, r0, xa), q(a1, r0, xa), q(a1, r1, xb), q(a0, r1, xb)], [(.03, a0 / 3), (.03, a1 / 3), (.12, a1 / 3), (.12, a0 / 3)], co, te, .4 * (math.sin(a0) < -.7))
		for k in range(10): a = 2 * math.pi * (k + .5) / 10; m.planche(o + V(0, math.sin(a), math.cos(a)) * .07, o + V(0, math.sin(a), math.cos(a)) * .55, (s, 0, 0), .05, .035, GRIS, seg=0)
	m.planche((-.8, .62, 0), (.8, .62, 0), (0, 0, 1), .08, .08, SOMBRE); Bt = rot((1, 0, 0), .155); B2 = B @ Bt; m.place(c + V(0, .72, 0), B2)
	for x in (-.42, .42): m.planche((x, 0, -1.15), (x, .02, 2.75), (1, 0, 0), .09, .075, SOMBRE, bh=.02)
	for k in range(7): m.planche((-.54 + .18 * k, .065, -1.15), (-.54 + .18 * k, .065, 1.25), (0, 1, 0), .172, .028, GRIS, None, .2)
	for s in (-1, 1):
		for y in (.18, .40): m.planche((s * .64, y, -1.15), (s * .64, y, 1.2), (s, 0, 0), .17, .024, GRIS, None, .15, bh=.01)
		for z in (-1.0, 0, 1.05): m.planche((s * .665, .02, z), (s * .69, .55, z), (s, 0, 0), .06, .04, SOMBRE, seg=0)
	for y in (.18, .40): m.planche((-.62, y, -1.14), (.62, y, -1.14), (0, 0, -1), .17, .024, GRIS, None, .15)
	hh = lambda x, z: .06 + .42 * max(0, 1 - (x / .72) ** 4) * max(0, 1 - ((z + .1) / 1.25) ** 4) * (1 + .3 * fb(x * 3, z * 3, 51)); m.nappe(-.6, .6, -1.1, 1.15, .15, hh, FOIN, (1.1, 1, .82), .1)
	for _ in range(90 if not VITE else 10): x, z = u(-.62, .62), u(-1.1, 1.15); m.brin((x, hh(x, z), z), u(0, 6.28), u(.1, .28), tilt=u(-.4, .5))
	m.place((0, 0, 0)); boite_col('charrette', c + V(0, .75, 0), (1.9, .9, 2.4), B)
	m = M('abords')
	# Corde à linge
	for z in (4.2, 9.6): m.planche((34, -.3, z), (34 + .02, 2.05, z), (1, 0, 0), .09, .09, GRIS, None, .2); m.planche((33.5, 1.95, z), (34.5, 1.95, z), (0, 0, 1), .07, .06, GRIS); boite_col('poteau', (34, .9, z), (.1, 2.2, .1))
	l = M('linge', False); 
	for x in (33.6, 34.4): m.tube([(x, 1.98 - .16 * math.sin(math.pi * t), 4.2 + 5.4 * t) for t in np.linspace(0, 1, 9)], .003, JUTE, 3, (.8, .8, .78), bouts=False)
	for x, z, w, h, te in ((33.6, 5.0, 1.5, 1.25, (2.6, 2.7, 3.2)), (33.6, 7.2, .55, .7, (1.2, 1.5, 2.6)), (33.6, 8.1, .7, .55, (2.6, 2.6, 2.9)), (34.4, 4.9, .6, .75, (2.4, 1.1, .9)), (34.4, 5.9, 1.4, 1.3, (2.5, 2.6, 3.0)), (34.4, 7.9, .5, .9, (1.0, 1.15, 1.7))):
		ny, nx = 5, 6
		def P(i, j): z_ = z + w * i / nx; t = (z_ - 4.2) / 5.4; f = j / ny; return V(x + .05 * f * math.sin(i * 1.7 + z), 1.98 - .16 * math.sin(math.pi * t) - h * f, z_ + .02 * f * math.sin(i + 1))
		for i in range(nx):
			for j in range(ny): l.face([P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)], [(w * a / nx / .5, h * b / ny / .5) for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))], JUTE, te, [b / ny for b in (j, j, j + 1, j + 1)])
	# Vieille herse / roue contre la grange, planches
	for k in range(6): m.planche((28.35 + .05 * k, -.02, -40.5 + .25 * k), (28.12, 2.0 + u(-.3, .4), -40.4 + .25 * k), (1, 0, .1), .17, .03, GRIS, None, lambda p: .6 * max(0, 1 - p[1] / .5), bh=.01)
	# Muret de pierres sèches le long de la cour, au nord-est
	for k in range(26):
		x = 29.2; z = -30.5 + .42 * k; H = 3 - (k in (3, 11, 12)) - 2 * (k > 23)
		for j in range(H): m.pierre((x + u(-.03, .03), .08 + .2 * j, z + .2 * (j % 2) + u(-.02, .02)), (u(.34, .42), .205, u(.38, .46)), PIERRE, rot((0, 1, 0), u(-.08, .08)), crasse=.5 - .2 * j, usure=.05)
	boite_col('muret', (29.2, .25, -25.4), (.42, .75, 10.6))

def isoles():
	p = M('poteau_electrique'); p.tube([(0, -.8, 0), (.02, 2, 0), (.0, 7.6, .03)], [.135, .125, .095], SOMBRE, 10, (.85, .82, .8), .1, ech=.55, bout=BOUT); p.planche((-.8, 7.05, .11), (.8, 7.05, .11), (0, 0, 1), .11, .09, SOMBRE)
	for x in (-.7, 0, .7): p.tour((x, 7.1 if x else 7.6, .11 if x else .03), [(.012, 0), (.012, .06), (.045, .06), (.05, .09), (.03, .10), (.045, .13), (.03, .16), (0, .17)], ROUILLE, 8, (.65, .8, .75))
	q = M('piquet'); q.tube([(0, -.35, 0), (.01, .5, .01), (0, 1.22, .02)], [.055, .05, .044], GRIS, 7, (.95, .92, .88), .15, ech=.55, bout=BOUT)
	b = M('balle_ronde'); r, w, n = .74, .6, 22
	pr = lambda a, x: r * (1 - .10 * abs(x) ** 5) * (1 + .018 * fb(a * 3, x * 4, 3)) * (.985 + .015 * math.sin(a * 2)) 
	for k in range(n):
		a0, a1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
		for i in range(5): x0, x1 = -1 + .4 * i, -.6 + .4 * i; Q = [(a0, x0), (a0, x1), (a1, x1), (a1, x0)]; b.face([(x * w, .70 + math.sin(a) * pr(a, x), math.cos(a) * pr(a, x)) for a, x in Q], [(a * r / .9 / 1.0 * .97, x * w / .9) for a, x in Q], FOIN, (1.25, 1.1, .85), 0, [(0, math.sin(a), math.cos(a)) for a, x in Q])
		for s in (-1, 1):
			for ra, rb in ((0, .35), (.35, .9)): P = [(a0, ra), (a1, ra), (a1, rb), (a0, rb)]; b.face([(s * (w + .03 * (1 - rr)), .70 + math.sin(a) * pr(a, 1) * rr, math.cos(a) * pr(a, 1) * rr) for a, rr in P], [(a * 1.2, rr * .8) for a, rr in P], PAILLE, (.95, .9, .8), .1, [(s, 0, 0)] * 4)
			P = [(a0, .9), (a1, .9), (a1, 1.), (a0, 1.)]; b.face([(s * w, .70 + math.sin(a) * pr(a, 1) * rr, math.cos(a) * pr(a, 1) * rr) for a, rr in P], [(a * 1.2, rr * .8) for a, rr in P], FOIN, (1.1, 1, .8), .1, [(s * .7, .7 * math.sin(a), .7 * math.cos(a)) for a, rr in P])

# ------------------------------------------------------------------ lumière du ciel et export
def eclaire():
	"""Part de ciel vue par chaque sommet (lancer de rayons), rebond du sol et des murs compris."""
	T_, F_ = [], []; k = 0
	for n, m in TOUS.items():
		if not m.ao or n in ('poteau_electrique', 'piquet', 'balle_ronde', 'trappe', 'portail', 'planche_trou'): continue
		o = V(*PTS['porte_pos']) if n == 'porte' else 0
		T_ += [tuple(np.asarray(p) + o) for p in m.p]; F_ += [tuple(i + k for i in f) for f in m.f]; k += len(m.p)
	k = len(T_); T_ += [(-200, -.03, -200), (200, -.03, -200), (200, -.03, 200), (-200, -.03, 200)]; F_ += [(k, k + 2, k + 1), (k, k + 3, k + 2)]; sol = {len(F_) - 1, len(F_) - 2}
	arbre = BVHTree.FromPolygons(T_, F_); N = 14 if VITE else 56; g = (1 + 5 ** .5) / 2; i = np.arange(N) + .5; r = np.sqrt(i / N); a = 2 * np.pi * i / g; D = np.stack([r * np.cos(a), r * np.sin(a), np.sqrt(1 - r * r)], 1)
	for n, m in TOUS.items():
		o = V(*{'porte': PTS.get('porte_pos', [0, 0, 0]), 'trappe': PTS.get('trappe_pos', [0, 0, 0]), 'portail': PTS.get('portail_pos', [0, 0, 0]), 'planche_trou': [-11.41, 0, -10.1], **{q: [-120, 0, -120] for q in ('poteau_electrique', 'piquet', 'balle_ronde')}}.get(n, [0, 0, 0])); m.a = np.ones(len(m.p))
		if not m.ao: continue
		cache = {}
		for j, (p, nn) in enumerate(zip(m.p, m.n)):
			c = tuple(np.round(p, 3)) + tuple(np.round(nn, 2))
			if c in cache: m.a[j] = cache[c]; continue
			t = nor(np.cross(nn, (0, 0, 1) if abs(nn[2]) < .9 else (1, 0, 0))); b = np.cross(nn, t); ph = (hash(c) % 628) / 100.; cs, sn = math.cos(ph), math.sin(ph); q = Vector(p + o + nn * .012); s = 0.
			for d in D:
				x, y = d[0] * cs - d[1] * sn, d[0] * sn + d[1] * cs; v = t * x + b * y + nn * d[2]; h = arbre.ray_cast(q, Vector(v), 14.)
				if h[0] is None: s += 1.
				elif h[2] in sol: s += .5 if v[1] < 0 else 0
				else: s += .16 * min(h[3] / .8, 1.)
			m.a[j] = cache[c] = min(1., s / N)

def ecrit():
	bpy.ops.wm.read_factory_settings(use_empty=True); tot = 0
	for n, m in TOUS.items():
		P = np.array(m.p, np.float32); N = np.array(m.n, np.float32); F = np.array(m.f, np.int32)
		c = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); ok = np.linalg.norm(c, axis=1) > 1e-9; F, c = F[ok], c[ok]; inv = np.einsum('ij,ij->i', c, N[F].mean(1)) < 0; F[inv] = F[inv][:, [0, 2, 1]]
		me = bpy.data.meshes.new(n); me.from_pydata(P.tolist(), [], F.tolist()); q = np.array([l.vertex_index for l in me.loops]); uv = np.array(m.uv, np.float32); 
		U1 = me.uv_layers.new(name='UVMap'); w = uv[q].copy(); w[:, 1] = 1 - w[:, 1]; U1.data.foreach_set('uv', w.ravel())
		U2 = me.uv_layers.new(name='UV2'); w = np.array(m.l, np.float32)[q]; w[:, 1] = 1 - w[:, 1]; U2.data.foreach_set('uv', w.ravel())
		C = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); w = np.concatenate([np.array(m.c, np.float32) / 2.5 if n != 'linge' else np.array(m.c, np.float32) / 4, m.a[:, None].astype(np.float32)], 1)[q]; C.data.foreach_set('color', w.ravel()); me.color_attributes.active_color = C
		me.normals_split_custom_set(N[q].tolist()); ob = bpy.data.objects.new(n, me); bpy.context.scene.collection.objects.link(ob); tot += len(F); print(f'{n:22s} {len(F):7d} triangles {len(P):7d} sommets')
	print('total', tot); o = PROJ + '/matieres/batiments'
	bpy.ops.export_scene.gltf(filepath=o + '.glb', export_yup=False, export_materials='NONE', export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_tangents=False, export_animations=False)
	json.dump({'boites': COL, 'points': PTS}, open(o + '.json', 'w'), separators=(',', ':'))

if __name__ == '__main__':
	for f in (poulailler, maison, grange, cloture, cour, isoles):
		if not SEULS or f.__name__ in SEULS: f()
	eclaire(); ecrit()
