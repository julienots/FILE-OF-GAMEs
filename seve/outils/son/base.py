"""Boîte à outils sonore de Sève : bruit, modes, corde pincée, voix à formants, instruments FluidR3."""
import numpy as np, subprocess, tempfile, os, hashlib, mido
from scipy.signal import butter, sosfilt, sosfiltfilt, fftconvolve, lfilter
import soundfile as sf
SR = 44100
SF2 = "/usr/share/sounds/sf2/FluidR3_GM.sf2"
CACHE = os.environ.get("SEVE_CACHE", os.path.join(tempfile.gettempdir(), "seve_son")); os.makedirs(CACHE, exist_ok=True)
RNG = np.random.default_rng(7)
def graine(s): global RNG; RNG = np.random.default_rng(int(hashlib.md5(s.encode()).hexdigest()[:8], 16))
def T(d): return np.arange(int(d * SR)) / SR
def bruit(d): return RNG.standard_normal(int(d * SR))
def rose(d):
    n = int(d * SR); s = np.fft.rfft(RNG.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR); s /= np.sqrt(np.maximum(f, 30)); x = np.fft.irfft(s, n); return x / x.std()
def filtre(x, bas=None, haut=None, o=2):
    if bas: x = sosfilt(butter(o, min(bas, 21000), "high", fs=SR, output="sos"), x)
    if haut: x = sosfilt(butter(o, min(haut, 21000), "low", fs=SR, output="sos"), x)
    return x
def bande(x, f, q=2.0, o=2): b = f / q; return sosfilt(butter(o, [max(20, f - b / 2), min(21000, f + b / 2)], "band", fs=SR, output="sos"), x)
def courbe(d, pts, exp=False):
    """Courbe par points (t, v) ; exp = interpolation géométrique."""
    t = T(d); a = np.array(pts, float); return np.exp(np.interp(t, a[:, 0], np.log(a[:, 1]))) if exp else np.interp(t, a[:, 0], a[:, 1])
def env(d, att=0.002, dec=0.1, maint=0.0, p=1.0):
    t = T(d); e = np.minimum(t / max(att, 1e-4), 1.0); return e * np.exp(-np.maximum(t - att - maint, 0) / dec) ** p
def balaye(x, pts, q=2.0, pas=256):
    """Filtre passe-bande dont le centre suit pts (t, Hz), filtre d'état variable."""
    f = courbe(len(x) / SR + .01, pts, True)[:len(x)]; g = np.tan(np.pi * np.minimum(f, 18000) / SR); k = 1 / q; y = np.empty(len(x)); a = b = 0.0
    for i in range(len(x)):
        gi = g[i]; h = 1 / (1 + gi * (gi + k)); v1 = h * (a + gi * (x[i] - b)); v2 = b + gi * v1; a = 2 * v1 - a; b = 2 * v2 - b; y[i] = v1 * k
    return y
def osc(d, pts, forme="sin", phase=0.0):
    f = courbe(d, pts, True) if isinstance(pts, (list, tuple)) else np.full(int(d * SR), float(pts)); ph = np.cumsum(f) / SR + phase
    if forme == "sin": return np.sin(2 * np.pi * ph)
    if forme == "tri": return 2 * np.abs(2 * (ph % 1) - 1) - 1
    y = np.zeros(len(ph))
    for k in range(1, 24, 1 if forme == "scie" else 2): y += np.where(f * k < 18000, np.sin(2 * np.pi * k * ph) / k, 0)
    return y * .6
def modes(d, ms, choc=None):
    """Corps résonant : liste (Hz, déclin s, ampli)."""
    t = T(d); y = np.zeros(len(t))
    for f, dc, a in ms:
        if f < 19000: y += a * np.exp(-t / dc) * np.sin(2 * np.pi * f * t + RNG.uniform(0, .6))
    y *= np.minimum(t / .0006, 1)
    return y
