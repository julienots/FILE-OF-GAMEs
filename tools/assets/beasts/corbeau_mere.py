"""La Mère-Corbeau : corps bossu en loques de plumes, ailes en béquilles, serres, bec d'os et grappes d'yeux."""
import sys; from build import *; from canid import bones; from strands import *
V = np.array
J = dict(pelvis=(0, 1.220, .440), lumbar=(0, 1.390, .200), thorax=(0, 1.560, -.100), neck1=(0, 1.800, -.350), neck2=(0, 1.960, -.480), head=(0, 2.070, -.640), jaw=(0, 2.010, -.735),
    tail1=(0, 1.170, .620), tail2=(0, 1.060, .860),
    scap=(.150, 1.740, -.200), hum=(.260, 1.640, -.330), rad=(.640, 1.880, -.240), can=(.780, .800, -.600), fpaw=(.790, .105, -.690), ftip=(.79, 0, -.80),
    fem=(.150, 1.190, .400), tib=(.260, 1.020, .100), met=(.250, .520, .540), hpaw=(.255, .085, .330), htip=(.255, 0, .20))
O = V(J['head'])
def Hd(x, y, z):
    a = np.radians(-14); c, s = np.cos(a), np.sin(a); return O + V((x, y * c - z * s, y * s + z * c))
EYE = [((.082, .040, -.125), .031), ((.070, .078, -.105), .020), ((.083, .006, -.092), .021), ((.066, .012, -.172), .019), ((.068, .062, -.158), .017), ((.090, .044, -.075), .015), ((.056, .094, -.140), .012)]

