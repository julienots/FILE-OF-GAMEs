"""Les six animaux : cerf, biche, sanglier, loup, lapin, corbeau. faune.py <sortie> <espèce|tout> [texture]"""
import sys; from build import *; import canid, cervid; from canid import body, bones; from cervid import Head, V; from strands import *

# ------------------------------------------------------------------------------------------ sanglier (garrot 0,88 m)
JB = dict(pelvis=(0, .660, .420), lumbar=(0, .690, .150), thorax=(0, .680, -.150), neck1=(0, .660, -.330), neck2=(0, .640, -.420), head=(0, .650, -.520), jaw=(0, .560, -.600),
    tail1=(0, .690, .600), tail2=(0, .580, .650), scap=(.080, .780, -.230), hum=(.150, .500, -.400), rad=(.150, .390, -.250), can=(.130, .205, -.285), fpaw=(.128, .070, -.285), ftip=(.128, 0, -.330),
    fem=(.110, .600, .400), tib=(.155, .430, .270), met=(.130, .255, .470), hpaw=(.128, .075, .425), htip=(.128, 0, .375))
def boar():
    S = Sculpt(); T = lambda p: V((p[0] * 1.55, .31 + (p[1] - .49) * 1.72, p[2] * 1.32)); body(S, JB, False, T, rs=1.36, rl=1.15, foot='hoof'); H = Head(JB['head'], -24, 1.); b = 'head'
    S.tube([(0, .66, -.40), (0, .67, -.22), (0, .64, .05), (0, .63, .35)], [.225, .275, .235, .19], n=(1, 0, 0), f=.72, k=.10, bone='chest'); S.tube([(0, .80, -.38), (0, .84, -.20), (0, .78, .05), (0, .74, .35)], [.09, .105, .08, .06], k=.10, n=(1, 0, 0), f=.7, bone='chest')
    S.tube([(0, .62, -.28), (0, .63, -.42), (0, .63, -.54)], [.25, .215, .160], n=(1, 0, 0), f=.80, k=.09, bone='neck1')
    rc = lambda a, c, ra, rb, **kw: S.rc(H(*a), H(*c), ra, rb, **{'bone': b, 'k': .04, **kw})
    rc((0, .02, .0), (0, .005, -.12), .135, .105, n=(1, 0, 0), f=.86, k=.06); rc((0, .0, -.12), (0, -.030, -.27), .095, .062, n=(1, 0, 0), f=.86); rc((0, -.030, -.26), (0, -.050, -.40), .058, .046, n=(1, 0, 0), f=.95, k=.03)
    rc((0, -.056, -.408), (0, -.057, -.420), .050, .048, k=.006, mat='nose', n=(0, 1, 0), f=.86); rc((0, -.095, -.10), (0, -.098, -.355), .070, .026, n=(1, 0, 0), f=.95, k=.02, bone='jaw')
    for s in (-1, 1):
        q = lambda x, y, z: (x * s, y, z); e = f'ear_{"l" if s < 0 else "r"}'
        rc(q(.055, -.055, -.06), q(.050, -.065, -.16), .065, .045); rc(q(.0145, -.056, -.440), q(.0155, -.056, -.424), .0105, .009, k=.003, mat='nose', op=-1)
        rc(q(.082, .035, -.155), q(.080, .035, -.153), .015, .015, k=.008, op=-1); rc(q(.066, .034, -.146), q(.066, .034, -.1455), .0165, .0165, k=.001, mat='eye'); rc(q(.060, .056, -.170), q(.080, .050, -.128), .012, .012, k=.010)
        rc(q(.040, -.096, -.350), q(.052, -.090, -.21), .003, .004, k=.006, op=-1); S.tube([H(*q(.044, -.082, -.318)), H(*q(.074, -.066, -.338)), H(*q(.082, -.020, -.328)), H(*q(.074, .010, -.306))], [.0125, .0110, .0075, .0012], 6, k=.003, mat='tusk', bone='jaw')
        rc(q(.044, -.062, -.30), q(.062, -.052, -.318), .0135, .0070, k=.006, mat='tusk'); a, m, t = V(q(.070, .105, -.03)), V(q(.115, .175, -.035)), V(q(.135, .245, -.050)); fn = H.R @ V((.35 * s, 0, -1.))
        rc(a, m, .040, .044, n=fn, f=.30, k=.03, bone=e, mat='ear'); rc(m, t, .044, .006, n=fn, f=.30, k=.02, bone=e, mat='ear'); rc(a + (0, .02, -.02), m * .4 + t * .6 + (0, 0, -.014), .026, .012, n=fn, f=.5, k=.008, bone=e, op=-1)
    JB['ear'] = tuple(H(.070, .105, -.03)); S.tube([(0, .72, .55), JB['tail1'], JB['tail2'], (0, .47, .660)], [.026, .018, .013, .008], 6, k=.03, bone='tail1', mat='tail'); S.H = H; S.J = JB; return S
