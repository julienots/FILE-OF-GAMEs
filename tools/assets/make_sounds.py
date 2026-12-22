#!/usr/bin/env python3
"""Banque sonore de la chasse : enregistrements CC0 (OpenGameArt, voir CREDITS.md) découpés, accordés, superposés et
placés dans une réverbération de forêt, plus quelques instruments calculés à 44,1 kHz (cloche, boîte à musique, chœur,
train). Usage : python make_sounds.py DOSSIER_DES_SOURCES kit/son"""
import os, sys, numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve, resample_poly, lfilter
SRC, OUT = sys.argv[1], sys.argv[2]
R = 44100
rng = np.random.default_rng(1887)
os.makedirs(OUT, exist_ok=True)
index = {}
for b in ("x", "oga"):
    for d, _, fs in sorted(os.walk(os.path.join(SRC, b))):
        for f in fs:
            n, e = os.path.splitext(f)
            if e.lower() in (".wav", ".flac", ".ogg", ".mp3") and "prev" not in f and "__MACOSX" not in d:
                if n not in index or e.lower() in (".wav", ".flac"): index[n] = os.path.join(d, f)

def load(name, stereo=False):
    y, r = sf.read(index[name], always_2d=True)
    y = y if stereo else y.mean(1, keepdims=True)
    if stereo and y.shape[1] == 1: y = np.repeat(y, 2, 1)
    if r != R:
        g = np.gcd(r, R); y = resample_poly(y, R // g, r // g, axis=0)
    return y if stereo else y[:, 0]

def pitch(y, k):  # k < 1 : plus grave et plus lent
    n = int(len(y) / k); return np.interp(np.linspace(0, len(y) - 1, n), np.arange(len(y)), y)
def band(y, lo=None, hi=None, o=2):
    if lo: y = sosfilt(butter(o, lo, "hp", fs=R, output="sos"), y, axis=0)
    if hi: y = sosfilt(butter(o, hi, "lp", fs=R, output="sos"), y, axis=0)
    return y
def noise(s): return rng.standard_normal(int(R * s))
def env(y, a=.005, r=.05):
    y = y.copy(); a = min(int(a * R), len(y) // 2); r = min(int(r * R), len(y) // 2)
    y[:a] *= np.linspace(0, 1, a); y[-r:] *= np.linspace(1, 0, r) ** 1.5; return y
def mix(*parts):  # (son, départ en s, gain)
    n = max(int(p[1] * R) + len(p[0]) for p in parts); o = np.zeros(n)
    for y, t, g in parts: i = int(t * R); o[i:i + len(y)] += y * g
    return o
_ir = {}
def room(y, wet=.3, size=1.6, dark=3500):
    if size not in _ir:
        t = np.arange(int(R * size)) / R; h = noise(size)[:len(t)] * np.exp(-5.5 * t / size)
        h[:int(.012 * R)] = 0
        for d in (.021, .037, .058, .083, .13): h[int(d * R)] += rng.choice([-1, 1]) * 9 * np.exp(-3 * d)
        _ir[size] = h / np.sqrt((h ** 2).sum())
    return mix((y, 0, 1), (band(fftconvolve(y, _ir[size]), 90, dark), 0, wet))
def split(y, gap=.18, floor=.03, least=.2):
    w = int(.02 * R); e = np.sqrt(np.convolve(y ** 2, np.ones(w) / w, "same")); on = e > floor * e.max(); out = []; i = 0
    while i < len(y):
        if not on[i]: i += 1; continue
        j = i; q = 0
        while j < len(y) and q < gap * R: q = 0 if on[j] else q + 1; j += 1
        if (j - q - i) / R > least: out.append(y[max(0, i - 200):j - q + 1200])
        i = j
    return out
def save(name, y, peak=.89, q=.45):
    y = y - y.mean(0); m = np.abs(y).max()
    y = np.tanh(y / m * 1.12) / np.tanh(1.12) * peak
    p = os.path.join(OUT, name + ".ogg")
    with sf.SoundFile(p, "w", R, 1 if y.ndim == 1 else y.shape[1], format="OGG", subtype="VORBIS", compression_level=1 - q) as f:
        for i in range(0, len(y), 8192): f.write(y[i:i + 8192])
def loop(name, y, fade=2.5, peak=.7):
    n = int(fade * R); k = np.sin(np.linspace(0, np.pi / 2, n)); k = k[:, None] if y.ndim == 2 else k
    y = y.copy(); tail = y[-n:]; y = y[:-n]; y[:n] = y[:n] * k + tail * k[::-1]; save(name, y, peak, .4)
def many(name, sounds):
    for i, y in enumerate(sounds, 1): save(f"{name}_{i}", y)

# --- Nappes -----------------------------------------------------------------------------------------------------
arwen = load("storm_arwen_2022", True)
loop("vent", band(arwen[20 * R:64 * R], 45, 5200), 4)
loop("bourrasque", band(arwen[88 * R:122 * R], 60), 4)
loop("pluie", load("rain-thunder", True)[:12 * R], 2)
c = load("cricket2"); T = 24
bed = np.zeros((T * R, 2))
for k in range(26):
    y = env(pitch(c, rng.uniform(.82, 1.08)), .3, .5) * rng.uniform(.05, .3); i = int(rng.uniform(0, T - 4.2) * R); p = rng.uniform(.1, .9)
    bed[i:i + len(y), 0] += y * (1 - p); bed[i:i + len(y), 1] += y * p
bed = bed / np.abs(bed).max() * .5 + band(arwen[30 * R:(30 + T) * R], 60, 900) * .8
loop("nuit", bed, 3)
a = load("ambient_horror", True); a = np.stack([pitch(a[:, 0], .5), pitch(a[:, 1], .497)[:int(len(a) / .5)]], 1) if False else np.stack([pitch(a[:, i], .5) for i in (0, 1)], 1)
t = np.arange(len(a)) / R
low = .5 * np.sin(2 * np.pi * 38 * t) + .4 * np.sin(2 * np.pi * 40.6 * t + 1) + .25 * np.sin(2 * np.pi * 57 * t) * (.5 + .5 * np.sin(2 * np.pi * t / 11))
loop("grondement", band(a, 30, 1400) / np.abs(a).max() * .8 + low[:, None] * .45, 5)

# --- Pas, portes, bois ------------------------------------------------------------------------------------------
snow = [load(n) for n in sorted(index) if n.startswith("Corsica_S-Walking_on_snow")][:10]
sand = [load(f"Fantozzi-Sand{x}{i}") for x in "LR" for i in (1, 2, 3)]
stone = [load(f"Fantozzi-Stone{x}{i}") for x in "LR" for i in (1, 2, 3)]
many("pas_terre", [env(mix((band(pitch(snow[i], .9), 60, 3800), 0, .7), (band(sand[i], 80, 4200), .01, .7))) for i in range(6)])
many("pas_pierre", [env(room(band(s, 70), .22, .7)) for s in stone])
many("pas_bois", [env(mix((load(f"sfx100v2_footstep_wood_0{i}"), 0, 1), (pitch(load(f"sfx100v2_wood_hit_0{1 + i % 2}"), .7), 0, .3))) for i in (1, 2, 3, 4)])
many("pas_eau", [env(mix((load(f"sfx100v2_footstep_wet_0{i}"), 0, 1), (load(f"splash_0{i + 1}"), 0, .35))) for i in (1, 2, 3)])
many("pas_lourd", [env(mix((pitch(load("stomp_01"), .8), 0, 1), (band(pitch(snow[i], .6), 50, 2600), 0, .55), (pitch(load(f"sfx100v2_wood_0{1 + i % 3}"), .6), .03, .16))) for i in range(4)])
creaks = split(load("tree_creak"), .12, .06, .25) or [load("tree_creak")]
many("craquement", [room(env(pitch(y, k), .02, .1), .3) for y, k in zip((creaks * 4)[:4], (.8, .62, 1., .5))])
many("porte", [room(mix((env(pitch(creaks[0], .75), .02, .1), 0, .5), (load(f"sfx100v2_door_0{i}"), .25, 1)), .25, .8) for i in (1, 3, 5)])
many("coups", [room(mix(*[(pitch(load("sfx100v2_wood_hit_01"), k), x + rng.uniform(0, .03), g) for x, g in ((0, 1), (.42, .85), (.8, 1.1))]), .55, 1.8) for k in (.6, .72)])
many("paille", [env(band(mix((sand[i], 0, .8), (pitch(snow[i + 3], 1.4), .1, .7), (sand[i + 1], .28, .6)), 500), .01, .1) for i in range(3)])
many("eclaboussure", [room(mix((load(f"splash_0{i}"), 0, 1), (pitch(load(f"splash_0{i}"), .6), .02, .8)), .2) for i in (1, 5, 7)])
# --- Chair, mue --------------------------------------------------------------------------------------------------
crack = lambda: pitch(load(f"sfx100v2_wood_0{rng.integers(1, 5)}"), rng.uniform(.8, 1.5))
many("chair", [env(mix((pitch(load(f"slime_0{i}"), .8), 0, 1), (pitch(load("stomp_01"), 1.3), 0, .7), (crack(), .02, .3))) for i in (1, 2, 4, 7)])
many("devore", [room(mix(*[(load(f"eat_0{1 + (i + k) % 4}"), k * .34 + rng.uniform(0, .06), .8) for k in range(5)], *[(pitch(load(f"slime_{10 + (i + k) % 6}"), .75), .1 + k * .4, .6) for k in range(4)], (pitch(load("Beast Growl 1"), .7), .3, .35)), .12, .6) for i in range(3)])
save("mue", room(mix(*[(crack(), .05 + k * .11 + rng.uniform(0, .05), .4 + .05 * k) for k in range(12)], (pitch(load("slime_03"), .5), .2, .7), (pitch(load("slime_09"), .5), .9, .7), (pitch(load("Beast Growl 3"), .72), .5, .9)), .3))
# --- Voix des huit créatures : râle (r), attaque (a) -------------------------------------------------------------
sn = {k: split(load(k), .12, .05, .3) for k in ("monster-snarls", "monster-snarls-2", "monsters-snarls-3", "monster-snarl-5", "monster-snarl-attack", "troll-idle-noises", "troll-roars", "scream_horror1")}
L = load
V = {0: ([pitch(L("Beast Growl 2"), .8), pitch(L("Beast Growl 4"), .85)], [pitch(L("roar_05"), .8), pitch(L("Beast Growl 1"), .75)]),
     1: ([mix(*[(pitch(L(f"bug_0{1 + k % 4}"), rng.uniform(.5, .8)), k * .17, .8) for k in range(7)]), mix(*[(pitch(L(f"bug_1{k % 3}"), .6), k * .13, .8) for k in range(9)])], [pitch(L("monster_01"), .7), pitch(L("scream_02"), .7)]),
     2: ([pitch(L("qubodup-GhostMoan03"), .9), pitch(L("qubodup-GhostMoan01"), .8)], [mix((pitch(L("human_04"), .55), 0, 1), (pitch(creaks[0], .6), 0, .5)), pitch(L("die_02"), .6)]),
     3: ([mix((pitch(L("burble_01"), .5), 0, 1), (pitch(L("snore_02"), .6), .7, .8)), mix((pitch(L("burble_02"), .45), 0, 1), (pitch(L("slime_16"), .5), 1, .7))], [pitch(L("monster_20"), .7), pitch(L("roar_04"), .7)]),
     4: ([pitch(sn["monster-snarls"][0], .85), pitch(L("dog-growl"), .55)], [pitch(L("dog-snarl"), .62), pitch(sn["monster-snarl-attack"][0], .85)]),
     5: ([mix(*[(pitch(L("monster_19"), .8), k * .55, .8) for k in range(2)]), pitch(L("monster_16"), .6)], [pitch(L("scream_01"), .8), pitch(L("monster_17"), .75)]),
     6: ([pitch(L("qubodup-GhostMoan02"), 1.35), pitch(L("qubodup-GhostMoan05"), 1.2)], [mix((pitch(L("human_02"), .8), 0, .7), (pitch(L("scream_02"), .85), .05, .8)), pitch(L("Spirit Shout"), .8)]),
     7: ([pitch(L("Demon Growl"), .75)[:int(4.5 * R)], pitch(L("Beast Growl 5"), .55)], [pitch(L("roar_06"), .55), pitch(L("monster_18"), .5)])}
for k, (r, at) in V.items():
    many(f"rale{k}", [room(env(y, .03, .25), .28) for y in r]); many(f"attaque{k}", [room(env(y, .004, .12), .3) for y in at])
save("geant", room(mix((pitch(L("roar_05"), .38), 0, 1), (pitch(sn["troll-roars"][0], .42), .1, .9), (pitch(L("qubodup-GhostMoan04"), .7), .2, .7), (pitch(L("qubodup-GhostMoan02"), .9), .5, .4)), .6, 2.6))
many("geant_pas", [room(mix((pitch(L("stomp_01"), k), 0, 1), (band(pitch(L("sfx100v2_thunder_01")[:R], .8), None, 400), 0, .6), (pitch(L("splash_04"), .5), .06, .2)), .45, 2.) for k in (.42, .5)])
# --- Habitants, gardes --------------------------------------------------------------------------------------------
many("cri", [room(y, .35) for y in [pitch(L("scream_01"), 1.0), pitch(L("scream_02"), 1.0), L("human_04"), L("human_01"), pitch(L("die_04"), .9)]])
many("mort", [room(L(n), .2, .8) for n in ("die_01", "die_02", "die_03", "hurt_03")])
hs = max(sn["scream_horror1"], key=len)
save("hurlement", room(env(mix((hs[:int(2.6 * R)], 0, 1), (pitch(hs, .5)[:int(2.6 * R)], 0, .7)), .003, .5), .4))
# --- Bois vivants --------------------------------------------------------------------------------------------------
def tone(f, harm, n):  # f : tableau de fréquences
    ph = 2 * np.pi * np.cumsum(f) / R; return sum(g * np.sin(k * ph) for k, g in harm)
def hoot(d, f0):
    t = np.linspace(0, 1, int(d * R)); return tone(f0 * (1 + .03 * np.sin(np.pi * t)) * (1 + .006 * np.sin(2 * np.pi * 6 * t * d)), ((1, 1), (2, .12), (3, .05)), 0) * np.sin(np.pi * t) ** .6
many("chouette", [room(mix((hoot(.55, f), 0, .9), (hoot(.16, f * .97), 1.3, .5), (hoot(1.05, f), 1.55, 1), (band(noise(2.6), 500, 1500), 0, .012)), .8, 2.4) for f in (415, 372)])
def howl(f0, d):
    t = np.linspace(0, 1, int(d * R)); f = f0 * (.62 + .38 * np.minimum(1, t * 6) ** .5 - .2 * np.maximum(0, t - .75) * 2) * (1 + .008 * np.sin(2 * np.pi * 5.1 * t * d) * t)
    return tone(f, ((1, 1), (2, .42), (3, .2), (4, .09), (5, .04)), 0) * np.sin(np.pi * t ** .8) ** .7
many("loup", [room(mix((howl(480, 3.6), 0, 1), (howl(560, 3.), 1.7, .5)), .9, 3.), room(mix((howl(430, 4.2), 0, 1), (howl(610, 2.4), 2.4, .35), (howl(505, 3), 3, .4)), .9, 3.)])
def caw(f0):
    t = np.linspace(0, 1, int(.34 * R)); src = np.sign(np.sin(2 * np.pi * np.cumsum(f0 * (1.1 - .3 * t) * (1 + .04 * rng.standard_normal(len(t)))) / R)) + .7 * noise(.35)[:len(t)]
    o = sum(g * sosfilt(butter(2, (c * .85, c * 1.15), "bp", fs=R, output="sos"), src) for c, g in ((1150, 1), (1750, 1.1), (2900, .5))); return o * np.sin(np.pi * t ** .6) ** .5
many("corbeau", [room(mix(*[(caw(f), k * .52 + rng.uniform(0, .05), .9) for k in range(n)]), .55, 1.8) for f, n in ((360, 3), (420, 2), (330, 4))])
many("chien", [room(mix(*[(pitch(L(b), k), x, 1) for x in xs]), .6, 1.6) for b, k, xs in (("barking_01", .85, (0, .45, .95)), ("barking_02", .8, (0, .38)), ("barking_01", 1.05, (0, .35, .7, 1.4)))])
save("grenouille", room(mix(*[(L("frog"), x, .8) for x in (0, .5, 1.3)]), .3))
# --- Cloche, cordes, cœur, fusil, tonnerre -------------------------------------------------------------------------
t = np.arange(9 * R) / R; f0 = 98
bell = sum(g * np.exp(-t / d) * np.sin(2 * np.pi * f0 * k * t + rng.uniform(0, 6)) * (1 + .3 * np.sin(2 * np.pi * b * t)) for k, g, d, b in ((.5, .5, 5.5, .4), (1, .7, 4.2, .9), (1.19, .55, 3.4, 1.3), (1.5, .3, 2.6, 0), (2, .6, 2.4, 1.7), (2.51, .25, 1.4, 0), (2.66, .22, 1.2, 0), (3.01, .2, .9, 0), (4.17, .14, .5, 0), (5.43, .1, .3, 0), (6.8, .07, .2, 0)))
save("cloche", room(env(bell + band(noise(9), 1500, 6000) * np.exp(-t * 60) * .25, .001, 1), .5, 3.))
t = np.arange(int(3.4 * R)) / R
bow = sum(np.sin(2 * np.pi * np.cumsum(f * (1 + .02 * np.exp(-t * 2) + .006 * np.sin(2 * np.pi * (5 + i) * t))) / R * k) / k ** 1.1 for i, f in enumerate((311, 329.6, 349, 466, 493.9, 1244)) for k in range(1, 9))
save("cordes", room(env(band(bow, 180, 7000) * (1 - np.exp(-t * 25)) * np.exp(-t * 1.1) + band(noise(3.4), 900, 5000) * .8 * np.exp(-t * 7), .004, .6), .5, 2.4))
t = np.arange(int(1.0 * R)) / R; th = lambda d, f, w: np.where(t > d, np.sin(2 * np.pi * f * (t - d) * np.exp(-(t - d) * 2)) * np.exp(-(t - d) * w), 0)
save("coeur", env(band(th(.02, 58, 17) + .75 * th(.3, 49, 19), 25, 240), .002, .1))
t = np.arange(int(2.6 * R)) / R
save("fusil", room(noise(2.6) * np.exp(-t * 60) * 1.4 + band(noise(2.6), 40, 700) * np.exp(-t * 11) * 1.8 + np.sin(2 * np.pi * 55 * t) * np.exp(-t * 9), .8, 3., 2200))
many("tonnerre", [room(pitch(L("sfx100v2_thunder_01"), k), .4, 3.) for k in (1, .72)])
# --- Mises en scène des terres lointaines ---------------------------------------------------------------------------
M = [(0, 76), (1, 79), (2, 83), (3, 81), (5, 79), (6, 78), (7, 79), (8, 71), (9, 76), (12, 76), (13, 79), (14, 84), (15, 83), (17, 79), (18, 80), (19, 79), (20, 75), (21, 76)]
B = [(0, 52), (3, 47), (6, 48), (9, 52), (12, 45), (15, 47), (18, 47), (21, 52)]
hz = lambda n: 440 * 2 ** ((n - 69) / 12)
def pluck(f, d=1.8): t = np.arange(int(d * R)) / R; return (np.sin(2 * np.pi * f * t) * np.exp(-t * 3.2) + .4 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t * 13) + .18 * np.sin(2 * np.pi * f * 9.1 * t) * np.exp(-t * 30))
beat = lambda b: b * .44 + .0016 * b * b
save("boite_a_musique", room(mix(*[(pluck(hz(n) * (1 + rng.normal(0, .003))), beat(b), .8) for b, n in M], *[(pluck(hz(n + 12) * .995), beat(b) + .01, .45) for b, n in B], *[(band(noise(.02), 3000), beat(b * .5), .012) for b in range(46)]), .4, 1.8))
def voice(f, d, forms, vib=5.2):
    t = np.arange(int(d * R)) / R; ph = np.cumsum(f * (1 + .007 * np.sin(2 * np.pi * vib * t + rng.uniform(0, 6)) + .003 * np.cumsum(rng.standard_normal(len(t))) / 300)) / R
    src = 2 * (ph % 1) - 1 + .03 * rng.standard_normal(len(t)); return env(sum(g * sosfilt(butter(2, (c * .9, c * 1.1), "bp", fs=R, output="sos"), src) for c, g in forms), .5, .8)
OH = ((430, 1), (800, .5), (2500, .08)); HM = ((260, 1), (480, .25), (2100, .03))
chant = [(0, 4.2, 50), (3.6, 3.2, 53), (6.4, 4.6, 48)]
save("choeur", room(mix(*[(voice(hz(n + o) * (1 + rng.normal(0, .004)), d, OH), t0 + rng.uniform(0, .12), .5) for t0, d, n in chant for o in (0, 0, 7, 12, 12, 15 if n == 50 else 16)]), 1.6, 4., 2600))
save("berceuse", room(mix(*[(voice(hz(n - 24), .75 if i + 1 < len(M) and M[i + 1][0] - b < 2 else 1.3, HM), beat(b) * 1.35, .8) for i, (b, n) in enumerate(M)]), .5, 1.6))
T = 13; t = np.arange(T * R) / R; near = np.exp(-((t - 8.4) / 2.2) ** 2) + .12 * np.minimum(1, t / 4)
rate = 6.6; gate = np.maximum(0, np.sin(2 * np.pi * rate * t)) ** 3
clack = np.zeros(T * R)
for x in np.arange(4.5, 12.6, .39):
    for dx in (0, .09): i = int((x + dx) * R); y = pitch(load("sfx100v2_metal_hit_01"), .5)[:int(.3 * R)]; clack[i:i + len(y)] += y[:len(clack) - i] * .5
wh = lambda d: env(sum(np.sin(2 * np.pi * np.cumsum(np.full(int(d * R), f) * (1 - .02 * np.linspace(0, 1, int(d * R)) ** 4)) / R + rng.uniform(0, 6)) * g for f, g in ((311, 1), (370, .9), (466, .8), (622, .3), (740, .2))) + .25 * band(rng.standard_normal(int(d * R)), 600, 3000), .08, .35)
tr = near * (band(noise(T), 200, 3200) * gate * .55 + band(noise(T), 25, 130) * 3.2) + clack * near * 1.2
save("train", room(mix((tr, 0, 1), (wh(1.1) * .5, 2.6, .5), (wh(2.3), 5.6, .95)), .5, 3.))
many("plainte", [room(L(n), .6, 2.4) for n in ("qubodup-GhostMoan01", "qubodup-GhostMoan03", "qubodup-GhostMoan05")])
many("souffle", [env(band(mix((pitch(L("breath"), .5), 0, 1), (pitch(L("breath_02"), .45), 1.2, .9)), 120, 5200), .05, .3), env(band(mix((pitch(L("breath_02"), .38), 0, 1), (pitch(L("breath"), .42), .9, .8)), 120, 4200), .05, .3)])
dem = pitch(L("Demon Call One Voice"), 1.)
many("murmure", [room(env(band(dem[int(a * R):int((a + 2.4) * R)], 250, 6000), .2, .5), .5) for a in (.4, 5.2, 9.8)])
print(len(os.listdir(OUT)), "fichiers", sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith(".ogg")) // 1000, "ko")
