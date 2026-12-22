"""Loup et Écorché : même squelette, mêmes muscles (loup gris, garrot 0,80 m ; repère : -Z devant, sol y=0)."""
import numpy as np
from sculpt import *

# articulations (côté droit, x>0), en mètres pour un loup de 0,80 m au garrot
J = dict(
    pelvis=(0, .690, .290), lumbar=(0, .700, .110), thorax=(0, .690, -.120), neck1=(0, .690, -.300), neck2=(0, .765, -.410), head=(0, .835, -.500),
    jaw=(0, .795, -.545), tail1=(0, .690, .400), tail2=(0, .615, .475), tail3=(0, .500, .520), tail4=(0, .395, .545),
    scap=(.055, .770, -.215), hum=(.098, .565, -.335), rad=(.105, .425, -.225), can=(.092, .185, -.250), fpaw=(.092, .055, -.262), ftip=(.094, .0, -.315),
    fem=(.070, .635, .310), tib=(.105, .440, .190), met=(.085, .225, .385), hpaw=(.088, .050, .345), htip=(.090, .0, .285))

def bones(J, tail=4):
    B = [('hips', -1, J['pelvis']), ('spine', 0, J['lumbar']), ('chest', 1, J['thorax']), ('breath', 2, J['thorax']), ('neck1', 2, J['neck1']), ('neck2', 4, J['neck2']),
         ('head', 5, J['head']), ('jaw', 6, J['jaw'])]
    n = {b[0]: i for i, b in enumerate(B)}
    while f'tail{tail + 1}' in J: tail += 1
    for i in range(1, tail + 1): B.append((f'tail{i}', 0 if i == 1 else len(B) - 1, J[f'tail{i}']))
    for s, k in ((-1, 'l'), (1, 'r')):
        m = lambda p: (p[0] * s, p[1], p[2])
        if 'ear' in J: B.append((f'ear_{k}', n['head'], m(J['ear'])))
        p = n['chest']
        for q in ('scap', 'hum', 'rad', 'can', 'fpaw'): B.append((f'{q}_{k}', p, m(J[q]))); p = len(B) - 1
        p = n['hips']
        for q in ('fem', 'tib', 'met', 'hpaw'): B.append((f'{q}_{k}', p, m(J[q]))); p = len(B) - 1
    return B

def paw(S, s, k, c, tip, bone, r=.021, claws=True, mat='skin', km=.012, toe=1.):
    """Patte de loup : quatre doigts arqués, coussinets, griffes."""
    c = np.array(c); x = c[0] * s; z0 = c[2]; zt = tip[2]
    S.rc((x, .040, z0 + .004), (x, .026, z0 - .030), r * 1.15, r * 1.05, k=km, mat=mat, bone=bone)
    S.rc((x, .013, z0 - .004), (x, .012, z0 - .022), r * .62, r * .6, k=km * .5, mat='pad', bone=bone)
    for i, u in enumerate((-1.5, -.5, .5, 1.5)):
        L = (zt - z0) * (1. if abs(u) < 1 else .78) * toe; dx = u * r * .72
        a = (x + dx * .8, .036, z0 - .018); b = (x + dx * 1.15, .034, z0 + L * .55); d = (x + dx * 1.35, .013, z0 + L * .93)
        S.rc(a, b, r * .50, r * .50, k=km * .45, mat=mat, bone=bone); S.rc(b, d, r * .52, r * .46, k=km * .3, mat=mat, bone=bone)
        S.rc((d[0], .008, d[2] + .004), (d[0], .008, d[2] - .004), r * .4, r * .4, k=km * .2, mat='pad', bone=bone)
        if claws: S.rc((d[0], .018, d[2] - r * .25), (d[0] + u * .001, .004, d[2] - r * 1.05), r * .19, r * .05, k=.002, mat='claw', bone=bone)

