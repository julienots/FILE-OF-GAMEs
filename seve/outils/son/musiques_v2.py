"""Musiques de Sève 2.0, « Le Réveil » : cinq pièces nouvelles, chacune avec son mètre, son ton, sa mélodie et son orchestre.
Usage : musiques_v2.py [menu_b menu_c combat_c combat_d combat_e] ; --controle relit les partitions sans rien rendre.
Le mixage circulaire et les réglages de bus viennent de musiques.py : mêmes niveaux que les anciennes."""
import sys, mido, numpy as np, base
from base import *
from musiques import Morceau, grille, h, pose_acc

def cale(gr): return [(t - gr[0][0], d, b, x) for t, d, b, x in gr]  # un extrait de grille repart de zéro
class Piece(Morceau):
    """Morceau à mesure libre (tps temps par mesure), avec souffle, vibrato tardif, ornements et nuances d'ensemble."""
    def __init__(s, nom, bpm, mesures, tps=4, swing=0.0): super().__init__(nom, bpm, mesures * tps / 4, True, swing); s.tps = tps; s.nu = [(0, 1.0)]; s.expr = set()
    def pi(s, nom, prog=0, niv=-20, pan=0.0, rev=.2, bas=60, haut=14000, souffle=False, **k):
        s.piste(nom, prog, niv, pan, rev, bas, haut, **k)
        if souffle: s.expr.add(nom)
    def drum(s, nom, mesure, n, motif, son, v=1.0, trou=0.0):
        N = s.pistes[nom]["notes"]; k = len(motif)
        for m in range(n):
            for i, c in enumerate(motif):
                if c != "." and base.RNG.random() >= trou: N.append([(mesure + m) * s.tps + i * s.tps / k, son, .2, int(c) * 13 * v])
    def arp(s, nom, mesure, gr, *a, **k): super().arp(nom, mesure * s.tps / 4, cale(gr), *a, **k)
    def nappe(s, nom, mesure, gr, *a, **k): super().nappe(nom, mesure * s.tps / 4, cale(gr), *a, **k)
    def basse(s, nom, mesure, gr, *a, **k): super().basse(nom, mesure * s.tps / 4, cale(gr), *a, **k)
    def chant(s, nom, mesure, texte, u=1.0, tr=0, v=90, leg=.94):
        """Mélodie écrite. u = durée d'une unité en temps (1/3 pour les croches ternaires). ' = note coulée d'en dessous, ^ = mordant, ! = accent."""
        N = s.pistes[nom]["notes"]; t = 0.0
        for w in texte.replace("|", " | ").split():
            if w == "|":
                if abs(t / s.tps - round(t / s.tps)) > .01: raise ValueError(f"{s.nom}/{nom} : barre de mesure fausse au temps {t:.2f} de « {texte[:60]} »")
                continue
            n, d = w.split("/"); d = float(d) * u; orn = ""
            while n[0] in "'^!": orn += n[0]; n = n[1:]
            if n != "r":
                p = h(n) + tr; b = t % s.tps; ph = (t / s.tps) % 4 / 4; w_ = v + (7 if b < .01 else 3 if abs(b - round(b)) < .01 else -3) + (p - 76 - tr) * .5 + 5 * np.sin(np.pi * ph) + (3 if d >= 1 else 0) + (12 if "!" in orn else 0); T0 = mesure * s.tps + t
                if "'" in orn: N.append([T0 - .07 if T0 > .1 else T0, p - 2, .08, w_ - 22])
                if "^" in orn: N += [[T0, p, .09, w_ - 4], [T0 + .09, p + 2, .08, w_ - 14], [T0 + .17, p, d * leg - .17, w_ - 4]]
                else: N.append([T0, p, d * leg, w_])
            t += d
        if abs(t / s.tps - round(t / s.tps)) > .01: raise ValueError(f"{s.nom}/{nom} : phrase de {t:.2f} temps « {texte[:60]} »")
    def gratte(s, nom, mesure, gr, motif, centre, v=80, d=.4, ecart=.018):
        """Accords grattés : motif d'intensités sur une mesure, coup vers le bas sur les pas pairs, vers le haut sur les impairs."""
        N = s.pistes[nom]["notes"]; k = len(motif)
        for t, du, b, sons in cale(gr):
            a = pose_acc(sons, centre); a = a + [a[0] + 12]
            for i in range(int(round(du * k / s.tps))):
                q = int(round(t * k / s.tps)) + i; c = motif[q % k]
                if c == ".": continue
                for j, p in enumerate(a if q % 2 == 0 else a[::-1][:3]): N.append([mesure * s.tps + t + i * s.tps / k + j * ecart, p, d, v * int(c) / 8 - 2 * j])
    def _rend(s, k):
        p = s.pistes[k]
        if not p["notes"]: return None
        m = mido.MidiFile(ticks_per_beat=960); tr = mido.MidiTrack(); m.tracks.append(tr); ch = 9 if p["bat"] else 0; tr.append(mido.MetaMessage("set_tempo", tempo=int(round(6e7 / s.bpm)))); tr.append(mido.Message("program_change", channel=ch, program=p["prog"])); ev = []; decal = 480; xs, ys = zip(*s.nu)
        for t, n, d, v in p["notes"]:
            v *= np.interp(t / s.tps, xs, ys)
            if s.swing and abs((t * 4) % 2 - 1) < .01: t += s.swing / 4
            t += base.RNG.normal(0, p["hum"]) * s.bpm / 60 * .8; v = int(np.clip(v + base.RNG.normal(0, 4.5), 12, 127)); a = int(max(0, t * 960 + decal)); b = a + max(30, int(d * 960)); ev += [(a, 2, int(n), v), (b, 0, int(n), 0)]
            if k in s.expr:
                ev += [(a, 1, 11, 104 if d > .9 else 116), (a, 1, 1, 0)]
                if d > .9:
                    for i in range(1, 9): f = i / 8; ev += [(a + int((b - a) * f * .98), 1, 11, int(104 + 23 * np.sin(np.pi * min(1, f * .85)) - 10 * max(0, f - .8) * 5)), (a + int((b - a) * f * .98), 1, 1, int(46 * max(0, f - .3) / .7))]
        ev.sort(); c = 0
        for t, q, n, v in ev: tr.append(mido.Message("control_change", channel=ch, control=n, value=min(127, v), time=t - c) if q == 1 else mido.Message("note_on", channel=ch, note=n, velocity=v, time=t - c)); c = t
        tr.append(mido.MetaMessage("end_of_track", time=960 * 6)); f = f"{CACHE}/m{os.getpid()}_{k}.mid"; m.save(f); x = fluid(f, .4); os.remove(f); q = int(decal / 960 * 60 / s.bpm * SR); y = np.zeros((s.L, 2)); y[-q:] += x[:q]; x = x[q:]  # une attaque jouée en avance passe avant la boucle, sans être coupée
        for i in range(0, len(x), s.L): q = x[i:i + s.L]; y[:len(q)] += q
        return y
def acc(s, d=4): return grille(" ".join(w if ":" in w else f"{w}:{d}" for w in s.replace("|", " ").split()))
T3 = 1 / 3

