"""Musiques de Sève 3.0, « Tous ensemble » : le salon où l'on attend ses amis, et le combat des mythiques.
Usage : musiques_v3.py [salon combat_f] ; --controle relit les partitions sans rien rendre.
Même atelier que musiques_v2.py (Piece, tension), mêmes bus et mêmes niveaux."""
import sys, numpy as np, base, musiques_v2 as v2
from base import *
from musiques_v2 import Piece, acc, tension

def salon():
    """« On n'attend plus que toi » : 4/4 à 118, fa majeur, un rien balancé. Quelqu'un siffle en tapotant la table ; les amis arrivent un par un, chacun son instrument."""
    s = Piece("salon", 118, 44, swing=.2); s.nu = [(0, .86), (4, .94), (12, 1), (20, .92), (27, .98), (28, .84), (35.5, 1.06), (36, 1.06), (42.5, 1.04), (44, .86)]
    A = acc("F Dm7 Bbadd9 Csus:2 C:2 F/A Dm7 Gm7:2 C7:2 F"); B = acc("Bb C Am7 Dm7 Gm7 Bbm6 F/C Csus:2 C7:2"); C = acc("F/C Gm/C F/C Bb/C Dm7 Gm7 Csus C7"); I = acc("F Dm7 Bbadd9 Csus:2 C7:2"); Z = A[:9] + [(28.0, 2.0, 5, [5, 9, 0]), (30.0, 2.0, 0, [0, 4, 7, 10])]
    s.pi("sifflet", 78, -19.5, .05, .42, 350, souffle=True, hum=.011); s.pi("kalimba", 108, -21, -.22, .32, 170); s.pi("accordeon", 21, -19.5, .28, .28, 190, 8500, hum=.009); s.pi("clarinette", 71, -19.5, -.18, .36, 160, souffle=True, hum=.011); s.pi("marimba", 12, -20.5, -.4, .3, 150); s.pi("sourdine", 59, -20.5, .22, .34, 220, hum=.009); s.pi("violon", 40, -23, .15, .45, 220, souffle=True, hum=.011); s.pi("ukulele", 24, -24, .4, .18, 200, hum=.007); s.pi("guitare", 25, -26.5, -.45, .16, 180, hum=.007); s.pi("contrebasse", 32, -19.5, 0, .08, 45, 5000); s.pi("pizz", 45, -23.5, .35, .34, 130); s.pi("glock", 9, -30.5, .3, .6, 500); s.pi("vibra", 11, -25.5, -.3, .5, 200); s.pi("cordes", 48, -25.5, 0, .5, 180, 8000); s.pi("tuba", 58, -25, 0, .12, 45, 2500)
    s.pi("balais", 40, niv=-24, pan=-.12, rev=.16, bas=60, haut=11000, bat=True); s.pi("table", niv=-25.5, pan=.32, rev=.26, bas=250, haut=9000, bat=True); s.pi("mains", niv=-27, pan=.1, rev=.24, bas=200, bat=True); s.pi("grains", niv=-32, pan=-.35, rev=.12, bas=2500, bat=True)
    # le refrain : on frappe deux fois à la porte, puis on monte
    a1 = "C5/.5 C5/.5 F5/.5 A5/1 G5/.5 F5/1 | 'A5/1.5 F5/.5 D5/1 r/1 | D5/.5 D5/.5 F5/.5 Bb5/1 A5/.5 F5/1 | 'G5/2.5 r/.5 C5/.5 D5/.5 |"
    a2 = "C5/.5 C5/.5 F5/.5 A5/1 C6/.5 !D6/1 | C6/1.5 A5/.5 F5/1 r/1 | Bb5/.5 Bb5/.5 A5/.5 G5/1 A5/.5 G5/.5 E5/.5 | ^F5/2 r/2"
    b = "D5/1.5 C5/.5 D5/1 F5/1 | 'E5/1.5 D5/.5 E5/1 G5/1 | 'C6/2 A5/1 G5/1 | A5/3 r/1 | Bb5/1.5 A5/.5 Bb5/1 D6/1 | Db6/2 Bb5/1 G5/1 | A5/1.5 C6/.5 F5/1 A5/1 | G5/1.5 r/.5 G5/.5 G5/.5 G5/.5 G5/.5"
    s.chant("sifflet", 4, a1 + a2, v=90); s.chant("kalimba", 0, "C5/.5 C5/.5 r/3 | r/2 F5/.5 A5/.5 D5/1 | D5/.5 D5/.5 r/3 | r/2 G5/.5 G5/.5 C6/1", v=86)
    s.chant("accordeon", 12, a1 + a2, v=92, leg=.86); s.chant("sifflet", 12, "r/3 F5/.5 G5/.5 | A5/2 r/2 | r/3 F5/.5 A5/.5 | C6/2.5 r/1.5 | r/3 A5/.5 Bb5/.5 | A5/2 r/2 | r/4 | r/2 C6/.5 C6/.5 F6/1", v=74); s.chant("glock", 12, a1 + a2, tr=12, v=62, leg=.6)
    s.chant("clarinette", 12, "A4/3 G4/1 | F4/4 | F4/3 A4/1 | G4/2 E4/2 | C5/3 A4/1 | A4/4 | D5/2 C5/1 Bb4/1 | A4/2 r/2", v=76)
    s.chant("clarinette", 20, b, tr=0, v=94, leg=1.0); s.chant("violon", 24, "D5/4 | F5/2 Db5/2 | F5/2 C5/2 | F5/2 E5/2", v=84, leg=1.0); s.chant("vibra", 20, "r/2 Bb5/.5 D6/.5 F5/1 | r/2 C6/.5 E6/.5 G5/1 | r/2 E6/.5 C6/.5 A5/1 | r/2 A5/.5 C6/.5 D6/1 | r/2 D6/.5 Bb5/.5 G5/1 | r/2 G6/.5 Db6/.5 Bb5/1 | r/2 C6/.5 F6/.5 A5/1 | r/4", v=72)
    # les amis arrivent : même appel, chaque fois un instrument de plus et un cran plus haut
    s.chant("marimba", 28, "C5/.5 C5/.5 F5/.5 !A5/1 r/1.5 | r/4 | C5/.5 C5/.5 F5/.5 !A5/1 r/1.5 | r/4 | D5/.5 D5/.5 F5/.5 !A5/1 G5/.5 F5/1 | Bb5/.5 A5/.5 G5/.5 !D6/1 Bb5/.5 G5/1 | C5/.5 D5/.5 F5/.5 G5/.5 C6/.5 G5/.5 F5/.5 D5/.5 | C5/.5 E5/.5 G5/.5 Bb5/.5 C6/.5 Bb5/.5 G5/.5 E5/.5", v=96, leg=.6)
    s.chant("sourdine", 29, "D5/.5 D5/.5 G5/.5 !Bb5/1 r/1.5 | r/4 | D5/.5 D5/.5 G5/.5 !Bb5/1 r/1.5 | r/4 | D5/.5 D5/.5 G5/.5 Bb5/1 A5/.5 G5/1 | 'G5/2 F5/1 G5/1 | Bb5/1 C6/1 !C6/1.5 r/.5", v=94, leg=.8)
    s.chant("accordeon", 30, "r/2.5 C6/.5 C6/.5 F5/.5 | 'Bb5/1.5 r/2.5 | A5/2 F5/2 | Bb5/2 D6/2 | C6/3 D6/1 | C6/1 D6/1 !E6/1.5 r/.5", v=88, leg=.85); s.chant("clarinette", 32, "r/2.5 A5/.5 A5/.5 D6/.5 | Bb5/2 G5/1 Bb5/1 | F5/2 G5/2 | E5/1 G5/1 !Bb5/1.5 r/.5", v=86)
    s.chant("sifflet", 36, a1 + a2, v=96); s.chant("violon", 36, a1 + a2, v=88, leg=.9); s.chant("sourdine", 36, a1 + a2, tr=-12, v=84, leg=.82); s.chant("glock", 36, a1 + a2, tr=12, v=66, leg=.6)
    s.chant("accordeon", 36, "r/3 A5/.5 C6/.5 | D6/2 A5/1 F5/1 | D6/3 Bb5/1 | C6/2 E5/1 G5/1 | F6/3 C6/1 | D6/2 A5/1 F5/1 | D6/2 E6/1 C6/1 | A5/2 r/2", v=78, leg=.95); s.chant("clarinette", 36, "C5/3 A4/1 | A4/2 F4/2 | Bb4/3 D5/1 | C5/2 E5/2 | F5/3 F5/1 | F5/2 D5/2 | D5/2 C5/1 Bb4/1 | A4/1.5 r/2.5", v=78)
    s.chant("marimba", 43, "r/2 C5/.5 E5/.5 G5/.5 Bb5/.5", v=80, leg=.6)
    # toc toc : la table répond au refrain
    for m, gr in ((0, I), (4, A), (12, A), (20, B), (36, Z)):
        s.gratte("ukulele", m, gr, "5...6.4...6.5.46" if m else "5...4.4.5...4.46", 64, 84, .34, .013)
        if m != 20: s.basse("contrebasse", m, gr, [(0, "R", 1.2), (1.5, "5", .4), (2, "R", .9), (3.5, "a", .4)] if m else [(0, "R", 1.4), (2.5, "5", .5)], 38, 94)
    s.basse("contrebasse", 20, B, [(0, "R", 1.8), (2, "5", .9), (3, "8", .8)], 38, 86); s.chant("contrebasse", 28, " | ".join(["C3/.5 r/.5 C3/.5 r/.5 C3/.5 r/.5 C3/.5 G2/.5"] * 4 + ["D3/.5 r/.5 D3/.5 r/.5 A2/.5 r/.5 D3/.5 F#2/.5", "G2/.5 r/.5 G2/.5 r/.5 D3/.5 r/.5 G2/.5 B2/.5", "C3/.5 C3/.5 C3/.5 C3/.5 C3/.5 C3/.5 C3/.5 C3/.5", "C3/.5 C3/.5 D3/.5 D3/.5 !E3/1.5 r/.5"]), v=96, leg=.8)
    s.gratte("guitare", 12, A, "..6...7...6...7.", 60, 78, .16, .009); s.gratte("guitare", 28, C, "5.5.6.5.5.5.6.56", 60, 80, .14, .008); s.gratte("guitare", 36, Z, "..6...7...6...76", 62, 84, .16, .009); s.basse("tuba", 36, Z, [(0, "R", .8), (2, "5", .7)], 38, 92)
    s.arp("kalimba", 4, A, "..1.2...3...2.1.", 66, 58, .4); s.arp("kalimba", 20, B, "0.1.2.3.2.1.2.1.", 62, 66, .5); s.arp("pizz", 12, A, "....2.....2.1...", 62, 80, .2); s.arp("pizz", 28, C, "0...1...2...1.2.", 60, 82, .2); s.arp("pizz", 36, Z, "0.1.2...3.2.1...", 62, 78, .2)
    s.nappe("cordes", 20, B, 62, 66); s.nappe("cordes", 32, C[4:], 64, 78); s.nappe("cordes", 36, A[:9], 65, 74)
    toc = "..........77...."  # deux coups secs
    for m in (1, 3, 5, 7, 9, 11, 13, 15, 17, 21, 23, 25): s.drum("table", m, 1, "............78..", 76, .85); s.drum("table", m, 1, "............78..", 77, .5)
    for m in (0, 2): s.drum("table", m, 1, "7.7.............", 77, .8)
    s.drum("table", 0, 4, "5...4...5...4...", 75, .5); s.drum("table", 4, 16, "..4...5...4...5.", 77, .5); s.drum("table", 28, 8, "6.7.....6.7.....", 76, .7)
    for m in (3, 11, 19, 27, 31): s.drum("table", m, 1, "..................6543..", 76, .75)  # les doigts qui roulent sur la table
    s.drum("balais", 4, 40, "7.......6..5....", 36, .75); s.drum("balais", 4, 40, "....6.......6..3", 38, .62); s.drum("balais", 4, 40, "5.4.6.4.5.4.6.4.", 42, .55); s.drum("balais", 28, 8, "6...6...6...6...", 36, .7); s.drum("balais", 20, 8, "5...4.4.5...4.4.", 51, .45)
    s.drum("grains", 0, 44, "3.5.3.5.3.5.3.53", 70, .7); s.drum("grains", 36, 8, "..6...6...6...6.", 54, .6); s.drum("mains", 12, 8, "....6.......6...", 39, .7); s.drum("mains", 28, 6, "..........7.7...", 39, .7); s.drum("mains", 34, 2, "7...7...7...7...", 39, .75); s.drum("mains", 36, 8, "....7.......7..5", 39, .75)
    s.drum("balais", 35, 1, "4.4.5.5.66677788", 38, .7); s.drum("balais", 11, 1, "............5.67", 45, .7); s.drum("balais", 19, 1, "..........5.6.76", 45, .7); s.drum("table", 35, 1, "........7.7.8...", 76, .8)
    for m in (12, 36): s.drum("balais", m, 1, "6...............", 49, .7)
    return s

