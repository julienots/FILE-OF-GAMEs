"""Icônes de l'appli : fond (rayons d'or sur vert), avant (Braise), image pleine 512."""
from PIL import Image, ImageFilter, ImageDraw
import numpy as np, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
def fond(n):
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    r = np.hypot(x, y + 0.02); a = np.arctan2(y + 0.02, x)
    k = np.clip(r / 0.7, 0, 1)[..., None]
    c = np.array([255, 214, 92]) * (1 - k) ** 1.6 + np.array([22, 118, 92]) * (1 - (1 - k) ** 1.6)
    ray = np.clip(np.sin(a * 11 + 0.4) * 6, -1, 1) * 0.5 + 0.5
    c = c + (ray * np.clip((r - .05) * 3, 0, 1) * np.clip(1.15 - r * 1.5, 0, 1))[..., None] * np.array([60, 44, 4])
    return Image.fromarray(np.clip(c, 0, 255).astype("uint8")).convert("RGBA")
def avant(n, part):
    p = Image.open(R + "/ui/portraits/braise_0.webp").convert("RGBA")
    p = p.crop(p.getbbox())
    # le bas du buste est coupé net : on l'efface dans un arrondi
    m = np.asarray(p).astype(float).copy(); h, w = m.shape[:2]
    e = int(n * part); p = Image.fromarray(m.astype("uint8")).resize((int(w * e / h), e), Image.LANCZOS)
    im = Image.new("RGBA", (n, n)); im.alpha_composite(p, ((n - p.width) // 2 - n // 60, n - e if part > .8 else int(n * .5 - e * .47)))
    al = im.getchannel("A")
    g = al.filter(ImageFilter.MaxFilter(2 * (n // 60) + 1)).filter(ImageFilter.GaussianBlur(n / 300))
    o = Image.new("RGBA", (n, n), (60, 24, 14, 255)); o.putalpha(g); o.alpha_composite(im)
    return o
def goutte(n, x, y, s):
    N = n * 3; im = Image.new("RGBA", (N, N)); d = ImageDraw.Draw(im)
    def f(k, c, dx=0, dy=0):
        t = np.linspace(0, 2 * np.pi, 120); r = s * k * N
        px = r * np.sin(t) * np.sin(t / 2) ** 1.3; py = -r * 1.25 * np.cos(t)
        d.polygon([(x * N + a + dx * N, y * N + b + dy * N) for a, b in zip(px, py)], fill=c)
    f(1.22, (92, 48, 8, 255)); f(1.0, (255, 178, 26, 255)); f(.72, (255, 214, 84, 255), -s * .06, s * .12)
    d.ellipse([(x - s * .42) * N, (y + s * .2) * N, (x - s * .16) * N, (y + s * .58) * N], fill=(255, 250, 220, 255))
    return im.resize((n, n), Image.LANCZOS)
F = fond(432); F.convert("RGB").save(R + "/icon_fond.png")
A = Image.new("RGBA", (432, 432)); q = avant(300, .98)
# masque rond doux au bas pour les lanceurs à découpe libre
A.alpha_composite(q, (66, 84)); a = np.asarray(A).copy()
yy, xx = np.mgrid[0:432, 0:432]; a[..., 3] = (a[..., 3] * np.clip((384 - yy) / 6, 0, 1)).astype("uint8")
A = Image.fromarray(a); A.alpha_composite(goutte(432, .62, .755, .055)); A.save(R + "/icon_avant.png")
B = fond(1024); B.alpha_composite(avant(1024, .93)); B.alpha_composite(goutte(1024, .84, .82, .095))
m = Image.new("L", (2048, 2048)); ImageDraw.Draw(m).rounded_rectangle([0, 0, 2047, 2047], 460, fill=255); B.putalpha(m.resize((1024, 1024), Image.LANCZOS))
B.resize((512, 512), Image.LANCZOS).save(R + "/icon.png"); B.resize((192, 192), Image.LANCZOS).save(R + "/icon_192.png")