def menu_b():
    """« La valse des noisettes » : 3/4 à 108, sol majeur. Douce, avec un petit hoquet sur le premier temps."""
    s = Piece("menu_b", 108, 48, tps=3); s.nu = [(0, .9), (8, .96), (16, .9), (28, 1.02), (32, 1.04), (44, 1.06), (46, .98), (48, .9)]
    A = acc("G G/B C D7 Em C Am7 D7 G G/B C Cm G/D E7 Am7:1 D7:2 G", 3); B = acc("Em Bm C G Am Em F D7 Em Bm C G Am7 A7/C# D D7", 3)
    s.pi("ocarina", 79, -20, .08, .42, 300, souffle=True, hum=.011); s.pi("kalimba", 108, -19.5, -.2, .35, 170); s.pi("boite", 10, -27, .35, .55, 500); s.pi("clarinette", 71, -20.5, -.12, .4, 160, souffle=True, hum=.012); s.pi("flute", 73, -23.5, .25, .5, 300, souffle=True, hum=.012); s.pi("ukulele", 24, -22.5, .35, .2, 220, hum=.008); s.pi("accordeon", 21, -28.5, -.35, .35, 200, 7000, hum=.01); s.pi("pizz", 45, -23.5, -.4, .35, 130); s.pi("basson", 70, -25, .2, .25, 90, souffle=True); s.pi("cordes", 49, -26.5, 0, .5, 180, 7000); s.pi("contrebasse", 32, -21, 0, .1, 45, 5000); s.pi("glock", 9, -31, .25, .6, 500); s.pi("harpe", 46, -26, .45, .5, 150)
    s.pi("brosses", niv=-32, pan=-.25, rev=.22, bas=400, haut=9000, bat=True); s.pi("bois", niv=-32, pan=.3, rev=.34, bas=250, haut=9000, bat=True)
    a1 = "r/.5 D5/.5 G5/.5 B5/.5 A5/.5 G5/.5 | 'D5/2 r/1 | r/.5 E5/.5 G5/.5 C6/.5 B5/.5 G5/.5 | 'A5/2 r/1 | r/.5 B5/.5 G5/.5 E5/.5 G5/.5 B5/.5 | C6/1.5 B5/.5 A5/.5 G5/.5 | E5/1 A5/1 G5/1 | F#5/2 r/.5 D5/.5"
    a2 = "G5/.5 D5/.5 G5/.5 B5/.5 A5/.5 G5/.5 | D6/1.5 B5/.5 G5/1 | 'E6/1 D6/.5 C6/.5 B5/.5 C6/.5 | Eb6/1.5 C6/.5 G5/1 | D6/1 B5/.5 G5/.5 B5/1 | D6/.5 B5/.5 G#5/1 E5/1 | A5/.5 C6/.5 B5/.5 A5/.5 F#5/1 | ^G5/2 r/1"
    b = "E5/1.5 F#5/.5 G5/1 | F#5/2 D5/1 | E5/1.5 D5/.5 C5/1 | D5/3 | C5/1.5 D5/.5 E5/1 | G5/2 E5/1 | F5/1 A5/1 C6/1 | B5/.5 A5/2.5 | E5/1.5 F#5/.5 G5/1 | B5/2 F#5/1 | G5/1 E5/1 C5/1 | B4/1 D5/2 | E5/1 G5/1 A5/1 | C#6/2 A5/1 | D6/3 | r/1 C6/.5 B5/.5 A5/.5 F#5/.5"
    s.chant("kalimba", 0, a1 + ' ' + a2, v=92); s.chant("ocarina", 8, a2, v=84); s.chant("boite", 0, a1, tr=12, v=70)
    s.chant("clarinette", 16, b, v=90); s.chant("flute", 16, "r/3 | r/1 B5/1 D6/1 | C6/3 | r/1 B5/.5 A5/.5 G5/1 | r/3 | r/1 B5/1 E6/1 | A5/3 | r/1 F#5/.5 A5/.5 C6/1 | B5/3 | D6/2 B5/1 | E6/3 | D6/1 B5/2 | C6/2 E6/1 | E6/3 | F#6/2 D6/1 | A5/3", v=76)
    s.chant("ocarina", 32, a1 + ' ' + a2, v=94); s.chant("kalimba", 32, a1 + ' ' + a2, v=84); s.chant("glock", 40, a2, tr=12, v=62); s.chant("flute", 40, "B5/3 | G5/3 | G5/3 | G5/2 Eb6/1 | B5/3 | G#5/3 | E5/1 F#5/2 | B5/2 r/1", tr=0, v=72)
    s.chant("clarinette", 32, "B4/3 | G4/3 | E4/2 G4/1 | F#4/3 | G4/2 B4/1 | E5/3 | C5/2 E5/1 | C5/2 A4/1 | D5/3 | B4/2 D5/1 | C5/2 E5/1 | Eb5/2 C5/1 | B4/2 D5/1 | E5/2 D5/1 | C5/1 A4/2 | B4/2 r/1", v=76)
    rep = "r/3 | r/2 B4/.5 D5/.5 | r/3 | r/2 F#4/.5 A4/.5 | r/3 | r/3 | r/3 | r/1 A4/.5 F#4/.5 D4/1"
    for m in (0, 32): s.chant("pizz", m, rep, v=92, leg=.4)
    s.chant("basson", 7, "r/1 D4/.5 C4/.5 B3/.5 A3/.5", v=88, leg=.6); s.chant("basson", 39, "r/1 D4/.5 C4/.5 B3/.5 A3/.5 | G3/1 r/2", v=88, leg=.6); s.chant("basson", 15, "G3/.5 B3/.5 D4/.5 B3/.5 G3/1", v=80, leg=.6)
    for m, gr in ((0, A), (16, B), (32, A)):
        s.gratte("ukulele", m, gr, "..7.6." if m != 16 else "..6.65", 67, 84 if m else 78, .5); s.basse("contrebasse", m, gr, [(0, "R", 1.5)] if m == 0 else [(0, "R", 1.6), (2, "5", .8)], 38, 92)
    s.arp("harpe", 16, B, "0.1.2.3.2.1.", 60, 66, .7); s.arp("pizz", 8, A[8:], "....2...1...", 62, 74, .2); s.arp("pizz", 40, A[8:], "....2...1.2.", 66, 78, .2); s.arp("kalimba", 16, B, "..1.2...3...", 67, 58, .5)
    s.nappe("accordeon", 16, B, 62, 70); s.nappe("accordeon", 36, A[4:], 62, 66); s.nappe("cordes", 24, B[8:], 64, 64); s.nappe("cordes", 32, A, 66, 66)
    s.pistes["harpe"]["notes"] += [[47 * 3 + .5 + i * .31, n, 1.2, 58 + 3 * i] for i, n in enumerate((55, 59, 62, 64, 67, 71, 74, 79))]
    s.drum("brosses", 4, 44, "5.3.6.4.6.42", 70, .8); s.drum("brosses", 16, 32, "....6...5...", 38, .28); s.drum("bois", 8, 40, "....6...4...", 76, .6); s.drum("bois", 8, 40, "6...........", 77, .7); s.drum("bois", 32, 16, "..........34", 76, .6, .3)
    for m in (0, 16, 24, 32, 40): s.drum("bois", m, 1, "7...........", 81, .55)
    return s

