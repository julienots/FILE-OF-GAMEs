"""Matières du monde : télécharge les textures Poly Haven (CC0), fabrique la paille, empile les tableaux de couches.
python3 outils/monde/textures.py <dossier de téléchargement> <projet>
matieres/sol_col.jpg   8 couches 1024 : herbe, terre, boue, paille, chemin, foret, labour, chaume (couleur)
matieres/sol_nor.webp  relief : R,G pente, B hauteur
matieres/bati_col.jpg  16 couches (voir BATI) ; matieres/bati_nor.webp : R,G pente, B rugosité"""
import sys, os, json, subprocess
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf, map_coordinates

DL, PROJ = sys.argv[1], sys.argv[2]
S = 1024
SOL = ['forrest_ground_01', 'brown_mud_dry', 'brown_mud_03', '=paille', 'rocky_trail', 'leaves_forest_ground', 'farm_soil', 'withered_grass']
BATI = ['weathered_brown_planks/', 'old_planks_02', 'blue_painted_planks/', 'weathered_planks', 'clay_roof_tiles_03', 'old_stone_wall', 'medieval_blocks_06',
	'worn_corrugated_iron', 'rusty_metal_02', 'rust_coarse_01', '=paille', 'bark_willow', '=foin', 'hessian_230', 'random_bricks_thick', '=bout']

def telecharge(i):
	d = json.loads(subprocess.run(['curl', '-s', f'https://api.polyhaven.com/files/{i}'], capture_output=True).stdout)
	for k, s in (('Diffuse', 'diff'), ('nor_gl', 'nor'), ('Displacement', 'disp'), ('Rough', 'rough'), ('AO', 'ao')):
		f = d[k]['1k']; o = f'{DL}/{i}_{s}.' + ('jpg' if 'jpg' in f else 'png')
		if not os.path.exists(o):
			subprocess.run(['curl', '-s', '-o', o, (f.get('jpg') or f['png'])['url']], check=True)

def lit(i, s, mode):
	p = f'{DL}/{i}_{s}.jpg'
	if not os.path.exists(p): p = p[:-3] + 'png'
	m = Image.open(p)
	if mode == 'L' and m.mode.startswith('I'):
		a = np.asarray(m).astype(np.float32); return a / max(a.max(), 1)
	return np.asarray(m.convert(mode).resize((S, S), Image.LANCZOS)).astype(np.float32) / 255

