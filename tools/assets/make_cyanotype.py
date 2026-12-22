"""Tirage cyanotype (procédé de 1842) à partir de deux captures du jeu : la forêt vide, puis la même avec la créature.
python -I tools/assets/make_cyanotype.py VIDE.png CREATURE.png  ->  studio/tirage_vide.jpg, studio/tirage_chose.jpg"""
import sys, os
import numpy as np
from PIL import Image, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../studio/")
W, H = 1600, 900
rng = np.random.default_rng(1891)
def cloud(f, blur=0):
    g = Image.fromarray((rng.random((max(2, int(9 * f)), max(2, int(16 * f)))) * 255).astype("uint8")).resize((W, H), Image.BICUBIC)
    return np.asarray(g.filter(ImageFilter.GaussianBlur(blur)) if blur else g).astype(float) / 255
big = cloud(.35); mid = cloud(1.6); fine = cloud(9); grain = rng.normal(0, 1, (H, W)); fibre = np.asarray(Image.fromarray((rng.random((H, W // 14)) * 255).astype("uint8")).resize((W, H), Image.BICUBIC)).astype(float) / 255
Y, X = np.mgrid[0:H, 0:W]; u = X / W; v = Y / H
scratch = np.zeros((H, W))
for _ in range(26):
    x, y = rng.integers(0, W), rng.integers(0, H); n = rng.integers(30, 260); a = rng.normal(1.45, .25)
    for t in range(n):
        i, j = int(y + t * np.sin(a)), int(x + t * np.cos(a))
        if 0 <= i < H and 0 <= j < W: scratch[i, j] = max(scratch[i, j], .25 + .3 * np.sin(np.pi * t / n))
ramp = np.array([[8, 17, 31], [16, 33, 58], [30, 63, 102], [92, 128, 164], [176, 192, 205], [233, 227, 212]], float); at = np.array([0, .16, .42, .66, .84, 1.])
for src, dst in zip(sys.argv[1:3], ("tirage_vide.jpg", "tirage_chose.jpg")):
    im = Image.open(src).convert("RGB").resize((W, H), Image.LANCZOS)
    a = np.asarray(im).astype(float) / 255; l = a @ [.25, .6, .15]       # émulsion peu sensible au rouge
    lo, hi = .06, .74; l = np.clip((l - lo) / (hi - lo), 0, 1)
    soft = np.asarray(Image.fromarray((l * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(1.1))).astype(float) / 255
    halo = np.asarray(Image.fromarray((l * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(16))).astype(float) / 255
    edge = np.clip(np.hypot((u - .62) * 1.25, (v - .5) * 1.35) - .12, 0, 1)
    l = soft * .86 + halo * .14; l = l * l * (3 - 2 * l) * .35 + l * .65
    l *= 1 - .78 * np.clip(edge, 0, .9) ** 1.15                               # objectif qui vignette
    l *= 1 - .52 * np.clip(1 - u / .62, 0, 1) ** .55                          # la gauche porte le titre
    l = l * (.86 + .22 * big + .10 * mid) + .035 * (fibre - .5) + .022 * grain * (.4 + l) + .03 * (fine - .5)
    l = np.clip(l + scratch * .22, 0, 1)
    o = np.stack([np.interp(l, at, ramp[:, k]) for k in range(3)], -1)
    stain = np.clip((mid * big - .42) * 4, 0, 1)[..., None]; o = o * (1 - .10 * stain) + np.array([120, 104, 78]) * .10 * stain
    Image.fromarray(np.clip(o, 0, 255).astype("uint8")).save(OUT + dst, quality=86)