def menu_c():
    """« Bal à la Grande Souche » : gigue ternaire à 118, la majeur. Violon, accordéon, tuba, mains."""
    s = Piece("menu_c", 118, 40); s.nu = [(0, .95), (8, 1), (16, 1), (16.01, .86), (22, .95), (24, .95), (28, .92), (32, 1.06), (39, 1.06), (40, .98)]
    A = acc("A D A E A D E A", 2); B = acc("A G D A F#m D E:4 A G D A D E A:4", 2); C = acc("F#m Bm E A D Bm C#7 F#m", 4); D = acc("A:4 D A A:4 E:4 D E D E E:4 E7:4", 2)
    s.pi("violon", 110, -17.5, -.15, .28, 200, souffle=True, hum=.008); s.pi("accordeon", 21, -20.5, .25, .25, 180, 9000, hum=.008); s.pi("flutiau", 74, -21.5, .1, .38, 350, hum=.008); s.pi("clarinette", 71, -22.5, -.3, .32, 160, souffle=True, hum=.01); s.pi("banjo", 105, -27, .45, .15, 220, hum=.007); s.pi("guitare", 25, -26.5, -.45, .15, 180, hum=.007); s.pi("tuba", 58, -21, 0, .12, 45, 3500, hum=.006); s.pi("pizz", 45, -25, .3, .3, 130); s.pi("cordes", 48, -27.5, 0, .45, 200, 8000); s.pi("glock", 9, -31, .3, .5, 600); s.pi("cornemuse", 109, -33, -.1, .4, 200, 5000)
    s.pi("mains", niv=-23.5, pan=.2, rev=.25, bas=150, bat=True); s.pi("peau", niv=-22.5, pan=-.1, rev=.2, bas=60, bat=True); s.pi("cymbalettes", niv=-27.5, pan=-.35, rev=.15, bas=2000, bat=True)
    a = "'A5/2 E5/1 C#5/1 D5/1 E5/1 'F#5/2 A5/1 F#5/1 E5/1 D5/1 | E5/2 C#5/1 A4/1 B4/1 C#5/1 B4/2 C#5/1 B4/2 E5/1 | 'A5/2 E5/1 C#5/1 D5/1 E5/1 F#5/1 G#5/1 A5/1 B5/1 A5/1 F#5/1 |"; a1 = a + "E5/2 G#5/1 B5/1 A5/1 G#5/1 ^A5/3 A5/2 E5/1"; a2 = a + "E5/1 G#5/1 B5/1 D6/1 B5/1 G#5/1 !A5/3 r/3"
    b = "'C#6/2 A5/1 E5/1 A5/1 C#6/1 'B5/2 G5/1 D5/1 G5/1 B5/1 | A5/2 F#5/1 D5/1 F#5/1 A5/1 E5/1 F#5/1 E5/1 C#5/3 |"
    b = b + "F#5/2 A5/1 C#6/2 A5/1 'D6/2 C#6/1 B5/1 A5/1 F#5/1 | ^G#5/3 ^B5/3 E5/1 G#5/1 B5/1 D6/1 B5/1 G#5/1 |" + b + "D5/1 F#5/1 A5/1 'D6/2 A5/1 G#5/1 B5/1 E6/1 D6/1 B5/1 G#5/1 | !A5/2 E5/1 C#5/1 E5/1 A5/1 !A5/3 r/3"
    c = "C#6/4 B5/1 A5/1 F#5/3 A5/3 | B5/4 A5/1 B5/1 D6/3 B5/3 | G#5/4 A5/1 B5/1 E5/3 G#5/3 | A5/2 B5/1 C#6/3 A5/3 E5/3 | F#5/4 G#5/1 A5/1 D6/3 A5/3 | B5/2 C#6/1 D6/3 F#5/3 B5/3 | C#6/2 B5/1 G#5/2 F5/1 C#5/3 F5/3 | F#5/9 r/3"
    q = "A4/1 C#5/1 E5/1 !A5/2 E5/1 r/6 | F#5/1 E5/1 D5/1 !E5/2 C#5/1 r/6 | A4/1 C#5/1 E5/1 !A5/2 B5/1 r/6 | B5/1 A5/1 G#5/1 !E5/2 B4/1 r/6 |"; mont = "F#5/1 D5/1 F#5/1 A5/2 F#5/1 G#5/1 E5/1 G#5/1 B5/2 G#5/1 | A5/1 F#5/1 A5/1 D6/2 A5/1 B5/1 G#5/1 B5/1 E6/2 B5/1 | !E6/6 !D6/3 C#6/3 | !B5/3 A5/3 G#5/2 E5/1 F#5/1 G#5/1 E5/1"
    s.chant("violon", 0, a1 + "|" + a2, T3, v=94, leg=.85); s.chant("flutiau", 4, a2, T3, v=86, leg=.8); s.chant("accordeon", 8, b, T3, v=94, leg=.82); s.chant("violon", 12, b[b.index("^G#5"):].split("|", 1)[1], T3, v=92, leg=.85)
    s.chant("clarinette", 16, c, T3, tr=-12, v=92); s.chant("accordeon", 20, "|".join(c.split("|")[4:]), T3, v=80); s.chant("violon", 16, "A4/12 | F#4/12 | B4/12 | C#5/12 | A4/12 | F#4/12 | G#4/12 | A4/9 r/3", T3, v=70)
    s.chant("violon", 24, q + mont, T3, v=98, leg=.8); s.chant("flutiau", 28, mont, T3, v=88, leg=.8); s.chant("accordeon", 28, mont, T3, tr=-12, v=84, leg=.8)
    s.chant("violon", 32, a1 + "|" + a2, T3, v=102, leg=.85); s.chant("accordeon", 32, a1 + "|" + a2, T3, v=88, leg=.82); s.chant("flutiau", 36, a2, T3, tr=12, v=78, leg=.8); s.chant("glock", 36, a2, T3, tr=12, v=60)
    s.chant("clarinette", 32, "C#5/6 D5/6 | C#5/6 B4/6 | C#5/6 D5/6 | B4/6 C#5/6 | E5/6 F#5/6 | E5/6 G#5/6 | E5/6 F#5/6 | G#5/6 A5/3 r/3", T3, v=80)
    s.chant("clarinette", 4, "C#5/6 D5/6 | C#5/6 B4/6 | C#5/6 D5/6 | B4/6 C#5/3 r/3", T3, v=76)
    om = [(0, "R", .55), (1, "5", .45), (2, "R", .55), (3, "5", .45)]
    for m, gr in ((0, A), (8, B), (32, A)):
        g2 = gr if m == 8 else gr + [(t + 16, d, b_, x) for t, d, b_, x in gr]
        s.basse("tuba", m, g2, [(0, "R", .55), (1, "5", .45), (2, "R", .55), (3, "5", .45)], 38, 98); s.gratte("guitare", m, g2, "..7..6..7..6" if m != 8 else "..7..6..7.56", 62, 88, .22, .01); s.gratte("banjo", m, g2, "4.6..64.6..6" if m else "............", 69, 76, .2, .012)
    s.basse("tuba", 16, C, [(0, "R", 1.6), (2, "5", 1.4)], 38, 84); s.gratte("guitare", 16, C, "6..4.45..4.4", 60, 74, .7, .02); s.nappe("cordes", 16, C, 62, 66); s.arp("pizz", 20, C[4:], "0123210123212", 64, 78, .2, T3)
    s.chant("tuba", 24, "A2/3 E2/3 A2/2 r/4 | D2/3 E2/3 A2/2 r/4 | A2/3 E2/3 A2/2 r/4 | E2/3 B2/3 E2/2 r/4", T3, v=100, leg=.7); s.basse("tuba", 28, D[5:], [(i, "R", .5) for i in range(4)], 38, 98)
    s.gratte("guitare", 28, D[5:], "5.65.65.65.6", 62, 86, .2, .01); s.nappe("cordes", 28, D[5:], 66, 76); s.nappe("cordes", 32, A + [(t + 16, d, b_, x) for t, d, b_, x in A], 66, 74)
    s.pistes["cornemuse"]["notes"] += [[m * 4 + 16 * i, n, 15.9, 90] for m in (32,) for i in range(2) for n in (57, 64)]
    s.drum("peau", 0, 16, "8..4.58..4.3", 41, .8); s.drum("peau", 0, 16, "7.....7.....", 36, .8); s.drum("peau", 16, 8, "6.....5.....", 41, .7); s.drum("peau", 32, 8, "8..4.58.54.6", 41, .85); s.drum("peau", 32, 8, "8..6..8..6..", 36, .8); s.drum("peau", 28, 4, "7..7..7..7..", 36, .8);
    s.drum("cymbalettes", 0, 16, "3.54.63.54.6", 54, .7); s.drum("cymbalettes", 16, 8, "...5.....5..", 54, .55); s.drum("cymbalettes", 28, 12, "4.65.74.65.7", 54, .75); s.drum("mains", 4, 12, "...7.....7..", 39, .7); s.drum("mains", 0, 16, "5.35.35.35.3", 75, .45); s.drum("mains", 32, 8, "...8.....8..", 39, .8); s.drum("mains", 32, 8, "5.35.35.35.3", 75, .5); s.drum("mains", 24, 4, "......8..8.8", 39, .85); s.drum("mains", 24, 4, "......6..6.6", 75, .6); s.drum("peau", 24, 4, "8..6..8.....", 41, .8); s.drum("mains", 28, 4, "...7.....7..", 39, .75)
    s.drum("peau", 31, 1, "334455667788", 38, .6); s.drum("peau", 15, 1, "......5.6.78", 45, .75)
    for m in (8, 32): s.drum("cymbalettes", m, 1, "7...........", 49, .7)
    return s