def bois(d, f, dc=.05, a=1.0): return a * modes(d, [(f * r * RNG.uniform(.985, 1.015), dc / (1 + .6 * i), .8 ** i) for i, r in enumerate((1, 2.57, 3.9, 5.2, 6.9))])
def pierre(d, f, dc=.03, a=1.0): return a * modes(d, [(f * r * RNG.uniform(.97, 1.03), dc / (1 + .25 * i), .85 ** i) for i, r in enumerate((1, 1.31, 1.83, 2.4, 3.17, 4.3, 5.9))])
def verre(d, f, dc=.4, a=1.0): return a * modes(d, [(f, dc, 1), (f * 2.76, dc * .5, .45), (f * 5.4, dc * .25, .2), (f * 1.003, dc, .4)])
def corde(d, f, dc=.996, brillance=.5):
    n = int(SR / f); x = np.zeros(int(d * SR)); x[:n] = RNG.uniform(-1, 1, n); b = np.zeros(n + 2); b[0] = 1; a = np.zeros(n + 2); a[0] = 1; a[n] = -dc * brillance; a[n + 1] = -dc * (1 - brillance); return lfilter([1], a, x)
def grains(d, n, fmin, fmax, dur=(.004, .02), pts=None, q=3):
    """Pluie de petits grains de bruit filtrés : feuilles, éclats, gravier."""
    y = np.zeros(int(d * SR)); pr = None
    if pts is not None: w = courbe(d, pts); w = np.maximum(w, 0); pr = w / w.sum()
    for _ in range(n):
        i = RNG.choice(len(y), p=pr) if pr is not None else RNG.integers(len(y)); L = RNG.uniform(*dur); m = int(L * SR); f = np.exp(RNG.uniform(np.log(fmin), np.log(fmax)))
        g = bande(RNG.standard_normal(m * 2), f, q)[:m * 2] * np.exp(-np.arange(m * 2) / m * 3) * RNG.uniform(.3, 1); j = min(len(y), i + len(g)); y[i:j] += g[:j - i]
    return y
def goutte(d, f0, f1, dc=.05, a=1.0):
    """Bulle d'eau : sinus amorti qui monte."""
    t = T(d); f = f0 + (f1 - f0) * (1 - np.exp(-t / (dc * .6))); return a * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / dc) * np.minimum(t / .0015, 1)
def mets(y, x, t=0.0, g=1.0):
    """Ajoute x dans y à l'instant t (allonge si besoin)."""
    i = int(t * SR); n = i + len(x)
    if n > len(y): y = np.concatenate([y, np.zeros((n - len(y),) + y.shape[1:])])
    y[i:n] += g * x; return y
def mix(*l):
    y = np.zeros(1)
    for e in l: y = mets(y, *e) if isinstance(e, tuple) else mets(y, e)
    return y
def sature(x, g=1.5): return np.tanh(x * g) / np.tanh(g)
def norme(x, c=1.0): return x * c / max(np.abs(x).max(), 1e-9)
_ri = {}
def espace(x, d=.5, g=.15, clair=6000, stereo=False, pre=.008):
    """Petite réverbération par réponse impulsionnelle synthétique."""
    k = (d, clair)
    if k not in _ri:
        r = np.random.default_rng(3); n = int(d * 1.6 * SR); t = np.arange(n) / SR; h = r.standard_normal((n, 2)) * np.exp(-6.9 * t / d)[:, None]
        h = np.stack([filtre(h[:, c], 180, clair) for c in (0, 1)], -1)
        for i in range(9): h[int(SR * (pre + .004 * i * (1 + .13 * i))) % n] += r.choice([-1, 1], 2) * 6 * .8 ** i
        _ri[k] = h / np.sqrt((h ** 2).sum(0))
    h = _ri[k]
    if x.ndim == 1 and not stereo: w = fftconvolve(x, h[:, 0]); y = w * g; y[:len(x)] += x; return y
    s = x if x.ndim == 2 else np.stack([x, x], -1); w = np.stack([fftconvolve(s[:, c], h[:, c]) for c in (0, 1)], -1); y = w * g; y[:len(s)] += s; return y
