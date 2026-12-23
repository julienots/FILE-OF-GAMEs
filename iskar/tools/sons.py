"""Sons et musiques originaux, calculés. python sons.py [sfx|mus] """
import numpy as np, subprocess, os, sys
from scipy import signal
SR = 44100; O = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../audio/"); rng = np.random.default_rng(7)
t_ = lambda d: np.arange(int(SR * d)) / SR
def filt(x, f, k="low", o=2): return signal.sosfilt(signal.butter(o, f, k, fs=SR, output="sos"), x)
nz = lambda d: rng.standard_normal(int(SR * d))
def env(d, a=.005, r=5.): t = t_(d); return np.minimum(1, t / a) * np.exp(-r * t)
def put(o, x, at, g=1.): i = int(at * SR); n = min(len(x), len(o) - i); o[i:i + n] += x[:n] * g if n > 0 else 0; return o
def verb(x, T=1.5, mix=.25, lp=4500, seed=1, tail=True):
    L = int(SR * T); r = np.random.default_rng(seed); h = filt(r.standard_normal(L), lp) * np.exp(-6.9 * np.arange(L) / L); h /= np.sqrt((h ** 2).sum()); y = np.concatenate([x, np.zeros(L if tail else 0)]); return y + mix * signal.fftconvolve(y, h)[:len(y)]
def modal(f0, d, ratios, bright=1., decay=4., seed=0):
    r = np.random.default_rng(seed); t = t_(d); x = np.zeros(len(t))
    for i, q in enumerate(ratios): x += np.sin(2 * np.pi * f0 * q * (1 + r.uniform(-.006, .006)) * t + r.uniform(0, 6)) * np.exp(-decay * (1 + .35 * i) * t) * bright ** i * r.uniform(.6, 1)
    return x
PL = [1, 1.58, 2.24, 2.92, 3.48, 4.21, 5.40, 6.79, 8.21, 9.9]
def sweep(d, f): return np.sin(2 * np.pi * np.cumsum(f) / SR)
def boom(d=2.4, f=62, g=1.): t = t_(d); return np.tanh(2.5 * sweep(d, f * np.exp(-3 * t) + 28)) * np.exp(-2.6 * t) * g
def save(name, x, peak=.9, q=4, st=None):
    x = np.asarray(x); m = np.abs(x).max(); x = x / m * peak; ch = 2 if x.ndim == 2 else 1; subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-", "-c:a", "libvorbis", "-q:a", str(q), O + name + ".ogg"], input=x.astype("<f4").tobytes(), check=True)
def loop(x, f=.5):
    n = int(f * SR); w = np.linspace(0, 1, n); w = w[:, None] if x.ndim == 2 else w; y = x[n:].copy(); y[-n:] = y[-n:] * np.sqrt(1 - w) + x[:n] * np.sqrt(w); return y

