"""Le sol de la ville. python3 outils/ville/sol.py <dossier brut> <projet> (après ville.py)
sol_XY.bin : triangulation contrainte par les bords de rues (bordures de trottoir et quais en vrai relief), 6 x 6 dalles ; horizon.bin : collines autour.
plan.bin -> plan.res : 1024², R distance signée au bord de chaussée, V distance aux murs, B lumière des réverbères, A végétation.
hauteurs.bin (relief, 301²) et regions.bin (1200², numéro de matière au sol)."""
import sys, json, math, os
import numpy as np
import triangle as tr
from shapely.geometry import Polygon, Point, LineString, box, MultiPolygon
from shapely.ops import unary_union, polygonize
from shapely import contains_xy, prepare, distance, points
import plan as P
from plan import relief, u
from maille import *
from scipy.ndimage import distance_transform_edt as edt, gaussian_filter as gf, zoom

BRUT, PROJ = sys.argv[1], sys.argv[2]; C = P.COTE; J = json.load(open(PROJ + "/matieres_ville/ville.json"))
ASPHALTE, PAVE, TROTTOIR, DALLE, GRAVIER, HERBE, TERRE, BALLAST, QUAI, VASE, COUR, CHAMP = range(12)
dom = box(-C, -C, C, C)
t_ = lambda n: P.INFO[n][2]
rues = {k: unary_union([P.LIGNES[n].buffer(P.INFO[n][0] / 2, cap_style=1, quad_segs=6) for n in P.LIGNES if t_(n) == k] + [p for n, p, r in P.PLACES if r == k]) for k in "pat"}
riv = P.riviere; eau_large = riv.buffer(1.1)
pave = P.chaussee.difference(rues["a"].difference(rues["p"])).difference(rues["t"].difference(unary_union([rues["p"], rues["a"]]))).difference(eau_large)
asph = P.chaussee.intersection(rues["a"].difference(rues["p"])).difference(eau_large); terre = P.chaussee.intersection(rues["t"]).difference(unary_union([pave, asph])).difference(eau_large)
dalle = unary_union([p for n, p, r in P.PLACES if r == "d"]).difference(P.chaussee); grav = unary_union([p for n, p, r in P.PLACES if r == "g"]).difference(P.chaussee); rail = P.emprise_rail.difference(P.voirie)
quai_h = riv.buffer(9.2).difference(unary_union([eau_large, P.voirie])); trott = P.voirie.difference(unary_union([P.chaussee, dalle, grav, eau_large]))
ilots = unary_union([g for g in P.ILOTS if 1500 < g.area < 12000 and not g.intersects(riv.buffer(4))])
murs_ = unary_union([Polygon(b["p"]) for b in J["batiments"]]); jard = unary_union([Polygon([(a[0], a[1]), (a[2], a[3]), (a[2] - a[4] * 28, a[3] - a[5] * 28), (a[0] - a[4] * 28, a[1] - a[5] * 28)]) for a in J["jardins"]]).buffer(1).buffer(-1).intersection(ilots) if J["jardins"] else Polygon()
fbg = box(-C, -10, C, C); cour = ilots.difference(fbg); jardv = ilots.intersection(fbg)
zones = [(VASE, riv), (QUAI, eau_large.difference(riv)), (PAVE, pave), (ASPHALTE, asph), (TERRE, terre), (DALLE, unary_union([dalle, quai_h])), (GRAVIER, grav), (BALLAST, rail), (TROTTOIR, trott), (COUR, cour)]
prisz = []; vu = Polygon()
for k, g in zones: g = g.intersection(dom).difference(vu).buffer(0); vu = unary_union([vu, g]); prisz.append((k, g))
rest = dom.difference(vu); prisz.append((HERBE, rest))
NIV = {ASPHALTE: 0., PAVE: 0., TERRE: .06, BALLAST: .10, VASE: 0.}
import shapely
def polys(g): return [q for q in (g.geoms if hasattr(g, "geoms") else [g]) if q.geom_type == "Polygon" and q.area > .05]
# Partition propre : mêmes arêtes des deux côtés, simplifiées ensemble
bl = shapely.union_all([g.boundary for _, g in prisz if not g.is_empty], grid_size=.05); fac = [q for q in polygonize(bl) if q.area > .3]
sim = shapely.coverage_simplify(np.array(fac), .25); lignes = shapely.union_all([q.boundary for q in sim], grid_size=.05)
lignes = shapely.union_all([lignes] + [LineString([(x, -C), (x, C)]) for x in np.linspace(-C, C, 7)[1:-1]] + [LineString([(-C, z), (C, z)]) for z in np.linspace(-C, C, 7)[1:-1]] + [LineString([(-C + i * 25, s * C), (-C + (i + 1) * 25, s * C)]) for i in range(48) for s in (-1, 1)] + [LineString([(s * C, -C + i * 25), (s * C, -C + (i + 1) * 25)]) for i in range(48) for s in (-1, 1)], grid_size=.05)
idx = {}; pts = []; seg = set()
def n_(p):
	k = (round(p[0], 2), round(p[1], 2))
	if k not in idx: idx[k] = len(pts); pts.append(k)
	return idx[k]
