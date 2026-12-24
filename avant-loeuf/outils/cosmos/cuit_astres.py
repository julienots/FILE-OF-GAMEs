"""Cuit les cubes de la Terre et des planètes. cuit_astres.py <sources> <sortie> [noms]"""
import sys, warnings
from cubes import *
warnings.filterwarnings('ignore')
S, O = sys.argv[1] + '/', sys.argv[2] + '/'; veut = sys.argv[3:]
def lis(f, m='RGB'): return np.asarray(Image.open(S + f).convert(m)).astype(np.float32) / 255
def tenu(n): return not veut or n in veut
def lisse(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def d2(n): return directions(2 * n)
def relief(p): return np.clip(p * .5 + .5, 0, 1)

if tenu('terre'):
    N = 1024; d = d2(N)
    c = carte(lis('jour_nu.jpg'), d); eau = carte(lis('g_water.png', 'L'), d)[..., 0]
    # L'océan de la carte est presque noir : on lui rend sa profondeur bleue, on garde les hauts-fonds.
    lum = c.max(-1, keepdims=True); mer = c * np.array([.75, 1.05, 1.15]) + np.array([.004, .018, .034]); c = c * (1 - eau[..., None]) + mer * eau[..., None]
    ecrit(reduit(c), O + 'terre_jour.webp', 95)
    m = np.load(S + 'terre_h_merc.npy'); lo, la = lonlat(d); lm = np.clip(la, -1.4844, 1.4844); y = (.5 - np.log(np.tan(np.pi / 4 + lm / 2)) / (2 * np.pi)) * 4096 - .5; x = (lo / (2 * np.pi) + .5) * 4096 - .5
    # pentes calculées dans la carte de Mercator (conforme), donc corrigées par cos(lat)
    h = np.maximum(m, 0); h = h + .12 * np.minimum(m, 0); la0 = np.arctan(np.sinh(np.pi * (1 - 2 * (np.arange(4096) + .5) / 4096))); pas = 40075000 / 4096 * np.maximum(np.cos(la0), .1)[:, None]
    e = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * pas); n = -np.gradient(h, axis=0) / pas; f = 26.0
    L = lambda a: map_coordinates(a.astype(np.float32), [np.clip(y, 0, 4095), np.mod(x, 4095)], order=1)
    k = lisse(1.47, 1.40, np.abs(la)); E, Nn = np.tanh(L(e) * f) * k, np.tanh(L(n) * f) * k
    ecrit(reduit(np.stack([relief(E), relief(Nn), eau], -1)), O + 'terre_relief.webp', 95)
    nu = np.asarray(Image.open(S + 'nuit1.jpg').resize((6750, 3375), Image.LANCZOS)).astype(np.float32) / 255
    v = np.clip(nu[..., 0] - .62 * nu[..., 2] - .035, 0, 1); v = np.clip(v * 2.1, 0, 1) ** .72
    al = Image.open(S + 'nuages.png').convert('RGBA'); al = np.asarray(al).astype(np.float32) / 255; nua = al[..., 3] * al[..., 0]
    # Mêmes nuages, en plus fin : le bruit creuse les bords et les nappes
    q = Bruit(3); nu3 = carte(nua, d)[..., 0]; b = q.fbm(d * 14, 6, .55); nu3 = np.clip(nu3 * (1.08 + .9 * b) - .10 * lisse(.9, .2, nu3), 0, 1)
    ecrit(reduit(np.stack([carte(v, d)[..., 0], nu3, np.clip(L(np.maximum(m, 0)) / 6500, 0, 1) ** .6], -1)), O + 'terre_divers.webp', 94)