def sfx():
    s = lambda n, x, p=.9: save("sfx/" + n, x, p)
    for i in range(4): s("impact_%d" % i, verb(modal(150 + 55 * i, 1.6, PL, .82, 5, i) + filt(nz(1.6), 5000) * env(1.6, .001, 30) * 2 + boom(1.6, 70) * .8, 1., .15))
    for i in range(3): s("lourd_%d" % i, verb(modal(48 + 11 * i, 3., PL, .9, 2.4, 9 + i) * .7 + boom(3., 55) * 3 + filt(nz(3.), 1800) * env(3., .002, 7) * 2, 1.6, .25))
    for i in range(3): d = .35; t = t_(d); s("eclat_%d" % i, filt(nz(d), [1500 + 500 * i, 9000], "band") * np.sin(np.pi * t / d) ** 2 * .6 + modal(1700 + 400 * i, d, PL[:6], .8, 12, i) * .35)
    for i in range(2): d = 1.8; t = t_(d); x = np.zeros(len(t)); r = np.random.default_rng(i); [put(x, modal(r.uniform(90, 500), .5, PL, .85, r.uniform(8, 16), k), r.uniform(0, 1.2) ** 1.2, r.uniform(.3, 1)) for k in range(34)]; s("broyer_%d" % i, verb(x + sweep(d, 60 + 50 * np.sin(t * 23) + 40 * t) * np.exp(-1.2 * t) * 1.2 + filt(nz(d), 900) * np.exp(-1.5 * t), 1., .2))
    for i in range(2): d = 3.4; t = t_(d); s("explosion_%d" % i, verb(np.tanh(filt(nz(d), 900 - 200 * i) * np.exp(-2.4 * t) * 5) + boom(d, 70) * 1.5 + filt(nz(d), [1500, 7000], "band") * np.exp(-9 * t) * 1.2 + filt(nz(d), 220) * np.exp(-1.1 * t) * 3, 1.8, .2))
    for i in range(3): d = .5; t = t_(d); s("tir_%d" % i, verb(np.tanh(filt(nz(d), 5200 - 500 * i) * np.exp(-38 * t) * 4) + sweep(d, 160 * np.exp(-30 * t) + 50) * np.exp(-20 * t) * 1.4, .7, .22, 3000), .75)
    d = 2.2; t = t_(d); s("canon", verb(np.tanh(filt(nz(d), 1500) * np.exp(-7 * t) * 5) + boom(d, 95) * 2, 1.6, .3)); d = 1.1; t = t_(d); s("roquette", filt(nz(d), [400, 5000], "band") * np.minimum(t / .05, 1) * np.exp(-2.2 * t) + filt(nz(d), 300) * np.exp(-3 * t))
    d = 1.4; t = t_(d); s("onde", verb(sweep(d, 240 * np.exp(-4 * t) + 32) * np.exp(-2 * t) * 2 + filt(nz(d), [200, 2400], "band") * np.exp(-3.5 * t) + modal(95, d, PL, .8, 4, 5) * .5, 1.8, .35)); d = .5; t = t_(d); s("dash", filt(nz(d), [500, 6000], "band") * np.sin(np.pi * t / d) ** 1.5 + sweep(d, 180 - 200 * t) * .3 * np.sin(np.pi * t / d))
    d = .9; t = t_(d); s("saisir", sweep(d, 70 + 180 * t ** 2 * 3) * np.minimum(t / .1, 1) * np.exp(-1.2 * t) * .8 + np.sign(sweep(d, 70 + 90 * t)) * .12 * np.exp(-2 * t) + modal(210, d, PL[:7], .8, 6, 4) * .4); d = .8; t = t_(d); s("lancer", filt(nz(d), [150, 3500], "band") * np.sin(np.pi * np.minimum(t / d, 1) ** .5) ** 2 + boom(d, 100) * .8)
    for i in range(3): s("ricochet_%d" % i, modal(1100 + 420 * i, .6, PL[:7], .85, 9, i) * np.minimum(1, t_(.6) / .001) + filt(nz(.6), 7000) * env(.6, .001, 60))
    d = 1.; t = t_(d); s("eclair", verb((nz(d) * (np.random.default_rng(3).random(len(t)) > .93) * 3 + np.sign(np.sin(2 * np.pi * 118 * t)) * .5 * (filt(nz(d), 30) > 0)) * np.exp(-3.5 * t) + filt(nz(d), 6000, "high") * np.exp(-9 * t) * .6, .8, .2)); d = .8; t = t_(d); s("rayon", (sweep(d, 900 - 500 * t) + .6 * sweep(d, 1350 - 760 * t) + .4 * sweep(d, 455 - 260 * t)) * np.minimum(t / .01, 1) * np.exp(-3 * t) + filt(nz(d), [2000, 9000], "band") * np.exp(-7 * t) * .4)
    for i in range(2): d = .7; s("verre_%d" % i, verb(sum(put(np.zeros(int(SR * d)), modal(2300 + 700 * k + 200 * i, .4, PL[:5], .8, 14, k), .03 * k) for k in range(6)) + filt(nz(d), 6000, "high") * env(d, .001, 22), .6, .2))
    d = .6; t = t_(d); s("coup", verb(boom(d, 110) * 2 + filt(nz(d), 2200) * env(d, .001, 30), .4, .15)); d = 2.6; t = t_(d); s("niveau", verb(sum(np.sin(2 * np.pi * f * t) * np.exp(-1.6 * t) * np.minimum(1, np.maximum(0, t - .09 * i) / .02) for i, f in enumerate((146.8, 220, 293.7, 440, 587.3))) + modal(73.4, d, PL, .85, 2, 3) * 1.2 + boom(d, 60), 2.4, .5)); d = 4.; t = t_(d); s("capture", verb(modal(55, d, PL, .9, 1., 6) * 1.5 + boom(d, 52) * 2 + sum(np.sin(2 * np.pi * f * t) * np.minimum(1, t / .8) * np.exp(-.7 * t) for f in (110, 164.8, 220, 277.2)) * .8, 3., .5))
    d = .12; s("clic", modal(620, d, PL[:4], .6, 40, 2)); d = .4; s("ouvrir", modal(320, d, PL[:5], .7, 14, 2) + filt(nz(d), 3000) * env(d, .02, 14) * .3); d = 1.2; t = t_(d); s("touche", boom(d, 80) + filt(nz(d), 700) * np.exp(-8 * t))
    d = 7.; t = t_(d); s("meteore", filt(nz(d), 500) * (t / d) ** 2 * 3 + sweep(d, 420 - 48 * t) * .3 * (t / d) + filt(nz(d), [800, 5000], "band") * (t / d) ** 3); d = 1.6; t = t_(d); s("sirene", np.zeros(4) if False else verb(filt(np.sign(sweep(d, 430 + 260 * np.sin(np.pi * t / d))), 1800) * np.sin(np.pi * t / d) ** .4, 1.5, .4, 2500), .7)
    # Boucles
    d = 6.5; t = t_(d); w = lambda f, k: np.sin(2 * np.pi * f * t + k); mag = sum(w(f, i) * (.6 + .4 * np.sin(2 * np.pi * (.31 + .17 * i) * t + i)) / (1 + .3 * i) for i, f in enumerate((55, 82.6, 110.4, 165.7, 221, 331))) + filt(nz(d), [180, 900], "band") * .25; s("b_magnetisme", loop(mag), .6)
    a = filt(nz(d), [250, 1600], "band") * (.7 + .3 * np.sin(2 * np.pi * .4 * t)) + filt(nz(d), 220) * 1.5; s("b_vol", loop(a), .7); r = filt(nz(d), 260) * 2 * (.6 + .4 * signal.sawtooth(2 * np.pi * 13.5 * t)) + filt(nz(d), [600, 2500], "band") * (.3 + .7 * (signal.sawtooth(2 * np.pi * 13.5 * t) > .4)) * .5; s("b_helico", loop(r), .8)
    m = filt(np.sign(np.sin(2 * np.pi * 41 * t + .8 * np.sin(2 * np.pi * 3 * t))) + filt(nz(d), 300) * 2, 420); s("b_moteur", loop(m), .7); x = filt(nz(d), 700) * 1.2 + sum(put(np.zeros(len(t)), modal(300 + 97 * k % 900, .35, PL, .8, 14, k), (k * .137) % (d - .4), .35) for k in range(46)); s("b_tempete", loop(x + a), .85)
    d = 14.; t = t_(d); sea = filt(nz(d), 900) * (.45 + .55 * np.sin(2 * np.pi * t / 6.5) ** 2) + filt(nz(d), [1500, 6000], "band") * .25 * np.sin(2 * np.pi * t / 6.5 + .4) ** 4; s("b_mer", loop(sea, 1.), .6); c = filt(nz(d), 320) * 1.6 + filt(nz(d), [300, 1200], "band") * .3 * (.6 + .4 * np.sin(t * .9)); [put(c, filt(np.sign(np.sin(2 * np.pi * f * t_(.5))), 1200) * env(.5, .02, 4), a_, .12) for f, a_ in ((392, 3.), (349, 8.4), (440, 11.))]; s("b_ville", loop(c, 1.), .6)
    u = filt(nz(d), 200) * 1.5 + sum(put(np.zeros(len(t)), verb(modal(70 + 20 * k, 1.5, PL, .85, 4, k), 1.5, .5)[:int(2.5 * SR)], 1.7 + 2.9 * k, .5) for k in range(4)) + np.sin(2 * np.pi * 50 * t) * .2; s("b_usine", loop(u, 1.), .6); g = filt(nz(d), [160, 700], "band") * (.5 + .5 * np.sin(2 * np.pi * t / 5 + np.sin(t))) ; s("b_vent", loop(g, 1.), .6)