def fore_paw(S, s, k, j, ca, fp, b, raw, km, K):
    X = lambda *p: np.array((p[0] * s, p[1], p[2])) * S.rs
    S.rc(ca + X(0, .012, 0), ca + X(0, -.012, 0), .0170, .0165, k=km, bone=b, mat='bone' if raw else None); S.rc(ca + X(.003, .004, .012), ca + X(.004, .002, .026), .008, .0085, k=km, bone=b, mat='bone' if raw else None)
    for i, dx in enumerate((-.0105, -.0035, .0035, .0105)):
        S.rc(ca + X(dx * .8, -.012, -.003), fp + X(dx * 1.25, -.006, -.002), .0072, .0078, k=K(.003, .012), bone=b, mat='bone' if raw else None)
        if raw: S.rc(ca + X(dx * .8, 0, -.0165), fp + X(dx * 1.25, -.012, -.014), .0028, .0026, k=.002, bone=b, mat='tendon')
    S.rc(ca + X(0, -.01, .015), fp + X(0, .004, .014), .0075, .008, k=km, bone=b, mat='tendon' if raw else None)
    S.rc(fp + X(0, .006, .012), fp + X(0, -.006, .010), .012, .012, k=km, bone=b, mat='tendon' if raw else None)
    paw(S, s, k, j['fpaw'], j['ftip'], f'fpaw_{k}', .0235 if not raw else .0215, mat='tendon' if raw else 'skin', toe=1.25 if raw else 1.)

def hind_paw(S, s, k, j, ho, hp, cal, b, raw, km, K):
    X = lambda *p: np.array((p[0] * s, p[1], p[2])) * S.rs
    S.rc(cal, ho + X(0, -.010, .004), .0105, .015, k=km, bone=b, mat='bone' if raw else None); S.rc(ho + X(0, .006, -.004), ho + X(0, -.014, -.004), .0150, .0145, k=km, bone=b, mat='bone' if raw else None)
    for i, dx in enumerate((-.0100, -.0034, .0034, .0100)):
        S.rc(ho + X(dx * .8, -.014, -.002), hp + X(dx * 1.2, -.004, 0), .0072, .0076, k=K(.003, .012), bone=b, mat='bone' if raw else None)
        if raw: S.rc(ho + X(dx * .8, .0, -.017), hp + X(dx * 1.2, -.008, -.012), .0026, .0024, k=.002, bone=b, mat='tendon')
    S.rc(cal + X(0, -.008, .0), hp + X(0, .004, .015), .0070, .0075, k=km, bone=b, mat='tendon' if raw else None)
    S.rc(hp + X(0, .006, .012), hp + X(0, -.004, .010), .0115, .0115, k=km, bone=b, mat='tendon' if raw else None)
    paw(S, s, k, j['hpaw'], j['htip'], f'hpaw_{k}', .0215 if not raw else .020, mat='tendon' if raw else 'skin', toe=1.25 if raw else 1.)


def hoof_leg(S, s, ca, fp, tip, b, bf, raw, cal=None):
    """Canon, tendons fléchisseurs, boulet, paturon, deux onglons et ergots."""
    X = lambda *p: np.array((p[0] * s, p[1], p[2])) * S.rs; m = 'bone' if raw else None; tm = 'tendon' if raw else None; t = np.array((tip[0] * s, tip[1], tip[2]))
    if cal is not None:
        S.rc(cal, ca + X(0, -.012, .006), .0115, .0165, k=.010, bone=b, mat=m); S.rc(cal + X(0, -.004, .002), ca * .6 + fp * .4 + X(0, 0, .016), .0085, .0080, k=.008, bone=b, mat=tm)
    S.rc(ca + X(0, .016, -.002), ca + X(0, -.020, -.002), .0205, .0175, k=.012, n=(1, 0, 0), f=1.08, bone=b, mat=m)
    if cal is None: S.rc(ca + X(.002, .008, .014), ca + X(.002, -.004, .020), .011, .010, k=.010, bone=b, mat=m)
    S.rc(ca, fp, .0150, .0135, k=.012, bone=b, mat=m)
    S.rc(ca + X(0, -.02, .016), fp + X(0, .012, .015), .0085, .0095, k=.006, bone=b, mat=tm)
    S.rc(fp + X(-.007, .002, 0), fp + X(.007, .002, 0), .0165, .0165, k=.012, bone=b, mat=m)
    for d in (-1, 1):
        o = np.array((d * .0115 * S.rs, 0, 0)); h = t + o * 1.05; g = np.array((0, .038, .022)) * S.rs
        S.rc(fp + o * .7, t + o + g, .0120, .0125, k=.008, bone=bf, mat=m)
        S.rc(t + o * 1.0 + np.array((0, .034, .020)) * S.rs, t + o * 1.1 + np.array((0, .014, .010)) * S.rs, .0140, .0165, k=.002, bone=bf, mat='hoof', n=(1, 0, 0), f=.74)
        S.rc(t + o * 1.1 + np.array((0, .013, .020)) * S.rs, t + o * .9 + np.array((0, .0075, -.014)) * S.rs, .0130, .0068, k=.003, bone=bf, mat='hoof', n=(1, 0, 0), f=.80)
        S.rc(fp + o * 1.1 + X(0, -.006, .018), fp + o * 1.3 + X(0, -.022, .026), .0070, .0045, k=.003, bone=bf, mat='hoof')

