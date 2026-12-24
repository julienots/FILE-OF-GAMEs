"""Les bâtiments : îlots haussmanniens, maisons, pavillons, ateliers, immeubles de 1960. python3 outils/ville/bati.py <dossier brut> <projet>
Chaque bâtiment est dressé deux fois : « fin » (corniches, balcons, lucarnes, souches, appuis) et loin. Fusion par pâté : pate_NN_0.bin, _1.bin, fer_NN.bin (grilles ajourées).
matieres_ville/ville.json : liste des bâtiments (zone, genre, contour, hauteur, volume), pâtés, points utiles."""
import sys, json, math, os
import numpy as np
from shapely.geometry import Polygon, LineString, Point, MultiPoint, box
from shapely.ops import unary_union
import shapely
import plan as P
from plan import hauteur, relief, u, R
from maille import *

NOBLE, ETAGE, SIMPLE, BOUTIQUE, CAFE, COCHERE, ENTRESOL, VOLETS, CLOS, PORTE, PAVILLON, BANDE, LOGGIA, ATELIER, MAGASIN, OGIVE = range(16)
BAT = []          # bâtiments
PATES = {}        # nom -> [fin, loin, fer]
def pate(n):
	if n not in PATES: PATES[n] = [Maille(), Maille(), Maille()]
	return PATES[n]
def h_(*a): return (math.sin(sum(x * k for x, k in zip(a, (12.9898, 78.233, 37.719, 4.581)))) * 43758.5453) % 1
def choix(l): return l[int(R.integers(len(l)))]
def pts_sol(poly): q = np.array(poly.exterior.coords); return float(relief(q[:, 0], q[:, 1]).min()), float(relief(q[:, 0], q[:, 1]).max())
def declare(poly, zone, genre, h, y, **k):
	"""Inscrit un bâtiment, rend son numéro."""
	b = {"zone": zone, "genre": genre, "h": round(h, 2), "y": round(y, 2), "c": [round(poly.centroid.x, 2), round(poly.centroid.y, 2)], "p": [[round(x, 2), round(z, 2)] for x, z in poly.convex_hull.simplify(.3).exterior.coords[:-1]], "v": round(poly.area * h * .8), "a": round(poly.area)}
	b.update(k); BAT.append(b); return len(BAT) - 1
def teinte(c, j=.05): g = u(1 - j, 1 + j); return (c[0] * g * u(.98, 1.02), c[1] * g, c[2] * g * u(.98, 1.02))

# --- Pièces d'architecture
def corniche(M, ch, y, prof, couche=LISSE, col=(1, 1, 1), ao=.95, n0=None, n1=None, ferme=False, bouts=True, crasse=.15):
	"""Moulure tirée le long d'une chaîne. prof : [(avancée, hauteur)], de bas en haut."""
	rg = [decale(ch, a, n0, n1, ferme) for a, _ in prof]; m = len(ch); D = 0.
	for i in range(m if ferme else m - 1):
		j = (i + 1) % m; L = math.hypot(*(np.asarray(ch[j]) - ch[i])); e = ECH[couche]; w = 0.
		for k in range(len(prof) - 1):
			a, b, c, d = rg[k][i], rg[k][j], rg[k + 1][j], rg[k + 1][i]; y0, y1 = y + prof[k][1], y + prof[k + 1][1]; dw = math.hypot(prof[k + 1][0] - prof[k][0], y1 - y0)
			q = [V(a[0], y0, a[1]), V(b[0], y0, b[1]), V(c[0], y1, c[1]), V(d[0], y1, d[1])]; g = np.cross(q[1] - q[0], q[3] - q[0])
			if g @ g < 1e-12: continue
			M.face(q, nor(g), [(D / e, w / e), ((D + L) / e, w / e), ((D + L) / e, (w + dw) / e), (D / e, (w + dw) / e)], (0, 0), col, ao * (.72 if g[1] < -abs(g[0]) - abs(g[2]) else 1), couche, -1, crasse); w += dw
		D += L
	if bouts and not ferme:
		for i, r in ((0, 1), (m - 1, -1)):
			q = [V(rg[k][i][0], y + prof[k][1], rg[k][i][1]) for k in range(len(prof))]
			if len(q) > 2: t = np.asarray(ch[1]) - ch[0] if i == 0 else np.asarray(ch[-1]) - ch[-2]; t = -t if i == 0 else t; M.pan(q, couche, col, ao, crasse, V(t[0], 0, t[1]))
def grille(F, a, b, y, h, motif=0, col=(.045, .05, .055), id=0):
	"""Garde-corps ajouré (matière fer), un carreau = 1 m de haut."""
	a, b = np.asarray(a, float), np.asarray(b, float); L = math.hypot(*(b - a))
	if L < .05: return
	n = V(*[dehors(a, b)[0], 0, dehors(a, b)[1]]); F.id = id; k = max(1, round(L / h))
	F.face([V(a[0], y, a[1]), V(b[0], y, b[1]), V(b[0], y + h, b[1]), V(a[0], y + h, a[1])], n, [(0, 0), (k, 0), (k, 1), (0, 1)], (0, 0), col, 1., motif, -1, 0.)
