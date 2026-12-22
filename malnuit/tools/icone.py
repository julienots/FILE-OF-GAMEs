"""Compose icon.png (192) et les deux couches adaptatives (432) depuis un rendu du visage : python3 tools/icone.py rendu.png"""
import sys, numpy as np
from PIL import Image, ImageFilter
r = Image.open(sys.argv[1]).convert('RGBA')
n = 1024
y, x = np.mgrid[0:n, 0:n] / n
g = np.clip(1 - np.hypot(x - .5, y - .42) * 1.55, 0, 1)[..., None]
bg = np.array([7, 9, 16]) * (1 - g ** 1.3) + np.array([74, 88, 128]) * g ** 1.3
rng = np.random.default_rng(3)
gr = Image.fromarray((rng.random((64, 64)) * 255).astype('uint8')).resize((n, n), Image.BICUBIC)
bg = bg * (.86 + .28 * np.asarray(gr)[..., None] / 255)
bg = Image.fromarray(np.clip(bg, 0, 255).astype('uint8')).convert('RGBA')
def pose(k):
    # k > 1 : on recadre au centre
    b = int(n * (1 - 1 / k) / 2)
    return r.resize((n, n), Image.LANCZOS, box=(b, b, n - b, n - b))
plein = bg.copy(); plein.alpha_composite(pose(1.3))
m = Image.new('L', (n, n)); from PIL import ImageDraw
ImageDraw.Draw(m).rounded_rectangle((0, 0, n - 1, n - 1), 230, fill=255)
plein.putalpha(m)
plein.resize((512, 512), Image.LANCZOS).save('icon.png')
plein.resize((192, 192), Image.LANCZOS).save('icon_192.png')
pose(1.0).resize((432, 432), Image.LANCZOS).save('icon_avant.png')
bg.resize((432, 432), Image.LANCZOS).save('icon_fond.png')
