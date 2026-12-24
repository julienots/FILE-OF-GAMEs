"""Voix de THOR : synthèse Supertonic 2 (MIT) par sherpa-onnx (Apache 2.0), relecture par Whisper, puis transformation (WORLD, licence BSD) et salles.
Aucune voix de personne réelle n'est imitée. python voix.py [MODELES] [ids...] ; MODELES contient tts/ et asr/ (défaut /opt/son_ref)."""
import sys, re, difflib, unicodedata, pickle
from base import *
import pyworld as pw, sherpa_onnx as so
MOD = next((a for a in sys.argv[1:] if "/" in a), "/opt/son_ref"); IDS = [a for a in sys.argv[1:] if "/" not in a]
D = glob.glob(MOD + "/tts/*supertonic*")[0] + "/"; W = glob.glob(MOD + "/asr/*whisper*")[0] + "/small-"; CACHE = MOD + "/cache_voix/"; os.makedirs(CACHE, exist_ok=True)
tts = so.OfflineTts(so.OfflineTtsConfig(model=so.OfflineTtsModelConfig(supertonic=so.OfflineTtsSupertonicModelConfig(*[D + x for x in ("duration_predictor.int8.onnx", "text_encoder.int8.onnx", "vector_estimator.int8.onnx", "vocoder.int8.onnx", "tts.json", "unicode_indexer.bin", "voice.bin")]), num_threads=1)))
asr = so.OfflineRecognizer.from_whisper(W + "encoder.int8.onnx", W + "decoder.int8.onnx", W + "tokens.txt", language="fr", num_threads=1)
TX = json.load(open(RACINE + "/data/textes.json"))
DIRE = {"Mjöllnir": "Miolnir", "Völva": "Veulva", "Ragnarök": "Ragnareuk"}
def dire(t):
    for a, b in DIRE.items(): t = t.replace(a, b)
    return t
norm = lambda s: " ".join(re.sub(r"[^a-z0-9 ]", " ", unicodedata.normalize("NFD", s.lower().replace("œ", "oe").replace("9", "neuf").replace("3", "trois").replace("1000", "mille")).encode("ascii", "ignore").decode()).split())
def lire(x):
    st = asr.create_stream(); y = signal.resample_poly(np.concatenate([np.zeros(12000), x / np.abs(x).max() * .6, np.zeros(16000)]), 160, 441).astype("f"); st.accept_waveform(16000, y); asr.decode_stream(st); return st.result.text.strip()
def score(t, lu): return max(difflib.SequenceMatcher(None, norm(a), norm(lu)).ratio() for a in (t, dire(t)))
def parle(t, sid, sp, essais=5):
    """Une prise : on garde la mieux comprise par la reconnaissance vocale."""
    p = CACHE + hashlib.md5(f"{t}|{sid}|{sp}".encode()).hexdigest()[:16] + ".pkl"
    if os.path.exists(p): return pickle.load(open(p, "rb"))
    best = None
    for k in range(essais):
        g = so.GenerationConfig(); g.sid = sid; g.num_steps = 14 + 2 * k; g.speed = sp * (1 - .03 * k); g.extra = {"lang": "fr"}; x = np.array(tts.generate(dire(t), g).samples, float); i = np.where(np.abs(x) > .012 * np.abs(x).max() / .5)[0]; x = x[max(0, i[0] - 900):i[-1] + 3500]; s = score(t, lire(x))
        if best is None or s > best[0]: best = (s, x)
        if s > .94: break
    pickle.dump(best, open(p, "wb")); return best
def respire(x, plus):
    """Allonge les silences entre les phrases : ces dieux prennent leur temps."""
    e = uniform_filter1d(np.abs(x), N(.02)); b = np.diff(np.concatenate([[0], (e < e.max() * .035).astype(int), [0]])); o = []; j = 0
    for a, c in zip(np.where(b == 1)[0], np.where(b == -1)[0]):
        if c - a > N(.11) and a > N(.15) and c < len(x) - N(.2): m = (a + c) // 2; o += [x[j:m], np.zeros(N(plus))]; j = m
    return np.concatenate(o + [x[j:]])
