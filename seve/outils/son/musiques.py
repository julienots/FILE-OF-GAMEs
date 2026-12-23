"""Musiques de Sève : partitions, interprétation (FluidR3 par fluidsynth), mixage circulaire (la boucle est exacte par construction).
Usage : musiques.py [menu combat_a combat_b nuit boss final victoire defaite egalite]"""
import os, sys, re, numpy as np, mido, base, soundfile as sf, pyloudnorm as pn
from base import *
SORTIE = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../son/mus")); os.makedirs(SORTIE, exist_ok=True)
# ---------- Le thème ----------
TH_A = "A4/.5 D5/.5 E5/.5 F#5/1 A5/1 F#5/.5 E5/1.5 D5/.5 B4/2 A4/.5 D5/.5 E5/.5 F#5/1 A5/1 B5/.5 A5/1.5 F#5/.5 E5/2 D5/.5 F#5/.5 A5/.5 D6/1 C#6/1 A5/.5 B5/1.5 A5/.5 G5/1 F#5/1 E5/.5 F#5/.5 G5/.5 B5/1 A5/1 F#5/.5 D5/3 r/1"
TH_B = "F#5/1 B5/1 A5/.5 F#5/.5 D5/1 C#5/1.5 E5/.5 A4/2 B4/1 D5/1 G5/.5 F#5/.5 D5/1 F#5/3 r/1 G5/1 B5/1 A5/.5 G5/.5 E5/1 F#5/1.5 D5/.5 B4/2 G5/.5 A5/.5 B5/1 D6/1 B5/1 C#6/1 B5/.5 A5/.5 E5/2"
H_A = "D G D/F# A Bm G Em7:2 A7:2 D"; H_B = "Bm F#m G D Em Bm G A"
NOTE = dict(C=0, D=2, E=4, F=5, G=7, A=9, B=11)
def h(s): m = re.match(r"([A-G])([#b]?)(-?\d)$", s); return NOTE[m[1]] + {"#": 1, "b": -1, "": 0}[m[2]] + 12 * (int(m[3]) + 1)
def mel(s, t0=0.0, tr=0, v=90, leg=.96):
    """Mélodie écrite -> notes (temps, hauteur, durée, vélocité), avec accents de phrase."""
    o = []; t = t0
    for w in s.split():
        n, d = w.split("/"); d = float(d)
        if n != "r": p = h(n); o.append([t, p + tr, d * leg, v + (6 if (t - t0) % 4 < .01 else 0) + (p - 76) * .7 + (3 if d >= 1 else -3)])
        t += d
    return o
