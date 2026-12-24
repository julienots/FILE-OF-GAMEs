"""Établi sonore de THOR : lecture des sources CC0, filtres, modes, bruits sculptés, foudre physique, voix de monstre, salles, écriture.
Sources : voir docs/SONS.md. Chemins modifiables par les variables REF_SONS (jeux précédents) et REF_ORCH (VSCO 2 CE, VCSL)."""
import os
for v in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS"): os.environ.setdefault(v, "1")
import numpy as np, subprocess, hashlib, glob, json, functools
from scipy import signal
from scipy.ndimage import maximum_filter1d, gaussian_filter1d, uniform_filter1d
SR = 44100; PI2 = 2 * np.pi
ICI = os.path.dirname(os.path.abspath(__file__)); RACINE = os.path.normpath(ICI + "/../.."); AUDIO = os.environ.get("THOR_AUDIO", RACINE + "/audio")
REF = os.environ.get("REF_SONS", "/opt/ref"); ORCH = os.environ.get("REF_ORCH", "/opt/son_ref")
DOS = {"mal": REF + "/malnuit/kit/son/", "maln": REF + "/malnuit/son/", "isk": REF + "/iskar/audio/sfx/", "oeuf": REF + "/avant-loeuf/son/",
       "idio": ORCH + "/VCSL/Idiophones/Struck Idiophones/", "peau": ORCH + "/VCSL/Membranophones/Struck Membranophones/", "vcsl": ORCH + "/VCSL/", "vsco": ORCH + "/VSCO-2-CE/", "perc": ORCH + "/VSCO-2-CE/Percussion/", "geant": ORCH + "/VSCO-2-CE/VSCO 1 Percussion/drums/other/ethnic/giant/", "div": ORCH + "/VSCO-2-CE/VSCO 1 Percussion/"}
def G(s): return np.random.default_rng(int(hashlib.md5(str(s).encode()).hexdigest()[:8], 16))
def T(d): return np.arange(int(d * SR)) / SR
def N(d): return int(d * SR)
@functools.lru_cache(400)
def _lit(p):
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"], capture_output=True).stdout; x = np.frombuffer(r, "<f4").astype(float)
    if not len(x): raise FileNotFoundError(p)
    return x