def body():
    S = Sculpt(); S.mat = 'skin'
    S.tube([(0, 1.17, .60), (0, 1.25, .40), (0, 1.42, .14), (0, 1.60, -.14), (0, 1.76, -.34)], [.10, .165, .225, .235, .150], n=(1, 0, 0), f=1.0, k=.10, bone='chest')
    n = len(S.rows)
    for i, r in enumerate(S.rows): r[15] = S._id(S.bones, 'hips' if i / n < .35 else ('spine' if i / n < .55 else 'chest'))
    S.rc((0, 1.34, -.20), (0, 1.22, .06), .150, .120, k=.12, bone='breath'); S.rc((0, 1.20, -.22), (0, 1.12, .10), .035, .025, k=.10, bone='breath')
    S.tube([(0, 1.72, -.28), J['neck1'], J['neck2'], (0, 2.05, -.62)], [.125, .098, .078, .080], k=.06, bone='neck1'); n = len(S.rows)
    for i in range(36): S.rows[n - 36 + i][15] = S._id(S.bones, 'neck1' if i < 19 else 'neck2')
    for i in range(7):                                                                          # fanons fripés du cou
        u = i / 6; p = V(J['neck1']) * (1 - u) + V((0, 2.03, -.60)) * u; S.tube([p + (-.085, .02, .02), p + (0, -.085, -.055), p + (.085, .02, .02)], [.010, .018, .010], 6, k=.022, bone='neck1' if u < .5 else 'neck2')
    for i in range(15):                                                                         # échine qui perce
        u = i / 14; C = V((0, 1.30, .56)) * (1 - u) ** 2 + 2 * u * (1 - u) * V((0, 1.80, .24)) + u * u * V((0, 1.96, -.38)); S.rc(C - (0, .05, 0), C + (0, .035, .035), .024, .011, k=.02, mat='bone', bone='hips' if u < .3 else ('spine' if u < .5 else 'chest'), n=(1, 0, 0), f=.6)
    S.rc((0, 1.20, .52), J['tail2'], .085, .035, k=.06, bone='tail1', n=(0, 1, 0), f=.6)
    for s in (-1, 1):
        k = 'l' if s < 0 else 'r'; q = {a: V((b[0] * s, b[1], b[2])) for a, b in J.items()}; X = lambda *p: V((p[0] * s, p[1], p[2]))
        for i in range(7):                                                                      # côtes sous la peau plumée
            z = -.20 + .058 * i; y = 1.60 - .9 * (z + .1) * .6; S.tube([X(.05, y + .06, z), X(.215, y - .06, z - .01), X(.205, y - .24, z + .01), X(.07, y - .36, z - .02)], [.012, .014, .013, .009], 6, k=.022, mat='skin', bone='breath')
        sc, sh, el, wr, kn = q['scap'], q['hum'], q['rad'], q['can'], q['fpaw']; b = f'hum_{k}'
        S.mus(X(.04, 1.80, -.10), sh, .085, .5, X(.03, .05, 0), .5, k=.05, bone=f'scap_{k}'); S.mus(X(.03, 1.42, -.30), sh + X(.06, .01, 0), .085, .45, X(.05, -.02, -.03), .5, k=.05, bone='chest')
        S.rc(sh, el, .030, .026, k=.02, bone=b, mat='skin'); S.mus(sh + X(-.02, .02, .03), el + X(-.02, .02, .01), .056, .4, X(0, .03, .02), .35, k=.012, bone=b, mat='flesh'); S.mus(sh + X(0, -.03, -.01), el + X(-.01, -.02, -.01), .048, .4, X(0, -.03, 0), .35, k=.012, bone=b, mat='flesh')
        S.rc(el + X(.005, .03, .01), el + X(.03, .075, .03), .026, .007, k=.02, bone=f'rad_{k}', mat='bone')
        b = f'rad_{k}'; S.rc(el, wr, .024, .020, k=.012, bone=b, mat='skin'); S.rc(el + X(.01, 0, .035), wr + X(.004, 0, .028), .019, .015, k=.010, bone=b, mat='bone')
        S.mus(el + X(-.012, -.02, -.012), wr + X(0, .05, -.012), .046, .26, X(0, 0, -.02), .24, k=.010, seg=9, bone=b, mat='flesh'); S.mus(el + X(-.016, -.02, .03), wr + X(-.008, .05, .012), .036, .26, X(-.01, 0, .02), .26, k=.010, seg=9, bone=b, mat='flesh')
        b = f'can_{k}'; S.rc(wr + X(0, .03, 0), wr + X(0, -.03, 0), .036, .033, k=.02, bone=b); S.rc(wr, kn, .023, .021, k=.014, bone=b, mat='skin'); S.rc(wr + X(0, -.02, .032), kn + X(0, .08, .026), .012, .012, k=.012, bone=b, mat='bone'); S.rc(wr + X(-.02, .02, -.03), wr + X(-.05, -.10, -.09), .016, .004, k=.010, bone=b, mat='claw')
        talon(S, kn, s, f'fpaw_{k}', [(-.42, .19), (.0, .23), (.42, .19)], .022, None)
        hi, st, ho, ft = q['fem'], q['tib'], q['met'], q['hpaw']
        S.mus(X(.07, 1.28, .46), st + X(0, .02, .02), .125, .4, X(.05, .02, 0), .4, n=X(1, 0, 0), f=.75, k=.05, bone=f'fem_{k}'); S.rc(hi, st, .06, .045, k=.05, bone=f'fem_{k}')
        S.mus(st + X(0, .03, .01), ho + X(0, .02, -.01), .072, .28, X(.01, .01, .02), .28, seg=9, k=.03, bone=f'tib_{k}', mat='skin'); S.rc(ho + X(0, .02, .012), ho + X(0, -.02, -.004), .031, .028, k=.02, bone=f'met_{k}', mat='scale')
        S.rc(ho, ft + X(0, .02, 0), .023, .021, k=.014, bone=f'met_{k}', mat='scale'); S.rc(ho + X(0, 0, .026), ft + X(0, .04, .022), .010, .010, k=.008, bone=f'met_{k}', mat='scale')
        talon(S, ft, s, f'hpaw_{k}', [(-.50, .22), (.02, .27), (.52, .21)], .026, .17)
    S.rs = 1.; return S