def body(S, J, raw=False, T=None, rs=1., rl=1., foot='paw', core=True):
    """Muscles. raw : écorché (sillons nets, tendons, os) ; sinon masses fondues sous la peau."""
    K = (lambda a, b: a if raw else b); j = {k: np.array(v, float) for k, v in J.items()}
    V = np.array; kM = K(.006, .034); kB = K(.010, .05)
    # T : place les repères du tronc du loup dans celui d'une autre espèce ; rs : échelle des rayons ; rl : bas des pattes
    T = T or (lambda p: p); S.rs = rs
    A = lambda *p: V(T(V(p, float))); AL = lambda P: [A(*p) for p in P]
    # --- cage thoracique et colonne
    if raw:
        if core: S.tube(AL([(0, .640, -.30), (0, .600, -.20), (0, .590, -.06), (0, .630, .06)]), [.052, .088, .094, .058], n=(1, 0, 0), f=.80, k=.02, mat='deep', bone='breath')
        S.tube(AL([(0, .640, .03), (0, .655, .14), (0, .665, .26)]), [.055, .046, .062], n=(1, 0, 0), f=1.1, k=.02, mat='deep', bone='spine')
        for i in range(12):                                         # côtes
            u = i / 11; z = -.300 + .335 * u; w = .062 + .052 * np.sin(np.pi * min(1, .22 + u * .75)); d = .13 + .085 * np.sin(np.pi * min(1, .25 + u * .62)); 
            for s in (-1, 1):
                top = V((.016 * s, .720 - .01 * u, z))
                P = [top, V((w * .95 * s, .712 - d * .22, z + .018)), V((w * 1.12 * s, .705 - d * .60, z + .040)), V((w * .80 * s, .700 - d * 1.0, z + .044 - .03 * (u > .7)))]
                if u < .8: P.append(V((.020 * s, .690 - d * 1.13, z + .015)))
                S.tube(AL(P), [.0055, .0068, .0062, .0056, .005], 6, k=.004, mat='bone', bone='breath')
        for i in range(24):                                         # apophyses épineuses
            u = i / 23; z = -.31 + .70 * u; y = np.interp(z, [-.31, -.2, 0, .2, .39], [.725, .748, .735, .738, .70])
            h = np.interp(z, [-.31, -.20, 0, .39], [.045, .062, .030, .018])
            S.rc(A(0, y - .012, z), A(0, y + h, z + h * .45), .010, .0065, k=.006, mat='bone', bone='chest' if z < -.02 else ('spine' if z < .2 else 'hips'), n=(1, 0, 0), f=.6)
            S.rc(A(-.018, y - .008, z), A(.018, y - .008, z), .009, .009, k=.006, mat='bone', bone='chest' if z < -.02 else ('spine' if z < .2 else 'hips'))
    else:
        S.tube(AL([(0, .625, -.330), (0, .600, -.23), (0, .580, -.09), (0, .600, .05), (0, .640, .16), (0, .665, .28)]), [.082, .118, .128, .112, .088, .088], n=(1, 0, 0), f=.80, k=.05, bone='breath')
        S.tube(AL([(0, .700, -.25), (0, .690, 0), (0, .700, .22), (0, .690, .36)]), [.060, .056, .058, .050], k=.05, bone='spine')
        S.rc(A(0, .535, -.27), A(0, .520, -.05), .045, .05, k=.06, bone='breath')
    S.rc(A(0, .690, .27), A(0, .672, .385), .050, .034, k=kB, bone='hips', mat='deep' if raw else None)
    for s in (-1, 1):
        k = 'l' if s < 0 else 'r'; m = lambda p: V((p[0] * s, p[1], p[2])); q = {a: m(b) for a, b in j.items()}; X = lambda *p: V((p[0] * s, p[1], p[2])) * rs; Y = lambda *p: A(p[0] * s, p[1], p[2])
        n = lambda x, y, z: (x * s, y, z)
        # dos : long dorsal, ilio-costal
        S.tube(([Y(.030, .752, -.24), Y(.036, .735, -.08), Y(.038, .735, .10), Y(.034, .728, .27)]), [.018, .027, .031, .020], k=kM, bone='spine', mat='muscle')
        S.tube(([Y(.060, .722, -.20), Y(.068, .702, -.04), Y(.062, .702, .10), Y(.050, .705, .22)]), [.010, .018, .020, .012], k=kM, bone='spine', mat='muscle')
        # grand dorsal (nappe), grand dentelé (doigts sur les côtes)
        S.mus(Y(.045, .735, .04), Y(.098, .545, -.215), .046, .55, X(.030, 0, 0), .3, n=n(.94, .25, .1), f=.30, k=kM, mat='muscle', bone='chest')
        S.mus(Y(.050, .740, -.06), Y(.100, .570, -.225), .040, .5, X(.026, 0, 0), .35, n=n(.94, .25, .1), f=.32, k=kM, mat='muscle', bone='chest')
        if raw:
            for i in range(6): S.mus(Y(.075, .640, -.24 + .012 * i), Y(.100 - .003 * i, .560 - .008 * i, -.18 + .042 * i), .013, .6, X(.012, 0, 0), .3, n=n(1, 0, 0), f=.5, k=.004, mat='muscle', bone='breath')
        # abdominaux obliques, droit
        S.mus(Y(.075, .600, -.02), Y(.060, .665, .27), .045, .45, X(.018, -.030, 0), .3, n=n(1, -.3, 0), f=K(.28, .5), k=kM, mat='muscle', bone='spine')
        S.mus(Y(.060, .540, -.02), Y(.058, .620, .27), .034, .45, X(.010, -.018, 0), .3, n=n(.8, -.6, 0), f=K(.32, .5), k=kM, mat='muscle', bone='spine')
        S.mus(Y(.020, .497, -.14), Y(.018, .600, .27), .024, .4, (0, -.012, 0), .5, n=(0, 1, 0), f=.6, k=kM, mat='muscle', bone='breath')
        # pectoraux
        S.mus(Y(.012, .560, -.33), Y(.080, .500, -.275), .034, .45, X(0, -.010, -.012), .4, k=kM, mat='muscle', bone='chest')
        S.mus(Y(.014, .515, -.24), Y(.085, .490, -.235), .034, .5, (0, -.006, 0), .5, k=kM, mat='muscle', bone='chest')
        S.mus(Y(.018, .492, -.08), Y(.085, .505, -.24), .030, .5, X(.006, -.010, 0), .35, k=kM, mat='muscle', bone='breath')
        # --- épaule
        sc, sh, el, ca = q['scap'], q['hum'], q['rad'], q['can']; b = f'scap_{k}'
        S.rc(sc + X(.004, .0, .015), sh + X(-.010, .02, 0), .034, .020, n=n(.95, .3, 0), f=.38, k=kM, bone=b, mat='bone' if raw else None)
        S.mus(sc + X(.012, -.006, -.040), sh + X(.004, .010, -.012), .026, .5, X(.006, 0, -.010), .4, k=kM, bone=b, mat='muscle')      # sus-épineux
        S.mus(sc + X(.012, -.012, .030), sh + X(.010, -.006, .008), .027, .45, X(.010, 0, .006), .35, n=n(1, .2, 0), f=.75, k=kM, bone=b, mat='muscle')   # sous-épineux
        S.rc(sc + X(.018, -.02, -.006), sh + X(.016, .02, -.002), .007, .008, k=K(.004, .02), bone=b, mat='tendon')                      # épine de l'omoplate
        S.mus((sc + sh) / 2 + X(.020, .01, .018), sh * .45 + el * .55 + X(.010, 0, 0), .024, .5, X(.008, 0, 0), .3, n=n(1, 0, 0), f=.7, k=kM, bone=b, mat='muscle')    # deltoïde
        S.mus(Y(.020, .765, -.17), sc * .55 + sh * .45 + X(.012, 0, -.006), .034, .45, X(.018, 0, 0), .4, n=n(.9, .45, 0), f=.3, k=kM, bone='chest', mat='muscle')     # trapèze
        S.mus(Y(.020, .775, -.27), sc + X(.010, -.05, -.03), .032, .5, X(.010, 0, 0), .4, n=n(.9, .45, 0), f=.4, k=kM, bone='chest', mat='muscle')
        b = f'hum_{k}'; ole = el + X(.004, .022, .034)
        S.rc(sh, el, .022, .019, k=kM, bone=b, mat='deep' if raw else None)
        S.mus(sc * .62 + sh * .38 + X(.004, 0, .055), ole, .042, .45, X(.010, .0, .024), .28, n=n(1, 0, 0), f=.62, k=kM, bone=b, mat='muscle')          # triceps, long
        S.mus(sh + X(.012, .012, .030), ole + X(.006, .002, -.006), .030, .45, X(.012, 0, .010), .3, n=n(1, 0, 0), f=.7, k=kM, bone=b, mat='muscle')     # triceps, latéral
        S.mus(sh + X(-.002, .010, -.018), el + X(-.004, -.018, -.010), .024, .5, X(0, 0, -.014), .3, k=kM, bone=b, mat='muscle')                        # biceps
        S.mus(Y(.050, .74, -.40), sh * .35 + el * .65 + X(.006, 0, -.016), .032, .55, X(.024, -.02, -.030), .35, n=n(1, 0, -.4), f=.55, k=kM, bone='chest', mat='muscle')   # brachio-céphalique
        # --- avant-bras
        b = f'rad_{k}'
        S.rc(el, ca, .017, .0135, k=K(.006, .015), bone=b, mat='bone' if raw else None); S.rc(ole, el * .35 + ca * .65 + X(0, 0, .010), .010, .006, k=K(.005, .015), bone=b, mat='bone' if raw else None)
        km = K(.004, .018)
        S.mus(el + X(.008, .016, -.014), ca + X(.002, .014, -.014), .0235, .30, X(.004, 0, -.010), .20, seg=9, k=km, bone=b, mat='muscle')               # extenseur radial
        S.mus(el + X(.016, .010, .000), ca + X(.010, .010, -.006), .0165, .32, X(.006, 0, 0), .22, seg=9, k=km, bone=b, mat='muscle')
        S.mus(el + X(.012, .004, .016), ca + X(.010, .010, .014), .0170, .33, X(.004, 0, .010), .22, seg=9, k=km, bone=b, mat='muscle')
        S.mus(el + X(-.010, .012, .018), ca + X(-.002, .012, .020), .0205, .30, X(-.004, 0, .010), .20, seg=9, k=km, bone=b, mat='muscle')              # fléchisseurs
        # --- carpe, métacarpe
        b = f'can_{k}'; fp = q['fpaw']; S.rs = rl
        if foot == 'hoof': hoof_leg(S, s, ca, fp, j['ftip'], b, f'fpaw_{k}', raw)
        else:
            fore_paw(S, s, k, j, ca, fp, b, raw, km, K)
        S.rs = rs
        # --- cuisse
        hi, st, ho, hp = q['fem'], q['tib'], q['met'], q['hpaw']; b = f'fem_{k}'; il = Y(.052, .735, .225); isc = Y(.040, .662, .405)
        S.rc(il, isc, .020, .020, k=K(.008, .04), bone='hips', mat='bone' if raw else None)
        S.rc(hi, st, .024, .022, k=kM, bone=b, mat='deep' if raw else None); S.rc(hi + X(.020, .02, .01), hi + X(.022, -.005, .005), .014, .014, k=kM, bone=b, mat='tendon' if raw else None)
        S.mus(il + X(-.004, .0, .0), hi + X(.022, .012, .010), .040, .5, X(.012, .012, .006), .4, n=n(.9, .4, 0), f=.7, k=kM, bone='hips', mat='muscle')     # fessier moyen
        S.mus(Y(.022, .715, .335), hi + X(.022, -.030, .010), .032, .45, X(.018, .006, .012), .4, n=n(.9, .3, .3), f=.7, k=kM, bone='hips', mat='muscle')    # fessier superficiel
        S.mus(il + X(.006, -.02, -.004), st + X(.006, .034, .006), .034, .45, X(.012, 0, -.018), .35, n=n(.8, 0, -.6), f=.6, k=kM, bone=b, mat='muscle')     # tenseur du fascia
        S.mus(hi + X(.004, -.004, -.026), st + X(.0, .016, -.014), .042, .45, X(.004, 0, -.024), .35, k=kM, bone=b, mat='muscle')                            # quadriceps
        S.mus(isc + X(.012, .006, -.014), st + X(.016, -.030, .030), .056, .45, X(.022, .018, .012), .30, n=n(1, 0, .15), f=.60, k=kM, bone=b, mat='muscle')      # biceps fémoral
        S.mus(isc + X(.006, .0, .0), st * .62 + ho * .38 + X(.012, 0, .024), .036, .42, X(.010, -.004, .030), .26, n=n(1, 0, 0), f=.75, k=kM, bone=b, mat='muscle')      # semi-tendineux
        S.mus(isc + X(-.010, -.004, -.004), st * .72 + ho * .28 + X(-.018, 0, .014), .036, .42, X(-.010, 0, .016), .28, n=n(1, 0, 0), f=.75, k=kM, bone=b, mat='muscle')    # semi-membraneux
        S.mus(hi + X(-.020, .010, -.010), st + X(-.018, .0, .012), .034, .45, X(-.010, 0, 0), .35, n=n(1, 0, 0), f=.75, k=kM, bone=b, mat='muscle')                 # adducteurs
        S.rc(st + X(0, .012, -.016), st + X(0, -.022, -.012), .015, .011, k=km, bone=b, mat='bone' if raw else None)                                          # rotule
        # --- jambe
        b = f'tib_{k}'; cal = ho + X(.0, .014, .022)
        S.rc(st, ho, .019, .0125, k=km, bone=b, mat='bone' if raw else None)
        S.mus(st + X(.010, .014, .030), cal, .031, .30, X(.004, .006, .022), .16, seg=9, k=km, bone=b, mat='muscle')                              # gastrocnémien + tendon d'Achille
        S.mus(st + X(-.012, .010, .028), cal + X(-.003, 0, 0), .027, .30, X(-.004, .004, .018), .16, seg=9, k=km, bone=b, mat='muscle')
        S.mus(st + X(.006, -.012, -.010), ho + X(-.002, .012, -.014), .0215, .32, X(.004, 0, -.008), .2, seg=9, k=km, bone=b, mat='muscle')        # tibial crânial
        S.mus(st + X(.016, -.010, .006), ho + X(.010, .012, .002), .0165, .35, X(.006, 0, .004), .22, seg=9, k=km, bone=b, mat='muscle')
        S.rc(st * .45 + ho * .55 + X(.0, .008, .040), cal, .0050, .0052, k=K(.004, .010), bone=b, mat='tendon')
        # --- jarret, métatarse
        b = f'met_{k}'; S.rs = rl
        if foot == 'hoof': hoof_leg(S, s, ho, hp, j['htip'], b, f'hpaw_{k}', raw, cal)
        else:
            hind_paw(S, s, k, j, ho, hp, cal, b, raw, km, K)
        S.rs = rs
    S.rs = 1.

