"""Partitions de THOR, jouées note à note par des instruments enregistrés (VSCO 2 CE et VCSL, CC0 ; chœur FluidR3, MIT) et un chœur d'hommes calculé.
python musiques.py [préfixes]. Thème de Thor : ré la la♭ fa mi ré. Il revient tordu quand CELUI QUI REGARDE est là."""
import sys, re, struct, json, hashlib, glob, pyworld as pw
from base import _lit
from verifier import CIBLES
from effets_3 import *
CA = ORCH + "/cache_mus/"; os.makedirs(CA, exist_ok=True); NT = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
def _midi_choeur(prog):
    """Notes tenues du chœur FluidR3 (Frank Wen, MIT), rendues une à une."""
    dos = CA + "ch%d/" % prog; os.makedirs(dos, exist_ok=True)
    for m in range(36, 66, 3):
        w = dos + "n_%d.wav" % m
        if os.path.exists(w): continue
        ev = bytes([0, 0xC0, prog, 0, 0x90, m, 96]) + bytes([0x9F, 0x00]) + bytes([0x80, m, 0]) + bytes([0x8E, 0x00, 0xFF, 0x2F, 0]); tr = bytes([0, 0xFF, 0x51, 3, 7, 0xA1, 0x20]) + ev; open(dos + "t.mid", "wb").write(b"MThd" + struct.pack(">IHHH", 6, 0, 1, 240) + b"MTrk" + struct.pack(">I", len(tr)) + tr); subprocess.run(["fluidsynth", "-ni", "-q", "-R", "0", "-C", "0", "-g", "0.9", "-r", str(SR), "-F", w, "/usr/share/sounds/sf2/FluidR3_GM.sf2", dos + "t.mid"], check=True, capture_output=True)
    return dos