MAJ = [0, 2, 4, 5, 7, 9, 11]; MIN = [0, 2, 3, 5, 7, 8, 10]; DOR = [0, 2, 3, 5, 7, 9, 10]
def mode(s, tonique, gam, sensible=None):
    """Transpose un texte en ré majeur vers une autre tonique et un autre mode, degré par degré. sensible : temps à partir duquel la 7e est haussée."""
    o = []; t = 0.0
    for w in s.split():
        n, d = w.split("/")
        if n != "r": k = h(n) - 62; q, c = divmod(k, 12); g_ = MAJ.index(c); p = 62 + tonique + 12 * q + gam[g_] + (1 if sensible is not None and t >= sensible and g_ == 6 and gam[6] == 10 else 0); n = "C C# D D# E F F# G G# A A# B".split()[p % 12] + str(p // 12 - 1)
        o.append(f"{n}/{d}"); t += float(d)
    return " ".join(o)
TYPES = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m6": (0, 3, 7, 9), "m7": (0, 3, 7, 10), "maj7": (0, 4, 7, 11), "sus": (0, 5, 7), "add9": (0, 4, 7, 14), "dim": (0, 3, 6), "5": (0, 7)}
def grille(s):
    """« D G/B Em7:2 A7:2 » -> [(début, durée, basse, sons)]"""
    o = []; t = 0
    for w in s.split():
        w, _, d = w.partition(":"); d = float(d or 4); w, _, b = w.partition("/"); m = re.match(r"([A-G][#b]?)(.*)", w); f = h(m[1] + "0") % 12; o.append((t, d, h((b or m[1]) + "0") % 12, [(f + i) % 12 for i in TYPES[m[2]]])); t += d
    return o
def pose_acc(sons, centre): return sorted(min(range(centre - 6, centre + 6), key=lambda p: (p % 12 != s, abs(p - centre))) for s in sons)
class Morceau:
    def __init__(s, nom, bpm, mesures, boucle=True, swing=0.0, queue=0.0): s.nom = nom; s.bpm = bpm; s.mes = mesures; s.boucle = boucle; s.swing = swing; s.pistes = {}; s.tens = set(); base.graine(nom); s.L = int(round(mesures * 4 * 60 / bpm * SR)) + int(queue * SR)
    def piste(s, nom, prog=0, niv=-20, pan=0.0, rev=.2, bas=60, haut=14000, bat=False, tension=False, hum=.007, vib=0, oct2=0): s.pistes[nom] = dict(prog=prog, niv=niv, pan=pan, rev=rev, bas=bas, haut=haut, bat=bat, hum=hum, notes=[]); s.tens |= {nom} if tension else set(); return s.pistes[nom]["notes"]
    def drum(s, nom, mesure, n, motif, son, v=1.0, trou=0.0):
        """Rythme en doubles croches : chiffres 1-9 = intensité, « . » = silence."""
        N = s.pistes[nom]["notes"]; k = len(motif)
        for m in range(n):
            for i, c in enumerate(motif):
                if c != "." and base.RNG.random() >= trou: N.append([(mesure + m) * 4 + i * 4 / k if k <= 16 else mesure * 4 + m * k / 4 + i / 4, son, .2, int(c) * 13 * v])
    def arp(s, nom, mesure, gr, motif, centre, v=80, d=.3, pas=.25):
        """Motif d'indices sur les notes de l'accord ; chiffre >= taille = octave au-dessus."""
        N = s.pistes[nom]["notes"]; j = 0
        for t, du, b, sons in gr:
            a = pose_acc(sons, centre)
            for i in range(int(round(du / pas))):
                c = motif[int(round(t / pas) + i) % len(motif)]
                if c != ".": q, r = divmod(int(c), len(a)); N.append([mesure * 4 + t + i * pas, a[r] + 12 * q, d, v + (8 if i % 4 == 0 else 0)])
    def nappe(s, nom, mesure, gr, centre, v=70, leg=1.02):
        for t, du, b, sons in gr:
            for p in pose_acc(sons, centre): s.pistes[nom]["notes"].append([mesure * 4 + t, p, du * leg, v])
    def basse(s, nom, mesure, gr, motif, oct=36, v=95, pas=.5):
        """Motif : (position en temps, degré R/5/8/a (approche), durée)."""
        for i, (t, du, b, sons) in enumerate(gr):
            f = oct + (b - oct) % 12; f = f - 12 if f > oct + 8 else f; nx = gr[(i + 1) % len(gr)][2]; q = 7 if (b + 7) % 12 in sons else 6
            for pos, deg, d in motif:
                if pos < du: s.pistes[nom]["notes"].append([mesure * 4 + t + pos, {"R": f, "5": f + q - (12 if f + q > oct + 14 else 0), "8": f + 12, "a": f + (((nx - 1) - f) % 12) - (12 if ((nx - 1) - f) % 12 > 7 else 0)}[deg], d, v + (6 if pos == 0 else 0)])
    def _rend(s, k):
        p = s.pistes[k]
        if not p["notes"]: return None
        m = mido.MidiFile(ticks_per_beat=960); tr = mido.MidiTrack(); m.tracks.append(tr); ch = 9 if p["bat"] else 0; tr.append(mido.MetaMessage("set_tempo", tempo=int(round(6e7 / s.bpm)))); tr.append(mido.Message("program_change", channel=ch, program=p["prog"])); ev = []; decal = 480
        for t, n, d, v in p["notes"]:
            if s.swing and abs((t * 4) % 2 - 1) < .01: t += s.swing / 4
            t += base.RNG.normal(0, p["hum"]) * s.bpm / 60 * .8; v = int(np.clip(v + base.RNG.normal(0, 4.5), 12, 127)); a = int(max(0, t * 960 + decal)); b = a + max(30, int(d * 960)); ev += [(a, 1, int(n), v), (b, 0, int(n), 0)]
        ev.sort(); c = 0
        for t, on, n, v in ev: tr.append(mido.Message("note_on", channel=ch, note=n, velocity=v, time=t - c)); c = t
        tr.append(mido.MetaMessage("end_of_track", time=960 * 6)); f = f"{CACHE}/m{os.getpid()}_{k}.mid"; m.save(f); x = fluid(f, .4); x = x[int(decal / 960 * 60 / s.bpm * SR):]; y = np.zeros((s.L, 2)); 
        if s.boucle:
            for i in range(0, len(x), s.L): q = x[i:i + s.L]; y[:len(q)] += q
        else: q = x[:s.L]; y[:len(q)] = q
        return y
    def mixe(s, lufs=-16):
        fr = np.fft.rfftfreq(s.L, 1 / SR); rng = np.random.default_rng(11); n = int(2.6 * SR); t = np.arange(n) / SR; ri = rng.standard_normal((n, 2)) * (np.exp(-6.9 * t / 1.7) * (1 - np.exp(-t / .012)))[:, None]; pad = np.zeros((max(s.L, n), 2)); pad[int(.018 * SR):n] = ri[:n - int(.018 * SR)]; pad = pad[:s.L]
        RI = np.fft.rfft(pad, axis=0) / np.sqrt((pad ** 2).sum(0)); RI *= (1 / np.sqrt(1 + (260 / np.maximum(fr, 1)) ** 4) / np.sqrt(1 + (fr / 5200) ** 2))[:, None]; met = pn.Meter(SR); bus = {0: np.zeros((s.L, 2)), 1: np.zeros((s.L, 2))}; env_ = {0: np.zeros((s.L, 2)), 1: np.zeros((s.L, 2))}
        for k, p in s.pistes.items():
            y = s._rend(k)
            if y is None: continue
            Y = np.fft.rfft(y, axis=0) * (1 / np.sqrt(1 + (p["bas"] / np.maximum(fr, 1)) ** 4) / np.sqrt(1 + (fr / p["haut"]) ** 4))[:, None]; y = np.fft.irfft(Y, s.L, axis=0); g = 10 ** ((p["niv"] - met.integrated_loudness(y)) / 20); a = (p["pan"] + 1) * np.pi / 4; mono = y.mean(1); y = .45 * y + .55 * np.stack([mono, mono], -1); y = y * np.array([np.cos(a), np.sin(a)]) * np.sqrt(2) * g; b = int(k in s.tens); bus[b] += y; env_[b] += y * p["rev"]
        out = []
        for b in (0, 1):
            if not np.abs(bus[b]).any(): out.append(None); continue
            y = bus[b] + np.fft.irfft(np.fft.rfft(env_[b], axis=0) * RI, s.L, axis=0) * 1.5
            sh = 1 + .32 / (1 + (3500 / np.maximum(fr, 1)) ** 2) - (.42 if b else .3) / (1 + (fr / 115) ** 2) - .2 * np.exp(-(np.log2(np.maximum(fr, 1) / 320) / .9) ** 2); y = np.fft.irfft(np.fft.rfft(y, axis=0) * (sh / np.sqrt(1 + (38 / np.maximum(fr, 1)) ** 6))[:, None], s.L, axis=0); out.append(y)
        cible = 10 ** ((lufs - met.integrated_loudness(out[0])) / 20); out = [None if y is None else y * cible for y in out]; res = []
        for y in out:
            if y is None: res.append(None); continue
            y = compresse(y, s.boucle); res.append(y)
        c = 10 ** ((lufs - met.integrated_loudness(res[0])) / 20); res = [None if y is None else plafond(y * c * (1, .72)[i]) for i, y in enumerate(res)]
        for y, suf in zip(res, ("", "_tension")):
            if y is None: continue
            p = f"{SORTIE}/{s.nom}{suf}"; sf.write(p + ".wav", y, SR, "FLOAT"); subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", p + ".wav", "-c:a", "libvorbis", "-q:a", "2" if suf else "3", p + ".ogg"], check=True); os.replace(p + ".wav", f"{CACHE}/{s.nom}{suf}.ref.wav"); print(f"{s.nom}{suf}: {len(y) / SR:.1f}s {met.integrated_loudness(y):.1f} LUFS crête {20 * np.log10(np.abs(y).max()):.1f}", flush=True)
def compresse(y, boucle, seuil=-17, taux=2.2, att=.012, rel=.16):
    """Compression douce du bus ; l'enveloppe est calculée sur deux tours pour rester périodique."""
    m = np.abs(y).max(1); m = np.concatenate([m, m]) if boucle else m; pas = 32; q = m[:len(m) // pas * pas].reshape(-1, pas).max(1); e = np.empty(len(q)); v = 0.0; ka = np.exp(-pas / SR / att); kr = np.exp(-pas / SR / rel)
    for i, x in enumerate(q): v = x + (v - x) * (ka if x > v else kr); e[i] = v
    g = np.minimum(0, (seuil - 20 * np.log10(np.maximum(e, 1e-6))) * (1 - 1 / taux)); g = np.interp(np.arange(len(m)), np.arange(len(g)) * pas, g); g = g[-len(y):]; return y * (10 ** (g / 20))[:, None]
def plafond(y, c=10 ** (-1.8 / 20)): s = .62 * c; a = np.abs(y); return np.where(a > s, np.sign(y) * (s + (c - s) * np.tanh((a - s) / (c - s))), y)
def decale(s, n): return [(t + n * 4, d, b, x) for t, d, b, x in s]
# ---------- Morceaux ----------
def menu():
    s = Morceau("menu", 90, 32, swing=.22); A = grille(H_A); A2 = grille("Dmaj7 Gadd9 D/F# Asus:2 A:2 Bm7 Gadd9 Em7:2 A7:2 D"); B = grille("Bm7 F#m7 Gadd9 D Em7 Bm7 Gadd9 A7")
    k = s.piste("kalimba", 108, -19, -.15, .35, 150); g = s.piste("guitare", 24, -23, .35, .2, 110); p = s.piste("pizz", 45, -25, -.4, .35, 120); fl = s.piste("flute", 73, -20, .1, .5, 250, hum=.012); cl = s.piste("clarinette", 71, -22.5, -.3, .45, 160, hum=.012); c = s.piste("cordes", 49, -27, 0, .5, 180, 7000); b = s.piste("basse", 32, -21.5, 0, .08, 45, 5000); ha = s.piste("harpe", 46, -25, .45, .5, 150); gl = s.piste("glock", 9, -31, .25, .6, 500)
    s.piste("mains", bat=True, niv=-26, pan=.2, rev=.2, bas=140); s.piste("grains", bat=True, niv=-32, pan=-.3, rev=.15, bas=1500)
    for m, gr in ((0, A), (8, A2), (16, B), (24, A2)): s.arp("guitare", m, gr, "0.2.13.2.2.132.1" if m != 16 else "0.1.2.3.2.1.3.2.", 59, 74, .7); s.basse("basse", m, gr, [(0, "R", 1.2), (1.5, "5", .4), (2, "R", .9), (3.5, "a", .4)] if m else [(0, "R", 1.8), (2.5, "5", .5), (3, "R", .8)])
    k += mel(TH_A, 0, 0, 92); k += [[24 * 4 + t, n, d, v - 8] for t, n, d, v in mel(TH_A)]; k += [[17 * 4 + 4 * i + x, n, .3, 70] for i in range(6) for x, n in ((2.5, 78), (3, 81), (3.5, 86))]
    fl += mel(TH_A, 32, 0, 84); fl += mel(TH_A, 96, 0, 90); cl += mel(TH_B, 64, 0, 88)
    cl += mel("F#4/3 E4/1 D4/4 F#4/3 A4/1 E4/4 D4/3 F#4/1 B4/2 D4/2 G4/2 E4/2 F#4/4", 32, 0, 72); cl += mel("F#4/2 A4/2 B4/3 A4/1 F#4/2 D5/2 E5/2 C#5/2 B4/2 F#5/2 D5/2 B4/2 G4/2 C#5/2 A4/4", 96, 0, 76); fl += mel("r/3 D6/.5 C#6/.5 A5/3 r/1 r/3 B5/.5 A5/.5 A5/3 r/1 r/2 G5/.5 A5/.5 B5/1 B5/3 r/1 B5/2 D6/2 E6/2 C#6/2", 64, 0, 70)
    s.nappe("cordes", 8, A2, 64, 58); s.nappe("cordes", 16, B, 62, 64); s.nappe("cordes", 24, A2, 66, 72); s.arp("harpe", 16, B, "01234543", 62, 66, .8, .5); s.arp("harpe", 24, A2, "0.2.3.5.", 62, 62, .8, .5); gl += [[96 + t, n + 12, d, 58] for t, n, d, v in mel(TH_A) if d >= 1]
    for m, gr in ((8, A2), (24, A2)): s.arp("pizz", m, gr, "..1...2...1..2..", 62, 74, .2)
    s.drum("grains", 4, 28, "4.2.6.2.4.2.6.23", 70); s.drum("mains", 8, 24, "7..3..5.6.3...5.", 64, .8); s.drum("mains", 8, 24, "..4..3....5..4.3", 63, .75, .1); s.drum("mains", 8, 8, "....5.......5...", 37, .55); s.drum("mains", 16, 16, "....6.......6..2", 37, .6); s.drum("mains", 0, 32, "7.......4.......", 36, .45); s.drum("grains", 16, 1, "7...............", 81, .7); s.drum("grains", 24, 1, "7...............", 81, .7)
    for m in (15, 23, 31): s.drum("mains", m, 1, "........4.5.6677", 63, .8)
    return s
def combat_a():
    s = Morceau("combat_a", 124, 40, swing=.12); A = grille(H_A); B = grille(H_B); C = grille("D C G D D C G A"); D = grille("Bm G Em A Bm G Em7:2 F#7:2 A7")
    m_ = s.piste("marimba", 12, -20.5, -.3, .22, 120); b = s.piste("basse", 33, -19.5, 0, .04, 45, 4500); gt = s.piste("banjo", 105, -26.5, .5, .18, 220); g2 = s.piste("nylon", 24, -26, .3, .15, 200); cl = s.piste("clarinette", 71, -20, -.05, .3, 180, hum=.008); oc = s.piste("ocarina", 79, -21.5, .15, .35, 300, hum=.008); tp = s.piste("cuivres", 61, -22, -.2, .3, 180, hum=.006); ac = s.piste("steel", 114, -24.5, .35, .3, 250); pz = s.piste("pizz", 45, -25.5, -.5, .3, 180); st = s.piste("cordes", 48, -26, .1, .4, 220)
    s.piste("kit", bat=True, niv=-20, pan=0, rev=.1, bas=42); s.piste("mains", bat=True, niv=-22.5, pan=.3, rev=.18, bas=150); s.piste("grains", bat=True, niv=-28, pan=-.4, rev=.12, bas=2000)
    for m, gr in ((0, A), (8, B), (16, C), (24, A), (32, D)):
        s.basse("basse", m, gr, [(0, "R", .6), (.75, "R", .2), (1.5, "8", .35), (2.25, "5", .2), (2.5, "R", .4), (3.25, "5", .2), (3.5, "a", .4)] if m != 8 else [(0, "R", .9), (1.5, "R", .4), (2, "5", .4), (2.5, "8", .4), (3.5, "a", .4)], 36, 100)
        s.arp("marimba", m, gr, {16: "0.1.23.10.1.2342"}.get(m, "0.12.01.20.1.21."), 62, 88 if m != 8 else 76, .2); s.arp("nylon", m, gr, "..3.....3.....3.", 64, 78, .15); s.arp("nylon", m, gr, "..2.....2.....2.", 64, 76, .15); s.arp("nylon", m, gr, "..1.....1.....1.", 64, 74, .15)
    s.arp("banjo", 16, C, "0121301213012103", 66, 74, .2); s.arp("banjo", 24, A, "01.2.1.301.2.1.2", 66, 72, .2)
    cl += mel(TH_A, 0, 0, 96, .85); oc += mel(TH_B, 32, 0, 94, .9); cl += mel("D4/1.5 F#4/.5 B4/2 C#4/1.5 E4/.5 A4/2 B3/1.5 D4/.5 G4/2 F#4/3 r/1 G4/1.5 B4/.5 E4/2 D4/1.5 F#4/.5 B4/2 B4/2 G4/2 E4/2 C#4/2", 32, 12, 74)
    riff = "D5/.75 F#5/.75 A5/.5 r/.5 F#5/.5 A5/1 C5/.75 E5/.75 G5/.5 r/.5 E5/.5 G5/1 B4/.75 D5/.75 G5/.5 r/.5 A5/.5 B5/1 A5/2.5 F#5/.5 A5/.5 B5/.5 D6/.75 A5/.75 F#5/.5 r/.5 A5/.5 F#5/1 E5/.75 G5/.75 C6/.5 r/.5 B5/.5 G5/1 B5/.75 G5/.75 D5/.5 r/.5 G5/.5 B5/1 C#6/1.5 A5/.5 E5/2"
    ac += mel(riff, 64, 0, 98, .8); tp += mel(TH_A, 96, 0, 96, .82); tp += mel(TH_A, 96, -12, 90, .82); oc += mel(TH_A, 96, 12, 78, .9); tp += [[t, n, .3, 104] for q in range(8) for t0, _, _, so in [(C[q])] for n in pose_acc(so, 66) for t in (64 + t0 + 3.5,)]
    up = "B4/1 D5/1 F#5/1.5 E5/.5 D5/2 B4/2 G4/1 B4/1 E5/1.5 D5/.5 C#5/2 E5/2 F#5/1 A5/1 D6/1.5 C#6/.5 B5/2 G5/2 G5/1 B5/1 A#5/2 A5/1 B5/1 C#6/2"; cl += mel(up, 128, 0, 92, .9); oc += mel(up, 128, 12 - 12, 80, .9)
    s.nappe("cordes", 8, B, 66, 70); s.nappe("cordes", 24, A, 66, 76); s.nappe("cordes", 32, D, 66, 84); s.arp("pizz", 32, D, "0.1.2.1.", 66, 84, .2, .25); s.arp("pizz", 0, A, "....2.....2.1...", 66, 76, .2)
    s.drum("kit", 0, 40, "9..4..8...7.....", 36, .85); s.drum("kit", 0, 40, "....8..2....8...", 39, .55); s.drum("kit", 0, 40, "....7....2..7..2", 38, .5); s.drum("kit", 24, 16, "....8.......8...", 38, .75); s.drum("grains", 0, 40, "5353635353536354", 70); s.drum("grains", 8, 8, "..6...6...6...6.", 46, .5); s.drum("grains", 24, 16, "5.6.5.6.5.6.5.6.", 54, .5)
    s.drum("mains", 0, 40, "7.3.6.355.3.68.3", 63, .72, .06); s.drum("mains", 0, 40, "..4..5..3..5..76", 64, .8); s.drum("mains", 0, 16, "7..7..7...7.7...", 75, .55); s.drum("mains", 16, 8, "6..6..6.6..6..6.", 67, .5); s.drum("mains", 16, 8, "..5...5...5..5..", 68, .5); s.drum("mains", 24, 8, "7..7..7...7.7...", 75, .55)
    for m in (7, 15, 23, 31, 39): s.drum("mains", m, 1, "........67.78899", 65, .8); s.drum("kit", m, 1, "............6789", 47, .8)
    for m in (0, 16, 24): s.drum("kit", m, 1, "7...............", 49, .7)
    s.piste("t_taiko", 116, -19, 0, .22, 50, 9000, tension=True); s.piste("t_kit", bat=True, niv=-21, pan=.15, rev=.18, bas=120, tension=True); s.piste("t_haut", bat=True, niv=-27, pan=-.25, rev=.15, bas=2500, tension=True)
    s.drum("t_taiko", 0, 40, "9..7..8.9..7.788", 45, .95); s.drum("t_taiko", 0, 40, "....8..5....8...", 57, .8); s.drum("t_kit", 0, 40, "3343534334335445", 38, .62); s.drum("t_kit", 0, 40, "8.....7...8..7..", 41, .8); s.drum("t_kit", 0, 40, "..6..6..6.6..6.6", 60, .7); s.drum("t_haut", 0, 40, "7465746574657465", 54, .65); s.drum("t_haut", 0, 40, "....6.......6.6.", 46, .5)
    for m in range(3, 40, 4): s.drum("t_kit", m, 1, "........6.7.8899", 48, .85)
    return s
def combat_b():
    s = Morceau("combat_b", 132, 40); TA = mode(TH_A, -3, DOR); TB = mode(TH_B, -3, MIN, 28); A = grille("Bm E Bm/D F#m G E C#m7:2 F#7:2 Bm"); B = grille("G D Em Bm C#dim G Em F#7"); C = grille("Bm A E Bm Bm A G F#7"); A = grille("Bm E Bm/D F#m Bm E A:2 F#7:2 Bm")
    d = s.piste("dulcimer", 15, -21, -.35, .25, 180); k = s.piste("koto", 107, -23, .4, .25, 180); b = s.piste("basse", 32, -19.5, 0, .05, 45, 5000); fp = s.piste("flute_pan", 75, -20.5, .1, .38, 250, hum=.01); ob = s.piste("hautbois", 68, -21.5, -.15, .35, 220, hum=.009); bs = s.piste("basson", 70, -23, .2, .2, 90, hum=.006); vi = s.piste("violons", 48, -23.5, -.1, .35, 220, hum=.006); xy = s.piste("xylo", 13, -26, .3, .3, 400)
    s.piste("kit", bat=True, niv=-20.5, pan=0, rev=.1, bas=42); s.piste("mains", bat=True, niv=-21.5, pan=-.25, rev=.18, bas=150); s.piste("grains", bat=True, niv=-28, pan=.4, rev=.12, bas=2000)
    for m, gr in ((0, C), (8, A), (16, B), (24, C), (32, A)):
        s.basse("basse", m, gr, [(0, "R", .5), (1, "R", .3), (1.5, "8", .4), (2.5, "5", .4), (3, "R", .4), (3.5, "a", .4)], 35, 102); s.arp("dulcimer", m, gr, {0: "0.12.3.21.02.3.1", 24: "0.12.3.21.02.3.1", 16: "0...2...1...3..."}.get(m, "0.2.1.2.0.2.1.3."), 62, 84, .3); s.arp("koto", m, gr, "...2..3....2..1." if m != 16 else "0123321001233210", 66, 80, .3)
    call = "B4/.5 D5/.5 E5/.5 F#5/1 E5/.5 D5/.5 B4/.5 C#5/.5 E5/.5 A4/1 r/2 B4/.5 E5/.5 F#5/.5 G#5/1 F#5/.5 E5/.5 C#5/.5 D5/1 B4/1 r/2"; rep = "F#5/.5 B5/.5 A5/.5 F#5/1 E5/.5 D5/.5 E5/.5 E5/.5 C#5/.5 A4/1 r/2 G4/.5 B4/.5 D5/.5 G5/1 F#5/.5 E5/.5 D5/.5 C#5/1 A#4/1 F#4/2"
    ob += mel(call, 0, 0, 94, .85); fp += mel(rep, 16, 0, 94, .85); fp += mel(TA, 32, 0, 98, .92); vi += mel(TB, 64, 0, 96, .95); vi += mel(TB, 64, 12, 78, .95); ob += mel(TB, 64, 0, 80, .95); vi += mel(call, 96, 0, 98, .8); ob += mel(call, 96, 12, 80, .8); vi += mel(rep, 112, 0, 98, .8); fp += mel(rep, 112, 12, 80, .85); vi += mel(TA, 128, 0, 96, .9); fp += mel(TA, 128, 12, 84, .9)
    s.basse("basson", 8, A, [(0, "R", .4), (1.5, "5", .3), (2, "8", .3), (3, "5", .3)], 47, 82); s.basse("basson", 24, C, [(0, "R", .3), (.75, "R", .2), (1.5, "8", .3), (2.5, "5", .3), (3.25, "8", .2)], 47, 84); xy += [[128 + t, n + 12, .2, 74] for t, n, _, _ in mel(TA)]
    s.drum("kit", 0, 40, "9.....7.8..5....", 36, .85); s.drum("kit", 0, 16, "....7.......7..3", 39, .6); s.drum("kit", 16, 8, "........8.......", 38, .75); s.drum("kit", 24, 16, "....8..2....8.3.", 38, .7); s.drum("kit", 24, 16, "....7.......7...", 39, .6); s.drum("grains", 0, 40, "6.36.36.6.36.363", 69); s.drum("grains", 24, 16, "3.6.3.6.3.6.3.6.", 54, .55)
    s.drum("mains", 0, 40, "8..5.38.5.8.5.35", 61, .75, .05); s.drum("mains", 0, 40, "..53.5..3.5..68.", 60, .72, .05); s.drum("mains", 8, 16, "7...7.7...7.7...", 76, .5); s.drum("mains", 24, 16, "..7...7...7.7.7.", 77, .5)
    for m in (7, 15, 23, 31, 39): s.drum("mains", m, 1, "6.6.7.7788889999", 64, .75); s.drum("kit", m, 1, "............78.9", 45, .85)
    for m in (0, 24): s.drum("kit", m, 1, "7...............", 49, .65)
    s.piste("t_taiko", 116, -19, 0, .22, 50, 9000, tension=True); s.piste("t_kit", bat=True, niv=-21, pan=-.15, rev=.18, bas=120, tension=True); s.piste("t_haut", bat=True, niv=-27, pan=.25, rev=.15, bas=2500, tension=True)
    s.drum("t_taiko", 0, 40, "9.7.8..79.7.8.88", 45, .95); s.drum("t_taiko", 0, 40, "......8.......86", 57, .8); s.drum("t_kit", 0, 40, "4353435343534455", 38, .6); s.drum("t_kit", 0, 40, "8..8..8.8..8..8.", 43, .75); s.drum("t_haut", 0, 40, "7565756575657565", 54, .65); s.drum("t_haut", 0, 40, "..6...6...6...6.", 46, .45)
    for m in range(3, 40, 4): s.drum("t_kit", m, 1, "........67788999", 47, .85)
    return s
def nuit():
    s = Morceau("nuit", 100, 32); TA = mode(TH_A, 0, MIN); TB = mode(TH_B, 0, MIN, 28); A = grille("Dm Gm6 Dm/F Am Dm Bb Gm7:2 A7:2 Dm"); B = grille("Bb F Gm Dm Gm Bb C A7"); I = grille("Dm Dm Bb Bb Gm Gm A7 A7")
    ce = s.piste("celesta", 8, -21, .2, .5, 250); bo = s.piste("boite", 10, -26, -.3, .55, 400); pz = s.piste("pizz", 45, -21.5, -.25, .3, 100); cb = s.piste("contrebasse", 32, -20, 0, .12, 42, 4000); ha = s.piste("harpe", 46, -24.5, .4, .45, 130); co = s.piste("cordes", 49, -24.5, 0, .5, 160, 6500); ch = s.piste("choeur", 52, -28, 0, .6, 200, 5000); cl = s.piste("clarinette", 71, -21.5, -.1, .45, 150, hum=.012); tr = s.piste("tremolo", 44, -29, .2, .5, 250); vb = s.piste("vibra", 11, -25, .3, .5, 200)
    s.piste("taiko", 116, -23, 0, .35, 48, 7000); s.piste("mains", bat=True, niv=-25, pan=.3, rev=.3, bas=180); s.piste("grains", bat=True, niv=-31, pan=-.35, rev=.25, bas=2000)
    for m, gr in ((0, I), (8, A), (16, B), (24, A)): s.arp("pizz", m, gr, "0.2.1.2.0.3.1.2." if m != 16 else "0...2...1...2...", 55, 80, .2); s.basse("contrebasse", m, gr, [(0, "R", 1.2), (1.5, "R", .4), (2.5, "5", .5), (3.5, "a", .4)], 34, 92); s.nappe("cordes", m, gr, 60, 58 + m // 2)
    bo += mel("r/2 A5/.5 D6/.5 F6/1 G6/1.5 F6/.5 D6/2 r/2 F5/.5 Bb5/.5 D6/1 C6/1.5 Bb5/.5 F5/2 r/2 G5/.5 Bb5/.5 D6/1 F6/1.5 D6/.5 Bb5/2 r/2 E5/.5 A5/.5 C#6/1 E6/3 r/1", 0, 0, 74); ce += mel(TA, 32, 0, 86); ce += mel(TA, 32, 12, 64); cl += mel(TB, 64, 0, 88); cl += mel(TA, 96, 0, 88); ce += mel(TA, 96, 12, 74); vb += mel("D5/4 D5/4 F5/4 E5/4 F5/4 D5/4 G5/2 G5/2 F5/4", 96, 0, 70)
    s.arp("harpe", 16, B, "0123454321234543", 58, 68, .6); s.arp("harpe", 24, A, "..3...4...3...5.", 62, 66, .6); s.nappe("choeur", 16, B, 64, 70); s.nappe("choeur", 24, A, 66, 72); s.nappe("tremolo", 0, I, 74, 50); s.nappe("tremolo", 24, A, 74, 58)
    s.drum("taiko", 0, 32, "8..5....6.......", 43, .8); s.drum("taiko", 16, 16, "......5...6..5..", 50, .7); s.drum("mains", 8, 24, "..5..4....5.4..5", 77, .6); s.drum("mains", 8, 24, "5..3..4..3..5.3.", 64, .6, .1); s.drum("grains", 0, 32, "4.2.5.2.4.2.5.33", 70); s.drum("mains", 16, 16, "....6.......6...", 37, .6)
    for m in (7, 15, 23, 31): s.drum("taiko", m, 1, "........5.6.7788", 50, .8)
    for m in (0, 16): s.drum("grains", m, 1, "6...............", 81, .7)
    return s
def boss():
    s = Morceau("boss", 144, 40); TA = mode(TH_A, 0, MIN); TB = mode(TH_B, 0, MIN, 28); I = grille("Dm Dm Bb Bb Gm Gm A A7"); A = grille("Dm Gm6 Dm/F A Dm Bb Gm7:2 A7:2 Dm"); B = grille("Bb F Gm Dm Gm Bb C A7"); O = grille("Dm:8 Bb:8 Gm:8 A7:8")
    lo = s.piste("cordes_graves", 48, -20.5, -.2, .22, 60, 9000, hum=.005); cb = s.piste("basse", 43, -20, .1, .12, 42, 5000); br = s.piste("cuivres", 61, -20, .1, .35, 110, hum=.006); co = s.piste("cor", 60, -21.5, -.25, .45, 120, hum=.008); ch = s.piste("choeur", 52, -24.5, 0, .55, 200, 7000); tr = s.piste("tremolo", 44, -26, .3, .4, 250); ma = s.piste("marimba", 12, -23, .35, .25, 200); fl = s.piste("piccolo", 72, -26, .2, .4, 500); tu = s.piste("tuba", 58, -23.5, 0, .2, 42, 3000)
    s.piste("taiko", 116, -18.5, 0, .25, 45, 9000); s.piste("timbales", 47, -22, .1, .35, 45); s.piste("kit", bat=True, niv=-22, pan=-.1, rev=.2, bas=100); s.piste("grains", bat=True, niv=-28, pan=.3, rev=.15, bas=2500)
    for m, gr in ((0, I), (8, A), (16, B), (24, O), (32, A)): s.arp("cordes_graves", m, gr, "0.0101.20.0101.2" if m != 24 else "0001000200010002", 50, 92, .17); s.basse("basse", m, gr, [(i * .5, "R" if i not in (3, 6) else "5", .35) for i in range(16)], 38, 96); s.basse("tuba", m, gr, [(0, "R", .8), (1.5, "R", .4), (4, "R", .8), (5.5, "R", .4)], 34, 98); s.arp("marimba", m, gr, "0121012101210121", 66, 78, .15)
    br += mel("D4/1.5 D4/.5 F4/1 E4/1 D4/3 r/1 Bb3/1.5 Bb3/.5 D4/1 C4/1 Bb3/3 r/1 G4/1.5 G4/.5 Bb4/1 A4/1 G4/2 F4/2 E4/2 A4/2 C#5/3 r/1", 0, 0, 100, .85); co += mel(TA, 32, -12, 104, .92); br += mel(TA, 32, 0, 92, .88); ch += mel(TB, 64, 0, 92, 1.0); ch += mel(TB, 64, -12, 84, 1.0); co += mel(TB, 64, -12, 88, .95)
    lent = "A4/2 D5/2 F5/3 E5/1 D5/2 F5/2 Bb5/3 A5/1 G5/2 Bb5/2 D6/3 Bb5/1 A5/2 G5/2 E5/4"; co += mel(lent, 96, -12, 104); ch += mel(lent, 96, 0, 90, 1.0); br += mel(TA, 128, 0, 102, .88); br += mel(TA, 128, -12, 98, .88); fl += mel(TA, 128, 12, 88, .9); ch += mel("D5/4 D5/4 F5/4 E5/4 F5/4 F5/4 G5/2 E5/2 D5/4", 128, 0, 86, 1.0)
    s.nappe("tremolo", 0, I, 68, 70); s.nappe("tremolo", 16, B, 70, 78); s.nappe("tremolo", 24, O, 74, 84); s.nappe("tremolo", 32, A, 72, 80)
    s.drum("taiko", 0, 24, "9..6..8...9.6.7.", 42, .95); s.drum("taiko", 24, 4, "9.......8.......", 42, .95); s.drum("taiko", 28, 12, "9..6..8.9.6.8.78", 42, .95); s.drum("taiko", 0, 40, "....7..5....7.6.", 54, .8); s.drum("kit", 8, 16, "....8.......8..3", 38, .8); s.drum("kit", 28, 12, "....8..3....8.34", 38, .85); s.drum("kit", 0, 40, "8.....6...8.....", 41, .75); s.drum("grains", 0, 40, "6343634363436354", 54, .75); s.drum("timbales", 0, 8, "8.....6.8.......", 38, .9); s.drum("timbales", 24, 8, "8.....6.8.6.....", 38, .9)
    for m in (7, 15, 23, 31, 39): s.drum("taiko", m, 1, "6.6.7.7.88889999", 54, .85); s.drum("kit", m, 1, "4455566677788999", 38, .75)
    for m in (0, 8, 16, 32): s.drum("kit", m, 1, "8...............", 49, .8)
    return s
def final():
    s = Morceau("final", 80, 32); A = grille("Dadd9 G D/F# Asus:2 A:2 Bm7 Gadd9 Em7:2 A7:2 D"); B = grille("Bm7 F#m7 Gadd9 D Em7 Bm7 Gadd9 A7"); E_ = grille("G A F#m7 Bm Em7 A7 Dadd9 D")
    pi = s.piste("piano", 0, -19.5, 0, .4, 70, 12000, hum=.011); co = s.piste("cordes", 48, -20.5, -.1, .45, 120, 9000, hum=.012); vc = s.piste("violoncelle", 42, -21.5, -.3, .4, 80, hum=.012); fl = s.piste("flute", 73, -22, .25, .5, 250, hum=.012); ho = s.piste("cor", 60, -22.5, .2, .5, 120, hum=.012); ch = s.piste("choeur", 52, -25, 0, .6, 200, 7000); ha = s.piste("harpe", 46, -23.5, .4, .5, 120); cb = s.piste("contrebasse", 43, -22, .05, .2, 40, 4000); ka = s.piste("kalimba", 108, -23.5, -.25, .5, 200); gl = s.piste("glock", 9, -30, .3, .6, 500)
    s.piste("perc", bat=True, niv=-26, pan=.1, rev=.35, bas=90); s.piste("timbales", 47, -26, 0, .45, 45)
    pi += mel(TH_A, 0, 0, 78, 1.0); s.arp("piano", 0, A, "0.1.2.1.", 54, 56, .9, .5); s.arp("piano", 8, B, "01234321", 54, 60, .9, .5); s.arp("piano", 16, A, "01234543", 54, 72, .9, .5); s.arp("piano", 24, E_, "0.1.2.1.", 54, 58, .9, .5)
    ka += [[t, n + 12, d, 50] for t, n, d, v in mel(TH_A) if t >= 16]; vc += mel(TH_B, 32, -12, 88, 1.0); fl += mel("r/4 r/2 C#6/1 A5/1 B5/4 A5/3 r/1 r/4 r/2 F#5/1 A5/1 B5/2 D6/2 E6/4", 32, 0, 72); s.nappe("cordes", 8, B, 64, 60); co += mel(TH_A, 64, 0, 100, 1.02); co += mel(TH_A, 64, 12, 90, 1.02); s.nappe("cordes", 16, A, 60, 74); ho += mel("F#4/2 A4/2 B4/3 A4/1 F#4/2 D5/2 E5/2 C#5/2 B4/2 F#5/2 D5/2 B4/2 G4/2 C#5/2 A4/4", 64, 0, 90, 1.0); s.nappe("choeur", 16, A, 66, 84); s.arp("harpe", 16, A, "0123454321234543", 60, 78, .6); gl += [[64 + t, n + 12, d, 60] for t, n, d, v in mel(TH_A) if d >= 1]
    coda = "B5/2 A5/1 G5/1 A5/2 E5/2 A5/2 E5/1 F#5/1 F#5/3 r/1 G5/1.5 F#5/.5 E5/2 E5/1 F#5/1 G5/1 C#5/1 D5/4 r/4"; fl += mel(coda, 96, 0, 86, 1.0); s.nappe("cordes", 24, E_, 62, 66); s.nappe("choeur", 24, E_[:4], 62, 64); s.arp("harpe", 24, E_, "01234543", 60, 62, .8, .5); ka += mel("r/16 A4/.5 D5/.5 E5/.5 F#5/1 A5/1 F#5/.5 E5/1.5 D5/.5 A4/2 r/8", 96, 12, 70)
    for m, gr in ((8, B), (16, A), (24, E_)): s.basse("contrebasse", m, gr, [(0, "R", 2.8), (3, "5", .9)], 38, 84 if m == 16 else 72)
    s.drum("perc", 16, 8, "6...4.4.6...4.44", 70, .5); s.drum("perc", 16, 8, "7.....4.6.......", 41, .7); s.drum("timbales", 16, 8, "8...........4.5.", 38, .85); s.drum("perc", 16, 1, "7...............", 49, .75); s.drum("perc", 20, 1, "5...............", 49, .7); s.drum("timbales", 15, 1, "2233344455566778", 45, 1.0); s.drum("perc", 15, 1, "......2.3.4.5.67", 49, .4)
    return s
def victoire():
    s = Morceau("victoire", 126, 3, False, queue=1.9); c = [("cuivres", 61, -19, -.1, .3), ("marimba", 12, -20, .3, .3), ("flute", 73, -21, .2, .4), ("cordes", 48, -22, 0, .4), ("glock", 9, -27, .3, .5)]
    for n, p, v, a, r in c: s.piste(n, p, v, a, r, 120, hum=.005)
    m = "A4/.5 D5/.5 E5/.5 F#5/1 A5/.5 B5/.5 C#6/.5 D6/3.5"; [s.pistes[k]["notes"].extend(mel(m, 0, tr, 104, .9)) for k, tr in (("cuivres", 0), ("marimba", 0), ("flute", 12), ("glock", 12))]
    s.nappe("cordes", 0, grille("D:2.5 A:1.5 D:3.5"), 66, 96); s.nappe("cuivres", 0, grille("D:2.5 A:1.5 D:3.5"), 62, 88, .85); s.piste("basse", 32, -20, 0, .1, 45)[:] = [[0, 38, .9, 100], [1.5, 38, .9, 100], [2.5, 45, 1.4, 104], [4, 38, 3.4, 110]]; s.pistes["marimba"]["notes"] += [[4 + i * .25, n, .3, 92 - i * 3] for i, n in enumerate((62, 66, 69, 74, 78, 81, 86, 90, 93, 98))]
    s.piste("kit", bat=True, niv=-20, pan=0, rev=.25, bas=60); s.drum("kit", 0, 1, "8.....8...8.6788", 38, .8); s.drum("kit", 0, 2, "9.....8...8.....", 36, .9); s.drum("kit", 1, 1, "9...............", 49, .9); s.drum("kit", 0, 1, "5.5.5.5.5.5.5.5.", 54, .7); return s
def defaite():
    s = Morceau("defaite", 84, 3, False, queue=.4)
    for n, p, v, a, r in (("clarinette", 71, -19, -.1, .45), ("cordes", 49, -23, 0, .5), ("kalimba", 108, -23, .3, .5), ("pizz", 45, -22, -.3, .4)): s.piste(n, p, v, a, r, 100, hum=.008)
    s.pistes["clarinette"]["notes"].extend(mel("A4/.5 D5/.5 E5/.5 F5/1 E5/.5 D5/.5 C5/.5 Bb4/1.5 A4/.5 G4/1 A4/1 D4/2.5", 0, 0, 88)); s.nappe("cordes", 0, grille("Dm:3 C:1 Bb:2 Gm:1 A:1 D:3"), 60, 72); s.pistes["pizz"]["notes"] += [[t, n, .3, 84] for t, n in ((0, 50), (3, 48), (4, 46), (6, 43), (7, 45), (8, 38))]; s.pistes["kalimba"]["notes"] += [[8 + i * .5, n, .6, 74 - 5 * i] for i, n in enumerate((62, 66, 69, 74))]; return s
def egalite():
    s = Morceau("egalite", 116, 2, False, queue=1.4)
    for n, p, v, a, r in (("marimba", 12, -19, -.2, .3), ("flute", 73, -20, .2, .4), ("cordes", 48, -22, 0, .4), ("pizz", 45, -22, .3, .3)): s.piste(n, p, v, a, r, 110, hum=.006)
    m = "A4/.5 D5/.5 E5/.5 F#5/1 A5/.5 E5/1 r/0.5 E5/.5 A5/2"; [s.pistes[k]["notes"].extend(mel(m, 0, tr, 96, .9)) for k, tr in (("marimba", 0), ("flute", 0))]; s.nappe("cordes", 0, grille("D:3 Asus:4"), 64, 84); s.pistes["pizz"]["notes"] += [[0, 50, .4, 96], [1.5, 50, .4, 96], [3, 45, .4, 100], [5, 57, .4, 90]]; s.piste("kit", bat=True, niv=-23, pan=0, rev=.25, bas=80); s.drum("kit", 0, 1, "7.....7.....7...", 64, .8); return s
CHANT = {"kalimba", "flute", "clarinette", "ocarina", "cuivres", "steel", "flute_pan", "hautbois", "violons", "celesta", "boite", "cor", "choeur", "piccolo", "violoncelle", "piano", "vibra"}
def controle(n):
    """Relecture de la partition : longueurs, tessitures, frottements tenus entre un chant et l'accompagnement."""
    s = globals()[n](); fin = s.mes * 4; pb = []
    for k, p in s.pistes.items():
        if not p["notes"]: pb.append(f"{k} vide"); continue
        t1 = max(x[0] for x in p["notes"])
        if s.boucle and t1 >= fin: pb.append(f"{k} déborde ({t1})")
        if not p["bat"]: a, b = min(x[1] for x in p["notes"]), max(x[1] for x in p["notes"]); pb += [f"{k} tessiture {a}-{b}"] if a < 26 or b > 108 else []
    tout = [(k, *x[:3]) for k, p in s.pistes.items() if not p["bat"] and p["prog"] not in (116, 47) for x in p["notes"]]
    for k, t, h_, d in tout:
        if k not in CHANT or d < .85: continue
        for k2, t2, h2, d2 in tout:
            if k2 == k and t2 == t: continue
            r_ = min(t + d, t2 + d2) - max(t, t2)
            if r_ >= .8 and (h_ - h2) % 12 in (1, 11) and abs(h_ - h2) < 26: pb.append(f"mesure {int(t // 4) + 1} temps {t % 4 + 1:.1f}: {k} {h_} contre {k2} {h2} ({r_:.1f} t)")
    print(n, len(pb)); [print("   ", x) for x in dict.fromkeys(pb)]
def faire(n): globals()[n]().mixe(-17 if n in ("menu", "nuit", "final") else -15.5); return n
if __name__ == "__main__":
    from multiprocessing import Pool
    if sys.argv[1:2] == ["--controle"]: [controle(n) for n in ("menu", "combat_a", "combat_b", "nuit", "boss", "final", "victoire", "defaite", "egalite")]; sys.exit()
    noms = sys.argv[1:] or ["menu", "combat_a", "combat_b", "nuit", "boss", "final", "victoire", "defaite", "egalite"]
    with Pool(3) as p: p.map(faire, noms, 1)