for l in (lignes.geoms if hasattr(lignes, "geoms") else [lignes]):
	c = list(l.coords)
	for a, b in zip(c, c[1:]):
		i, j = n_(a), n_(b)
		if i != j: seg.add((min(i, j), max(i, j)))
print("segments", len(seg), "sommets", len(pts), flush=True)
T = tr.triangulate({"vertices": np.array(pts), "segments": np.array(sorted(seg))}, "pq5a260"); X = T["vertices"]; F = T["triangles"]; c = X[F].mean(1); reg = np.full(len(F), HERBE)
for k, g in prisz:
	if k != HERBE and not g.is_empty: prepare(g); reg[contains_xy(g, c[:, 0], c[:, 1])] = k
print("sol :", len(F), "triangles", {int(k): int((reg == k).sum()) for k in np.unique(reg)})
hx = relief(X[:, 0], X[:, 1])
def niveau(k, i): return P.LIT if k == VASE else float(hx[i]) + NIV.get(k, .13)
e = .8; nx = (relief(X[:, 0] - e, X[:, 1]) - relief(X[:, 0] + e, X[:, 1])) / (2 * e); nz = (relief(X[:, 0], X[:, 1] - e) - relief(X[:, 0], X[:, 1] + e)) / (2 * e); NN = np.stack([nx, np.ones(len(X)), nz], 1); NN /= np.linalg.norm(NN, axis=1)[:, None]
dalles = {}
def D(cx, cz):
	k = (int(min(5, (cx + C) / 200)), int(min(5, (cz + C) / 200)))
	return dalles.setdefault(k, (Maille(), {}))
ar = {}
for q, f in enumerate(F):
	M, vus = D(*c[q]); k = int(reg[q]); o = []
	for i in f:
		cl = (int(i), k)
		if cl not in vus: vus[cl] = M.k; M.p.append((X[i, 0], niveau(k, i), X[i, 1])); M.n.append(NN[i] if k != VASE else (0, 1, 0)); M.t.append((X[i, 0], X[i, 1])); M.t2.append((0, 0)); M.c.append((1, 1, 1, 1)); M.c0.append((k, 0, 0, 0)); M.k += 1
		o.append(vus[cl])
	a, b, d = X[f]; s = (b[0] - a[0]) * (d[1] - a[1]) - (b[1] - a[1]) * (d[0] - a[0]); M.i += [o[0], o[1], o[2]] if s > 0 else [o[0], o[2], o[1]]     # vu du dessus, sens horaire
	for i in range(3): p, r = int(f[i]), int(f[(i + 1) % 3]); ar.setdefault((min(p, r), max(p, r)), []).append(q)