def tension(s, taiko, haut, kit, cym, toms=45, fill="........6.7.8899"):
    n = int(s.mes * 4 / s.tps); s.piste("t_taiko", 116, -19, 0, .22, 50, 9000, tension=True); s.piste("t_kit", bat=True, niv=-21, pan=.12, rev=.18, bas=120, tension=True); s.piste("t_haut", bat=True, niv=-27, pan=-.25, rev=.15, bas=2500, tension=True)
    s.drum("t_taiko", 0, n, taiko, toms, .95); s.drum("t_taiko", 0, n, haut, toms + 12, .8); s.drum("t_kit", 0, n, kit, 38, .6); s.drum("t_haut", 0, n, cym, 54, .65)
    for m in range(3, n, 4): s.drum("t_kit", m, 1, fill, 47, .85)

def combat_c():
    """« Le funk du sous-bois » : 4/4 à 108 en doubles croches balancées, mi dorien. Basse claquée, clavinet, cuivres."""
    s = Piece("combat_c", 108, 36, swing=.22); E1 = acc("Em7 A7", 4) ; A = acc("Em7 A7 Em7 A7 Em7 A7 C:2 D:2 Em7", 4); B = acc("C D Em7 Bm7 C D B7 B7", 4); C = acc("Em7 Em7 Em7 Em7 Am7 Bm7 C B7", 4)
    s.pi("basse", 36, -19, 0, .04, 42, 6000, hum=.005); s.pi("sousbasse", 33, -23, 0, 0, 38, 900, hum=.005); s.pi("clavinet", 7, -25.5, -.4, .12, 250, hum=.005); s.pi("guitare", 28, -28, .45, .14, 300, hum=.006); s.pi("cuivres", 61, -17, .1, .25, 180, hum=.006); s.pi("trompette", 56, -21, .2, .28, 250, hum=.007); s.pi("sax", 66, -18.5, -.15, .25, 160, souffle=True, hum=.008); s.pi("baryton", 67, -24, -.25, .15, 70, hum=.006); s.pi("clarinette", 71, -18, -.1, .3, 180, souffle=True, hum=.009); s.pi("kalimba", 108, -21, .3, .3, 200); s.pi("orgue", 16, -28.5, .25, .3, 200, 6000); s.pi("violons", 48, -20.5, -.1, .4, 250, hum=.008); s.pi("flute_pan", 75, -21, .25, .35, 300, hum=.009)
    s.pi("kit", niv=-18.5, pan=0, rev=.1, bas=42, bat=True); s.pi("charley", niv=-26.5, pan=-.3, rev=.08, bas=3000, bat=True); s.pi("mains", niv=-25.5, pan=.3, rev=.18, bas=180, bat=True); s.pi("bois", niv=-28, pan=-.45, rev=.22, bas=350, bat=True)
    r1 = "!E1/.5 r/.25 E2/.25 r/.25 D2/.25 r/.25 E1/.25 r/.25 G1/.25 A1/.25 Bb1/.25 B1/.5 D2/.5 |"; r2 = "!A1/.5 r/.25 A2/.25 r/.25 G2/.25 r/.25 A1/.25 r/.25 C#2/.25 D2/.25 Eb2/.25 E2/.5 D2/.25 B1/.25 |"; r2b = "!A1/.5 r/.25 A2/.25 r/.25 A1/.25 C#2/.5 E2/.5 G2/.25 E2/.25 C#2/.5 B1/.5 |"; r4 = "!C2/.5 r/.25 C2/.25 E2/.5 G2/.5 !D2/.5 r/.25 D2/.25 F#2/.5 D2/.5 | !E1/.5 r/.25 E1/.25 r/.5 G1/.25 A1/.25 Bb1/.5 !B1/1 r/.5"
    solo = "E1/.25 E2/.25 r/.25 E1/.25 G1/.25 r/.25 A1/.25 Bb1/.25 B1/.5 r/.25 D2/.25 !E2/.5 D2/.25 B1/.25 | !E2/.5 D2/.25 B1/.25 A1/.5 G1/.25 A1/.25 E1/.75 G1/.25 A1/.25 B1/.25 D2/.5 | E1/.25 E2/.25 r/.25 G2/.25 A2/.25 G2/.25 E2/.25 D2/.25 !E2/.5 r/.25 B1/.25 D2/.25 B1/.25 A1/.25 G1/.25 | !E1/.5 E2/.25 E2/.25 r/.5 G1/.5 A1/.25 A1/.25 Bb1/.25 Bb1/.25 B1/.25 B1/.25 D2/.25 Eb2/.25"
    for m, x in ((0, r1 + r2 + r1 + r2b), (4, r1 + r2 + r1 + r2b + r1 + r2 + r4), (20, solo), (28, r1 + r2 + r1 + r2b + r1 + r2 + r4)): s.chant("basse", m, x, v=102, leg=.75); s.chant("sousbasse", m, x, v=92, leg=.8)
    for k in ("basse", "sousbasse"): s.basse(k, 12, B, [(0, "R", .4), (.75, "R", .2), (1, "8", .2), (1.75, "R", .2), (2, "R", .4), (2.5, "5", .3), (3, "8", .2), (3.25, "5", .2), (3.5, "a", .4)], 30, 100); s.basse(k, 24, C[4:], [(0, "R", .4), (.5, "8", .2), (.75, "8", .2), (1.5, "R", .3), (2, "R", .4), (2.5, "8", .2), (2.75, "8", .2), (3.5, "a", .4)], 30, 102)
    a = "!B4/.5 r/.25 D5/.25 !E5/.5 r/.25 G5/.25 E5/.5 r/1.5 | r/1 A5/.25 G5/.25 E5/.25 G5/.25 A5/.5 C#6/.5 B5/.5 A5/.5 | !B4/.5 r/.25 D5/.25 !E5/.5 r/.25 G5/.25 E5/.5 r/1.5 | r/1 E5/.25 G5/.25 A5/.25 B5/.25 A5/.75 G5/.25 E5/1 | !B4/.5 r/.25 D5/.25 !E5/.5 r/.25 G5/.25 !B5/.5 A5/.5 G5/.5 E5/.5 | C#5/.75 E5/.75 A5/.5 G5/.75 E5/.75 C#5/.5 | E5/.5 G5/.5 !C6/1 !D6/.5 A5/.5 F#5/1 | !E5/.5 r/.25 E5/.25 r/.5 G5/.25 A5/.25 Bb5/.5 !B5/1 r/.5"
    L = a.split("|"); q = "r/4"; appel = " | ".join([L[0], q, L[2], q, L[4], L[5], L[6], L[7]]); repond = " | ".join([q, L[1], q, L[3], q, q, q, q])
    b = "'E5/1.5 G5/.5 B5/1 C6/.5 B5/.5 | A5/1.5 F#5/.5 D5/1 r/.5 D5/.5 | 'G5/1.5 A5/.5 B5/1 D6/1 | B5/1 A5/1 F#5/1 D5/1 | 'E5/1.5 G5/.5 C6/1 !E6/1 | D6/1.5 C6/.5 A5/1 F#5/1 | !B5/.75 A5/.75 F#5/.5 Eb5/1 F#5/1 | !B5/3 r/1"
    s.chant("cuivres", 4, appel, v=100, leg=.7); s.chant("cuivres", 4, appel, tr=-12, v=92, leg=.7); s.chant("clarinette", 4, repond, v=96, leg=.85); s.chant("sax", 12, b, v=96); s.chant("violons", 12, b, tr=12, v=84); s.chant("trompette", 16, " | ".join(b.split("|")[4:]), v=92, leg=.85)
    s.chant("cuivres", 28, appel, v=106, leg=.7); s.chant("cuivres", 28, appel, tr=-12, v=98, leg=.7); s.chant("trompette", 28, appel, tr=12, v=88, leg=.7); s.chant("flute_pan", 28, repond, tr=0, v=100, leg=.85); s.chant("clarinette", 28, repond, tr=0, v=90, leg=.85); s.chant("sax", 28, "r/2.5 !G5/.25 !E5/.25 r/1 | r/4 | r/2.5 !B5/.25 !G5/.25 r/1 | r/4 | r/4 | E5/4 | G5/2 F#5/2 | E5/1.5 r/2.5", v=92)
    kl = "E5/.5 G5/.25 B5/.5 A5/.25 G5/.25 E5/.25 r/.25 D5/.25 E5/.5 G5/.25 E5/.25 D5/.5 | E5/.5 G5/.25 B5/.5 D6/.25 B5/.25 A5/.25 r/.25 G5/.25 A5/.25 B5/.25 E5/1 |"; s.chant("kalimba", 0, kl * 2, v=90); s.chant("kalimba", 20, kl * 2, tr=0, v=94); s.arp("kalimba", 12, B, "..2...3...1.2...", 72, 66, .3)
    mt = "r/2 G5/.5 A5/.5 C6/1 | r/2 A5/.5 B5/.5 D6/1 | r/1 C6/.5 D6/.5 E6/2 | !Eb6/.75 !B5/.75 !A5/.5 F#5/.5 A5/.5 B5/1"; s.chant("sax", 24, mt, v=96); s.chant("flute_pan", 24, mt, v=90)
    for i, (_, _, _, sons) in enumerate(C[4:]):
        for x in ((0, .25), (.75, .2), (1.5, .3)): s.pistes["cuivres"]["notes"] += [[24 * 4 + 4 * i + x[0], n, x[1], 96 + 4 * i] for n in pose_acc(sons, 67)]
    for m, gr in ((12, B),):
        for t, du, b_, sons in gr: s.pistes["cuivres"]["notes"] += [[m * 4 + t + x, n, .25, 92] for x in (2.5, 2.75) for n in pose_acc(sons, 66)]
    s.basse("baryton", 4, A, [(0, "R", .4), (.75, "8", .2), (2.25, "R", .2), (3, "5", .4)], 40, 92); s.basse("baryton", 28, A, [(0, "R", .4), (.75, "8", .2), (2.25, "R", .2), (3, "5", .4)], 40, 98)
    G4 = E1 + [(t + 8, d, b_, x) for t, d, b_, x in E1]
    for m, gr in ((0, G4), (4, A), (12, B), (20, C), (28, A)):
        s.gratte("clavinet", m, gr, "7..5.74..6.5.7.4" if m != 12 else "7...6..5..6.5...", 60, 92, .13, .004); s.gratte("guitare", m, gr, "3.535.633.535.64" if m else "....5.6.....5.64", 71, 84, .07, .006)
    s.nappe("orgue", 12, B, 66, 76); s.nappe("orgue", 28, A, 66, 78); s.nappe("orgue", 20, C, 64, 64); s.nappe("violons", 24, C[4:], 74, 72)
    s.drum("kit", 0, 36, "9..5..37..6.....", 36, .88); s.drum("kit", 0, 36, "....9.......9...", 38, .74); s.drum("kit", 0, 36, ".......2.3.....3", 38, .55, .15); s.drum("kit", 4, 32, "....6.......6...", 39, .55); s.drum("charley", 0, 36, "6354635463546354", 42, .62); s.drum("charley", 0, 36, "..............6.", 46, .6); s.drum("charley", 12, 8, "6.5.6.5.6.5.6.5.", 51, .5)
    s.drum("mains", 0, 36, "5..3.76.4..3.7.6", 63, .7, .06); s.drum("mains", 0, 36, "..4...3.6.5...4.", 64, .75); s.drum("mains", 28, 8, "6...6...6...6...", 56, .5); s.drum("bois", 0, 36, "7..5..7...5.6...", 76, .55); s.drum("bois", 0, 36, "...4.......6..5.", 77, .55); s.drum("bois", 20, 8, "6.4.6.4.6.4.6.4.", 70, .5)
    for m in (3, 11, 19, 27, 35): s.drum("kit", m, 1, "..........6.7.89", 45, .8); s.drum("mains", m, 1, "........66.77889", 65, .7)
    for m in (4, 12, 28): s.drum("charley", m, 1, "8...............", 49, .7)
    s.drum("kit", 0, 1, "8...............", 49, .45)
    tension(s, "9..7..8...7.8.79", "....8..6....8.6.", "3453345334533456", "7465746574657465"); s.drum("t_kit", 0, 36, "8.....7...8.....", 41, .75); s.drum("t_kit", 0, 36, "6.6.66.6.6.66.66", 60, .6); s.drum("t_haut", 0, 36, "6...6...6...6...", 56, .5)
    return s

