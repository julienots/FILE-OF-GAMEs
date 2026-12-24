"""Véhicules de 1960, sans marque : carrosseries tendues sur des couples (superellipses le long de l'axe), peintures dessinées et projetées.
python3 outils/ville/vehicules.py <brut> <projet> : veh_<nom>_<0|1>.bin (près, loin), matieres_ville/veh_col.webp et veh_mat.webp (planches 4x4 de 1024x512).
Repère : avant = -z, x à droite, y = 0 sur la route. c0 = (pièce, y, z, x du pivot) ; pièce : 0 caisse, 1 roue, 2 chenille, 3 tourelle, 4 grand rotor, 5 rotor de queue, 6 hélice, 7 canon (tourne avec la tourelle)."""
import sys, math, struct
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
BRUT, PROJ = sys.argv[1], sys.argv[2]
K = 2; TW, TH = 1024, 512
def courbe(pts):
	"""Interpolation monotone (Fritsch-Carlson) de points (z, valeur)."""
	x = np.array([p[0] for p in pts], float); y = np.array([p[1] for p in pts], float); h = np.diff(x); d = np.diff(y) / h; m = np.zeros(len(x)); m[0], m[-1] = d[0], d[-1]
	for i in range(1, len(x) - 1): m[i] = 0 if d[i - 1] * d[i] <= 0 else 2 / (1 / d[i - 1] + 1 / d[i])
	def f(t):
		t = np.clip(t, x[0], x[-1]); i = np.clip(np.searchsorted(x, t, "right") - 1, 0, len(h) - 1); s = (t - x[i]) / h[i]
		return (2 * s ** 3 - 3 * s ** 2 + 1) * y[i] + (s ** 3 - 2 * s ** 2 + s) * h[i] * m[i] + (-2 * s ** 3 + 3 * s ** 2) * y[i + 1] + (s ** 3 - s ** 2) * h[i] * m[i + 1]
	return f