nb = 0
for (p, r), l in ar.items():        # marches : bordures de granit et murs de quai
	if len(l) != 2: continue
	a, b = l; ka, kb = int(reg[a]), int(reg[b]); 
	if ka == kb: continue
	ya, yb = niveau(ka, p), niveau(kb, p)
	if abs(ya - yb) < .02: continue
	h_, b_ = (a, b) if ya > yb else (b, a); kh, kl = int(reg[h_]), int(reg[b_]); m = (X[p] + X[r]) / 2; v = X[r] - X[p]; w = np.array([-v[1], v[0]]); w = w / np.hypot(*w); w = w if w @ (c[b_] - m) > 0 else -w
	M, _ = D(*c[h_]); L = float(np.hypot(*v)); t0 = float(X[p] @ v / L); quai = kl == VASE; y = [niveau(kh, p), niveau(kh, r), niveau(kl, r), niveau(kl, p)]; q = [V(X[p][0], y[0], X[p][1]), V(X[r][0], y[1], X[r][1]), V(X[r][0], y[2], X[r][1]), V(X[p][0], y[3], X[p][1])]
	M.face(q, V(w[0], 0, w[1]), [(t0, y[0]), (t0 + L, y[1]), (t0 + L, y[2]), (t0, y[3])], (1, 0), (1, 1, 1), 1., 12 if quai else 13, 0, 0); 
	for z in range(4): M.c0[-1 - z] = (12 if quai else 13, 0, 0, 0)
	nb += 1
print("marches :", nb); os.makedirs(BRUT, exist_ok=True)
for (i, j), (M, _) in dalles.items(): M.ecrit("%s/sol_%d%d.bin" % (BRUT, i, j))
# --- Horizon : collines jusqu'à 2,6 km, accrochées au bord du carré
H = Maille(); r = [1, 1.12, 1.3, 1.55, 1.9, 2.4, 3.1, 4.3]; bord = [(-C + i * 50, -C) for i in range(24)] + [(C, -C + i * 50) for i in range(24)] + [(C - i * 50, C) for i in range(24)] + [(-C, C - i * 50) for i in range(24)]; m = len(bord)
for q in r:
	for k, (x, z) in enumerate(bord):
		f = min(1, (q - 1) / .9); L = math.hypot(x, z); ro = C * q * (1 - f) * (L / C) + C * q * f * 1.1; x, z = x / L * ro, z / L * ro; e = 4.
		h = float(relief(x, z)); dr = float(distance(points(x, z), P.axe_riv)) - P.LARG_RIV / 2; h = h + .13 if dr > 0 else -4.5
		n = nor([float(relief(x - e, z) - relief(x + e, z)), 2 * e, float(relief(x, z - e) - relief(x, z + e))]); H.p.append((x, h, z)); H.n.append(n); H.t.append((x, z)); H.t2.append((0, 0)); H.c.append((1, 1, 1, 1)); H.c0.append((HERBE, 0, 0, 0)); H.k += 1
for a in range(len(r) - 1):
	for k in range(m): i, j = a * m + k, a * m + (k + 1) % m; H.i += [i, i + m, j + m, i, j + m, j]
i0 = np.array(H.i).reshape(-1, 3); pp = np.array(H.p); g = np.cross(pp[i0[:, 1]] - pp[i0[:, 0]], pp[i0[:, 2]] - pp[i0[:, 0]]); i0[g[:, 1] > 0] = i0[g[:, 1] > 0][:, [0, 2, 1]]; H.i = i0.reshape(-1).tolist(); H.ecrit(BRUT + "/horizon.bin")
# --- Cartes
g1 = np.linspace(-C, C, 301); xx, zz = np.meshgrid(g1, g1); relief(xx.ravel(), zz.ravel()).reshape(301, 301).astype(np.float32).tofile(BRUT + "/hauteurs.raw")
def raster(g, N):
	from PIL import Image, ImageDraw
	S = 2; im = Image.new("L", (N * S, N * S), 0); d = ImageDraw.Draw(im); f = N * S / (2 * C)
	for q in (g.geoms if hasattr(g, "geoms") else [g]):
		if q.is_empty or q.geom_type != "Polygon": continue
		d.polygon([((x + C) * f, (z + C) * f) for x, z in q.exterior.coords], fill=255)
		for h in q.interiors: d.polygon([((x + C) * f, (z + C) * f) for x, z in h.coords], fill=0)
	return np.asarray(im).astype(np.float32) / 255