# ------------------------------------------------------------------------------------------ lièvre / lapin (0,42 m)
JR = dict(pelvis=(0, .150, .105), lumbar=(0, .185, .030), thorax=(0, .160, -.050), neck1=(0, .165, -.095), neck2=(0, .185, -.115), head=(0, .205, -.130), jaw=(0, .188, -.150), tail1=(0, .130, .165), tail2=(0, .150, .190),
    scap=(.018, .175, -.070), hum=(.030, .110, -.105), rad=(.032, .075, -.070), can=(.028, .030, -.095), fpaw=(.027, .014, -.098), ftip=(.027, 0, -.118), fem=(.030, .135, .095), tib=(.050, .098, .035), met=(.044, .036, .120), hpaw=(.042, .012, .050), htip=(.042, 0, .015))
def rabbit():
    S = Sculpt(); S.cur_k = .025; J = JR; H = Head(J['head'], -16, 1.)
    S.tube([(0, .115, .140), (0, .135, .085), (0, .150, .020), (0, .138, -.045), (0, .135, -.095)], [.045, .066, .066, .054, .040], n=(1, 0, 0), f=.86, k=.03, bone='spine'); n = len(S.rows)
    for i, r in enumerate(S.rows): r[15] = S._id(S.bones, ['hips', 'spine', 'breath', 'chest'][min(3, i * 4 // n)])
    S.rc((0, .140, -.085), (0, .195, -.128), .040, .032, bone='neck1'); S.rc((0, .115, -.085), (0, .150, -.120), .032, .024, bone='neck1'); S.rc(J['tail1'], J['tail2'], .020, .017, k=.012, bone='tail1', mat='tail')
    rc = lambda a, c, ra, rb, **kw: S.rc(H(*a), H(*c), ra, rb, **{'bone': 'head', 'k': .015, **kw})
    rc((0, .006, -.002), (0, .006, -.030), .031, .030, n=(1, 0, 0), f=.86); rc((0, .000, -.035), (0, -.008, -.068), .025, .0145, n=(1, 0, 0), f=.88); rc((0, -.016, -.025), (0, -.019, -.055), .017, .010, bone='jaw'); rc((0, -.004, -.0815), (0, -.005, -.082), .0042, .004, k=.003, mat='nose')
    for s in (-1, 1):
        q = lambda x, y, z: (x * s, y, z); X = lambda p: V((p[0] * s, p[1], p[2])); k = 'l' if s < 0 else 'r'; e = f'ear_{k}'
        rc(q(.010, -.010, -.064), q(.011, -.011, -.068), .0095, .009, k=.006); rc(q(.0265, .010, -.034), q(.0265, .010, -.0335), .0085, .0085, k=.004, op=-1); rc(q(.0205, .010, -.0325), q(.0205, .010, -.0324), .0095, .0095, k=.0008, mat='eye'); rc(q(.018, .019, -.042), q(.027, .017, -.026), .0032, .003, k=.004)
        a, m, t = V(q(.012, .030, .004)), V(q(.026, .085, .022)), V(q(.032, .128, .028)); fn = H.R @ V((.5 * s, .2, -1.)); rc(a, m, .0095, .0150, n=fn, f=.28, k=.010, bone=e, mat='ear'); rc(m, t, .0150, .004, n=fn, f=.28, k=.010, bone=e, mat='ear'); rc(a + (.001 * s, .012, -.006), m * .35 + t * .65 + (0, 0, -.005), .005, .0065, n=fn, f=.5, k=.004, bone=e, op=-1)
        j = {a: X(b) for a, b in J.items()}; S.rc(j['scap'], j['hum'], .022, .020, n=(1, 0, 0), f=.7, bone=f'scap_{k}'); S.rc(j['hum'], j['rad'], .019, .013, bone=f'hum_{k}'); S.rc(j['rad'], j['can'], .0115, .0085, k=.012, bone=f'rad_{k}'); S.rc(j['can'], j['fpaw'] + (0, .002, 0), .0085, .0088, k=.008, bone=f'can_{k}'); S.rc(j['fpaw'], j['ftip'] + (0, .009, 0), .0100, .0082, k=.008, bone=f'fpaw_{k}', n=(0, 1, 0), f=.8)
        S.rc(j['fem'] + (0, .005, .004), j['tib'] + (0, .012, .010), .046, .032, n=(1, 0, 0), f=.62, k=.03, bone=f'fem_{k}'); S.rc(j['tib'], j['met'], .021, .0105, k=.018, bone=f'tib_{k}'); S.rc(j['met'], j['hpaw'], .0105, .0110, k=.008, bone=f'met_{k}'); S.rc(j['hpaw'], j['htip'] + (0, .009, 0), .0115, .0088, k=.008, bone=f'hpaw_{k}', n=(0, 1, 0), f=.8)
    J['ear'] = tuple(H(.012, .030, .004)); S.H = H; S.J = J; return S
# ------------------------------------------------------------------------------------------ corbeau (0,60 m, ailes étalées 1,15 m)
JC = dict(hips=(0, .185, .020), chest=(0, .215, -.030), neck1=(0, .262, -.085), head=(0, .300, -.110), jaw=(0, .292, -.130), tail1=(0, .165, .100))
def crow_bones():
    B = [('hips', -1, JC['hips']), ('chest', 0, JC['chest']), ('neck1', 1, JC['neck1']), ('head', 2, JC['head']), ('jaw', 3, JC['jaw']), ('tail1', 0, JC['tail1'])]
    for s, k in ((-1, 'l'), (1, 'r')):
        B += [(f'fold_{k}', 1, (.052 * s, .235, -.050))]; w = len(B); B += [(f'wa_{k}', 1, (.045 * s, .245, -.055)), (f'wb_{k}', w, (.200 * s, .245, -.030)), (f'wc_{k}', w + 1, (.345 * s, .245, -.070))]
        l = len(B); B += [(f'tib_{k}', 0, (.028 * s, .165, .010)), (f'met_{k}', l, (.030 * s, .085, .035)), (f'hpaw_{k}', l + 1, (.030 * s, .012, .010))]
    return B
def crow():
    S = Sculpt(); S.cur_k = .02
    S.tube([(0, .165, .105), (0, .180, .040), (0, .205, -.030), (0, .240, -.075)], [.030, .056, .068, .052], n=(1, 0, 0), f=.95, k=.03, bone='hips'); n = len(S.rows)
    for i, r in enumerate(S.rows): r[15] = S._id(S.bones, 'hips' if i < n * .5 else 'chest')
    S.rc((0, .240, -.075), (0, .288, -.105), .043, .034, bone='neck1', k=.03); S.rc((0, .300, -.108), (0, .304, -.128), .0345, .031, bone='head', k=.012); S.rc((0, .165, .10), (0, .150, .19), .026, .016, n=(0, 1, 0), f=.5, k=.02, bone='tail1')
    S.tube([(0, .305, -.145), (0, .303, -.180), (0, .292, -.208), (0, .282, -.218)], [.0165, .0125, .0065, .0015], 6, k=.008, n=(1, 0, 0), f=.7, mat='beak', bone='head'); S.tube([(0, .291, -.140), (0, .288, -.175), (0, .284, -.204)], [.0110, .0080, .0015], 6, k=.002, n=(1, 0, 0), f=.75, mat='beak', bone='jaw'); S.rc((0, .312, -.142), (0, .309, -.168), .011, .006, k=.006, bone='head')
    for s in (-1, 1):
        k = 'l' if s < 0 else 'r'; X = lambda *p: V((p[0] * s, p[1], p[2])); S.rc(X(.0245, .309, -.1355), X(.0246, .309, -.1356), .0072, .0072, k=.001, mat='eye', bone='head')
        S.tube([X(.045, .238, -.070), X(.062, .215, -.010), X(.046, .180, .070), X(.018, .160, .165)], [.022, .032, .024, .006], 8, n=X(1, .15, 0), f=.42, k=.010, bone=f'fold_{k}', mat='wing')
        S.rc(X(.027, .160, .012), X(.029, .105, .028), .026, .012, k=.015, bone=f'tib_{k}'); S.rc(X(.030, .098, .030), X(.030, .014, .010), .0052, .0045, k=.006, mat='claw', bone=f'met_{k}'); S.rc(X(.030, .085, .035), X(.030, .083, .034), .0068, .0066, k=.004, mat='claw', bone=f'met_{k}')
        for a, l in ((-.45, .036), (0, .044), (.45, .036), (3.1, .032)): d = X(np.sin(a), 0, -np.cos(a)); c = X(.030, .008, .010); S.tube([c, c + d * l * .5 + (0, .004, 0), c + d * l + (0, -.001, 0), c + d * l * 1.28 + (0, -.006, 0)], [.0048, .0042, .0034, .0008], 3, k=.003, mat='claw', bone=f'hpaw_{k}')
    S.J = JC; return S

# ------------------------------------------------------------------------------------------ pelage
def flow(sp, P, N):
    """Sens du poil : du museau vers la queue, retombant sur les flancs et les membres."""
    J = sp['S'].J; h = V(J['head']); d = np.zeros_like(P); d[:, 2] = 1.; d[:, 1] = -.45; leg = ss(sp['leg'] * 1.15, sp['leg'] * .8, P[:, 1]); d[:, 1] -= 2.4 * leg; nk = ss(sp['nz'] + .05 * sp['L'], sp['nz'] - .10 * sp['L'], P[:, 2]); d[:, 1] -= .9 * nk
    r = P - h; hd = np.exp(-((r / (sp['hr'])) ** 2).sum(1)); d[:, 1] += 1.1 * hd; d[:, 0] += .5 * np.sign(P[:, 0]) * hd
    d = d - N * (d * N).sum(1, keepdims=True); return d / (np.linalg.norm(d, axis=1, keepdims=True) + 1e-6)

def fur_shade(sp):
    k = sp['L']; J = sp['S'].J; C = lambda h: srgb(h)[None]
    def f(c):
        P, N, M = c.P0, c.N, c.M; g = lambda q: M.get(q, np.zeros(len(P))); n = len(P); F = flow(sp, P, N); cav = np.clip(c.cav, 0, 1); hl = sp['hair']
        a = lic(P, F, hl * .16, hl * 3.2, 15, 3); b = lic(P, F, hl * .38, hl * 4.5, 13, 4); cl = lic(P, F, hl * 1.1, hl * 7, 9, 5); mid = fbm(P / k, 14, 6, 4); big = fbm(P / k, 5, 7, 3)
        col = sp['coat'](P / k, N, mid, big, C, c); v = .55 * a + .30 * b + .15 * cl; q_ = sp.get('cont', .92); col = col * (.98 - q_ / 2 + q_ * v)[:, None]; col = lerp(col, col * 1.5 + .03, ss(.72, .95, a) * sp.get('tips', .35)); rough = .62 + .22 * a
        soft = np.zeros(n)
        for q, x, r, w in (('nose', C('191312'), .28, .3), ('eye', C('0b0706'), .05, 0), ('claw', C('15120f'), .4, .2), ('pad', C('1b1614'), .7, .3), ('hoof', C('1a1613'), .38, .4), ('antler', None, .5, 0), ('tusk', C('c9bb95'), .3, .2), ('beak', C('121113'), .30, .2), ('wing', None, .5, 0)):
            m = ss(.35, .65, g(q))
            if m.max() < .02: continue
            if q == 'antler': st = lic(P, c.F, .006, .08, 11, 9); x = lerp(C('4a3826'), C('9b8461'), st * .7 + .3 * mid); x = lerp(x, C('d8caa6'), ss(.75, 1., c.T) * .45)
            if q == 'wing': continue
            x = x * (1 - w * .5 + w * mid)[:, None]; col = lerp(col, x, m); rough = rough * (1 - m) + r * m; soft += m
        if g('eye').max() > .2 and 'iris' in sp:
            e = ss(.4, .6, g('eye')); q = P - np.array(sp['eye']) * np.sign(P[:, :1]) ** np.array([1, 2, 2]); q /= np.linalg.norm(q, axis=1, keepdims=True) + 1e-9; d = np.array(sp['gaze']) / np.linalg.norm(sp['gaze']); w = np.abs(q[:, 0]) * d[0] + q[:, 1] * d[1] + q[:, 2] * d[2]; col = lerp(col, C(sp['iris']), e * ss(.70, .80, w)); col = lerp(col, C('050404'), e * ss(.93, .955, w))
        glow = ss(.4, .6, g('eye')) * .5; col = col * (.55 + .45 * c.ao[:, None]) * (1 - .4 * cav[:, None]); h = ((a - .5) * hl * .16 + (b - .5) * hl * .30 + (cl - .5) * hl * .5) * (1 - np.clip(soft, 0, 1))
        return dict(rgb=col, rough=rough, glow=glow, height=h * sp.get('relief', 1.))
    return f

def deer_coat(stag):
    def f(P, N, mid, big, C, c):
        b = lerp(C('54412f'), C('75604a'), mid); b = lerp(b, C('392b20'), ss(.45, .95, N[:, 1]) * .55); b = lerp(b, C('9a8364'), ss(-.15, -.8, N[:, 1]) * ss(.62, .72, P[:, 1]) * .8); leg = ss(.72, .5, P[:, 1]); b = lerp(b, C('4a3828'), leg * .75); b = lerp(b, C('8a7356'), leg * ss(.1, .9, np.abs(N[:, 0]) * 0 - np.sign(P[:, 0]) * N[:, 0]) * .5)
        rp = ss(.42, .27, .10 * (mid - .5) + .07 * (big - .5) + np.linalg.norm((P - V((0, 1.02, .70))) / (1.05, 1.15, .62), axis=1)); b = lerp(b, C('a8977a'), rp * .8); b = lerp(b, C('2c2018'), ss(.38, .40, np.abs(P[:, 0]) / .17 + .1 * mid) * ss(.66, .3, rp) * ss(.05, .3, rp) * .6)
        nk = ss(-.42, -.62, P[:, 2]) * ss(.9, 1.0, P[:, 1]); b = lerp(b, C('43342a') if stag else C('66523f'), nk * (.7 if stag else .3)); L = (P - V(cervid.J['head'])); m = ss(-.27, -.33, L[:, 2] * .85 + L[:, 1] * .53); b = lerp(b, C('b9a98c'), m * ss(.2, -.5, N[:, 1]) * .8); b = lerp(b, C('36271b'), m * ss(-.2, .5, N[:, 1]) * .6)
        e = c.M.get('ear', np.zeros(len(P))); b = lerp(b, C('b9a486'), e * ss(.1, -.5, N[:, 2]) * .65); return lerp(b, C('8a6a48'), c.M.get('tail', np.zeros(len(P))) * .7)
    return f
def wolf_coat(P, N, mid, big, C, c):
    b = lerp(C('453f37'), C('665e52'), mid); s = ss(.05, .75, N[:, 1] + .5 * (big - .5) + .25 * (mid - .5)) * ss(.50, .62, P[:, 1]); b = lerp(b, C('24211e'), s * .8); b = lerp(b, C('85796a'), ss(-.05, -.7, N[:, 1]) * .6); leg = ss(.45, .32, P[:, 1]); b = lerp(b, C('74674f'), leg * .6)
    L = P - V(canid.J['head']); ch = np.exp(-((L - V((0, -.055, -.10))) / (.16, .038, .13)) ** 2 @ np.ones(3)); b = lerp(b, C('a59a86'), np.clip(ch, 0, 1) * .75); mz = ss(-.10, -.16, L[:, 2]) * ss(0, .5, N[:, 1]); b = lerp(b, C('5a4a3a'), mz * .7); e = c.M.get('ear', np.zeros(len(P))); b = lerp(b, C('6a4e38'), e * .5); t = ss(.44, .52, P[:, 2]) * ss(.40, .34, P[:, 1]); return lerp(b, C('171513'), t * .9)
def boar_coat(P, N, mid, big, C, c):
    b = lerp(C('2a2320'), C('4e4238'), mid); b = lerp(b, C('6b5a48'), ss(.5, .75, big) * .35); b = lerp(b, C('171311'), ss(.3, .9, N[:, 1]) * .6); b = lerp(b, C('16120f'), ss(.40, .28, P[:, 1]) * .85); L = P - V(JB['head']); b = lerp(b, C('7a6a58'), np.exp(-(((L - V((0, -.10, -.22))) / (.2, .05, .10)) ** 2).sum(1)) * .5); mud = ss(.45, .62, fbm(P, 7, 77, 4)) * ss(.75, .4, P[:, 1]); return lerp(b, C('5a4a37'), mud * .5)
def rabbit_coat(P, N, mid, big, C, c):
    b = lerp(C('4a3f33'), C('6a5c4b'), mid); b = lerp(b, C('3b2f24'), ss(.35, .75, mid) * ss(.1, .8, N[:, 1]) * .55); b = lerp(b, C('a39783'), ss(-.05, -.6, N[:, 1]) * .8); e = c.M.get('ear', np.zeros(len(P))); b = lerp(b, C('a98a72'), e * ss(.0, -.5, N[:, 2]) * .7); b = lerp(b, C('17120f'), e * ss(1.30, 1.37, P[:, 1] + .03 * mid) * .9); return lerp(b, C('dcd3c2'), c.M.get('tail', np.zeros(len(P))) * ss(.4, -.2, N[:, 1]) * .9)
def crow_coat(P, N, mid, big, C, c): b = lerp(C('0d0d11'), C('1c1d25'), mid); return lerp(b, C('232c44'), ss(.55, .75, big) * .5)

# ------------------------------------------------------------------------------------------ cartes de poil
FC = [(0, .34), (.34, .67), (.67, 1.)]
def tufts(cols): 
    def f(W, H):
        s = Sheet(W, H, cols[0]); s.strands(*FC[0], 44, .013, cols, 1, .10, clump=.5, len_=(.45, 1.), rough=.75, root=.42); s.strands(*FC[1], 36, .013, cols, 2, .14, .9, (.35, 1.), clump=.7, rough=.75, root=.30); s.strands(*FC[2], 60, .010, cols, 3, .08, clump=.3, len_=(.3, .95), rough=.75, root=.55); return s.out()
    return f
def fur_cards(sp, zones):
    """zones : [(masque(P,N,h), nb, écart, largeur, longueur, lever, retombée)]"""
    def f(H, bi):
        C = Cards(); rng = np.random.RandomState(3); h = H[0]; nb = len(bi)
        for zone, cnt, sep, w, L, up, dr in zones:
            hd = h.W[:, h.part.sc.bones.index('head')] + h.W[:, h.part.sc.bones.index('jaw')]; I = np.flatnonzero(zone(h.v, h.n, h) & (hd < .25)); rng.shuffle(I); out = []; F = flow(sp, h.v[I[:9000]], h.n[I[:9000]])
            for j, i in enumerate(I[:9000]):
                if len(out) >= cnt: break
                if out and (np.linalg.norm(h.v[out] - h.v[i], axis=1) < sep).any(): continue
                out.append(i); W = np.zeros(nb)
                for q, b in enumerate(h.part.sc.bones):
                    if b in bi: W[bi[b]] += h.W[i, q]
                l = L * rng.uniform(.75, 1.2); lay(C, h.v[i] - h.n[i] * L * .10, h.n[i], F[j] + rng.normal(0, .15, 3), w * rng.uniform(.8, 1.2), l, (FC[rng.randint(3)][0] + .005, .01, FC[0][1] + 0, .99) if False else (lambda q: (FC[q][0] + .005, .01, FC[q][1] - .005, .99))(rng.randint(3)), W, up * rng.uniform(.7, 1.2), dr, 2)
        return C
    return f

def crow_cards(H, bi):
    C = Cards(); nb = len(bi); rng = np.random.RandomState(5); one = lambda b: np.eye(nb)[bi[b]]; uv = lambda i: (FC[i][0] + .01, .01, FC[i][1] - .01, .99)
    def fe(p, d, L, w, n, b, c, sg=1): p, d, n = V(p), V(d), V(n); d = d / np.linalg.norm(d); s = np.cross(n, d); s = s / np.linalg.norm(s); t = np.linspace(0, 1, sg + 1)[:, None]; q = p + d * L * t + V((0, -.05 * L, 0)) * t * t; C.strip(q - s * w / 2, q + s * w / 2, n, uv(c), one(b))
    for s in (-1, 1):
        k = 'l' if s < 0 else 'r'; X = lambda x, y, z: V((x * s, y, z))
        for i in range(9): u = i / 8; fe(X(.05 + .15 * u, .243 - .001 * i, -.035 + .02 * u), X(.10 * u, 0, 1), .165, .050, (0, 1, 0), f'wa_{k}', 0)           # tertiaires
        for i in range(9): u = i / 8; fe(X(.20 + .145 * u, .245 - .001 * i, -.020 - .035 * u), X(.12 + .22 * u, 0, 1), .185, .046, (0, 1, 0), f'wb_{k}', 0)      # secondaires
        for i in range(9): u = i / 8; a = .35 + 1.12 * u; fe(X(.345 + .045 * u, .246 - .001 * i, -.062 - .018 * u), X(np.sin(a), 0, np.cos(a)), .205 + .045 * np.sin(u * 3.1), .040, (0, 1, 0), f'wc_{k}', 1, 2)      # primaires digitées
        for b, x0, x1, z0 in ((f'wa_{k}', .04, .20, -.065), (f'wb_{k}', .20, .345, -.055), (f'wc_{k}', .335, .40, -.085)):
            for r in range(2):
                for i in range(6): u = (i + .5) / 6; fe(X(x0 + (x1 - x0) * u, .250 - .002 * r, z0 + .028 * r + (0 if b[1] == 'a' else -.012 * u)), X(.15 + .3 * u, 0, 1), .085, .042, (0, 1, 0), b, 2)
        for i in range(7): u = i / 6; fe(X(.050 + .012 * np.sin(u * 3), .205 - .030 * u, .010 + .030 * i), X(-.16, -.20, 1), .155 - .01 * i, .036, X(1, .35, 0), f'fold_{k}', 1)           # aile pliée : rémiges
        for i in range(8): fe(X(.060, .230 - .012 * (i % 4), -.055 + .018 * i), X(-.05, -.30, 1), .062, .034, X(1, .4, 0), f'fold_{k}', 2)
    for i in range(9): a = (i - 4) / 4; fe((a * .014, .158 - .001 * abs(i - 4), .140), (a * .20, -.14, 1), .190 - .02 * abs(a), .036, (0, 1, 0), 'tail1', 0)
    for i in range(10): a = i * .7; fe((.026 * np.sin(a), .262 + .004 * i % 3, -.112 + .01 * np.cos(a)), (.3 * np.sin(a), -1, .15), .046, .022, (np.sin(a), .1, -.9), 'neck1', 2)
    return C
def crow_img(W, H):
    s = Sheet(W, H, '0b0b0f'); s.feather(*FC[0], '15161c', '0b0b0f', 1, .15, .42, '35436a', .4); s.feather(*FC[1], '121318', '09090c', 2, .2, .32, '3a4870', .4); s.feather(*FC[2], '17181f', '0d0d12', 3, .1, .44, '3a4a74', .4); return s.out()

def species(k):
    if k in ('cerf', 'biche'):
        st = k == 'cerf'; S = cervid.deer(st); parts = [(S, .0062, 2150 if st else 2350)]
        if st: A = Sculpt(); cervid.antlers(A, S.H, 1., .006, 2); parts.append((A, .0045, 760))
        sc = 1.0 if st else .88; sp = dict(S=S, L=1., leg=.72, nz=-.45, hr=(.16, .16, .22), hair=.011, relief=.55, cont=.62, tips=.2, coat=deer_coat(st), iris='2a160c', eye=tuple(S.H(.0425, .016, -.1165)), gaze=(.9, .1, -.35), fuzz=.5); hc = tuple(S.H(0, 0, -.16))
        zones = [(lambda P, N, h: (P[:, 2] < -.36) & (P[:, 1] > .92) & (P[:, 1] < 1.5) & (N[:, 2] < .35) & (N[:, 1] < .3), 90 if st else 14, .045, .065, .11 if st else .05, .22, .2), (lambda P, N, h: (np.abs(P[:, 0]) < .05) & (N[:, 1] > .5) & (P[:, 2] < .3) & (P[:, 2] > -.72), 16, .07, .05, .05, .25, .1), (lambda P, N, h: (N[:, 1] < -.7) & (P[:, 1] > .65) & (P[:, 1] < .95) & (np.abs(P[:, 2]) < .4), 16, .07, .06, .05, .25, .3), (lambda P, N, h: h.M.get('tail', N[:, 0] * 0) > .5, 14, .03, .05, .09, .3, .2)]
        return dict(sp=sp, parts=parts, B=bones(S.J), scale=sc, focus=[(hc, .20, 1.75), ((.118, .06, -.36), .10, 1.4), ((-.118, .06, -.36), .10, 1.4), ((.118, .06, .5), .10, 1.4), ((-.118, .06, .5), .10, 1.4)], soft=(70, lambda P: ss(.62, .80, P[:, 1]) * (1 - np.exp(-(((P - V(hc)) / .24) ** 2).sum(1)) ** .5)), img=tufts(('54412f', '5f4c3a', '75604a') if st else ('54412f', '6b5743', '806a52')), zones=zones, ao=.18)
    if k == 'loup':
        S = canid.wolf(); hc = (0, .82, -.60); sp = dict(S=S, L=1., leg=.44, nz=-.28, hr=(.10, .10, .16), hair=.015, relief=.85, cont=.70, coat=wolf_coat, iris='c08a2e', eye=tuple((V((.0300, .848, -.5995)) - V(canid.HC)) * canid.HK + V(canid.HC)), gaze=(.55, .05, -.8), tips=.25)
        zones = [(lambda P, N, h: (P[:, 2] < -.20) & (P[:, 2] > -.50) & (P[:, 1] > .55), 140, .030, .056, .085, .24, .12), (lambda P, N, h: (P[:, 2] > .41) & (P[:, 1] > .28), 80, .026, .046, .095, .24, .1), (lambda P, N, h: (N[:, 1] < -.5) & (P[:, 1] > .45) & (P[:, 2] > -.25) & (P[:, 2] < .30), 34, .045, .045, .055, .28, .25), (lambda P, N, h: (N[:, 1] > .5) & (P[:, 2] > -.22) & (P[:, 2] < .38), 50, .040, .048, .060, .20, .1), (lambda P, N, h: (np.abs(P[:, 2] - .42) < .06) & (P[:, 1] > .42) & (P[:, 1] < .66), 20, .035, .05, .06, .35, .2)]
        return dict(sp=sp, parts=[(S, .0045, 2650)], B=bones(S.J), scale=1.0, focus=[(hc, .17, 1.85)] + [((s * .09, .03, z), .07, 1.5) for s in (-1, 1) for z in (-.28, .33)], soft=(45, lambda P: ss(.38, .52, P[:, 1]) * ss(-.52, -.46, P[:, 2])), img=tufts(('332f2a', '4a443b', '665e52', '7a7162')), zones=zones, ao=.14)
    if k == 'sanglier':
        S = boar(); hc = tuple(S.H(0, 0, -.2)); sp = dict(S=S, L=1., leg=.38, nz=-.40, hr=(.16, .16, .26), hair=.024, relief=1.2, coat=boar_coat, iris='3a1c0e', eye=tuple(S.H(.066, .034, -.146)), gaze=(.8, .1, -.5), tips=.6)
        zones = [(lambda P, N, h: (np.abs(P[:, 0]) < .055) & (N[:, 1] > .5) & (P[:, 2] < .30) & (P[:, 2] > -.62), 90, .024, .055, .13, .70, .05), (lambda P, N, h: (P[:, 1] > .45) & (P[:, 2] < .5) & (P[:, 2] > -.55), 150, .050, .060, .090, .22, .15), (lambda P, N, h: (N[:, 1] < -.4) & (P[:, 1] > .30) & (P[:, 1] < .5) & (np.abs(P[:, 2]) < .5), 30, .06, .08, .09, .4, .4), (lambda P, N, h: (P[:, 2] > .60) & (P[:, 1] < .56), 12, .012, .03, .09, .3, .3)]
        return dict(sp=sp, parts=[(S, .0055, 2700)], B=bones(S.J, 2), scale=1.0, focus=[(hc, .24, 1.55)], soft=(60, lambda P: ss(.36, .5, P[:, 1]) * ss(-.58, -.48, P[:, 2])), img=tufts(('17120f', '3a3029', '5c4d3f', '7d6c58', '100c0a')), zones=zones, ao=.18)
    if k == 'lapin':
        S = rabbit(); hc = tuple(S.H(0, 0, -.03)); sp = dict(S=S, L=.25, leg=.05, nz=-.09, hr=(.04, .04, .06), hair=.007, relief=1.0, cont=.75, coat=rabbit_coat, iris='24130b', eye=tuple(S.H(.0205, .010, -.0325)), gaze=(.95, .1, -.2))
        zones = [(lambda P, N, h: P[:, 1] > .06, 120, .019, .022, .022, .22, .1), (lambda P, N, h: h.M['tail'] > .5, 16, .010, .022, .024, .6, 0)]
        return dict(sp=sp, parts=[(S, .0018, 1500)], B=bones(S.J, 2), scale=1.0, focus=[(hc, .05, 1.6)], soft=None, img=tufts(('54493c', '6a5c4b', '7d6e5b')), zones=zones, ao=.05)
    if k == 'corbeau':
        S = crow(); sp = dict(S=S, L=.3, leg=.10, nz=-.08, hr=(.03, .03, .03), hair=.012, relief=1.1, coat=crow_coat, tips=.2); return dict(sp=sp, parts=[(S, .0020, 1150)], B=crow_bones(), scale=1.0, focus=[((0, .30, -.14), .045, 1.6)], soft=None, img=crow_img, zones=None, ao=.05)

def make(out, k, tex=512):
    d = species(k); sp = d['sp']; parts = [Part('corps' if i == 0 else 'bois', S, r, t, d['focus'] if i == 0 else [], None, 1. if i == 0 else 1.1, soft=d['soft'] if i == 0 else None) for i, (S, r, t) in enumerate(d['parts'])]; L = sp['L']; s = d['scale']
    return assemble(k, parts, d['B'], fur_shade(sp), out, tex, place=Place(lambda v: v * s), aores=.018 * L ** .8, aoreach=d['ao'], tm=.004 * L, tb=.035 * L, card_h=.1875, card_img=d['img'], cards=crow_cards if k == 'corbeau' else fur_cards(sp, d['zones']), far=620)

if __name__ == '__main__':
    k = sys.argv[2] if len(sys.argv) > 2 else 'tout'
    for q in (['cerf', 'biche', 'sanglier', 'loup', 'lapin', 'corbeau'] if k == 'tout' else [k]): make(sys.argv[1], q, int(sys.argv[3]) if len(sys.argv) > 3 else 512)