def fluid(mid, gain=.5):
    """Rend un fichier MIDI à sec par FluidR3."""
    h = hashlib.md5(open(mid, "rb").read() + str(gain).encode()).hexdigest(); w = f"{CACHE}/{h}.wav"
    if not os.path.exists(w): subprocess.run(["fluidsynth", "-ni", "-R", "0", "-C", "0", "-g", str(gain), "-r", str(SR), "-O", "float", "-T", "wav", "-F", w + ".tmp", SF2, mid], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); os.replace(w + ".tmp", w)
    return sf.read(w)[0]
def inst(prog, notes, d=None, batterie=False, stereo=False):
    """Notes (t, midi, durée, vélocité) jouées par un instrument GM."""
    m = mido.MidiFile(ticks_per_beat=1000); tr = mido.MidiTrack(); m.tracks.append(tr); ch = 9 if batterie else 0; tr.append(mido.MetaMessage("set_tempo", tempo=1000000)); tr.append(mido.Message("program_change", channel=ch, program=prog, time=0)); ev = []
    for t, n, du, v in notes: ev += [(t, 1, n, v), (t + du, 0, n, 0)]
    ev.sort(); c = 0
    for t, on, n, v in ev: k = int(round(t * 1000)); tr.append(mido.Message("note_on", channel=ch, note=int(n), velocity=int(v), time=k - c)); c = k
    tr.append(mido.MetaMessage("end_of_track", time=int(1000 * 2)))
    p = f"{CACHE}/t{os.getpid()}.mid"; m.save(p); x = fluid(p); x = x if stereo else x.mean(1)
    if d: x = x[:int(d * SR)].copy()
    return x
