"""Textures partagées répétables (grain, gazon riche, halo, feuille) et réglages d'import."""
import numpy as np, skia, glob, os, plans
from PIL import Image
D = plans.RACINE + "/decor/"
def fft(n, lo, hi, g, ax=1.0):
    r = np.random.default_rng(g); f = np.fft.fftfreq(n)*n; fx, fy = np.meshgrid(f, f); k = np.hypot(fx*ax, fy); w = np.exp(-((np.log(k + 1e-6) - np.log(np.sqrt(lo*hi)))/np.log(hi/lo)*2)**2); a = np.fft.ifft2(np.fft.fft2(r.normal(size=(n, n)))*w).real; a = (a - a.mean())/a.std(); return np.clip(a*.2 + .5, 0, 1)
g = np.dstack([fft(256, 6, 30, 1), fft(256, 2, 9, 2), fft(256, 12, 60, 3)]); Image.fromarray((g*255).astype(np.uint8)).save(D + "grain.png")
# gazon riche : trèfles et brins, 1024 px pour 5 m, répétable
n = 1024; r = np.random.default_rng(5); a = fft(n, 2, 8, 7); base = np.array([.40, .63, .30])*(1 + (np.round(a*4)/4 - .5)[..., None]*.22); im = np.dstack([(base*255).astype(np.uint8), np.full((n, n), 255, np.uint8)]).copy(); cv = skia.Surface(im).getCanvas(); P = lambda c, al=1.0: skia.Paint(Color4f=skia.Color4f(*map(float, c), al), AntiAlias=True)
def rep(f, x, y):
    for dx in (-n, 0, n):
        for dy in (-n, 0, n):
            if -60 < x + dx < n + 60 and -60 < y + dy < n + 60: cv.save(); cv.translate(x + dx, y + dy); f(); cv.restore()
for _ in range(1500):
    x, y = r.random(2)*n; l = r.uniform(14, 26); d = r.normal(0, .4); c = np.array([.50, .74, .33] if r.random() < .55 else [.28, .52, .26])*r.uniform(.92, 1.08)
    def b(l=l, d=d, c=c): p = skia.Path(); p.moveTo(-3, 0); p.quadTo(d*l*.3 - 2, -l*.6, d*l, -l); p.quadTo(d*l*.3 + 4, -l*.5, 3, 0); p.close(); cv.drawPath(p, P(c, .75))
    rep(b, x, y)
for _ in range(170):
    x, y = r.random(2)*n; q = r.uniform(7, 12); an = r.random()*360; c = np.array([.46, .74, .38])*r.uniform(.9, 1.1)
    def t(q=q, an=an, c=c):
        cv.rotate(an)
        for k in range(3): cv.save(); cv.rotate(k*120); cv.drawCircle(0, -q*.9 + 2, q*.72, P(c*.6, .5)); cv.drawCircle(0, -q*.9, q*.7, P(c)); cv.drawCircle(0, -q*.8, q*.3, P(np.minimum(c*1.25, 1), .7)); cv.restore()
    rep(t, x, y)
Image.fromarray(im[..., :3]).save(D + "gazon.webp", quality=92)
y, x = np.mgrid[-1:1:64j, -1:1:64j]; d = np.hypot(x, y); al = np.clip(1 - d, 0, 1)**2.2; Image.fromarray(np.dstack([np.full((64, 64, 3), 255), al*255]).astype(np.uint8)).save(D + "halo.png")
im = np.zeros((64, 64, 4), np.uint8); im[..., :3] = 255; cv = skia.Surface(im).getCanvas(); p = skia.Path(); p.moveTo(6, 32); p.quadTo(26, 2, 58, 32); p.quadTo(26, 62, 6, 32); cv.drawPath(p, P((1, 1, 1))); cv.drawPath((lambda q: (q.moveTo(6, 32), q.quadTo(28, 38, 58, 32), q.quadTo(26, 62, 6, 32), q)[-1])(skia.Path()), P((.8, .8, .8))); Image.fromarray(im).save(D + "petale.png")
def reglage(f, mode=2):
    r = "res://decor/" + os.path.basename(f); open(f + ".import", "w").write(f'''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="{r}"

[params]

compress/mode={mode}
compress/high_quality=false
compress/lossy_quality=0.8
compress/normal_map=2
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
process/fix_alpha_border=true
process/size_limit=0
detect_3d/compress_to=0
''')
if __name__ == "__main__":
    for f in glob.glob(D + "*.png") + glob.glob(D + "*.webp"): reglage(f, 0 if "masque" in f or "halo" in f or "petale" in f else 2)
