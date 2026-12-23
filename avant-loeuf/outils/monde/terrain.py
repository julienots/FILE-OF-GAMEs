"""Relief et masques du monde. python3 outils/monde/terrain.py <dossier de sortie brut>
Trois grilles emboîtées : fine (0,25 m, 128 m), moyenne (1 m, 768 m), lointaine (16 m, 4096 m). Puis conv.gd en fait des .res."""
import sys, os
import numpy as np
from scipy.ndimage import gaussian_filter as gf, zoom
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
FIN = (-54., -74., .25, 513); MOY = (-384., -384., 1., 769); LOIN = (-2048., -2048., 16., 257)
EAU = -.62   # niveau de l'étang

def bruit(x, z, g=0):
	i, j = np.floor(x).astype(np.int64), np.floor(z).astype(np.int64); f, h = x - i, z - j
	def grad(a, b):
		n = (a * 374761393 + b * 668265263 + g * 1274126177) & 0xffffffff; n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff; n = (n ^ (n >> 16)) & 0xffff
		t = n * (2 * np.pi / 65536); return np.cos(t) * (x - a) + np.sin(t) * (z - b)
	u, v = f * f * f * (f * (f * 6 - 15) + 10), h * h * h * (h * (h * 6 - 15) + 10)
	return 1.5 * ((grad(i, j) * (1 - u) + grad(i + 1, j) * u) * (1 - v) + (grad(i, j + 1) * (1 - u) + grad(i + 1, j + 1) * u) * v)
def fbm(x, z, p, o=4, g=0):
	s = 0; a = 1; t = 0
	for k in range(o): s = s + a * bruit(x / p * 2 ** k + 17.3 * k, z / p * 2 ** k - 9.1 * k, g + k); t += a; a *= .5
	return s / t