def souche(M, a, b, y0, y1, couche, col, fin, larg=.55, mitrons=5):
	"""Souche de cheminée entre deux points, avec couronne et mitrons."""
	a, b = np.asarray(a, float), np.asarray(b, float); c = (a + b) / 2; L = math.hypot(*(b - a)); an = -math.atan2(b[1] - a[1], b[0] - a[0])
	M.boite((c[0], (y0 + y1) / 2, c[1]), (L, y1 - y0, larg), couche, col, an, .95, .35, "xXzZY" if not fin else "xXzZ")
	if fin:
		M.boite((c[0], y1 + .07, c[1]), (L + .16, .14, larg + .16), LISSE, (.8, .78, .74), an, 1, .5, "xXzZYy")
		n = max(1, int(L / .42)) if mitrons is None else min(mitrons, max(1, int(L / .4)))
		for k in range(n):
			p = a + (b - a) * (k + .5) / n; h = .42 + .22 * h_(p[0], p[1]); r0, r1 = .13, .10; m = 6; y = y1 + .14; ro = (1.35 * u(.8, 1.1), .72, .48)
			for j in range(m):
				t0, t1 = j * 2 * math.pi / m, (j + 1) * 2 * math.pi / m
				e = [V(p[0] + math.cos(t) * r, yy, p[1] + math.sin(t) * r) for t, r, yy in ((t1, r0, y), (t0, r0, y), (t0, r1, y + h), (t1, r1, y + h))]; M.pan(e, ENDUIT, ro, .95, .4, V(math.cos((t0 + t1) / 2), .1, math.sin((t0 + t1) / 2)))
			M.pan([V(p[0] + math.cos(j * 2 * math.pi / m) * r1, y + h, p[1] - math.sin(j * 2 * math.pi / m) * r1) for j in range(m)], ENDUIT, (.05, .05, .05), .4, 1., UP)
	else: M.boite((c[0], y1 + .3, c[1]), (L * .86, .5, .2), ENDUIT, (1.1, .62, .44), an, 1, .4, "zZ")
def pt(a, y): return V(a[0], y, a[1])
def lucarne(M, p, n, y, l, h, prof, col, toit, fin, col_toit, typ=SIMPLE):
	"""Lucarne : façade, joues, petit toit. p : pied au nu du mur (xz), n : dehors."""
	n = np.asarray(n, float); r = np.array([n[1], -n[0]]); a, b = p - r * l / 2, p + r * l / 2; a2, b2 = a - n * prof, b - n * prof
	hz = V(n[0], 0, n[1]); e = 1.0 / 2.9
	M.face([pt(a, y), pt(b, y), pt(b, y + h), pt(a, y + h)], hz, [(.5 - l * e / 2, .165), (.5 + l * e / 2, .165), (.5 + l * e / 2, .165 + h / 3.2), (.5 - l * e / 2, .165 + h / 3.2)], (2.9, 3.2), col, 1., LISSE, typ, .1)
	M.pan([pt(a2, y + h * .98), pt(a, y), pt(a, y + h)], ZINC, col_toit, .85, .2, V(-r[0], 0, -r[1])); M.pan([pt(b, y), pt(b2, y + h * .98), pt(b, y + h)], ZINC, col_toit, .85, .2, V(r[0], 0, r[1]))
	o = .12 if fin else .04; f = n * o; s = r * o; hh = .42 if fin else .3; c, c2 = p + f, p - n * (prof + .35)
	A, B, C, D = pt(a - s + f, y + h), pt(b + s + f, y + h), pt(b2 + s - n * .3, y + h), pt(a2 - s - n * .3, y + h); K, K2 = pt(c, y + h + hh), pt(c2, y + h + hh)
	M.pan([B, C, K2, K], toit, col_toit, 1, .2); M.pan([D, A, K, K2], toit, col_toit, 1, .2); M.pan([A, B, K], LISSE, col, .95, .1)
	if fin: M.pan([A - UP * .12, B - UP * .12, B, A], LISSE, col, .9, .1, hz); q = pt(p + n * .10, y); M.boite((q[0], y - .06, q[2]), (l + .2, .12, .3), LISSE, col, -math.atan2(r[1], r[0]), .95, .2)

def murs(M, ch, y, bandes, couche, col, bw, ao=(.62, 1.), crasse=.1, H=20., types_rdc=None, v0=0, fin=True):
	"""Façade d'une chaîne. bandes : [(type, hauteur d'étage, nombre d'étages)]. types_rdc(i, n) : type de la travée i du premier niveau."""
	k0 = 0
	for i in range(len(ch) - 1):
		a, b = np.asarray(ch[i], float), np.asarray(ch[i + 1], float); L = math.hypot(*(b - a)); nb = max(1, round(L / bw)) if L > 1.7 else 0; yy = y; vv = v0
		for q, (ty, he, ne) in enumerate(bandes):
			a0 = ao[0] + (ao[1] - ao[0]) * min(1, (yy - y) / 15); a1 = ao[0] + (ao[1] - ao[0]) * min(1, (yy + he * ne - y) / 15)
			if nb == 0 or ty < 0: M.mur(a, b, yy, yy + he * ne, couche, col, ao0=a0, ao1=a1, crasse=crasse)
			elif q == 0 and types_rdc:
				for t in range(nb): M.mur(a + (b - a) * t / nb, a + (b - a) * (t + 1) / nb, yy, yy + he, couche, col, types_rdc(k0 + t, nb), 0, he, 1, k0 + t, vv, a0, a1, crasse)
			else: M.mur(a, b, yy, yy + he * ne, couche, col, ty, 0, he, nb, k0, vv, a0, a1, crasse)
			yy += he * ne; vv += ne
		k0 += nb + 1
	return yy
def socle(M, ch, y, prof=1.8, couche=MOELLON, col=(.8, .8, .8)):
	for i in range(len(ch) - 1): M.mur(ch[i], ch[i + 1], y - prof, y, couche, col, ao0=.5, ao1=.6, crasse=.5)

def interp(f, b, w): f, b = np.asarray(f, float), np.asarray(b, float); d = np.hypot(*(b - f).T)[:, None]; return f + (b - f) * np.minimum(w / np.maximum(d, .1), 1)
def nappe(M, rangs, couches, cols, crasse=.15, ao=1.):
	"""Toit tendu entre des chaînes parallèles [(points xz, y)], de la rue vers la cour."""
	for k in range(len(rangs) - 1):
		(A, ya), (B, yb) = rangs[k], rangs[k + 1]
		for i in range(len(A) - 1):
			q = [pt(A[i], ya), pt(A[i + 1], ya), pt(B[i + 1], yb), pt(B[i], yb)]; g = np.cross(q[2] - q[0], q[3] - q[1])
			if g @ g > 1e-8: M.pan(q, couches[k], cols[k], ao, crasse, nor(g))
