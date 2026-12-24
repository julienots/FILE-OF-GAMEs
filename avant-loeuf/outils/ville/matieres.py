"""Matières de la ville : télécharge les textures Poly Haven (CC0), compose la pierre de taille, le zinc et le métal peint, empile en tableaux.
python3 outils/ville/matieres.py <téléchargements> <projet> [mur] [sol]
mur_col.jpg (4 x 4 couches 1024) et mur_nor.webp (R,V pente, B rugosité) ; sol_col.jpg (4 x 3) et sol_nor.webp (R,V pente, B hauteur)."""
import sys, os, json, subprocess
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf
DL, PROJ = sys.argv[1], sys.argv[2]; S = 1024
MUR = ['=pierre', 'beige_wall_002', 'worn_mossy_plasterwall', 'rustic_stone_wall', 'factory_brick', 'concrete_wall_008', 'roof_09', 'roof_slates_03', '=zinc', 'worn_corrugated_iron', '=metal', 'weathered_planks', '=lisse', 'rubble', 'herringbone_parquet', 'broken_brick_wall']
SOL = ['asphalt_02', 'cobblestone_floor_07', 'concrete_pavement', 'large_grey_tiles', 'gravel_floor_02', 'sparse_grass', 'dirt_floor', 'gravel_stones', 'stone_block_wall', 'brown_mud_03', 'concrete_debris', 'granite_tile_03']
def telecharge(i):
	d = json.loads(subprocess.run(['curl', '-s', f'https://api.polyhaven.com/files/{i}'], capture_output=True).stdout)
	for k, s in (('Diffuse', 'diff'), ('nor_gl', 'nor'), ('Displacement', 'disp'), ('Rough', 'rough'), ('AO', 'ao')):
		if k not in d: continue
		f = d[k]['1k']; o = f'{DL}/{i}_{s}.' + ('jpg' if 'jpg' in f else 'png')
		if not os.path.exists(o): subprocess.run(['curl', '-s', '-o', o, (f.get('jpg') or f['png'])['url']], check=True)
def lit(i, s, mode):
	p = f'{DL}/{i}_{s}.jpg'
	if not os.path.exists(p): p = p[:-3] + 'png'
	if not os.path.exists(p): return np.full((S, S) if mode == 'L' else (S, S, 3), 1., np.float32)
	m = Image.open(p)
	if mode == 'L' and m.mode.startswith('I'): a = np.asarray(m).astype(np.float32); return a / max(a.max(), 1)
	return np.asarray(m.convert(mode).resize((S, S), Image.LANCZOS)).astype(np.float32) / 255
def bruit(g, s): a = gf(np.random.default_rng(g).normal(size=(S, S)).astype(np.float32), s, mode='wrap'); return a / a.std()
def pente(h, f): gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2; gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2; nx, ny = -gx * f, gy * f; q = 1 / np.sqrt(1 + nx * nx + ny * ny); return np.stack([.5 + .5 * nx * q, .5 + .5 * ny * q], -1)
def brut(i):
	telecharge(i); c, n, h, o, r = lit(i, 'diff', 'RGB'), lit(i, 'nor', 'RGB')[..., :2], lit(i, 'disp', 'L'), lit(i, 'ao', 'L'), lit(i, 'rough', 'L'); c = c * (.5 + .5 * o[..., None]); a, b = np.percentile(h, 1), np.percentile(h, 99); return c, n, np.clip((h - a) / max(b - a, 1e-4), 0, 1), r
def moyenne(c, m): return np.clip(c * (np.array(m) / np.maximum(c.mean((0, 1)), .02)), 0, 1)
y, x = np.mgrid[0:S, 0:S].astype(np.float32) / S
def pierre():
	"""Pierre de taille : 8 assises de 36 cm, joints creux fins, blocs de tons voisins, coulures et épaufrures."""
	c, n, h, r = brut('beige_wall_001'); c2, n2, h2, _ = brut('sandstone_blocks_08'); g = np.random.default_rng(4); H = np.zeros((S, S), np.float32); T = np.ones((S, S, 3), np.float32); A = 8; J = np.zeros((S, S), np.float32)
	b, b2, b3 = bruit(1, 1.2), bruit(2, 5), bruit(3, 40)
	for a in range(A):
		k = 4 if a % 2 else 3; w = g.dirichlet(np.full(k, 30.)); e = np.cumsum(w) + (.5 / k if a % 2 else .11 * g.random()); m = (y * A).astype(int) == a; fy = y * A - a
		for j in range(k):
			x0, l = e[j - 1] if j else e[-1] - 1, w[j]; fx = (x - x0) % 1; q = m & (fx < l); dx = np.minimum(fx, l - fx) * 2.88; dy = np.minimum(fy, 1 - fy) * .36; d = np.minimum(dx, dy) + .0016 * b2 + .0008 * b
			J[q] = np.clip((d[q] - .003) / .007, 0, 1); t = g.normal(1, .045); T[q] = [t * g.normal(1, .012), t, t * g.normal(1, .02)]; H[q] = g.normal(0, .12)
	usure = np.clip(b3 * .5 + .2, 0, 1); H = H + J * 1.6 + .10 * b * (.4 + usure) + .12 * b2 * usure
	co = moyenne(c, (.80, .755, .67)) * T * (.93 + .07 * J[..., None]) * (1 - .32 * (1 - J[..., None])) * (1 + .022 * b[..., None] + .02 * b3[..., None]); gris = np.clip(gf(np.random.default_rng(8).normal(size=(S, S)), (60, 6), mode='wrap') * 26, 0, 1)[..., None]; co = co * (1 - .10 * gris)
	return co, pente(H, 1.5), H, .78 + .06 * b3 * .3