def brins(graine, n, long, large, sens=None, teintes=None, os_=2):
	"""Tapis de brins de paille, raccordable : couleur, normale, hauteur, occlusion. Tampon de profondeur en numpy."""
	r = np.random.default_rng(graine); N = S * os_
	col = np.zeros((N, N, 3), np.float32) + np.array([.17, .125, .07]); z = np.full((N, N), -1., np.float32); nx = np.zeros((N, N), np.float32); ny = nx.copy()
	T = np.array(teintes or [[.86, .70, .40], [.78, .62, .36], [.93, .80, .52], [.66, .50, .28], [.72, .60, .42], [.55, .43, .27], [.82, .72, .50]])
	for k in range(n):
		f = k / n
		L = r.uniform(*long) * N; w = r.uniform(*large) * N * .5
		a = r.uniform(0, np.pi) if sens is None else r.normal(sens, .28)
		cx, cy = r.uniform(0, N, 2); ca, sa = np.cos(a), np.sin(a)
		courbe = r.normal(0, .10) * L
		m = int(L / 2 + w + abs(courbe) + 3); ex = int(abs(ca) * L / 2 + abs(sa) * w + abs(courbe) + 3); ey = int(abs(sa) * L / 2 + abs(ca) * w + abs(courbe) + 3)
		X, Y = np.meshgrid(np.arange(-ex, ex + 1), np.arange(-ey, ey + 1)); u = X * ca + Y * sa; v = -X * sa + Y * ca
		t = u / (L / 2); v = v - courbe * (t * t - .4)
		ww = w * (1 - .25 * np.abs(t)); ok = (np.abs(t) < 1) & (np.abs(v) < ww)
		if not ok.any(): continue
		s = (v / ww)[ok]; tt = t[ok]
		haut = f * .75 + r.uniform(-.02, .1) + r.normal(0, .06) * tt + .10 * np.sqrt(np.maximum(0, 1 - s * s)) * w / (.004 * N)
		iy = (Y[ok] + int(cy)) % N; ix = (X[ok] + int(cx)) % N
		b = haut > z[iy, ix]; iy, ix, s, tt = iy[b], ix[b], s[b], tt[b]
		z[iy, ix] = haut[b]
		c = T[r.integers(len(T))] * r.uniform(.72, 1.08)
		fib = 1 + .10 * np.sin(s * 9 + r.uniform(0, 6)) + .06 * np.sin(s * 23 + tt * 3) - .16 * s * s
		nd = np.abs(((tt * L / (.055 * N) + r.uniform(0, 1)) % 1) - .5) < .035
		c = c[None] * (fib * np.where(nd, .72, 1))[:, None] * (.78 + .22 * f)
		col[iy, ix] = c
		pl = .85 * s / np.sqrt(1.15 - s * s)
		nx[iy, ix] = -sa * pl; ny[iy, ix] = ca * pl
	z = np.maximum(z, 0)
	occ = np.clip(1 - 2.6 * np.maximum(0, gf(z, 7 * os_, mode='wrap') - z), .25, 1) * np.clip(1 - 1.4 * np.maximum(0, gf(z, 2.5 * os_, mode='wrap') - z), .4, 1)
	col *= occ[..., None]
	red = lambda a: a.reshape(S, os_, S, os_, *a.shape[2:]).mean((1, 3))
	nx, ny = red(nx), red(ny); q = 1 / np.sqrt(1 + nx * nx + ny * ny)
	nor = np.stack([.5 + .5 * nx * q, .5 - .5 * ny * q], -1)
	return np.clip(red(col), 0, 1), nor, np.clip(red(z), 0, 1), np.full((S, S), .74)

def bout():
	# Bout de bois scié : cernes, fentes rayonnantes, aubier clair, écorce au bord.
	y, x = np.mgrid[0:S, 0:S] / S * 2 - 1; r = np.random.default_rng(2); b = gf(r.normal(size=(S, S)), 60, mode='wrap'); b /= b.std(); f = gf(r.normal(size=(S, S)), (2, 2), mode='wrap'); f /= f.std()
	d = np.hypot(x + .06, y - .04) * (1 + .035 * b); a = np.arctan2(y - .04, x + .06); an = .5 + .5 * np.sin(d ** .85 * 120 + b * 1.2)
	c = np.array([.60, .47, .32]) * (1 - .30 * an[..., None] * (.6 + .4 * d[..., None])) * (1 + .05 * f[..., None]) * (.80 + .28 * d[..., None]); fe = np.zeros((S, S))
	for t in r.uniform(-np.pi, np.pi, 11): fe = np.maximum(fe, np.exp(-(np.angle(np.exp(1j * (a - t - .05 * b))) * d / .008) ** 2) * (d < r.uniform(.4, 1)))
	c *= (1 - .75 * fe)[..., None]; e = np.clip((d - .90) / .04, 0, 1)[..., None]; c = c * (1 - e) + np.array([.17, .12, .08]) * e; c *= np.array([.92, .90, .88]); h = an * .3 - fe; gy, gx = np.gradient(gf(h, 1.5)); 
	return np.clip(c, 0, 1), np.stack([.5 - gx * 3, .5 + gy * 3], -1).clip(0, 1), h * 0 + .5, np.full((S, S), .85)