def prise(t, sid, sp, plus=0.): s, x = parle(t, sid, sp); return s, respire(x, plus)
# --- Outils de timbre
def monde(x): f0, t = pw.harvest(x, SR, f0_floor=60, f0_ceil=420, frame_period=5.); f0 = pw.stonemask(x, f0, t, SR); return [f0, pw.cheaptrick(x, f0, t, SR), pw.d4c(x, f0, t, SR)]
def rejoue(m, haut=1., formants=1., souffle=0., trem=0., plat=1., s=0, chuchote=False, pas=5.):
    """Resynthèse : hauteur, taille de la gorge, souffle, tremblement de vieillesse, mélodie aplatie. haut et formants : nombres ou courbes."""
    f0, sp, ap = (a.copy() for a in m); n = len(f0); r = G(("v", s)); v = f0 > 0; md = np.exp(np.log(f0[v]).mean()) if v.any() else 120.; f0[v] = md * (f0[v] / md) ** plat; tt = np.arange(n) * .005; h = haut if np.isscalar(haut) else np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(haut)), haut)
    f0 *= h * (1 + trem * (np.sin(PI2 * 5.4 * tt + 2 * np.sin(PI2 * .7 * tt)) + 1.2 * gaussian_filter1d(r.standard_normal(n), 2)))
    fm = np.full(n, float(formants)) if np.isscalar(formants) else np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(formants)), formants); k = np.arange(sp.shape[1])
    if np.any(np.abs(fm - 1) > 1e-3): sp = np.array([np.exp(np.interp(k / fm[i], k, np.log(sp[i]))) for i in range(n)]); ap = np.array([np.interp(k / fm[i], k, ap[i]) for i in range(n)])
    if souffle: ap = np.clip(ap ** (1 - souffle), 0, 1)
    if chuchote: f0[:] = 0; ap[:] = 1.; sp *= np.maximum(k * SR / (2 * (len(k) - 1)) / 900 + .15, .2)[None] ** .9
    return pw.synthesize(f0, sp.copy(order="C"), ap.copy(order="C"), SR, pas)
def cale(m, ref):
    """Déforme le temps de m pour suivre mot à mot la prise ref (alignement dynamique)."""
    q = lambda a: (lambda L: (L - L.mean(0)) / (L.std(0) + .3))(np.log(np.array([a[1][:, int(u):int(v) + 1].mean(1) for u, v in zip(np.geomspace(5, 700, 21)[:-1], np.geomspace(5, 700, 21)[1:])]).T + 1e-9)[::2])
    A, B = q(ref), q(m); n, k = len(A), len(B); C_ = ((A[:, None] - B[None]) ** 2).mean(2); Dn = np.full((n + 1, k + 1), 1e9); Dn[0, 0] = 0; P = np.zeros((n, k), int)
    for i in range(n):
        for j in range(k):
            o = (Dn[i, j], Dn[i, j + 1] + .25, Dn[i + 1, j] + .25); a = int(np.argmin(o)); P[i, j] = a; Dn[i + 1, j + 1] = C_[i, j] + o[a]
    i, j = n - 1, k - 1; ch = []
    while i >= 0 and j >= 0: ch.append((i, j)); a = P[i, j]; i -= a != 2; j -= a != 1
    ch = np.array(ch[::-1]); mj = np.array([ch[ch[:, 0] == i, 1].mean() for i in range(n)]); pos = np.clip(np.interp(np.arange(len(ref[0])), np.arange(n) * 2, gaussian_filter1d(mj, 2) * 2), 0, len(m[0]) - 1); i0 = pos.astype(int); i1 = np.minimum(i0 + 1, len(m[0]) - 1); w = (pos - i0)[:, None]; f0 = m[0][np.round(pos).astype(int)]
    return [f0.copy(), np.exp((1 - w) * np.log(m[1][i0]) + w * np.log(m[1][i1])).copy(order="C"), ((1 - w) * m[2][i0] + w * m[2][i1]).copy(order="C")]
