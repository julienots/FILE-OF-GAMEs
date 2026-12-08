"""Génère les icônes Android de « Ce qui demeure » : les cernes autour d'une goutte.
Usage : python3 demeure/icon/make_icon.py (écrit les PNG à côté de ce script)."""
import math, os
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
INK, PARCH, MOSS, CLAY, TEAL = (35,49,74), (239,226,196), (79,122,90), (217,139,95), (95,168,160)

def emblem(size, r_frac, bg=None):
    s = size * 4
    im = Image.new("RGBA", (s, s), bg + (255,) if bg else (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = s / 2; r = s * r_frac
    d.ellipse([c - r*1.08, c - r*1.08, c + r*1.08, c + r*1.08], fill=INK)
    d.ellipse([c - r, c - r, c + r, c + r], fill=PARCH)
    for k, col in enumerate([MOSS, CLAY, TEAL, MOSS, CLAY]):
        rr = r * (0.9 - k * 0.16); w = int(r * 0.07)
        d.ellipse([c - rr, c - rr, c + rr, c + rr], outline=col, width=w)
    dr = r * 0.2
    pts = [(c + math.cos(math.pi*i/16)*dr, c + dr*0.4 + math.sin(math.pi*i/16)*dr) for i in range(17)]
    pts.append((c, c - dr*1.7))
    d.polygon(pts, fill=CLAY, outline=INK, width=int(r*0.035))
    return im.resize((size, size), Image.LANCZOS)

emblem(192, 0.44, INK).save(os.path.join(HERE, "icon_192.png"))
emblem(432, 0.27).save(os.path.join(HERE, "icon_fg_432.png"))
Image.new("RGB", (432, 432), INK).save(os.path.join(HERE, "icon_bg_432.png"))
print("ok")