# --- Musique ---------------------------------------------------------------------------------------------------------
N = lambda m: 440 * 2 ** ((m - 69) / 12)
def strings(f, d, a=.35, r=.5, br=1800, seed=0, vib=.004):
    t = t_(d); q = np.random.default_rng(int(f * 10) + seed); x = np.zeros(len(t))
    for i in range(5): x += signal.sawtooth(2 * np.pi * np.cumsum(f * (1 + q.uniform(-.004, .004) + vib * np.sin(2 * np.pi * q.uniform(4.6, 5.8) * t + q.uniform(0, 6)) * np.minimum(1, t / .6))) / SR + q.uniform(0, 6))
    return filt(x / 5, min(br, 9000)) * np.minimum(1, t / a) * np.minimum(1, (d - t) / r).clip(0)
def brass(f, d, a=.06, g=1.):
    t = t_(d); e = np.minimum(1, t / a) * np.minimum(1, (d - t) / .15).clip(0) * (.75 + .25 * np.exp(-3 * t)); x = sum(np.sin(2 * np.pi * f * k * t * (1 + .0007 * k) + k) * np.exp(-k * (.42 - .20 * e)) for k in range(1, 15)); return np.tanh(x * 1.4) * e * g
def choir(f, d, a=.7):
    t = t_(d); q = np.random.default_rng(int(f)); s = sum(signal.sawtooth(2 * np.pi * np.cumsum(f * (1 + q.uniform(-.006, .006) + .005 * np.sin(2 * np.pi * q.uniform(4.5, 5.6) * t + i))) / SR) for i in range(5)); return sum(filt(s, [c * .88, c * 1.12], "band") * g for c, g in ((620, 1.), (1050, .6), (2600, .22))) * np.minimum(1, t / a) * np.minimum(1, (d - t) / .8).clip(0)