# ---------- Voix ----------
VOY = {"a": (800, 1250, 2700, 3700), "e": (480, 1900, 2600, 3700), "E": (620, 1800, 2600, 3700), "i": (300, 2300, 3100, 3800), "o": (460, 850, 2550, 3500), "O": (600, 980, 2600, 3500), "u": (310, 720, 2350, 3400), "y": (290, 1800, 2250, 3400), "m": (250, 1100, 2100, 3300), "9": (520, 1450, 2400, 3500), "r": (420, 1250, 1750, 3300)}
def voix(pts, taille=1.0, pente=-9, souffle=.08, grogne=0.0, fg=.5, tremble=.012, vib=(0, 5.5), croasse=0.0, nez=0.0, larg=1.0, sat=1.0):
    """Voix stylisée. pts : (t, f0, ampli, voyelle). taille < 1 = grande gueule. grogne : sous-harmonique ; croasse : pulsations en Hz."""
    d = pts[-1][0] + .02; t = T(d); tp = [p[0] for p in pts]; f0 = np.exp(np.interp(t, tp, np.log([p[1] for p in pts]))); am = np.interp(t, tp, [p[2] for p in pts])
    lis = lambda s: filtre(RNG.standard_normal(len(t)), None, s, 1); j = lis(18); j /= j.std() + 1e-9
    f0 = f0 * (1 + tremble * j) * (1 + vib[0] * np.sin(2 * np.pi * vib[1] * t)); ph = np.cumsum(f0) / SR
    F = np.stack([np.interp(t, tp, [VOY[p[3]][k] for p in pts]) for k in range(4)]) / taille
    k0 = max(1, int(SR * .012)); ker = np.hanning(k0 * 2 + 1); ker /= ker.sum(); F = np.stack([np.convolve(np.pad(x, k0, "edge"), ker, "valid") for x in F]); am = np.convolve(np.pad(am, k0, "edge"), ker, "valid")
    B = np.array([90, 110, 170, 260])[:, None] * larg; G = np.array([1, .75, .45, .28])[:, None]
    def gain(f):
        g = sum(G[i] / np.sqrt(1 + ((f - F[i]) / B[i]) ** 2) for i in range(4))
        if nez: g = g * (1 - nez * np.exp(-((f - 900) / 250) ** 2)) + nez * .5 / np.sqrt(1 + ((f - 1100 / taille) / 150) ** 2)
        return g + .02
    y = np.zeros(len(t)); m = int(min(90, 14000 / f0.min()))
    for k in range(1, m + 1):
        f = k * f0; on = f < 15000
        if not on.any(): break
        y += on * k ** (pente / 6.02) * gain(f) * np.sin(2 * np.pi * k * ph + .3 * k)
    if grogne: y *= 1 + grogne * np.sin(2 * np.pi * fg * ph) + grogne * .6 * filtre(RNG.standard_normal(len(t)), None, 60, 1) * 12
    if croasse: c = (np.cumsum(np.full(len(t), croasse)) / SR + .05 * j * .2) % 1; y *= np.exp(-c * 3.2) * 1.8
    if souffle:
        n = 1024; h = n // 4; w = np.hanning(n); b = RNG.standard_normal(len(t) + n); o = np.zeros(len(b) + n); fr = np.fft.rfftfreq(n, 1 / SR)
        for i in range(0, len(t), h):
            q = min(i + n // 2, len(t) - 1); gg = sum(G[a] * (1 + .5 * a) / np.sqrt(1 + ((fr - F[a, q]) / (B[a, 0] * 2.5)) ** 2) for a in range(4)); o[i:i + n] += np.fft.irfft(np.fft.rfft(b[i:i + n] * w) * gg) * w
        y = y / (np.abs(y).max() + 1e-9) + souffle * .22 * filtre(o[:len(t)], None, 5200, 1) / (o.std() + 1e-9)
    y = norme(y * am); return sature(y, sat) if sat > 1 else y
# ---------- Finition ----------
def rms_max(x, w=.05):
    m = x if x.ndim == 1 else x.mean(1); k = int(w * SR); p = np.convolve(m ** 2, np.ones(k) / k, "same") if len(m) > k else np.array([(m ** 2).mean()]); return np.sqrt(p.max())
def telephone(x):
    """Un haut-parleur de téléphone ne rend rien sous 200 Hz : on allège le grave et on l'évoque par ses harmoniques."""
    if x.ndim == 2: return np.stack([telephone(x[:, c]) for c in (0, 1)], -1)
    b = filtre(x, None, 170, 2); m = np.abs(b).max() + 1e-9; h = filtre(np.tanh(5 * b / m + .6) - np.tanh(.6), 230, 1100, 2); return x - .4 * b + .55 * m * h
def finit(x, niveau=-14.0, crete=-1.5, fin=.02, garde=-62):
    """Coupe les silences, adoucit les bords, règle le niveau (RMS max sur 50 ms) sans dépasser la crête."""
    m = np.abs(x if x.ndim == 1 else x.max(1)); s = m.max() * 10 ** (garde / 20); i = np.where(m > s)[0]; a, b = max(0, i[0] - 20), min(len(m), i[-1] + int(.01 * SR)); x = x[a:b].copy()
    x = telephone(x - x.mean(0)); n = min(int(fin * SR), len(x) // 3); e = np.ones(len(x)); e[-n:] = np.cos(np.linspace(0, np.pi / 2, n)) ** 2; k = min(44, len(x)); e[:k] *= np.linspace(0, 1, k); x = x * (e if x.ndim == 1 else e[:, None])
    g = 10 ** (niveau / 20) / max(rms_max(filtre(x if x.ndim == 1 else x.mean(1), 180, None, 1)), rms_max(x) * .6, 1e-9); x = x * g; c = 10 ** (crete / 20)
    if np.abs(x).max() > c:
        s = .7 * c; ab = np.abs(x); x = np.where(ab > s, np.sign(x) * (s + (c - s) * np.tanh((ab - s) / (c - s))), x)
    return x