N = 1200; R_ = np.full((N, N), HERBE, np.uint8)
for k, g in prisz:
	if k != HERBE: a = raster(g, N); a = a.reshape(N, 2, N, 2).mean((1, 3)); R_[a > .5] = k
a = raster(jardv, N).reshape(N, 2, N, 2).mean((1, 3)); R_.tofile(BRUT + "/regions.raw")
N = 1024; px = 2 * C / (2 * N); red = lambda a: a.reshape(N, 2, N, 2).mean((1, 3))
ch = raster(P.chaussee, N) > .5; sd = (edt(ch).astype(np.float32) - edt(~ch).astype(np.float32)) * px; mu = raster(murs_, N) > .5; dm = edt(~mu) * px
lampes = json.load(open(PROJ + "/matieres_ville/semis.json"))["lampes"] if os.path.exists(PROJ + "/matieres_ville/semis.json") else []
L = np.zeros((N, N), np.float32); yy, xx = np.mgrid[0:N, 0:N]
for x, z, h in lampes:
	i, j = (x + C) / (2 * C) * N - .5, (z + C) / (2 * C) * N - .5; r = 22; x0, x1, y0, y1 = max(0, int(i - r)), min(N, int(i + r)), max(0, int(j - r)), min(N, int(j + r)); d2 = ((xx[y0:y1, x0:x1] - i) ** 2 + (yy[y0:y1, x0:x1] - j) ** 2) * (2 * C / N) ** 2; L[y0:y1, x0:x1] += np.clip(1 - np.sqrt(d2) / 24, 0, 1) ** 2 * h ** 3 / (d2 + h * h) ** 1.5
ve = np.clip(.5 + .5 * P._bruit(xx * 1.17, yy * 1.17, 1 / 23., 9) + .35 * P._bruit(xx * 1.17, yy * 1.17, 1 / 7., 11), 0, 1)
o = np.stack([red(np.clip(.5 + sd / 16, 0, 1)), red(np.clip(dm / 10, 0, 1)), np.clip(L, 0, 1), ve], -1); (o * 255 + .5).astype(np.uint8).tofile(BRUT + "/plan.raw"); print("cartes ok")

# --- Toits vus du dessus (ombres portées), et tas de gravats
import struct
def lit_bin(f):
	o = open(f, "rb").read(); n, ni = struct.unpack("<II", o[:8]); return np.frombuffer(o, np.float32, n * 3, 8).reshape(-1, 3), np.frombuffer(o, np.int32, ni, len(o) - ni * 4).reshape(-1, 3)
