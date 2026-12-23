"""Compose les icônes à partir du rendu de la tête : python3 outils/icone.py rendu.png"""
import sys, numpy as np
from PIL import Image, ImageFilter
im = Image.open(sys.argv[1]).convert("RGBA"); N = 1024
y, x = np.mgrid[0:N, 0:N] / N - .5
# oeuf de lumière derrière la tête
yy = -(y + .0) / .43; r = np.sqrt((x / (.335 * (1 - .13 * yy))) ** 2 + yy ** 2); d = np.clip(1 - r, 0, 1)
fond = np.zeros((N, N, 3)); fond[:] = np.array([18, 13, 16]) / 255
fond += np.exp(-np.maximum(r - 1, 0) * 5)[..., None] * np.array([.50, .06, .05]) * .8
o = np.clip((1 - r) * 90, 0, 1)[..., None]; c = np.array([.95, .80, .58]) * (.62 + .5 * np.clip(.5 - y * 1.1 - x * .5, 0, 1))[..., None]; c = c * (1 - .25 * np.clip(r, 0, 1)[..., None] ** 4)
F = Image.fromarray((np.clip(fond * (1 - o) + c * o, 0, 1) * 255).astype("uint8")).convert("RGBA")
def ombre(i, f=.55, b=22):
    a = i.split()[3].filter(ImageFilter.GaussianBlur(b)).point(lambda v: int(v * f)); s = Image.new("RGBA", i.size, (30, 4, 4, 0)); s.putalpha(a); return s
T = im.resize((int(N * .98),) * 2, Image.LANCZOS); P = Image.new("RGBA", (N, N)); P.paste(T, (int(N * .01), int(N * .05)), T)
# le bas du cou s'arrête dans l'oeuf
m = np.array(P); dans = np.clip((1.0 - r) * 60, 0, 1); garde = np.where(y > .05, dans, 1); m[..., 3] = (m[..., 3] * garde).astype("uint8"); P = Image.fromarray(m)
plein = F.copy(); plein.alpha_composite(ombre(P)); plein.alpha_composite(P); plein.convert("RGB").resize((512, 512), Image.LANCZOS).save("icon.png"); plein.convert("RGB").resize((192, 192), Image.LANCZOS).save("icon_192.png")
# adaptative : la zone sûre est le cercle de 66 % au centre
k = 432; petit = plein.resize((int(k * .74),) * 2, Image.LANCZOS)
av = Image.new("RGBA", (N, N)); av.alpha_composite(Image.fromarray(np.dstack([(np.clip(c, 0, 1) * 255), o[..., 0] * 255]).astype("uint8"))); av.alpha_composite(ombre(P)); av.alpha_composite(P)
A = Image.new("RGBA", (k, k)); a = av.resize((int(k * .74),) * 2, Image.LANCZOS); A.paste(a, (int(k * .13),) * 2, a); A.save("icon_avant.png")
yy2, xx2 = np.mgrid[0:k, 0:k] / k - .5; q = np.exp(-(xx2 ** 2 + yy2 ** 2) * 7)[..., None]; Image.fromarray((np.clip(np.array([18, 13, 16]) / 255 + q * np.array([.50, .06, .05]), 0, 1) * 255).astype("uint8")).save("icon_fond.png")