def E(nom, a=0., b=None, r=1., serre=True):
    """Extrait d'une source « dossier:fichier », de a à b secondes, joué à la vitesse r (r < 1 : plus grave et plus lent), crête à 1."""
    k, f = nom.split(":", 1); p = DOS[k] + f
    if not os.path.splitext(p)[1]: p += ".ogg" if k in ("mal", "maln", "isk", "oeuf") else ".wav"
    x = _lit(p); x = x[N(a):N(b) if b else None].copy()
    if serre:
        i = np.argmax(np.abs(x) > np.abs(x).max() * .03); x = x[max(0, i - 40):]
    x = x - x.mean(); n = min(60, len(x)); x[:n] *= np.linspace(0, 1, n); m = min(N(.07) if b else N(.02), len(x) // 4); x[-m:] *= np.cos(np.linspace(0, np.pi / 2, m)) ** 2
    if r != 1.: x = vite(x, r)
    return x / (np.abs(x).max() + 1e-12)
def vite(x, r):
    """Varispeed constant (r nombre) ou variable (r tableau de vitesses en entrée de sortie)."""
    if np.isscalar(r):
        n = int(len(x) / r); pos = np.arange(n) * r
    else: pos = np.cumsum(r); pos = pos[pos < len(x) - 3]
    X = signal.sosfiltfilt(signal.butter(6, min(.98, .92 / np.max(r)), output="sos"), x) if np.max(r) > 1.01 else x
    i = pos.astype(int).clip(1, len(X) - 3); f = pos - i; a, b, c, d = X[i - 1], X[i], X[i + 1], X[i + 2]
    return b + .5 * f * (c - a + f * (2 * a - 5 * b + 4 * c - d + f * (3 * (b - c) + d - a)))
def F(x, lo=None, hi=None, o=2):
    if lo and hi: s = signal.butter(o, [lo, min(hi, 21000)], "band", fs=SR, output="sos")
    elif lo: s = signal.butter(o, lo, "high", fs=SR, output="sos")
    else: s = signal.butter(o, min(hi, 21000), "low", fs=SR, output="sos")
    return signal.sosfilt(s, x)
def cloche(x, f, g, q=1.):
    """Égaliseur en cloche, g en dB."""
    A = 10 ** (g / 40); w = PI2 * f / SR; al = np.sin(w) / (2 * q); c = np.cos(w); return signal.lfilter(np.array([1 + al * A, -2 * c, 1 - al * A]) / (1 + al / A), [1, -2 * c / (1 + al / A), (1 - al / A) / (1 + al / A)], x)
def C(d, *pts, exp=False):
    """Courbe par points (t, v)."""
    a = np.array(pts, float); t = T(d); return np.exp(np.interp(t, a[:, 0], np.log(a[:, 1]))) if exp else np.interp(t, a[:, 0], a[:, 1])
def dec(d, tau, att=.001): t = T(d); return np.minimum(1, t / att) * np.exp(-t / tau)
def u(x): return x / (np.sqrt((x ** 2).mean()) + 1e-12) * .2
def fond(x, tau, att=.001): t = np.arange(len(x)) / SR; return x * np.minimum(1, t / att) * np.exp(-t / tau)
def mets(o, x, t=0., g=1.):
    i = int(t * SR)
    if i < 0: x = x[..., -i:]; i = 0
    n = min(x.shape[-1], o.shape[-1] - i)
    if n > 0: o[..., i:i + n] += x[..., :n] * g
    return o
def Z(d): return np.zeros(N(d))
def somme(*xs):
    """Superpose des couches (signal, instant, gain)."""
    n = max(int(t * SR) + len(x) for x, t, g in xs); o = np.zeros(n)
    for x, t, g in xs: mets(o, x, t, g)
    return o
def osc(f, ph=0.): return np.sin(PI2 * (np.cumsum(f) / SR + ph))
def bruit(d, s): return G(s).standard_normal(N(d))
def modes(d, fs, taus, amps, s=0, jit=.0):
    r = G(s); t = T(d); o = np.zeros(len(t))
    for f, e, a in zip(fs, taus, amps):
        f = f * (1 + jit * r.standard_normal())
        if f < 19000: o += a * np.sin(PI2 * f * t + r.uniform(0, .5)) * np.exp(-t / e)
    return o * np.minimum(1, t / .0004)
def boum(d, f0, f1, chute=12., tau=.4, dur=2.2):
    """Coup grave : hauteur qui tombe, saturé pour rester audible sur un haut-parleur de téléphone."""
    t = T(d); f = f1 + (f0 - f1) * np.exp(-chute * t); x = np.sin(PI2 * np.cumsum(f) / SR) * np.exp(-t / tau); return np.tanh(dur * x) / np.tanh(dur)
def coup_grave(d, f0, f1, tau, s=0):
    """Choc grave sans son de boîte à rythmes : hauteur instable, souffle de basse, chute rapide de l'amplitude."""
    q = G(("cg", s, f0, tau)); t = T(d); n = len(t); f = (f1 + (f0 - f1) * np.exp(-18 * t)) * (1 + .22 * F(q.standard_normal(n), None, 18) * 22); e = np.exp(-(t / tau) ** .8); x = np.sin(PI2 * np.cumsum(f) / SR) * e * .55 + F(q.standard_normal(n), min(f0, f1), max(f0, f1) * 1.6) * e * 3.2 + F(q.standard_normal(n), 90, 420) * np.exp(-t / (tau * .35)) * .9; return x * np.minimum(1, t / .0008) / (np.abs(x).max() + 1e-9)
def equilibre(x, grave=-1., aigu=-8., mx=10., loop=False):
    """Rééquilibre trois bandes (< 120, 120-1600, > 1600 Hz) sur la partie la plus forte : grave et aigu = niveaux voulus face au médium, en dB (plafond pour le grave, plancher pour l'aigu)."""
    X = np.atleast_2d(x); m = X.mean(0); w = N(.35); n = len(m)
    if n > w and not loop: e = np.cumsum(np.concatenate([[0], m ** 2])); i = np.argmax(e[w:] - e[:-w]); m = m[max(0, i - 400):i + w]
    P = np.abs(np.fft.rfft(m * 1.)) ** 2; f = np.fft.rfftfreq(len(m), 1 / SR); db = lambda a, b: 10 * np.log10(P[(f >= a) & (f < b)].sum() + 1e-12); B, M, H = db(25, 120), db(120, 1600), db(1600, 14000)
    gb = np.clip(grave - (B - M), -mx, 0); gh = np.clip(aigu - (H - M), 0, mx); k = n if loop else n + 4096; F_ = np.fft.rfft(X, k); fr = np.maximum(np.fft.rfftfreq(k, 1 / SR), 1); g = np.interp(np.log2(fr), np.log2([30, 85, 190, 900, 3200, 9000, 16000]), [gb, gb, 0, 0, gh, gh, gh * .6]); y = np.fft.irfft(F_ * 10 ** (g / 20), k)[:, :n]; return y if x.ndim == 2 else y[0]
def corps_tel(x, g=.5, f=130):
    """Ajoute des harmoniques du grave entre 130 et 700 Hz : la basse se devine sur un petit haut-parleur."""
    b = F(x, hi=f, o=3); m = np.abs(b).max() + 1e-9; h = F(np.tanh(4 * b / m) + .5 * np.abs(b / m), 130, 700); return x + g * m * h
def sature(x, k): m = np.abs(x).max() + 1e-12; return np.tanh(k * x / m) / np.tanh(k)
def vent(d, fc, oc=.8, amp=1., s=0, tilt=0., n=2048):
    """Bruit dont la bande suit fc(t) (Hz) avec une largeur oc (octaves) : air, souffle, flammes. fc, oc, amp : nombres ou courbes."""
    m = N(d); r = G(s); L = m + 2 * n; X = np.fft.rfft(np.lib.stride_tricks.sliding_window_view(r.standard_normal(L + n), n)[::n // 4] * np.hanning(n)); k = X.shape[0]
    q = lambda v: np.full(k, float(v)) if np.isscalar(v) else np.interp(np.arange(k) * n / 4 - n, np.arange(len(v)), v); f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 10)
    c, o, a = q(fc), q(oc), q(amp); W = np.exp(-.5 * (np.log2(f[None] / c[:, None]) / o[:, None]) ** 2) * a[:, None] * (f[None] / 1000) ** tilt / np.sqrt(np.maximum(c[:, None] * o[:, None], 40) / 1000)
    y = np.fft.irfft(X * W) * np.hanning(n); out = np.zeros(L + 2 * n)
    for i in range(k): out[i * n // 4:i * n // 4 + n] += y[i]
    return out[n:n + m] / 12
def periodique(d, forme, s=0):
    """Bruit exactement périodique de d secondes (boucle parfaite) ; forme(f) = amplitude."""
    n = N(d); X = np.fft.rfft(G(s).standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR); X *= forme(np.maximum(f, 5)); X[f < 18] = 0; x = np.fft.irfft(X, n); return x / x.std()
def lfo(d, periodes, s=0, bas=.0):
    """Ondulation lente et périodique sur d : somme de cycles entiers, ramenée entre bas et 1."""
    r = G(s); t = T(d) / d; x = sum(np.sin(PI2 * (k * t + r.random())) / (i + 1.5) for i, k in enumerate(periodes)); x = (x - x.min()) / (np.ptp(x) + 1e-9); return bas + (1 - bas) * x
def boucle(x, f=.6):
    """Raccord par fondu croisé à puissance constante : la fin rejoint le début."""
    n = N(f); w = np.linspace(0, np.pi / 2, n); y = x[..., n:].copy(); y[..., -n:] = y[..., -n:] * np.cos(w) + x[..., :n] * np.sin(w); return y
def etire(x, k, n=8192, s=0):
    """Étirement extrême (phases tirées au hasard) : transforme un son en nappe."""
    r = G(s); w = (1 - np.linspace(-1, 1, n) ** 2) ** 1.25; h = n // 2; pas = h / k; x = np.concatenate([np.zeros(n // 2), x, np.zeros(n)]); m = int((len(x) - n) / pas); o = np.zeros((m + 2) * h + n)
    for i in range(m):
        a = int(i * pas); X = np.abs(np.fft.rfft(x[a:a + n] * w)); o[i * h:i * h + n] += np.fft.irfft(X * np.exp(1j * r.uniform(0, PI2, len(X))), n) * w
    return o / (np.abs(o).max() + 1e-9)
def grains(o, src, inst, s=0, r=(.5, 1.3), dur=(.02, .09), g=(.2, 1.), dct=None):
    """Sème dans o des grains pris dans la liste de sons src, aux instants inst (s)."""
    q = G(s)
    for t in inst:
        x = src[q.integers(len(src))]; L = int(q.uniform(*dur) * SR); v = q.uniform(*r); m = int(L * v) + 4
        if len(x) <= m + 4: a = 0; m = len(x) - 1
        else: a = q.integers(0, len(x) - m)
        y = vite(x[a:a + m], v); e = np.exp(-np.arange(len(y)) / (len(y) * .3)) * np.minimum(1, np.arange(len(y)) / 25); mets(o, y * e / (np.abs(y).max() + 1e-6), t, q.uniform(*g) ** 1.5)
    return o
# --- Salles -----------------------------------------------------------------------------------------------------------
SALLES = {"seche": (.35, 6000, .1, 9), "piece": (.8, 4500, .25, 14), "temple": (3.6, 3000, .5, 26), "crypte": (2.2, 1900, .5, 20), "vallee": (4.5, 1400, .9, 9), "gouffre": (7., 1500, .8, 16), "bois": (1.4, 3200, .4, 24), "plaque": (2.8, 7500, .2, 0), "orch": (2.9, 3800, .35, 18), "cathedrale": (5.5, 2800, .5, 22)}
@functools.lru_cache(64)
def IR(nom, c=0):
    """Réponse impulsionnelle : premières réflexions puis champ diffus, déclin plus long dans le grave que dans l'aigu."""
    d, hi, pre, nb = SALLES[nom]; r = G(nom + str(c)); L = N(d); t = np.arange(L) / SR; h = np.zeros(L); w = r.standard_normal(L); b = [20, 160, 500, 1500, 4500, 16000]
    for i in range(5):
        k = d * (1.25, 1.1, .85, .55, .3)[i]; q = 1. if b[i] < hi else (hi / b[i]) ** 1.6; h += F(w, b[i], b[i + 1]) * np.exp(-6.9 * t / k) * q
    h *= np.minimum(1, t / (.012 + pre * .04))
    e = np.zeros(L); tm = .004 + pre * .12 * np.sort(r.random(nb)) ** 1.3
    for u in tm: e[min(L - 1, int(u * SR))] += r.choice([-1, 1]) * r.uniform(.4, 1) / (1 + u * 12)
    if nom == "vallee":
        for u in (.31, .58, .93, 1.37, 1.9): j = N(u * r.uniform(.92, 1.08)); m = N(.12); h[j:j + m] += F(r.standard_normal(m), 60, 1500) * np.hanning(m) * 5 * np.exp(-u * 1.1)
    h[N(d * .97):] *= np.linspace(1, 0, L - N(d * .97)); h /= np.sqrt((h ** 2).sum()); e = F(e, None, hi * 1.5); e /= np.sqrt((e ** 2).sum()) + 1e-9; h = h + .55 * e; return h / np.sqrt((h ** 2).sum())
def salle(x, nom="piece", wet=.3, queue=True, sec=1., bas=90, stereo=False):
    if x.ndim == 1 and stereo: x = np.array([x, x])
    if x.ndim == 2: return np.array([_salle(c, nom, wet, queue, sec, bas, i) for i, c in enumerate(x)])
    return _salle(x, nom, wet, queue, sec, bas, 0)
def _salle(x, nom, wet, queue, sec, bas, c):
    h = IR(nom, c); n = len(x) + (len(h) if queue else 0); w = signal.fftconvolve(F(x, bas) if bas else x, h)[:n]; w = np.pad(w, (0, n - len(w))); o = np.zeros(n); o[:len(x)] = x * sec; return o + wet * w
def salle_boucle(x, nom, wet, sec=1.):
    """Réverbération circulaire : la queue revient au début, boucle sans couture."""
    x = np.atleast_2d(x); n = x.shape[1]; o = []
    for c, y in enumerate(x):
        h = IR(nom, c); h = np.pad(h, (0, (-len(h)) % n)).reshape(-1, n).sum(0); o.append(sec * y + wet * np.fft.irfft(np.fft.rfft(y) * np.fft.rfft(h), n))
    return np.array(o)
# --- Foudre -----------------------------------------------------------------------------------------------------------
def tonnerre(d, dist, s=0, haut=3200, branches=4, pas=5.):
    """Tonnerre calculé : canal brisé en milliers de segments, chacun émet une onde en N qui arrive selon sa distance (341 m/s) et perd ses aigus en route."""
    r = G(("foudre", s)); P = []
    def canal(p, dirn, L):
        k = int(L / pas); a = np.cumsum(r.normal(0, .22, (k, 3)), 0) * .55 + r.normal(0, .55, (k, 3)); v = dirn + a - uniform_filter1d(a, 60, axis=0) * .4; v /= np.linalg.norm(v, axis=1, keepdims=True); q = p + np.cumsum(v * pas, 0); return q, v
    q, v = canal(np.array([dist, 0., 0.]), np.array([.15 * r.normal(), .3 * r.normal(), 1.]), haut); P.append((q, v, 1.))
    for _ in range(branches): i = r.integers(int(len(q) * .15), len(q)); b = canal(q[i], np.array([r.normal(), r.normal(), -.3]), haut * r.uniform(.1, .4)); P.append((*b, .55))
    banques = np.array([30, 120, 300, 700, 1400, 2600, 1e9]); coup = [14000, 7000, 3200, 1500, 750, 380, 240]; o = np.zeros(N(d)); t0 = None
    imp = [np.zeros(N(d) + 1) for _ in coup]; R0 = min(np.linalg.norm(q, axis=1).min() for q, v, g in P)
    for q, v, g in P:
        R = np.linalg.norm(q, axis=1); n = q / R[:, None]; cs = np.abs((n * v).sum(1)); amp = g * (1 - .75 * cs) / R * r.uniform(.5, 1.4, len(R)); i = ((R - R0) / 341 * SR).astype(int); ok = i < N(d); b = np.searchsorted(banques, R)
        for k in range(7): m = ok & (b == k); np.add.at(imp[k], i[m], amp[m])
    for k, h in enumerate(imp):
        if not h.any(): continue
        m = int(SR * (.0028, .0035, .0045, .006, .009, .013, .018)[k]); w = np.linspace(1, -1, m); w[:max(2, m // 40)] *= np.linspace(0, 1, max(2, m // 40)); o += F(signal.fftconvolve(h, w)[:N(d)], None, coup[k])
    o = F(o, 24); return o / np.abs(o).max()
def etincelles(d, inst, s=0, f=(1800, 9000), g=(.2, 1.), tau=(.0004, .003)):
    """Claquements d'arc : impulsions très brèves dans de petites résonances."""
    q = G(("et", s)); o = np.zeros(N(d))
    for t in inst: m = 500; fr = np.exp(q.uniform(*np.log(f))); y = np.sin(PI2 * fr * np.arange(m) / SR + q.uniform(0, 6)) * np.exp(-np.arange(m) / (q.uniform(*tau) * SR)); y[:20] += q.standard_normal(20) * np.exp(-np.arange(20) / 5); mets(o, y, t, q.uniform(*g) ** 2)
    return o
def gresille(d, env, s=0, f0=100., dens=900):
    """Arc entretenu : bruit déchiré au rythme du secteur, trous irréguliers, salves d'étincelles sur les crêtes."""
    q = G(("gr", s)); t = T(d); n = len(t); e = env if not np.isscalar(env) else np.full(n, float(env)); ph = np.cumsum(f0 * (1 + .9 * F(q.standard_normal(n), None, 9) * 40 * .2)) / SR; porte = np.maximum(0, np.sin(PI2 * ph)) ** 5; k = np.arange(0, d + .1, .013); ir = np.interp(t, k, q.random(len(k)) ** 2.2); ir2 = np.interp(t, k * 1.0, (q.random(len(k)) > .55) * 1.); m = ir * (.25 + .75 * ir2)
    inst = np.nonzero(q.random(n) < porte * m * e * dens / SR)[0] / SR; et = etincelles(d, inst[:7000], s, (1500, 11000)); b = q.standard_normal(n); cr = F(b, 2200, 14000) * porte * m * e + .5 * F(b, 700, 2600) * porte ** .6 * m * e; ron = F(np.tanh(4 * np.sin(PI2 * ph)) * m * e, 180, 2400) * .07; return (et * .8 + cr * .8 + ron) * 1.1
# --- Voix de créatures --------------------------------------------------------------------------------------------------
VOY = {"a": (730, 1120, 2450, 3400), "o": (520, 860, 2350, 3300), "ou": (320, 800, 2240, 3200), "e": (530, 1840, 2480, 3500), "i": (290, 2200, 3000, 3700), "eu": (470, 1350, 1700, 3300), "an": (650, 1000, 2500, 3400), "r": (480, 1150, 1500, 2700)}
def bouche(x, voy, taille=1., n=1024, larg=1.):
    """Résonances d'une gorge : voy = [(t relatif, voyelle)], taille < 1 = créature plus grande."""
    m = len(x); X = np.pad(x, (n, 2 * n)); f = np.fft.rfftfreq(n, 1 / SR); w = np.hanning(n); idx = np.arange(0, m + n, n // 4); V = np.array([VOY[v] for _, v in voy], float); tv = np.array([t for t, _ in voy]); o = np.zeros(len(X)); fr = np.lib.stride_tricks.sliding_window_view(X, n)[idx] * w; S = np.fft.rfft(fr); u = np.clip((idx - n / 2) / m, 0, 1)
    Fm = np.array([np.interp(u, tv, V[:, k]) for k in range(4)]).T * taille; H = np.zeros((len(idx), len(f)))
    for k, (bw, a) in enumerate(((95, 1.), (120, .75), (190, .42), (300, .25))): b = bw * larg * max(.55, taille) ; H += a / (1 + ((f[None] - Fm[:, k:k + 1]) / b) ** 2)
    H += .02; y = np.fft.irfft(S * H) * w
    for i, a in enumerate(idx): o[a:a + n] += y[i]
    return o[n:n + m] / 1.5
def gorge(d, f0, voy, amp, s=0, rauque=.4, souffle=.25, sous=.4, taille=1., voix=1, ecart=.02, larg=1.):
    """Cri de gorge : impulsions glottales irrégulières, sous-harmoniques, souffle modulé, résonances. f0, amp : courbes."""
    out = np.zeros(N(d))
    for v in range(voix):
        q = G(("gorge", s, v)); n = len(out); lent = F(q.standard_normal(n), None, 7) * 45; vif = F(q.standard_normal(n), None, 90) * 12; f = f0 * (1 + ecart * (v - (voix - 1) / 2) * 2 + .012 * lent + .035 * rauque * vif); ph = np.cumsum(f) / SR + q.random(); p = ph % 1
        g = np.where(p < .55, np.sin(np.pi * p / .55) ** 2, 0); g = np.diff(g, prepend=0) * 60; k = np.floor(ph).astype(int); al = 1 + rauque * q.uniform(-.8, .6, k.max() + 2)[k]; al *= 1 - sous * .75 * (k % 2) - sous * .3 * (k % 3 == 0)
        rg = 1 + rauque * .8 * np.tanh(3 * F(q.standard_normal(n), 25, 75) * 5); b = F(q.standard_normal(n), 300, 8000) * (.35 + .65 * (p < .5)); out += (g * al * rg + souffle * b * 1.4) * amp
    y = bouche(out / voix ** .5, voy, taille, larg=larg); return y / (np.abs(y).max() + 1e-9)
# --- Mesure et écriture ---------------------------------------------------------------------------------------------------
_K = (signal.butter(2, 60, "high", fs=SR, output="sos"),)
def sonie(x, fen=.4):
    """Sonie momentanée maximale (pondération K simplifiée BS.1770, fenêtre fen), en LUFS."""
    x = np.atleast_2d(x); e = 0
    for c in x: y = signal.sosfilt(_K[0], c); y = y + .58 * F(y, 1500); e = e + y ** 2
    m = N(fen); e = np.pad(e, (0, max(0, m - e.shape[-1]))); c = np.concatenate([[0], np.cumsum(e)]); return -.691 + 10 * np.log10((c[m:] - c[:-m]).max() / m + 1e-12)
def limite(x, gain=0., plafond=.86, rel=.06):
    """Limiteur à anticipation : gain en dB puis plafond, sans écrêtage."""
    y = np.atleast_2d(x) / (np.abs(x).max() + 1e-12) * 10 ** (gain / 20); m = np.abs(y).max(0); w = N(.004); g = np.minimum(1, 1 / np.maximum(maximum_filter1d(m, 2 * w + 1), 1e-9)); a = np.exp(-1 / (rel * SR)); L = np.log(g); r = L.copy(); pas = 32; k = L[:len(L) // pas * pas].reshape(-1, pas).min(1) if len(L) >= pas else L[:1]; e = np.empty(len(k)); v = 0.; A = a ** pas
    for i, u in enumerate(k): v = min(u, v * A); e[i] = v
    r = np.minimum(L, np.interp(np.arange(len(L)), np.arange(len(k)) * pas + pas / 2, e)); g = np.exp(uniform_filter1d(r, w)); y = y * g * plafond; y = np.clip(y, -plafond, plafond); return y if x.ndim == 2 else y[0]
def encode(x, p, q):
    x = np.atleast_2d(x); subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(x.shape[0]), "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", str(q), p], input=x.T.astype("<f4").tobytes(), check=True)
def decode(p):
    ch = int(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "csv=p=0", p], capture_output=True, text=True).stdout.strip() or 1); return np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-f", "f32le", "-"], capture_output=True).stdout, "<f4").reshape(-1, ch).T.astype(float)
def ecrit(nom, x, gain=3., q=3, impact=False, loop=False, fin=.12, seuil=-47, dossier="", bas=26, crete=.86, verbeux=True, grave=-1., aigu=-9., cible=None):
    """Coupe, limite, encode, relit et garantit la crête sous -1 dBFS après décodage."""
    x = np.asarray(x, float); st = x.ndim == 2
    if grave is not None: x = equilibre(x, grave, aigu, loop=loop)
    if loop: X = np.fft.rfft(x); f = np.fft.rfftfreq(x.shape[-1], 1 / SR); x = np.fft.irfft(X * (1 / np.sqrt(1 + (bas / np.maximum(f, .01)) ** 6)), x.shape[-1])
    else: x = signal.sosfilt(signal.butter(2, bas, "high", fs=SR, output="sos"), x)
    if cible is not None: gain = cible - sonie(x / np.abs(x).max()) - 20 * np.log10(crete)          # niveau voulu en jeu, inscrit dans le fichier (musiques, ambiances)
    if loop: # limite sur trois tours pour rester périodique
        n = x.shape[-1]; y = limite(np.concatenate([x[..., -N(.5) if n > N(.5) else 0:], x, x[..., :N(.5)]], -1), gain, crete); a = y.shape[-1] - n - min(n, N(.5)); x = y[..., a:a + n]
        if nom.startswith("amb_"): e = uniform_filter1d(np.abs(x).max(0), N(.03), mode="wrap"); x = np.roll(x, -int(np.argmin(e)), -1)          # le raccord tombe au point le plus calme : le codeur y déborde le moins
    else:
        m = np.abs(x).max(0) if st else np.abs(x); 
        if impact: i = np.argmax(m > m.max() * .06); i = max(0, i - 60); x = x[..., i:].copy(); x[..., :40] *= np.linspace(0, 1, 40)
        x = limite(x, gain, crete); m = np.abs(x).max(0) if st else np.abs(x); e = maximum_filter1d(m, 401); j = np.nonzero(e > 10 ** (seuil / 20))[0]; x = x[..., :j[-1] + 1].copy(); k = min(N(fin), x.shape[-1] // 3); x[..., -k:] *= np.cos(np.linspace(0, np.pi / 2, k)) ** 2
    os.makedirs(AUDIO + "/" + dossier, exist_ok=True); p = f"{AUDIO}/{dossier}{nom}.ogg"; pic = 9
    for _ in range(4):
        encode(x, p, q); y = decode(p); pic = np.abs(y).max()
        if pic <= .889: break
        x = x * (.875 / pic)
    if verbeux: print(f"{nom:20s} {x.shape[-1]/SR:6.2f}s crête {20*np.log10(pic):5.1f} sonie {sonie(y):6.1f} {os.path.getsize(p)//1024:4d} Ko", flush=True)
    return x
def lance(table, args):
    """Exécute les fabriques demandées : table = {nom: fonction()}."""
    for k, f in table.items():
        if not args or any(k.startswith(a) for a in args): f()