def grillage(chemin, N=512, n=8):
	# Grillage à poules : mailles hexagonales torsadées, 0,4 m par carreau, alpha adouci pour les mipmaps.
	Q = N * 2; y, x = np.mgrid[0:Q, 0:Q] / Q; w = 1 / n; h = 1 / (n * .75) ; h = 1 / round(1 / h); best = np.full((Q, Q), 9.); to = np.zeros((Q, Q))
	def s(ax, ay, bx, by, torsade):
		nonlocal best, to
		for ox in (-1, 0, 1):
			for oy in (-1, 0, 1):
				px, py = x - ax - ox, y - ay - oy; dx, dy = bx - ax, by - ay; t = np.clip((px * dx + py * dy) / (dx * dx + dy * dy), 0, 1); d = np.hypot(px - t * dx, py - t * dy); L = np.hypot(dx, dy)
				if torsade: lat = (px * dy - py * dx) / L; d = np.minimum(np.abs(lat - .0022 * np.sin(t * 14)), np.abs(lat + .0022 * np.sin(t * 14))) + np.where((t <= 0) | (t >= 1), 9, 0)
				m = d < best; best[m] = d[m]; to[m] = np.sin(t * 14)[m] if torsade else 0
	m = round(1 / h)
	for j in range(m):
		for i in range(n):
			cx = (i + .5 * (j % 2)) * w; y0 = j * h; s(cx, y0 + h * .30, cx, y0 + h * .72, True); s(cx, y0 + h * .72, cx + w / 2, y0 + h * 1.30, False); s(cx, y0 + h * .72, cx - w / 2, y0 + h * 1.30, False)
	a = np.clip((.0036 - best) / .0016, 0, 1); g = .62 + .25 * np.clip(1 - best / .0034, 0, 1) + .1 * to; r = gf(np.random.default_rng(1).normal(size=(Q, Q)), 30, mode='wrap'); r = np.clip(r / r.std() * .4 + .15, 0, 1)[..., None]
	c = g[..., None] * (np.array([.62, .63, .62]) * (1 - r) + np.array([.42, .27, .17]) * r); im = np.concatenate([c, a[..., None]], -1); Image.fromarray((im * 255).astype(np.uint8)).resize((N, N), Image.BOX).save(chemin)
def couche(nom):
	if nom == '=paille': return brins(5, 7000, (.07, .30), (.0038, .0072))
	if nom == '=foin': return brins(9, 14000, (.05, .22), (.0022, .0050), 0.0, [[.72, .62, .36], [.62, .56, .32], [.80, .68, .42], [.55, .50, .30], [.68, .55, .33]])
	if nom == '=bout': return bout()
	tourne = nom.endswith('/'); i = nom.rstrip('/'); telecharge(i)
	c, n, h, o, ro = lit(i, 'diff', 'RGB'), lit(i, 'nor', 'RGB')[..., :2], lit(i, 'disp', 'L'), lit(i, 'ao', 'L'), lit(i, 'rough', 'L')
	c = c * (.45 + .55 * o[..., None])
	if tourne:   # lames horizontales -> verticales (quart de tour antihoraire), pentes tournées de même
		c, h, ro = (np.rot90(a) for a in (c, h, ro)); n = np.rot90(n); n = np.stack([1 - n[..., 1], n[..., 0]], -1)
	lo, hi = np.percentile(h, 1), np.percentile(h, 99)
	return c, n, np.clip((h - lo) / max(hi - lo, 1e-4), 0, 1), ro

def empile(noms, base, cols, tiers):
	L = len(noms); W, H = cols, L // cols
	A = np.zeros((H * S, W * S, 3), np.float32); B = A.copy(); moy = []
	for k, nom in enumerate(noms):
		c, n, h, ro = couche(nom); y, x = k // cols * S, k % cols * S
		A[y:y + S, x:x + S] = c; B[y:y + S, x:x + S, :2] = n; B[y:y + S, x:x + S, 2] = h if tiers == 'hauteur' else ro
		moy.append([round(float(v), 4) for v in (c ** 2.2).mean((0, 1))]); print(k, nom, moy[-1])
	im = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
	im(A).save(f'{PROJ}/matieres/{base}_col.jpg', quality=90, subsampling=0); im(B).save(f'{PROJ}/matieres/{base}_nor.webp', quality=88, method=4)

if __name__ == '__main__':
	os.makedirs(PROJ + '/matieres', exist_ok=True)
	grillage(PROJ + '/matieres/grillage.png')
	if 'sol' in sys.argv or len(sys.argv) < 4: empile(SOL, 'sol', 4, 'hauteur')
	empile(BATI, 'bati', 4, 'rugosite')
