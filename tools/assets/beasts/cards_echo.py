import numpy as np
from build import Cards
from strands import *
CELL = [(0, .19), (.19, .38), (.38, .57), (.57, .76), (.76, 1.)]
def card_img(W, H):
    s = Sheet(W, H, '1d1a12')
    s.strands(*CELL[0], 46, .030, ('2f3a1c', '1d2612', '4b5128', '3a3018'), 1, .10, rough=.4, leaf=.6, root=.12)
    s.strands(*CELL[1], 34, .045, ('26301a', '3e4622', '1a2010', '54502c'), 2, .13, .9, (.35, 1.), rough=.4, leaf=.9, root=.10)
    s.strands(*CELL[2], 95, .014, ('17110c', '2c2118', '43352a', '0f0b08'), 3, .06, clump=.65, rough=.5, root=.6)
    s.strands(*CELL[3], 70, .013, ('17110c', '33271c', '4d3e30'), 4, .09, .9, (.4, 1.), clump=.35, rough=.5, root=.5)
    s.tatter(*CELL[4], ('2c2623', '554c45', '5a2624'), 5, .5)
    return s.out()

def cards(H, bi, tips, nb):
    C = Cards(); rng = np.random.RandomState(11); E = .006; uv = lambda i: (CELL[i][0] + E, .01, CELL[i][1] - E, .99)
    body, head = H; bones = body.part.sc.bones
    def wt(h, i):
        w = np.zeros(nb)
        for j, b in enumerate(h.part.sc.bones):
            if b in bi: w[bi[b]] += h.W[i, j]
        return w
    def pick(h, mask, n, sep):
        I = np.flatnonzero(mask); rng.shuffle(I); out = []
        for i in I:
            if all(np.linalg.norm(h.v[i] - h.v[j]) > sep for j in out): out.append(i)
            if len(out) >= n: break
        return out
    # algues des bois : longues, sous les merrains
    ant = head.M['antler'] > .8; v, n = head.v, head.n
    from echo import H as HF
    L_ = HF.local(v); front = (L_[:, 2] < -.055) & (L_[:, 1] < .42)          # rien devant les yeux
    for i in pick(head, ant & ~front & (n[:, 1] < -.35) & (np.abs(v[:, 0]) > .05), 40, .050):
        L = rng.uniform(.14, .55); a = rng.rand() * 3.14; hang(C, v[i] + (0, .012, 0), rng.uniform(.09, .17), L, (np.cos(a), 0, np.sin(a)), uv(rng.randint(2)), wt(head, i), (np.cos(a + 1.57), .5, np.sin(a + 1.57)), seg=3)
    # sous le ventre, au bord des plaies : algues et lambeaux
    v, n, hd = body.v, body.n, body.hide; z = v[:, 2]
    for i in pick(body, (n[:, 1] < -.55) & (v[:, 1] > .72) & (z > -.55) & (z < .45), 26, .060):
        a = rng.rand() * 3.14; hang(C, v[i] + (0, .01, 0), rng.uniform(.06, .12), rng.uniform(.10, .30), (np.cos(a), 0, np.sin(a)), uv(rng.choice([0, 1, 3])), wt(body, i), n[i] * (1, .2, 1) + (.01, .3, 0))
    edge = (hd > .35) & (hd < .65) & (v[:, 1] > .5) & (z > -.95)
    for i in pick(body, edge & (n[:, 1] > -.3), 24, .075):
        d = np.cross(n[i], (0, 1, 0)); L = rng.uniform(.05, .13); hang(C, v[i] - n[i] * .004, rng.uniform(.07, .13), L, d, uv(4 if rng.rand() < .75 else 3), wt(body, i), n[i], n[i] * .22 + np.array((0, -1, 0)), seg=2)
    # crinière détrempée : nuque, garrot, échine, fanon
    for i in pick(body, (hd > .8) & (n[:, 1] > .45) & (z < .22) & (np.abs(v[:, 0]) < .08) & (v[:, 1] > 1.1), 66, .034):
        s = np.sign(v[i, 0] + rng.normal(0, .02)); lay(C, v[i] - n[i] * .003, n[i], np.array((s * 1.1, -.5, .55)), rng.uniform(.06, .10), rng.uniform(.12, .22), uv(2 if rng.rand() < .7 else 3), wt(body, i), .35, .38, 3)
    for i in pick(body, (hd > .8) & (n[:, 1] < -.35) & (z < -.45) & (v[:, 1] > .85), 26, .045):
        hang(C, v[i] + (0, .006, 0), rng.uniform(.06, .10), rng.uniform(.12, .26), (.4 * rng.normal(), 0, 1), uv(rng.choice([2, 3, 0])), wt(body, i), n[i] + (.01, .4, 0), (0, -1, .25))
    # poil collé aux coudes, aux cuisses, le long de la queue
    for i in pick(body, (hd > .8) & (np.abs(n[:, 0]) > .5) & (v[:, 1] > .75) & (z > -.45) & (z < .62) & ((z < -.28) | (z > .28)), 34, .085):
        lay(C, v[i] - n[i] * .002, n[i], np.array((0, -1., .5)), rng.uniform(.05, .09), rng.uniform(.09, .17), uv(2), wt(body, i), .16, .05, 2)
    for i in pick(body, (z > .70) & (n[:, 1] > .1), 24, .055):
        hang(C, v[i], rng.uniform(.05, .08), rng.uniform(.08, .20), (rng.normal() * .5, 0, 1), uv(rng.choice([0, 3])), wt(body, i), n[i] + (.01, .3, 0), (rng.normal() * .2, -1, .25), seg=2)
    return C