def neck(S, J, raw=False):
    K = (lambda a, b: a if raw else b); kM = K(.006, .035); V = np.array
    if raw:
        S.tube([(0, .675, -.26), J['neck1'], J['neck2'], J['head']], [.045, .040, .034, .034], k=.02, mat='deep', bone='neck1')
        for i in range(6):
            u = i / 5; p = V(J['neck1']) * (1 - u) + V(J['head']) * u; p[1] += .012 * np.sin(u * 3.14)
            S.rc(p + (0, .03, .0), p + (0, .062 - .012 * u, .016), .012, .006, k=.006, mat='bone', bone='neck1' if u < .5 else 'neck2', n=(1, 0, 0), f=.7)
        S.tube([(0, .615, -.350), (0, .690, -.440), (0, .775, -.520)], [.013, .014, .014], k=.004, mat='tendon', bone='neck1')   # trachée
    else:
        S.tube([(0, .655, -.26), (0, .680, -.34), (0, .760, -.42), (0, .825, -.50)], [.108, .098, .082, .066], n=(1, 0, 0), f=.86, k=.05, bone='neck1')
        S.rc((0, .60, -.33), (0, .70, -.45), .070, .055, k=.05, bone='neck1')
    for s in (-1, 1):
        X = lambda *p: V((p[0] * s, p[1], p[2])); n = lambda x, y, z: (x * s, y, z)
        S.mus(X(.030, .770, -.25), X(.040, .858, -.500), .034, .45, X(.018, -.012, -.010), .45, n=n(1, .2, 0), f=.75, k=kM, mat='muscle', bone='neck1')     # splénius
        S.mus(X(.052, .720, -.28), X(.042, .835, -.505), .032, .5, X(.020, -.020, -.014), .42, n=n(1, 0, 0), f=.75, k=kM, mat='muscle', bone='neck2')       # omo-transversaire
        S.mus(X(.050, .650, -.345), X(.044, .815, -.515), .030, .5, X(.018, -.020, -.024), .42, k=kM, mat='muscle', bone='neck1')                             # cléido-mastoïdien
        S.mus(X(.018, .585, -.340), X(.038, .785, -.525), .024, .45, X(.012, -.018, -.030), .42, k=kM, mat='muscle', bone='neck1')                              # sterno-céphalique
        S.mus(X(.012, .765, -.27), X(.016, .870, -.490), .024, .5, X(.006, 0, -.004), .5, k=kM, mat='muscle', bone='neck1')

