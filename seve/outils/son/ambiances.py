"""Ambiances en boucle : tout est posé sur un anneau, la fin se raccorde au début par construction."""
import os, sys, numpy as np, base, soundfile as sf
from base import *
N = 32; L = N * SR; SORTIE = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../son/amb")); os.makedirs(SORTIE, exist_ok=True); r = lambda a, b: base.RNG.uniform(a, b)
def pose(y, x, t, g=1.0, pan=0.0, loin=0.0):
    if loin: x = filtre(x, None, 9000 * (1 - loin) + 1500, 1)
    i = (int(t * SR) + np.arange(len(x))) % L; a = (pan + 1) * np.pi / 4; np.add.at(y[:, 0], i, x * g * np.cos(a)); np.add.at(y[:, 1], i, x * g * np.sin(a))
def anneau(fbas, fhaut, pente=1.0):
    """Bruit exactement périodique sur la boucle, stéréo."""
    f = np.fft.rfftfreq(L, 1 / SR); o = []
    for _ in range(2): s = np.fft.rfft(base.RNG.standard_normal(L)) / np.maximum(f, 20) ** (pente / 2); s *= 1 / (1 + (fbas / np.maximum(f, 1)) ** 4) / (1 + (f / fhaut) ** 4); x = np.fft.irfft(s, L); o.append(x / x.std())
    o = np.stack(o, -1); return .75 * o + .25 * o[:, ::-1]
def houle(n=5, mini=.3):
    """Enveloppe lente périodique."""
    t = np.arange(L) / L; e = sum(r(.4, 1) * np.sin(2 * np.pi * (k * t + r(0, 1))) for k in range(1, n + 1)); e = (e - e.min()) / (e.max() - e.min()); return (mini + (1 - mini) * e)[:, None]
def vent(g, bas=120, haut=900, sif=0.0): y = g * anneau(bas, haut, 1.4) * houle(5, .3); return .5 * y + .6 * sif * anneau(1100, 1700, 0) * houle(7, 0) ** 3
def feuillage(g): return .6 * g * anneau(2200, 8000, .6) * houle(6, .15) ** 1.6
def chant(genre):
    if genre == 0:  # mésange : deux notes répétées
        y = np.zeros(1); f = r(4200, 4800); n = int(r(2, 5))
        for i in range(n): y = mix(y, (osc(.1, [(0, f * 1.03), (.1, f)]) * np.sin(np.pi * T(.1) / .1), .3 * i, 1), (osc(.13, [(0, f * .8), (.13, f * .78)]) * np.sin(np.pi * T(.13) / .13), .3 * i + .13, .9))
    elif genre == 1:  # merle : phrase flûtée
        y = np.zeros(1); t = 0
        for i in range(int(r(4, 7))): d = r(.09, .24); f = r(1700, 3000); y = mix(y, (osc(d, [(0, f), (d * .5, f * r(.8, 1.3)), (d, f * r(.85, 1.15))]) * np.sin(np.pi * T(d) / d) ** .7, t, r(.6, 1))); t += d + r(.02, .09)
        d = .25; y = mix(y, (osc(d, 5200) * (.5 + .5 * np.sin(2 * np.pi * 38 * T(d))) * env(d, .02, .1), t, .3))
    elif genre == 2:  # pinson : roulade qui descend
        n = int(r(9, 15)); y = np.zeros(1); f = r(4800, 5600)
        for i in range(n): d = .055; g = f * (1 - .035 * i); y = mix(y, (osc(d, [(0, g * 1.25), (d, g * .8)]) * np.sin(np.pi * T(d) / d), .085 * i, .5 + .5 * i / n))
    else:  # petit cri
        d = .06; y = np.zeros(1)
        for i in range(int(r(1, 4))): f = r(5200, 6800); y = mix(y, (osc(d, [(0, f), (d, f * .85)]) * np.sin(np.pi * T(d) / d), .12 * i))
    return y
def oiseaux(y, n, g, genres): 
    for i in range(n): p = r(0, 1); pose(y, espace(norme(chant(int(base.RNG.choice(genres)))), 1.2, .5, 5000), N * (i + r(.1, .9)) / n, g * (1 - .75 * p), r(-.9, .9), .6 * p)
def grillon(y, f, cad, g, pan, trous=.3):
    d = .014; p = np.sin(2 * np.pi * f * T(d)) * np.sin(np.pi * T(d) / d); c = np.zeros(int(.075 * SR)); 
    for k in range(3): c[int(k * .021 * SR):int(k * .021 * SR) + len(p)] += p
    m = int(N * cad); on = np.convolve(base.RNG.random(m) > trous, np.ones(5) / 5, "same") > .5
    for i in range(m):
        if on[i]: pose(y, c, N * i / m, g * r(.8, 1), pan)
