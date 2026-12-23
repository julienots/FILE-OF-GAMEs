"""Doublage : synthèse neuronale Supertonic 2 (MIT), relecture par Whisper, traitement studio. python voix.py MODELES [part/parts]"""
import sys, os, json, re, difflib, subprocess, unicodedata, numpy as np, sherpa_onnx as so
from scipy import signal
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from repliques import R, V, QUI
M = sys.argv[1]; k, n = (map(int, sys.argv[2].split("/")) if len(sys.argv) > 2 else (0, 1)); D = M + "/sherpa-onnx-supertonic-tts-int8-2026-03-06/"; W = M + "/sherpa-onnx-whisper-small/small-"
RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); OUT = RACINE + "/audio/voix/"
tts = so.OfflineTts(so.OfflineTtsConfig(model=so.OfflineTtsModelConfig(supertonic=so.OfflineTtsSupertonicModelConfig(*[D + x for x in ("duration_predictor.int8.onnx", "text_encoder.int8.onnx", "vector_estimator.int8.onnx", "vocoder.int8.onnx", "tts.json", "unicode_indexer.bin", "voice.bin")]), num_threads=1)))
asr = so.OfflineRecognizer.from_whisper(W + "encoder.int8.onnx", W + "decoder.int8.onnx", W + "tokens.txt", language="fr", num_threads=1); SR = 44100
def bp(x, lo, hi, o=2): return signal.sosfilt(signal.butter(o, [lo, hi], "band", fs=SR, output="sos"), x)
def shelf(x, f, g): return x + (10 ** (g / 20) - 1) * signal.sosfilt(signal.butter(1, f, "low", fs=SR, output="sos"), x)
def comp(x, th=.12, r=3.):
    e = np.sqrt(signal.lfilter([.002], [1, -.998], x ** 2) + 1e-9); return x * np.where(e > th, (e / th) ** (1 / r - 1), 1)
def reverb(x, t, mix, pre=.012, lp=5000, seed=3):
    L = int(SR * t); h = np.random.default_rng(seed).standard_normal(L) * np.exp(-6.9 * np.arange(L) / L); h = signal.sosfilt(signal.butter(1, lp, fs=SR, output="sos"), h); h /= np.sqrt((h ** 2).sum()); y = np.concatenate([x, np.zeros(L)]); w = signal.fftconvolve(y, h)[:len(y)]; p = int(pre * SR); w = np.concatenate([np.zeros(p), w])[:len(y)]; return y + mix * w
def chain(x, kind):
    x = signal.sosfilt(signal.butter(2, 60, "high", fs=SR, output="sos"), x); x = x / (np.abs(x).max() + 1e-9) * .7; x = comp(x)
    if kind == "film": x = reverb(shelf(x, 220, 2.5), .9, .16)
    elif kind == "proche": x = reverb(shelf(x, 220, 2.), .4, .10)
    elif kind == "masque": x = reverb(shelf(np.tanh(x * 1.6) * .6 + .25 * bp(x, 500, 1800), 300, 2), .3, .10, lp=2500)
    elif kind == "casque": d = int(.007 * SR); y = x.copy(); y[d:] += .35 * x[:-d]; x = reverb(shelf(y, 200, 4), .35, .14, lp=2200)
    elif kind == "radio": x = np.tanh(bp(x, 380, 3300) * 5) * .5; x = x + np.random.default_rng(1).standard_normal(len(x)) * .006
    elif kind == "mega": x = reverb(np.tanh(bp(x, 420, 3600) * 5) * .5, 1.4, .35, .06, 3000)
    elif kind == "place": y = np.tanh(bp(x, 180, 5200) * 2.5) * .6; z = np.zeros(len(y) + int(.5 * SR)); z[:len(y)] += y; e = int(.23 * SR); z[e:e + len(y)] += .32 * y; e = int(.41 * SR); z[e:e + len(y)] += .15 * y; x = reverb(z, 1.6, .25, .03, 3500)
    elif kind == "loin": x = reverb(bp(x, 160, 7000), .7, .28)
    f = int(.012 * SR); x[:f] *= np.linspace(0, 1, f); x[-f * 4:] *= np.linspace(1, 0, f * 4); rms = np.sqrt((x[np.abs(x) > .02] ** 2).mean()); x = x * (.17 / rms); return np.tanh(x * 1.1) * .92 if np.abs(x).max() > .92 else x
norm = lambda s: re.sub(r"[^a-z0-9 ]", " ", unicodedata.normalize("NFD", s.lower().replace("œ", "oe").replace("9", "neuf").replace("40", "quarante").replace("15", "quinze").replace("11", "onze")).encode("ascii", "ignore").decode()).split()
bilan = {}
for i, (id_, (v, txt)) in enumerate(R.items()):
    if i % n != k or (len(sys.argv) > 3 and id_ not in sys.argv[3:]): continue
    sid, sp, pitch, kind = V[v]; best = None
    for essai in range(5):
        g = so.GenerationConfig(); g.sid = sid; g.num_steps = 12 + 2 * essai; g.speed = sp / pitch * (1 - .03 * essai); g.extra = {"lang": "fr"}
        x = np.array(tts.generate(txt, g).samples); idx = np.where(np.abs(x) > .012)[0]; x = x[max(0, idx[0] - 1500):idx[-1] + 5000]
        st = asr.create_stream(); y = signal.resample_poly(np.concatenate([np.zeros(8000), x, np.zeros(12000)]), 160, 441).astype("f"); st.accept_waveform(16000, y); asr.decode_stream(st)
        s = difflib.SequenceMatcher(None, " ".join(norm(txt)), " ".join(norm(st.result.text))).ratio()
        if best is None or s > best[0]: best = (s, x, st.result.text)
        if s > .93: break
    x = signal.resample(best[1], int(len(best[1]) / pitch)); x = chain(x, kind); p = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", OUT + id_ + ".ogg"], input=x.astype("<f4").tobytes(), check=True)
    bilan[id_] = [round(best[0], 2), round(len(x) / SR, 2), best[2]]; print(id_, *bilan[id_], flush=True)
json.dump(bilan, open(M + "/bilan_%d.json" % k, "w"), ensure_ascii=False)
if k == 0: json.dump({i: [QUI[v], t] for i, (v, t) in R.items()}, open(RACINE + "/data/repliques.json", "w"), ensure_ascii=False, indent=0)