def wolf_head(S, h=(0, .835, -.500)):
    """Tête de loup, poil ras : front large, stop doux, museau long, commissure, oreilles en cornet."""
    b = 'head'; V = np.array; o = V(h); H = lambda x, y, z: V((x, y, z)) + o
    # dans le repère de la tête : museau vers -Z légèrement plongeant
    S.rc(H(0, .012, -.005), H(0, .018, -.070), .060, .058, n=(1, 0, 0), f=1.12, k=.04, bone=b)
    S.rc(H(0, .000, -.080), H(0, -.012, -.150), .046, .034, n=(1, 0, 0), f=1.0, k=.030, bone=b)
    S.rc(H(0, -.004, -.140), H(0, -.018, -.262), .0290, .0205, n=(1, 0, 0), f=1.02, k=.018, bone=b)     # chanfrein
    S.rc(H(0, -.022, -.130), H(0, -.031, -.252), .0265, .0190, n=(1, 0, 0), f=1.15, k=.012, bone=b)     # babines hautes
    S.rc(H(0, -.0165, -.276), H(0, -.0205, -.281), .0130, .0120, n=(1, 0, 0), f=1.15, k=.004, mat='nose', bone=b)
    S.rc(H(0, -.050, -.075), H(0, -.053, -.225), .0215, .0130, n=(1, 0, 0), f=1.15, k=.006, bone='jaw')         # mandibule
    S.rc(H(0, -.045, -.020), H(0, -.048, -.080), .036, .026, k=.03, bone='jaw')
    for s in (-1, 1):
        X = lambda x, y, z: H(x * s, y, z)
        S.rc(X(.040, -.010, -.035), X(.036, -.030, -.085), .034, .026, k=.03, bone=b)                       # masséter, joue
        S.rc(X(.052, .012, -.055), X(.034, .008, -.100), .015, .011, k=.02, bone=b)                          # arcade zygomatique
        S.rc(X(.018, .038, -.086), X(.036, .034, -.074), .013, .012, k=.018, bone=b)                         # arcade sourcilière
        S.rc(X(.036, .014, -.108), X(.034, .015, -.103), .0125, .0125, k=.006, bone=b, op=-1)                 # orbite
        S.rc(X(.0305, .013, -.1000), X(.0300, .013, -.0995), .0125, .0125, k=.0012, mat='eye', bone=b)
        S.rc(X(.022, .024, -.110), X(.043, .020, -.094), .0045, .0040, k=.005, bone=b)                        # paupières
        S.rc(X(.022, .005, -.113), X(.042, .003, -.097), .0042, .0040, k=.006, bone=b)
        S.rc(X(.0075, -.0165, -.288), X(.0105, -.0185, -.280), .0036, .0030, k=.002, mat='nose', bone=b, op=-1)
        S.rc(X(.0235, -.0400, -.232), X(.0350, -.0350, -.105), .0024, .0034, k=.005, bone=b, op=-1)            # fente de la gueule
        # oreille : cornet creusé
        a = X(.040, .055, -.014); t = X(.058, .148, -.016)
        S.rc(a, a * .5 + t * .5, .031, .023, n=(0.35 * s, 0, 1), f=.42, k=.018, bone=f'ear_{"l" if s < 0 else "r"}', mat='ear')
        S.rc(a * .5 + t * .5, t, .023, .0055, n=(0.35 * s, 0, 1), f=.42, k=.008, bone=f'ear_{"l" if s < 0 else "r"}', mat='ear')
        S.rc(a + V((.006 * s, .012, -.020)), a * .2 + t * .8 + V((.004 * s, 0, -.013)), .021, .008, n=(0.45 * s, 0, 1), f=.55, k=.006, bone=f'ear_{"l" if s < 0 else "r"}', op=-1)