def bulles(y, n, g, fmin=250, fmax=1300):
    for _ in range(n): f = np.exp(r(np.log(fmin), np.log(fmax))); pose(y, goutte(.18, f, f * r(1.2, 2), r(.015, .05)), r(0, N), g * r(.2, 1), r(-.9, .9), r(0, .5))
def fin(nom, y, lufs):
    import pyloudnorm as pn
    y = np.stack([sosfilt(butter(2, 90, "high", fs=SR, output="sos"), np.concatenate([y[-SR:, c], y[:, c]]))[SR:] for c in (0, 1)], -1); y *= 10 ** ((lufs - pn.Meter(SR).integrated_loudness(y)) / 20); y = np.tanh(y * 1.2) / 1.2 if np.abs(y).max() > .5 else y
    p = f"{SORTIE}/{nom}.wav"; sf.write(p, y, SR, "FLOAT"); subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", p, "-c:a", "libvorbis", "-q:a", "2.5", p[:-3] + "ogg"], check=True); os.remove(p)
def clairiere(): y = vent(.35) + feuillage(.14); oiseaux(y, 26, .5, [0, 1, 2, 3]); return y
def automne():
    y = vent(.6, 110, 800, .04) + feuillage(.3); oiseaux(y, 9, .35, [1, 3, 3])
    for _ in range(26): pose(y, grains(.5, 14, 1800, 7000, (.004, .018), [(0, .3), (.2, 1), (.5, 0)], 2), r(0, N), r(.2, .8), r(-1, 1), r(0, .4))
    for _ in range(3): pose(y, espace(norme(np.concatenate([grains(.05, 3, 900, 1600, (.004, .008), None, 5) for _ in range(14)])), 1.4, .8, 3500), r(0, N), .28, r(-.8, .8), .5)
    return y
def marais():
    y = vent(.22, 100, 500) + .07 * anneau(500, 2200, .5) * houle(4, .5); bulles(y, 150, .3)
    for f, c, g, p in ((4350, 3.1, .1, -.7), (4720, 2.6, .08, .6), (3900, 3.7, .06, .1)): grillon(y, f, c, g, p)
    for i in range(9):
        a = r(.8, 1.1); q = voix([(0, 150 * a, 0, "O"), (.04, 170 * a, 1, "O"), (.3, 200 * a, 1, "E"), (.4, 190 * a, 0, "E")], .8, -6, .02, 0, croasse=r(26, 38), larg=.8); pose(y, espace(q, 1.3, .6, 3500), N * (i + r(0, .8)) / 9, r(.15, .4), r(-.9, .9), .5)
        pose(y, espace(q, 1.3, .6, 3500), N * (i + r(0, .8)) / 9 + .55, r(.1, .3), r(-.9, .9), .6)
    for _ in range(10): pose(y, espace(inst(98, [(0, int(base.RNG.choice([74, 78, 81, 86])), 1.2, 50)], 2.5), 2, .8, 5000), r(0, N), .5, r(-.8, .8))
    return y
def givre():
    y = vent(.6, 150, 700, .16) + .05 * anneau(5000, 12000, 0) * houle(6, .2)
    for _ in range(22): pose(y, espace(verre(.8, r(1800, 4200), r(.1, .3)), 2, .7, 9000), r(0, N), r(.02, .09), r(-1, 1))
    for _ in range(6): pose(y, espace(mix((bois(.2, r(300, 600), .02)), (grains(.4, 10, 1500, 5000), .03, .5)), 2, .6, 4000), r(0, N), r(.15, .35), r(-.8, .8), .5)
    for _ in range(12): pose(y, grains(.7, 40, 1200, 4500, (.006, .02), [(0, 0), (.3, 1), (.7, 0)], 1.5), r(0, N), r(.05, .16), r(-1, 1), .3)
    oiseaux(y, 4, .18, [3]); return y
def chene():
    y = vent(.4, 100, 650, .03) + feuillage(.1)
    for f, c, g, p in ((4550, 2.3, .11, -.6), (4200, 2.9, .08, .7), (4900, 1.7, .06, .2)): grillon(y, f, c, g, p, .35)
    for t in (4.2, 17.5, 26): q = voix([(0, 330, 0, "u"), (.08, 350, 1, "u"), (.45, 340, 1, "u"), (.6, 320, 0, "u"), (1.1, 320, 0, "u"), (1.16, 345, .7, "u"), (1.25, 345, .1, "u"), (1.35, 360, 1, "u"), (2.1, 335, 0, "u")], .9, -16, .06, vib=(.015, 6)); pose(y, espace(q, 2.4, .9, 2500), t, .3, r(-.8, .8), .6)
    for _ in range(5): pose(y, espace(bois(.25, r(180, 320), .04), 2, .6, 3000), r(0, N), .25, r(-.8, .8), .5)
    return y
if __name__ == "__main__":
    for n, l in (("clairiere", -31), ("automne", -31), ("marais", -30), ("givre", -31), ("chene", -31)): base.graine(n); fin(n, globals()[n](), l); print(n, end=" ", flush=True)
