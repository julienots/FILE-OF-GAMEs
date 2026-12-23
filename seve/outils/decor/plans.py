"""Plans des arènes : moitié gauche dessinée ici, moitié droite en miroir.
. sol  # rocher  b haie  s souche  r rondin  ~ eau  g hautes herbes  c cosse
A arbre  S source  1 départ  E entrée des Secs"""
import os, sys, numpy as np
from collections import deque
RACINE = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
P = {}
P["clairiere"] = """
.....ggg.....bb.....
.....ggg.....bb...gg
..##......c..bb...gg
..###...........####
...##...bbb.....####
........bbbgg.......
.....s...bbgg.......
1...............##..
......##........##gg
......##..ggg.....gg
1..AA.....g~~......S
...AA......~~g.....S
......bb...~~g....gg
......bb...ggg..##gg
1...............##..
.....s...##.........
.......####.....rrr.
..bb...###......rrr.
..bbb........bb.....
....b...c....bbbgg..
....gg.......bbbgg##
....gg...c........##
"""
P["automne"] = """
....gg....##........
....gg....##...c..ss
..........##......ss
..bbb........rrr....
..bbb..s.....rrr..gg
.......s..........gg
.......gg..bb.......
1......gg..bbb..##..
.....##.....bb..##..
.....##..........s..
1..AA....gg........S
...AA....ggs.......S
.........##......ggg
.....bb..##..bb..ggg
1....bb......bb.....
.....................
...s...rrr.......##.
.......rrr..gg...##.
..##........ggg.....
..###...c.....bb....
...##.........bb..bb
.....ggg...c......bb
"""
P["marais"] = """
...ggg.........gg...
...ggg...~~~...gg...
.......~~~~~~......c
..##...~~~~~~...bb..
..##....~~~.....bb..
................bb..
......bb..gg........
1.....bb..ggg..~~~..
.............~~~~~..
........s....~~~~...
1..AA...s..........S
...AA......gg......S
......~~...gg......g
......~~~.......s.gg
1......~~...##....gg
...........###......
...s.......##....~~~
...c..gg.........~~~
..bb..ggg..c.bb...~~
..bbb........bbb....
...bb...~~~...bb..g.
........~~~......ggg
"""
P["givre"] = """
......##......ggg...
......##..c...ggg.##
..gg..............##
..gg...ss..bbb....##
.......ss..bbb......
...##........b...gg.
...##....~~......gg.
1........~~~...##...
.......s.~~~...###..
.......s..~~....##..
1..AA..............S
...AA...gg..rr.....S
........gg..rr......
.............r..ggg.
1...##..........ggg.
....##.....bb.......
..ss....#..bb...~~~~
..ss...###......~~~~
.......###..gg....~~
....c.......gg......
..ggg...bbb....ss...
..ggg...bbb..c.ss..#
"""
P["chene"] = """
E.........gg.......E
....##....gg....c...
....###.............
.....##...bbb.......
..gg......bbb.......
..gg................
......ss.......gg...
.bb...ss...~~..gg...
.bb.......~~~.......
..........~~......gg
E..................A
E..................A
..gg...##...........
..gg...###..........
........##..ss......
..s.........ss..1...
..s..gg.........1...
.....gg..bb......gg.
.........bbb.....gg.
..##.....bbb........
..###.c.......rrr...
E..............rr..E
"""
def grille(i):
    g = [list((l + "." * 20)[:20]) for l in P[i].strip("\n").split("\n")]
    assert len(g) == 22, (i, len(g))
    return g
def complete(i):
    """Plan entier ; les recoins trop étroits (moins de 2 cases) sont absorbés par l'obstacle voisin."""
    g = _brut(i); a = np.array([list(l) for l in g])
    for _ in range(3):
        ok = ~np.isin(a, list("#bsr~ABS")); large = np.zeros_like(ok)
        for r in range(21):
            for c in range(39):
                if ok[r:r+2, c:c+2].all(): large[r:r+2, c:c+2] = True
        vu = _remplit(large, tuple(np.argwhere(a == "1")[0])); b = a.copy()
        for r, c in np.argwhere(ok & ~vu):
            v = [a[x, y] for x, y in ((r-1,c),(r+1,c),(r,c-1),(r,c+1)) if 0 <= x < 22 and 0 <= y < 40 and a[x, y] in "#bs~"]
            if v and a[r, c] not in "1c2E": b[r, c] = sorted(v)[0]
        if (b == a).all(): break
        a = b
    return ["".join(l) for l in a]
def _remplit(ok, d):
    q = deque([d]); vu = np.zeros_like(ok); vu[d] = True
    while q:
        r, c = q.popleft()
        for x, y in ((r,c+1),(r+1,c),(r,c-1),(r-1,c)):
            if 0 <= x < 22 and 0 <= y < 40 and ok[x, y] and not vu[x, y]: vu[x, y] = True; q.append((x, y))
    return vu
def _brut(i):
    return ["".join(l + [{"1": "2"}.get(c, "B" if c == "A" and i != "chene" else c) for c in l[::-1]]) for l in grille(i)]
def cellules(i, car):
    return [(c - 19.5, r - 10.5) for r, l in enumerate(complete(i)) for c, k in enumerate(l) if k in car]
if __name__ == "__main__":
    for i in P:
        g = complete(i); open(f"{RACINE}/data/arenes/{i}.txt", "w").write("\n".join(g) + "\n")
        a = np.array([list(l) for l in g]); obs = np.isin(a, list("#bsr~ABS")); ok = ~obs
        # accessibilité avec un passage de 2 cases
        deux = np.zeros_like(ok); 
        for r in range(21):
            for c in range(39):
                if ok[r:r+2, c:c+2].all(): deux[r:r+2, c:c+2] = True
        q = deque([tuple(np.argwhere(np.isin(a, ["1"]))[0])]); vu = np.zeros_like(ok); vu[q[0]] = True
        while q:
            r, c = q.popleft()
            for dr, dc in ((0,1),(1,0),(0,-1),(-1,0)):
                x, y = r+dr, c+dc
                if 0 <= x < 22 and 0 <= y < 40 and deux[x, y] and not vu[x, y]: vu[x, y] = True; q.append((x, y))
        print(i, f"obstacles {obs.mean():.0%} herbe {(a=='g').mean():.0%} cosses {(a=='c').sum()} libre non atteint {(ok & ~vu).sum()}")
        for r, c in np.argwhere(ok & ~vu)[:6]: print("   ", r, c)