def drum(f=62, d=.9, n=.5): t = t_(d); return sweep(d, f * (1 + 1.8 * np.exp(-34 * t))) * np.exp(-5.5 * t) + filt(nz(d), 1600) * np.exp(-28 * t) * n
def anvil(f=420): return modal(f, .9, PL, .86, 7, 3)
def piano(f, d): t = t_(d); return sum(np.sin(2 * np.pi * f * k * (1 + .0004 * k * k) * t) * np.exp(-(1.1 + .5 * k) * t) / k ** 1.4 for k in range(1, 8)) * np.minimum(1, t / .004)
class Mix:
    def __init__(s, d): s.L = np.zeros(int(SR * d)); s.R = np.zeros(int(SR * d)); s.d = d
    def a(s, x, at, g=1., pan=0.):
        n = len(s.L); i = int(at * SR) % n
        for k, (ch, p) in enumerate(((s.L, min(1, 1 - pan)), (s.R, min(1, 1 + pan)))):
            y = x * g * p; m = min(len(y), n - i); ch[i:i + m] += y[:m]
            if m < len(y): r = y[m:m + n]; ch[:len(r)] += r        # la queue revient au début : boucle sans couture
    def out(s, name, T=2.2, mix=.35, peak=.85):
        o = []
        for i, c in enumerate((s.L, s.R)): w = verb(np.concatenate([c, c]), T, mix, 4200, 5 + i, False)[len(c):]; o.append(w)
        x = np.stack(o, 1); x /= np.abs(x).max(); save("mus/" + name, np.tanh(x * 1.6) / np.tanh(1.6), peak, 4)
