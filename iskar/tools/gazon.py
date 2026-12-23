"""Carte de gazon : brins fins peints un par un (alpha + ombre + tirage). usage : python3 tools/gazon.py tex/gazon.png"""
import sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter
r = np.random.default_rng(3); W, H, K = 1024, 512, 2; im = Image.new("RGBA", (W * K, H * K), (90, 90, 128, 0)); d = ImageDraw.Draw(im)
for i in range(210):
    p = i / 210; x = r.uniform(0.02, .98) * W * K; bo = min(x / (W * K), 1 - x / (W * K)); h = r.uniform(.30, .97) * H * K * (.45 + .55 * min(1, bo * 5)) * (1 - .30 * p); cx = r.normal(0, .42) * h; w0 = r.uniform(5, 9) * K * .72; v = int(70 + 150 * p + r.uniform(-20, 25)); t = int(r.uniform(0, 255)); n = 14; L = []; R = []
    for k in range(n + 1):
        q = k / n; px = x + cx * q * q; py = H * K - h * (q - .10 * q * q * abs(cx) / h); w = w0 * (1 - q ** 1.7) * .5 + .4; L.append((px - w, py)); R.append((px + w, py))
    for k in range(n): q = k / n; c = int(min(255, v * (.55 + .55 * q))); d.polygon([L[k], R[k], R[k + 1], L[k + 1]], fill=(c, t, int(q * 255), 255))
    d.line([((L[k][0] + R[k][0]) / 2, L[k][1]) for k in range(n - 2)], fill=(int(min(255, v * 1.12)), t, 128, 255), width=2)
im = im.resize((W, H), Image.LANCZOS); a = np.asarray(im).astype(float); col = a[..., :3] * (a[..., 3:] / 255); al = a[..., 3]
for s in (1, 2, 4, 8, 16): # couleur étalée sous le transparent
    m = al < 8; b = np.asarray(Image.fromarray(np.dstack([col, al]).clip(0, 255).astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(s))).astype(float); g = b[..., 3:] > 2; f = np.where(g, b[..., :3] * 255 / np.maximum(b[..., 3:], 1), 0); col = np.where((m & (col.sum(-1) < 1))[..., None], f, col)
nz = al >= 8; col[nz] = np.asarray(im)[..., :3][nz]; Image.fromarray(np.dstack([col.clip(0, 255), al]).astype(np.uint8), "RGBA").save(sys.argv[1])