def combat_d():
    """« Les tambours de la clairière » : 12/8 à 120, la mineur pentatonique. Marimbas croisés, kalimba, voix en réponse, cloche."""
    s = Piece("combat_d", 120, 40); u = T3; s.nu = [(0, .92), (4, 1), (20, .96), (28, 1.02), (36, 1.05), (39.9, .95)]
    I = acc("Am Am F:2 G:2 Am", 4); A = acc("Am Am F:2 G:2 Am Am Am F:2 G:2 Am", 4); B = acc("F G Am Am F G C Em", 4); C = acc("Am Am Am Am Dm Em F G", 4)
    s.pi("marimba_g", 12, -23, -.5, .2, 130, hum=.006); s.pi("marimba_d", 12, -26, .5, .2, 200, hum=.006); s.pi("kalimba", 108, -18, .1, .3, 180, hum=.007); s.pi("flute_pan", 75, -17.5, -.1, .4, 260, souffle=True, hum=.01); s.pi("choeur", 52, -18, 0, .4, 180, 8000, hum=.01); s.pi("hommes", 53, -20.5, .1, .35, 100, 6000, hum=.012); s.pi("shaku", 77, -25, .3, .5, 300, souffle=True, hum=.012); s.pi("basse", 32, -20, 0, .05, 42, 4500, hum=.006); s.pi("steel", 114, -25, .3, .35, 300); s.pi("cordes", 49, -29, 0, .5, 200, 6000)
    s.pi("grands", 117, -20, -.05, .22, 45, 9000, hum=.006); s.pi("peaux", niv=-21, pan=.2, rev=.2, bas=120, bat=True, hum=.006); s.pi("cloche", niv=-26, pan=-.35, rev=.25, bas=500, bat=True, hum=.005); s.pi("hochets", niv=-27.5, pan=.4, rev=.12, bas=2000, bat=True)
    ap = "!A5/2 G5/1 E5/2 G5/1 A5/3 r/3 | !C6/2 A5/1 G5/2 E5/1 D5/3 r/3 |"; re = "!A4/2 C5/1 D5/3 !D5/2 E5/1 G5/3 | !E5/2 D5/1 C5/2 D5/1 A4/3 r/3 |"; ap2 = "!A5/2 G5/1 E5/2 G5/1 A5/2 C6/1 !D6/3 | !E6/2 D6/1 C6/2 A5/1 G5/3 r/3 |"; re2 = "!A5/2 G5/1 A5/3 !G5/2 A5/1 B5/2 G5/1 | !A5/6 r/6"
    vide = "r/12 | r/12 |"; appel = ap + vide + ap2 + vide; rep = vide + re + vide + re2
    b = "A5/3 C6/2 D6/1 C6/3 A5/3 | B5/3 D6/2 B5/1 G5/6 | A5/3 C6/2 D6/1 E6/3 D6/2 C6/1 | A5/6 r/3 G5/2 A5/1 | C6/3 A5/2 C6/1 D6/3 C6/3 | B5/2 A5/1 G5/3 D5/3 G5/3 | E5/2 G5/1 C6/3 D6/2 C6/1 G5/3 | B5/6 G5/3 B5/3"
    s.chant("kalimba", 4, appel, u, v=96); s.chant("steel", 4, appel, u, v=76); s.chant("choeur", 4, rep, u, v=98, leg=.85); s.chant("choeur", 4, rep, u, tr=-12, v=90, leg=.85); s.chant("hommes", 4, rep, u, tr=-12, v=100, leg=.85); s.chant("flute_pan", 12, b, u, v=94); s.chant("kalimba", 16, " | ".join(b.split("|")[4:]), u, tr=0, v=74)
    s.chant("choeur", 12, "C5/12 | D5/12 | C5/12 | E5/12 | C5/12 | D5/12 | E5/12 | G5/9 r/3", u, tr=0, v=72); s.chant("shaku", 0, "r/12 | r/6 E5/3 G5/3 | A5/12 | r/12", u, v=80)
    cri = "!E5/1 r/2 !E5/1 r/1 !G5/1 r/6 | r/12 | !E5/1 r/2 !E5/1 r/1 !A5/1 r/2 !G5/1 !E5/2 r/1 | r/12 |"; s.chant("choeur", 20, cri, u, v=104, leg=.8); s.chant("hommes", 20, cri, u, tr=-12, v=108, leg=.8)
    mont = "D5/6 F5/3 A5/3 | E5/6 G5/3 B5/3 | F5/3 A5/3 C6/3 A5/3 | G5/3 B5/3 !D6/6"; s.chant("choeur", 24, mont, u, v=92); s.chant("hommes", 24, mont, u, tr=-12, v=92); s.chant("flute_pan", 24, mont, u, tr=0, v=84)
    s.chant("kalimba", 28, appel, u, v=100); s.chant("flute_pan", 28, appel, u, v=96); s.chant("choeur", 28, rep, u, v=106, leg=.85); s.chant("choeur", 28, rep, u, tr=-12, v=98, leg=.85); s.chant("hommes", 28, rep, u, tr=-12, v=106, leg=.85); s.chant("steel", 28, appel + "", u, tr=0, v=84); s.chant("flute_pan", 30, re, u, v=84); s.chant("steel", 34, re2, u, v=84)
    s.chant("kalimba", 36, "!A5/2 G5/1 E5/2 G5/1 A5/3 r/3 | C6/2 A5/1 G5/2 E5/1 D5/3 r/3 | A4/2 C5/1 D5/3 D5/2 E5/1 G5/3 | E5/2 D5/1 C5/2 D5/1 A4/3 r/3", u, v=92); s.chant("kalimba", 0, "A4/1 r/1 E5/1 r/1 A4/1 D5/1 r/1 E5/1 r/1 A4/1 G5/1 E5/1 | A4/1 r/1 E5/1 r/1 A4/1 D5/1 r/1 C5/1 r/1 A4/1 D5/1 C5/1 | A4/1 r/1 E5/1 r/1 A4/1 D5/1 r/1 G5/1 r/1 A4/1 G5/1 E5/1 | A4/1 r/1 E5/1 r/1 D5/1 C5/1 A4/3 r/3", u, v=90)
    for m, gr in ((0, I), (4, A), (12, B), (20, C), (28, A), (36, I)):
        s.arp("marimba_g", m, gr, "0.21.32.1.2." if m != 12 else "0..2..1..2..", 57, 92, .2, u); s.arp("marimba_d", m, gr, ".1.2.1.3.2.1" if m != 12 else ".2.3.2.4.3.2", 66, 84, .18, u)
        s.basse("basse", m, gr, [(0, "R", .5), (2 * u + 0, "R", .25), (1 + 2 * u, "5", .3), (2, "R", .5), (2 + 2 * u, "8", .3), (3 + 1 * u, "5", .25), (3 + 2 * u, "a", .3)] if m != 12 else [(0, "R", 1.2), (1 + 2 * u, "5", .3), (2, "R", .9), (3 + 2 * u, "a", .3)], 36, 98)
    s.nappe("cordes", 12, B, 64, 70); s.nappe("cordes", 24, C[4:], 66, 84); s.nappe("cordes", 28, A, 64, 66)
    s.drum("grands", 0, 40, "9..5.68.4.7.", 43, .92); s.drum("grands", 0, 40, "..6..7..6..5", 55, .8); s.drum("grands", 20, 4, "9.79.79.7979", 48, .85); s.drum("peaux", 0, 40, "7.35.67.35.6", 63, .74, .05); s.drum("peaux", 0, 40, ".4..6..4..6.", 64, .8); s.drum("peaux", 0, 40, "8.....7.....", 36, .8); s.drum("peaux", 4, 36, "...6.....6..", 37, .45); s.drum("peaux", 20, 8, "6.66.66.66.6", 66, .6)
    s.drum("cloche", 0, 40, "7.6.66.6.6.6", 67, .62); s.drum("cloche", 4, 36, "5.....5.....", 68, .6); s.drum("cloche", 12, 8, "...6.....6..", 76, .6); s.drum("hochets", 0, 40, "6.46.46.46.4", 70, .7); s.drum("hochets", 4, 36, "4.64.64.64.6", 69, .6); s.drum("hochets", 28, 12, "...6.....6..", 54, .6)
    for m in (3, 11, 19, 27, 35, 39): s.drum("grands", m, 1, "......678899", 50, .9); s.drum("peaux", m, 1, "...566778899", 65, .7)
    for m in (4, 12, 28): s.drum("hochets", m, 1, "7...........", 49, .6)
    tension(s, "9.79.89.79.8", "..8..8..8.88", "534534534556", "746746746746", 45, "......678899"); s.drum("t_kit", 0, 40, "8..7..8..7..", 43, .75); s.drum("t_kit", 0, 40, "6.66.66.66.6", 61, .62); s.drum("t_haut", 0, 40, "...7.....7..", 39, .7)
    return s