if tenu('lune'):
    N = 1024; d = d2(N); c = lis('lune_c.jpg'); g = np.asarray(Image.open(S + 'lune_c4.tif')); g = g.astype(np.float32) / (65535 if g.dtype == np.uint16 else 255)
    c = carte(g[..., :3], d); m = c.mean(-1, keepdims=True); c = m + (c - m) * 1.5
    ecrit(reduit(np.clip(c * .92, 0, 1)), O + 'lune_c.webp', 94)
    h = np.asarray(Image.open(S + 'lune_h.tif')).astype(np.float32) * .5; h -= h.mean(); p = np.tanh(pentes(h, 1737.4, 3.2))
    ecrit(reduit(np.concatenate([relief(carte(p, d)), np.clip(carte((h - h.min()) / (h.max() - h.min()), d), 0, 1)], -1)), O + 'lune_r.webp', 95)

if tenu('mars'):
    N = 512; d = d2(N); c = carte(lis('mars_c.png'), d); m = c.mean(-1, keepdims=True); c = np.clip(((m + (c - m) * 1.15) - .02) * np.array([1.08, .98, .86]), 0, 1); c = c + (c - carte(gaussian_filter(lis('mars_c.png'), (14, 14, 0)), d)) * .35
    ecrit(reduit(np.clip(c, 0, 1)), O + 'mars_c.webp', 94); h = lis('mars_h.png', 'L') * 29000; h = gaussian_filter(h, 1.0); p = np.tanh(pentes(h, 3389, 14.0))
    ecrit(reduit(np.concatenate([relief(carte(p, d)), carte(h / 29000, d)], -1)), O + 'mars_r.webp', 95)

if tenu('mercure'):
    N = 512; d = d2(N); g = lis('merc_g.png', 'L'); g = np.where(g < .02, gaussian_filter(g, 12), g); co = lis('merc_c.png'); chaud = gaussian_filter(np.asarray(Image.fromarray((co * 255).astype(np.uint8)).resize((4096, 2048))).astype(np.float32) / 255, (3, 3, 0))
    # La mosaïque basse lumière contient déjà les ombres : son grain sert d'altitude approchée
    t = (chaud[..., 0] - chaud[..., 2])[..., None]; c = g[..., None] * (np.array([.86, .80, .74]) + t * np.array([.16, .06, -.06])); h = gaussian_filter(g, 1.2) - gaussian_filter(g, 9.0)
    ecrit(reduit(np.clip(carte(c, d) * 1.05, 0, 1)), O + 'mercure_c.webp', 94); p = np.tanh(pentes(h * 26000, 2440, 3.0)); ecrit(reduit(np.concatenate([relief(carte(p, d)), carte(g, d)], -1)), O + 'mercure_r.webp', 95)

def courant(d, b, amp, ech, pli=1.0):
    """Déplace les directions comme le ferait un vent : plis étirés le long des parallèles."""
    q = d * np.array([ech * .55, ech * 1.6, ech * .55]); w = np.stack([b.fbm(q + 5.2 * i, 4, .55) for i in range(3)], -1); w = w - d * (w * d).sum(-1, keepdims=True); r = d + w * amp; return r / np.linalg.norm(r, axis=-1, keepdims=True)

if tenu('venus'):
    N = 512; d = d2(N); b = Bruit(11); lo, la = lonlat(d)
    # Ce qu'on voit de Vénus : un couvercle crème, à peine marqué de chevrons par le vent
    v = la + .55 * np.abs(np.sin(la)) * np.cos(lo * 1.0 + 1.3) * .5 + .22 * b.fbm(d * 1.6, 4); q = np.stack([np.cos(lo + 2.6 * np.abs(la)) * np.cos(la), v * 3.6, np.sin(lo + 2.6 * np.abs(la)) * np.cos(la)], -1)
    n = b.fbm(q * 1.5, 7, .58) * .9 + .35 * b.fbm(courant(d, b, .35, 2.0) * np.array([2.2, 9, 2.2]), 5); t = lisse(-.42, .42, n)[..., None]
    c = np.array([.66, .49, .28]) * (1 - t) + np.array([.97, .89, .70]) * t; ecrit(reduit(np.clip(c, 0, 1)), O + 'venus_c.webp', 95)
    dis = lis('PIA00104.jpg'); H = dis.shape[0]; cx, cy, r = H * .5, H * .5, H * .455; s = d.copy(); z = np.abs(s[..., 2]); px, py = cx + s[..., 0] * r * .97, cy - s[..., 1] * r * .97
    sol = np.stack([map_coordinates(dis[..., k], [py, px], order=1, mode='nearest') for k in range(3)], -1); ecrit(reduit(sol), O + 'venus_sol.webp', 90) if False else None