def pignons(M, rangs, y0, couche, col, crasse=.2, ao=.8):
	for i, s in ((0, 1), (-1, -1)):
		q = [pt(r[0][i], r[1]) for r in rangs]; q = [pt(rangs[0][0][i], y0)] + q + [pt(rangs[-1][0][i], y0)]; o = [q[0]]
		for z in q[1:]:
			if np.linalg.norm(z - o[-1]) > .02: o.append(z)
		A = rangs[0][0]; t = np.asarray(A[0]) - A[1] if i == 0 else np.asarray(A[-1]) - A[-2]; M.pan(o, couche, col, [.7 if z[1] < y0 + 1 else ao for z in o], crasse, V(t[0], 0, t[1]))

# --- L'immeuble de la capitale
PIERRES = [(1.02, .95, .82), (1.0, .96, .87), (.93, .89, .80), (1.06, .98, .83), (.90, .87, .82), (.99, .90, .76)]
def haussmann(nom, fc, bc, zone="capitale", etages=None, coin=False):
	fc, bc = np.asarray(fc, float), np.asarray(bc, float); poly = Polygon(np.vstack([fc, bc[::-1]])).buffer(0); y0, y1 = pts_sol(poly); y = y1 + .12
	fin, loin, fer = pate(nom); n = etages or int(R.choice([4, 5, 5, 5, 6])); st = u(0, 1); brique = st > .86; col = teinte(choix(PIERRES), .06) if not brique else (.95, .88, .80)
	hr, h1, he = u(4.0, 4.5), u(3.5, 3.8), u(3.15, 3.4); H = hr + h1 + he * (n - 1); ins, hb = u(.9, 1.4), u(2.5, 3.1); zinc = u(0, 1) < .55; motif = int(R.integers(3))
	id = declare(poly, zone, "immeuble", H + hb + 1.2, y); bw = u(2.55, 3.0); mur = BRIQUE if brique else PIERRE; ct = teinte((.86, .90, .95), .08); ca = teinte((.92, .95, 1.0), .1); porte = int(R.integers(1, 4)); rg = [BOUTIQUE, CAFE, BOUTIQUE] if u(0, 1) < .8 else [ENTRESOL]
	l5 = n - 1                        # étage au balcon filant
	for f, M in ((True, fin), (False, loin)):
		M.id = id
		tr = lambda i, nb: COCHERE if i == porte else rg[int(h_(i // 2, id) * len(rg))]
		cour = [(-1, 1.0, 1), (SIMPLE, (H - 1.0) / n, n)]
		murs(M, fc, y, [(BOUTIQUE, hr, 1), (NOBLE, h1, 1), (ETAGE, he, n - 1)], mur, col, bw, types_rdc=tr)
		murs(M, bc[::-1], y, cour, ENDUIT, teinte((.86, .82, .74), .02), 3.1, (.45, .85), .25, v0=20)
		if f: socle(M, fc, y); socle(M, bc[::-1], y)
		# Toit : brisis raide, terrasson de zinc presque plat
		D = float(np.hypot(*(bc - fc).T).min()); r = [(fc, y + H), (interp(fc, bc, .25), y + H + .25), (interp(fc, bc, ins + .25), y + H + hb), ((fc + bc) / 2, y + H + hb + min(1.3, D * .1)), (interp(bc, fc, ins + .1), y + H + hb - .1), (interp(bc, fc, .1), y + H), (bc, y + H)]
		br = ZINC if zinc else ARDOISE; cb = ct if zinc else ca
		nappe(M, r[1:-1] if not f else r, ([LISSE] if f else []) + [br, ZINC, ZINC, br, ZINC], ([col] if f else []) + [cb, ct, ct, cb, ct])
		pignons(M, r, y - 1, choix([MOELLON, BRIQUE, ENDUIT]) if f else ENDUIT, (.85, .80, .72), .3)
		# Corniche, bandeaux
		n0 = n1 = None
		if f:
			corniche(M, fc, y + H - .75, [(0, 0), (.06, 0), (.06, .32), (.14, .36), (.16, .48), (.46, .56), (.50, .72), (.56, .80), (.0, .86)], LISSE, col)
			corniche(M, fc, y + hr - .22, [(0, 0), (.16, .04), (.20, .22), (0, .26)], LISSE, col); corniche(M, fc, y + hr + h1 - .10, [(0, 0), (.09, .03), (.09, .17), (0, .2)], LISSE, col)
		else: corniche(M, fc, y + H - .7, [(0, 0), (.5, .5), (.5, .74), (0, .8)], LISSE, col, bouts=False)
		# Balcons : filant au deuxième niveau et au dernier étage, isolés ailleurs
		for ni, yb in ((1, y + hr), (l5, y + hr + h1 + he * (l5 - 1))):
			if ni == 1 and st < .3 and coin: continue
			c = [np.array(p) for p in fc]; dd = .72
			if f:
				corniche(M, c, yb - .20, [(0, -.02), (.5, .02), (dd - .05, .08), (dd, .12), (dd, .22), (0, .22)], LISSE, col); ex = decale(c, dd - .06)
				for i in range(len(ex) - 1): grille(fer, ex[i], ex[i + 1], yb + .02, 1.0, motif, id=id)
				grille(fer, c[0], ex[0], yb + .02, 1.0, motif, id=id); grille(fer, ex[-1], c[-1], yb + .02, 1.0, motif, id=id)
				for i in range(len(c) - 1):
					L = math.hypot(*(c[i + 1] - c[i])); nb = max(1, round(L / bw)); d = dehors(c[i], c[i + 1])
					if L < 1.7: continue
					for t in range(nb):
						for s in (-.72, .72): q = c[i] + (c[i + 1] - c[i]) * (t + .5) / nb + (c[i + 1] - c[i]) / L * s + d * .22; M.boite((q[0], yb - .42, q[1]), (.16, .46, .42), LISSE, col, -math.atan2(*(c[i + 1] - c[i])[::-1]), .8, .2, "xXZ" )
			else: corniche(M, c, yb - .2, [(0, 0), (dd, .1), (dd, .22), (0, .22)], LISSE, col, bouts=False)
		if f:
			for i in range(len(fc) - 1):
				a, b = fc[i], fc[i + 1]; L = math.hypot(*(b - a)); nb = max(1, round(L / bw)); d = dehors(a, b)
				if L < 1.7: continue
				for e in range(2, n):
					if e == l5: continue
					yb = y + hr + h1 + he * (e - 1)
					for t in range(nb):
						q = a + (b - a) * (t + .5) / nb; r_ = (b - a) / L; g0, g1 = q - r_ * .66 + d * .16, q + r_ * .66 + d * .16; grille(fer, g0, g1, yb + .22, .82, motif, id=id)
						M.boite((q[0] + d[0] * .1, yb + .16, q[1] + d[1] * .1), (1.5, .12, .26), LISSE, col, -math.atan2(r_[1], r_[0]), .95, .3, "xXZYy")
		# Lucarnes sur le brisis
		for i in range(len(fc) - 1):
			a, b = fc[i], fc[i + 1]; L = math.hypot(*(b - a)); nb = max(1, round(L / bw)); d = dehors(a, b)
			if L < 1.7: continue
			for t in range(nb): q = a + (b - a) * (t + .5) / nb - d * .42; lucarne(M, q, d, y + H + .3, 1.2, min(1.75, hb - .7), ins + .2, col, ZINC, f, ct)
		# Souches sur les murs mitoyens
		for i, s in ((0, 1), (-1, -1)):
			if h_(id, i) < .25: continue
			a, b = fc[i], bc[i]; e = (np.asarray(fc[i + s]) - fc[i]); e = e / max(math.hypot(*e), .1) * .32
			for w0, w1 in ((.22, .44), (.6, .8)): souche(M, a + (b - a) * w0 + e, a + (b - a) * w1 + e, y + H + .8, y + H + hb + u(1.7, 2.3) if f else y + H + hb + 1.9, choix([BRIQUE, ENDUIT]) if f else BRIQUE, (.95, .86, .76), f)
	return id

# --- Maison à deux pans (village) ou à croupes (pavillon) sur un rectangle
def toit(M, q, y, pente, deb, couche, col, croupe, fin, mur, colmur, pign=True):
	"""q : quatre coins avant gauche, avant droit, arrière droit, arrière gauche (vus de la rue)."""
	q = [np.asarray(k, float) for k in q]; r = q[1] - q[0]; W = math.hypot(*r); r = r / W; p = q[3] - q[0]; D = math.hypot(*p); p = p / D; hh = D / 2 * pente; dl = .22 if croupe == 0 else deb
	a, b, c, d = q[0] - p * deb - r * dl, q[1] - p * deb + r * dl, q[2] + p * deb + r * dl, q[3] + p * deb - r * dl; yb = y - deb * pente; e = .16
	k0, k1 = q[0] + p * D / 2 - r * dl, q[1] + p * D / 2 + r * dl
	if croupe: k0, k1 = k0 + r * (croupe + dl), k1 - r * (croupe + dl)
	K0, K1 = pt(k0, y + hh + e), pt(k1, y + hh + e); A, B, C, D_ = (pt(z, yb + e) for z in (a, b, c, d))
	# Faîtage un peu affaissé au milieu : ces toits ont vécu
	nm = 3 if fin and not croupe else 1; af = .0 if croupe else min(.18, W * .012)
	for i in range(nm):
		f = lambda z0, z1, t: z0 + (z1 - z0) * t - UP * af * math.sin(t * math.pi) * (1 if nm > 1 else 0); g = lambda z0, z1, t: z0 + (z1 - z0) * t
		t0, t1 = i / nm, (i + 1) / nm; M.pan([g(A, B, t0), g(A, B, t1), f(K0, K1, t1), f(K0, K1, t0)], couche, col, 1, .1); M.pan([g(C, D_, t0), g(C, D_, t1), f(K1, K0, t1), f(K1, K0, t0)], couche, col, 1, .1)
	if croupe: M.pan([B, C, K1], couche, col, 1, .1); M.pan([D_, A, K0], couche, col, 1, .1)
	b0 = lambda P, Q: M.pan([P - UP * e, Q - UP * e, Q, P], BOIS, (.55, .45, .36), .8, .3)
	b0(A, B); b0(C, D_)
	if croupe: b0(B, C); b0(D_, A)
	else:
		for P_, Q_ in ((B, K1), (K1, C), (D_, K0), (K0, A)): b0(P_, Q_)
	if fin:
		sf = (.5, .42, .34); M.pan([pt(q[0], y), pt(q[1], y), B - UP * e, A - UP * e], BOIS, sf, .45, .2, -UP); M.pan([pt(q[2], y), pt(q[3], y), D_ - UP * e, C - UP * e], BOIS, sf, .45, .2, -UP)
		if not croupe:
			M.pan([pt(q[1], y), pt(q[1] + p * D / 2, y + hh), K1 - UP * e, B - UP * e], BOIS, sf, .45, .2, V(r[0], -1, r[1])); M.pan([pt(q[1] + p * D / 2, y + hh), pt(q[2], y), C - UP * e, K1 - UP * e], BOIS, sf, .45, .2, V(r[0], -1, r[1]))
			M.pan([pt(q[0] + p * D / 2, y + hh), pt(q[0], y), A - UP * e, K0 - UP * e], BOIS, sf, .45, .2, V(-r[0], -1, -r[1])); M.pan([pt(q[3], y), pt(q[0] + p * D / 2, y + hh), K0 - UP * e, D_ - UP * e], BOIS, sf, .45, .2, V(-r[0], -1, -r[1]))
		# Tuiles faîtières
		L = [(K0, K1)] + ([(A, K0), (D_, K0), (B, K1), (C, K1)] if croupe else [])
		for P_, Q_ in L:
			w = V(p[0], 0, p[1]) * .16 if (P_ is K0) else nor(np.cross(Q_ - P_, UP)) * .15
			for i in range(nm if P_ is K0 else 1):
				t0, t1 = (i / nm, (i + 1) / nm) if P_ is K0 else (0, 1); s = lambda t: P_ + (Q_ - P_) * t - UP * (af * math.sin(t * math.pi) if P_ is K0 and nm > 1 else 0)
				M.pan([s(t0) - w - UP * .03, s(t1) - w - UP * .03, s(t1) + UP * .11, s(t0) + UP * .11], couche, tuple(v * .86 for v in col), 1, .3); M.pan([s(t1) + w - UP * .03, s(t0) + w - UP * .03, s(t0) + UP * .11, s(t1) + UP * .11], couche, tuple(v * .86 for v in col), 1, .3)
	if not croupe and pign:
		m1, m0 = pt(q[1] + p * D / 2, y + hh), pt(q[0] + p * D / 2, y + hh); M.pan([pt(q[1], y), pt(q[2], y), m1], mur, colmur, .95, .15, V(r[0], 0, r[1])); M.pan([pt(q[3], y), pt(q[0], y), m0], mur, colmur, .95, .15, V(-r[0], 0, -r[1]))
	return y + hh

ENDUITS = [(1.06, .98, .84), (1.0, .90, .72), (.95, .93, .88), (1.02, .84, .70), (.90, .86, .76), (1.08, 1.02, .92), (.98, .80, .58)]
def rect(c, a, w, d):
	"""Rectangle centré, façade avant vers l'angle a (0 : sud, +z). Coins avant gauche, avant droit, arrière droit, arrière gauche."""
	n = np.array([math.sin(a), math.cos(a)]); r = np.array([n[1], -n[0]]); c = np.asarray(c, float); return [c - r * w / 2 + n * d / 2, c + r * w / 2 + n * d / 2, c + r * w / 2 - n * d / 2, c - r * w / 2 - n * d / 2]
def maison(nom, q, zone, genre="maison", ne=2, style="village", croupe=False, boutique=False):
	"""q : quatre coins (voir toit)."""
	poly = Polygon(q).buffer(0); y0, y1 = pts_sol(poly); y = y1 + (.12 if style == "village" else .35); fin, loin, fer = pate(nom); W = math.hypot(*(q[1] - q[0])); D = math.hypot(*(q[3] - q[0])); he = u(2.65, 2.95); H = he * ne + (.35 if style == "village" else .1)
	pe = u(.85, 1.05) if style == "village" else u(.62, .95); st = u(0, 1); id = declare(poly, zone, genre, H + D * pe * .4, y)
	if style == "village": mur, col = (MOELLON, teinte((1.05, .98, .86), .08)) if st < .38 else ((USE, teinte((1.10, 1.02, .88), .08)) if st < .6 else (ENDUIT, teinte(choix(ENDUITS), .06)))
	else: mur, col = (BRIQUE, teinte((1.0, .92, .86), .1)) if st < .4 else ((MOELLON, teinte((1.0, .97, .9), .06)) if st < .62 else (ENDUIT, teinte(choix(ENDUITS), .06)))
	ct = teinte((1.0, .92, .84), .16) if u(0, 1) < .82 or style == "village" else None; couv = TUILE if ct else ARDOISE; ct = ct or teinte((.95, .97, 1.0), .1)
	bw = u(2.5, 3.0) if style == "village" else u(3.0, 3.6); fen = VOLETS if style == "village" else PAVILLON; porte = int(R.integers(0, max(1, round(W / bw)))); ch = q + [q[0]]; bout = u(0, 1) < .5; bq = mur if mur != USE else ENDUIT; cl = R.random(8) < .3
	for f, M in ((True, fin), (False, loin)):
		M.id = id
		def tr(i, nb): return PORTE if i == porte else ((BOUTIQUE if h_(id, 3) < .6 else CAFE) if boutique else (CLOS if style == "village" and h_(i, id) < .2 else fen))
		murs(M, [q[0], q[1]], y, [(fen, he, 1), (fen, he, ne - 1)] if ne > 1 else [(fen, he, 1)], mur, col, bw, (.72, 1.), .22, types_rdc=tr); murs(M, [q[2], q[3]], y, [(fen, he, ne)], mur, col, bw * 1.25, (.7, 1.), .22, v0=9)
		for i, (a, b) in enumerate(((q[1], q[2]), (q[3], q[0]))): murs(M, [a, b], y, [(fen if (style != "village" and (i == 0 or bout)) else -1, he, ne)], mur, col, bw * 1.5, (.7, 1.), .22, v0=12 + 3 * i)
		for i in range(4): M.mur(ch[i], ch[i + 1], y + he * ne, y + H, mur, col, crasse=.1)
		if f:
			socle(M, ch, y, 1.4)
			n4 = [None, None]; corniche(M, [q[0], q[1]], y + H - .16, [(0, 0), (.10, .05), (.14, .16)], LISSE, col, bouts=False); corniche(M, ch[:-1], y, [(.05, -.05), (.05, .42), (0, .46)], LISSE if style != "village" else mur, tuple(v * .82 for v in col), .7, ferme=True)
		top = toit(M, q, y + H, pe, u(.35, .5) if f else .42, couv, ct, D * .42 if croupe else 0, f, mur, col)
		r = (q[1] - q[0]) / W; p = (q[3] - q[0]) / D
		# Souches : contre les pignons
		for s, k in ((.06, 0), (.93, 1)):
			if h_(id, k) < .3: continue
			c0 = q[0] + (q[1] - q[0]) * (s if not croupe else .3 + .4 * s) + p * D * (.5 + .12 * (k * 2 - 1)); souche(M, c0 - p * .45, c0 + p * .45, y + H + .2, top + .75, BRIQUE if h_(id, 7) < .6 else bq, (.92, .84, .76), f, .5, 2)
		if style == "village" and h_(id, 9) < .4 and W > 7:      # lucarne
			lucarne(M, q[0] + (q[1] - q[0]) * .5 + p * .5, -p, y + H + .42, 1.1, 1.15, 1.3, col, couv, f, ct)
		if style != "village" and f and croupe is False: pass
	return id

# --- Immeuble plain des faubourgs : trois ou quatre niveaux, toit à deux pans, continu sur la rue
def plain(nom, fc, bc, zone="faubourgs", boutiques=.6):
	fc, bc = np.asarray(fc, float), np.asarray(bc, float); poly = Polygon(np.vstack([fc, bc[::-1]])).buffer(0); y0, y1 = pts_sol(poly); y = y1 + .12; fin, loin, fer = pate(nom); n = int(R.choice([1, 2, 2, 3, 3])); hr, he = u(3.3, 3.8), u(2.85, 3.1); H = hr + he * n + .3; st = u(0, 1)
	mur, col = (BRIQUE, teinte((1.0, .9, .84), .12)) if st < .45 else ((ENDUIT, teinte(choix(ENDUITS), .08)) if st < .85 else (USE, teinte((1.05, 1.0, .9), .06))); D = float(np.hypot(*(bc - fc).T).mean()); hh = D * .5 * u(.5, .75); id = declare(poly, zone, "maison", H + hh * .6, y); bw = u(2.7, 3.2); por = int(R.integers(0, 3)); bout = u(0, 1) < boutiques; couv = choix([TUILE, TUILE, ARDOISE, ZINC]); ct = teinte((.98, .90, .84), .15) if couv == TUILE else teinte((.9, .94, 1.), .1); fen = choix([VOLETS, VOLETS, ETAGE, PAVILLON])
	for f, M in ((True, fin), (False, loin)):
		M.id = id
		murs(M, fc, y, [(BOUTIQUE, hr, 1), (fen, he, n), (-1, .3, 1)], mur, col, bw, (.62, 1.), .25, types_rdc=lambda i, nb: PORTE if i == por else ((CAFE if h_(i, id) < .25 else BOUTIQUE) if bout else fen)); murs(M, bc[::-1], y, [(SIMPLE, (hr + he * n) / (n + 1), n + 1), (-1, .3, 1)], ENDUIT, teinte((.82, .78, .7), .02), 3.2, (.5, .9), .35, v0=20)
		if f: socle(M, fc, y); socle(M, bc[::-1], y)
		o = decale(fc, .4); ob = decale(bc[::-1], .35)[::-1]; r = [(o, y + H - .1), ((fc + bc) / 2, y + H + hh), (ob, y + H - .1)]; nappe(M, r, [couv, couv], [ct, ct]); pignons(M, [(fc, y + H), ((fc + bc) / 2, y + H + hh - .05), (bc, y + H)], y - 1, choix([BRIQUE, ENDUIT]) if f else ENDUIT, tuple(v * .85 for v in col), .35)
		if f:
			corniche(M, fc, y + H - .34, [(0, 0), (.10, .04), (.12, .14), (.32, .20), (.40, .24)], LISSE, tuple(.9 * v for v in col), .85); corniche(M, fc, y + hr - .12, [(0, 0), (.10, .03), (.10, .14), (0, .17)], LISSE, col)
			for i in range(len(o) - 1): M.pan([pt(o[i], y + H - .24), pt(o[i + 1], y + H - .24), pt(o[i + 1], y + H - .1), pt(o[i], y + H - .1)], METAL, (.5, .52, .54), .8, .3)
		for i, s in ((0, 1), (-1, -1)):
			if h_(id, i) < .35: continue
			a, b = fc[i], bc[i]; e = fc[i + s] - fc[i]; e = e / max(math.hypot(*e), .1) * .3; w = .42 if s > 0 else .58; souche(M, a + (b - a) * (w - .1) + e, a + (b - a) * (w + .1) + e, y + H + hh * .5, y + H + hh + u(.8, 1.3) if f else y + H + hh + 1., BRIQUE, (.92, .84, .78), f, .5)
	return id

# --- Immeubles de 1960 : béton, bandes de fenêtres ou loggias, toit plat avec édicule
def tour60(nom, c, a, w, d, ne, loggia, zone="capitale"):
	q = rect(c, a, w, d); poly = Polygon(q); y0, y1 = pts_sol(poly); y = y1 + .15; fin, loin, fer = pate(nom); he = 2.9; H = 4.2 + he * ne; id = declare(poly, zone, "immeuble", H + 1, y); col = teinte(choix([(1.02, 1.0, .95), (.94, .94, .92), (1.05, .99, .88)]), .04); n = np.array([math.sin(a), math.cos(a)]); r = np.array([n[1], -n[0]]); ch = [q[0], q[1], q[2], q[3], q[0]]
	for f, M in ((True, fin), (False, loin)):
		M.id = id
		murs(M, [q[0], q[1]], y, [(CAFE, 4.2, 1), (LOGGIA if loggia else BANDE, he, ne)], BETON, col, 3.6, (.7, 1.), .2); murs(M, [q[2], q[3]], y, [(CAFE, 4.2, 1), (BANDE, he, ne)], BETON, col, 3.6, (.7, 1.), .2, v0=30)
		for a_, b_ in ((q[1], q[2]), (q[3], q[0])): L = math.hypot(*(b_ - a_)); m = (a_ + b_) / 2; e = (b_ - a_) / L * 1.7; murs(M, [a_, m - e], y, [(-1, H, 1)], BETON, col, 3, (.7, 1.), .3); murs(M, [m - e, m + e], y, [(-1, 4.2, 1), (BANDE, he, ne)], BETON, col, 3.4, (.7, 1.), .2, v0=60); murs(M, [m + e, b_], y, [(-1, H, 1)], BETON, col, 3, (.7, 1.), .3)
		if f: socle(M, ch, y, 1.5, BETON)
		corniche(M, ch[:-1], y + H, [(0, 0), (.12, 0), (.12, .7), (-.18, .7), (-.18, .1)] if f else [(0, 0), (0, .7), (-.18, .7), (-.18, .1)], BETON, col, ferme=True, crasse=.3); M.pan([pt(k, y + H + .1) for k in decale(q, -.18, ferme=True)], BETON, (.55, .55, .55), .9, .6, UP)
		for t in range(1, ne + 1):
			if f and t % 1 == 0: corniche(M, [q[0], q[1]], y + 4.2 + he * (t - 1) - .1, [(0, 0), (.16, .02), (.16, .20), (0, .22)], BETON, tuple(v * 1.05 for v in col), .95, bouts=False)
		if f and not loggia:
			nb = max(1, round(w / 3.6))
			for t in range(nb + 1): p = q[0] + (q[1] - q[0]) * t / nb + n * .16; M.boite((p[0], y + 4.2 + he * ne / 2, p[1]), (.24, he * ne, .32), BETON, tuple(v * .98 for v in col), a, .95, .2, "xXZ", .8)
		for s, l_ in ((-.26, 5.), (.2, 7.)): p = np.asarray(c) + r * w * s; M.boite((p[0], y + H + 1.5, p[1]), (l_, 2.8, d * .45), BETON, col, a, 1, .3)
		if f:
			p = np.asarray(c) + r * w * .02
			for k in range(3): z = p + r * k * 1.1; M.boite((z[0], y + H + .9, z[1]), (.5, 1.6, .5), TOLE, (.8, .8, .8), a, 1, .2)
			M.boite((p[0] - r[0] * 3, y + H + 3.5, p[1] - r[1] * 3), (.07, 6.8, .07), METAL, (.3, .3, .3), a, 1, .2, "xXzZ")
			for k in range(4): M.boite((p[0] - r[0] * 3, y + H + 4.6 + k * .5, p[1] - r[1] * 3), (1.5 - k * .22, .04, .04), METAL, (.3, .3, .3), a, 1, .2)
	return id

# --- Ateliers à sheds
def atelier(nom, q, zone="faubourgs"):
	poly = Polygon(q); y0, y1 = pts_sol(poly); y = y1 + .1; fin, loin, fer = pate(nom); W = math.hypot(*(q[1] - q[0])); D = math.hypot(*(q[3] - q[0])); H = u(4.6, 6.); id = declare(poly, zone, "maison", H + 1.2, y); r = (q[1] - q[0]) / W; p = (q[3] - q[0]) / D; n = max(2, round(W / 6.5)); col = teinte((1., .9, .84), .1); st = u(0, 1); mur = BRIQUE if st < .7 else ENDUIT; hs = 2.3
	for f, M in ((True, fin), (False, loin)):
		M.id = id
		for a, b, k in ((q[0], q[1], 1), (q[1], q[2], 1), (q[2], q[3], 1), (q[3], q[0], 1)): murs(M, [a, b], y, [(ATELIER, H, 1)], mur, col, 3.8, (.7, 1.), .35)
		if f: socle(M, list(q) + [q[0]], y, 1.4)
		for i in range(n):
			a, b = q[0] + r * W * i / n, q[0] + r * W * (i + 1) / n; c, d = b + p * D, a + p * D; t = a + r * W / n * .28; t2 = d + r * W / n * .28; yh = y + H + hs
			M.face([pt(d, y + H), pt(a, y + H), pt(t, yh), pt(t2, yh)], None, [(0, 40), (max(1, round(D / 3)), 40), (max(1, round(D / 3)), 40.55), (0, 40.55)], (3, H), col, 1, METAL, ATELIER, .3)      # verrière au nord
			M.pan([pt(b, y + H), pt(c, y + H), pt(t2, yh), pt(t, yh)], TUILE if st < .5 else TOLE, (.95, .88, .82) if st < .5 else (.8, .8, .78), 1, .4)
			M.pan([pt(a, y + H), pt(b, y + H), pt(t, yh)], mur, col, .95, .3, V(-p[0], 0, -p[1])); M.pan([pt(c, y + H), pt(d, y + H), pt(t2, yh)], mur, col, .95, .3, V(p[0], 0, p[1]))
		if f: corniche(M, list(q), y + H - .1, [(0, 0), (.12, .02), (.12, .16), (0, .2)], LISSE, tuple(v * .8 for v in col), ferme=True)
		if st < .45:      # cheminée d'usine
			c = q[3] + r * 3 - p * 3 * 0 + p * 2.2; m = 10 if f else 6; hc = u(20, 27); pr = [(1.35, 0), (1.15, hc * .5), (.95, hc - 1.2), (1.12, hc - 1.), (1.12, hc - .4), (.9, hc)] if f else [(1.35, 0), (.95, hc)]
			for k in range(len(pr) - 1):
				for j in range(m):
					t0, t1 = 2 * math.pi * j / m, 2 * math.pi * (j + 1) / m; (r0, h0), (r1, h1) = pr[k], pr[k + 1]; g = lambda t, rr, hh: V(c[0] + math.cos(t) * rr, y + hh, c[1] - math.sin(t) * rr); e = ECH[BRIQUE]
					M.face([g(t0, r0, h0), g(t1, r0, h0), g(t1, r1, h1), g(t0, r1, h1)], np.array([V(math.cos(t), .02, -math.sin(t)) for t in (t0, t1, t1, t0)]), [(j * .5, h0 / e), (j * .5 + .5, h0 / e), (j * .5 + .5, h1 / e), (j * .5, h1 / e)], (0, 0), (.95, .85, .8), 1, BRIQUE, -1, .3 + .5 * (k > 1))
	return id

# --- Découpe des îlots
class Tour:
	"""Contour d'îlot paramétré par la longueur, dehors à gauche."""
	def __init__(s, poly):
		p = np.array(poly.exterior.coords)[:-1]
		if shapely.LinearRing(p).is_ccw: p = p[::-1]
		s.p = np.vstack([p, p[:1]]); s.l = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(s.p, axis=0).T))]); s.L = s.l[-1]
	def __call__(s, t): t = t % s.L; return np.array([np.interp(t, s.l, s.p[:, 0]), np.interp(t, s.l, s.p[:, 1])])
	def dir(s, a, b): d = s(b) - s(a); return math.atan2(d[1], d[0])
	def coins(s, seuil=.55, k=5.):
		t = np.arange(0, s.L, .5); v = np.array([abs(math.remainder(s.dir(x, x + k) - s.dir(x - k, x), 2 * math.pi)) for x in t]); o = []
		for i in range(len(t)):
			w = [v[(i + j) % len(t)] for j in range(-12, 13)]
			if v[i] > seuil and v[i] == max(w) and (not o or t[i] - o[-1] > 6): o.append(float(t[i]))
		if len(o) > 1 and o[0] + s.L - o[-1] < 6: o.pop()
		return o
	def chaine(s, a, b, force=()):
		"""Points de a à b : cassures notables et points imposés, le reste est redressé."""
		n = max(2, int((b - a) / 1.0)); l = LineString([s(a + (b - a) * i / n) for i in range(n + 1)]).simplify(.22); q = [np.array(c) for c in l.coords]; return q
