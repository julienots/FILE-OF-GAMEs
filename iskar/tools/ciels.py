"""Ciels photographiques (CC0, Poly Haven) : fils et horizon bâti retirés, moitié haute seule, soleil ramené au centre.
python3 tools/ciels.py <dossier backstops>"""
import sys, cv2, numpy as np
A = sys.argv[1]; W, H = 2048, 512
def charge(n): im = cv2.imread(A + "/" + n + ".jpg"); im = cv2.resize(im, (4096, 2048), interpolation=cv2.INTER_AREA); return im[:1024]
def etire(im, sk, lisse=0):
    "pousse la ligne d'horizon bâtie sous l'horizon, colonne par colonne : le ciel bas s'étire"
    h, w = im.shape[:2]; k = 2 * 181 + 1; big = np.concatenate([sk, sk, sk]); mx = cv2.dilate(big[None].astype(np.float32), np.ones((1, 241)))[0]; mx = cv2.GaussianBlur(mx[None], (k, 1), 60)[0][w:2 * w]
    Y, X = np.mgrid[0:h, 0:w].astype(np.float32); t = Y / (h - 1); f = 1 - mx / h; ty = t * (1 - (1 - f) * t ** 1.6); q = cv2.remap(im, X, ty.astype(np.float32) * (h - 1), cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)
    if not lisse: return q
    d = np.concatenate([q, q, q], 1); d = cv2.GaussianBlur(d, (1201, 1), 260)[:, w:2 * w].astype(np.float32); az = np.abs((X / w - lisse + .5) % 1 - .5); m = np.clip((t - .16) / .25, 0, 1) * np.clip((az - .10) / .08, 0, 1); return (q * (1 - m[..., None]) + d * m[..., None]).astype(np.uint8)
def ligne(im, seuil):
    "hauteur de l'horizon bâti par colonne : texture forte ou teinte non céleste, prise depuis le bas"
    g = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY).astype(np.float32); v = cv2.blur(np.abs(g - cv2.GaussianBlur(g, (0, 0), 6)), (9, 9)); m = (v > seuil).astype(np.uint8); m[:300] = 0; m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((25, 25))); m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((9, 9)))
    n, lab = cv2.connectedComponents(m); bas = np.unique(lab[-12:]); m = np.isin(lab, bas[bas > 0]); return np.where(m.any(0), m.shape[0] - m.argmax(0), 0).astype(np.float32) + 14
def fils(im, r, s):
    g = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY); d = cv2.morphologyEx(g, cv2.MORPH_BLACKHAT, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (r, r))); return cv2.dilate((d > s).astype(np.uint8), np.ones((7, 7)))
def fin(im, x0, n):
    w = im.shape[1]; im = np.roll(im, w // 2 - int(x0 * w), 1); o = cv2.resize(im, (W, H), interpolation=cv2.INTER_AREA)
    if n == "ciel_jour": q = np.zeros((H, W), np.uint8); q[390:, 1834:1854] = 1; o = cv2.inpaint(o, q, 5, cv2.INPAINT_TELEA)
    cv2.imwrite("tex/" + n + ".webp", o, [cv2.IMWRITE_WEBP_QUALITY, 94]); return o
a = charge("abandoned_tank_farm_02"); m = fils(a, 15, 3); m[:, 1840:] = 0; m[840:] = 0; a = cv2.inpaint(a, m, 7, cv2.INPAINT_TELEA); s = ligne(a, 3.2); s = np.maximum(s, 95); o1 = fin(etire(a, s, .5996), .5996, "ciel_jour")
b = charge("the_sky_is_on_fire"); m = np.zeros(b.shape[:2], np.uint8); m[660:, 915:985] = 1; b[:, :] = cv2.inpaint(b, m, 9, cv2.INPAINT_TELEA); s = np.zeros(4096, np.float32); s[:1960] = 60; s[100:460] = 190; s[520:1010] = 200; s[1000:1750] = 160; s[3600:] = 60; s[3880:] = 125; o2 = fin(etire(b, s), .655, "ciel_soir")
c = charge("winter_lake_01"); s = np.full(4096, 82, np.float32); o3 = fin(etire(c, s), .601, "ciel_voile")
cv2.imwrite(sys.argv[2], cv2.resize(np.vstack([o1, o2, o3]), (1400, 1050)))