def wolf_tail(S, J, fat=1.):
    S.tube([(0, .690, .365), J['tail1'], J['tail2'], J['tail3'], J['tail4'], (0, .33, .553)], [.040 * fat, .040 * fat, .050 * fat, .052 * fat, .038 * fat, .010], 8, k=.03, bone='tail1')
    # réattribue les os le long de la queue
    names = ['tail1', 'tail1', 'tail2', 'tail3', 'tail4']; n = len(S.rows)
    for i in range(40): S.rows[n - 40 + i][15] = S._id(S.bones, names[i // 8])

HK, HC = 1.20, (0, .815, -.465)
def wolf():
    S = Sculpt(); j = dict(J); j['ear'] = (.040, .885, -.512); S.J = j
    body(S, j); neck(S, j); n = len(S.rows); wolf_head(S); K, C = HK, np.array(HC)
    for r in S.rows[n:]:                                                      # tête à la bonne taille pour ce corps
        for i in (0, 3, 16): r[i:i + 3] = (np.array(r[i:i + 3]) - C) * K + C
        for i in (6, 7, 12, 19): r[i] *= K
    j['ear'] = tuple((np.array(j['ear']) - C) * K + C); j['jaw'] = tuple((np.array(j['jaw']) - C) * K + C); wolf_tail(S, j)
    return S