def talon(S, c, s, bone, toes, r, back):
    c = V(c, float); S.rc(c + (0, .02, 0), c + (0, -.03, 0), r * 1.25, r * 1.2, k=.018, bone=bone, mat='scale')
    L = [(a, l, 1) for a, l in toes] + ([(np.pi + .12, back, .9)] if back else [])
    for a, l, g in L:
        d = V((np.sin(a) * s, 0, -np.cos(a))); y0 = c[1]; k = lambda u, y: V((c[0], 0, c[2])) + d * l * u + (0, y, 0)
        P = [c + (0, -.01, 0), k(.30, .072), k(.58, .030), k(.80, .044), k(.92, .026)]
        S.tube(P, [r * .92 * g, r * .80 * g, r * .82 * g, r * .66 * g, r * .5 * g], 5, k=.008, bone=bone, mat='scale')
        for u in (.44, .74): S.rc(k(u, .020), k(u + .02, .018), r * .74 * g, r * .7 * g, k=.008, bone=bone, mat='scale')
        S.tube([k(.86, .042), k(1.06, .056), k(1.24, .030), k(1.29, .002)], [r * .62 * g, r * .50 * g, r * .30 * g, .0015], 5, k=.003, bone=bone, mat='claw')

def skull():
    S = Sculpt(); B = dict(bone='head', mat='bone'); rc = lambda a, b, ra, rb, k=.02, **kw: S.rc(Hd(*a), Hd(*b), ra, rb, k=k, **{**B, **kw}); tube = lambda p, r, seg=10, k=.02, **kw: S.tube([Hd(*q) for q in p], r, seg, k=k, **{**B, **kw})
    rc((0, .045, -.045), (0, .055, -.120), .096, .092, k=.03, n=(1, 0, 0), f=.92); rc((0, .040, -.12), (0, .030, -.215), .070, .052, k=.04)
    tube([(0, .048, -.18), (0, .050, -.30), (0, .028, -.45), (0, -.022, -.585), (0, -.085, -.660)], [.050, .046, .037, .024, .0045], 12, k=.03, n=(1, 0, 0), f=.70)                 # bec supérieur crochu
    tube([(0, .010, -.20), (0, .002, -.34), (0, -.014, -.47), (0, -.036, -.575)], [.046, .040, .029, .014], 10, k=.02, n=(1, 0, 0), f=.92)
    rc((0, .10, -.20), (0, .078, -.36), .012, .008, k=.03, n=(1, 0, 0), f=.5)                                                                                               # arête du bec
    for s in (-1, 1):
        q = lambda x, y, z: (x * s, y, z)
        rc(q(.060, .085, -.07), q(.066, .072, -.150), .024, .018, k=.02); rc(q(.070, -.012, -.05), q(.046, -.014, -.215), .015, .013, k=.02)
        rc(q(.045, .038, -.275), q(.030, .030, -.330), .0125, .0075, k=.006, op=-1)                                                                                       # narine
        for c, r in EYE:
            c = V(c); d = V((.86, .10, -.50)); o = V((c[0] * s, c[1], c[2])); D = V((d[0] * s, d[1], d[2])) + (o - V((0, .04, -.10))) * 2; D /= np.linalg.norm(D); u = np.cross(D, (0, 1, 0)); u /= np.linalg.norm(u); w = np.cross(u, D)
            S.tube([Hd(*(o + (u * np.cos(t) + w * np.sin(t)) * r * 1.12)) for t in np.linspace(0, 2 * np.pi, 11)], [r * .34] * 2, 2, k=.010, bone='head', mat='flesh')
        for c, r in EYE:
            o = V((c[0] * s, c[1], c[2])); D = V((.86 * s, .10, -.50)) + (o - V((0, .04, -.10))) * 2; D /= np.linalg.norm(D); S.rc(Hd(*(o + D * r)), Hd(*o), r * .98, r * .9, k=.003, op=-1, bone='head'); S.rc(Hd(*(o - D * r * .12)), Hd(*(o - D * r * .11)), r * .96, r * .96, k=.0008, mat='eye', bone='head')
        for i in range(9): z = -.235 - .036 * i; x = np.interp(z, [-.56, -.23], [.014, .042]); rc(q(x, -.026 - .02 * max(0, -.45 - z) * 6, z), q(x * .96, -.050 - .02 * max(0, -.45 - z) * 6 - .008 * (i % 3), z + .010), .0065, .0010, k=.003, mat='tooth')
    rc((0, -.022, -.20), (0, -.050, -.50), .020, .010, k=.008, op=-1, n=(1, 0, 0), f=1.6)
    D = dict(bone='jaw')
    tube([(0, -.062, -.16), (0, -.070, -.30), (0, -.078, -.43), (0, -.086, -.555)], [.040, .034, .024, .006], 10, k=.02, n=(0, 1, 0), f=.62, **D); rc((0, -.034, -.17), (0, -.058, -.50), .030, .010, k=.008, op=-1, n=(0, 1, 0), f=.7)
    for s in (-1, 1):
        q = lambda x, y, z: (x * s, y, z); rc(q(.056, -.040, -.060), q(.030, -.062, -.20), .017, .017, k=.02, **D)
        for i in range(8): z = -.225 - .036 * i; x = np.interp(z, [-.52, -.22], [.010, .034]); rc(q(x, -.052 - .03 * (-.2 - z), z), q(x, -.026 - .03 * (-.2 - z) + .006 * (i % 2), z + .008), .0055, .0010, k=.003, mat='tooth', bone='jaw')
        S.mus(Hd(*q(.066, .000, -.060)), Hd(*q(.046, -.052, -.130)), .018, .5, k=.006, mat='flesh', bone='head')
    tube([(0, -.050, -.14), (0, -.046, -.28), (.008, -.040, -.40), (.012, -.052, -.47)], [.017, .017, .011, .003], 8, k=.004, n=(0, 1, 0), f=.5, mat='tongue', bone='jaw')
    return S