if tenu('jupiter'):
    N = 512; d = d2(N); im = np.asarray(Image.open(S + 'o_PIA07782.tif').convert('RGB')).astype(np.float32) / 255; print('jupiter', im.shape)
    lo, la = lonlat(d); c = carte(im, d); b = Bruit(5); m = im.mean(1)
    # Les pôles de la carte sont gris et vides : tourbillons bleutés, comme vus de près
    cc = courant(courant(d, b, .25, 5.0), b, .12, 12.0); t = lisse(-.3, .35, b.fbm(cc * 7, 6, .6))[..., None]; pol = np.array([.40, .42, .45]) * (1 - t) + np.array([.76, .70, .62]) * t; k = lisse(.86, 1.16, np.abs(la))[..., None]
    c = c * (1 - k) + pol * k; g = c.mean(-1, keepdims=True); c = np.clip(g + (c - g) * 1.45, 0, 1); c = np.clip((c - .5) * 1.22 + .47, 0, 1) * np.array([1.02, .97, .90]); ecrit(reduit(c), O + 'jupiter_c.webp', 95)

if tenu('saturne'):
    N = 512; d = d2(N); lo, la = lonlat(d); im = np.asarray(Image.open(S + 'o_PIA11141.jpg').convert('RGB')).astype(np.float32) / 255; H, W = im.shape[:2]; fond = im.sum(-1); lig = np.where(fond[:, W // 2] > .25)[0]; print('saturne', im.shape, lig.min(), lig.max())
    col = im[lig.min():lig.max(), W // 2 - 20:W // 2 + 20].mean(1); k = np.linspace(-1, 1, len(col)); ass = np.sqrt(np.maximum(1 - k * k, .05)); col = col / (ass[:, None] ** .55); col = gaussian_filter(col, (3, 0))
    # Hémisphère sud, propre, sans l'anneau ; on le recopie au nord avec un décalage
    nb = 512; pro = np.stack([np.interp(np.linspace(.12, .93, nb), k, col[:, j]) for j in range(3)], -1); b = Bruit(8); w = la + .012 * b.fbm(d * np.array([3., 14, 3.]), 4) + .004 * b.fbm(courant(d, b, .1, 8.0) * 18, 4)
    a = np.abs(w) / (np.pi / 2) * (nb - 1) * np.where(w > 0, .93, 1); c = np.stack([np.interp(a, np.arange(nb), pro[:, j]) for j in range(3)], -1)
    fin = b.fbm(np.stack([w * 0 + 3.1, w * 38, w * 0], -1), 5, .7)[..., None]; c = c / c.max() * (1 + .22 * fin) * np.array([.98, .90, .78]); hexa = lisse(1.30, 1.36, la - .012 * np.cos(6 * lo))[..., None]; c = c * (1 - hexa * .35) * (1 - hexa + hexa * np.array([.80, .95, 1.1])); print(c.mean((0, 1, 2)))
    ecrit(reduit(np.clip(c * .92, 0, 1)), O + 'saturne_c.webp', 96)
    # Anneaux : rayon 1.11 à 2.35 rayons de Saturne, transparence réelle des anneaux C, B, Cassini, A, Encke, F
    n = 2048; r = np.linspace(1.11, 2.35, n); g = np.random.default_rng(4); f = lambda s: gaussian_filter(g.normal(size=n), s) * np.sqrt(s) * 1.9; gr = .5 * f(1) + .7 * f(4) + .8 * f(14) + .5 * f(40)
    o = np.zeros(n); z = lambda a, b_, v, am: (lisse(a - .004, a + .004, r) * (1 - lisse(b_ - .004, b_ + .004, r))) * np.clip(v + am * gr, .02, 1); o += z(1.11, 1.235, .03, .01) + z(1.235, 1.525, .17, .09) + z(1.525, 1.95, .86, .20) + z(1.95, 2.025, .13, .06) + z(2.025, 2.27, .60, .09); o *= 1 - .95 * np.exp(-((r - 2.214) / .0028) ** 2); o *= 1 - .9 * np.exp(-((r - 1.949) / .004) ** 2); o += .35 * np.exp(-((r - 2.326) / .0025) ** 2)
    te = np.array([.86, .77, .62]) + gr[:, None] * .07 * np.array([1, 1, 1.1]); te = np.where((r < 1.525)[:, None], te * np.array([.62, .60, .60]), te); te = np.where(((r > 2.025))[:, None], te * np.array([.86, .88, .92]), te)
    a = np.concatenate([np.clip(te, 0, 1), np.clip(o, 0, 1)[:, None]], -1); Image.fromarray((np.repeat(a[None], 4, 0) * 255).astype(np.uint8), 'RGBA').save(O + 'anneaux.png'); print('anneaux')

if tenu('uranus'):
    N = 256; d = d2(N); lo, la = lonlat(d); b = Bruit(21); t = lisse(-.2, 1.3, la + .02 * b.fbm(d * np.array([2., 9, 2.]), 4))[..., None]; c = np.array([.44, .70, .76]) * (1 - t) + np.array([.80, .93, .93]) * t; c = c * (1 + .035 * np.sin(la * 17)[..., None] + .05 * b.fbm(d * np.array([1.5, 16, 1.5]), 5)[..., None]); ecrit(reduit(np.clip(c, 0, 1)), O + 'uranus_c.webp', 97)
if tenu('neptune'):
    N = 512; d = d2(N); lo, la = lonlat(d); b = Bruit(22); w = la + .03 * b.fbm(d * np.array([2., 8, 2.]), 4); ba = b.fbm(np.stack([w * 0, w * 7, w * 0 + 2], -1), 4, .6)[..., None]
    # Tache sombre : le courant s'enroule autour
    dl = np.stack([(np.mod(lo + np.pi, 2 * np.pi) - np.pi) / .32, (la + .35) / .15], -1); ra = np.hypot(dl[..., 0], dl[..., 1]); an = np.arctan2(dl[..., 1], dl[..., 0]); tache = lisse(1.15, .55, ra + .10 * b.fbm(d * 9, 4))[..., None]
    # Bleu doux et laiteux, zones claires et ceintures sombres, longs voiles étirés par les vents
    zo = (.5 * np.sin(w * 6.3 + .5) + .32 * np.sin(w * 14.0 + 1.0) + .22 * np.sin(w * 31.0))[..., None]; vo = lisse(-.35, .5, b.fbm(courant(d, b, .2, 4.0) * np.array([3., 14, 3.]), 6))[..., None]; fi = b.fbm(courant(d, b, .08, 5.0) * np.array([2.5, 46, 2.5]), 5, .6)[..., None]
    c = np.array([.41, .50, .605]) * (1 + .22 * zo + .30 * ba + .16 * fi) + np.array([.10, .12, .115]) * vo; c = c * (1 - .42 * tache)
    ci = b.fbm(courant(d, b, .10, 6.0) * np.array([4., 34, 4.]), 6, .62); ou = np.exp(-((la + .56 - .03 * np.cos(3 * lo)) / .035) ** 2) * lisse(1.9, .6, np.abs(dl[..., 0])) + .6 * np.exp(-((la - .42) / .05) ** 2) * lisse(.1, .6, np.sin(lo * 2 + 1)) + .5 * np.exp(-((la + 1.0) / .05) ** 2) * lisse(.0, .8, np.sin(lo * 3)); c = c + (lisse(-.05, .35, ci) * ou)[..., None] * np.array([.78, .86, .92]); voi = lisse(.12, .55, fi[..., 0]) * lisse(-.1, .5, zo[..., 0]) * .22; c = c + voi[..., None] * np.array([.80, .84, .86]); ecrit(reduit(np.clip(c, 0, 1)), O + 'neptune_c.webp', 96)