def rape(x, k=.3, s=0):
    """Voix usée : une vibration sur deux est plus faible, le grain s'entend sans changer la mélodie."""
    f0, t = pw.dio(x, SR, f0_floor=50, f0_ceil=300); f = np.interp(np.arange(len(x)), np.arange(len(f0)) * .005 * SR, np.where(f0 > 0, f0, 90)); ph = np.cumsum(f) / SR; r = G(("ra", s)); a = 1 - k * (.5 + .5 * np.sin(np.pi * ph)) - k * .5 * np.abs(F(r.standard_normal(len(x)), 15, 60)) * 4; return x * a
def comp(x, th=.10, r=3.2): e = np.sqrt(signal.lfilter([.0025], [1, -.9975], x ** 2) + 1e-9); return x * np.where(e > th, (e / th) ** (1 / r - 1), 1)
def pose(x): x = F(x, 55); return comp(x / (np.abs(x).max() + 1e-9) * .7)
def tube(x, fs, tau, wet, s=0): L = N(.5); h = modes(.5, fs, [tau / (1 + .2 * i) for i in range(len(fs))], [.9 ** i for i in range(len(fs))], s); h /= np.sqrt((h ** 2).sum()); return np.pad(x, (0, L)) + wet * signal.fftconvolve(x, np.append(h, 0.))[:len(x) + L]
def pad(x, n): return np.pad(x, (0, max(0, n - len(x))))[:max(n, len(x))]
# --- Distribution : voix, débit, hauteur
def coupe_fin(t, avant, sid, sp):
    """Un mot seul est mal dit par la synthèse : on le fait dire au bout d'une phrase et on coupe au silence."""
    s, x = parle(avant + " " + t, sid, sp); e = uniform_filter1d(np.abs(x), N(.02)); b = np.diff(np.concatenate([[0], (e < e.max() * .04).astype(int), [0]])); L = [(c - a, a, c) for a, c in zip(np.where(b == 1)[0], np.where(b == -1)[0]) if a > N(.2) and c < len(x) - N(.15)]
    return s, x[max(L)[2] - N(.03):]
def lent(x, t, pas=.092):
    """Ralentit une réplique trop vite dite, sans changer la hauteur (WSOLA de ffmpeg)."""
    k = max(.74, min(1., len(x) / SR / .86 / (.35 + pas * len(t))))
    return x if k > .97 else np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-af", f"atempo={k:.3f}", "-f", "f32le", "-"], input=x.astype("<f4").tobytes(), capture_output=True).stdout, "<f4").astype(float)
def v_thor(t, retour=False):
    s, x = coupe_fin(t, "Personne n'est venu.", 6, .74 / .86) if t == "Thor." else prise(t, 6, .78 / .86, .28); x = lent(x, t); x = vite(x, .86); y = rape(x, .22); y = sature(y / np.abs(y).max(), 1.3); b = F(y, None, 210); y = cloche(cloche(cloche(y + .15 * b, 2900, 5., .7), 420, -3), 6500, 3.); return s, salle(pose(y), "piece", .09)
def v_volva(t):
    s, x = prise(t, 0, .82, .2); m = monde(x); y = rejoue(m, 1.10, 1.035, .35, .022, .85, t); c = rejoue(m, chuchote=True, formants=1.03, s=t); c *= np.sqrt((y ** 2).mean() / (c ** 2).mean()); y = cloche(y + .42 * c, 200, 2.); y = cloche(y, 5200, 3.); return s, salle(pose(rape(y, .16, t)), "seche", .05)
def v_heimdall(t):
    s, x = prise(t, 8, .84 / .9, .25); x = vite(x, .9); y = rape(x, .22); y = tube(y / np.abs(y).max(), [142, 287, 455, 790, 1130, 1710, 2360],   .04, .38); y = cloche(cloche(y, 480, -5, .8), 1150, 4, 1.5); return s, salle(pose(sature(y, 1.5)), "cathedrale", .36, bas=160)
