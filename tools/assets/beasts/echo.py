"""L'Écho du déversoir : grand cerf noyé. Crâne nu à six yeux, bois immenses, côtes ouvertes, peau détrempée, queue en fouet."""
import sys; from build import *; from canid import body, bones; from cervid import Head, antlers
V = np.array
J = dict(pelvis=(0, 1.170, .470), lumbar=(0, 1.200, .160), thorax=(0, 1.170, -.180), neck1=(0, 1.180, -.420), neck2=(0, 1.215, -.680), head=(0, 1.075, -.955),
    scap=(.085, 1.285, -.300), hum=(.140, .930, -.470), rad=(.150, .755, -.300), can=(.128, .430, -.365), fpaw=(.124, .120, -.355), ftip=(.124, 0, -.415),
    fem=(.105, 1.080, .480), tib=(.158, .840, .290), met=(.128, .545, .600), hpaw=(.126, .128, .545), htip=(.126, 0, .485),
    tail1=(0, 1.170, .660), tail2=(0, 1.130, .850), tail3=(0, .980, 1.030), tail4=(0, .770, 1.170), tail5=(0, .540, 1.300), tail6=(0, .330, 1.460))
def T(p): return V((p[0] * 1.38, .835 + (p[1] - .49) * 1.70, .013 + p[2] * 1.44))
HK = 1.50; H = Head(J['head'], -30, HK)
J['jaw'] = tuple(H(0, -.030, -.040))
EYES = [((.0400, .0170, -.1160), .0190), ((.0320, .0125, -.1660), .0142), ((.0245, .0050, -.2070), .0110)]