def pas(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def boite(x, z, x0, x1, z0, z1): return np.hypot(np.maximum(np.maximum(x0 - x, x - x1), 0), np.maximum(np.maximum(z0 - z, z - z1), 0)) + np.minimum(np.maximum(np.maximum(x0 - x, x - x1), np.maximum(z0 - z, z - z1)), 0)
def seg(x, z, ax, az, bx, bz):
	t = np.clip(((x - ax) * (bx - ax) + (z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2), 0, 1); return np.hypot(x - ax - t * (bx - ax), z - az - t * (bz - az))
def poly(x, z, pts): return np.min([seg(x, z, *pts[k], *pts[k + 1]) for k in range(len(pts) - 1)], 0)

# Route : de la cour vers le sud. Même formule dans monde.gd (route_x).
def route_x(z): return 21.5 + pas(5, 70, z) * (7 * np.sin(z / 58.) + 3 * np.sin(z / 23. + 1.))
PTS = [(route_x(z), z) for z in np.arange(-22, 392, 6.)]
RAMES = [PTS, [(21.5, -22), (20, -32)], [(21.5, -13), (26, -9), (29.4, -8)], [(21.5, 6), (17, 4), (13, 3)], [(20, -32), (12, -30), (4, -24)]]
def d_route(x, z): return np.min([poly(x, z, r) for r in RAMES], 0)
def d_cour(x, z): return np.maximum(boite(x, z, 17, 28.5, -31, -7), 1.9 * np.hypot((x - 22.5) / 8.5, (z + 19) / 14.5) * 4 - 8.4) - 2.6 * fbm(x, z, 7, 4, 31)
def d_etang(x, z): a = np.arctan2(z - 90, x + 70); return np.hypot((x + 70) / 1.25, z - 90) - 15 - 1.8 * np.sin(3 * a + 1) - 1.1 * np.sin(5 * a)
def d_ble(x, z): return boite(x, z, -262, -30, -72, 58) + 1.6 * fbm(x, z, 14, 3, 51)      # < 0 dans le champ
def d_foret(x, z): return z + 84 + 10 * fbm(x, z, 60, 3, 61) - 26 * pas(60, 200, np.abs(x + 10))   # < 0 dans la forêt
PISTE = [(-30, -9.6), (-90, -4), (-160, -14), (-262, -10)]     # passage tassé dans le blé
def d_enclos(x, z): return boite(x, z, -13, 13, -10, 10)
def d_poulailler(x, z): return boite(x, z, -3.1, 3.1, -2.1, 2.1)

def base(x, z):
	r = np.hypot(x - 10, z + 10)
	h = fbm(x, z, 210, 4, 1) * 9 * pas(55, 230, r) + fbm(x, z, 60, 3, 5) * .9 * pas(30, 90, r)
	# Collines et crêtes de l'horizon, jamais de bord.
	c = np.abs(fbm(x, z, 900, 5, 9)); h = h + pas(300, 900, r) * (18 + 95 * (c + .32 * fbm(x, z, 420, 4, 12))) + pas(1100, 1900, r) * 45
	h = h + 5 * pas(-70, -240, z) * (1 - pas(300, 600, r))
	e = d_etang(x, z)
	h = h * pas(4, 45, e) + pas(14, 0, e) * -.12 - 1.55 * pas(1.5, -8, e)   # cuvette
	return h

def relief(x, z, fin):
	h = base(x, z); d = d_route(x, z)
	c = np.abs(x) < 400
	h = np.where(c, h + (.10 * pas(3.2, 1.6, d) - .20 * np.exp(-((d - 4.2) / .8) ** 2) * pas(-2, 14, z) + 0), h) if not fin else h + .10 * pas(3.2, 1.6, d) * pas(-4, 10, z) - .20 * np.exp(-((d - 4.2) / .8) ** 2) * pas(12, 26, z) * pas(1, 5, np.abs(z - 4) + np.maximum(x - 20, 0) * 9)
	if fin:
		o = pas(1.2, .3, np.maximum(d_enclos(x, z), 0) / 1.0) ; po = d_poulailler(x, z)
		h = h + fbm(x, z, 3.2, 3, 21) * .035 + fbm(x, z, .8, 2, 25) * .014
		# Ornières de roues, 1,5 m d'écart, qui ondulent
		w = d + .10 * fbm(x, z, 6, 2, 41); h = h - .065 * np.exp(-((w - .76) / .17) ** 2) + .022 * np.exp(-((w - 1.08) / .13) ** 2) + .02 * np.exp(-((w - .45) / .15) ** 2)
		# Cour : flaques en creux
		h = h - .06 * pas(.15, .55, fbm(x, z, 4.5, 2, 43)) * pas(1.5, -2, d_cour(x, z))
		# Terre grattée par les poules : petites cuvettes au bourrelet, autour du poulailler et sous le pommier
		g = np.random.default_rng(4)
		for k in range(150):
			a, b = g.uniform(-12, 12), g.uniform(-9.2, 9.2)
			if max(abs(a) - 3.2, abs(b) - 2.2) < .25: continue
			r = g.uniform(.13, .30); p = np.hypot(x - a, z - b); h = h - g.uniform(.018, .045) * np.exp(-(p / r) ** 2) + .010 * np.exp(-((p - 1.5 * r) / (.35 * r)) ** 2)
		p = np.hypot((x - 7.5) / 1.15, z - 5) + .05 * fbm(x, z, .6, 2, 47); h = h - .17 * pas(.85, .12, p) + .055 * np.exp(-((p - .98) / .16) ** 2)     # bain de poussière
		h = np.where(po < 0, np.minimum(h, 0) * .6 - .02, h - .02 * pas(.8, 0, po))         # sous le poulailler : tassé, jamais plus haut que 0
		h = h - .05 * np.exp(-(((x + 11.4) / .34) ** 2 + ((z + 10) / .55) ** 2))           # le trou du renard : terre creusée
	return h

def grille(g):
	x0, z0, p, n = g; return np.meshgrid(x0 + np.arange(n) * p, z0 + np.arange(n) * p)

xl, zl = grille(LOIN); hl = relief(xl, zl, False)
xm, zm = grille(MOY); hm = relief(xm, zm, False)
def bilin(h, g, x, z):
	x0, z0, p, n = g; u, v = (x - x0) / p, (z - z0) / p; i, j = np.clip(np.floor(u).astype(int), 0, n - 2), np.clip(np.floor(v).astype(int), 0, n - 2); f, k = u - i, v - j
	return (h[j, i] * (1 - f) + h[j, i + 1] * f) * (1 - k) + (h[j + 1, i] * (1 - f) + h[j + 1, i + 1] * f) * k
def bord(x, z, g, l): x0, z0, p, n = g; w = p * (n - 1); return pas(0, l, np.minimum(np.minimum(x - x0, x0 + w - x), np.minimum(z - z0, z0 + w - z)))
b = bord(xm, zm, MOY, 40); hm = hm * b + bilin(hl, LOIN, xm, zm) * (1 - b)
xf, zf = grille(FIN); hf = relief(xf, zf, True); b = bord(xf, zf, FIN, 8); hf = hf * b + bilin(hm, MOY, xf, zf) * (1 - b)
for n, h in (('fin', hf), ('moy', hm), ('loin', hl)): h.astype('<f4').tofile(f'{OUT}/h_{n}.bin'); print(n, h.min(), h.max())

# Masques. fin_a : terre, boue, paille, chemin. fin_b : hauteur d'herbe, densité, humidité, fleurs. moy : forêt, blé, hauteur d'herbe, chemin.
def masque_fin(N=1024):
	x0, z0, p, n = FIN; w = p * (n - 1); q = x0 + (np.arange(N) + .5) / N * w, z0 + (np.arange(N) + .5) / N * w; x, z = np.meshgrid(*q)
	n1, n2, n3 = fbm(x, z, 4, 4, 71), fbm(x, z, 1.1, 3, 75), fbm(x, z, 9, 3, 79)
	e, po, r, c = d_enclos(x, z), d_poulailler(x, z), d_route(x, z), d_cour(x, z)
	pm = np.hypot(x + 8.5, z - 5.5)
	usure = pas(9.5, 1.5, np.maximum(po, 0) + 3.2 * n1) ; usure = np.maximum(usure, .95 * pas(2.6, .8, np.hypot(x - 7.5, z - 5) + .7 * n1)); usure = np.maximum(usure, .8 * pas(1.7, .3, poly(x, z, [(-1.2, 2), (3.5, 5.5), (7.5, 5), (13, 3)]) + n1))
	usure = np.maximum(usure, .8 * pas(1.5, .3, poly(x, z, [(-3, -3), (-8, -8), (-11.4, -10)]) + n1)); usure = np.maximum(usure, .75 * pas(1.3, .2, np.hypot(x + 3, z - 6.5) + n1)); usure *= pas(.6, -.4, e)
	usure = np.maximum(usure, .55 * pas(.5, 0, np.abs(e + .35) + .5 * n2) * pas(-1.2, .5, n1 * 3) * pas(1, 0, e))
	usure = np.maximum(usure, .85 * pas(1, .2, np.hypot((x + 11.4) / .8, z + 10.3) + .4 * n2))
	rue = pas(2.1, 1.0, r + .7 * n1); milieu = pas(.42, .15, r + .35 * n2) * pas(8, 20, z); cour = pas(1.0, -1.2, c + 1.0 * n2)
	mur = np.minimum(boite(x, z, 30, 38, -15, -1), boite(x, z, 12, 28, -43, -33)); pied = pas(1.1, .1, np.maximum(mur, 0) + .5 * n1)
	terre = np.maximum.reduce([usure, .8 * pas(3.0, 1.7, r + .9 * n1), cour, .8 * pied]) * (1 - .85 * milieu)
	boue = np.maximum(cour * pas(.05, .5, n3 + .4 * n1 + .25), np.maximum(.9 * np.exp(-((r - .76) / .30) ** 2) * pas(-.35, .2, n3) * pas(60, 0, z), .55 * usure * pas(.12, .5, n3 + .5 * n1)))
	boue = np.maximum(boue, .9 * pas(1.2, .3, np.hypot(x + 3, z - 6.5) + .5 * n2) * .8) * (1 - milieu) * pas(-.05, .15, po + .3)
	pa = np.maximum.reduce([.95 * pas(2.3, .2, np.hypot(np.maximum(np.abs(x) - 1.6, 0) * .9, z - 3.0) + 1.0 * n1), .62 * pas(3.2, .4, np.maximum(po, 0) + 1.6 * n1) * pas(-.25, .25, n2 + .1), .9 * pas(3.4, .5, np.hypot((x - 20) / 1.6, z + 32) + 1.5 * n1), .5 * pas(1.6, .4, np.hypot(x - 3.5, z - 5.5) + n1), .5 * pas(2.4, .6, np.hypot(x - 10.2, z + 7.2) + n1)])
	pa = np.maximum(pa, .5 * pas(.05, -.3, po) * pas(0, .4, n2 + .2)) * (1 - .55 * boue)
	ch = np.maximum(rue * .85 * pas(-5, 6, z), cour * .45 * pas(-.1, .35, -n3 + .3 * n2)) * (1 - milieu)
	A = np.stack([terre, boue, pa, ch], -1)
	haut = .20 + .22 * pas(-.2, .5, n3) + .35 * pas(3, 12, e) * pas(2.5, 7, r) * pas(1, 5, mur) * (1 - pas(8, 2, c))
	haut = np.maximum(haut * np.where(e < 0, .75, 1), .72 * pas(.55, .12, np.abs(e - .12)) * pas(-.6, .2, n1 + .3 * n3 + .3)); haut = np.maximum(haut, .6 * pas(.8, .2, mur) * pas(-.2, .3, n1 + .15)); haut = haut * (1 - .5 * milieu)
	haut = np.maximum(haut, .42 * pas(.5, .1, np.abs(pm - .35)))
	dens = np.clip(1 - 1.35 * np.maximum.reduce([terre * .95, boue, pa * .8, ch]) + .5 * n2 * terre, 0, 1) * pas(-.05, .1, np.maximum(po, -1) + .0) * pas(-.02, .12, mur)
	hum = np.clip(boue * pas(.0, .5, n3 + .5 * n1 + .1), 0, 1); fl = pas(.0, .5, fbm(x, z, 7, 3, 91)) * (1 - terre)
	return A, np.stack([haut, dens, hum, fl], -1)
def masque_moy(N=1024):
	x0, z0, p, n = MOY; w = p * (n - 1); q = x0 + (np.arange(N) + .5) / N * w; x, z = np.meshgrid(q, q); n1 = fbm(x, z, 22, 4, 81)
	fo = pas(3, -5, d_foret(x, z)); bl = pas(.7, -.7, d_ble(x, z)) * pas(.55, 1.1, poly(x, z, PISTE) + .25 * n1) * (1 - fo); et = d_etang(x, z); r = d_route(x, z)
	haut = np.clip(.52 + .45 * n1, .2, .95) * (1 - .45 * fo) * pas(1.5, 5, r); haut = np.where(et < 6, np.maximum(haut, .8), haut) * pas(-1.5, .5, et)
	haut = haut * (.45 + .55 * pas(20, 60, np.hypot(x - 12, z + 8)))
	return np.stack([fo, bl, haut, pas(2.6, 1.2, r + .6 * n1)], -1)
def masque_loin(N=1024):
	# Bocage à perte de vue : parcelles aux couleurs de cultures, haies sombres, bois. RVB linéaire * 4, A = arbres.
	x0, z0, p, n = LOIN; w = p * (n - 1); q = x0 + (np.arange(N) + .5) / N * w; x, z = np.meshgrid(q, q); g = np.random.default_rng(12)
	xx, zz = x + 34 * fbm(x, z, 260, 2, 101), z + 34 * fbm(x, z, 260, 2, 105); c, s = np.cos(.3), np.sin(.3); u, v = (xx * c + zz * s) / 190, (-xx * s + zz * c) / 130
	pts = np.stack(np.meshgrid(np.arange(-20, 21), np.arange(-22, 23)), -1).reshape(-1, 2) + g.uniform(-.36, .36, (41 * 45, 2)); from scipy.spatial import cKDTree
	d, i = cKDTree(pts).query(np.stack([u, v], -1).reshape(-1, 2), 2); i0 = i[:, 0].reshape(N, N); bordure = ((d[:, 1] - d[:, 0]) * 140).reshape(N, N)
	T = np.array([[.105, .125, .030], [.085, .115, .028], [.33, .235, .085], [.30, .22, .09], [.13, .135, .04], [.17, .115, .06], [.075, .10, .03], [.24, .20, .07]]); col = T[g.integers(0, 8, len(pts))[i0]] * g.uniform(.85, 1.15, len(pts))[i0][..., None]
	col *= (1 + .22 * fbm(x, z, 70, 3, 111) + .05 * np.sin(u * 190 / 6 * 2 * np.pi / 3) * pas(60, 20, 0 * x))[..., None]
	arbre = np.maximum(pas(9, 5, bordure) * (g.uniform(0, 1, len(pts))[i0] > .25), pas(.10, .16, fbm(x, z, 420, 4, 121))); r = np.hypot(x, z); arbre = np.maximum(arbre * pas(330, 380, r), pas(4, -6, d_foret(x, z)) * pas(560, 430, r))
	bois = np.array([.030, .042, .013]) * (1 + .5 * fbm(x, z, 26, 2, 131))[..., None]; col = col * (1 - arbre[..., None]) + bois * arbre[..., None]
	return np.concatenate([np.clip(col * 2.5, 0, 1) ** .5, arbre[..., None]], -1)
def bruits(N=256):
	# Quatre bruits raccordables (R doux, V moyen, B fin, A large) pour casser les répétitions.
	g = np.random.default_rng(3); r = []
	for s in (14, 6, 2, 30):
		a = gf(g.normal(size=(N, N)), s, mode='wrap'); a = a.argsort(axis=None).argsort().reshape(N, N) / (N * N); r.append(a)
	return np.stack(r, -1)
A, B = masque_fin(); C = masque_moy()
q8 = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)
for n, a in (('fin_a', A), ('fin_b', B), ('moy', C), ('loin', masque_loin()), ('bruit', bruits())): q8(a).tofile(f'{OUT}/m_{n}.bin')
if len(sys.argv) > 2:
	from PIL import Image
	v = lambda a: Image.fromarray(q8(a)); S = Image.new('RGB', (2048, 2048))
	S.paste(v(A[..., [2, 0, 1]]), (0, 0)); S.paste(v(B[..., [0, 1, 2]]), (1024, 0)); S.paste(v(C[..., :3]), (0, 1024)); S.paste(v(np.repeat(((zoom(hf[:512, :512], 2, order=1) + .3) / .5)[..., None], 3, 2)), (1024, 1024)); S.save(sys.argv[2])