class Veh:
	def __init__(s, nom, L, W, H): s.nom, s.L, s.W, s.H = nom, L, W, H; s.ss = min(1000 / L, 284 / H); s.st = min(690 / L, 204 / W); s.sf = min(156 / W, 200 / H); s.im = Image.new("RGB", (TW * K, TH * K), (200, 200, 200)); s.ma = Image.new("RGB", (TW * K, TH * K), (255, 150, 0)); s.d = ImageDraw.Draw(s.im); s.m = ImageDraw.Draw(s.ma); s.lod = [[], []]; s.fond()
	# --- Peinture. Vues : c côté (z, y), h dessus (z, x), f face (x, y), a arrière (x, y)
	def px(s, v, a, b):
		if v == "c": return ((a + s.L / 2) * s.ss + 12) * K, (292 - b * s.ss) * K
		if v == "h": return ((a + s.L / 2) * s.st + 4) * K, (408 + b * s.st) * K
		x0 = 782 if v == "f" else 944
		return (x0 + a * s.sf) * K, (506 - b * s.sf) * K
	def poly(s, v, pts, col, mat=None, r=0):
		q = [s.px(v, *p) for p in pts]
		if r: 
			from shapely.geometry import Polygon
			k = r * (s.ss if v == "c" else s.st if v == "h" else s.sf) * K; g = Polygon(q).buffer(-k).buffer(k, quad_segs=5); q = list(g.exterior.coords) if g.geom_type == "Polygon" and not g.is_empty else q
		s.d.polygon(q, fill=col)
		if mat is not None: s.m.polygon(q, fill=mat)
	def rect(s, v, a, b, c, d, col, mat=None, r=0): s.poly(v, [(a, b), (c, b), (c, d), (a, d)], col, mat, r)
	def trait(s, v, pts, col, w=.02, mat=None):
		q = [s.px(v, *p) for p in pts]; k = max(1, round(w * (s.ss if v == "c" else s.st if v == "h" else s.sf) * K)); s.d.line(q, fill=col, width=k, joint="curve")
		if mat is not None: s.m.line(q, fill=mat, width=k, joint="curve")
	def rond(s, v, a, b, r, col, mat=None):
		x, y = s.px(v, a, b); k = r * (s.ss if v == "c" else s.st if v == "h" else s.sf) * K; s.d.ellipse([x - k, y - k, x + k, y + k], fill=col)
		if mat is not None: s.m.ellipse([x - k, y - k, x + k, y + k], fill=mat)
	def vitre(s, v, pts, r=.05, joint=True):
		if joint: s.poly(v, pts, (214, 214, 210), CHROME, r); 
		from shapely.geometry import Polygon
		g = Polygon(pts).buffer(-.022 if joint else 0); q = list(g.exterior.coords) if not g.is_empty else pts; s.poly(v, q, (22, 26, 28), VERRE, r)
	PAST = {"chrome": (700, 312), "pneu": (724, 312), "phare": (748, 312), "feu": (772, 312), "noir": (796, 312), "caisse": (820, 312), "bois": (844, 312), "gris": (868, 312), "verre": (892, 312), "toile": (916, 312), "orange": (940, 312)}
	def fond(s):
		for n, (x, y) in s.PAST.items():
			c, m = {"chrome": ((196, 198, 200), CHROME), "pneu": ((26, 25, 24), MAT), "phare": ((176, 180, 172), (0, 200, 255)), "feu": ((190, 16, 10), (0, 170, 160)), "noir": ((14, 14, 15), MAT), "caisse": ((205, 205, 205), PEINT), "bois": ((112, 78, 46), MAT), "gris": ((96, 98, 98), (0, 90, 0)), "verre": ((60, 74, 80), VERRE), "toile": ((108, 104, 84), MAT), "orange": ((230, 120, 20), (0, 170, 160))}[n]
			s.d.rectangle([(x - 11) * K, (y - 9) * K, (x + 11) * K, (y + 9) * K], fill=c); s.m.rectangle([(x - 11) * K, (y - 9) * K, (x + 11) * K, (y + 9) * K], fill=m)
	def pastille(s, n): x, y = s.PAST[n]; return (x / TW, y / TH)
	# --- Volumes
	def ajoute(s, e, P, N, T, I, piece=(0, 0, 0, 0)): s.lod[e].append((np.asarray(P, float), np.asarray(N, float), np.asarray(T, float), np.asarray(I, int), piece))
	def grille(s, P, ferme_v=True):
		"""Normales lissées et triangles d'une grille (n, m, 3)."""
		n, m = P.shape[:2]; F = []
		for i in range(n - 1):
			for j in range(m if ferme_v else m - 1): a, b, c, d = i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j; F += [(a, b, c), (a, c, d)]
		F = np.array(F); Q = P.reshape(-1, 3); g = np.cross(Q[F[:, 1]] - Q[F[:, 0]], Q[F[:, 2]] - Q[F[:, 0]]); k = np.linalg.norm(g, axis=1) > 1e-9; F, g = F[k], g[k]; N = np.zeros_like(Q)
		for a in range(3): np.add.at(N, F[:, a], g)
		# les sommets confondus (bouts pincés) partagent leur normale
		u, inv = np.unique(np.round(Q, 4), axis=0, return_inverse=True); inv = inv.ravel(); M = np.zeros((len(u), 3)); np.add.at(M, inv, N); N = M[inv]; N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); return Q, N, F
	def coque(s, z, haut, bas, large, mil, n=2.6, nz=(26, 9), ns=(20, 10), cabine=False, tex=None, piece=(0, 0, 0, 0), y0=None, dx=0.):
		"""Couples superelliptiques : haut, bas, demi-largeur, hauteur du plus large, fonctions de z (ou nombres). tex : pastille, sinon projection."""
		f = lambda q: q if callable(q) else (lambda t, q=q: q)
		haut, bas, large, mil, n = map(f, (haut, bas, large, mil, n))
		for e in (0, 1):
			t = (1 - np.cos(np.linspace(0, math.pi, nz[e]))) / 2; t = t * .55 + np.linspace(0, 1, nz[e]) * .45; Z = z[0] + (z[1] - z[0]) * t; an = np.linspace(0, 2 * math.pi, ns[e], endpoint=False) + math.pi / ns[e]; P = np.zeros((len(Z), ns[e], 3))
			for i, q in enumerate(Z):
				k = 2 / n(q); c, si = np.cos(an), np.sin(an); x = np.sign(c) * np.abs(c) ** k * large(q); y = np.sign(si) * np.abs(si) ** k; m = min(max(mil(q), bas(q)), haut(q)); P[i] = np.stack([x + dx, m + np.where(y > 0, y * (haut(q) - m), y * (m - bas(q))), np.full(ns[e], q)], 1)
			s.projete(e, *s.grille(P), cabine, tex, piece)
			for A, av in ((P[0], True), (P[-1], False)):       # les bouts francs sont fermés, sinon on voit à travers l'arrière
				t = A.max(0) - A.min(0)
				if min(t[0], t[1]) > .10: c = np.tile(A.mean(0), (1, len(A), 1)); s.projete(e, *s.grille(np.concatenate([c, A[None]] if av else [A[None], c])), cabine, tex, piece)
	def projete(s, e, Q, N, F, cabine=False, tex=None, piece=(0, 0, 0, 0)):
		if tex: s.ajoute(e, Q, N, np.tile(s.pastille(tex), (len(Q), 1)), F, piece); return
		g = np.cross(Q[F[:, 1]] - Q[F[:, 0]], Q[F[:, 2]] - Q[F[:, 0]]); g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9); g = g * .5 + N[F].mean(1) * .5; a = np.abs(g)
		v = np.where((a[:, 0] >= a[:, 2] * .9) & (a[:, 0] >= a[:, 1] * (.75 if cabine else .55)), 0, np.where(a[:, 2] * (2.6 if cabine else 1.15) > a[:, 1], np.where(g[:, 2] < 0, 2, 3), 1))
		for k, vue in enumerate("chfa"):
			G = F[v == k]
			if not len(G): continue
			u, inv = np.unique(G, return_inverse=True); q = Q[u]; A = {"c": (q[:, 2], q[:, 1]), "h": (q[:, 2], q[:, 0]), "f": (q[:, 0], q[:, 1]), "a": (q[:, 0], q[:, 1])}[vue]; x, y = s.px(vue, A[0], A[1]); s.ajoute(e, q, N[u], np.stack([x / K / TW, y / K / TH], 1), inv.reshape(-1, 3), piece)
	def tube(s, pts, r, tex, k=(7, 4), piece=(0, 0, 0, 0), es=(0, 1), bouts=True):
		pts = np.asarray(pts, float); r = np.broadcast_to(r, len(pts))
		for e in es:
			G = np.zeros((len(pts), k[e], 3))
			for i, p in enumerate(pts):
				d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]; d /= np.linalg.norm(d); a = np.cross(d, (0, 1, 0) if abs(d[1]) < .9 else (1, 0, 0)); a /= np.linalg.norm(a); b = np.cross(d, a)
				for j in range(k[e]): t = 2 * math.pi * j / k[e]; G[i, j] = p + (a * math.cos(t) + b * math.sin(t)) * r[i]
			if bouts: G = np.concatenate([np.tile(pts[0], (1, k[e], 1)), G, np.tile(pts[-1], (1, k[e], 1))])
			Q, N, F = s.grille(G); s.ajoute(e, Q, N, np.tile(s.pastille(tex), (len(Q), 1)), F, piece)
	def boite(s, c, t, tex=None, piece=(0, 0, 0, 0), es=(0, 1)):
		c, t = np.asarray(c, float), np.asarray(t, float) / 2; P, N, F = [], [], []
		for ax in range(3):
			for sg in (-1, 1):
				n = np.zeros(3); n[ax] = sg; a = np.zeros(3); a[(ax + 1) % 3] = 1; b = np.cross(n, a); k = len(P); P += [c + (n + a * i + b * j) * t for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; N += [n] * 4; F += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
		for e in es: s.projete(e, np.array(P), np.array(N), np.array(F), False, tex, piece)
	def bulle(s, c, r, tex, avant=True, k=((5, 9), (3, 5)), piece=(0, 0, 0, 0)):
		"""Demi-sphère bombée vers l'avant (ou l'arrière) : phares, feux."""
		for e in (0, 1):
			a, b = k[e]; G = np.zeros((a, b, 3)); sg = -1 if avant else 1
			for i in range(a):
				t = math.pi / 2 * i / (a - 1)
				for j in range(b): q = 2 * math.pi * j / b; G[i, j] = (c[0] + math.sin(t) * math.cos(q) * r, c[1] + math.sin(t) * math.sin(q) * r, c[2] + sg * math.cos(t) * r * .55)
			Q, N, F = s.grille(G); N = np.where((N * (Q - np.array(c))).sum(1, keepdims=True) < 0, -N, N); s.ajoute(e, Q, N, np.tile(s.pastille(tex), (len(Q), 1)), F, piece)
	def roue(s, x, z, r, l=.17, jante=None):
		"""Pneu bombé, flanc dessiné (pastille ronde en bas à droite de la planche)."""
		sg = 1 if x > 0 else -1; pc = (1, r, z, x)
		for e, k in ((0, 18), (1, 8)):
			pr = [(-.5, .55), (-.5, .90), (-.32, 1.0), (.32, 1.0), (.5, .90), (.5, .55)] if e == 0 else [(-.5, 1.0), (.5, 1.0)]; G = np.zeros((len(pr), k, 3))
			for i, (a, b) in enumerate(pr):
				for j in range(k): t = 2 * math.pi * j / k; G[i, j] = (x + a * l, r + math.cos(t) * r * b, z + math.sin(t) * r * b)
			Q, N, F = s.grille(G); T = np.tile(s.pastille("pneu"), (len(Q), 1)); s.ajoute(e, Q, N, T, F, pc)
			P = [(x + sg * l * .46, r, z)]; T = [(728 / TW, 468 / TH)]; F = []
			for j in range(k): t = 2 * math.pi * j / k; P.append((x + sg * l * .5, r + math.cos(t) * r * .93, z + math.sin(t) * r * .93)); T.append(((728 + 24 * math.cos(t)) / TW, (468 + 24 * math.sin(t)) / TH)); F.append((0, 1 + j, 1 + (j + 1) % k))
			s.ajoute(e, P, [(sg, 0, 0)] * len(P), T, F, pc)
	def dessin_roue(s, genre="auto"):
		x, y = 728 * K, 468 * K; q = lambda r, c, m: (s.d.ellipse([x - r * K, y - r * K, x + r * K, y + r * K], fill=c), s.m.ellipse([x - r * K, y - r * K, x + r * K, y + r * K], fill=m))
		q(27, (24, 23, 22), MAT); q(23, (34, 33, 32), MAT)
		if genre == "auto": q(17, (206, 206, 202), PEINT); q(14.5, (120, 120, 118), PEINT); q(10.5, (222, 224, 226), CHROME); q(3, (120, 122, 124), CHROME)
		else:
			q(17, (150, 150, 148), PEINT); q(12, (70, 70, 68), PEINT)
			for j in range(6): t = j * math.pi / 3; s.d.ellipse([x + math.cos(t) * 13 * K - 2 * K, y + math.sin(t) * 13 * K - 2 * K, x + math.cos(t) * 13 * K + 2 * K, y + math.sin(t) * 13 * K + 2 * K], fill=(20, 20, 20))
			q(6, (170, 170, 168), PEINT)
	def enseigne(s, texte, z, y, l, h, x, fond, encre):
		"""Texte lisible des deux côtés : une bande tournée d'un quart de tour dans la colonne libre de la planche, collée sur chaque flanc."""
		b = Image.new("RGB", (280 * K, int(280 * K * h / l)), fond); d = ImageDraw.Draw(b); f = police(int(b.size[1] * .86))
		while d.textlength(texte, font=f) > b.size[0] * .96: f = police(f.size - 1)
		d.text((b.size[0] / 2, b.size[1] / 2), texte, fill=encre, font=f, anchor="mm"); q = b.rotate(90, expand=True); L = 1014 * K - q.size[0]; s.im.paste(q, (L, 8 * K)); s.m.rectangle([L, 8 * K, 1014 * K, 288 * K], fill=(0, 60, 0)); u0, u1, v0, v1 = L / K / TW, 1014 / TW, 288 / TH, 8 / TH
		for sg in (-1, 1): e = sg * l / 2; s.ajoute(0, [(sg * x, y - h / 2, z + e), (sg * x, y - h / 2, z - e), (sg * x, y + h / 2, z - e), (sg * x, y + h / 2, z + e)], [(sg, 0, 0)] * 4, [(u1, v0), (u1, v1), (u0, v1), (u0, v0)], [(0, 1, 2), (0, 2, 3)])
	def ecrit(s):
		for e in (0, 1):
			P, N, T, I, C = [], [], [], [], []; o = 0
			for p, n, t, i, pc in s.lod[e]:
				# triangles tournés vers leur normale (sens horaire vu de face)
				g = np.cross(p[i[:, 1]] - p[i[:, 0]], p[i[:, 2]] - p[i[:, 0]]); k = (g * n[i].mean(1)).sum(1) > 0; i = i.copy(); i[k] = i[k][:, [0, 2, 1]]; P.append(p); N.append(n); T.append(t); C.append(np.tile(np.array(pc, float), (len(p), 1))); I.append(i + o); o += len(p)
			P, N, T, C, I = map(np.concatenate, (P, N, T, C, I)); f = np.float32
			with open("%s/veh_%s_%d.bin" % (BRUT, s.nom, e), "wb") as h: h.write(struct.pack("<II", len(P), I.size)); [h.write(np.ascontiguousarray(a, f).tobytes()) for a in (P, N, T, C[:, :2], np.stack([C[:, 0], C[:, 1], C[:, 2], C[:, 3]], 1), C)]; h.write(np.ascontiguousarray(I, np.int32).tobytes())
			print(s.nom, e, I.size // 3, end="  ")
PEINT, CHROME, VERRE, MAT = (255, 150, 0), (0, 235, 0), (0, 255, 0), (0, 12, 0)
TOUS = []
def noir(s, z, r, y=None): s.rond("c", z, r if y is None else y, r * 1.17, (9, 9, 9), MAT)       # passage de roue

def voiture(nom, L, W, H, r, ess, capot, coffre, pb, tv, exp=2.7, portes=(), toit2=None, ailes=.0, deco=None, calandre="barres", cab_w=.80, arr=.0):
	"""Berline : ess = (z avant, z arrière) des essieux, capot/coffre = profils du dessus, pb = (pied, tête, fin du toit, base de lunette), tv = hauteur de ceinture."""
	s = Veh(nom, L, W, H); a, b = -L / 2, L / 2; w = W / 2 - ailes; g = .19
	dessus = courbe([(a, .42), (a + .05, .60), *capot, (pb[0], tv), (pb[3], tv), *coffre, (b - .04, .62), (b, .46)]); larg = courbe([(a, w * .62), (a + .10, w * .84), (a + .5, w * .95), (0, w), (b - .6, w * .95), (b - .12, w * .82), (b, w * .62)]); bas = courbe([(a, .40), (a + .12, g + .06), (a + .6, g), (b - .6, g), (b - .12, g + .10), (b, .42)])
	toit = courbe([(pb[0] - .02, tv - .05), (pb[0] + (pb[1] - pb[0]) * .5, tv + (H - tv) * .62), (pb[1], H - .035), ((pb[1] + pb[2]) / 2, H), (pb[2], H - .05), ((pb[2] + pb[3]) / 2 + .08, tv + (H - tv) * .58), (pb[3] + .02, tv - .05)]); lc = courbe([(pb[0], w * cab_w * .93), (pb[1], w * cab_w), (pb[2], w * cab_w * .97), (pb[3], w * cab_w * .80)])
	# Peinture : bas de caisse, portes, vitres, joncs
	s.rect("c", a, 0, b, .28, (120, 118, 114), (200, 60, 0)); 
	for z in ess: noir(s, z, r)
	haut_v = lambda z: min(float(toit(z)) - .075, H - .115)
	bornes = [pb[0] + .17, *portes, pb[3] - .20]
	for i in range(len(bornes) - 1):
		z0, z1 = bornes[i] + .035, bornes[i + 1] - .035; q = [(z0, tv + .035)] + [(z, max(haut_v(z), tv + .05)) for z in np.linspace(z0, z1, 9)] + [(z1, tv + .035)]; s.vitre("c", q, .03)
	for z in (*portes[:1], *portes[1:]): s.trait("c", [(z, .30), (z, tv + .02)], (70, 70, 70), .012)
	z0 = pb[0] + .10; s.trait("c", [(z0, .30), (z0, tv + .02)], (70, 70, 70), .012); 
	for z in portes: s.rect("c", z - .20, tv - .10, z - .06, tv - .075, (225, 226, 228), CHROME)
	s.trait("c", [(a + .15, tv - .17), (b - .2, tv - .19)], (216, 218, 220), .018, CHROME)
	s.trait("h", [(pb[0] - .02, -w), (pb[0] - .02, w)], (90, 90, 90), .012); s.trait("h", [(a + .30, -w * .62), (pb[0] - .10, -w * .74)], (120, 120, 120), .010); s.trait("h", [(a + .30, w * .62), (pb[0] - .10, w * .74)], (120, 120, 120), .010); s.trait("h", [(pb[3] + .10, -w * .6), (pb[3] + .10, w * .6), (b - .25, w * .5), (b - .25, -w * .5), (pb[3] + .10, -w * .6)], (110, 110, 110), .010)
	k = w * cab_w
	for v, x in (("f", 1), ("a", 1)): s.vitre(v, [(-k * .86, tv + .03), (k * .86, tv + .03), (k * .74, H - .13), (-k * .74, H - .13)], .10)
	if calandre == "barres":
		s.rect("f", -w * .42, .36, w * .42, .60, (30, 30, 30), MAT, .06)
		for i in range(5): s.trait("f", [(-w * .40, .385 + i * .048), (w * .40, .385 + i * .048)], (226, 228, 230), .017, CHROME)
	elif calandre == "ovale": s.poly("f", [(math.cos(t) * w * .34, .50 + math.sin(t) * .14) for t in np.linspace(0, 6.28, 24)], (226, 228, 230), CHROME); s.poly("f", [(math.cos(t) * w * .30, .50 + math.sin(t) * .11) for t in np.linspace(0, 6.28, 24)], (26, 26, 26), MAT); [s.trait("f", [(x, .40), (x, .60)], (200, 202, 204), .012, CHROME) for x in np.linspace(-w * .24, w * .24, 7)]
	else: [s.trait("f", [(-w * .30, .42 + i * .05), (w * .30, .42 + i * .05)], (60, 60, 60), .014, MAT) for i in range(3)]; [s.trait("a", [(-w * .46, .60 + i * .035), (w * .46, .60 + i * .035)], (50, 50, 50), .012, MAT) for i in range(5)]
	s.rect("a", -.24, .40, .24, .50, (228, 226, 214), MAT); s.rect("f", -.24, .27, .24, .36, (30, 30, 30), MAT); s.d.text(s.px("a", -.19, .49), "184 AK 60", fill=(30, 30, 30), font=police(int(.10 * s.sf * K))) 
	if deco: deco(s, a, b, w, tv, H, pb)
	s.dessin_roue()
	s.coque((a, b), dessus, bas, larg, lambda z: .52, exp, nz=(30, 11), ns=(20, 10)); s.coque((pb[0] - .02, pb[3] + .02), toit, tv - .16, lc, tv - .10, 3.0, nz=(18, 7), ns=(18, 8), cabine=True)
	if ailes > 0:
		for z in ess:
			for sg in (-1, 1): s.coque((z - r * 1.75, z + r * 1.95), courbe([(z - r * 1.75, .46), (z - r * .9, r * 2 + .06), (z, r * 2 + .16), (z + r, r * 2 + .02), (z + r * 1.95, .44)]), courbe([(z - r * 1.75, .40), (z - r, .26), (z + r, .26), (z + r * 1.95, .36)]), .19, .50, 2.3, nz=(12, 5), ns=(12, 6), dx=sg * (w - .09))
	px = W / 2 - .22
	for sg in (-1, 1):
		s.bulle((sg * px, .66, a + (.10 if ailes == 0 else .22)), .092, "phare"); s.tube([(sg * px, .66, a + .34), (sg * px, .66, a + (.12 if ailes == 0 else .24))], .118, "chrome", (10, 6), es=(0,)); s.bulle((sg * (w - .17), .56, b - .10), .055, "feu", False)
		for z in ess: s.roue(sg * (W / 2 - .10), z, r)
	for z, d in ((a - .07, 1), (b + .07, -1)): s.tube([(-W / 2 + .02, .40, z + d * .30), (-W / 2 + .10, .40, z + d * .07), (-W / 4, .40, z), (W / 4, .40, z), (W / 2 - .10, .40, z + d * .07), (W / 2 - .02, .40, z + d * .30)], .052, "chrome", (7, 3))
	if not arr: s.tube([(-w * .8, tv + .12, pb[0] + .02), (-w * .8 - .10, tv + .14, pb[0] - .02)], .02, "chrome", (5, 3), es=(0,))
	TOUS.append(s); return s
from PIL import ImageFont
def police(n): 
	try: return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", n)
	except OSError: return ImageFont.load_default()

def fourgon(nom, L, W, H, r, ess, nez, tv, exp=5.0, dessin=None, essp=None, tole=False, nzx=(20, 8)):
	"""Caisse haute d'un seul tenant : camionnette, autobus, tramway. nez = [(z, hauteur)] du profil avant."""
	s = Veh(nom, L, W, H); a, b = -L / 2, L / 2; w = W / 2
	if tole:
		for y in np.arange(.34, H - .16, .075): s.trait("c", [(a + 1.2, y), (b, y)], (150, 150, 150), .028); s.trait("a", [(-w, y), (w, y)], (150, 150, 150), .028)
		for x in np.arange(-w, w, .10): s.trait("h", [(a + 1.4, x), (b, x)], (164, 164, 164), .03)
	s.rect("c", a, 0, b, .32, (90, 88, 86), (120, 40, 0))
	for z in ess: noir(s, z, r)
	dessin(s, a, b, w); s.dessin_roue("camion" if r > .40 else "auto")
	s.coque((a, b), courbe([*nez, (b - .16, H - .02), (b, H - .22)]), courbe([(a, .44), (a + .2, .26), (b - .2, .28), (b, .40)]), courbe([(a, w * .80), (a + .16, w * .95), (a + .5, w), (b - .22, w), (b, w * .90)]), tv, exp, nz=nzx, ns=(20, 12))
	for sg in (-1, 1):
		s.bulle((sg * (w - .30), .72, a - .02), .11, "phare"); s.bulle((sg * (w - .16), .74, b - .03), .06, "feu", False)
		for z in ess: s.roue(sg * (w - .13), z, r, .22 if r < .4 else .30)
	for z, d in ((a - .08, 1), (b + .06, -1)): s.tube([(-w + .02, .44, z + d * .22), (-w * .8, .44, z), (w * .8, .44, z), (w - .02, .44, z + d * .22)], .06, "gris" if r > .4 else "chrome", (6, 3))
	TOUS.append(s); return s

def d_taxi(s, a, b, w, tv, H, pb): pass
def d_police(s, a, b, w, tv, H, pb):
	s.rect("c", -.62, .30, .95, tv - .02, (246, 246, 244), (0, 150, 0)); s.trait("c", [(.12, .30), (.12, tv)], (90, 90, 90), .014)
	for z in (-.62, .95): s.trait("c", [(z, .30), (z, tv)], (60, 60, 60), .014)
	s.enseigne("POLICE", .16, .58, .92, .24, 1.0 * w + .012, (246, 246, 244), (16, 18, 30))
voiture("berline", 4.35, 1.68, 1.50, .33, (-1.36, 1.28), [(-2.0, .80), (-1.3, .90), (-.95, .94)], [(1.75, .92), (2.0, .80)], (-.88, -.32, .78, 1.42), .97, portes=(.02, .72), calandre="barres")
voiture("petite", 3.70, 1.52, 1.44, .30, (-1.12, 1.10), [(-1.7, .72), (-1.1, .84), (-.92, .88)], [(1.35, .86), (1.68, .72)], (-.86, -.36, .60, 1.28), .92, exp=2.4, portes=(.08,), ailes=.07, calandre="ouies")
voiture("coupe", 4.10, 1.62, 1.32, .32, (-1.22, 1.16), [(-1.9, .70), (-1.2, .82), (-.8, .86)], [(1.7, .82), (1.95, .70)], (-.62, -.02, .52, 1.36), .88, exp=2.5, portes=(.50,), calandre="ovale")
voiture("traction", 4.50, 1.72, 1.54, .36, (-1.50, 1.36), [(-2.0, .92), (-1.4, 1.0), (-.8, 1.04)], [(1.75, .92), (2.05, .74)], (-.72, -.40, .80, 1.60), 1.06, exp=3.0, portes=(.06, .76), ailes=.17, calandre="ovale", cab_w=.95)
s = voiture("police", 4.35, 1.68, 1.50, .33, (-1.36, 1.28), [(-2.0, .80), (-1.3, .90), (-.95, .94)], [(1.75, .92), (2.0, .80)], (-.88, -.32, .78, 1.42), .97, portes=(.02, .72), deco=d_police); s.tube([(0, 1.49, .1), (0, 1.60, .1)], .085, "phare", (10, 6)); s.tube([(-.34, 1.53, .1), (-.22, 1.55, .1)], .05, "chrome", (6, 4))

def d_cam(s, a, b, w):
	s.vitre("c", [(a + .34, 1.18), (a + 1.02, 1.18), (a + 1.02, 1.72), (a + .52, 1.72)], .06); s.trait("c", [(a + .28, .4), (a + .28, 1.8)], (80, 80, 80), .014); s.trait("c", [(a + 1.12, .4), (a + 1.12, 1.8)], (80, 80, 80), .014); s.trait("c", [(.2, .45), (.2, 1.85), (1.3, 1.85), (1.3, .45)], (95, 95, 95), .014)
	s.vitre("f", [(-w * .80, 1.16), (-.03, 1.16), (-.03, 1.70), (-w * .72, 1.70)], .06); s.vitre("f", [(w * .80, 1.16), (.03, 1.16), (.03, 1.70), (w * .72, 1.70)], .06); [s.trait("f", [(-w * .45, .62 + i * .05), (w * .45, .62 + i * .05)], (60, 60, 60), .02, MAT) for i in range(7)]
	s.trait("a", [(0, .4), (0, 1.85)], (70, 70, 70), .016); [s.vitre("a", [(x - .22, 1.25), (x + .22, 1.25), (x + .22, 1.6), (x - .22, 1.6)], .05) for x in (-.42, .42)]
fourgon("camionnette", 4.40, 1.90, 2.20, .34, (-1.45, 1.25), [(-2.2, .95), (-2.1, 1.12), (-1.72, 1.95), (-1.45, 2.15), (-1.0, 2.20)], 1.0, dessin=d_cam, tole=True)
def d_bus(s, a, b, w):
	s.rect("c", a, 1.30, b, 3.4, (232, 226, 200), (0, 130, 0)); s.trait("c", [(a, 1.28), (b, 1.28)], (222, 222, 222), .04, CHROME); n = 8; z0, z1 = a + .75, b - 1.5
	for i in range(n): x = z0 + (z1 - z0) * i / n; s.vitre("c", [(x + .05, 1.45), (x + (z1 - z0) / n - .05, 1.45), (x + (z1 - z0) / n - .05, 2.38), (x + .05, 2.38)], .08); s.trait("c", [(x + .08, 2.08), (x + (z1 - z0) / n - .08, 2.08)], (190, 190, 186), .025, CHROME)
	s.rect("c", b - 1.36, .52, b - .30, 2.42, (16, 16, 16), MAT, .12); s.rect("c", b - .88, .5, b - .82, 2.42, (200, 200, 200), CHROME); s.rect("c", z0, 2.55, z1, 2.82, (30, 34, 40), MAT); s.enseigne("ÉTOILE — GARE — LES HALLES", (z0 + z1) / 2, 2.68, 4.4, .24, w * .945, (30, 34, 40), (240, 232, 200))
	s.rect("f", -w, 1.28, w, 3.4, (232, 226, 200), (0, 130, 0)); s.vitre("f", [(-w * .84, 1.42), (-.03, 1.42), (-.03, 2.30), (-w * .80, 2.30)], .10); s.vitre("f", [(w * .84, 1.42), (.03, 1.42), (.03, 2.30), (w * .80, 2.30)], .10); s.rect("f", -.62, 2.42, .62, 2.76, (24, 26, 30), MAT); s.d.text(s.px("f", -.36, 2.75), "27", fill=(250, 240, 200), font=police(int(.32 * s.sf * K))); [s.trait("f", [(-w * .4, .62 + i * .07), (w * .4, .62 + i * .07)], (220, 222, 224), .025, CHROME) for i in range(7)]
	s.rect("a", -w, 1.28, w, 3.4, (232, 226, 200), (0, 130, 0)); s.vitre("a", [(-w * .6, 1.5), (w * .6, 1.5), (w * .6, 2.2), (-w * .6, 2.2)], .1); s.rect("h", a, -w, b, w, (226, 222, 204), (0, 110, 0)); [s.trait("h", [(z, -w * .8), (z, w * .8)], (180, 176, 160), .03) for z in np.arange(a + 1, b, 1.1)]
fourgon("autobus", 9.2, 2.46, 2.96, .48, (-3.1, 2.4), [(-4.6, 1.5), (-4.52, 2.2), (-4.3, 2.75), (-3.9, 2.94), (-3.0, 2.96)], 1.4, exp=6.5, dessin=d_bus, nzx=(16, 8))
def d_tram(s, a, b, w):
	s.rect("c", a, 1.34, b, 4, (228, 220, 190), (0, 130, 0)); s.trait("c", [(a, 1.32), (b, 1.32)], (190, 160, 70), .05, CHROME); n = 9
	for x in (a + 1.0, b - 1.0, 0): s.rect("c", x - .5, .5, x + .5, 2.5, (70, 60, 46), (120, 60, 0), .06); [s.vitre("c", [(x + k - .2, 1.2), (x + k + .2, 1.2), (x + k + .2, 2.35), (x + k - .2, 2.35)], .04) for k in (-.24, .24)]
	for p, q in ((a + 1.7, -.7), (.7, b - 1.7)):
		for i in range(3): x = p + (q - p) * i / 3; l = (q - p) / 3; s.vitre("c", [(x + .06, 1.46), (x + l - .06, 1.46), (x + l - .06, 2.42), (x + .06, 2.42)], .10)
	s.rect("c", a + 1.6, 2.56, b - 1.6, 2.78, (28, 34, 30), MAT); s.enseigne("4 — FAUBOURGS — CATHÉDRALE", 0, 2.67, 4.2, .20, w * .945, (28, 34, 30), (236, 220, 170)); s.rect("c", a, 0, b, .42, (34, 32, 30), MAT)
	for v in "fa": s.rect(v, -w, 1.32, w, 4, (228, 220, 190), (0, 130, 0)); s.vitre(v, [(-.38, 1.4), (.38, 1.4), (.38, 2.4), (-.38, 2.4)], .08); [s.vitre(v, [(k * .48, 1.4), (k * w * .92, 1.4), (k * w * .86, 2.4), (k * .48, 2.4)], .08) for k in (-1, 1)]; s.rect(v, -.4, 2.5, .4, 2.8, (24, 26, 30), MAT); s.d.text(s.px(v, -.12, 2.79), "4", fill=(250, 240, 200), font=police(int(.30 * s.sf * K))); s.rond(v, 0, .95, .13, (255, 240, 200), (0, 200, 255))
	s.rect("h", a, -w, b, w, (120, 112, 96), (0, 60, 0)); [s.trait("h", [(z, -w * .8), (z, w * .8)], (96, 90, 78), .04) for z in np.arange(a + 1, b, .8)]
s = fourgon("tramway", 10.4, 2.20, 3.10, .36, (-2.6, -1.4, 1.4, 2.6), [(-5.2, 2.0), (-5.12, 2.6), (-4.9, 2.95), (-4.4, 3.08), (-3.5, 3.10)], 1.4, exp=6.5, dessin=d_tram, nzx=(14, 8))
for k in (-1, 1): s.tube([(k * .5, 3.1, .4), (k * .62, 3.7, -.5), (k * .75, 4.5, .1)], .03, "noir", (5, 3))
s.tube([(-.85, 4.52, .1), (.85, 4.52, .1)], .035, "chrome", (5, 3))

def camion(nom, mil):
	L, W, H = 6.6, 2.24, 2.75; s = Veh(nom, L, W, H); a, b = -L / 2, L / 2; w = W / 2; r = .46; c = (150, 152, 120) if mil else (205, 205, 205)
	s.rect("c", a, 0, b, .5, (60, 58, 54), MAT); 
	for z in (-2.2, 1.35, 2.35) if mil else (-2.2, 1.9): noir(s, z, r)
	s.vitre("c", [(a + 1.42, 1.42), (a + 2.08, 1.42), (a + 2.08, 1.92), (a + 1.58, 1.92)], .05); s.trait("c", [(a + 1.32, .6), (a + 1.32, 1.98)], (70, 70, 70), .016); s.trait("c", [(a + 2.16, .6), (a + 2.16, 1.98)], (70, 70, 70), .016)
	for i in range(6): s.trait("c", [(a + .45, .82 + i * .07), (a + 1.1, .82 + i * .07)], (60, 60, 60), .02, MAT)
	z0 = a + 2.45; s.rect("c", z0, .92, b, 1.42, (110, 84, 54) if not mil else (96, 98, 70), MAT if not mil else (220, 60, 0)); [s.trait("c", [(z0, y), (b, y)], (60, 44, 28), .014) for y in (1.09, 1.26)]; [s.trait("c", [(z, .92), (z, 1.42)], (50, 40, 30), .035) for z in np.linspace(z0 + .05, b - .05, 5)]
	T = (150, 144, 116) if not mil else (104, 104, 76)
	s.rect("c", z0, 1.42, b, 3, T, MAT); [s.trait("c", [(z, 1.44), (z, 2.7)], tuple(int(q * .82) for q in T), .05) for z in np.linspace(z0 + .1, b - .1, 5)]; s.rect("h", z0, -w, b, w, T, MAT); [s.trait("h", [(z, -w), (z, w)], tuple(int(q * .85) for q in T), .05) for z in np.linspace(z0 + .1, b - .1, 5)]; s.rect("a", -w, 1.42, w, 3, tuple(int(q * .5) for q in T), MAT); s.rect("a", -w, .9, w, 1.42, (100, 78, 50), MAT)
	s.vitre("f", [(-w * .72, 1.44), (-.03, 1.44), (-.03, 1.90), (-w * .68, 1.90)], .05); s.vitre("f", [(w * .72, 1.44), (.03, 1.44), (.03, 1.90), (w * .68, 1.90)], .05); s.rect("f", -.36, .62, .36, 1.22, (24, 24, 24), MAT, .05); [s.trait("f", [(x, .64), (x, 1.20)], (170, 170, 168), .03, CHROME if not mil else MAT) for x in np.linspace(-.30, .30, 8)]
	if mil: s.rond("c", a + 1.75, 1.05, .20, (228, 226, 214), MAT); s.rond("c", a + 1.75, 1.05, .15, (150, 40, 34), MAT); s.rond("c", a + 1.75, 1.05, .09, (228, 226, 214), MAT); s.rond("c", a + 1.75, 1.05, .05, (40, 60, 120), MAT)
	s.dessin_roue("camion")
	s.coque((a, a + 1.62), courbe([(a, 1.0), (a + .12, 1.22), (a + 1.0, 1.34), (a + 1.62, 1.38)]), .56, courbe([(a, .42), (a + .2, .54), (a + 1.62, .86)]), .9, 3.6, nz=(12, 5), ns=(14, 8)); s.coque((a + 1.16, a + 2.34), courbe([(a + 1.16, 1.2), (a + 1.34, 1.72), (a + 1.56, 2.02), (a + 1.9, 2.08), (a + 2.34, 2.02)]), .58, w * .86, 1.0, 4.2, nz=(10, 6), ns=(18, 10), cabine=True)
	s.coque((z0, b), courbe([(z0, H - .06), (z0 + .1, H), (b - .1, H), (b, H - .06)]), .90, w, 1.4, 5.5, nz=(8, 4), ns=(20, 12)); s.boite((0, .70, .3), (.8, .24, L - 1.0), "noir")
	for sg in (-1, 1):
		s.coque((a + .42, a + 1.92), courbe([(a + .42, .66), (a + .8, 1.04), (a + 1.2, 1.08), (a + 1.92, .62)]), courbe([(a + .42, .58), (a + .9, .84), (a + 1.3, .86), (a + 1.92, .54)]), .20, .8, 2.6, nz=(9, 4), ns=(10, 6), dx=sg * (w - .26)); s.bulle((sg * .74, .98, a + .30), .12, "phare"); s.tube([(sg * .74, .98, a + .55), (sg * .74, .98, a + .31)], .13, "noir" if mil else "chrome", (9, 5)); s.bulle((sg * .9, .80, b), .06, "feu", False)
		for z in (-2.2, 1.35, 2.35) if mil else (-2.2, 1.9): s.roue(sg * (w - .17), z, r, .30)
	s.tube([(-w * .95, .56, a - .10), (w * .95, .56, a - .10)], .08, "noir" if mil else "gris", (6, 3)); TOUS.append(s)
camion("camion", False); camion("camion_armee", True)

def char():
	L, W, H = 6.4, 3.05, 2.5; s = Veh("char", L, W, H); a, b = -L / 2, L / 2; w = W / 2; pc = (3, 0, .1, 0)
	R_ = np.random.default_rng(4)
	for v, A, B in (("c", (a, b), (0, H)), ("h", (a, b), (-w, w)), ("f", (-w, w), (0, H)), ("a", (-w, w), (0, H))):
		for i in range(60): x, y = R_.uniform(*A), R_.uniform(*B); g = int(R_.uniform(150, 205)); s.trait(v, [(x, y), (x + R_.uniform(-.2, .2), y + R_.uniform(-.3, .3))], (g, g, int(g * .93)), R_.uniform(.02, .10))
	s.rect("c", a - .2, 0, b + .2, 1.02, (22, 21, 19), MAT)
	for z in np.linspace(a + .85, b - .85, 6): s.rond("c", z, .42, .36, (70, 72, 56), MAT); s.rond("c", z, .42, .27, (128, 130, 100), (200, 60, 0)); s.rond("c", z, .42, .09, (60, 60, 48), MAT)
	for z in (a + .30, b - .30): s.rond("c", z, .62, .28, (110, 112, 88), (200, 60, 0)); s.rond("c", z, .62, .14, (50, 50, 42), MAT)
	for z in np.arange(a, b, .16): s.trait("c", [(z, .97), (z + .02, 1.05)], (60, 58, 52), .05, MAT); s.trait("c", [(z, .0), (z, .07)], (60, 58, 52), .05, MAT)
	for z in (1.6, 2.0, 2.4): s.rect("h", z, -.8, z + .22, .8, (40, 40, 34), MAT)
	s.rect("c", -.5, 1.16, 1.8, 1.34, (150, 150, 130), (220, 60, 0)); s.trait("h", [(-1.6, -.4), (-1.6, .4), (-2.2, .4), (-2.2, -.4), (-1.6, -.4)], (90, 90, 80), .03)
	s.coque((a + .12, b - .05), courbe([(a + .12, .80), (a + 1.3, 1.42), (b - .5, 1.46), (b - .05, 1.30)]), courbe([(a + .12, .62), (a + .7, .42), (b - .5, .44), (b - .05, .70)]), w - .52, .95, 5.0, nz=(12, 6), ns=(16, 10)); s.coque((a + .02, b), courbe([(a + .02, 1.05), (a + .5, 1.17), (b - .3, 1.20), (b, 1.10)]), courbe([(a + .02, 1.00), (b, 1.02)]), w, 1.1, 8.0, nz=(8, 4), ns=(12, 8))
	pist = [(a + .06, .62), (a + .16, .34), (a + .62, .06), (b - .62, .06), (b - .16, .34), (b - .06, .62), (b - .18, .90), (b - .5, 1.0), (a + .5, 1.0), (a + .18, .90)]
	for sg in (-1, 1):
		for e in (0, 1):
			q = pist if e == 0 else pist[::1]; G = np.zeros((4, len(q), 3)); x = sg * (w - .27)
			for i, (dx, k) in enumerate(((-.27, .86), (-.25, 1.0), (.25, 1.0), (.27, .86))):
				for j, (z, y) in enumerate(q): G[i, j] = (x + dx, .53 + (y - .53) * k, z * (1 if k == 1 else .97))
			Q, N, F = s.grille(G); s.projete(e, Q, N, F, False, None, (2, 0, 0, 0)); P = [(x + sg * .24, y, z) for z, y in q]; P.append((x + sg * .24, .53, 0)); n = len(q); s.projete(e, np.array(P, float), np.tile([sg, 0, 0], (n + 1, 1)).astype(float), np.array([(n, j, (j + 1) % n) for j in range(n)]))
			P = [(x - sg * .24, y, z) for z, y in q]; P.append((x - sg * .24, .53, 0)); s.ajoute(e, np.array(P, float), np.tile([-sg, 0, 0], (n + 1, 1)).astype(float), np.tile(s.pastille("noir"), (n + 1, 1)), np.array([(n, j, (j + 1) % n) for j in range(n)]))       # flanc intérieur
	s.coque((-1.35, 1.75), courbe([(-1.35, 1.78), (-1.0, 2.05), (0, 2.22), (1.1, 2.16), (1.75, 1.92)]), 1.44, courbe([(-1.35, .55), (-.8, 1.0), (.2, 1.14), (1.3, .92), (1.75, .60)]), 1.66, 2.6, nz=(14, 6), ns=(18, 9), cabine=False, piece=pc)
	s.coque((-1.70, -1.05), courbe([(-1.70, 1.98), (-1.05, 2.06)]), 1.60, courbe([(-1.70, .30), (-1.05, .48)]), 1.8, 3.0, nz=(4, 3), ns=(12, 7), piece=pc); s.tube([(0, 1.82, -1.4), (0, 1.84, -2.6), (0, 1.86, -4.3)], [.12, .095, .085], "caisse", (10, 5), pc); s.tube([(0, 1.86, -4.25), (0, 1.86, -4.75)], .125, "caisse", (10, 5), pc)
	s.tube([(.45, 2.10, .35), (.45, 2.40, .35)], .32, "caisse", (12, 6), pc); s.tube([(-.42, 2.1, .5), (-.42, 2.30, .5)], .25, "caisse", (10, 5), pc); s.tube([(-.7, 2.0, 1.2), (-.72, 3.4, 1.35)], .012, "noir", (3, 3), pc, es=(0,)); s.tube([(.45, 2.45, .1), (.45, 2.47, -.75)], .03, "noir", (5, 3), pc)
	for sg in (-1, 1): s.bulle((sg * .95, 1.30, a + .75), .10, "phare")
	TOUS.append(s)
char()
def helico():
	L, W, H = 9.6, 2.4, 2.9; s = Veh("helicoptere", L, W, H); s.rect("c", -L / 2, 0, L / 2, H, (196, 196, 192), PEINT)
	c = (0, 1.45, -1.35); G = np.zeros((9, 14, 3))
	for e, (n, m) in enumerate(((11, 18), (6, 9))):
		G = np.zeros((n, m, 3))
		for i in range(n):
			for j in range(m): t, q = math.pi * i / (n - 1), 2 * math.pi * j / m; G[i, j] = (math.sin(t) * math.cos(q) * .86, 1.42 + math.sin(t) * math.sin(q) * .88, -1.45 - math.cos(t) * .92)
		Q, N, F = s.grille(G); s.ajoute(e, Q, N, np.tile(s.pastille("verre"), (len(Q), 1)), F)
	for q in (.0, 1.05, -1.05): s.tube([(math.sin(q) * .87 * math.sin(t), 1.42 + math.cos(q) * .89 * math.sin(t), -1.45 - .93 * math.cos(t)) for t in np.linspace(.1, 3.0, 8)], .018, "chrome", (4, 3), es=(0,))
	s.coque((-1.2, .9), courbe([(-1.2, 1.0), (-.4, 1.35), (.9, 1.25)]), courbe([(-1.2, .60), (.9, .85)]), courbe([(-1.2, .62), (.2, .55), (.9, .36)]), 1.0, 3.2, nz=(8, 4), ns=(12, 7), tex="caisse"); s.coque((-.5, .75), 1.95, 1.2, .42, 1.5, 3.0, nz=(5, 3), ns=(10, 6), tex="gris")
	s.tube([(0, 1.9, .05), (0, 2.78, .05)], .05, "chrome"); 
	q = [((sx * .34, sy, .6), (sx * .07, 1.75 + (sy - 1.3) * .25, 4.5)) for sx, sy in ((-1, .95), (1, .95), (0, 1.75))]
	for p, o in q: s.tube([p, o], .035, "gris", (5, 3))
	for i in range(7):
		t0, t1 = i / 7, (i + 1) / 7
		for (p, o), (p2, o2) in zip(q, q[1:] + q[:1]): f = lambda A, B, t: tuple(np.array(A) + (np.array(B) - np.array(A)) * t); s.tube([f(p, o, t0), f(p2, o2, t1)], .018, "gris", (3, 3), es=(0,)); s.tube([f(p, o, t1), f(p2, o2, t1)], .018, "gris", (3, 3), es=(0,))
	for sg in (-1, 1):
		s.tube([(sg * 1.05, .22, -2.7), (sg * 1.05, .06, -2.4), (sg * 1.05, .05, .4)], .045, "gris", (6, 3)); s.tube([(sg * 1.05, .06, -1.9), (sg * .4, .8, -1.5)], .03, "gris", (4, 3)); s.tube([(sg * 1.05, .06, -.1), (sg * .4, .8, .1)], .03, "gris", (4, 3)); s.coque((-.5, .7), 1.72, 1.32, .20, 1.5, 2.2, nz=(8, 4), ns=(10, 6), tex="caisse", dx=sg * .55)
	for sg in (-1, 1): s.boite((0, 2.80, .05 + sg * 2.6), (.26, .025, 5.0), "gris", (4, 0, .05, 0)); s.boite((.12, 1.78 + sg * .40, 4.55), (.02, .75, .10), "chrome", (5, 1.78, 4.55, 0))
	s.tube([(0, 2.74, .05), (0, 2.86, .05)], .12, "chrome", (8, 5), (4, 0, .05, 0)); s.bulle((0, .62, -2.0), .12, "phare"); s.coque((4.2, 4.9), courbe([(4.2, 1.9), (4.9, 2.35)]), courbe([(4.2, 1.6), (4.9, 1.45)]), .03, 1.8, 2.2, nz=(4, 3), ns=(6, 5), tex="caisse"); TOUS.append(s)
helico()
def avion():
	L, W, H = 9.0, 3.0, 3.0; s = Veh("avion", L, W, H); ya = 1.5
	s.rect("c", -L / 2, 0, L / 2, H, (150, 158, 150), PEINT); s.rect("c", -L / 2, 0, L / 2, 1.28, (186, 194, 198), (90, 90, 0)); s.rect("c", -L / 2, .8, -3.2, 2.4, (60, 62, 60), MAT); [s.trait("c", [(z, .6), (z, 2.4)], (110, 116, 110), .014) for z in np.arange(-3, 4, .7)]
	for v, x, y in (("c", 2.0, 1.55),): s.rond(v, x, y, .36, (228, 226, 214), MAT); s.rond(v, x, y, .28, (150, 40, 34), MAT); s.rond(v, x, y, .18, (228, 226, 214), MAT); s.rond(v, x, y, .10, (40, 60, 120), MAT)
	s.coque((-4.1, 4.3), courbe([(-4.1, 1.75), (-3.9, 2.0), (-2.6, 2.12), (-.5, 2.10), (1.4, 1.95), (4.3, 1.72)]), courbe([(-4.1, 1.25), (-3.9, 1.0), (-2, .86), (0, .92), (4.3, 1.5)]), courbe([(-4.1, .25), (-3.8, .48), (-2, .55), (0, .52), (2, .34), (4.3, .06)]), 1.5, 2.2, nz=(22, 9), ns=(16, 8)); s.coque((-1.1, 1.5), courbe([(-1.1, 2.02), (-.6, 2.42), (.1, 2.52), (1.5, 2.0)]), 1.95, courbe([(-1.1, .24), (0, .34), (1.5, .16)]), 2.05, 2.3, nz=(10, 5), ns=(12, 7), tex="verre")
	def aile(x0, x1, z0, c0, c1, y0, y1, ep, vert=False):
		for e, (n, m) in enumerate(((9, 10), (4, 6))):
			G = np.zeros((n, m, 3))
			for i in range(n):
				t = i / (n - 1); c = (c0 + (c1 - c0) * t) * math.sqrt(max(1 - (t * .97) ** 4, .02)); x = x0 + (x1 - x0) * t; y = y0 + (y1 - y0) * t
				for j in range(m): q = 2 * math.pi * j / m; k = (1 - math.cos(q)) / 2; h = math.sin(q) * ep * c * (1 - k) ** .5; G[i, j] = (x, y + h, z0 + c * (k - .35)) if not vert else (h, x, z0 + c * (k - .35) + t * .4)
			Q, N, F = s.grille(G); s.ajoute(e, Q, N, np.tile(s.pastille("caisse"), (len(Q), 1)), F)
	for sg in (-1, 1): aile(sg * .4, sg * 5.4, -.9, 2.3, 1.1, 1.10, 1.62, .075); aile(sg * .05, sg * 1.9, 3.7, 1.1, .6, 1.72, 1.76, .06)
	aile(1.7, 3.1, 3.7, 1.3, .7, 0, 0, .05, True)
	for k in range(3):
		t = k * 2 * math.pi / 3; d = np.array([math.cos(t), math.sin(t), 0]); s.tube([(0, ya, -4.2), tuple(np.array([0, ya, -4.2]) + d * .7), tuple(np.array([0, ya, -4.2]) + d * 1.5)], [.05, .10, .04], "noir", (4, 3), (6, ya, -4.2, 0))
	s.bulle((0, ya, -4.05), .28, "orange", piece=(6, ya, -4.2, 0)); [s.tube([(sg * 2.2, 1.28, -1.7), (sg * 2.2, 1.28, -2.3)], .045, "noir", (5, 3)) for sg in (-1, 1)]; TOUS.append(s)
avion()

col = Image.new("RGB", (4 * TW, 4 * TH)); mat = Image.new("RGB", (4 * TW // 2, 4 * TH // 2))
for i, s in enumerate(TOUS):
	s.ecrit(); print(i, s.nom); g = s.im.filter(ImageFilter.GaussianBlur(.6)).resize((TW, TH), 1); r = np.random.default_rng(i).normal(0, 2.2, (TH, TW, 1)); g = Image.fromarray(np.clip(np.asarray(g, float) + r, 0, 255).astype("uint8")); col.paste(g, (i % 4 * TW, i // 4 * TH)); mat.paste(s.ma.resize((TW // 2, TH // 2), 1), (i % 4 * TW // 2, i // 4 * TH // 2))
col.save(PROJ + "/matieres_ville/veh_col.webp", quality=88); mat.save(PROJ + "/matieres_ville/veh_mat.webp", quality=90)