N = 1024; f = N / (2 * C); g1 = (np.arange(N) + .5) / f - C; xx, zz = np.meshgrid(g1, g1); T_ = np.concatenate([relief(xx[i:i + 128].ravel(), zz[i:i + 128].ravel()) for i in range(0, N, 128)]).reshape(N, N) - .3; T_[raster(riv, N).reshape(N, 2, N, 2).mean((1, 3)) > .5] = P.LIT
for nf in sorted(os.listdir(BRUT)):
	if not (nf.startswith("pate_") and nf.endswith("_1.bin")): continue
	X, I = lit_bin(BRUT + "/" + nf); q = X[I]; nn = np.abs(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])); q = q[nn[:, 1] > .02 * np.linalg.norm(nn, axis=1)]
	for t in q:
		x, y, z = (t[:, 0] + C) * f - .5, t[:, 1], (t[:, 2] + C) * f - .5; x0, x1, z0, z1 = max(0, int(x.min())), min(N - 1, int(x.max()) + 1), max(0, int(z.min())), min(N - 1, int(z.max()) + 1); d = (z[1] - z[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (z[0] - z[2])
		if abs(d) < 1e-6 or x1 < x0 or z1 < z0: continue
		i, j = np.meshgrid(np.arange(x0, x1 + 1), np.arange(z0, z1 + 1)); a = ((z[1] - z[2]) * (i - x[2]) + (x[2] - x[1]) * (j - z[2])) / d; b = ((z[2] - z[0]) * (i - x[2]) + (x[0] - x[2]) * (j - z[2])) / d; ok = (a > -.08) & (b > -.08) & (a + b < 1.08); h = a * y[0] + b * y[1] + (1 - a - b) * y[2]; w = T_[z0:z1 + 1, x0:x1 + 1]; w[ok] = np.maximum(w[ok], h[ok])
(np.sqrt(np.clip((T_ + 12) / 230, 0, 1)) * 255 + .5).astype(np.uint8).tofile(BRUT + "/toits.raw")
from scipy.ndimage import gaussian_filter
g = np.random.default_rng(3); im = []
for s in (3, 6, 12, 24): a = sum(gaussian_filter(g.normal(size=(256, 256)), s / 2 ** k, mode="wrap") * s / 2 ** k * .62 ** k for k in range(4)); a = np.argsort(np.argsort(a.ravel())).reshape(256, 256) / 65535.; im.append(a * .6 + .4 * (3 * a * a - 2 * a ** 3))
(np.stack(im, -1) * 255).astype(np.uint8).tofile(BRUT + "/bruit.raw")
def gravats(n, blocs, poutres):
	M = Maille(); r = np.random.default_rng(12); hf = lambda x, z: max(0., (1 - max(abs(x), abs(z)) ** 2.6)) * (.45 + .35 * math.sin(x * 3.1 + 1) * math.cos(z * 2.7) + .3 * float(P._bruit(np.array(x * 9.), np.array(z * 9.), .5, 3)))
	G = np.linspace(-1.08, 1.08, n + 1); pts = [[V(x + r.normal(0, .3 / n), hf(x, z) - .02, z + r.normal(0, .3 / n)) for x in G] for z in G]
	for i in range(n):
		for j in range(n):
			a, b, c, d = pts[i][j], pts[i + 1][j], pts[i + 1][j + 1], pts[i][j + 1]
			for t in ((a, b, c), (a, c, d)): M.pan(t, DEBRIS if r.random() < .8 else ARRACHE, (.95, .92, .88), 1, .75 + .25 * min(1, t[0][1] * 2), nor(np.cross(t[1] - t[0], t[2] - t[0]) * V(1, .3, 1)))
	for k in range(blocs):
		x, z = r.uniform(-.95, .95, 2); y = hf(x, z); s = r.uniform(.05, .16); co = int(r.choice([BRIQUE, PIERRE, ENDUIT, PIERRE, ARRACHE])); B = np.linalg.qr(r.normal(size=(3, 3)))[0]; t = V(s, s * 1.4 * r.uniform(.2, .5) , s * r.uniform(.6, 1.1)); K = Maille(); K.boite((0, 0, 0), (1, 1, 1), co, faces="xXyYzZ", crasse=.95)
		for q, nn, c0, uv in zip(K.p, K.n, K.c0, K.t): M.p.append(V(x, y + .03, z) + (B @ (q * t * V(1, 3.2, 1) * (1 + .25 * np.sin(q * 9 + k)))) * V(1, 1.6, 1)); M.n.append(B @ nn); M.t.append(uv); M.t2.append((0, 0)); M.c.append((.95, .92, .86, 1)); M.c0.append(c0)
		M.i += [i + M.k for i in K.i]; M.k += K.k
	for k in range(poutres):
		x, z = r.uniform(-.7, .7, 2); a, b = r.uniform(0, 6.3), r.uniform(.2, .9); L = r.uniform(.25, .5); d = V(math.cos(a) * math.cos(b), math.sin(b) * 1.6, math.sin(a) * math.cos(b)); p = V(x, hf(x, z) - .1, z); w = nor(np.cross(d, UP)) * .014; up = nor(np.cross(w, d)) * .05
		for s0, s1 in ((w + up, w - up), (w - up, -w - up), (-w - up, -w + up), (-w + up, w + up)): M.pan([p + s0, p + s1, p + d * L + s1, p + d * L + s0], BOIS, (.75, .62, .5), 1, .95)
	return M
gravats(9, 60, 12).ecrit(BRUT + "/gravats_0.bin"); gravats(4, 8, 2).ecrit(BRUT + "/gravats_1.bin"); print("gravats ok")