def v_mere(t):
    s, x = prise(t, 2, .80, .2); m = monde(x); L = [(rejoue(m, 1., 1., .25, .006, .9, 1), 0, 1.), (rejoue(m, 1.045, 1.06, .4, .01, .9, 2), .031, .42), (rejoue(m, .945, .95, .4, .01, .9, 3), .052, .42), (rejoue(m, .5, .86, .3, .01, .8, 4), .018, .30), (rejoue(m, 1.5, 1.15, .6, .02, .9, 5), .075, .13), (rejoue(m, chuchote=True), .09, 1.2)]; return s, salle(pose(somme(*L)), "bois", .26, bas=180)
def v_hrungnir(t, hz=.52, fm=.84, wet=.1, cons=.8):
    s, x = prise(t, 9, .92, .2); m = monde(x); y = rejoue(m, hz, fm, .0, .012, .85, 9, pas=8.6); h = F(rejoue(m, .78, .95, .3, .02, .85, 3, pas=8.6), 1500); y = rape(y, .4); y = y / np.abs(y).max(); y = sature(y + .3 * F(y, None, 160), 1.7) + cons * h / np.abs(h).max(); y = cloche(cloche(y, 1900, 7, .7), 350, -4); return s, salle(pose(corps_tel(y, .25)), "vallee", wet, bas=180)
def v_odin(t):
    s, x = prise(t, 7, .80 / .93, .3); m = monde(vite(x, .93)); y = rejoue(m, 1., 1., .2, .014, .9, 7); y = cloche(F(y, 130, 5200), 1500, 2.); y = salle(pose(y), "gouffre", .55, sec=.75, bas=200); c = np.zeros(len(y)); r = G(t)
    for k in range(3 if len(t) > 30 else 2): a = F(E("mal:corbeau_%d" % (k % 3 + 1), r=r.uniform(.78, .95)), 300, 2600); mets(c, a, r.uniform(.2, max(.4, len(y) / SR - 4)), .05)
    return s, y + pad(salle(c, "vallee", .9, queue=False, sec=.3), len(y))[:len(y)]
def v_hel(t):
    s, x = prise(t, 4, .82, .22); m = monde(x); y = rejoue(m, .93, .985, .12, .0, .55, 8); y = cloche(cloche(y, 250, -2), 6000, 2.5); y = tube(y / np.abs(y).max(), [622, 1244, 2093, 3322], .12, .08); return s, salle(pose(y), "plaque", .15, bas=300)