class Inst:
    """Échantillonneur : hauteur réelle mesurée, note la plus proche, tenue prolongée par fondu."""
    def __init__(s, motif, a=.02, r=.18, filtre=None, coeur=(.5, .85), oct=None):
        s.a, s.r, s.filtre, s.coeur = a, r, filtre, coeur; f = sorted(glob.glob(glob.escape(ORCH) + "/" + motif)) if not motif.startswith("/") else sorted(glob.glob(motif)); c = CA + "h_" + hashlib.md5(motif.encode()).hexdigest()[:10] + ".json"
        if os.path.exists(c): s.L = json.load(open(c)); s.dec = []
        else:
            s.L = []
            et = [int(os.path.basename(p)[2:-4]) if os.path.basename(p)[:2] == "n_" else (lambda k: NT[k[0]] + 12 * int(k[1]))(re.findall(r"_([A-G]#?)(\d)", os.path.basename(p))[-1]) for p in f]; ec_ = []
            for i in range(0, len(f), max(1, len(f) // 9)):          # les octaves des étiquettes varient d'un éditeur à l'autre : on mesure
                x = _lit(f[i]); k = np.argmax(np.abs(x) > np.abs(x).max() * .2); y = signal.resample_poly(F(x[k + 4000:k + 4000 + N(1.2)], 25, 3000), 1, 5); f0, _ = pw.harvest(y.copy(), SR // 5, 28, 1200); v = f0[f0 > 0]; len(v) and ec_.append((69 + 12 * np.log2(np.median(v) / 440) - et[i]) / 12)
            s.dec = ec_; o = int(round(np.median(ec_))) if oct is None else oct; s.L = [[p, m + 12 * o] for p, m in zip(f, et)]
            json.dump(s.L, open(c, "w"))
        if not s.L: raise FileNotFoundError(motif)
    def note(s, m, d, q, pos=1., glis=None):
        e = min(abs(k - m) for _, k in s.L); C0 = [p for p, k in s.L if abs(k - m) == e]; p = C0[min(len(C0) - 1, int(pos * len(C0)))]; k = dict((a, b) for a, b in s.L)[p]; x = _lit(p); i = np.argmax(np.abs(x) > np.abs(x).max() * .06); x = x[max(0, i - 200):]; r = 2 ** ((m - k + q.normal(0, .035)) / 12); n = N(d + s.r)
        besoin = int(n * r * (1.15 if glis is None else max(glis) * 1.2)) + 200; E_ = np.sqrt(np.maximum(0, uniform_filter1d(x ** 2, N(.15)))); fin = np.nonzero(E_ > E_.max() * .35)[0][-1]; a, b = int(fin * s.coeur[0]), int(fin * s.coeur[1])
        if besoin > fin and b - a > N(.4):
            w = min(N(.35), (b - a) // 3); v = np.linspace(0, np.pi / 2, w); z = x[:b].copy(); seg = x[a:b]
            while len(z) < besoin: z = np.concatenate([z[:-w], z[-w:] * np.cos(v) + seg[:w] * np.sin(v), seg[w:]])          # la tenue reprend sous elle-même
            x = z
        y = vite(x, r if glis is None else r * np.interp(np.arange(n), np.linspace(0, n, len(glis)), glis)); y = np.pad(y, (0, max(0, n - len(y))))[:n]; en = np.minimum(1, np.arange(n) / SR / s.a) * np.minimum(1, (n - np.arange(n)) / SR / s.r) ** 1.5; w = y[:N(min(d, 1.5))]; y = y / (np.sqrt((w ** 2).mean()) + 1e-9) * .2 * en
        return s.filtre(y) if s.filtre else y
V = "VSCO-2-CE/"
def caisse(y): return cloche(cloche(cloche(F(y, 90, 5200), 420, 5, 1.6), 980, 4, 2.), 240, -3) + .10 * F(np.tanh(6 * y), 1400, 4200)
class Orch:
    def __init__(s): s.d = {}
    def __getitem__(s, k):
        if k not in s.d: s.d[k] = FABI[k]()
        return s.d[k]
FABI = {"cb": lambda: Inst(V + "Strings/Solo Contrabass/SusNV/*.wav", .18, .5), "cbt": lambda: Inst(V + "Strings/Solo Contrabass/Trem/*.wav", .05, .3), "vc": lambda: Inst(V + "Strings/Cello Section/susvib/*.wav", .22, .5), "vct": lambda: Inst(V + "Strings/Cello Section/trem/*.wav", .08, .35), "va": lambda: Inst(V + "Strings/Viola Section/susvib/*.wav", .25, .6), "vn": lambda: Inst(V + "Strings/Violin Section/susVib/*.wav", .3, .7), "vnt": lambda: Inst(V + "Strings/Violin Section/Trem/*.wav", .15, .5),
        "cor": lambda: Inst(V + "Brass/F Horn/sus/*.wav", .05, .3), "tbn": lambda: Inst(V + "Brass/Tenor Trombone/sus/*.wav", .04, .25), "tuba": lambda: Inst(V + "Brass/Tuba/sus/*.wav", .04, .3), "basson": lambda: Inst(V + "Woodwinds/Bassoon/sus/*.wav", .06, .25), "spc": lambda: Inst(V + "Strings/Cello Section/spic/*v2*.wav", .002, .12), "spb": lambda: Inst(V + "Strings/Solo Contrabass/Spic/*.wav", .002, .15),
        "harpe": lambda: Inst("VCSL/Chordophones/Composite Chordophones/Folk Harp/*.wav", .002, .8, coeur=(0, 0)), "tag": lambda: Inst(V + "Strings/Solo Violin/Arco Vib/*_f.wav", .07, .22, caisse), "tagp": lambda: Inst(V + "Strings/Solo Violin/Arco Vib/*_p.wav", .12, .3, caisse), "psal": lambda: Inst("VCSL/Chordophones/Zithers/Psaltery, Bowed and Plucked/LongBow/*.wav", .05, .5, lambda y: F(y, 120, 4500)),
        "oh": lambda: Inst(_midi_choeur(53) + "*.wav", .3, .7, lambda y: F(y, 60, 3600)), "ah": lambda: Inst(_midi_choeur(52) + "*.wav", .18, .6, lambda y: F(y, 60, 4200)), "cloche": lambda: Inst("VCSL/Idiophones/Struck Idiophones/Tubular Bells 1/*.wav", .002, 1.5, coeur=(0, 0), oct=1), "verre": lambda: Inst("VCSL/Idiophones/Friction Idiophones/Wine Glasses/Sustains/Slow/*.wav", .6, 1.2), "vib": lambda: Inst("VCSL/Idiophones/Struck Idiophones/Vibraphone/Bowed/*.wav", .4, 1.2)}
O = Orch(); PAN = {"cb": .35, "cbt": .35, "vc": .25, "vct": .25, "va": .1, "vn": -.35, "vnt": -.35, "cor": -.3, "tbn": .4, "tuba": .3, "basson": -.1, "spc": .25, "spb": .4, "harpe": -.45, "tag": -.12, "tagp": -.12, "psal": .3, "oh": 0, "ah": 0, "cloche": -.5, "verre": .5, "vib": -.5}
class Piece:
    def __init__(s, nom, bpm, temps, boucle=True, d=None): s.nom, s.b, s.loop = nom, 60 / bpm, boucle; s.d = d or temps * 60 / bpm; s.n = N(s.d); s.sec = np.zeros((2, s.n)); s.env = np.zeros((2, s.n)); s.q = G(nom); s.ct = np.zeros(s.n); s._t = False
    def _m(s, x, t, g, pan, env):
        i = int(t * SR) if s.loop else max(0, int(t * SR)); th = (np.clip(pan, -1, 1) + 1) * np.pi / 4
        for c, w in enumerate((np.cos(th), np.sin(th))):
            y = x * g * w * 1.41; j = i % s.n if s.loop else i; k = np.arange(i, i + len(y)) % s.n; s._t and np.add.at(s.ct, k[:s.n], y[:s.n] / 2)
            while len(y) and j < s.n: m = min(len(y), s.n - j); s.sec[c, j:j + m] += y[:m]; s.env[c, j:j + m] += y[:m] * env; y = y[m:] if s.loop else y[:0]; j = 0
    def j(s, inst, notes, t, d, g=.5, pan=None, env=1., pos=None, enfle=None, glis=None, flou=.012):
        """Joue une note ou un accord au temps t (en noires), pendant d noires. enfle = (début, milieu, fin) du crescendo."""
        for k, m in enumerate(np.atleast_1d(notes)):
            y = O[inst].note(m, d * s.b, s.q, min(.99, .25 + g * .8) if pos is None else pos, glis)
            if enfle: y = y * np.interp(np.arange(len(y)), np.linspace(0, len(y), len(enfle)), enfle)
            s._m(y, max(0, t * s.b + s.q.normal(0, flou)) if not s.loop else t * s.b + s.q.normal(0, flou), g * s.q.uniform(.9, 1.08), (PAN[inst] if pan is None else pan) + .12 * (k - 1) * (np.size(notes) > 1), env)
    def x(s, son, t, g=.5, pan=0., env=1.): s._m(son, t * s.b + s.q.normal(0, .006), g * s.q.uniform(.92, 1.06), pan, env)
    def ch(s, notes, t, d, g=.5, voy="o", a=1., env=1.3):
        """Chœur d'hommes : chanteurs calculés doublés par le chœur échantillonné."""
        c = CA + "v_" + hashlib.md5(f"{list(np.atleast_1d(notes))}{d*s.b:.2f}{voy}{a}".encode()).hexdigest()[:12] + ".npy"
        if os.path.exists(c): X = np.load(c)
        else: X = np.array([choeur(d * s.b + .4, np.atleast_1d(notes), (c_, voy), ((voy, "a" if voy == "o" else "o"),), a, .92, 3) for c_ in ("g", "d")]).astype("f4"); np.save(c, X)
        X = X / np.sqrt((X ** 2).mean()) * .2; s._m(X[0].astype(float), t * s.b, g * .55, -.65, env); s._m(X[1].astype(float), t * s.b, g * .55, .65, env); s.j("oh" if voy == "ou" else "ah", notes, t, d, g * .6, 0., env)
    def theme(s, inst, t, g=.5, tr=0, ec=1., **k):
        s._t = True
        for m, a, d in zip(THEME, (0, 2, 3.5, 4, 5, 6), (2.05, 1.5, .55, 1.05, 1.05, 2.)): s.j(inst, m + tr, t + a * ec, d * ec * .98, g, **k)
        s._t = False
    def tordu(s, inst, t, g=.4, tr=0, ec=1., **k):
        """Le thème mal copié : notes à côté, glissées, une de trop."""
        for m, a, d in zip([50, 57.35, 55.6, 53.3, 53.05, 51.4, 49.3], (0, 2.1, 3.3, 4.3, 5, 5.3, 6.6), (2.2, 1.4, 1.1, .8, .5, 1.5, 2.6)): s.j(inst, m + tr, t + a * ec, d * ec, g, glis=[1, 1, .985, 1.012, .955], **k)
    def lisible(s):
        """Le thème ressort-il ? Énergie du thème contre tout le reste, 250 à 2500 Hz, là où il joue (dB)."""
        c = F(s.ct, 250, 2500) ** 2; r = F(s.sec.mean(0) - s.ct, 250, 2500) ** 2; e = uniform_filter1d(c, N(.5)); m = e > e.max() * .05 if e.max() > 0 else np.zeros(s.n, bool); m.any() and print("%-20s thème / reste %+.1f dB" % (s.nom, 10 * np.log10(c[m].mean() / (r[m].mean() + 1e-12))), flush=True)
    def sort(s, wet=.34, sal="cathedrale", chaud=.12, **k):
        s.lisible(); X = salle_boucle(s.env, sal, wet, 0.) if s.loop else np.array([salle(s.env[c], sal, wet, queue=False, sec=0.) for c in (0, 1)]); X = s.sec + X; X = F(X, 28) if not s.loop else X; m = np.sqrt((X ** 2).mean()); X = np.tanh(X * chaud / m) / chaud * m if chaud else X; X = X + 0; return ecrit(s.nom, X, loop=s.loop, q=k.pop("q", 4), **{"grave": -1, "aigu": -20, "cible": CIB[s.nom], "fin": .5, "seuil": -75, **k})
# Percussions enregistrées
TAM = lambda k, r=.7: E(GEANT[k % 4], r=r); GCA = lambda k=0, r=.8: Eg(GC[k % 3], b=6, r=r, tau=.8); CAD = lambda k, r=.75: E("peau:Frame Drum/HDrumL_Hit_v3_rr%d_Sum" % (k % 2 + 1), r=r); FER = lambda k, r=.5: E(ANV[k % 3], r=r)
ROUL = lambda d, r=.9: (lambda x: x[:N(d)] * np.linspace(.02, 1, len(x[:N(d)])) ** 2.2)(E("peau:Bass Drum 2/bassdrum_roll_ff", 0, 14, r=r)); CYM = lambda n="Median", r=.8: E(CYMB % n, r=r); GNG = lambda k=0, r=.7, tau=2.5: fond(E(GONG[k], b=9, r=r), tau)
CIB = {k: v[1] for k, v in CIBLES.items()}
def bourdon(p, t, d, g=.3, m=38, qu=True):
    for k in range(int(np.ceil(d / 8))): p.j("cb", m, t + 8 * k, 8.6, g, enfle=(.6, 1, .6)); qu and p.j("cb", m + 7, t + 8 * k + .3, 8.2, g * .45, enfle=(.3, 1, .4), pan=.5)
# --- Pièces
def mus_titre():
    p = Piece("mus_titre", 60, 90); bourdon(p, 0, 80, .26); p.x(GCA(0, .6), 0, .5); p.x(GCA(0, .6), 16, .5)
    p.theme("tagp", 5, .34); p.j("tag", [50, 57], 13.5, 4, .20, enfle=(.4, 1, .2)); p.theme("tag", 18, .42); p.j("psal", 62, 21, 4, .10); p.j("harpe", 50, 18, 5, .3); p.j("harpe", 38, 24, 5, .3)
    for i, (r, c) in enumerate(((38, (50, 53, 57)), (34, (50, 53, 58)), (31, (50, 55, 58)), (33, (49, 52, 57)))): t = 28 + 4 * i; p.ch(c, t, 4.3, .26 + .03 * i, "ou", .9); p.j("vc", r + 12, t, 4.3, .34); p.j("cb", r, t, 4.3, .36); p.j("va", [m + 12 for m in c[1:]], t, 4.3, .13)
    p.x(ROUL(4), 40, .45); p.x(CYM("Median", .7), 39.5, .10)
    for i, (r, c) in enumerate(((38, (50, 53, 57, 62)), (39, (51, 55, 58, 63)), (34, (50, 53, 58, 62)), (32, (51, 56, 60, 63)), (31, (50, 55, 58, 62)), (33, (49, 52, 57, 61)), (38, (50, 53, 57, 62)))):
        t = 44 + 4 * i; g = .40 + .02 * i; p.ch(c, t, 4.2, g, "o", .25); p.j("vc", [r + 12, r + 19], t, 4.2, .34); p.j("cb", r, t, 4.2, .42); p.j("tuba", r, t, 4., .28); p.j("vn", [m + 12 for m in c[2:]], t, 4.2, .16); p.j("va", c[1:3], t, 4.2, .2)
        for a, k, v in ((0, 0, 1.), (1.5, 1, .45), (2, 0, .7), (3, 1, .5), (3.5, 2, .4)): p.x(TAM(k, .62), t + a, .42 * v, .15 * (-1) ** k)
        p.x(GCA(i, .7), t, .6)
    p.theme("cor", 44, .50); p.theme("tbn", 44, .24, 0); p.theme("cor", 56, .56); p.theme("cor", 56, .3, 12); p.theme("tag", 60 + 4, .34, 12); p.x(GNG(0, .6), 72, .30); p.x(GCA(0, .55), 72, .8); p.ch((38, 45, 50), 72, 6, .30, "ou", .3); p.j("tagp", 57, 78, 3, .28); p.j("tagp", 56, 81, 1, .28); p.j("tagp", 50, 82, 6, .30, enfle=(1, .8, 0)); p.sort(.36)
def mus_asgard():
    p = Piece("mus_asgard", 54, 72); bourdon(p, 0, 24, .28); bourdon(p, 40, 24, .26, 34, False); p.theme("tagp", 4, .26); p.j("harpe", 38, 0, 6, .30); p.j("harpe", 45, 1, 6, .2); p.j("harpe", 53, 2, 6, .18)
    for i, (r, c) in enumerate(((38, (50, 57)), (34, (50, 53)), (31, (50, 58)), (33, (52, 57)))): p.ch(c, 16 + 4 * i, 4.4, .17, "ou", 1.4); p.j("vc", r + 12, 16 + 4 * i, 4.4, .24, enfle=(.4, 1, .5)); p.j("va", c[1] + 12 - 12, 16 + 4 * i, 4.4, .12)
    p.j("cor", [50], 33, 3, .16, enfle=(.2, 1, .2), env=2.); p.j("cor", [57], 35.4, 4, .18, enfle=(.2, 1, 0), env=2.)     # cor lointain, puis silence
    p.x(GCA(0, .55), 40, .28); p.j("tagp", 53, 43, 2, .24); p.j("tagp", 52, 45, 1, .22); p.j("tagp", 50, 46, 4, .24, enfle=(1, .8, 0)); p.j("harpe", [46, 53], 48, 6, .2); p.j("harpe", 57, 50, 6, .2); p.j("vn", 74, 48, 8, .07, enfle=(0, 1, 0)); p.j("vn", 69, 54, 8, .07, enfle=(0, 1, 0)); p.j("harpe", 50, 58, 6, .22); p.j("harpe", 56, 60, 6, .2); p.x(CAD(0, .6), 62, .14); p.x(CAD(1, .6), 62.7, .09); p.sort(.42)
def mus_foret():
    p = Piece("mus_foret", 50, 64); 
    for t in (0, 16, 40): p.j("cbt", 38, t, 9, .13, enfle=(0, 1, .2, 0)); p.j("cb", 38, t + 1, 8, .18, enfle=(0, 1, 0))
    for t, n in ((3, (62, 1.4)), (6.5, (68, 2.2)), (13, (63, 1.2)), (22, (62, 1.5)), (25, (69, 1.2)), (26.4, (68, 3)), (43, (56, 3)), (47.5, (53, 4))): p.j("tagp", n[0], t, n[1], .20, glis=[1, 1.004, .996, .985], env=1.6)
    p.ch((50, 51), 16, 7, .10, "ou", 2.4, 2.); p.ch((49, 50, 56), 40, 7, .12, "ou", 2.4, 2.); p.j("vnt", [74, 75], 28, 6, .045, enfle=(0, 1, 0)); p.j("vnt", [80, 81], 50, 6, .04, enfle=(0, 1, 0)); L = [E("maln:grince_bois_%d" % k, r=.5) for k in (1, 2, 3)]
    for t in (9, 10.2, 34, 35.2, 36.4, 57): p.x(CAD(int(t), .5), t, .20, -.3, 2.); p.x(L[int(t) % 3], t + .5, .035, .5, 2.)
    p.j("psal", 50, 30, 5, .12, enfle=(0, 1, 0)); p.j("psal", 51, 32, 6, .10, enfle=(0, 1, 0)); p.x(GCA(0, .5), 24, .26); p.x(GCA(0, .5), 52, .26); p.sort(.5, "gouffre")
def mus_montagnes():
    p = Piece("mus_montagnes", 56, 72); bourdon(p, 0, 16, .3); bourdon(p, 24, 32, .28)
    for t, m, d, g in ((1, 50, 3, .3), (4, 57, 5, .34), (13, 53, 1.5, .24), (14.5, 52, 1.5, .24), (16, 50, 5, .28), (34, 45, 3, .28), (37, 52, 5, .3)): p.j("cor", m, t, d, g, enfle=(.3, 1, .4), env=2.2); p.j("cor", m - .06, t + 1.4, d, g * .16, .8, 2.4, enfle=(.2, 1, 0))      # l'écho d'une autre vallée
    for i, (r, c) in enumerate(((38, (45, 50, 57)), (36, (43, 48, 55)), (34, (41, 50, 53)), (33, (40, 45, 57)))): p.ch(c, 24 + 8 * i, 7.6, .20, "o", 2.2); p.j("vc", r + 12, 24 + 8 * i, 7.8, .26, enfle=(.3, 1, .3)); p.j("tuba", r, 24 + 8 * i, 5, .11, enfle=(.1, 1, .1)); p.x(GCA(i, .55), 24 + 8 * i, .5); p.x(TAM(i, .5), 24 + 8 * i + 4, .15)
    p.x(GCA(0, .45), 0, .5); p.x(GCA(0, .45), 62, .4); p.x(GCA(1, .45), 64, .3); p.j("tagp", 57, 58, 2, .22); p.j("tagp", 56, 60, 1, .2); p.j("tagp", 53, 61, 5, .22, enfle=(1, .8, 0)); p.j("vn", [69, 74], 44, 10, .08, enfle=(0, 1, 0)); p.sort(.46, "gouffre")
def mus_helheim():
    p = Piece("mus_helheim", 48, 64)     # une berceuse de bateau : la houle tient le tempo
    for i, (r, c) in enumerate(((38, (50, 53, 57)), (36, (48, 52, 55)), (34, (46, 53, 58)), (33, (45, 52, 57)), (38, (50, 53, 57)), (39, (51, 55, 58)), (31, (50, 55, 58)), (33, (49, 52, 57)))):
        t = 8 * i; p.j("vc", r + 12, t, 8.2, .22, enfle=(.2, 1, .2)); p.j("cb", r, t, 8.2, .24, enfle=(.2, 1, .2))
        if i % 4 != 3: p.ch(c, t, 7.4, .17, "ou", 2.6)
        for a, m in ((0, c[0]), (1.5, c[1]), (3, c[2]), (4.5, c[1])): i not in (3, 7) and p.j("harpe", m, t + a, 5, .20)
    p.j("tagp", 62, 16, 3, .22); p.j("tagp", 65, 19, 1.5, .2); p.j("tagp", 64, 20.5, 1, .2); p.j("tagp", 62, 21.5, 5, .22, enfle=(1, .8, 0)); p.theme("tagp", 40, .24, 12, 1.1); p.j("vib", 74, 28, 6, .07); p.j("vib", 69, 60, 6, .07); p.j("cloche", 50, 0, 8, .10, env=2.); p.j("cloche", 50, 32, 8, .10, env=2.); p.sort(.48)
def mus_racines():
    p = Piece("mus_racines", 40, 48)     # 72 s, presque rien : un souffle grave, trois sons, de vrais trous
    p.j("cb", 26, 0, 10, .34, enfle=(0, 1, 0)); p.j("cb", 26.4, 1, 9, .22, enfle=(0, 1, 0)); p.x(GCA(0, .4), 14, .42, 0, 2.); p.j("psal", 51, 17, 5, .10, enfle=(0, 1, 0), glis=[1, .97], env=2.5); p.j("cbt", 25, 25, 7, .14, enfle=(0, 1, 0)); p.tordu("tagp", 30, .10, 0, .9, env=2.6); p.ch((38, 39), 40, 6, .09, "ou", 2.8, 2.5); p.x(CAD(0, .4), 22, .10, .7, 2.5); p.x(CAD(1, .4), 22.35, .06, .7, 2.5); p.sort(.62, "gouffre")
def mus_vide():
    p = Piece("mus_vide", 44, 56)
    for t, m, d in ((0, (26, 38), 14), (14, (27, 39), 12), (28, (26, 38), 14), (42, (25, 37), 13)): p.j("cb", m, t, d, .22, enfle=(.1, 1, .1)); p.x(F(GNG(1, .3, 5.), None, 900), t, .34, .2, 1.6)
    for t, m in ((2, 62), (6, 68), (10, 63), (20, 74), (30, 61), (34, 68), (45, 62.5), (50, 56)): p.j("verre", m, t, 7, .10, -.6 + (t % 7) / 5, 2., enfle=(0, 1, 0))
    p.ch((38, 44, 51), 14, 10, .15, "ou", 3., 2.); p.ch((37, 38, 44), 42, 10, .15, "ou", 3., 2.); p.tordu("vib", 21, .13, 12, 1.1, env=2.); p.x(inverse(E(CHIME, b=4, r=.5), "gouffre", 4.), 36, .16, -.3); p.tordu("tagp", 28, .11, 0, 1.2, env=2.4); p.sort(.55, "gouffre")
def mus_sanctuaire():
    p = Piece("mus_sanctuaire", 52, 68)     # le temps hésite : mesures de quatre temps, puis une de cinq
    T0 = (0, 8, 17, 25, 34, 42, 51, 59); A = ((38, (57, 62, 66)), (43, (55, 62, 67)), (34, (58, 62, 65)), (33, (57, 61, 64)), (38, (57, 62, 66)), (39, (58, 63, 67)), (31, (55, 58, 62)), (38, (57, 62, 69)))
    for i, (t, (r, c)) in enumerate(zip(T0, A)): p.j("va", c[:2], t, 8.5, .14, enfle=(.2, 1, .2)); p.j("vn", c[2] + 12, t, 8.5, .08, enfle=(0, 1, .1)); p.j("cb", r, t, 8.5, .24, enfle=(.2, 1, .2)); p.j("verre", c[1] + 12, t + 1, 7, .07, enfle=(0, 1, 0)); i % 2 == 0 and p.ch([m - 12 for m in c], t, 7.6, .16, "o", 2.4)
    for t, m in ((0, 62), (3, 69), (5, 66), (8, 67), (11, 74), (17, 65), (20, 70), (25, 64), (28, 69), (30.4, 69)): p.j("harpe", m, t, 6, .17); t < 20 and p.j("cloche", m + 12 - 12, t + 34, 7, .045, env=2.)
    p.theme("cor", 34, .20, 0, 1.05, env=2.); p.tordu("tagp", 53, .13, 0, .95, env=2.2); p.sort(.5)
def tamb(p, t, motif, g=.5, r=.66):
    for a, k, v in motif: p.x((GCA(k, .8) if k < 0 else TAM(k, r)), t + a, g * v, .25 * (-1) ** k * (k >= 0))
def mus_combat():
    p = Piece("mus_combat", 108, 80); H = [38, 38, 39, 38, 34, 34, 36, 33, 38, 38, 39, 41, 34, 31, 33, 33, 38, 39, 38, 33]
    M1 = ((0, 0, 1.), (.75, 1, .5), (1.5, 0, .8), (2, 2, .55), (2.75, 1, .5), (3, 0, .9), (3.5, 1, .6), (3.75, 2, .45))
    for i, r in enumerate(H):
        t = 4 * i; vide = i in (8, 9); tamb(p, t, M1 if not vide else ((0, 0, .8), (3, 1, .4)), .55); p.x(GCA(i, .8), t, .75); vide or p.x(GCA(i, .85), t + 1.5, .4); vide or p.x(FER(i, .55), t + 3, .10, .5)
        for k in range(8 if not vide else 0): p.j("spc", r + 12 + (0, 0, 7, 0, 1 if i % 4 == 2 else 0, 0, 8, 7)[k], t + k * .5, .4, .34 if k in (0, 3, 6) else .22, flou=.005, env=.7); k % 2 == 0 and p.j("spb", r, t + k * .5, .4, .30, flou=.005, env=.7)
        p.j("cb", r, t, 4.05, .24); i >= 4 and not vide and p.j("tuba", r, t, 1.4, .30); i % 4 == 3 and p.x(ROUL(1.1, 1.1), t + 2, .30)
    for t in (16, 56): p.theme("cor", t, .46, 0, 1.); p.theme("tbn", t, .28, -12 if False else 0, 1.); p.theme("cor", t + 8, .40, 0, 1.)
    p.ch((38, 45, 50), 40, 8, .34, "o", .2, 1.); p.ch((39, 46, 51), 48, 4, .34, "o", .1, 1.); p.ch((38, 45, 53), 64, 8, .36, "o", .1, 1.); p.ch((37, 45, 52), 72, 8, .38, "o", .1, 1.); p.j("tag", [50, 57], 32, 3.9, .30); p.j("tag", [51, 58], 36, 2, .28); p.j("tag", [50, 57], 38, 2, .28); p.sort(.2, "orch", grave=0, aigu=-13)
def mus_boss_1():
    p = Piece("mus_boss_1", 92, 100)     # marche : un pas lourd, un pas traîné, le cor fêlé répond
    H = [38, 38, 34, 39, 38, 36, 34, 33, 38, 38, 32, 33, 26, 26, 38, 39, 34, 31, 33, 33, 38, 39, 38, 32, 33]
    for i, r in enumerate(H):
        t = 4 * i; ca = i in (12, 13); p.x(GCA(i, .62), t, .95); tamb(p, t, ((0, 0, 1.), (2.5, 1, .5), (3, 0, .75), (3.66, 2, .5)) if not ca else ((2, 0, .4),), .6, .56); ca or p.x(FER(i, .38), t + 2, .20, -.4); p.j("cb", r, t, 4.1, .34); ca or p.j("cbt", r + 12, t, 4., .16)
        for k in (0, 1.5, 3): ca or p.j("spc", [r + 12, r + 19], t + k, .5, .34, flou=.005)
        i >= 4 and not ca and p.j("tbn", [r + 12, r + 19], t, 1.8, .26); i >= 14 and p.j("tuba", r, t + 2.5, 1.2, .3)
    for t, k in ((8, "cor"), (24, "cor"), (56, "cor"), (72, "cor")): p.theme(k, t, .46); t > 50 and p.theme("tbn", t, .30); t > 50 and p.theme("va", t, .2, 12)
    for t, c in ((16, (38, 45, 50)), (32, (38, 44, 50)), (40, (32, 44, 51)), (48, (26, 38, 39)), (64, (34, 46, 53)), (80, (38, 45, 50, 57)), (88, (38, 44, 50, 56))): p.ch(c, t, 7.8, .34, "o" if t != 48 else "ou", .3 if t != 48 else 2., 1.2)
    p.tordu("tagp", 48, .22, 0, .9, env=2.); p.x(ROUL(2.4), 52.3, .45); p.x(GNG(2, .5), 56, .28); p.x(GNG(2, .5), 0, .22); p.sort(.27, "orch", grave=1, aigu=-14)
def mus_boss_2():
    p = Piece("mus_boss_2", 138, 154)     # sept temps qui boitent : 2 + 2 + 3
    H = [38, 38, 39, 38, 34, 34, 33, 33, 38, 38, 41, 39, 32, 32, 33, 33, 38, 39, 38, 37, 34, 33]
    for i, r in enumerate(H):
        t = 7 * i; ca = i in (10, 11)
        for a, k, v in ((0, 0, 1.), (1, 1, .4), (2, 0, .75), (3, 2, .45), (4, 0, .95), (5, 1, .5), (6, 2, .6), (6.5, 1, .4)): ca or p.x(TAM(k, .72), t + a, .52 * v, .3 * (-1) ** k)
        p.x(GCA(i, .75), t, .85); ca or p.x(GCA(i, .85), t + 4, .5); ca or p.x(FER(i, .6), t + 2, .10, .5); ca or p.x(FER(i + 1, .45), t + 4, .13, -.5)
        for k in range(14 if not ca else 0): p.j("spc", r + 12 + (0, 0, 12, 0, 0, 1, 0, 0, 7, 0, 8, 0, 7, 1)[k], t + k * .5, .42, .36 if k in (0, 4, 8) else .22, flou=.004, env=.6)
        for k in (0, 2, 4): p.j("spb", r, t + k, .8, .36, flou=.004)
        p.j("cb", r, t, 7, .24); ca or p.j("tbn", [r + 12, r + 18 + (i % 2)], t, 1.6, .28); ca or p.j("tuba", r, t + 4, 1.4, .34); i % 4 == 3 and p.x(ROUL(1.3, 1.1), t + 4, .34)
    for t in (28, 91, 126): p.theme("cor", t, .50, 0, 1.75); p.theme("tbn", t, .34, 0, 1.75)
    for t, c, d in ((0, (38, 45, 50), 13), (56, (38, 45, 53, 57), 13), (70, (29, 41, 44), 13), (84, (32, 44, 51), 7), (112, (38, 45, 50, 57), 7), (119, (39, 46, 51, 58), 7), (140, (34, 46, 53, 58), 7), (147, (33, 45, 49, 57), 7)): p.ch(c, t, d, .38, "o", .15, 1.)
    p.j("tag", [50, 51], 70, 6, .26, glis=[1, 1.01, .97]); p.j("vnt", [74, 80], 77, 6.5, .16, enfle=(.1, .5, 1)); p.j("vnt", [74, 81], 140, 13, .13); p.sort(.22, "orch", grave=0, aigu=-12)
def mus_final():
    """Trois mouvements : sa copie du thème, la lutte, puis le vrai thème qui la recouvre."""
    p = Piece("mus_final", 84, 126); bourdon(p, 0, 24, .34, 26); p.tordu("tag", 2, .30, 0, 1.15, env=1.6); p.tordu("vib", 3, .12, 12, 1.15, env=2.); p.ch((38, 39, 44), 4, 9, .26, "ou", 2.4); p.tordu("cor", 13, .30, 0, 1.05, env=1.5); p.x(GCA(0, .45), 0, .9); p.x(GCA(0, .45), 12, .8); p.x(ROUL(4.), 18.4, .6); p.x(inverse(E(CHIME, b=4, r=.5), "gouffre", 3.), 19.6, .3)
    H = [38, 39, 38, 32, 34, 33, 38, 39, 41, 40, 34, 33]
    for i, r in enumerate(H):
        t = 24 + 4 * i; g = .8 + .03 * i; p.x(GCA(i, .68), t, .9); tamb(p, t, ((0, 0, 1.), (.75, 1, .5), (1.5, 2, .7), (2.25, 1, .5), (3, 0, .9), (3.5, 2, .6)), .55 * g, .6); p.x(FER(i, .42), t + 2, .16, -.4)
        for k in range(8): p.j("spc", [r + 12 + (0, 7, 0, 8, 0, 7, 0, 6)[k]], t + .5 * k, .45, .36 if k % 3 == 0 else .25, flou=.005, env=.7)
        p.j("cb", r, t, 4.1, .34); p.j("tuba", r, t, 1.6, .34); p.j("tbn", [r + 12, r + 19], t + 1.5, 1.4, .28); i % 2 == 0 and p.ch((r, r + 7, r + 12), t, 7.6, .34, "o", .2, 1.1)
    for t in (32, 56): p.tordu("tbn", t, .30); p.theme("cor", t + 4, .50)
    p.x(GNG(1, .4), 48, .3); p.x(ROUL(2.8), 70, .7); p.x(CYM("Median", .8), 69, .14)
    for i, (r, c) in enumerate(((38, (50, 57, 62)), (34, (50, 58, 62)), (31, (50, 55, 62)), (33, (49, 57, 61)), (38, (50, 57, 65)), (39, (51, 58, 63)), (34, (50, 58, 65)), (31, (50, 55, 58, 62)), (33, (45, 52, 57, 61)))):
        t = 74 + 4 * i; p.x(GCA(i, .6), t, 1.); tamb(p, t, ((0, 0, 1.), (1.5, 1, .55), (2, 0, .8), (3, 2, .6), (3.5, 1, .5)), .62, .56); p.ch([m - 12 if k == 0 else m for k, m in enumerate(c)], t, 4.2, .46, "o", .12, 1.2); p.j("cb", r, t, 4.2, .4); p.j("tuba", [r], t, 4., .36); p.j("vc", [r + 12, r + 19], t, 4.2, .32); p.j("vn", [m + 12 for m in c[1:]], t, 4.2, .22); p.j("va", c[1:], t, 4.2, .2)
    for t, tr in ((74, 0), (82, 0), (90, 12)): p.theme("cor", t, .62, tr if tr < 12 else 0); p.theme("tbn", t, .40); p.theme("tag", t, .26, 12); t > 80 and p.theme("vn", t, .24, 24)
    p.theme("cor", 98, .60); p.x(GCA(0, .45), 110, 1.); p.x(GNG(0, .5), 110, .34); p.ch((26, 38, 45, 50), 110, 9, .36, "ou", .4); p.j("cb", 26, 110, 12, .34, enfle=(1, .7, .3)); p.tordu("tagp", 116, .16, 0, .9, env=2.4); p.sort(.3, "cathedrale", grave=0, aigu=-14)
def mus_fin():
    p = Piece("mus_fin", 52, 52, False, 62.); 
    for i, (r, c) in enumerate(((38, (50, 57)), (34, (50, 58)), (41, (53, 57)), (36, (52, 55)), (31, (50, 58)), (33, (52, 57)), (38, (50, 54, 57)))): t = 2 + 6 * i; p.j("vc", r + 12, t, 6.3, .22, enfle=(.3, 1, .4)); p.j("cb", r, t, 6.3, .20, enfle=(.3, 1, .4)); p.j("harpe", c, t, 6, .2); p.j("harpe", c[-1] + 12, t + 3, 5, .15); i > 1 and p.ch(c, t, 6., .13 + .02 * i, "ou", 2.); i > 2 and p.j("va", c[-1], t, 6.2, .13, enfle=(.2, 1, .4))
    p.theme("tagp", 3, .34, 0, 1.1); p.theme("tag", 20, .36, 12, 1.1); p.j("cor", 50, 32, 2, .22); p.j("cor", 57, 34, 3.5, .26); p.j("cor", 54, 38, 6, .22, enfle=(.8, 1, 0)); p.j("tagp", 62, 40, 1.8, .26); p.j("tagp", 66, 42, 6, .28, enfle=(.8, 1, .1)); p.j("cloche", 50, 38, 9, .06, env=2.); p.x(GCA(0, .5), 38, .4); p.sort(.4)
def mus_mort():
    p = Piece("mus_mort", 60, 8, False, 8.); p.x(GCA(0, .5), 0, 1.); p.x(GNG(0, .45, 1.6), 0, .3); p.ch((38, 41, 44), .1, 4.4, .36, "ou", .5); p.j("cb", 26, 0, 5.5, .5, enfle=(1, .7, 0)); p.j("tag", 53, .6, 1.2, .34); p.j("tag", 52, 1.8, .9, .32); p.j("tag", 50, 2.7, 3.2, .34, enfle=(1, .7, 0), glis=[1, 1, .985, .94]); p.sort(.34, fin=1.6)
NOMSM = "mus_titre mus_asgard mus_foret mus_montagnes mus_helheim mus_racines mus_vide mus_sanctuaire mus_combat mus_boss_1 mus_boss_2 mus_final mus_fin mus_mort".split()
if __name__ == "__main__": lance({k: globals()[k] for k in NOMSM}, sys.argv[1:])
