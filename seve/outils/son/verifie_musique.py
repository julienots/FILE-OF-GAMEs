"""Contrôle des musiques et ambiances décodées : durée, niveau, raccord de boucle, écarts de niveau, équilibre des bandes."""
import glob, os, numpy as np, soundfile as sf, pyloudnorm as pn, tempfile
D = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../son")); C = os.environ.get("SEVE_CACHE", tempfile.gettempdir() + "/seve_son")
for p in sorted(glob.glob(f"{D}/mus/*.ogg") + glob.glob(f"{D}/amb/*.ogg")):
    x, sr = sf.read(p); n = os.path.basename(p)[:-4]; L = pn.Meter(sr).integrated_loudness(x); b = "/amb/" in p or n not in ("victoire", "defaite", "egalite"); s = ""
    if b:
        c = np.concatenate([x[-2048:], x[:2048]]); d2 = np.abs(np.diff(c, 2, axis=0)).max(1); t = np.abs(np.diff(x, 2, axis=0)).max(1); s = f"raccord : courbure {d2[2040:2054].max() / np.percentile(t, 99):.2f}×p99, rms avant/après {np.sqrt((x[-4410:] ** 2).mean()):.3f}/{np.sqrt((x[:4410] ** 2).mean()):.3f}"
        r = f"{C}/{n}.ref.wav"
        if os.path.exists(r): y = sf.read(r)[0]; s += f", longueur {'ok' if len(y) == len(x) else 'ECART ' + str(len(x) - len(y))}, erreur codec aux bords {np.sqrt(((x[-512:] - y[-512:]) ** 2).mean()):.4f}/{np.sqrt(((x[:512] - y[:512]) ** 2).mean()):.4f} (ailleurs {np.sqrt(((x[:len(y)] - y[:len(x)]) ** 2).mean()):.4f})"
    m = x.mean(1); S = np.abs(np.fft.rfft(m)) ** 2; f = np.fft.rfftfreq(len(m), 1 / sr); B = [S[(f >= a) & (f < z)].sum() for a, z in ((20, 120), (120, 400), (400, 1500), (1500, 5000), (5000, 16000))]; B = 10 * np.log10(np.array(B) / sum(B)); k = int(sr * 4); e = [20 * np.log10(np.sqrt((x[i:i + k] ** 2).mean()) + 1e-9) for i in range(0, len(x) - k + 1, k)]; cor = np.corrcoef(x.T)[0, 1]
    print(f"{n:17s} {len(x) / sr:5.1f}s {L:6.1f} LUFS crête {20 * np.log10(np.abs(x).max()):5.1f} bandes {' '.join(f'{v:4.0f}' for v in B)} dB, 4 s mini/maxi {min(e):.0f}/{max(e):.0f}, stéréo {cor:.2f} {s}")