# Motif d'Iskar : ré mineur, saut de quinte puis demi-ton (ré la si♭ la fa mi)
MO = [(62, 0, 2), (69, 2, 1.5), (70, 3.5, .5), (69, 4, 2), (65, 6, 1), (64, 7, 1)]; CH = [(38, (62, 65, 69)), (34, (58, 62, 65)), (41, (60, 65, 69)), (36, (60, 64, 67)), (38, (62, 65, 69)), (31, (58, 62, 67)), (33, (57, 61, 64)), (33, (57, 61, 67))]
def titre():
    b = 60 / 66; m = Mix(32 * b * 2)
    for i, (r, c) in enumerate(CH * 2):
        at = i * 4 * b; m.a(strings(N(r), 4.6 * b, .8, .9, 700), at, .9); m.a(strings(N(r - 12), 4.6 * b, .8, .9, 400), at, .7)
        for j, n in enumerate(c): m.a(strings(N(n), 4.6 * b, 1., 1., 1500 + 60 * i), at, .33, (-.5, 0, .5)[j]); (i > 7) and m.a(choir(N(n), 4.6 * b), at, .5, (.4, 0, -.4)[j])
        m.a(drum(48, 1.6), at, 1.1); i > 7 and [m.a(drum(70), at + k * b, .5) for k in (1.5, 2, 3, 3.5)]
    for k in range(4):
        for n, a, d in MO: at = (k * 16 + a * 2) * b; m.a((piano(N(n + 12), 3) * 1.1 if k < 1 else brass(N(n - 12 * (k > 1)), d * 2 * b, .12)), at, .55 if k else .7, -.15); k == 3 and m.a(brass(N(n), d * 2 * b, .12), at, .3, .2)
    m.a(anvil(300), 0, .5, .4); m.a(anvil(300), 32 * b, .5, -.4); m.out("titre", 3., .45)
def monde():
    b = 60 / 84; m = Mix(64 * b)
    for i, (r, c) in enumerate(CH * 2):
        at = i * 4 * b; m.a(strings(N(r), 4.4 * b, .5, .8, 600), at, .8)
        for k in range(8): m.a(strings(N(r + 12 + (0, 7, 12, 7, 15, 12, 7, 0)[k]), .42 * b, .02, .12, 1700), at + k * .5 * b, .42, .35 * (-1) ** k)
        for j, n in enumerate(c): m.a(strings(N(n + 12), 4.4 * b, 1.1, 1., 1300), at, .17, (-.6, 0, .6)[j])
        m.a(drum(55, 1.1), at, .8); m.a(drum(74, .6, .3), at + 2.5 * b, .35, .3); i % 4 == 3 and m.a(anvil(360), at + 3 * b, .22, .5)
    for n, a, d in MO: m.a(piano(N(n + 12), 3.4), (16 + a * 2) * b, .55, -.2); m.a(brass(N(n), d * 2 * b, .2), (48 + a * 2) * b, .3, .1)
    m.out("monde", 2.6, .4)