def zinc():
	"""Zinc à tasseaux : joints debout tous les 60 cm, plaques de 2 m, patine, traces."""
	b, b2, v = bruit(11, 3), bruit(12, 50), gf(np.random.default_rng(13).normal(size=(S, S)), (70, 2.5), mode='wrap'); v = v / v.std(); fx = (x * 4) % 1; d = np.minimum(fx, 1 - fx) * .6; j = np.clip(1 - d / .022, 0, 1) ** .5; ly = (y + .5 * ((x * 4).astype(int) % 2) * .37) % .5; k = np.clip(1 - np.abs(ly - .25) / .004, 0, 1)
	g = np.random.default_rng(5).normal(1, .035, (4, 1)); t = g[(x * 4).astype(int) % 4, 0]; h = j * 5 + k * .7 + .10 * b2 + .03 * b; c = np.array([.58, .62, .665]) * (t * (1 + .05 * b2 * .6 + .035 * v + .012 * b - .28 * np.exp(-((d - .028) / .012) ** 2) - .15 * k))[..., None]; o = np.clip(b2 * .35 + v * .2 - .25, 0, 1)[..., None]; c = c * (1 - .18 * o) + np.array([.80, .82, .82]) * .10 * np.clip(v - .8, 0, 1)[..., None]
	return np.clip(c, 0, 1), pente(h, 1.3), h, .46 + .10 * np.clip(b2 * .5 + .3, 0, 1)
def metal():
	c, n, h, r = brut('rusty_metal_02'); b, b2 = bruit(21, 2), bruit(22, 45); e = np.clip((b2 + b * .25 - 1.25) * 3, 0, 1)[..., None]; p = np.ones((S, S, 3)) * (.80 + .02 * b[..., None] + .03 * b2[..., None]); return p * (1 - e) + c * e, pente(b * .06 - e[..., 0] * .6, 1.), h, .42 + .4 * e[..., 0]
def lisse():
	"""Pierre lisse des moulures : grain fin, coulures sombres sous les saillies."""
	c, n, h, r = brut('beige_wall_001'); b, b2, v = bruit(31, 1.1), bruit(32, 30), gf(np.random.default_rng(33).normal(size=(S, S)), (50, 5), mode='wrap'); v = v / v.std(); co = moyenne(c, (.80, .76, .68)) * (1 + .02 * b + .03 * b2 - .055 * np.clip(v, 0, 3))[..., None]; return co, pente(b * .12 + b2 * .05, 1.4), h, .8 + 0 * b
def couche(n):
	if n[0] == '=': return {'pierre': pierre, 'zinc': zinc, 'metal': metal, 'lisse': lisse}[n[1:]]()
	c, no, h, r = brut(n); m = {'beige_wall_002': (.80, .77, .70), 'worn_mossy_plasterwall': (.72, .69, .60), 'factory_brick': (.60, .40, .32), 'concrete_wall_008': (.70, .69, .65), 'roof_09': (.58, .40, .31), 'roof_slates_03': (.37, .40, .44), 'rubble': (.60, .55, .50), 'sparse_grass': (.30, .33, .17), 'rustic_stone_wall': (.66, .60, .49), 'cobblestone_floor_07': (.42, .415, .40), 'concrete_pavement': (.56, .545, .52), 'large_grey_tiles': (.58, .565, .52), 'dirt_floor': (.52, .43, .33), 'asphalt_02': (.32, .32, .325), 'gravel_floor_02': (.66, .62, .54), 'stone_block_wall': (.52, .49, .43), 'granite_tile_03': (.55, .54, .52), 'gravel_stones': (.38, .36, .34), 'concrete_debris': (.58, .53, .48)}.get(n)
	return (moyenne(c, m) if m else c), no, h, r
def empile(noms, base, cols, tiers):
	W, H = cols, len(noms) // cols; A = np.zeros((H * S, W * S, 3), np.float32); B = A.copy()
	for k, n in enumerate(noms):
		c, no, h, r = couche(n); j, i = k // cols * S, k % cols * S; A[j:j + S, i:i + S] = np.clip(c, 0, 1); B[j:j + S, i:i + S, :2] = no; B[j:j + S, i:i + S, 2] = np.clip(h if tiers == 'h' else r, 0, 1); print(k, n, flush=True)
	im = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)); im(A).save(f'{PROJ}/matieres_ville/{base}_col.jpg', quality=89, subsampling=0); im(B).resize((B.shape[1] // 2, B.shape[0] // 2), Image.BOX).save(f'{PROJ}/matieres_ville/{base}_nor.webp', quality=86, method=3)
q = sys.argv[3:] or ['mur', 'sol']
if 'mur' in q: empile(MUR, 'mur', 4, 'r')
if 'sol' in q: empile(SOL, 'sol', 4, 'h')