def v_regard(t, id_):
    if id_ == "r01": return v_thor(t)
    if id_ == "r02": s, x = COUPE["v19"]; return s, x           # exactement la même prise que la Völva, un instant plus tard
    if id_ == "r03":
        s, x = parle(t, 0, .82); m = monde(x); g = np.array([1, 1, 1, .99, .96, .9, .84, .8, .76, .74]); y = rejoue(m, 1.10 * g, 1.035 * np.array([1, 1, 1, 1, .98, .95, .92, .9, .88, .86]), .35, .022, .85, t); c = rejoue(m, chuchote=True, formants=1.03, s=t); c *= np.sqrt((y ** 2).mean() / (c ** 2).mean()); n = len(y); u = np.linspace(0, 1, n); k = np.clip((u - .42) / .5, 0, 1)
        h = rejoue(m, 1.10 * np.array([1, 1, 1, 1.01, 1.04, 1.09, 1.13, 1.16, 1.19, 1.2]), 1.05, .4, .03, .85, 5); b = rejoue(m, .55, .82, .2, .01, .8, 6); th = rejoue(cale(monde(vite(parle(t, 6, .78 / .86)[1], .86)), m), 1., 1.); L = min(map(len, (y, c, h, b, th))); k = k[:L]; y = y[:L] * (1 - .45 * k) + .42 * c[:L] * (1 + k) + .5 * h[:L] * k + .6 * b[:L] * k ** 1.5 + .7 * th[:L] * k ** 2; y = cloche(cloche(y, 200, 2), 5200, 3); x = salle(pose(rape(y, .16, t)), "seche", .05); w = salle(pose(y), "cathedrale", .5, sec=0.); x = pad(x, len(w)); e = np.interp(np.arange(len(x)), [0, L * .5, L], [0, .1, 1]); return s, x + w * e
    ref_s, rx = prise(t, 6, .80 / .88, .3); ref = monde(vite(rx, .88)); V = [rejoue(ref, 1., 1., .1, s=1)]          # toutes les voix du jeu, calées mot à mot, se passent la phrase
    for sid, sp, h, fo, so_, pl in ((0, .82, 1.1, 1.03, .35, .85), (8, .86, .9, .92, .1, .9), (2, .8, 1., 1., .3, .9), (9, .9, .55, .72, .1, .9), (7, .8, .92, .95, .25, .9), (4, .82, .93, .985, .1, .55)): m = cale(monde(parle(t, sid, sp)[1]), ref); V.append(rejoue(m, h, fo, so_, .008, pl, sid))
    n = min(map(len, V)); V = np.array([v[:n] / np.sqrt((v[:n] ** 2).mean()) for v in V]); r = G(("reg", id_)); K = max(3, int(n / SR / .55)); tp = np.linspace(0, n, K + 1); O = [0]
    while len(O) <= K: a = int(r.integers(len(V))); O.append(a) if a != O[-1] else None
    w = np.array([gaussian_filter1d(np.interp(np.arange(0, n, 64), tp, [1. if O[k] == v else .0 for k in range(K + 1)]), 60) for v in range(len(V))]); w = np.array([np.interp(np.arange(n), np.arange(0, n, 64), a) for a in w]); w = w / w.sum(0) ** .8; y = (V * (.13 + .95 * w)).sum(0) + .30 * V[4] + .22 * rejoue(ref, chuchote=True)[:n] * 0; y = pose(y); inv = salle(y[::-1], "crypte", .5, sec=0., bas=200)[::-1]; k = len(inv) - n; av = N(.35); inv = inv[max(0, k - av):]; av = min(av, k); z = np.zeros(max(len(inv), n + av)); z[:len(inv)] += .38 * inv; z[av:av + n] += y; return ref_s, salle(z, "crypte", .2, bas=160)
FAB = {"THOR": v_thor, "VOLVA": v_volva, "HEIMDALL": v_heimdall, "MERE": v_mere, "HRUNGNIR": v_hrungnir, "ODIN": v_odin, "HEL": v_hel}; COUPE = {}
CIBLE = {"THOR": -15.5, "VOLVA": -16.5, "HEIMDALL": -15.5, "MERE": -16.5, "HRUNGNIR": -14.5, "ODIN": -18, "HEL": -16.5, "REGARD": -15.5}
def fait(id_):
    q, t = TX[id_]["qui"], TX[id_]["texte"]
    if id_ in ("v19", "r02"):      # la Völva dit deux phrases ; la seconde sera répétée telle quelle par CELUI QUI REGARDE
        a, b = TX["v19"]["texte"].split(". ", 1); s1, x1 = v_volva(a + "."); s2, x2 = v_volva(b); COUPE["v19"] = (s2, x2); s, x = (min(s1, s2), somme((x1, 0, 1.), (x2, len(x1) / SR + .12, 1.))) if id_ == "v19" else (s2, x2)
    else: s, x = v_regard(t, id_) if q == "REGARD" else FAB[q](t)
    x = x / np.abs(x).max(); g = CIBLE[q] - sonie(x) - 20 * np.log10(.86); y = ecrit(id_, x, gain=g, q=4, dossier="voix/", verbeux=False, seuil=-46, fin=.2, bas=45, grave=None); lu = lire(y); return [round(len(y) / SR, 2), round(s, 2), round(score(t, lu), 2), lu, round(sonie(y), 1)]
if __name__ == "__main__":
    BIL = MOD + "/bilan_voix.json"; B = json.load(open(BIL)) if os.path.exists(BIL) else {}
    for id_ in TX:
        if IDS and id_ not in IDS: continue
        B[id_] = fait(id_); print(id_, TX[id_]["qui"], *B[id_], flush=True); json.dump(B, open(BIL, "w"), ensure_ascii=False)
    json.dump({k: B[k][0] for k in TX if k in B}, open(RACINE + "/data/voix.json", "w"), indent=0)