def skull(S, bois=True):
    k = HK; rc = lambda a, c, ra, rb, **kw: S.rc(H(*a), H(*c), ra * k, rb * k, **{'bone': 'head', 'mat': 'bone', 'k': .014, **kw})
    tube = lambda p, r, seg=8, **kw: S.tube([H(*q) for q in p], [x * k for x in r], seg, **{'bone': 'head', 'mat': 'bone', 'k': .012, **kw})
    rc((0, .016, -.012), (0, .026, -.070), .043, .045, k=.03); rc((0, .040, -.050), (0, .034, -.120), .034, .034, n=(0, 1, 0), f=.7, k=.02)          # boîte crânienne, frontal
    rc((-.030, .030, .020), (.030, .030, .020), .010, .010, n=(0, 0, 1), f=.6)
    tube([(0, .030, -.110), (0, .018, -.170), (0, .004, -.240), (0, -.006, -.305)], [.026, .0185, .0140, .0085], n=(0, 1, 0), f=.75)                      # nasaux
    tube([(0, -.008, -.120), (0, -.014, -.180), (0, -.020, -.245)], [.032, .0250, .0165], n=(1, 0, 0), f=.95, k=.02)                                     # maxillaire
    for s in (-1, 1):
        q = lambda x, y, z: (x * s, y, z)
        tube([q(.0135, -.022, -.235), q(.0145, -.026, -.290), q(.0135, -.027, -.335), q(.004, -.026, -.352)], [.0085, .0065, .0062, .0052])                 # prémaxillaire en fourche
        tube([q(.034, -.006, -.045), q(.052, -.004, -.075), q(.055, -.006, -.115), q(.038, -.016, -.160), q(.026, -.022, -.200)], [.0075, .0080, .0090, .0100, .0075], n=(0, 1, 0), f=1.3)  # arcade
        tube([q(.030, -.030, -.085), q(.030, -.034, -.150), q(.0215, -.034, -.215)], [.0085, .0100, .0080], n=(1, 0, 0), f=.8)                          # rangée dentaire
        rc(q(.021, .010, -.095), q(.0135, .000, -.225), .0280, .0165, k=.022)
        for (c, r) in EYES:                                                                                                                       # trois orbites cerclées
            c = V(c); o = V((c[0] * 1.02 * s, c[1], c[2] - .001)); a = np.linspace(0, 2 * np.pi, 13); d = V((.86 * s, .16, -.48)); d /= np.linalg.norm(d); u = np.cross(d, (0, 1, 0)); u /= np.linalg.norm(u); w = np.cross(u, d)
            S.tube([H(*(o + d * r * .02 + (u * np.cos(t) + w * np.sin(t)) * r * 1.10)) for t in a], [r * k * .30] * 2, 2, k=.016, mat='bone', bone='head')
        for (c, r) in EYES:
            c = V(c); o = V((c[0] * s, c[1], c[2])); d = V((.86 * s, .16, -.48)); d /= np.linalg.norm(d)
            S.rc(H(*(o + d * r * 1.6)), H(*(o - d * r * .1)), r * k * 1.05, r * k * .92, k=.004, op=-1, bone='head')
            S.rc(H(*(o - d * r * .15)), H(*(o - d * r * .14)), r * k * .80, r * k * .80, k=.0008, mat='eye', bone='head')
        rc(q(.030, .060, -.048), q(.036, .088, -.044), .0190, .0175, k=.014)                                                                     # pivot du bois
        rc(q(.016, -.004, -.200), q(.0165, -.006, -.204), .0045, .0035, k=.003, op=-1)
        for i in range(6):                                                                                                                       # molaires usées
            z = -.092 - .021 * i; x = np.interp(z, [-.21, -.09], [.0215, .030]); rc(q(x, -.036, z), q(x + .001, -.050 + .002 * abs(i - 2), z - .001), .0078, .0050, k=.002, mat='tooth', n=(1, 0, 0), f=.75)
            rc(q(x, -.048 + .002 * abs(i - 2), z + .004), q(x + .002, -.055 + .002 * abs(i - 2), z + .004), .0032, .0012, k=.0015, mat='tooth')
        a, m, t = V(q(.0145, -.028, -.262)), V(q(.0205, -.062, -.282)), V(q(.0185, -.098, -.268)); S.tube([H(*a), H(*m), H(*t)], [.0064 * k, .0050 * k, .0009 * k], 8, k=.002, mat='tooth', bone='head')      # crocs de cerf d'eau
        for i in range(3): rc(q(.004 + .0046 * i, -.030, -.349 + .004 * i), q(.0045 + .005 * i, -.050 + .003 * i, -.354 + .004 * i), .0030, .0009, k=.002, mat='tooth')
    rc((0, -.010, -.345), (0, -.012, -.262), .0100, .0115, k=.004, op=-1); rc((0, -.028, -.160), (0, -.030, -.330), .0085, .0070, k=.006, op=-1, n=(0, 1, 0), f=1.5)                # fosse nasale, palais
    rc((0, .02, .03), (0, -.02, -.02), .012, .012, k=.004, op=-1)
    D = dict(bone='jaw')
    for s in (-1, 1):
        q = lambda x, y, z: (x * s, y, z)
        rc(q(.036, -.022, -.040), q(.044, -.022, -.042), .0065, .0065, **D); rc(q(.040, -.022, -.044), q(.038, -.072, -.058), .0110, .0165, n=(1, 0, 0), f=.42, **D)
        rc(q(.040, -.020, -.058), q(.041, .006, -.056), .0085, .0040, n=(1, 0, 0), f=.45, **D)
        tube([q(.037, -.074, -.070), q(.032, -.076, -.120), q(.0235, -.074, -.190), q(.0120, -.066, -.255), q(.0070, -.060, -.320)], [.0145, .0125, .0100, .0068, .0070], n=(1, 0, 0), f=.70, **D)
        for i in range(6):
            z = -.090 - .021 * i; x = np.interp(z, [-.20, -.09], [.0220, .0350]); rc(q(x, -.066, z), q(x - .001, -.053, z), .0070, .0046, k=.002, mat='tooth', n=(1, 0, 0), f=.72, bone='jaw')
            rc(q(x, -.055, z + .004), q(x, -.048, z + .004), .0030, .0010, k=.0015, mat='tooth', bone='jaw')
        for i in range(4): rc(q(.0025 + .0042 * i, -.058, -.322 + .004 * i), q(.0030 + .0056 * i, -.040 + .004 * i, -.336 + .005 * i), .0032, .0012, k=.002, mat='tooth', bone='jaw')
        # tendons pourris de la joue
        S.mus(H(*q(.044, -.010, -.080)), H(*q(.040, -.066, -.066)), .0085 * k, .5, (.004 * s, 0, 0), .5, k=.004, mat='flesh', bone='head'); S.mus(H(*q(.040, -.014, -.120)), H(*q(.035, -.070, -.096)), .0042 * k, .5, k=.003, mat='flesh', bone='head')
    S.tube([H(0, -.060, -.080), H(0, -.062, -.160), H(.006, -.058, -.250), H(.016, -.064, -.318), H(.022, -.090, -.345)], [.013 * k, .014 * k, .012 * k, .009 * k, .003 * k], 8, n=(0, 1, 0), f=.55, k=.004, mat='tongue', bone='jaw')

