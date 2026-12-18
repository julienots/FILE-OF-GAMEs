#!/usr/bin/env python3
"""BRUME - procedural audio generator.

Synthesises every sound of the game from scratch (no samples, no downloads):
filtered / spectrally-shaped noise with slow random modulation, resonator
banks, additive synthesis, synthetic convolution reverb.

Usage:  python3 brume/tools/gen_audio.py [name ...]
Output: brume/audio/*.wav  (16-bit PCM)

Requires numpy + scipy.  Deterministic (fixed seeds).
"""
import os
import sys
import wave
import time

import numpy as np
import scipy.signal as sg
from scipy.interpolate import CubicSpline

SR = 44100          # SFX / ambience rate
MSR = 22050         # music rate (mono, keeps the APK small)
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "audio")

LOOPS = {}          # name -> True for files that must loop seamlessly


# ---------------------------------------------------------------- utilities
def rms(x):
    return float(np.sqrt(np.mean(np.square(x)) + 1e-20))


def nr(x):
    """normalise to unit RMS"""
    return x / rms(x)


def dbg(d):
    return 10.0 ** (d / 20.0)


def write_wav(name, x, sr):
    x = np.asarray(x, dtype=np.float64)
    ch = 1 if x.ndim == 1 else x.shape[1]
    rng = np.random.default_rng(777)
    dither = (rng.random(x.shape) - rng.random(x.shape)) * 0.5  # TPDF, +-0.5 LSB
    y = np.clip(np.round(x * 32767.0 + dither), -32768, 32767).astype("<i2")
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(y.tobytes())
    return path


def normalize(x, peak_db=-3.0, rms_max_db=None, crest=None):
    x = x - np.mean(x, axis=0)
    if crest is not None:
        x = limit(x, crest)
    g = dbg(peak_db) / (np.max(np.abs(x)) + 1e-12)
    if rms_max_db is not None:
        g = min(g, dbg(rms_max_db) / rms(x))
    return x * g


def limit(x, crest_db, sr=SR, win=0.004):
    """transparent look-ahead peak limiter: caps peaks at crest_db above RMS"""
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    thr = rms(x) * dbg(crest_db)
    a = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), axis=1)
    g = np.minimum(1.0, thr / (a + 1e-12))
    w = max(3, int(win * sr))
    g = minimum_filter1d(g, 2 * w + 1, mode="wrap")
    g = uniform_filter1d(g, w, mode="wrap")
    g = minimum_filter1d(g, 3, mode="wrap")
    return x * (g if x.ndim == 1 else g[:, None])


def fade(x, sr, fin=0.0, fout=0.0):
    x = x.copy()
    n = len(x)
    if fin > 0:
        k = min(n, int(fin * sr))
        w = 0.5 - 0.5 * np.cos(np.pi * np.arange(k) / k)
        x[:k] *= w if x.ndim == 1 else w[:, None]
    if fout > 0:
        k = min(n, int(fout * sr))
        w = 0.5 + 0.5 * np.cos(np.pi * (np.arange(k) + 1) / k)
        x[n - k:] *= w if x.ndim == 1 else w[:, None]
    return x


def _sos(kind, fc, sr, order):
    return sg.butter(order, fc, kind, fs=sr, output="sos")


def lp(x, fc, sr=SR, order=2):
    return sg.sosfilt(_sos("lowpass", fc, sr, order), x, axis=0)


def hp(x, fc, sr=SR, order=2):
    return sg.sosfilt(_sos("highpass", fc, sr, order), x, axis=0)


def bp(x, lo, hi, sr=SR, order=2):
    return sg.sosfilt(_sos("bandpass", [lo, hi], sr, order), x, axis=0)


def rand_curve(dur, step, rng, rate=200.0):
    """smooth random control curve (cubic spline through N(0,1) knots)"""
    k = int(dur / step) + 5
    knots_t = (np.arange(k) - 2) * step
    cs = CubicSpline(knots_t, rng.standard_normal(k))
    tc = np.arange(int(dur * rate) + 2) / rate
    v = cs(tc)
    return lambda t: np.interp(t, tc, v)


def bump(t, t0, tp, k=2.0):
    """smooth gamma-shaped event envelope, peak 1 at t0+tp"""
    tau = np.maximum(t - t0, 0.0) / tp
    return np.where(t > t0, tau ** k * np.exp(k * (1.0 - tau)), 0.0)


def lognorm_band(f, fc, oct_width):
    fl = np.maximum(f, 1.0)
    return np.exp(-0.5 * (np.log2(fl / fc) / oct_width) ** 2)


def lowshelf_cut(f, fc, p=2):
    fl = np.maximum(f, 1e-3)
    return (fl / fc) ** p / (1.0 + (fl / fc) ** p)


def lowpass_resp(f, fc, p=2):
    return 1.0 / (1.0 + (np.asarray(f) / fc) ** p)


def shaped_noise(n, gfn, rng, sr=SR, nper=2048):
    """white noise -> STFT -> multiply by gain G(f, t) -> ISTFT"""
    w = rng.standard_normal(n)
    nov = nper * 3 // 4
    f, t, Z = sg.stft(w, fs=sr, nperseg=nper, noverlap=nov)
    G = gfn(f[:, None], t[None, :])
    _, y = sg.istft(Z * G, fs=sr, nperseg=nper, noverlap=nov)
    y = y[:n]
    if len(y) < n:
        y = np.pad(y, (0, n - len(y)))
    return y


def nb_noise(freq, bw, rng, sr=SR):
    """narrow-band noise (whistle) following an instantaneous frequency curve"""
    n = len(freq)
    sos = _sos("lowpass", max(bw / 2.0, 0.5), sr, 2)
    re = sg.sosfilt(sos, rng.standard_normal(n))
    im = sg.sosfilt(sos, rng.standard_normal(n))
    z = re + 1j * im
    z /= np.sqrt(np.mean(np.abs(z) ** 2))
    ph = 2 * np.pi * np.cumsum(freq) / sr
    return np.real(z * np.exp(1j * ph)) * np.sqrt(2)


def scatter(n, idx, amps, kernel):
    train = np.zeros(n)
    idx = np.asarray(idx)
    ok = (idx >= 0) & (idx < n)
    np.add.at(train, idx[ok], np.asarray(amps)[ok])
    return sg.fftconvolve(train, kernel)[:n]


def poisson_idx(rate_fn, n, rng, sr=SR):
    """sample indices of a Poisson process with time-varying rate (events/s)"""
    t = np.arange(n) / sr
    r = np.maximum(rate_fn(t), 0.0) / sr
    return np.nonzero(rng.random(n) < r)[0]


def bubble(f0, tau, sr=SR, chirp=8.0, rng=None):
    """Minnaert-style bubble: rising sine with exponential decay"""
    n = int(tau * 6 * sr)
    t = np.arange(n) / sr
    f = f0 * (1.0 + chirp * t)
    ph = 2 * np.pi * np.cumsum(f) / sr
    env = (1 - np.exp(-t / 0.0007)) * np.exp(-t / tau)
    return np.sin(ph) * env


def resonate(x, freqs, bws, gains, sr=SR):
    y = np.zeros_like(x)
    for f, b, g in zip(freqs, bws, gains):
        if f >= sr * 0.45:
            continue
        r = np.exp(-np.pi * b / sr)
        w = 2 * np.pi * f / sr
        out = sg.lfilter([1.0 - r], [1.0, -2 * r * np.cos(w), r * r], x)
        y += g * out / (rms(out) + 1e-12)
    return y