def combat_e():
    """« La charge des grands bois » : 4/4 à 150, do mineur, une marche plus haut pour le grand retour. Cordes, cors, chœurs, taikos."""
    s = Piece("combat_e", 150, 48); s.nu = [(0, .9), (4, .95), (12, 1), (20, .93), (27, .98), (28, .82), (32, 1.08), (40, 1.06), (46, .94), (48, .9)]
    I = acc("Cm Cm Ab G", 4); A = acc("Cm Ab Eb Bb Cm Ab Fm:2 G:2 Cm", 4); B = acc("Ab Bb Gm Cm Ab Bb Eb G", 4); M = acc("G G A A7", 4); A3 = acc("Dm Bb F C Dm Bb Gm:2 A:2 Dm", 4); F = acc("Bb C Am Dm Eb Eb G G7", 4)
    s.pi("ostinato", 48, -22.5, -.25, .2, 120, 11000, hum=.004); s.pi("mordant", 45, -24, -.3, .2, 160, hum=.004); s.pi("violoncelles", 48, -22.5, .3, .18, 60, 8000, hum=.005); s.pi("contrebasse", 43, -21, .05, .1, 42, 4500, hum=.005); s.pi("cors", 60, -17.5, -.15, .4, 110, souffle=True, hum=.008); s.pi("trompettes", 61, -17.5, .15, .32, 150, hum=.006); s.pi("violons", 48, -16.5, -.05, .4, 220, souffle=True, hum=.008); s.pi("violon_seul", 40, -20.5, -.2, .45, 220, souffle=True, hum=.01); s.pi("choeur", 52, -17.5, 0, .5, 170, 8000, souffle=True, hum=.01); s.pi("accords", 52, -25.5, 0, .5, 160, 6000, hum=.012); s.pi("tremolo", 44, -26.5, .25, .4, 250); s.pi("tuba", 58, -23.5, 0, .2, 42, 3000); s.pi("harpe", 46, -26, .4, .45, 180); s.pi("cloches", 14, -28, .3, .6, 250); s.pi("piccolo", 72, -26, .2, .4, 500)
    s.pi("taiko", 116, -18.5, 0, .25, 45, 9000, hum=.005); s.pi("timbales", 47, -23, .1, .35, 45, hum=.005); s.pi("caisse", niv=-24.5, pan=-.1, rev=.25, bas=150, bat=True, hum=.004); s.pi("metal", niv=-27, pan=.25, rev=.25, bas=1500, bat=True)
    a = "C5/1 G5/2 F5/.5 Eb5/.5 | Eb5/1.5 D5/.5 C5/2 | Eb5/1 Bb5/2 Ab5/.5 G5/.5 | F5/3 D5/.5 Eb5/.5 | G5/1 C6/2 Bb5/.5 G5/.5 | Ab5/1.5 G5/.5 Eb5/2 | F5/1 Ab5/1 G5/1 B4/1 | C5/3 r/1"
    b = "C6/3 Bb5/1 | D6/3 C6/1 | Bb5/2 G5/2 | Eb6/2 D6/1 C6/1 | C6/3 Eb6/1 | D6/2 Bb5/1 F5/1 | G5/2 Bb5/2 | D6/2 B5/2"
    s.chant("cors", 4, a, tr=0, v=98); s.chant("violoncelles", 4, a, tr=-12, v=84); s.chant("violons", 12, a, v=100); s.chant("violons", 12, a, tr=12, v=86); s.chant("trompettes", 12, a, v=88, leg=.88); s.chant("cors", 12, "Eb4/4 | C4/4 | G4/4 | F4/2 Bb4/2 | Eb5/4 | C5/4 | C5/2 B4/2 | G4/3 r/1", v=88)
    s.chant("choeur", 20, b, v=96, leg=1.0); s.chant("violon_seul", 20, "r/4 | r/2 F5/1 Bb5/1 | D6/4 | r/1 G5/1 C6/1 Eb6/1 | Ab5/4 | r/1 F5/1 Bb5/1 D6/1 | Eb6/4 | G5/2 D5/2", v=84); s.chant("cors", 20, "Ab4/4 | Bb4/4 | D5/4 | C5/4 | Ab4/4 | F4/4 | Bb4/4 | B4/4", v=78)
    s.chant("trompettes", 28, "!G4/.5 !G4/.5 r/1 !G4/.5 !B4/.5 !D5/1 | !G4/.5 !G4/.5 r/1 !B4/.5 !D5/.5 !G5/1 | !A4/.5 !A4/.5 r/1 !A4/.5 !C#5/.5 !E5/1 | !A5/2 !C#6/2", v=96, leg=.75); s.chant("violons", 28, "D5/4 | G5/4 | E5/2 A5/2 | A5/2 C#6/2", v=88)
    s.chant("violons", 32, a, tr=14, v=100); s.chant("violons", 32, a, tr=2, v=100); s.chant("trompettes", 32, a, tr=2, v=104, leg=.88); s.chant("cors", 32, a, tr=-10, v=98); s.chant("choeur", 32, a, tr=2, v=100, leg=1.0); s.chant("piccolo", 32, a, tr=14, v=80)
    fin = "D6/3 C6/1 | E6/3 D6/1 | C6/2 A5/2 | F6/2 E6/1 D6/1 | G5/2 Bb5/2 | Eb6/4 | D6/3 B5/1 | G5/2 F5/2"; s.chant("choeur", 40, fin, v=98, leg=1.0); s.chant("violons", 40, fin, v=94); s.chant("cors", 40, "Bb4/4 | C5/4 | A4/4 | D5/4 | G4/2 Bb4/2 | Eb5/4 | D5/4 | B4/4", v=92)
    for m, gr in ((0, I), (4, A), (12, A), (20, B), (28, M), (32, A3), (40, F)):
        p = "0.0101020.010210" if m not in (20, 28) else "0010201000102010" if m == 28 else "0...1...2...1..."; s.arp("ostinato", m, gr, p if m != 20 else "0.1.2.1.0.1.2.1.", 62, 96, .15); s.arp("mordant", m, gr, p if m != 20 else "0.1.2.1.0.1.2.1.", 62, 90, .15)
        s.basse("violoncelles", m, gr, [(i * .5, "R" if i % 4 != 3 else "5", .33) for i in range(8)], 48, 92) if m not in (4,) else None
        s.basse("contrebasse", m, gr, [(0, "R", .5), (.75, "R", .3), (1.5, "R", .4), (2, "R", .5), (2.75, "R", .3), (3.5, "a", .4)] if m != 20 else [(0, "R", 1.8), (2, "5", 1.5)], 36, 100)
        if m in (12, 32, 40): s.basse("tuba", m, gr, [(0, "R", 1), (2, "R", .7)], 36, 100)
    s.nappe("accords", 0, I, 60, 74); s.nappe("accords", 12, A, 62, 78); s.nappe("accords", 20, B, 62, 74); s.nappe("accords", 28, M, 62, 84); s.nappe("accords", 32, A3, 64, 90); s.nappe("accords", 40, F, 63, 84); s.nappe("tremolo", 0, I, 72, 66); s.nappe("tremolo", 12, A, 74, 74); s.nappe("tremolo", 28, M, 74, 92); s.nappe("tremolo", 32, A3, 76, 86)
    s.arp("harpe", 20, B, "0123454321234543", 60, 74, .5); s.arp("harpe", 40, F, "0123454321234543", 60, 72, .5); s.pistes["cloches"]["notes"] += [[m * 4, n, 3, 92] for m, n in ((0, 60), (12, 60), (20, 68), (32, 62), (36, 62), (40, 70))]
    s.drum("taiko", 0, 20, "9..6..8.9.6.7...", 43, .95); s.drum("taiko", 4, 16, "....7..5....7.65", 55, .8); s.drum("taiko", 20, 8, "8.......7..5....", 43, .9); s.drum("taiko", 28, 4, "8.6.8.6.8.6.8.78", 43, .9); s.drum("taiko", 32, 16, "9..6.68.9.6.7.68", 43, .97); s.drum("taiko", 32, 14, "..5.7..5.5..7.65", 55, .82)
    s.drum("timbales", 0, 4, "8.......6.......", 36, .9); s.drum("timbales", 28, 2, "5.5.6.6.5.5.6.6.", 43, .9); s.drum("timbales", 30, 2, "6.6.7.7.77778899", 45, .9); s.drum("timbales", 32, 8, "8.......7.......", 38, .9)
    s.drum("caisse", 4, 16, "....7..3....7.33", 38, .75); s.drum("caisse", 12, 8, "3.323.323.323.33", 38, .5); s.drum("caisse", 28, 4, "3445344534453456", 38, .62); s.drum("caisse", 32, 14, "4.537.434.537.45", 38, .75); s.drum("caisse", 20, 8, "....4.......4...", 37, .7); s.drum("metal", 0, 20, "6.4.5.4.6.4.5.46", 54, .6); s.drum("metal", 32, 14, "6.4.6.4.6.4.6.46", 51, .6); s.drum("metal", 20, 8, "5...4...5...4...", 81, .5)
    for m in (3, 11, 19, 31, 39, 47): s.drum("taiko", m, 1, "....6.6.77788899", 55, .85); s.drum("caisse", m, 1, "..........556678", 38, .75)
    for m in (4, 12, 32, 40): s.drum("metal", m, 1, "8...............", 49, .85)
    s.drum("metal", 20, 1, "6...............", 49, .6)
    tension(s, "9.779.779.779.78", "..8...8...8..88.", "4344434443444345", "7565756575657565"); s.drum("t_kit", 0, 48, "8..8..8.8..8..8.", 41, .75); s.drum("t_kit", 0, 48, "....8.......8...", 39, .55); s.drum("t_haut", 0, 48, "6...5...6...5...", 53, .5)
    return s