def combat_f():
    """« Feu, givre et abîme » : 4/4 à 146, sol mineur, ostinato 3+3+2. Le loup aux cors, l'abysse aux voix d'hommes, le feu aux trompettes, puis le même thème en sol majeur, tous ensemble."""
    s = Piece("combat_f", 146, 52); s.nu = [(0, .88), (4, .95), (12, 1), (20, .84), (27, .92), (28, .86), (35.8, 1.05), (36, 1.08), (43.5, 1.06), (44, 1.0), (50, 1.03), (52, .9)]
    I = acc("Gm Gm Eb D"); A = acc("Gm Eb Bb F Gm Eb Cm:2 D:2 Gm"); B = acc("Gm Abmaj7 Gm Ab Cm Dbmaj7 Cm D7"); C = acc("Eb F Gm Gm/Bb Eb F A7/C# D7"); D = acc("G C D Bm7 Em C Am7:2 D7:2 G"); E = acc("Eb F Gm Bb/D Eb F Dsus D7")
    s.pi("ostinato", 48, -21.5, -.28, .18, 120, 11000, hum=.004); s.pi("mordant", 45, -24, -.35, .2, 160, hum=.004); s.pi("violoncelles", 48, -22, .3, .18, 60, 8000, hum=.005); s.pi("contrebasse", 43, -20.5, .05, .1, 42, 4500, hum=.005); s.pi("cors", 60, -16.5, -.15, .4, 110, souffle=True, hum=.008); s.pi("trompettes", 61, -16, .16, .32, 150, hum=.006); s.pi("violons", 48, -17, -.05, .4, 220, souffle=True, hum=.008); s.pi("hommes", 53, -18, 0, .45, 90, 6000, hum=.012); s.pi("choeur", 52, -17.5, 0, .5, 170, 8000, souffle=True, hum=.01); s.pi("accords", 52, -26, 0, .5, 160, 6000, hum=.012); s.pi("tremolo", 44, -26.5, .25, .4, 250); s.pi("trombones", 57, -20, -.2, .28, 60, 5000, hum=.007); s.pi("tuba", 58, -24, 0, .2, 42, 3000); s.pi("harpe", 46, -23.5, .42, .45, 150); s.pi("celesta", 8, -27, -.4, .6, 300); s.pi("shaku", 77, -22, .3, .55, 280, souffle=True, hum=.012); s.pi("cloches", 14, -26, .3, .6, 200); s.pi("piccolo", 72, -26.5, .2, .4, 500); s.pi("guitare", 29, -26, .35, .1, 90, 4200, hum=.005); s.pi("violoncelle_seul", 42, -20, -.25, .4, 80, souffle=True, hum=.01)
    s.pi("taiko", 116, -18.5, 0, .25, 45, 9000, hum=.005); s.pi("timbales", 47, -22.5, .1, .35, 45, hum=.005); s.pi("caisse", niv=-24.5, pan=-.1, rev=.25, bas=150, bat=True, hum=.004); s.pi("metal", niv=-26.5, pan=.25, rev=.25, bas=1500, bat=True); s.pi("kit", niv=-24, pan=0, rev=.12, bas=45, bat=True, hum=.004)
    a = "G4/1.5 A4/.5 Bb4/.5 !D5/1.5 | !G5/2 F5/.5 Eb5/.5 D5/.5 C5/.5 | D5/1.5 Eb5/.5 F5/.5 !Bb5/1.5 | A5/2 r/.5 F5/.5 G5/.5 A5/.5 | !Bb5/1.5 A5/.5 G5/.5 !D5/1.5 | Eb5/1.5 F5/.5 G5/.5 !Bb5/1.5 | !C6/1 Bb5/.5 A5/.5 F#5/1 A5/1 | !G5/3 r/1"
    maj = "G4/1.5 A4/.5 B4/.5 !D5/1.5 | !G5/2 F#5/.5 E5/.5 D5/.5 C5/.5 | D5/1.5 E5/.5 F#5/.5 !A5/1.5 | B5/2 r/.5 F#5/.5 G5/.5 A5/.5 | !B5/1.5 A5/.5 G5/.5 !E5/1.5 | E5/1.5 F#5/.5 G5/.5 !C6/1.5 | !D6/1 C6/.5 B5/.5 A5/1 F#5/1 | !G5/3 r/1"
    # le loup : hurlement au loin, puis le thème aux cors
    s.chant("shaku", 0, "r/4 | r/1 D5/1 'G5/2 | 'Bb5/2 C6/1 Bb5/1 | A5/2 F#5/2", v=92, leg=1.0); s.chant("hommes", 0, "G3/4 | G3/4 | G3/4 | F#3/3 r/1", v=88, leg=1.0)
    s.chant("cors", 4, a, v=102, leg=.98); s.chant("violoncelles", 4, a, tr=-12, v=82)
    s.chant("violons", 12, a, v=100); s.chant("violons", 12, a, tr=12, v=88); s.chant("trompettes", 12, a, v=92, leg=.88); s.chant("cors", 12, "D5/4 | Bb4/4 | F4/2 Bb4/2 | C5/4 | D5/4 | Bb4/2 Eb5/2 | Eb5/2 D5/2 | Bb4/3 r/1", v=74); s.chant("hommes", 12, "G3/4 | Eb4/4 | D4/4 | C4/4 | G3/4 | Eb4/4 | C4/2 D4/2 | G3/3 r/1", v=88, leg=1.0)
    # l'abysse : tout ralentit, l'eau tourne
    b = "D5/2 Eb5/1 D5/1 | C5/2 Eb5/1 G5/1 | D5/2 Bb4/1 D5/1 | Eb5/3 C5/1 | G5/2 Ab5/1 G5/1 | F5/2 Ab5/1 C6/1 | G5/2 Eb5/1 G5/1 | F#5/2 A5/1 F#5/1"
    s.chant("hommes", 20, b, tr=-12, v=104, leg=1.02); s.chant("violoncelle_seul", 20, b, tr=-12, v=92, leg=1.0); s.chant("choeur", 24, b[b.index("G5/2 Ab5"):], v=88, leg=1.02); s.chant("celesta", 20, "r/2 D6/.5 Eb6/.5 D6/1 | r/2 G6/.5 Eb6/.5 C6/1 | r/2 D6/.5 Bb5/.5 G5/1 | r/2 C6/.5 Eb6/.5 Ab5/1 | r/2 G6/.5 Ab6/.5 G6/1 | r/2 C6/.5 Ab5/.5 F5/1 | r/2 Eb6/.5 G6/.5 C6/1 | r/2 A5/.5 C6/.5 F#5/1", v=74)
    s.chant("trombones", 20, "G2/3 r/1 | Ab2/3 r/1 | G2/3 r/1 | Ab2/3 r/1 | C3/3 r/1 | Db3/3 r/1 | C3/3 r/1 | D3/2 !D3/1 !D3/1", v=98)
    s.arp("harpe", 20, B, "012345432123454321012345", 50, 74, .5, 1 / 6)
    # le feu : appels de trompettes qui grimpent, chaque marche plus haute
    f = "!G4/.5 Bb4/.5 !Eb5/1.5 D5/.5 Eb5/.5 F5/.5 | !A4/.5 C5/.5 !F5/1.5 Eb5/.5 F5/.5 G5/.5 | !Bb4/.5 D5/.5 !G5/1.5 F5/.5 G5/.5 A5/.5 | !Bb5/2 A5/.5 G5/.5 F5/.5 D5/.5 | !Bb4/.5 Eb5/.5 !G5/1.5 F5/.5 G5/.5 Bb5/.5 | !C5/.5 F5/.5 !A5/1.5 G5/.5 A5/.5 C6/.5 | !C#6/1.5 A5/.5 E5/1 G5/1 | !F#5/.5 !F#5/.5 !A5/.5 !A5/.5 !D6/2"
    s.chant("trompettes", 28, f, v=100, leg=.82); s.chant("violons", 32, " | ".join(f.split("|")[4:]), v=94); s.chant("piccolo", 32, " | ".join(f.split("|")[4:]), tr=12, v=74); s.chant("cors", 28, "Bb4/4 | C5/4 | D5/4 | D5/2 Bb4/2 | Eb5/4 | F5/4 | E5/2 G5/2 | F#5/2 A5/2", v=92); s.chant("choeur", 32, "G5/4 | A5/4 | A5/2 G5/2 | F#5/2 A5/2", v=92, leg=1.0)
    # tous ensemble : le thème du loup en majeur
    s.chant("violons", 36, maj, tr=12, v=100); s.chant("violons", 36, maj, v=98); s.chant("trompettes", 36, maj, v=104, leg=.9); s.chant("cors", 36, maj, tr=-12 + 12, v=92); s.chant("choeur", 36, maj, v=102, leg=1.0); s.chant("hommes", 36, maj, tr=-12, v=96, leg=1.0); s.chant("piccolo", 36, maj, tr=12, v=76); s.chant("trombones", 36, "G3/4 | E3/4 | F#3/4 | B3/2 D3/2 | E3/4 | C4/4 | A3/2 D3/2 | G3/2 !D3/1 !G2/1", v=96)
    e = "G5/1.5 F5/.5 G5/.5 !Bb5/1.5 | A5/1.5 G5/.5 A5/.5 !C6/1.5 | !D6/2 Bb5/1 G5/1 | F5/1.5 G5/.5 Bb5/.5 !D6/1.5 | !Eb6/2 D6/.5 C6/.5 Bb5/.5 G5/.5 | C6/1.5 A5/.5 F5/.5 !A5/1.5 | G5/1 A5/1 !D6/2 | C6/1 A5/.5 F#5/.5 D5/2"
    s.chant("violons", 44, e, v=102); s.chant("violons", 44, e, tr=12, v=92); s.chant("piccolo", 48, " | ".join(e.split("|")[4:]), tr=12, v=74); s.chant("choeur", 44, "Bb5/4 | A5/4 | Bb5/4 | F5/4 | G5/4 | A5/4 | G5/2 A5/2 | F#5/3 r/1", v=92, leg=1.0); s.chant("cors", 44, "Eb5/4 | F5/4 | D5/2 G5/2 | F5/2 Bb4/2 | Eb5/4 | F5/2 C5/2 | D5/4 | D5/2 A4/2", v=76); s.chant("trompettes", 44, "r/2 !Eb5/.5 !G5/.5 !Bb5/1 | r/2 !F5/.5 !A5/.5 !C6/1 | r/4 | r/2 !F5/.5 !Bb5/.5 !D6/1 | r/2 !G5/.5 !Bb5/.5 !Eb6/1 | r/2 !A5/.5 !C6/.5 !F5/1 | !D5/.5 !D5/.5 r/1 !D5/.5 !G5/.5 !A5/1 | !A5/2 r/2", v=94, leg=.8); s.chant("hommes", 44, "Eb4/4 | F4/4 | G4/4 | D4/4 | Eb4/4 | F4/4 | D4/4 | D4/2 r/2", v=92, leg=1.0); s.chant("trombones", 44, "Eb3/3 r/1 | F3/3 r/1 | G3/3 r/1 | D3/3 r/1 | Eb3/3 r/1 | F3/3 r/1 | !D3/.5 !D3/.5 r/1 !D3/.5 !D3/.5 r/1 | D3/3 r/1", v=98)
    motif = "0.0100200010200."  # 3+3+2 en doubles, sans un trou de trop
    m332 = [(0, "R", .5), (.75, "R", .3), (1.5, "R", .4), (2, "R", .5), (2.75, "R", .3), (3.5, "a", .4)]
    for m, gr in ((0, I), (4, A), (12, A), (28, C), (36, D), (44, E)):
        p = {0: "0..0..0.0..0..0.", 28: "0010200110201020"}.get(m, "0.01002.0.01002."); s.arp("ostinato", m, gr, p, 62, 96, .15); s.arp("mordant", m, gr, p, 62, 90, .15)
        if m != 4: s.basse("violoncelles", m, gr, [(0, "R", .33), (.75, "R", .3), (1.5, "8", .33), (2, "R", .33), (2.75, "R", .3), (3.5, "5", .33)], 48, 94)
        s.basse("contrebasse", m, gr, m332, 36, 102)
        if m >= 12: s.basse("tuba", m, gr, [(0, "R", 1.2), (2, "R", .8)], 36, 100)
        if m >= 28 or m == 12:
            for t, du, b_, sons in gr:
                F = 40 + (b_ - 40) % 12; s.pistes["guitare"]["notes"] += [[m * 4 + t + x, n, l, 96 if x in (0, 1.5) else 84] for x, l in ((0, .6), (.75, .25), (1.5, .4), (2, .6), (2.75, .25), (3.5, .4)) if x < du for n in (F, F + (7 if (b_ + 7) % 12 in sons else 12))]
    s.basse("contrebasse", 20, B, [(0, "R", 1.8), (2, "R", 1.6)], 36, 94); s.arp("violoncelles", 20, B, "0...0...1...0...", 50, 84, .4)
    s.nappe("accords", 0, I, 60, 76); s.nappe("accords", 12, A, 62, 78); s.nappe("accords", 20, B, 58, 74); s.nappe("accords", 28, C, 62, 84); s.nappe("accords", 36, D, 64, 90); s.nappe("accords", 44, E, 63, 84); s.nappe("tremolo", 0, I, 72, 66); s.nappe("tremolo", 12, A, 74, 74); s.nappe("tremolo", 20, B, 70, 70); s.nappe("tremolo", 28, C, 74, 88); s.nappe("tremolo", 36, D, 76, 88); s.nappe("tremolo", 44, E, 74, 84)
    s.arp("harpe", 36, D, "0123454321234543", 60, 76, .5); s.pistes["cloches"]["notes"] += [[m * 4, n, 3, 94] for m, n in ((0, 55), (12, 55), (20, 55), (24, 60), (36, 67), (40, 64), (44, 63), (50, 62))]
    s.drum("taiko", 0, 4, "9.....7.....8...", 43, .92); s.drum("taiko", 4, 16, "9..7..8.9..7..86", 43, .95); s.drum("taiko", 4, 16, "....6......6..67", 55, .8); s.drum("taiko", 20, 8, "9.......6.......", 41, .95); s.drum("taiko", 28, 8, "8..6..8.8..6..88", 43, .92); s.drum("taiko", 36, 14, "9..7.68.9..7.688", 43, .97); s.drum("taiko", 36, 14, "..5.7..5.55.7.65", 55, .82)
    s.drum("timbales", 0, 4, "8.......6.......", 43, .9); s.drum("timbales", 20, 8, "7...............", 43, .85); s.drum("timbales", 27, 1, "3344445555666778", 38, .95); s.drum("timbales", 34, 1, "5.5.6.6.6.6.7.7.", 45, .9); s.drum("timbales", 35, 1, "8.8.8.8.77778899", 38, .95); s.drum("timbales", 36, 8, "8.....7.8.......", 43, .9); s.drum("timbales", 50, 2, "8.8...8.8.......", 38, .9)
    s.drum("caisse", 4, 8, "....6..3....6.33", 38, .7); s.drum("caisse", 12, 8, "3.427.323.427.33", 38, .72); s.drum("caisse", 28, 8, "3344344533453456", 38, .6); s.drum("caisse", 36, 14, "4.537.434.537.45", 38, .76)
    s.drum("kit", 12, 8, "8..6..7.8..6....", 36, .8); s.drum("kit", 28, 8, "8...8...8...8...", 36, .78); s.drum("kit", 36, 14, "8..7..8.8..7..6.", 36, .85); s.drum("kit", 36, 14, "....8.......8...", 40, .6)
    s.drum("metal", 4, 16, "6..5..5.6..5..5.", 54, .55); s.drum("metal", 28, 8, "5.5.6.5.5.5.6.5.", 42, .6); s.drum("metal", 36, 14, "6.4.6.4.6.4.6.46", 51, .62); s.drum("metal", 20, 8, "4.......3.......", 53, .5)
    for m in (3, 11, 19, 35, 43, 51): s.drum("taiko", m, 1, "....6.6.77788899", 55, .85); s.drum("caisse", m, 1, "..........556678", 38, .75)
    for m in (4, 12, 28, 36, 44): s.drum("metal", m, 1, "8...............", 49, .85)
    s.drum("metal", 20, 1, "6...............", 49, .55); s.drum("metal", 40, 1, "7...............", 57, .7)
    tension(s, "9.79.79.9.79.798", "..8..8..8.8..88.", "4344434443444345", "7565756575657565"); s.drum("t_kit", 0, 52, "8..8..8.8..8..8.", 41, .75); s.drum("t_kit", 0, 52, "....8.......8...", 39, .55); s.drum("t_haut", 0, 52, "6..5..5.6..5..5.", 53, .5)
    return s

TOUTES = {"salon": -16.5, "combat_f": -15.5}
v2.CHANT |= {"sifflet", "accordeon", "marimba", "sourdine", "violon", "cors", "trompettes", "hommes", "violoncelle_seul", "shaku"}; v2.salon = salon; v2.combat_f = combat_f
def faire(n): globals()[n]().mixe(TOUTES[n]); return n
if __name__ == "__main__":
    noms = [a for a in sys.argv[1:] if a in TOUTES] or list(TOUTES)
    for n in noms: v2.controle(n) if "--controle" in sys.argv else faire(n)