# ------------------------------------------------------------------ reverb
def make_ir(rt60, rng, sr=SR, stereo=True, predelay=0.015, damp=3500.0,
            length=None, er=6, lowcut=80.0):
    """synthetic room/hall impulse response: decaying noise whose high
    frequencies decay faster, soft onset and a few early reflections."""
    n = int(sr * (length if length else min(rt60 * 1.1, 7.0)))
    chans = []
    for _ in range(2 if stereo else 1):
        w = rng.standard_normal(n)
        nper = 512
        f, t, Z = sg.stft(w, fs=sr, nperseg=nper, noverlap=nper * 3 // 4)
        rtf = np.maximum(rt60 / (1.0 + (f / damp) ** 1.3), 0.06)
        G = np.exp(-6.91 * t[None, :] / rtf[:, None]) * lowshelf_cut(f, lowcut, 2)[:, None]
        _, y = sg.istft(Z * G, fs=sr, nperseg=nper, noverlap=nper * 3 // 4)
        y = y[:n]
        tt = np.arange(len(y)) / sr
        y = y * (1.0 - np.exp(-tt / 0.010))
        y /= np.sqrt(np.sum(y ** 2))
        s0 = np.std(y[: int(0.1 * sr)])
        for _ in range(er):
            d = int(sr * rng.uniform(0.003, 0.07))
            y[d] += rng.choice([-1, 1]) * rng.uniform(2.0, 6.0) * s0
        y = np.concatenate([np.zeros(int(predelay * sr)), y])
        chans.append(y / np.sqrt(np.sum(y ** 2)))
    if stereo:
        m = min(len(c) for c in chans)
        return np.stack([c[:m] for c in chans], 1)
    return chans[0]


def _conv(x, ir):
    if ir.ndim == 2:
        if x.ndim == 1:
            x = np.stack([x, x], 1)
        return np.stack([sg.fftconvolve(x[:, c], ir[:, c]) for c in range(2)], 1)
    if x.ndim == 2:
        return np.stack([sg.fftconvolve(x[:, c], ir) for c in range(x.shape[1])], 1)
    return sg.fftconvolve(x, ir)


def reverb(x, ir, wet, dry=1.0):
    """dry + wet*reverb, wet scaled relative to dry RMS. Output len == len(x)"""
    y = _conv(x, ir)[: len(x)]
    if x.ndim == 1 and y.ndim == 2:
        x = np.stack([x, x], 1)
    return dry * x + wet * y * (rms(x) / (rms(y) + 1e-12))


def fold(buf, L):
    """wrap everything past L back onto the start -> perfectly periodic"""
    out = buf[:L].copy()
    rest = buf[L:]
    while len(rest):
        m = min(len(rest), L)
        out[:m] += rest[:m]
        rest = rest[m:]
    return out


def reverb_circ(x, ir, wet, dry=1.0):
    y = fold(_conv(x, ir), len(x))
    if x.ndim == 1 and y.ndim == 2:
        x = np.stack([x, x], 1)
    return dry * x + wet * y * (rms(x) / (rms(y) + 1e-12))


def loopify(x, L, X):
    """equal-power crossfade of the material following L into the head.
    y[L-1] -> y[0] is then the natural continuation x[L-1] -> x[L]."""
    s = (np.arange(X) + 0.5) / X
    a = np.sin(0.5 * np.pi * s)
    b = np.cos(0.5 * np.pi * s)
    if x.ndim == 2:
        a, b = a[:, None], b[:, None]
    y = x[:L].copy()
    y[:X] = x[:X] * a + x[L:L + X] * b
    return y


def circ_filter(x, hfn, sr=SR):
    """zero-phase filtering of a periodic signal in the frequency domain"""
    n = len(x)
    f = np.fft.rfftfreq(n, 1.0 / sr)
    return np.fft.irfft(np.fft.rfft(x) * hfn(f), n)


def cconv(train, kernel):
    n = len(train)
    return np.fft.irfft(np.fft.rfft(train) * np.fft.rfft(kernel, n), n)


def pan2(x, p):
    """equal-power pan, p in [-1, 1]"""
    return np.stack([x * np.sqrt((1 - p) / 2), x * np.sqrt((1 + p) / 2)], 1) * np.sqrt(2)


# ============================================================ AMBIENCE LOOPS
def gen_ocean():
    rng = np.random.default_rng(101)
    L, X, P = 24.0, 3.0, 3.0
    dur = P + L + X
    n = int(dur * SR)
    t_s = np.arange(n) / SR
    # wave surge schedule (shared between channels, each surge panned)
    surges = []
    tt = 0.5
    while tt < dur:
        surges.append((tt, rng.uniform(1.1, 1.9), rng.uniform(0.55, 1.0),
                       rng.uniform(-0.6, 0.6), rng.uniform(1.8, 2.8)))
        tt += rng.uniform(4.0, 8.0)
    laps = []
    tt = 0.2
    while tt < dur:
        laps.append((tt, rng.uniform(0.04, 0.11), rng.uniform(0.15, 0.4),
                     np.exp(rng.uniform(np.log(350), np.log(1500))), rng.uniform(-0.8, 0.8)))
        tt += rng.exponential(0.55)
    swell = rand_curve(dur, 3.0, rng)
    hissm = rand_curve(dur, 1.3, rng)

    chans = []
    for c in range(2):
        sgn = -1.0 if c == 0 else 1.0
        crng = np.random.default_rng(200 + c)

        def G(f, t, sgn=sgn):
            S = np.zeros_like(t)
            B = np.zeros_like(t)
            for (t0, tp, a, p, k) in surges:
                g = a * np.sqrt(1 + sgn * p)
                e = bump(t, t0, tp, k)
                S = S + g * e
                B = B + g * e * e
            bright = B / (S + 0.05)
            R = 0.55 + 0.12 * swell(t) + 0.35 * S
            low = lowshelf_cut(f, 28, 2) * lowpass_resp(f, 170, 3)
            ctr = 420.0 * (1.0 + 2.8 * bright)
            wash = lognorm_band(f, ctr, 1.3) + 0.3 * lowpass_resp(f, 7000, 2) * lowshelf_cut(f, ctr, 1) \
                * (np.maximum(f, ctr) / ctr) ** -0.6
            hiss = (0.08 + 0.025 * hissm(t)) * lowshelf_cut(f, 700, 2) * lowpass_resp(f, 7000, 2) \
                * (np.maximum(f, 1) / 2000.0) ** -0.5
            lap = np.zeros(np.broadcast_shapes(f.shape, t.shape))
            for (t0, tp, a, fc, p) in laps:
                lap = lap + a * np.sqrt(1 + sgn * p) * bump(t, t0, tp, 1.6) * lognorm_band(f, fc, 0.8)
            return 2.4 * R * low + 0.9 * S * wash + hiss + 0.45 * lap

        bed = shaped_noise(n, G, crng)
        # foam fizz: sparse micro-bubbles following each surge peak
        foam_env = np.zeros(n)
        for (t0, tp, a, p, k) in surges:
            foam_env += a * np.sqrt(1 + sgn * p) * bump(t_s, t0 + tp * 0.6, tp * 1.3, 1.4)
        idx = poisson_idx(lambda t: 1800.0 * np.interp(t, t_s, foam_env) + 60.0, n, crng)
        amps = crng.lognormal(0, 0.7, len(idx)) * crng.choice([-1, 1], len(idx))
        kt = np.arange(int(0.004 * SR)) / SR
        ker = bp(crng.standard_normal(len(kt)) * np.exp(-kt / 0.0008), 2500, 10000)
        fizz = scatter(n, idx, amps, ker)
        x = nr(bed) + dbg(-20) * nr(fizz)
        chans.append(hp(x, 22))
    y = np.stack(chans, 1)
    y = y[int(P * SR):]
    y = loopify(y, int(L * SR), int(X * SR))
    return normalize(y, -3.0, rms_max_db=-13.0, crest=13.0)


def gen_lapping():
    rng = np.random.default_rng(202)
    L, X, P = 12.0, 1.5, 1.5
    dur = P + L + X
    n = int(dur * SR)
    m = rand_curve(dur, 0.45, rng)
    m2 = rand_curve(dur, 1.7, rng)

    def G(f, t):
        a = np.clip(0.6 + 0.35 * m(t) + 0.2 * m2(t), 0.1, None) ** 1.5
        ctr = 330 * (1 + 0.25 * m2(t))
        return a * lognorm_band(f, ctr, 1.1) + 0.05 * lowshelf_cut(f, 1500, 2) * lowpass_resp(f, 6000, 2)

    bed = nr(shaped_noise(n, G, rng))
    ev = np.zeros(n)
    bub = np.zeros(n)
    tt = 0.1
    while tt < dur:
        i0 = int(tt * SR)
        amp = rng.uniform(0.5, 1.0)
        for rep in range(1 if rng.random() < 0.7 else 2):
            i = i0 + rep * int(rng.uniform(0.07, 0.16) * SR)
            a = amp * (1.0 if rep == 0 else rng.uniform(0.4, 0.7))
            k = np.arange(int(0.35 * SR)) / SR
            fc = rng.uniform(300, 1100)
            slap = bp(rng.standard_normal(len(k)), fc * 0.5, fc * 1.8) * \
                (1 - np.exp(-k / 0.002)) * np.exp(-k / rng.uniform(0.02, 0.045))
            thump = np.sin(2 * np.pi * rng.uniform(85, 150) * k) * np.exp(-k / 0.035) * (1 - np.exp(-k / 0.003))
            slosh = bp(rng.standard_normal(len(k)), 180, 900) * bump(k, 0.01, 0.07, 1.5) * 0.7
            s = nr(slap) * 1.0 + nr(thump) * 0.8 + nr(slosh) * 0.6
            s *= np.exp(-k / 0.12)
            seg = ev[i:i + len(s)]
            seg += a * s[: len(seg)]
        # gurgle bubbles after a slap
        for _ in range(rng.integers(0, 5)):
            f0 = np.exp(rng.uniform(np.log(350), np.log(1600)))
            b = bubble(f0, rng.uniform(0.008, 0.03), chirp=rng.uniform(4, 14))
            i = i0 + int(rng.uniform(0.03, 0.3) * SR)
            seg = bub[i:i + len(b)]
            seg += rng.uniform(0.3, 1.0) * b[: len(seg)]
        tt += rng.uniform(0.35, 1.3)
    # sparse independent plops
    for tt in np.cumsum(rng.exponential(0.4, 60)):
        if tt >= dur:
            break
        f0 = np.exp(rng.uniform(np.log(250), np.log(1200)))
        b = bubble(f0, rng.uniform(0.01, 0.035), chirp=rng.uniform(3, 10))
        i = int(tt * SR)
        seg = bub[i:i + len(b)]
        seg += rng.uniform(0.2, 0.7) * b[: len(seg)]
    x = dbg(-5) * bed + nr(ev) + dbg(-8) * nr(bub)
    x = lp(x, 6500)
    ir = make_ir(0.35, rng, stereo=False, predelay=0.004, damp=2500)
    x = reverb(x, ir, 0.35)
    x = hp(x, 30)
    x = x[int(P * SR):]
    x = loopify(x, int(L * SR), int(X * SR))
    return normalize(x, -3.0, rms_max_db=-13.0, crest=15.0)


def gust_curve(dur, rng, base, depth, gust_rate, gust_amp):
    c1 = rand_curve(dur, 2.6, rng)
    c2 = rand_curve(dur, 0.7, rng)
    gusts = []
    tt = rng.uniform(0, 2)
    while tt < dur:
        gusts.append((tt, rng.uniform(0.9, 1.8), rng.uniform(*gust_amp)))
        tt += rng.uniform(*gust_rate)

    def g(t):
        v = base + depth * (0.6 * c1(t) + 0.25 * c2(t))
        for (t0, tp, a) in gusts:
            v = v + a * bump(t, t0, tp, 2.2)
        return np.maximum(v, 0.12)
    return g


def wind_layer(n, rng, g, delay, whistles, body_fc=(250, 1100), howl=0.0):
    """one channel of wind: body + whistles; g = gust strength curve"""
    t = np.arange(n) / SR

    def G(f, tt):
        gg = g(tt - delay)
        fc = body_fc[0] + body_fc[1] * gg
        body = gg ** 1.6 * lowshelf_cut(f, 45, 2) * lowpass_resp(f, fc, 2) * (np.maximum(f, 20) / 200.0) ** -0.35
        rumble = 0.5 * gg ** 2.0 * lognorm_band(f, 50, 0.8)
        return body + rumble

    body = nr(shaped_noise(n, G, rng))
    gs = g(t - delay)
    wh = np.zeros(n)
    for (f0, bw, lvl, thr) in whistles:
        jit = rand_curve(n / SR, 0.3, rng)(t)
        fr = f0 * (1 + 0.32 * (gs - 1.0)) * (1 + 0.012 * jit)
        amp = np.clip(gs - thr, 0, None) ** 1.5
        wh += lvl * nb_noise(fr, bw, rng) * amp
    return body + wh * (1.0 + howl)


def gen_wind():
    rng = np.random.default_rng(303)
    L, X, P = 20.0, 3.0, 2.0
    dur = P + L + X
    n = int(dur * SR)
    g = gust_curve(dur, rng, base=0.8, depth=0.22, gust_rate=(3.0, 6.5), gust_amp=(0.25, 0.6))
    whist = [(830, 10, 0.22, 0.75), (1310, 14, 0.12, 0.85), (2230, 18, 0.05, 0.95)]
    ch = [wind_layer(n, np.random.default_rng(310 + c), g, 0.0 if c == 0 else 0.35, whist) for c in range(2)]
    y = np.stack([hp(c, 30) for c in ch], 1)
    y = y[int(P * SR):]
    y = loopify(y, int(L * SR), int(X * SR))
    return normalize(y, -3.0, rms_max_db=-13.0, crest=13.0)


def rain_layer(n, rng, intensity):
    t = np.arange(n) / SR

    def G(f, tt):
        a = 0.9 + 0.12 * intensity(tt)
        return a * (lognorm_band(f, 5200, 1.2) + 0.35 * lowshelf_cut(f, 900, 2) * lowpass_resp(f, 14000, 2))

    hiss = nr(shaped_noise(n, G, rng))
    drops = np.zeros(n)
    for j in range(4):
        idx = poisson_idx(lambda tt: 700.0 * (1 + 0.15 * intensity(tt)), n, rng)
        kt = np.arange(int(0.006 * SR)) / SR
        ker = bp(rng.standard_normal(len(kt)) * np.exp(-kt / rng.uniform(0.0004, 0.0012)),
                 1200 + 500 * j, 12000)
        drops += scatter(n, idx, rng.lognormal(0, 0.9, len(idx)) * rng.choice([-1, 1], len(idx)), ker)
    plinks = np.zeros(n)
    for j in range(10):
        f0 = np.exp(rng.uniform(np.log(1100), np.log(4800)))
        ker = bubble(f0, rng.uniform(0.006, 0.018), chirp=rng.uniform(5, 15))
        idx = poisson_idx(lambda tt: 3.0, n, rng)
        plinks += scatter(n, idx, rng.lognormal(0, 0.5, len(idx)), ker)
    return nr(hiss) + dbg(-4) * nr(drops) + dbg(-14) * nr(plinks)


def gen_storm():
    rng = np.random.default_rng(404)
    L, X, P = 20.0, 3.0, 2.0
    dur = P + L + X
    n = int(dur * SR)
    g = gust_curve(dur, rng, base=1.05, depth=0.3, gust_rate=(2.5, 5.0), gust_amp=(0.4, 0.85))
    inten = rand_curve(dur, 2.0, rng)
    sea = rand_curve(dur, 3.5, rng)
    whist = [(430, 22, 0.35, 0.9), (650, 25, 0.25, 1.0), (1180, 20, 0.08, 1.2)]
    chans = []
    for c in range(2):
        crng = np.random.default_rng(410 + c)
        wnd = wind_layer(n, crng, g, 0.0 if c == 0 else 0.3, whist, body_fc=(300, 1300), howl=0.3)
        rain = rain_layer(n, crng, inten)

        def Gs(f, tt):
            a = 0.8 + 0.25 * sea(tt) + 0.3 * g(tt) ** 2
            return a * lowshelf_cut(f, 30, 2) * lowpass_resp(f, 260, 3)
        roar = shaped_noise(n, Gs, crng)
        x = nr(wnd) + dbg(-2.5) * nr(rain) + dbg(-5) * nr(roar)
        chans.append(hp(x, 25))
    y = np.stack(chans, 1)
    y = y[int(P * SR):]
    y = loopify(y, int(L * SR), int(X * SR))
    return normalize(y, -3.0, rms_max_db=-11.0, crest=11.0)


def gen_engine():
    """perfectly periodic 4 s engine loop built with circular convolution"""
    rng = np.random.default_rng(505)
    N = 4 * SR
    ncyc = 56                      # 14 Hz firing
    per = N // ncyc                # 3150 samples
    kt = np.arange(int(0.11 * SR)) / SR

    def thump_kernel(r):
        sc = r.uniform(0.97, 1.03)
        k = (1.0 * np.sin(2 * np.pi * 46 * sc * kt) * np.exp(-kt / 0.032)
             + 0.65 * np.sin(2 * np.pi * 94 * sc * kt + 0.7) * np.exp(-kt / 0.020)
             + 0.35 * np.sin(2 * np.pi * 168 * sc * kt + 1.3) * np.exp(-kt / 0.013)
             + 0.18 * np.sin(2 * np.pi * 265 * sc * kt + 2.1) * np.exp(-kt / 0.009))
        pop = bp(r.standard_normal(len(kt)), 70, 750) * np.exp(-kt / 0.011)
        k = nr(k) + 0.45 * nr(pop)
        return fade(k * (1 - np.exp(-kt / 0.0015)), SR, 0, 0.03)

    kernels = [thump_kernel(rng) for _ in range(4)]
    trains = [np.zeros(N) for _ in kernels]
    fire = np.zeros(N)
    for c in range(ncyc):
        i = c * per + int(rng.integers(-22, 23))
        a = 1.0 + 0.07 * rng.standard_normal()
        trains[rng.integers(0, 4)][i % N] += a
        fire[i % N] += a
    thump = sum(cconv(tr, k) for tr, k in zip(trains, kernels))
    # firing envelope (periodic)
    et = np.arange(int(0.2 * SR)) / SR
    fenv = cconv(fire, np.exp(-et / 0.022))
    fenv_slow = cconv(np.roll(fire, int(0.012 * SR)), np.exp(-et / 0.045))
    # valve ticks
    tick_tr = np.zeros(N)
    for c in range(ncyc):
        for off in (0.42, 0.77):
            i = int(c * per + off * per + rng.integers(-15, 16))
            tick_tr[i % N] += rng.lognormal(0, 0.3)
    tkt = np.arange(int(0.012 * SR)) / SR
    tk = bp(rng.standard_normal(len(tkt)), 1800, 5200) * np.exp(-tkt / 0.0022)
    tk = tk + 0.6 * np.sin(2 * np.pi * 3150 * tkt) * np.exp(-tkt / 0.003)
    ticks = cconv(tick_tr, tk)
    # mechanical rattle & water burble (periodic noise)
    rat = circ_filter(rng.standard_normal(N), lambda f: lognorm_band(f, 1900, 0.9)) * (0.3 + fenv / fenv.max())
    bur = circ_filter(rng.standard_normal(N), lambda f: lognorm_band(f, 330, 1.0)) * (0.3 + fenv_slow / fenv_slow.max())
    bub_tr = np.zeros(N)
    bub = np.zeros(N)
    for j in range(8):
        bub_tr[:] = 0
        idx = rng.integers(0, N, 14)
        bub_tr[idx] = rng.uniform(0.3, 1.0, len(idx))
        b = bubble(np.exp(rng.uniform(np.log(300), np.log(1100))), rng.uniform(0.01, 0.025), chirp=8)
        bub += cconv(bub_tr, b)
    x = (nr(thump) + dbg(-15) * nr(ticks) + dbg(-17) * nr(rat)
         + dbg(-11) * nr(bur) + dbg(-19) * nr(bub))
    x = circ_filter(x, lambda f: lowshelf_cut(f, 28, 2) * lowpass_resp(f, 5500, 2))
    return normalize(x, -3.0)


# ===================================================================== SFX
def gen_splash(seed):
    rng = np.random.default_rng(600 + seed)
    dur = rng.uniform(1.15, 1.45)
    n = int(dur * SR)
    t = np.arange(n) / SR
    t0 = 0.01
    tt = np.maximum(t - t0, 0)
    on = (t > t0).astype(float)
    att = 1 - np.exp(-tt / 0.004)
    thud = (np.sin(2 * np.pi * rng.uniform(60, 80) * tt) * np.exp(-tt / 0.07)
            + 0.6 * np.sin(2 * np.pi * rng.uniform(120, 150) * tt) * np.exp(-tt / 0.045)) * on * att
    thud += 0.6 * nr(lp(rng.standard_normal(n), 300)) * np.exp(-tt / 0.04) * on * att * 0.3
    crash = nr(bp(rng.standard_normal(n), 400, 3500)) * att * np.exp(-tt / rng.uniform(0.14, 0.22)) * on
    spr_env = bump(t, t0, rng.uniform(0.07, 0.12), 1.3) * np.exp(-tt / 0.6)
    spray = nr(bp(rng.standard_normal(n), 2500, 12000)) * spr_env
    mid = nr(bp(rng.standard_normal(n), 700, 2500)) * bump(t, t0 + 0.02, 0.12, 1.2) * np.exp(-tt / 0.35)
    # falling droplets
    drops = np.zeros(n)
    idx = poisson_idx(lambda x: 220 * np.exp(-np.maximum(x - 0.08, 0) / 0.35) * (x > 0.06), n, rng)
    for i in idx:
        f0 = np.exp(rng.uniform(np.log(700), np.log(4000)))
        b = bubble(f0, rng.uniform(0.004, 0.012), chirp=rng.uniform(4, 12))
        seg = drops[i:i + len(b)]
        seg += rng.uniform(0.2, 1.0) * b[: len(seg)]
    x = (dbg(-1) * nr(thud) + nr(crash) * 1.1 + dbg(-3) * nr(spray) + dbg(-5) * nr(mid)
         + dbg(-14) * nr(drops + 1e-9))
    ir = make_ir(0.6, rng, stereo=False, predelay=0.008, damp=3000)
    x = reverb(x, ir, 0.25)
    x = fade(hp(x, 35), SR, 0.001, 0.25)
    return normalize(x, -3.0, crest=15.0)


def gen_creak(seed):
    rng = np.random.default_rng(700 + seed)
    dur = [0.85, 1.15, 0.65][seed - 1]
    n = int(dur * SR)
    t = np.arange(n) / SR
    base = [95, 140, 70][seed - 1]
    sh = rand_curve(dur, 0.12, rng)(t)
    trend = rng.uniform(-0.5, 0.5)
    f = np.clip(base * (1 + 0.3 * sh + trend * t / dur), 25, 450)
    env = bump(t, 0.0, rng.uniform(0.1, 0.25), 1.2) * fade(np.ones(n), SR, 0.03, 0.2)
    gate = np.clip(1.4 + rand_curve(dur, 0.09, rng)(t), 0, 1) ** 2
    env = env * (0.35 + 0.65 * gate)
    ph = np.cumsum(f) / SR
    idx = np.nonzero(np.diff(np.floor(ph)) > 0)[0]
    idx = idx + (rng.uniform(-0.12, 0.12, len(idx)) * SR / f[idx]).astype(int)
    amps = env[np.clip(idx, 0, n - 1)] * rng.lognormal(0, 0.3, len(idx))
    kk = np.hanning(int(0.0004 * SR) + 3) * 1.0
    exc = scatter(n, idx, amps, kk)
    exc += 0.02 * rng.standard_normal(n) * env
    modes = np.array([190, 430, 720, 1080, 1600, 2350, 3300, 4600]) * rng.uniform(0.85, 1.15, 8)
    bws = rng.uniform(18, 70, 8)
    gains = 1.0 / (1 + 0.45 * np.arange(8)) * rng.uniform(0.6, 1.2, 8)
    body = resonate(exc, modes, bws, gains)
    squeal = hp(exc, 1500)
    x = nr(body) + dbg(-12) * nr(squeal)
    ir = make_ir(0.45, rng, stereo=False, predelay=0.003, damp=2500)
    x = reverb(x, ir, 0.3)
    x = fade(hp(x, 60), SR, 0.004, 0.08)
    return normalize(x, -3.0)


def gen_thunder(seed):
    rng = np.random.default_rng(800 + seed)
    dur = 7.0 if seed == 1 else 6.5
    distance = 0.0 if seed == 1 else 0.6
    n = int(dur * SR)
    t = np.arange(n) / SR
    bumps = [(0.15, 0.35, 1.0, 0.0)]
    for _ in range(rng.integers(5, 8)):
        t0 = rng.uniform(0.5, dur - 2.8)
        bumps.append((t0, rng.uniform(0.35, 0.9), rng.uniform(0.35, 0.85) * np.exp(-t0 / 3.2),
                      rng.uniform(-0.7, 0.7)))
    flutter = rand_curve(dur, 0.07, rng)
    cracks = [(0.04, 1.0)] + [(rng.uniform(0.25, 1.4), rng.uniform(0.2, 0.45)) for _ in range(3)]
    chans = []
    for c in range(2):
        sgn = -1 if c == 0 else 1
        crng = np.random.default_rng(850 + 10 * seed + c)

        def G(f, tt):
            E = np.zeros_like(tt)
            for (t0, tp, a, p) in bumps:
                E = E + a * np.sqrt(1 + sgn * p) * bump(tt, t0, tp, 1.6)
            E = E * np.clip(1 + 0.35 * flutter(tt), 0.2, None)
            fc = 700 * (1 - 0.5 * distance) * np.exp(-tt / 0.9) + 85
            return E * (lowshelf_cut(f, 20, 2) * lowpass_resp(f, fc, 2.5) + 0.6 * lognorm_band(f, 55, 0.9))

        rumble = shaped_noise(n, G, crng)
        cr = np.zeros(n)
        for (tc, a) in cracks:
            idx = poisson_idx(lambda x: 5000 * np.exp(-np.maximum(x - tc, 0) / 0.07) * (x > tc), n, crng)
            kt = np.arange(int(0.004 * SR)) / SR
            ker = crng.standard_normal(len(kt)) * np.exp(-kt / 0.0006)
            cr += a * scatter(n, idx, crng.lognormal(0, 0.8, len(idx)) * crng.choice([-1, 1], len(idx)), ker)
        rip = bp(crng.standard_normal(n), 150, 2500) * bump(t, 0.03, 0.06, 1.4) * np.exp(-t / 0.4)
        crack = hp(cr, 350) + 0.6 * rip * rms(cr) / (rms(rip) + 1e-9)
        if distance > 0:
            crack = lp(crack, 2500)
        x = nr(rumble) + dbg(-3 - 12 * distance) * nr(crack)
        chans.append(x)
    y = np.stack(chans, 1)
    ir = make_ir(3.0, rng, stereo=True, predelay=0.04, damp=1800, length=3.5)
    y = reverb(y, ir, 0.55 + 0.3 * distance)
    y = fade(hp(y, 20), SR, 0.003, 1.2)
    return normalize(y, -3.0, crest=15.0)


def gull_call(rng, notes, dur):
    """notes: list of (start, length, peak_f0, loudness)"""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f0 = np.full(n, 600.0)
    env = np.zeros(n)
    for (s, d, fp, a) in notes:
        i0, i1 = int(s * SR), min(n, int((s + d) * SR))
        u = (t[i0:i1] - s) / d
        rise = fp * (0.78 + 0.22 * np.clip(u / 0.3, 0, 1) ** 0.7)
        fall = fp * (1 - 0.32 * np.clip((u - 0.3) / 0.7, 0, 1) ** 1.3)
        f0[i0:i1] = np.where(u < 0.3, rise, fall)
        e = np.minimum(1, (t[i0:i1] - s) / 0.012) * np.where(u < 0.6, 1, np.clip((1 - u) / 0.4, 0, 1) ** 1.4)
        env[i0:i1] = np.maximum(env[i0:i1], a * e * (0.85 + 0.15 * np.sin(np.pi * u)))
    f0 = lp(f0, 60)  # smooth jumps between notes
    jit = lp(rng.standard_normal(n), 35)
    f0 = f0 * (1 + 0.018 * jit / (np.std(jit) + 1e-9))
    rough = 1 + 0.28 * nr(bp(rng.standard_normal(n), 55, 130))
    ph = 2 * np.pi * np.cumsum(f0) / SR
    y = np.zeros(n)
    for k in range(1, 13):
        fk = k * f0
        a = (0.25 * lowpass_resp(fk, 900, 2) + 1.0 / (1 + ((fk - 2300) / 950) ** 2)
             + 0.55 / (1 + ((fk - 3900) / 800) ** 2)) * (fk < 0.45 * SR)
        a = a * (0.6 + 0.4 * env) / k ** 0.3
        y += a * np.sin(k * ph + rng.uniform(0, 6.28))
    # subharmonic roughness (non-linear voice)
    for k in range(1, 8):
        fk = (k - 0.5) * f0
        a = 0.12 / (1 + ((fk - 2300) / 1100) ** 2)
        y += a * np.sin((k - 0.5) * ph)
    breath = nr(bp(rng.standard_normal(n), 1800, 5000)) * 0.08
    y = (y * rough + breath) * env
    return y


def gen_gull(seed):
    rng = np.random.default_rng(900 + seed)
    if seed == 1:
        notes = [(0.02, 0.26, 980, 1.0), (0.36, 0.24, 940, 0.9), (0.69, 0.25, 900, 0.75)]
        dur = 1.25
    elif seed == 2:
        notes = [(0.02, 0.45, 1050, 1.0), (0.55, 0.2, 960, 0.8), (0.82, 0.18, 930, 0.65)]
        dur = 1.4
    else:
        notes = [(0.02, 0.22, 1010, 1.0), (0.3, 0.22, 990, 0.85),
                 (0.6, 0.09, 880, 0.55), (0.72, 0.09, 870, 0.5), (0.84, 0.09, 850, 0.45)]
        dur = 1.2
    y = gull_call(rng, notes, dur)
    y = lp(y, 5500)                                  # distance air absorption
    ir = make_ir(1.4, rng, stereo=False, predelay=0.035, damp=2500, er=8)
    y = reverb(y, ir, 0.45)
    y = fade(hp(y, 300), SR, 0.003, 0.25)
    return normalize(y, -3.0)


def bell_partials(t, f0, rng, scale_dec=1.0, sr=SR, ratios=None):
    if ratios is None:
        ratios = [(0.5, 0.35, 1.6), (1.0, 1.0, 1.1), (1.183, 0.55, 0.9), (1.506, 0.4, 0.75),
                  (2.0, 0.55, 0.6), (2.514, 0.3, 0.45), (2.662, 0.25, 0.4), (3.011, 0.18, 0.33),
                  (4.166, 0.13, 0.22), (5.433, 0.09, 0.15), (6.79, 0.06, 0.11)]
    y = np.zeros_like(t)
    for (r, a, d) in ratios:
        f = f0 * r
        if f > 0.45 * sr:
            continue
        beat = rng.uniform(0.4, 2.0)
        y += a * np.exp(-t / (d * scale_dec)) * (np.sin(2 * np.pi * f * t + rng.uniform(0, 6.3))
                                                + 0.6 * np.sin(2 * np.pi * (f + beat) * t + rng.uniform(0, 6.3)))
    return y


def gen_bell():
    rng = np.random.default_rng(1001)
    dur = 3.0
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = bell_partials(t, 470.0, rng, scale_dec=1.25)
    y *= 1 - np.exp(-t / 0.0008)
    strike = bp(rng.standard_normal(n), 1500, 7000) * np.exp(-t / 0.003)
    y = nr(y) + dbg(-10) * nr(strike)
    ir = make_ir(1.2, rng, stereo=False, predelay=0.02, damp=4000)
    y = reverb(y, ir, 0.3)
    y = fade(hp(y, 60), SR, 0.0005, 0.5)
    return normalize(y, -3.0)


def glass_tone(t, f, rng, dec=0.9):
    y = (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * 2.0 * f * t + 0.5)
         + 0.1 * np.sin(2 * np.pi * 3.0 * f * t + 1.1)) * np.exp(-t / dec)
    y += 0.12 * np.sin(2 * np.pi * 2.76 * f * t) * np.exp(-t / (dec * 0.25))
    y += 0.05 * np.sin(2 * np.pi * 5.40 * f * t) * np.exp(-t / (dec * 0.12))
    return y * (1 - np.exp(-t / 0.004))


def gen_pickup():
    rng = np.random.default_rng(1101)
    dur = 2.0
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    notes = [(0.00, 587.33, 1.0), (0.07, 739.99, 0.85), (0.14, 880.0, 0.8), (0.23, 1174.66, 0.75),
             (0.33, 1479.98, 0.35)]
    for (s, f, a) in notes:
        i = int(s * SR)
        y[i:] += a * glass_tone(t[: n - i], f, rng, dec=rng.uniform(0.6, 0.9))
    warm = (np.sin(2 * np.pi * 293.66 * t) + 0.3 * np.sin(2 * np.pi * 440 * t)) * bump(t, 0, 0.12, 1.2) * np.exp(-t / 0.9)
    air = bp(rng.standard_normal(n), 2500, 8000) * bump(t, 0, 0.18, 1.5)
    y = nr(y) + dbg(-8) * nr(warm) + dbg(-20) * nr(air)
    ir = make_ir(1.8, rng, stereo=False, predelay=0.02, damp=5000)
    y = reverb(y, ir, 0.5)
    y = fade(hp(y, 80), SR, 0.002, 0.5)
    return normalize(y, -3.0)


def gen_ignite():
    rng = np.random.default_rng(1201)
    dur = 5.0
    n = int(dur * SR)
    t = np.arange(n) / SR
    chans = []
    # hum and chord are shared, panned / detuned per channel
    for c in range(2):
        crng = np.random.default_rng(1210 + c)
        sgn = -1 if c == 0 else 1

        def G(f, tt):
            ctr = 250 * 2 ** (4.0 * np.clip(tt / 1.6, 0, 1) ** 1.3)
            a = bump(tt, 0.0, 1.35, 1.8)
            return a * lognorm_band(f, ctr, 1.1)
        whoosh = shaped_noise(n, G, crng)
        fwoomp = lp(crng.standard_normal(n), 220) * bump(t, 1.1, 0.12, 1.5)
        det = 1 + sgn * 0.0015
        hum = np.zeros(n)
        for k, a in [(1, 1.0), (2, 0.5), (3, 0.25), (4, 0.12), (5, 0.06)]:
            hum += a * np.sin(2 * np.pi * 73.42 * det * k * t + crng.uniform(0, 6))
        hum *= np.clip((t - 0.4) / 2.0, 0, 1) ** 1.5 * (1 + 0.06 * np.sin(2 * np.pi * 4.2 * t))
        # shimmer: twinkling high partials, rising density
        sh = np.zeros(n)
        for _ in range(40):
            f = np.exp(crng.uniform(np.log(2500), np.log(7500)))
            t0 = crng.uniform(0.6, 3.6)
            sh += np.sin(2 * np.pi * f * t) * bump(t, t0, crng.uniform(0.05, 0.25), 1.5) * crng.uniform(0.3, 1)
        # D major chord
        chord = np.zeros(n)
        for m in [50, 54, 57, 62, 66, 69, 74]:
            f = 440 * 2 ** ((m - 69) / 12) * (1 + sgn * 0.001 * crng.uniform(0.5, 1.5))
            for k in range(1, 9):
                fk = f * k
                if fk > 6000:
                    break
                chord += (1 / k) * lowpass_resp(fk, 1500, 2) * np.sin(2 * np.pi * fk * t + crng.uniform(0, 6))
        chord *= np.clip((t - 2.1) / 0.8, 0, 1) ** 2 * np.exp(-np.maximum(t - 3.4, 0) / 1.0)
        chime = np.zeros(n)
        for (s, f) in [(2.2, 880.0), (2.32, 1174.66), (2.45, 1479.98)]:
            i = int(s * SR)
            chime[i:] += glass_tone(t[: n - i], f, crng, dec=1.0)
        x = (nr(whoosh) + dbg(-8) * nr(fwoomp) + dbg(-4) * nr(hum) + dbg(-16) * nr(sh)
             + dbg(-1) * nr(chord) + dbg(-6) * nr(chime))
        chans.append(x)
    y = np.stack(chans, 1)
    ir = make_ir(2.5, rng, stereo=True, predelay=0.025, damp=4500)
    y = reverb(y, ir, 0.45)
    y = fade(hp(y, 30), SR, 0.01, 0.8)
    return normalize(y, -3.0)


def gen_ui_click():
    rng = np.random.default_rng(1301)
    n = int(0.08 * SR)
    t = np.arange(n) / SR
    exc = np.zeros(n)
    w = np.hanning(int(0.0004 * SR) + 3)
    exc[2:2 + len(w)] = w
    y = resonate(exc, [920, 1830, 3050, 4400], [70, 120, 200, 300], [1.0, 0.5, 0.25, 0.1])
    y = nr(y * np.exp(-t / 0.012)) + 0.5 * nr(np.sin(2 * np.pi * 230 * t) * np.exp(-t / 0.008) * (1 - np.exp(-t / 0.0006)))
    y = lp(y, 6000)
    y = fade(y, SR, 0.0005, 0.03)
    return normalize(y, -6.0)


def gen_ui_open():
    rng = np.random.default_rng(1401)
    dur = 0.4
    n = int(dur * SR)
    t = np.arange(n) / SR

    def G(f, tt):
        ctr = 700 * 2 ** (1.8 * np.clip(tt / 0.3, 0, 1))
        return lognorm_band(f, ctr, 1.0)
    wh = shaped_noise(n, G, rng, nper=512)
    env = bump(t, 0.0, 0.12, 1.6)
    idx = poisson_idx(lambda x: 160 * np.interp(x, t, env), n, rng)
    kt = np.arange(int(0.003 * SR)) / SR
    ker = bp(rng.standard_normal(len(kt)), 2500, 7000) * np.exp(-kt / 0.0006)
    crink = scatter(n, idx, rng.lognormal(0, 0.6, len(idx)), ker)
    y = nr(wh) * env + dbg(-12) * nr(crink + 1e-9)
    y = fade(hp(y, 200), SR, 0.002, 0.08)
    return normalize(y, -6.0)


def gen_horn():
    rng = np.random.default_rng(1501)
    dur = 2.5
    n = int(dur * SR)
    t = np.arange(n) / SR
    f1, f2 = 168.0, 126.0
    f = np.where(t < 0.85, f1 * (0.93 + 0.07 * np.clip(t / 0.12, 0, 1)), f2)
    f = lp(f, 25)
    f = f * (1 + 0.004 * np.sin(2 * np.pi * 5.5 * t))
    amp = np.clip(t / 0.15, 0, 1) * np.where(t < 0.85, 1.0, 1.05)
    amp *= np.clip((1.45 - t) / 0.15, 0, 1)
    amp = lp(amp, 40)
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = np.zeros(n)
    for k in range(1, 25):
        fk = k * f
        a = (1.0 / k) * (1 + 1.5 / (1 + ((fk - 420) / 180) ** 2)) * lowpass_resp(fk, 650, 3)
        y += a * np.sin(k * ph + rng.uniform(0, 6))
    air = bp(rng.standard_normal(n), 150, 700) * 0.1
    y = (nr(y) + air) * amp * (1 + 0.03 * np.sin(2 * np.pi * 7 * t))
    y = lp(y, 900)
    ir = make_ir(4.0, rng, stereo=False, predelay=0.06, damp=1500)
    y = reverb(y, ir, 1.3, dry=0.6)
    y = fade(hp(y, 50), SR, 0.01, 0.7)
    return normalize(y, -3.0)


# =================================================================== MUSIC
def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def piano_note(m, vel, hold, rng, sr=MSR):
    f0 = mtof(m)
    T1 = float(np.clip(3.2 * (261.6 / f0) ** 0.5, 1.0, 7.0))
    length = min(T1 * 2.0 + 0.6, hold + 1.6, 9.0)
    n = int(length * sr)
    t = np.arange(n) / sr
    B = 0.0003
    fc = 700 + 2600 * vel ** 1.5          # felt: soft hammer, dark tone
    y = np.zeros(n)
    for k in range(1, 20):
        fk = k * f0 * np.sqrt(1 + B * k * k)
        if fk > 0.45 * sr:
            break
        a = (1.0 / k ** 1.1) / (1 + (fk / fc) ** 2.5)
        if a < 0.002:
            continue
        Tk = T1 / (1 + 0.32 * (k - 1))
        env = 0.55 * np.exp(-t / (0.2 * Tk)) + 0.45 * np.exp(-t / Tk)
        c = rng.uniform(0.3, 1.2)
        y += a * env * (np.sin(2 * np.pi * fk * t + rng.uniform(0, 6.3))
                        + np.sin(2 * np.pi * fk * 2 ** (c / 1200) * t + rng.uniform(0, 6.3))) * 0.5
    y *= 1 - np.exp(-t / 0.005)
    y *= np.where(t > hold, np.exp(-(t - hold) / 0.3), 1.0)
    ham = lp(rng.standard_normal(n), 1100, sr) * np.exp(-t / 0.007)
    y += 0.12 * vel * ham * np.max(np.abs(y)) / (np.max(np.abs(ham)) + 1e-9)
    return fade(y * vel, sr, 0, 0.05)


def synth_note(m, dur, rng, sr=MSR, att=2.0, rel=3.0, fc=1100, voices=3, det=7.0,
               vib=0.0, vib_rate=5.0, harm_pow=1.0, amp=1.0):
    """pad / string ensemble: detuned band-limited saws through soft lowpass"""
    f0 = mtof(m)
    n = int((dur + rel) * sr)
    t = np.arange(n) / sr
    env = np.ones(n)
    ka = int(att * sr)
    env[:ka] = 0.5 - 0.5 * np.cos(np.pi * np.arange(ka) / ka)
    kd = int(dur * sr)
    kr = n - kd
    env[kd:] = 0.5 + 0.5 * np.cos(np.pi * np.arange(kr) / kr)
    if kd > ka:
        pass
    y = np.zeros(n)
    for v in range(voices):
        c = det * (v - (voices - 1) / 2) / max((voices - 1) / 2, 1) + rng.normal(0, 1.0)
        f = f0 * 2 ** (c / 1200)
        ph = 2 * np.pi * f * t
        if vib > 0:
            vr = vib_rate * rng.uniform(0.9, 1.1)
            depth = vib / 1200 * np.log(2) * np.clip(t / 1.5, 0, 1)
            ph = ph + f * depth / vr * np.sin(2 * np.pi * vr * t + rng.uniform(0, 6))
        for k in range(1, 40):
            fk = k * f
            if fk > min(0.45 * sr, 5 * fc):
                break
            a = (1.0 / k ** harm_pow) * lowpass_resp(fk, fc, 2)
            if a < 0.003:
                continue
            y += a * np.sin(k * ph + rng.uniform(0, 6.3))
    return amp * y * env / voices


def music_bell(m, rng, sr=MSR, dec=2.5):
    f0 = mtof(m)
    n = int(dec * 4 * sr)
    t = np.arange(n) / sr
    ratios = [(1.0, 1.0, 1.0), (2.01, 0.45, 0.55), (2.76, 0.3, 0.35), (4.07, 0.15, 0.2), (5.4, 0.07, 0.12)]
    y = bell_partials(t, f0, rng, scale_dec=dec, sr=sr, ratios=ratios)
    y *= 1 - np.exp(-t / 0.003)
    return fade(y, sr, 0, 0.3)


def add_at(buf, x, t, sr=MSR):
    i = int(t * sr)
    if i >= len(buf):
        return
    seg = buf[i:i + len(x)]
    seg += x[: len(seg)]


def periodic_drone(L, freqs_amps, sr, rng, fc=400, lfo_cycles=3):
    """drone whose every component completes an integer number of cycles in L"""
    n = int(L * sr)
    t = np.arange(n) / sr
    y = np.zeros(n)
    for (f, a) in freqs_amps:
        for k in range(1, 12):
            fk = round(k * f * L) / L
            if fk > min(0.45 * sr, 6 * fc):
                break
            ak = a / k * lowpass_resp(fk, fc, 2)
            for dc in (-1, 0, 1):
                fd = fk + dc * 0.07 * (1 + k % 3) * (1.0 if dc else 0)
                fd = round(fd * L) / L
                y += ak * np.sin(2 * np.pi * fd * t + rng.uniform(0, 6.3)) / 3
    lfo = 0.75 + 0.25 * np.sin(2 * np.pi * lfo_cycles * t / L + rng.uniform(0, 6.3))
    return y * lfo


DORIAN = [0, 2, 3, 5, 7, 9, 10]


def deg2midi(root, scale, d):
    return root + 12 * (d // 7) + scale[d % 7]


def snap_to_chord(root, scale, d, pcs):
    for off in [0, -1, 1, -2, 2, -3, 3]:
        if deg2midi(root, scale, d + off) % 12 in pcs:
            return d + off
    return d


def gen_music_day():
    rng = np.random.default_rng(2001)
    sr = MSR
    beat = 1.0                                       # 60 bpm
    slot = 8 * beat                                  # 2 bars per chord
    chords = [  # pad voicing, bass, pitch classes
        ([50, 57, 60, 64, 65], 38, {2, 5, 9, 0, 4}),   # Dm9
        ([50, 55, 59, 64], 43, {7, 11, 2, 4}),         # G6
        ([53, 57, 60, 64], 41, {5, 9, 0, 4}),          # Fmaj7
        ([52, 55, 60, 62], 40, {0, 4, 7, 2}),          # C/E add9
        ([55, 57, 60, 64], 45, {9, 0, 4, 7}),          # Am7
        ([50, 55, 59, 62], 40, {4, 7, 11, 2}),         # Em7
        ([50, 57, 60, 64, 65], 38, {2, 5, 9, 0, 4}),   # Dm9
        ([50, 55, 59, 64], 43, {7, 11, 2, 4}),         # G6
        ([53, 57, 60, 64], 41, {5, 9, 0, 4}),          # Fmaj7
        ([52, 55, 60, 62], 40, {0, 4, 7, 2}),          # C/E
        ([55, 57, 60, 64], 45, {9, 0, 4, 7}),          # Am7
        ([50, 55, 59, 62], 43, {7, 11, 2}),            # G/D
    ]
    L = len(chords) * slot                           # 96 s
    n = int(L * sr)
    tail = int(10 * sr)
    pad = np.zeros(n + tail)
    pno = np.zeros(n + tail)
    play = [1, 1, 0, 1, 1, 0, 1, 0, 1, 1, 1, 0]
    d = 4
    for i, (voicing, bass, pcs) in enumerate(chords):
        t0 = i * slot
        for m in voicing:
            add_at(pad, synth_note(m, slot + 0.5, rng, att=2.5, rel=3.5, fc=800, voices=3, det=6), t0 - 0.3)
        add_at(pno, piano_note(bass, 0.32, 7.0, rng), t0 + 0.02)
        if rng.random() < 0.6:
            add_at(pno, piano_note(bass + 7, 0.22, 4.0, rng), t0 + 4 * beat)
        if play[i]:
            nn = int(rng.integers(3, 7))
            grid = [0, 0.5, 1, 1.5, 2, 3, 3.5, 4, 4.5, 5, 6]
            ons = sorted(rng.choice(grid, nn, replace=False))
            ons = [o - ons[0] + rng.choice([0.0, 0.5, 1.0]) for o in ons]
            for j, o in enumerate(ons):
                step = rng.choice([-2, -1, 1, 2, 0, -1, 1], p=[0.1, 0.27, 0.27, 0.12, 0.08, 0.08, 0.08])
                d = int(np.clip(d + step, 0, 10))
                last = j == len(ons) - 1
                if last or j == 0:
                    d = snap_to_chord(62, DORIAN, d, pcs)
                m = deg2midi(62, DORIAN, d)
                nxt = ons[j + 1] if not last else o + 3.0
                hold = (nxt - o) * beat + (1.5 if last else 0.4)
                vel = 0.38 + 0.14 * np.sin(np.pi * (j + 0.5) / len(ons)) + rng.uniform(-0.04, 0.04)
                add_at(pno, piano_note(m, vel, hold, rng), t0 + o * beat + rng.uniform(-0.02, 0.02))
                if j == 0 and rng.random() < 0.4:
                    add_at(pno, piano_note(m - 12, vel * 0.5, hold, rng), t0 + o * beat + 0.01)
        elif rng.random() < 0.6:
            m = deg2midi(62, DORIAN, snap_to_chord(62, DORIAN, int(rng.integers(5, 10)), pcs))
            add_at(pno, piano_note(m, 0.3, 4.0, rng), t0 + 2 * beat)
    pad = fold(pad, n)
    pno = fold(pno, n)
    x = dbg(-8) * nr(pad) + nr(pno)
    ir = make_ir(3.2, rng, sr=sr, stereo=False, predelay=0.03, damp=3000, length=4.0)
    x = reverb_circ(x, ir, 0.55)
    x = circ_filter(x, lambda f: lowshelf_cut(f, 35, 2), sr)
    LOOPS["music_day.wav"] = True
    return normalize(x, -3.0)


def gen_music_night():
    rng = np.random.default_rng(2101)
    sr = MSR
    L = 100.0
    n = int(L * sr)
    tail = int(12 * sr)
    slot = L / 8
    chords = [
        [57, 60, 64, 71],      # Am(add9)
        [53, 57, 60, 64],      # Fmaj7
        [50, 53, 57, 64],      # Dm9 (no 3rd doubling)
        [52, 55, 59, 62],      # Em7
        [57, 60, 64, 71],
        [53, 57, 60, 67],      # Fmaj9-ish
        [50, 53, 57, 62],      # Dm
        [52, 57, 59, 64],      # Esus4
    ]
    pad = np.zeros(n + tail)
    bells = np.zeros(n + tail)
    pno = np.zeros(n + tail)
    for i, v in enumerate(chords):
        t0 = i * slot
        for m in v:
            add_at(pad, synth_note(m, slot + 1.0, rng, att=4.0, rel=5.0, fc=550, voices=3, det=8), t0 - 0.5)
        if i == 7:
            add_at(pad, synth_note(56, 5.0, rng, att=2.0, rel=4.0, fc=550, voices=3, det=8), t0 + 6.5)  # G# -> E major
        if i % 2 == 0:
            add_at(pno, piano_note([45, 41, 38, 40][(i // 2) % 4], 0.25, 6.0, rng), t0 + 0.1)
    penta = [69, 72, 74, 76, 79, 81]
    tt = 2.0
    while tt < L:
        m = int(rng.choice(penta))
        add_at(bells, music_bell(m, rng, dec=rng.uniform(1.8, 3.0)) * rng.uniform(0.5, 1.0), tt)
        if rng.random() < 0.35:
            m2 = int(rng.choice(penta))
            add_at(bells, music_bell(m2, rng, dec=2.0) * 0.5, tt + rng.choice([0.75, 1.5]))
        tt += rng.uniform(4.5, 9.5)
    drone = periodic_drone(L, [(mtof(33), 1.0), (mtof(40), 0.6)], sr, rng, fc=300, lfo_cycles=4)
    pad, bells, pno = fold(pad, n), fold(bells, n), fold(pno, n)
    x = nr(pad) * dbg(-3) + nr(drone) * dbg(-5) + nr(bells) * dbg(-6) + nr(pno) * dbg(-9)
    ir = make_ir(5.5, rng, sr=sr, stereo=False, predelay=0.05, damp=2200, length=6.5)
    x = reverb_circ(x, ir, 0.8)
    x = circ_filter(x, lambda f: lowshelf_cut(f, 30, 2), sr)
    LOOPS["music_night.wav"] = True
    return normalize(x, -3.0)


def gen_music_storm():
    rng = np.random.default_rng(2201)
    sr = MSR
    L = 60.0
    n = int(L * sr)
    tail = int(8 * sr)
    bar = 2.5
    e8 = bar / 8
    pulse = np.zeros(n + tail)
    swell = np.zeros(n + tail)
    hits = np.zeros(n + tail)
    hi = np.zeros(n + tail)
    roots = [38, 38, 37, 39, 38, 38, 36, 37]      # D, D, C#, Eb, ...  (phrygian tension)
    pk = np.arange(int(0.6 * sr)) / sr
    accents = [1.0, 0.45, 0.6, 0.45, 0.8, 0.45, 0.6, 0.5]
    for b in range(int(L / bar)):
        root = roots[(b // 3) % len(roots)]
        f0 = mtof(root)
        for s in range(8):
            ph = 2 * np.pi * f0 * pk
            note = sum((1 / k) * lowpass_resp(k * f0, 260 + 120 * accents[s], 2) * np.sin(k * ph)
                       for k in range(1, 16))
            note = fade(note * (1 - np.exp(-pk / 0.004)) * np.exp(-pk / 0.14), sr, 0, 0.1)
            add_at(pulse, note * accents[s] * rng.uniform(0.9, 1.05), b * bar + s * e8)
        if b % 2 == 0:
            ht = np.arange(int(1.8 * sr)) / sr
            fdrop = 72 * np.exp(-ht / 0.15) + 38
            boom = np.sin(2 * np.pi * np.cumsum(fdrop) / sr) * np.exp(-ht / 0.45) * (1 - np.exp(-ht / 0.003))
            boom += 0.3 * lp(rng.standard_normal(len(ht)), 400, sr) * np.exp(-ht / 0.06) * (1 - np.exp(-ht / 0.002))
            boom = fade(boom, sr, 0, 0.4)
            add_at(hits, boom * (1.0 if b % 4 == 0 else 0.6), b * bar)
    clusters = [[50, 51, 57], [49, 50, 56], [51, 57, 58], [50, 53, 56], [46, 50, 51], [50, 51, 57]]
    for i in range(6):
        t0 = i * 10.0
        for m in clusters[i]:
            s = synth_note(m, 8.0, rng, att=7.5, rel=1.8, fc=900, voices=4, det=12, vib=6, vib_rate=4.5)
            tt = np.arange(len(s)) / sr
            s *= np.clip(tt / 8.0, 0, 1) ** 1.5 + 0.05
            add_at(swell, s, t0)
        if i % 2 == 1:
            m = int(rng.choice([81, 82, 76]))
            s = synth_note(m, 7.0, rng, att=3.0, rel=2.0, fc=2500, voices=3, det=9, vib=12, vib_rate=6.5)
            tt = np.arange(len(s)) / sr
            s *= 0.6 + 0.4 * np.sin(2 * np.pi * 9 * tt)   # tremolo
            add_at(hi, s, t0 + 1.0)
    # noise risers into every 10 s section
    nt = np.arange(n) / sr

    def G(f, tt):
        ph = np.mod(tt, 10.0)
        a = np.clip((ph - 7.0) / 3.0, 0, 1) ** 2
        ctr = 300 * 2 ** (3.5 * np.clip((ph - 7.0) / 3.0, 0, 1))
        return a * lognorm_band(f, ctr, 1.0)
    riser = shaped_noise(n, G, rng, sr=sr)
    drone = periodic_drone(L, [(mtof(26), 1.0), (mtof(33), 0.5)], sr, rng, fc=200, lfo_cycles=6)
    pulse, swell, hits, hi = fold(pulse, n), fold(swell, n), fold(hits, n), fold(hi, n)
    x = (nr(pulse) + dbg(-2) * nr(swell) + dbg(-3) * nr(hits) + dbg(-12) * nr(hi)
         + dbg(-7) * nr(drone) + dbg(-14) * nr(riser))
    ir = make_ir(2.6, rng, sr=sr, stereo=False, predelay=0.03, damp=2500, length=3.0)
    x = reverb_circ(x, ir, 0.5)
    x = circ_filter(x, lambda f: lowshelf_cut(f, 28, 2), sr)
    LOOPS["music_storm.wav"] = True
    return normalize(x, -3.0)


def gen_music_finale():
    rng = np.random.default_rng(2301)
    sr = MSR
    bar = 4.5
    bt = bar / 4
    total = 92.0
    n = int(total * sr)
    D, Ac, Bm, G, Df, Em, A, A7 = (
        ([50, 57, 62, 66], 38), ([52, 57, 61, 64], 37), ([50, 54, 59, 62], 35), ([50, 55, 59, 62], 43),
        ([50, 57, 62, 66], 42), ([50, 55, 59, 64], 40), ([49, 52, 57, 64], 45), ([49, 55, 57, 64], 45))
    prog = [D, Ac, Bm, G, Df, G, Em, A, D, Ac, Bm, G, Em, G, A, A7, D]
    mel = [
        [(0, 66, 1), (1, 69, 1), (2, 74, 2)],
        [(0, 73, 1.5), (1.5, 71, 0.5), (2, 69, 2)],
        [(0, 71, 1), (1, 74, 1), (2, 78, 2)],
        [(0, 76, 1.5), (1.5, 74, 0.5), (2, 71, 2)],
        [(0, 69, 1), (1, 66, 1), (2, 69, 1), (3, 74, 1)],
        [(0, 71, 2), (2, 67, 2)],
        [(0, 64, 1), (1, 67, 1), (2, 71, 2)],
        [(0, 69, 2), (2, 73, 1), (3, 76, 1)],
        [(0, 78, 1), (1, 76, 1), (2, 74, 2)],
        [(0, 76, 1), (1, 73, 1), (2, 69, 2)],
        [(0, 74, 1), (1, 78, 1), (2, 83, 2)],
        [(0, 81, 1.5), (1.5, 79, 0.5), (2, 74, 2)],
        [(0, 76, 1), (1, 79, 1), (2, 83, 1.5), (3.5, 81, 0.5)],
        [(0, 79, 2), (2, 74, 2)],
        [(0, 76, 1), (1, 78, 1), (2, 79, 1), (3, 76, 1)],
        [(0, 69, 2), (2, 73, 1), (3, 76, 1)],
        [(0, 74, 4)],
    ]
    pad = np.zeros(n)
    pno = np.zeros(n)
    strings = np.zeros(n)
    for i, ((voicing, bass), notes) in enumerate(zip(prog, mel)):
        t0 = 2.0 + i * bar
        last = i == len(prog) - 1
        hold = bar + (9.0 if last else 0.6)
        for m in voicing + ([69, 74] if last else []):
            add_at(pad, synth_note(m, hold, rng, att=2.0 if i else 3.0, rel=3.0 if not last else 6.0,
                                   fc=900 + 40 * i, voices=3, det=6), t0 - 0.3)
        add_at(pno, piano_note(bass, 0.35, bar + (5 if last else 0.3), rng), t0)
        for (o, m, d) in notes:
            vel = 0.42 + (0.1 if i >= 8 else 0.0) + rng.uniform(-0.03, 0.03)
            add_at(pno, piano_note(m, vel, d * bt + (6 if last else 0.4), rng), t0 + o * bt + rng.uniform(-0.015, 0.015))
        if last:   # rolled final chord
            for j, m in enumerate([50, 57, 62, 66, 69]):
                add_at(pno, piano_note(m, 0.3, 7.0, rng), t0 + 0.08 * j + 0.05)
        if i >= 8:
            sv = [m + 12 for m in voicing[1:]] + [bass + 12]
            amp = 0.5 + 0.5 * min(1.0, (i - 8) / 6)
            for m in sv:
                add_at(strings, synth_note(m, hold + 0.4, rng, att=1.8, rel=3.5 if not last else 7.0,
                                           fc=1400 + 60 * (i - 8), voices=5, det=10, vib=9, vib_rate=5.2, amp=amp),
                       t0 - 0.2)
    intro_air = periodic_drone(total, [(mtof(38), 1.0), (mtof(45), 0.5)], sr, rng, fc=250, lfo_cycles=2)
    x = dbg(-7) * nr(pad) + nr(pno) + dbg(-5) * strings / rms(strings[int(40 * sr):int(76 * sr)]) \
        + dbg(-16) * nr(intro_air)
    ir = make_ir(3.5, rng, sr=sr, stereo=False, predelay=0.03, damp=3500, length=4.5)
    x = reverb(x, ir, 0.55)
    x = hp(x, 35, sr)
    x = fade(x, sr, 1.5, 5.0)
    return normalize(x, -3.0)


# ============================================================== 1.1: combat & creatures
def gen_cannon():
    rng = np.random.default_rng(1101)
    dur = 3.2
    n = int(dur * SR)
    t = np.arange(n) / SR
    crack = rng.standard_normal(n) * np.exp(-t / 0.006)
    f = 75 * np.exp(-t / 0.25) + 34
    boom = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.55)
    tail = lp(rng.standard_normal(n), 180) * np.exp(-t / 0.9) * (1 - np.exp(-t / 0.02))
    mid = bp(rng.standard_normal(n), 300, 2500) * np.exp(-t / 0.12)
    x = dbg(-4) * nr(crack) + nr(boom) * 1.2 + dbg(-3) * nr(tail) + dbg(-8) * nr(mid)
    # distant cliffs echo
    d = int(0.62 * SR)
    echo = np.zeros(n)
    echo[d:] = lp(x[:-d], 900) * 0.28
    x = x + echo
    ir = make_ir(2.6, rng, stereo=False, predelay=0.02, damp=1800)
    x = reverb(x, ir, 0.35)
    return normalize(fade(hp(x, 25), SR, 0.0005, 0.6), -1.0, crest=17)


def gen_harpoon():
    rng = np.random.default_rng(1102)
    dur = 1.4
    n = int(dur * SR)
    t = np.arange(n) / SR
    thunk = resonate(rng.standard_normal(n) * np.exp(-t / 0.004), [120, 260, 410], [30, 50, 80], [1.0, 0.6, 0.4])
    hiss = bp(rng.standard_normal(n), 1800, 7000) * np.exp(-t / 0.08)
    fz = 900 * np.exp(-t / 0.5) + 300
    whizz = nb_noise(fz, 60, rng) * bump(t, 0.03, 0.12, 1.5) * np.exp(-t / 0.45)
    ring = resonate(rng.standard_normal(n) * np.exp(-t / 0.002), [1830, 2950, 4410], [6, 9, 12], [1.0, 0.5, 0.3])
    x = nr(thunk) + dbg(-4) * nr(hiss) + dbg(-8) * nr(whizz) + dbg(-16) * nr(ring)
    ir = make_ir(0.9, rng, stereo=False, predelay=0.01, damp=3000)
    x = reverb(x, ir, 0.2)
    return normalize(fade(hp(x, 50), SR, 0.0005, 0.3), -2.0, crest=16)


def gen_flare():
    rng = np.random.default_rng(1103)
    dur = 2.6
    n = int(dur * SR)
    t = np.arange(n) / SR
    pop = lp(rng.standard_normal(n), 2500) * np.exp(-t / 0.01)
    fizz = bp(rng.standard_normal(n), 2000, 9000) * (1 - np.exp(-t / 0.05)) * np.exp(-t / 1.4)
    idx = poisson_idx(lambda tt: 40 * np.exp(-tt / 1.2), n, rng)
    crackle = scatter(n, idx, rng.lognormal(0, 0.5, len(idx)), np.hanning(int(0.0015 * SR) + 3))
    whoosh = bp(rng.standard_normal(n), 400, 2000) * bump(t, 0.05, 0.35, 1.5)
    x = dbg(-2) * nr(pop) + nr(fizz) + dbg(-6) * nr(hp(crackle, 1500)) + dbg(-5) * nr(whoosh)
    return normalize(fade(hp(x, 80), SR, 0.001, 0.5), -3.0, crest=16)


def gen_rumble():
    rng = np.random.default_rng(1104)
    dur = 2.6
    n = int(dur * SR)
    t = np.arange(n) / SR
    env = bump(t, 0.0, 0.9, 1.4)
    body = lp(rng.standard_normal(n), 110, order=4) * (0.6 + 0.4 * rand_curve(dur, 0.2, rng)(t))
    sub = np.sin(2 * np.pi * np.cumsum(38 + 6 * rand_curve(dur, 0.4, rng)(t)) / SR)
    groan = resonate(lp(rng.standard_normal(n), 400), [95, 180, 260], [12, 20, 30], [1.0, 0.5, 0.3])
    x = (nr(body) + dbg(-2) * nr(sub) + dbg(-10) * nr(groan)) * env
    ir = make_ir(2.0, rng, stereo=False, predelay=0.03, damp=600)
    x = reverb(x, ir, 0.5)
    return normalize(fade(hp(x, 22), SR, 0.2, 0.6), -2.0)


def gen_squid_roar():
    rng = np.random.default_rng(1105)
    dur = 3.4
    n = int(dur * SR)
    t = np.arange(n) / SR
    f0 = 62 * np.exp(-t / 3.0) + 30 + 3 * rand_curve(dur, 0.15, rng)(t)
    ph = np.cumsum(f0) / SR
    buzz = sg.sawtooth(2 * np.pi * ph) + 0.4 * rng.standard_normal(n)
    voice = resonate(buzz, [220, 480, 900, 1600], [60, 90, 140, 200], [1.0, 0.7, 0.35, 0.15])
    env = bump(t, 0.0, 0.5, 1.2) * fade(np.ones(n), SR, 0.08, 1.2)
    gush = bp(rng.standard_normal(n), 200, 3000) * bump(t, 0.1, 0.4, 1.3)
    bub = np.zeros(n)
    for _ in range(60):
        st = int(rng.uniform(0.0, dur - 0.3) * SR)
        b = bubble(rng.uniform(150, 900), rng.uniform(0.02, 0.08), rng=rng)
        e = min(n, st + len(b))
        bub[st:e] += b[:e - st] * rng.uniform(0.3, 1.0)
    x = nr(voice) * env + dbg(-6) * nr(gush) + dbg(-10) * nr(bub)
    ir = make_ir(2.4, rng, stereo=False, predelay=0.02, damp=1200)
    x = reverb(lp(x, 2500), ir, 0.45)
    return normalize(fade(hp(x, 25), SR, 0.01, 0.8), -1.5)


def gen_hull_hit():
    rng = np.random.default_rng(1106)
    dur = 1.6
    n = int(dur * SR)
    t = np.arange(n) / SR
    exc = rng.standard_normal(n) * np.exp(-t / 0.008)
    body = resonate(exc, [70, 115, 190, 310, 520], [14, 18, 26, 40, 70], [1.0, 0.8, 0.6, 0.35, 0.2])
    crack = hp(rng.standard_normal(n), 1200) * np.exp(-t / 0.025)
    slosh = bp(rng.standard_normal(n), 250, 2500) * bump(t, 0.05, 0.25, 1.4)
    x = nr(body) * 1.3 + dbg(-7) * nr(crack) + dbg(-8) * nr(slosh)
    ir = make_ir(0.6, rng, stereo=False, predelay=0.004, damp=2200)
    x = reverb(x, ir, 0.25)
    return normalize(fade(hp(x, 35), SR, 0.0005, 0.4), -1.5, crest=15)


def gen_coins():
    rng = np.random.default_rng(1107)
    dur = 0.9
    n = int(dur * SR)
    x = np.zeros(n)
    for k in range(4):
        st = int((0.02 + k * rng.uniform(0.06, 0.11)) * SR)
        m = n - st
        tt = np.arange(m) / SR
        base = rng.uniform(2600, 3400)
        clink = np.zeros(m)
        for ratio, dec in [(1.0, 0.12), (2.32, 0.07), (3.9, 0.05), (5.4, 0.03)]:
            clink += np.sin(2 * np.pi * base * ratio * tt + rng.uniform(0, 6.28)) * np.exp(-tt / dec) / ratio
        x[st:] += clink * rng.uniform(0.5, 1.0)
    ir = make_ir(0.5, rng, stereo=False, predelay=0.005, damp=5000)
    x = reverb(x, ir, 0.2)
    return normalize(fade(x, SR, 0.0005, 0.2), -6.0)


# ============================================================== registry
SFX = [
    # name, function, sample rate, is_loop
    ("ocean_loop.wav", gen_ocean, SR, True),
    ("lapping_loop.wav", gen_lapping, SR, True),
    ("wind_loop.wav", gen_wind, SR, True),
    ("storm_loop.wav", gen_storm, SR, True),
    ("engine_loop.wav", gen_engine, SR, True),
    ("splash1.wav", lambda: gen_splash(1), SR, False),
    ("splash2.wav", lambda: gen_splash(2), SR, False),
    ("splash3.wav", lambda: gen_splash(3), SR, False),
    ("creak1.wav", lambda: gen_creak(1), SR, False),
    ("creak2.wav", lambda: gen_creak(2), SR, False),
    ("creak3.wav", lambda: gen_creak(3), SR, False),
    ("thunder1.wav", lambda: gen_thunder(1), SR, False),
    ("thunder2.wav", lambda: gen_thunder(2), SR, False),
    ("gull1.wav", lambda: gen_gull(1), SR, False),
    ("gull2.wav", lambda: gen_gull(2), SR, False),
    ("gull3.wav", lambda: gen_gull(3), SR, False),
    ("bell.wav", gen_bell, SR, False),
    ("pickup.wav", gen_pickup, SR, False),
    ("ignite.wav", gen_ignite, SR, False),
    ("ui_click.wav", gen_ui_click, SR, False),
    ("ui_open.wav", gen_ui_open, SR, False),
    ("horn.wav", gen_horn, SR, False),
    ("cannon.wav", gen_cannon, SR, False),
    ("harpoon.wav", gen_harpoon, SR, False),
    ("flare.wav", gen_flare, SR, False),
    ("rumble.wav", gen_rumble, SR, False),
    ("squid_roar.wav", gen_squid_roar, SR, False),
    ("hull_hit.wav", gen_hull_hit, SR, False),
    ("coins.wav", gen_coins, SR, False),
    ("music_day.wav", gen_music_day, MSR, True),
    ("music_night.wav", gen_music_night, MSR, True),
    ("music_storm.wav", gen_music_storm, MSR, True),
    ("music_finale.wav", gen_music_finale, MSR, False),
]


# ============================================================ verification
def read_wav(path):
    with wave.open(path, "rb") as w:
        ch, sr, nf = w.getnchannels(), w.getframerate(), w.getnframes()
        d = np.frombuffer(w.readframes(nf), dtype="<i2").astype(np.float64) / 32768.0
    return d.reshape(-1, ch), sr


def verify(names=None):
    print()
    hdr = f"{'file':20s} {'ch':>2s} {'sr':>6s} {'dur s':>6s} {'peak dB':>8s} {'rms dB':>7s} " \
          f"{'KB':>6s}  {'loop jump/typ':>14s}  status"
    print(hdr)
    print("-" * len(hdr))
    total = 0
    problems = []
    for (name, _, _, is_loop) in SFX:
        if names and name not in names:
            continue
        path = os.path.join(OUT, name)
        if not os.path.exists(path):
            print(f"{name:20s} MISSING")
            problems.append(name + ": missing")
            continue
        x, sr = read_wav(path)
        size = os.path.getsize(path)
        total += size
        pk = 20 * np.log10(np.max(np.abs(x)) + 1e-12)
        r = 20 * np.log10(rms(x))
        status = []
        if not np.all(np.isfinite(x)):
            status.append("NaN")
        if pk > -0.5:
            status.append("HOT")
        if np.max(np.abs(x)) >= 0.9999:
            status.append("CLIP")
        lj = ""
        if is_loop:
            dif = np.abs(np.diff(x, axis=0))
            typ = np.percentile(dif, 99.0)
            jump = np.max(np.abs(x[0] - x[-1]))
            ratio = jump / (typ + 1e-12)
            lj = f"{jump:.4f}/{ratio:4.2f}"
            if ratio > 1.0:
                status.append("LOOP-JUMP")
        else:
            # one-shots must start and end near silence (no click)
            if np.max(np.abs(x[:1])) > 0.02 or np.max(np.abs(x[-1:])) > 0.02:
                status.append("EDGE")
        print(f"{name:20s} {x.shape[1]:2d} {sr:6d} {len(x) / sr:6.2f} {pk:8.2f} {r:7.2f} "
              f"{size / 1024:6.0f}  {lj:>14s}  {'OK' if not status else ','.join(status)}")
        if status:
            problems.append(f"{name}: {','.join(status)}")
    print("-" * len(hdr))
    print(f"total size: {total / 1024 / 1024:.2f} MB")
    return problems


def main():
    os.makedirs(OUT, exist_ok=True)
    only = set(a for a in sys.argv[1:] if not a.startswith("-"))
    if "--verify" not in sys.argv:
        for (name, fn, sr, _) in SFX:
            if only and name not in only:
                continue
            t0 = time.time()
            x = fn()
            assert np.all(np.isfinite(x)), name
            write_wav(name, x, sr)
            print(f"wrote {name:20s} {time.time() - t0:6.1f}s", flush=True)
    probs = verify(only or None)
    if probs:
        print("ISSUES:", probs)
        sys.exit(1)


if __name__ == "__main__":
    main()