def lots(poly, prof, larg, pan=3.1, coin=(2.5, 5.)):
	"""Coupe un îlot en lots continus : [(chaîne avant, chaîne arrière, est un coin)]. coin : aile au-delà du fond de cour."""
	T = Tour(poly); r = shapely.maximum_inscribed_circle(poly).length; D = min(prof, r * .86); c = T.coins(); o = []
	if len(c) < 2: c = [0, T.L / 2]
	m = len(c); lon = [(c[(i + 1) % m] - c[i]) % T.L or T.L for i in range(m)]; e = []; Dc = []
	for x in c:
		t = math.pi - abs(math.remainder(T.dir(x + 3, x + 9) - T.dir(x - 9, x - 3), 2 * math.pi)); t = max(t, .5); Dc.append(D); g = D / math.tan(min(t, 3.0) / 2); e.append([g + u(*coin), g + u(*coin)])
	for i in range(m):
		j = (i + 1) % m; s_ = e[i][1] + e[j][0]
		if s_ > lon[i] - 8: f = lon[i] / s_; e[i][1] *= f; e[j][0] *= f; Dc[i] = min(Dc[i], D * f * .92); Dc[j] = min(Dc[j], D * f * .92)
	def ferme(ch):
		q = [ch[0]]
		for z in ch[1:]:
			if math.hypot(*(z - q[-1])) > .6: q.append(z)
			elif len(q) > 1: q[-1] = z
		return np.array(q)
	def nn(a): t = T.dir(a - 1.5, a + 1.5); return np.array([-math.sin(t), math.cos(t)])
	for i in range(m):
		a, b = c[i] - e[i][0], c[i] + e[i][1]; g, d = T.chaine(a, c[i] - pan), T.chaine(c[i] + pan, b); ch = ferme(g + d); na, nb = nn(a), nn(b); d_ = Dc[i]
		A, B_ = ch[0] - na * d_, ch[-1] - nb * d_; ua, ub = np.array([na[1], -na[0]]), np.array([nb[1], -nb[0]]); dt = ua[0] * -ub[1] + ub[0] * ua[1]
		if abs(dt) > .2: w = B_ - A; k = (w[0] * -ub[1] + ub[0] * w[1]) / dt; Q = A + ua * k if 0 < k < e[i][0] * 1.5 else (A + B_) / 2
		else: Q = (A + B_) / 2
		bc = np.array([A] + [Q] * (len(ch) - 2) + [B_])
		for z in range(1, len(ch) - 1):       # ailes longues : le fond suit la rue
			for bout_, nz in ((ch[0], na), (ch[-1], nb)):
				if math.hypot(*(ch[z] - bout_)) < .5 * math.hypot(*(Q - (bout_ - nz * d_))): bc[z] = ch[z] - nz * d_
		o.append((ch, bc, True))
		a, b = b, c[i] + lon[i] - e[(i + 1) % m][0]; L = b - a
		if L > 4:
			n = max(1, round(L / u(*larg))); k = np.sort(np.concatenate([[0, 1], (np.arange(1, n) + R.uniform(-.16, .16, n - 1)) / n])) if n > 1 else np.array([0, 1.])
			for j in range(n): x, y = a + L * k[j], a + L * k[j + 1]; ch = ferme(T.chaine(x, y)); o.append((ch, decale(ch, -D, nn(x), nn(y), lim=1.35), False))
	return [(f, b, k) for f, b, k in o if len(f) > 1 and Polygon(np.vstack([f, b[::-1]])).buffer(0).area > 25]

RES = []          # emprises réservées
def libre(poly, marge=0.): return not any(poly.intersects(q) for q in RES)
