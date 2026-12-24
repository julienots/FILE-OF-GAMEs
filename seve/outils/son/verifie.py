"""Contrôle numérique : niveaux, bords, silences, spectre. verifie.py [--image sortie.png nom...]"""
import sys, glob, os, numpy as np, soundfile as sf
D = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../son")); bad = 0
if "--image" in sys.argv:
    import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
    i = sys.argv.index("--image"); fs = [p for n in sys.argv[i + 2:] for p in sorted(glob.glob(f"{D}/*/{n}.*")) if not p.endswith(".import")]; c = 6; r = -(-len(fs) // c); f, ax = plt.subplots(r, c, figsize=(20, 2.6 * r), squeeze=False)
    for a, p in zip(ax.flat, fs): x, sr = sf.read(p); x = x if x.ndim == 1 else x.mean(1); a.specgram(np.pad(x, 600) + 1e-9, 1024, sr, noverlap=896, vmin=-130, vmax=-40, cmap="magma"); a.set_ylim(0, 12000); a.set_title(os.path.basename(p)[:-4], fontsize=9)
    plt.tight_layout(); plt.savefig(sys.argv[i + 1], dpi=60); sys.exit()
for p in sorted(glob.glob(f"{D}/sfx/*.wav") + glob.glob(f"{D}/sfx/*.ogg")):
    x, sr = sf.read(p); m = x if x.ndim == 1 else x.mean(1); a = np.abs(m); k = int(.05 * sr); e = np.sqrt(np.convolve(m ** 2, np.ones(k) / k, "same")); S = np.abs(np.fft.rfft(m)) ** 2; f = np.fft.rfftfreq(len(m), 1 / sr); c = (S * f).sum() / S.sum(); grave = S[f < 200].sum() / S.sum(); att = np.argmax(e) / sr; w = []
    if a.max() > .9: w.append("CRETE")
    if a[-1] > .003 or a[0] > .003: w.append("BORD")
    if abs(m.mean()) > .002: w.append("CONTINU")
    if not np.isfinite(x).all(): w.append("NAN")
    if a[:int(.03 * sr)].max() < .02 * a.max() and "voix" not in p: w.append("RETARD")
    if 20 * np.log10(e.max()) < -30 or 20 * np.log10(e.max()) > -7: w.append("NIVEAU")
    bad += bool(w); print(f"{os.path.basename(p)[:-4]:24s} {len(m) / sr:5.2f}s crete {20 * np.log10(a.max()):6.1f} rms50 {20 * np.log10(e.max()):6.1f} centre {c:6.0f}Hz grave {grave * 100:3.0f}% max@{att:.2f} {' '.join(w)}")
print("à revoir :", bad)