def bodies():
    out = []
    for hide in (False, True):
        S = Sculpt(); S.slim = .74 if not hide else .80
        if hide: S.kmul = 4.2; S.grow = .0065
        body(S, J, True, T, rs=1.42, rl=1.18, foot='hoof', core=hide)
        S.rs = 1.; b = 'neck1'; N = [(0, 1.215, -.300), (0, 1.235, -.480), (0, 1.225, -.680), (0, 1.150, -.850), (0, 1.080, -.965)]; C = spline(N, 3); m = len(C) - 1
        if not hide: S.tube([(0, 1.05, -.36), (0, 1.02, -.20), (0, 1.03, .02), (0, 1.06, .18)], [.045, .085, .080, .040], k=.02, mat='organ', bone='breath', n=(1, 0, 0), f=.8)
        for i in range(m):                                                                                                                       # vertèbres cervicales
            b = ['neck1', 'neck2'][i * 2 // m] if i < m - 1 else 'head'; p = C[i]; q = C[i + 1]; d = (q - p) / np.linalg.norm(q - p); u = V((0, -d[2], d[1])); r = .036 - .010 * i / m
            S.rc(p + (q - p) * .08, p + (q - p) * .86, r, r * .86, k=.008, mat='bone', bone=b); S.rc(p + (q - p) * .3, p + (q - p) * .1 + u * (.075 - .02 * i / m), r * .5, r * .22, n=(1, 0, 0), f=.6, k=.010, mat='bone', bone=b)
            for s in (-1, 1): S.rc(p + (q - p) * .5, p + (q - p) * .75 + V((s * r * 1.75, -r * .5, 0)), r * .5, r * .24, k=.010, mat='bone', bone=b)
        for s in (-1, 1):
            X = lambda *p: V((p[0] * s, p[1], p[2]))
            S.mus(X(.040, 1.22, -.24), X(.040, 1.105, -.945), .036, .4, X(.012, .02, 0), .4, k=.010, bone='neck1', mat='muscle'); S.mus(X(.075, 1.04, -.45), X(.040, 1.055, -.940), .028, .4, X(.012, -.035, 0), .4, k=.010, bone='neck1', mat='muscle')
            S.mus(X(.060, 1.13, -.40), X(.042, 1.075, -.945), .024, .5, X(.024, 0, 0), .4, k=.010, bone='neck2', mat='muscle')
        S.tube([(0, 1.00, -.46), (0, 1.10, -.66), (0, 1.07, -.84), (0, 1.02, -.95)], [.021, .020, .018, .019], 6, k=.010, mat='tendon', bone='neck1')
        P = spline([(0, 1.185, .60), J['tail1'], J['tail2'], J['tail3'], J['tail4'], J['tail5'], J['tail6'], (0, .200, 1.70)], 4); n = len(P) - 1                          # queue-fouet : vertèbres sous une peau racornie
        for i in range(n):
            u = i / n; b = f'tail{min(6, 1 + int(u * 7))}'; r = .036 * (1 - u) ** 1.3 + .0055
            S.rc(P[i], P[i + 1], r * .80, r * .74, k=.006, mat='bone', bone=b); S.rc(P[i], P[i] + V((0, r * 1.7, r * .9)), r * .55, r * .16, k=.006, mat='bone', bone=b); S.rc(P[i] - (0, 0, .001), P[i] + (0, 0, .001), r * 1.12, r * 1.12, k=.006, mat='bone', bone=b)
        S.J = J; out.append(S)
    I, O = out; Q = Sculpt(); Q.mat = 'x'
    e = lambda a, b, ra, rb, k=.03, **kw: Q.rc(a, b, ra, rb, k=k, **kw)
    # déchirures : les deux flancs, le poitrail, la croupe, le cou, une cuisse, un genou
    e((.26, 1.05, -.12), (.26, .98, .13), .135, .115); e((-.26, 1.08, -.08), (-.26, 1.00, .17), .125, .125); e((-.24, .90, -.10), (-.22, .86, .02), .06, .05)
    e((0, .80, -.12), (0, .84, .14), .10, .09); e((0, .92, -.60), (0, .98, -.52), .05, .05)
    e((.14, 1.21, .40), (.17, 1.13, .52), .035, .05); e((-.06, 1.30, .10), (-.05, 1.31, -.08), .035, .03); e((-.08, 1.21, -.60), (-.07, 1.20, -.74), .042, .035); e((.07, 1.14, -.80), (.05, 1.12, -.92), .05, .06); e((0, 1.10, -.985), (0, 1.05, -1.02), .085, .085)
    e((.24, .98, .38), (.21, .90, .34), .035, .05); e((-.20, .66, -.40), (-.19, .56, -.38), .030, .035); e((.19, .56, .50), (.19, .48, .60), .03, .04); e((-.12, .26, .62), (-.12, .20, .60), .03, .03)
    for i in range(3, 7): e(J[f'tail{i}'], V(J[f'tail{i}']) + (0, .02, .05), .05, .05)
    I.shell = (O, Q, .012); return I

def disp(h):
    P, M = h.P0, h.M; g = lambda k: M.get(k, np.zeros(len(P))); hd = h.hide; nb = 1 - hd
    d = nb * ((lic(P, h.F, .007, .05, 11, 3) - .5) * .0045 * g('muscle') + (fbm(P, 60, 9, 4) - .5) * .0026 * g('bone') - ss(.6, .74, fbm(P, 95, 3, 2)) * .0012 * g('bone') + (fbm(P, 40, 21, 3) - .5) * .008 * (g('organ') + g('deep')))
    d += g('antler') * ((lic(P, h.F, .006, .07, 11, 4) - .5) * .0035 + (fbm(P, 55, 23, 3) - .5) * .0035)
    # peau : plis mous, mèches collées, cloques
    fl = V((0, -.75, .45)); fl = np.broadcast_to(fl, P.shape); fl = fl - h.n * (fl * h.n).sum(1, keepdims=True); fl = fl / (np.linalg.norm(fl, axis=1, keepdims=True) + 1e-6)
    w = lic(P, fl, .016, .16, 13, 6); fine = lic(P, fl, .006, .07, 11, 7); mat = ss(.42, .62, fbm(P, 6, 41, 3))
    d += hd * ((w - .5) * .0085 * (.35 + .65 * mat) + (fine - .5) * .0030 * mat + (fbm(P, 22, 43, 4) - .5) * .006 + ss(.66, .8, fbm(P, 30, 44, 2)) * .004 * (1 - mat))
    return d

def shade(c):
    P = c.P0; M = c.M; g = lambda k: M.get(k, np.zeros(len(P))); n = len(P); cav = np.clip(c.cav, 0, 1); hi = np.clip(-c.cav, 0, 1); hd = np.clip(c.hide, 0, 1); C = lambda h: srgb(h)[None]
    big = fbm(P, 6, 31, 4); mid = fbm(P, 24, 32, 4); fine = fbm(P, 90, 33, 3)
    bone = lerp(C('7d7259'), C('c9bd9d'), ss(.28, .72, mid * .55 + big * .45)); bone = lerp(bone, C('e2d8bd'), hi * .45); alg = ss(.50, .68, fbm(P, 8, 34, 4) + .10 * np.clip(-c.N[:, 1], 0, 1)); bone = lerp(bone, C('48502f'), alg * .55)
    bone = lerp(bone, C('2c2115'), ss(.05, .65, cav + .3 * (fbm(P, 50, 61, 3) - .45)) * .9); bone = lerp(bone, C('5a3a22'), ss(.55, .7, fbm(P, 13, 62, 4)) * .55); bone = lerp(bone, C('1d150e'), ss(.955, .99, ridge(P, 19, 63, 2)) * .75)
    ant = lerp(C('3f3426'), C('8d7b5e'), lic(P, c.F, .007, .08, 11, 4) * .8 + .2 * mid); ant = lerp(ant, C('2f3a20'), alg * .75); ant = lerp(ant, C('cbbd98'), ss(.80, .98, c.T) * .0 + hi * .35)
    f1 = lic(P, c.F, .005, .06, 13, 3); mus = lerp(C('2c0f10'), C('6f3230'), ss(.3, .75, f1 * .65 + mid * .35)); mus = lerp(mus, C('8f7f6a'), ss(.62, .8, f1 * .6 + fbm(P, 14, 40, 3) * .4) * .55); mus = lerp(mus, C('2b3322'), alg * .35)
    ten = lerp(C('5d5140'), C('a2957a'), f1); org = lerp(C('150b0b'), C('4b2422'), ss(.3, .7, mid)); org = lerp(org, C('59513a'), ss(.6, .75, fbm(P, 20, 45, 3)) * .5)
    tooth = lerp(C('9a8758'), C('ddd0a8'), hi * .5 + .35 * mid); tooth = lerp(tooth, C('2e1c10'), ss(0, .55, cav) * .9)
    # peau noyée : gris violacé, marbrures, poil brun collé par mèches
    fl = np.broadcast_to(V((0, -.75, .45)), P.shape); fl = fl - c.N * (fl * c.N).sum(1, keepdims=True); fl = fl / (np.linalg.norm(fl, axis=1, keepdims=True) + 1e-6)
    w = lic(P, fl, .016, .16, 13, 6); hair = lic(P, fl, .0045, .08, 15, 7); mat = .25 + .75 * ss(.36, .60, fbm(P, 6, 41, 3) + .12 * c.N[:, 1])
    skin = lerp(C('3a3633'), C('6f685d'), ss(.3, .7, big * .5 + mid * .5)); skin = lerp(skin, C('43363c'), ss(.5, .68, fbm(P, 9, 46, 4)) * .5); skin = lerp(skin, C('2b2630'), ss(.88, .98, ridge(P, 13, 47, 2)) * .65); skin = lerp(skin, C('3f472c'), ss(.5, .7, fbm(P, 5, 48, 4)) * .6)
    fur = lerp(C('16110d'), C('4a3a2b'), ss(.25, .85, hair * .7 + w * .3)); fur = lerp(fur, C('6b5a45'), ss(.72, .95, hair) * .5); hid = lerp(skin, fur, mat)
    Q = edge = ss(.05, .5, hd) * (1 - ss(.55, .98, hd)); hid = lerp(hid, C('7a3a36'), np.clip(edge * 1.3, 0, 1)); 
    base = sum(g(k)[:, None] * x for k, x in (('bone', bone), ('antler', ant), ('muscle', mus), ('flesh', mus), ('tendon', ten), ('organ', org), ('deep', org), ('tooth', tooth), ('eye', np.tile(srgb('e8d9b0'), (n, 1))), ('tongue', lerp(C('3b2a30'), C('6d5058'), mid)), ('hoof', bone)))
    rb = g('bone') * (.50 + .25 * mid) + g('antler') * (.55 + .2 * mid) + (g('muscle') + g('flesh')) * .32 + g('tendon') * .4 + (g('organ') + g('deep')) * .25 + g('tooth') * .32 + g('eye') * .06 + g('tongue') * .25
    hoof = g('hoof'); hc = lerp(C('0f0d0b'), C('3a332a'), ss(.3, .8, lic(P, np.broadcast_to(V((0., 1., 0.)), P.shape) * 1., .006, .05, 9, 12))); hk = hd * (1 - hoof)
    col = lerp(base, hid, hk); col = lerp(col, hc, hoof); rough = rb * (1 - hk) + hk * ((.30 + .16 * hair) * mat + (1 - mat) * (.34 + .16 * mid)); rough = rough * (1 - hoof) + hoof * .4
    glow = np.zeros(n)
    if g('eye').max() > .1:
        L = H.local(P)
        for s in (-1, 1):
            d = V((.86 * s, .16, -.48)); d /= np.linalg.norm(d)
            for (e, r) in EYES:
                q = L - V((e[0] * s, e[1], e[2])) + d * r * .15; l = np.linalg.norm(q, axis=1); m = (l < r * 1.05) * g('eye'); a = (q @ d) / (l + 1e-6)
                iris = ss(.35, .75, a) * m; pup = ss(.93, .965, a) * m; col = lerp(col, C('3a1206'), m); col = lerp(col, C('ff8a2a'), iris); col = lerp(col, C('ffe2a0'), ss(.7, .92, a) * m); col = lerp(col, C('120402'), pup); glow = np.maximum(glow, (iris * .9 + m * .1) * (1 - pup * .9))
    mud = ss(.42, .0, P[:, 1] + .22 * (mid - .5)); col = lerp(col, C('1b160f'), mud * .75); rough = rough + mud * .12
    ao = c.ao; col = col * (.45 + .55 * ao[:, None]) * (1 - .45 * cav[:, None])
    h = (hair - .5) * .0026 * hk * mat + (f1 - .5) * .002 * (g('muscle') + g('flesh')) * (1 - hd) + (fine - .5) * .0013
    return dict(rgb=col, rough=rough, glow=glow, height=h)

SC = 1.24
def pose(v): return v * SC

if __name__ == '__main__':
    out = sys.argv[1]; tex = int(sys.argv[2]) if len(sys.argv) > 2 else 1024
    from cards_echo import cards, card_img
    I = bodies(); K = Sculpt(); skull(K); tips = antlers(K, Head(J['head'], -14, HK), 1.12, .012, 5, .0170, 3)
    B = bones(J)
    foc = [((s * .125, .03, z), .10, 1.35) for s in (-1, 1) for z in (-.38, .52)]
    parts = [Part('corps', I, .0040, 6900, foc, disp), Part('crane', K, .0026, 5200, [(tuple(H(0, 0, -.17)), .26, 1.45)], disp, boost=1.35)]
    assemble('echo', parts, B, shade, out, tex, place=Place(pose), aores=.016, aoreach=.24, tm=.0035, tb=.03, card_h=.15625, card_img=card_img, cards=lambda h, bi: cards(h, bi, tips, len(B)))