def disp(h):
    P, M = h.P0, h.M; g = lambda k: M.get(k, np.zeros(len(P)))
    d = (g('skin') + .4 * g('flesh')) * ((fbm(P, 26, 3, 4) - .5) * .012 + ss(.60, .78, fbm(P, 75, 4, 2)) * .0045); d += g('flesh') * (lic(P, h.F, .007, .06, 11, 3) - .5) * .006
    d += (g('bone') + g('tooth') * .2) * ((fbm(P, 42, 9, 4) - .5) * .004 - ss(.955, .99, ridge(P, 14, 63, 2)) * .003); sc = fbm(P * (1, 1.6, 1), 60, 12, 1); d += g('scale') * (ss(.35, .6, sc) - .5) * .005; return d

def shade(c):
    P = c.P0; M = c.M; g = lambda k: M.get(k, np.zeros(len(P))); n = len(P); cav = np.clip(c.cav, 0, 1); hi = np.clip(-c.cav, 0, 1); C = lambda h: srgb(h)[None]; big = fbm(P, 5, 31, 4); mid = fbm(P, 22, 32, 4); pim = ss(.60, .78, fbm(P, 75, 4, 2))
    skin = lerp(C('1f191c'), C('5b484a'), ss(.3, .75, big * .5 + mid * .5)); skin = lerp(skin, C('7c5a52'), pim * .55); skin = lerp(skin, C('3a1a1e'), ss(.55, .7, fbm(P, 8, 46, 4)) * .6); skin = lerp(skin, C('16121a'), ss(.88, .98, ridge(P, 12, 47, 2)) * .6)
    f1 = lic(P, c.F, .005, .06, 13, 3); fl = lerp(C('2a0d10'), C('733530'), ss(.3, .75, f1 * .65 + mid * .35)); fl = lerp(fl, C('97806a'), ss(.64, .8, f1 * .6 + fbm(P, 14, 40, 3) * .4) * .5); fl = lerp(fl, skin, .35 + .4 * ss(.45, .6, big))
    bone = lerp(C('5f523c'), C('a8997a'), ss(.28, .72, mid * .5 + big * .5)); bone = lerp(bone, C('c4b797'), hi * .35); bone = lerp(bone, C('3a2817'), ss(.05, .65, cav + .3 * (fbm(P, 50, 61, 3) - .45)) * .9); bone = lerp(bone, C('5a3a20'), ss(.52, .7, fbm(P, 9, 62, 4)) * .6); bone = lerp(bone, C('1c120b'), ss(.955, .99, ridge(P, 14, 63, 2)) * .85); bone = lerp(bone, C('4f1512'), ss(.56, .7, fbm(P, 10, 65, 4)) * .5)
    tip = ss(-.98, -1.28, P[:, 2]) * (P[:, 1] > 1.6); bone = lerp(bone, C('2a1d14'), tip * .75)
    sc = ss(.35, .6, fbm(P * (1, 1.6, 1), 60, 12, 1)); scale = lerp(C('14110f'), C('4b4136'), sc * .8 + .2 * mid); claw = lerp(C('0c0a09'), C('46392b'), hi * .6 + .3 * mid)
    tooth = lerp(C('8d7748'), C('d8c99c'), .5 * hi + .4 * mid)
    col = sum(g(k)[:, None] * x for k, x in (('skin', skin), ('flesh', fl), ('bone', bone), ('scale', scale), ('claw', claw), ('tooth', tooth), ('eye', np.tile(srgb('d9cdb8'), (n, 1))), ('tongue', lerp(C('3a1418'), C('70302f'), mid))))
    rough = g('skin') * (.42 + .2 * mid) + g('flesh') * .34 + g('bone') * (.48 + .22 * mid) + g('scale') * .5 + g('claw') * .25 + g('tooth') * .3 + g('eye') * .05 + g('tongue') * .25; glow = np.zeros(n)
    if g('eye').max() > .1:
        for s in (-1, 1):
            for i, (e, r) in enumerate(EYE):
                o = V((e[0] * s, e[1], e[2])); D = V((.86 * s, .10, -.50)) + (o - V((0, .04, -.10))) * 2; D /= np.linalg.norm(D); G = D + V((0, .25 * np.sin(i * 2.1), .35 * np.cos(i * 1.7))); G /= np.linalg.norm(G); w = Hd(*(o - D * r * .12)); q = P - w; l = np.linalg.norm(q, axis=1); GG = Hd(*(o + G)) - Hd(*o); a = (q @ GG) / (l + 1e-6)
                m = (l < r * 1.02) * g('eye'); iris = ss(.72, .80, a) * m; pup = ss(.925, .95, a) * m; col = lerp(col, C('8f2f22'), m * ss(.80, .94, ridge(P, 70, 70, 2)) * (1 - iris) * .8); col = lerp(col, C('c9a23a'), iris); col = lerp(col, C('5a2a0a'), ss(.72, .78, a) * (1 - ss(.80, .86, a)) * m); col = lerp(col, C('050303'), pup); glow = np.maximum(glow, iris * (1 - pup) * .8)
    mud = ss(.30, .0, P[:, 1] + .15 * (mid - .5)); col = lerp(col, C('17120d'), mud * .6); col = col * (.42 + .58 * c.ao[:, None]) * (1 - .45 * cav[:, None])
    return dict(rgb=col, rough=rough, glow=glow, height=(f1 - .5) * .002 * g('flesh') + (fbm(P, 120, 90, 3) - .5) * .0016)