def combat():
    b = 60 / 132; m = Mix(64 * b)
    for i, (r, c) in enumerate(CH * 2):
        at = i * 4 * b
        for k in range(16): ac = 1. if k in (0, 3, 6, 10, 12) else .5; m.a(strings(N(r + 12 + (12 if k in (6, 12) else 0)), .27 * b, .008, .05, 2300), at + k * .25 * b, .75 * ac, -.25)
        for k in (0, .75, 1.5, 2, 2.75, 3.5): m.a(drum(58, .8, .7), at + k * b, 1.15 if k in (0, 2) else .75)
        for k in (1, 3): m.a(filt(nz(.25), [900, 6000], "band") * env(.25, .001, 18), at + k * b, .55); m.a(anvil(410 + 60 * (i % 3)), at + k * b, .3, .4)
        for j, n in enumerate(c): m.a(brass(N(n - 12), .8 * b, .02), at, .32, (-.4, 0, .4)[j]); m.a(brass(N(n - 12), .4 * b, .02), at + 1.5 * b, .26, (-.4, 0, .4)[j]); i > 7 and m.a(choir(N(n), 4.2 * b, .2), at, .4)
    for k in (1, 3):
        for n, a, d in MO: m.a(brass(N(n), d * 2 * b, .04), (k * 16 + a * 2) * b, .55)
    m.out("combat", 1.4, .25)
def zenith():
    b = 60 / 148; m = Mix(64 * b); Z = [(36, (60, 63, 67)), (44, (60, 63, 68)), (39, (58, 63, 67)), (43, (59, 62, 67))] * 4; T2 = [(67, 0, 1.5), (72, 1.5, .5), (75, 2, 1), (74, 3, 1), (72, 4, 1), (67, 5, 1), (68, 6, 1), (71, 7, 1)]
    for i, (r, c) in enumerate(Z):
        at = i * 4 * b
        for k in range(16): m.a(strings(N(r + 12 + (0, 0, 12, 0, 7, 0, 12, 0)[k % 8]), .26 * b, .006, .05, 2700), at + k * .25 * b, .7 if k % 4 else 1., -.3); 
        for k in (0, .5, 1.25, 2, 2.5, 3.25, 3.75): m.a(drum(64, .7, .8), at + k * b, 1.1 if k in (0, 2) else .7)
        for k in (1, 3): m.a(filt(nz(.3), [1200, 8000], "band") * env(.3, .001, 15), at + k * b, .6)
        for j, n in enumerate(c): m.a(choir(N(n + 12 * (i > 7)), 4.2 * b, .1), at, .55, (-.5, 0, .5)[j]); m.a(brass(N(n - 12), .5 * b, .02), at, .4); m.a(brass(N(n - 12), .3 * b, .02), at + 2.5 * b, .35)
    for k in (0, 1, 2, 3):
        for n, a, d in T2: m.a(brass(N(n - 12 * (k % 2 == 0)), d * 2 * b, .04), (k * 16 + a * 2) * b, .5, .15)
    m.out("zenith", 1.5, .28)
def perte():
    b = 60 / 54; m = Mix(32 * b)
    for i, (r, c) in enumerate(CH):
        at = i * 4 * b; m.a(strings(N(r + 12), 4.7 * b, 1.4, 1.4, 700), at, .5)
        for j, n in enumerate(c): m.a(strings(N(n), 4.7 * b, 1.5, 1.5, 1100), at, .26, (-.5, 0, .5)[j]); m.a(piano(N(n), 4), at + (0, 1, 2)[j] * b, .5, (-.2, 0, .2)[j])
    for n, a, d in MO: m.a(piano(N(n + 12), 4), a * 2 * b, .7); m.a(strings(N(n + 12), d * 2.1 * b, .5, .6, 2200, 2, .007), (16 + a * 2) * b, .42, .15)
    m.out("perte", 3.4, .5)
if __name__ == "__main__":
    for d in ("sfx", "mus", "voix"): os.makedirs(O + d, exist_ok=True)
    for a in sys.argv[1:]: globals()[a](); print(a, "ok", flush=True)