TOUTES = dict(menu_b=-17, menu_c=-16.5, combat_c=-15.5, combat_d=-15.5, combat_e=-15.5)
CHANT = {"ocarina", "kalimba", "clarinette", "flute", "violon", "accordeon", "flutiau", "cuivres", "trompette", "sax", "violons", "flute_pan", "choeur", "hommes", "cors", "trompettes", "violon_seul", "steel", "shaku"}
def controle(n):
    """Longueurs, tessitures, frottements d'un demi-ton tenus entre un chant et le reste."""
    s = globals()[n](); fin = s.mes * 4; pb = []; print(n, f"{fin * 60 / s.bpm:.1f} s, {sum(len(p['notes']) for p in s.pistes.values())} notes, {len(s.pistes)} pistes")
    for k, p in s.pistes.items():
        if not p["notes"]: pb.append(f"{k} vide"); continue
        t1 = max(x[0] for x in p["notes"]); t0 = min(x[0] for x in p["notes"])
        if t1 >= fin or t0 < 0: pb.append(f"{k} déborde ({t0:.1f}..{t1:.1f})")
        if not p["bat"]: a, b = min(x[1] for x in p["notes"]), max(x[1] for x in p["notes"]); pb += [f"{k} tessiture {a}-{b}"] if a < 26 or b > 108 else []
    tout = [(k, *x[:3]) for k, p in s.pistes.items() if not p["bat"] and p["prog"] not in (116, 47, 117) for x in p["notes"]]
    for k, t, h_, d in tout:
        if k not in CHANT or d < .85: continue
        for k2, t2, h2, d2 in tout:
            if k2 == k and t2 == t: continue
            r_ = min(t + d, t2 + d2) - max(t, t2)
            if r_ >= .8 and (h_ - h2) % 12 in (1, 11) and abs(h_ - h2) < 26: pb.append(f"mesure {int(t // s.tps) + 1} temps {t % s.tps + 1:.1f}: {k} {h_} contre {k2} {h2} ({r_:.1f} t)")
    [print("   ", x) for x in dict.fromkeys(pb)]
def faire(n): globals()[n]().mixe(TOUTES[n]); return n
if __name__ == "__main__":
    noms = [a for a in sys.argv[1:] if a in TOUTES] or list(TOUTES)
    if "--controle" in sys.argv: [controle(n) for n in noms]; sys.exit()
    from multiprocessing import Pool
    with Pool(2) as p: p.map(faire, noms, 1)