CELL = [(0, .15), (.15, .30), (.30, .42), (.42, .60), (.60, .78), (.78, .90), (.90, 1.)]
def card_img(W, H):
    s = Sheet(W, H, '0d0c10')
    s.feather(*CELL[0], '17161c', '0b0a0d', 1, .45, .40, '2b3550'); s.feather(*CELL[1], '1e1b20', '0f0d10', 2, .9, .42, '262c40'); s.feather(*CELL[2], '141218', '09080b', 3, .5, .26, '2f3a58')
    s.feather(*CELL[3], '121116', '08070a', 4, .55, .34, '303c5c'); s.feather(*CELL[4], '1a171b', '0c0a0c', 5, 1.25, .36, '232a3e'); s.feather(*CELL[5], '2a2320', '161211', 6, 1.4, .40, '2a2624'); s.strands(*CELL[6], 60, .02, ('141216', '262026', '0b0a0c'), 7, .12, rough=.6, root=.3)
    return s.out()

def cards(H, bi, nb):
    C = Cards(); rng = np.random.RandomState(7); uv = lambda i: (CELL[i][0] + .004, .01, CELL[i][1] - .004, .99); h, hd = H; v, n = h.v, h.n; bones_ = h.part.sc.bones
    def wt(h, i):
        w = np.zeros(nb)
        for j, b in enumerate(h.part.sc.bones):
            if b in bi: w[bi[b]] += h.W[i, j]
        return w
    def one(b): w = np.zeros(nb); w[bi[b]] = 1; return w
    from scipy.spatial import cKDTree
    def scatter(mask, sep, cap):
        I = np.flatnonzero(mask); rng.shuffle(I); I = I[:60000]; t = cKDTree(v[I]); dead = np.zeros(len(I), bool); out = []
        for a in range(len(I)):
            if dead[a]: continue
            out.append(I[a]); dead[t.query_ball_point(v[I[a]], sep)] = True
            if len(out) >= cap: break
        return out
    x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; trunk = sum(h.W[:, bones_.index(b)] for b in ('hips', 'spine', 'chest', 'breath', 'tail1') if b in bones_) > .5
    bald = fbm(v, 4.5, 77, 3) > .60
    for i in scatter(trunk & ~bald & (y > 1.02), .058, 620):                                   # manteau
        up = n[i, 1]; L = rng.uniform(.16, .30) * (1.25 if up < 0 else 1.); fl = V((v[i, 0] * .5, -.55 - .4 * (up < .3), 1.)); lay(C, v[i] - n[i] * .004, n[i], fl + rng.normal(0, .16, 3), L * rng.uniform(.38, .52), L, uv(rng.choice([0, 0, 1, 4, 5], p=[.3, .2, .25, .15, .1])), wt(h, i), rng.uniform(.18, .5), .28 if up < .2 else .12, 2)
    nk = sum(h.W[:, bones_.index(b)] for b in ('neck1', 'neck2') if b in bones_) > .5
    for i in scatter(nk & (y < 1.90), .040, 120): L = rng.uniform(.14, .26); lay(C, v[i], n[i], V((v[i, 0] * 1.5, -.7, .9)), L * .30, L, uv(rng.choice([2, 2, 5])), wt(h, i), rng.uniform(.4, .8), .2, 2)
    th = sum(h.W[:, bones_.index(f'{b}_{k}')] for b in ('fem', 'tib') for k in 'lr') > .6
    for i in scatter(th & (y > .74), .052, 150): L = rng.uniform(.14, .24); lay(C, v[i], n[i], V((0, -1., .45)), L * .42, L, uv(rng.choice([0, 1, 5])), wt(h, i), rng.uniform(.15, .4), .1, 2)
    for i in scatter((hd.v[:, 1] > 0)[:0] if False else (nk & (y > 1.95) & (n[:, 1] > .1)), .034, 26): L = rng.uniform(.12, .22); lay(C, v[i], n[i], V((0, .1, 1.)), L * .28, L, uv(2), wt(h, i), 1.0, .1, 2)
    for s in (-1, 1):
        k = 'l' if s < 0 else 'r'; q = {a: V((b[0] * s, b[1], b[2])) for a, b in J.items()}; sh, el, wr, kn = q['hum'], q['rad'], q['can'], q['fpaw']; out = V((s, 0, 0))
        def fan(a, b, N, L0, L1, d0, d1, bone, cell, w, sg=3):
            for i in range(N):
                if rng.rand() < .10: continue
                u = (i + .5) / N; p = a * (1 - u) + b * u; L = (L0 * (1 - u) + L1 * u) * rng.uniform(.75, 1.1); d = V(d0) * (1 - u) + V(d1) * u + rng.normal(0, .07, 3); d = d * (s, 1, 1); d /= np.linalg.norm(d); wd = np.cross(d, out * .8 + V((0, .15, .3 * (i % 2)))); wd /= np.linalg.norm(wd); t = np.linspace(0, 1, sg + 1)[:, None]
                c = p + d * L * t + V((0, -.16 * L, .02)) * t ** 2 + out * .012 * (i % 3); C.strip(c - wd * w * L / 2, c + wd * w * L / 2, out * .8 + V((0, .4, 0)), uv(cell if rng.rand() < .7 else 4), one(bone))
        fan(el + (0, -.05, .02), wr, 15, .62, .80, (.30, -.10, 1.), (.22, -.62, 1.), f'rad_{k}', 3, .20); fan(el, wr, 13, .30, .34, (.45, -.15, 1.), (.35, -.7, .9), f'rad_{k}', 0, .34, 2)
        fan(wr, kn + (0, .30, 0), 9, .85, .62, (.18, -.66, 1.), (.25, -.42, 1.), f'can_{k}', 3, .17); fan(wr, kn + (0, .32, 0), 7, .28, .26, (.5, -.7, .8), (.5, -.6, .9), f'can_{k}', 1, .36, 2)
        fan(sh, el, 12, .40, .52, (.05, -.35, 1.), (.30, -.05, 1.), f'hum_{k}', 3, .26); fan(sh + (0, .03, 0), el + (0, .04, 0), 9, .26, .30, (.1, .25, 1.), (.4, .30, .9), f'hum_{k}', 1, .40, 2); fan(el + (0, .02, 0), el + (0, -.2, -.05), 6, .46, .40, (.35, .75, 1.), (.5, .1, 1.), f'rad_{k}', 3, .20)
    for i in range(12):                                                                        # queue
        a = (i - 5.5) / 5.5; L = rng.uniform(.62, .85) * (1 - .15 * abs(a)); p = V((a * .07, 1.10, .74)); d = V((a * .45, -.55, 1.)); d /= np.linalg.norm(d); wd = V((1, 0, -a * .3)); t = np.linspace(0, 1, 4)[:, None]; c = p + d * L * t + V((0, -.12, 0)) * t ** 2 + V((0, .006 * (i % 3), 0)); C.strip(c - wd * .065, c + wd * .065, V((0, 1, .3)), uv(3 if i % 3 else 4), one('tail2' if i % 2 else 'tail1'))
    return C

if __name__ == '__main__':
    out = sys.argv[1]; tex = int(sys.argv[2]) if len(sys.argv) > 2 else 1024; B = bones(J, 2)
    foc = [((s * a, .03, z), .16, 1.3) for s in (-1, 1) for a, z in ((.79, -.75), (.255, .25))]
    parts = [Part('corps', body(), .0055, 4700, foc, disp), Part('crane', skull(), .0030, 3300, [(tuple(Hd(0, .03, -.13)), .15, 1.4)], disp, boost=1.45)]
    assemble('corbeau_mere', parts, B, shade, out, tex, aores=.02, aoreach=.28, tm=.004, tb=.04, card_h=.25, card_img=card_img, cards=lambda h, bi: cards(h, bi, len(B)))
