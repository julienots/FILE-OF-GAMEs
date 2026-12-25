"""L'arbre-cœur à 5 stades, la source, la goutte, la cosse, le rejeton."""
from formes import *
S = "/home/user/FILE-OF-GAMEs/seve/decor/" if False else __import__("os").path.abspath(__file__).split("outils")[0] + "decor/"
ECORCE = V(.74, .53, .37); SOMBRE = V(.55, .37, .27); TERRE = V(.60, .46, .32); SEVE = V(1, .72, .2)
def feuille_grande(base, dir, haut, L, l, couleurs, courb=.5, lueur=.0):
    """Grande feuille nervurée, bombée, 5×9."""
    d = nrm(V(*dir)); h = nrm(V(*haut) - d * (V(*haut) @ d)); s = np.cross(d, h); n, k = 10, 5; P = []; C = []; U = []; b, t = map(np.array, couleurs)
    for i in range(n):
        f = i / (n - 1); w = l * (np.sin(np.pi * f ** .72) ** .8) * .5 + .012; o = V(*base) + d * L * f + h * L * courb * (.55 * np.sin(f * 2.2) - .75 * f * f)
        for j in range(k):
            g = j / (k - 1) * 2 - 1; P.append(o + s * w * g + h * (abs(g) ** 1.5 * w * .42 - .015 * (g == 0))); ond = 1 + .13 * np.cos(f * 26 - abs(g) * 5)
            C.append((b + (t - b) * f ** .8) * (1.12 if g == 0 else .86 + .14 * abs(g)) * ond); U.append((.5 + g / 2, f))
    i = (np.arange(n - 1)[:, None] * k + np.arange(k - 1)).ravel(); T = np.r_[np.c_[i, i+1, i+k], np.c_[i+1, i+k+1, i+k]]; P = np.array(P); a = P.reshape(n, k, 3)
    N = nrm(np.cross(np.gradient(a, axis=0), np.gradient(a, axis=1))).reshape(-1, 3); N *= np.sign((N @ h).sum()); return M(P, nrm(N + V(0, .25, 0)), np.array(C), T, U, (lueur, 0))
def fleur(p, n, r, rng, petale=(1, .97, .93), coeur=(1, .7, .2)):
    n = nrm(V(*n)); s = nrm(np.cross(n, V(.3, .2, 1))); t = np.cross(n, s); P = [p + n * r * .12]; C = [np.array(coeur) * .9]; T = []; a0 = rng.random() * 6
    for i in range(5):
        for da, q, e, c in ((-.42, .62, .16, .9), (0, 1.0, .3, 1.0), (.42, .62, .16, .9)): a = a0 + i * 1.2566 + da; P.append(p + (s * np.cos(a) + t * np.sin(a)) * r * q + n * r * e); C.append(np.array(petale) * c)
        b = 1 + i * 3; T += [(0, b, b + 1), (0, b + 1, b + 2)]
    m = M(np.array(P), np.tile(nrm(n + V(0, .4, 0)), (len(P), 1)), np.array(C), T, None, (.12, 0)); d, f = ico(0); c = M(p + n * r * .16 + d * r * .27, d, V(*coeur), f, None, (.5, 0)); return joint([m, c])
def perle(p, r, etire=1.35, n=1, c=SEVE, lueur=1.0):
    d, T = ico(n); q = d * r * V(1, 1, 1); k = np.clip(d[:, 1], 0, 1); q[:, [0, 2]] *= (1 - .75 * k ** 1.6)[:, None]; q[:, 1] *= 1 + (etire - 1) * k * 1.6
    return M(q + p, d + V(0, .2, 0), c, T, None, (lueur, 0))
def bosses(g, a=.12, n=5):
    return lambda t, an: 1 + a * np.cos(n * an + g + 3.5 * t) + a * .6 * np.cos((n - 2) * an - g * 2 - 5 * t)
def pied(g, n=6, f=.6):
    return lambda t, an: 1 + (.10 + f * np.exp(-t * 9)) * np.cos(n * an + g + 2.2 * t) * .5 + .08 * np.cos(3 * an - g)
def racines(rng, n, r0, r1, ep, g=0, lueur=.6):
    o = []
    for i in range(n):
        a = g + i * 2 * np.pi / n + rng.normal(0, .18); R = r1 * rng.uniform(.8, 1.05); b = a + rng.normal(0, .35)
        c = courbe([V(np.cos(a)*r0*.5, ep*1.5, np.sin(a)*r0*.5), V(np.cos(a)*r0, ep*.95, np.sin(a)*r0), V(np.cos(b)*(r0+R)*.55, ep*.4, np.sin(b)*(r0+R)*.55), V(np.cos(a)*R, ep*.05, np.sin(a)*R), V(np.cos(b)*R*1.2, -.12, np.sin(b)*R*1.2)], 9)
        o.append(tube(c, ep * np.array([1.1, 1, .85, .72, .6, .5, .4, .3, .16]), 7, bosses(i), np.linspace(1, .8, 9)[:, None] * ECORCE, False, lueur))
    return o
def socle():
    rng = np.random.default_rng(4); a = np.linspace(0, 2*np.pi, 29); R = np.linspace(0, 1.62, 7); P = []; C = []
    for r in R:
        for t in a: b = 1 + .05 * np.sin(5*t) + .04 * np.sin(3*t + 1); h = .26 * (1 - (r/1.62)**2.2) - .02; P.append((np.cos(t)*r*b, h + .02*np.sin(9*t + r*7), np.sin(t)*r*b)); C.append(TERRE * (.75 + .3 * (1 - r/1.62)))
    k = 29; i = (np.arange(6)[:, None]*k + np.arange(28)).ravel(); P = np.array(P); N = nrm(np.c_[P[:, 0]*.3, np.ones(len(P)), P[:, 2]*.3])
    o = [M(P, N, np.c_[np.array(C), np.full(len(P), .55)], np.r_[np.c_[i, i+1, i+k], np.c_[i+1, i+k+1, i+k]])]
    for i in range(11):
        t = i * 2*np.pi/11 + rng.normal(0, .1); q = rng.uniform(.2, .34); o.append(pierre(rng, (q*1.15, q*1.35, q*.9), (.60, .57, .53), 1, 6, 9, .6).bouge((np.cos(t)*1.5, -.04, np.sin(t)*1.5), rng.random()*6))
    return joint(o)
def graine():
    rng = np.random.default_rng(2); n, k = 12, 21; P = []; C = []; U = []; W = []
    for i in range(n):
        f = i/(n-1); y = f * 1.02; r = .43 * np.sin(np.pi * min(1, .12 + f*.88))**.62 * (1 - .32*f)
        for j in range(k): t = j/(k-1)*2*np.pi; q = r * (1 + .05*np.cos(8*t)); P.append((np.cos(t)*q, y - .1, np.sin(t)*q)); C.append(V(.63, .38, .2) * (.6 + .55*f) * (1 + .1*np.cos(8*t))); U.append((j/(k-1), f*1.4)); W.append((1.6 * np.exp(-((f-.62)/.3)**2), .5))
    i = (np.arange(n-1)[:, None]*k + np.arange(k-1)).ravel(); P = np.array(P); a = P.reshape(n, k, 3); N = nrm(np.cross(np.gradient(a, axis=0) + 1e-6, np.gradient(a, axis=1))).reshape(-1, 3); N *= np.sign((N * (P - V(0, .4, 0))).sum())
    c = M(P, N + 1e-6, C, np.r_[np.c_[i, i+1, i+k], np.c_[i+1, i+k+1, i+k]], U, W); th = .3; R = np.array([[np.cos(th), -np.sin(th), 0], [np.sin(th), np.cos(th), 0], [0, 0, 1]]); c = c.bouge((.08, .2, 0), .5, 1.12, R)
    e = V(-.24, 1.22, -.13); tige = tube(courbe([e - V(-.05, .15, 0), e + V(0, .12, .02), e + V(.09, .33, .05), e + V(.06, .5, .06)], 7), [.075, .075, .066, .058, .05, .045, .03], 7, None, V(.62, .74, .3), True, .8, .2)
    f = joint([feuille_grande(e + V(.06, .47, .06), d, (0, 1, .1), .42, .26, ((.35, .35, .35), (.95, .95, .95)), .55) for d in ((1, .55, .25), (-1, .5, .3))]); return joint([c, tige] + racines(rng, 4, .3, .95, .07, .4, 1.2)), f
def pousse_():
    c = courbe([(0, .1, 0), (.1, .55, .02), (-.1, 1.05, .05), (.05, 1.5, .02), (.28, 1.72, 0), (.42, 1.58, 0), (.34, 1.44, 0), (.25, 1.52, 0)], 24); r = np.interp(np.linspace(0, 1, 24), [0, .1, .55, .8, 1], [.24, .17, .12, .08, .035])
    b = [tube(c, r, 9, bosses(1, .06), np.stack([np.interp(np.linspace(0, 1, 24), [0, 1], [a, z]) for a, z in ((.52, .66), (.55, .8), (.25, .32))], 1), True, 1.0, .25)]; rng = np.random.default_rng(5); g = ((.3, .3, .3), (1, 1, 1))
    f = [feuille_grande((-.06, .95, .06), (-1, .42, .42), (0, 1, 0), 1.12, .74, g, .5), feuille_grande((.05, 1.12, .05), (1, .4, .35), (0, 1, 0), 1.0, .68, g, .5), feuille_grande((.03, .72, .05), (.25, .35, 1), (0, 1, 0), .8, .54, g, .5), feuille_grande((0, 1.3, 0), (-.5, .7, -.7), (0, 1, 0), .62, .4, g, .45)]
    d, T = ico(1); b.append(perle(V(.3, 1.34, 0), .1)); return joint(b + racines(rng, 5, .2, 1.05, .1, 0, 1.0)), joint(f)
def arbre(g, h, rt, puffs, br, nr, rr, taille, dens, tord=.25):
    rng = np.random.default_rng(g); ch = courbe([(0, -.05, 0), (tord*.5, h*.28, tord*.25), (-tord*.6, h*.58, 0), (tord*.2, h*.86, -.05), (0, h*1.05, 0)], 15); t = np.linspace(0, 1, 15)
    r = rt * (np.interp(t, [0, .1, .45, .8, 1], [1.12, .9, .66, .55, .4])); C = SOMBRE + (ECORCE - SOMBRE) * np.interp(t, [0, .5, 1], [.55, 1, .8])[:, None]
    o = [tube(ch, r, 14, pied(g, 6, .7), C, True, 1.0, 1.0)] + racines(rng, nr, rt*.8, rr, rt*.42, g, .9)
    for (x, y, z, q), dep in zip(puffs, br):
        if dep is None: continue
        a = ch[int(dep*14)]; b = V(x, y - q*.35, z); m = (a + b)/2 + V(0, -.16*np.linalg.norm(b - a), 0) + rng.normal(0, .05, 3); c = courbe([a, m, b], 8); o.append(tube(c, np.linspace(rt*.42, rt*.16, 8), 7, bosses(dep*9, .08), C[int(dep*14)]*.98, False, .7))
    f = touffes([p[:3] for p in puffs], [p[3] for p in puffs], rng, (1, 1, 1), (.0, .0, .0), taille, dens, "ronde", .84, 2, .3, .06); f.C[:, :3] = np.clip(f.C[:, :3], .02, 1); return joint(o), f
def surface(puffs, n, rng, apl=.84, haut=.05):
    o = []; ps = np.array(puffs)
    while len(o) < n:
        c = ps[rng.integers(len(ps))]; d = nrm(rng.normal(size=3)); p = c[:3] + d * V(1, apl, 1) * c[3] * 1.04
        if d[1] > haut and all(np.linalg.norm((p - q[:3]) / V(1, apl, 1)) > q[3] for q in ps if q is not c) and all(np.linalg.norm(p - q[0]) > .3 for q in o): o.append((p, d))
    return o
def tous():
    n = {"socle": socle()}; n["bois_0"], n["feuille_0"] = graine(); n["bois_1"], n["feuille_1"] = pousse_()
    p2 = [(0, 2.45, 0, .74), (.72, 1.95, .12, .52), (-.7, 1.85, .15, .5), (.1, 1.95, .6, .5), (-.1, 2.05, -.6, .48)]; n["bois_2"], n["feuille_2"] = arbre(7, 2.0, .3, p2, [None, .55, .5, .6, .6], 6, 1.15, .34, 78, .3)
    p3 = [(0, 3.75, 0, 1.0), (1.05, 3.1, .15, .78), (-1.05, 3.0, .2, .8), (.35, 3.05, .95, .74), (-.45, 3.2, -.9, .74), (.75, 3.35, -.7, .66), (-.65, 2.85, .8, .6)]; n["bois_3"], n["feuille_3"] = arbre(3, 3.1, .5, p3, [None, .6, .55, .6, .65, None, .55], 7, 1.45, .4, 62, .4)
    p4 = [(0, 4.75, 0, 1.15), (1.3, 4.05, .1, .92), (-1.3, 3.95, .15, .95), (.45, 3.9, 1.15, .88), (-.55, 4.1, -1.1, .86), (.95, 4.35, -.85, .78), (-.95, 3.75, .95, .74), (.6, 4.75, .55, .7), (-.75, 4.7, -.1, .72)]; n["bois_4"], n["feuille_4"] = arbre(11, 3.9, .62, p4, [None, .6, .55, .6, .65, None, .55, None, None], 8, 1.55, .44, 56, .5)
    r = np.random.default_rng(8); n["fleur_4"] = joint([fleur(p, d, r.uniform(.2, .33), r) for p, d in surface(p4, 46, r)]); n["fleur_3"] = joint([fleur(p, d, r.uniform(.12, .17), r) for p, d in surface(p3, 12, r)])
    fr = [perle(V(np.cos(a)*q, y, np.sin(a)*q), .15) for a, q, y in [(k*2.4, .9 + .5*((k*7) % 3)/2, 3.05 + .12*(k % 3)) for k in range(9)]]; n["bois_4"] = joint([n["bois_4"]] + fr)
    for k, m in n.items():     # occlusion propre à l'arbre
        if k.startswith("bois") or k == "socle":
            s = n.get(k.replace("bois", "feuille")); h = hauteurs([n["socle"], m] + ([s] if s else []), 8, 8, 24); a = ciel(h, 8, 8, 24, m.P + m.N*.06, portee=1.6); m.C[:, :3] *= (.55 + .5*a)[:, None]
        elif k.startswith("feuille") and k[-1] in "234": h = hauteurs([m], 8, 8, 16); a = ciel(h, 8, 8, 16, m.P + m.N*.1, portee=1.2); m.C[:, :3] *= (.5 + .55*a)[:, None]
    # la caméra ne tourne pas : ce qu'elle ne peut pas voir s'en va, et des silhouettes simples portent les ombres
    import allege
    for k in range(5):
        b, f, fl = (n.get(f"{q}_{k}") for q in ("bois", "feuille", "fleur")); n[f"ombre_{k}"] = allege.ombre([b], [f], .3); r = allege.visibles([(b, 0), (f, 1), (fl, 1)], [b, f, n["socle"]])
        for q, m in zip(("bois", "feuille", "fleur"), r):
            if m is not None: n[f"{q}_{k}"] = m
    n["socle"] = allege.visibles([(n["socle"], 0)], [n["socle"]])[0]; glb(S + "arbre.glb", n); return n
def source():
    rng = np.random.default_rng(12); o = []
    for i in range(9): t = i*2*np.pi/9 + rng.normal(0, .08); q = rng.uniform(.3, .44); o.append(pierre(rng, (q*1.1, q*rng.uniform(1.4, 2.1), q*.85), (.63, .59, .55), 2, 7, 11, .9).bouge((np.cos(t)*.82, -.08, np.sin(t)*.82), -t))
    rac = []
    for i in range(5):
        a = i*1.2566 + .3; pts = [V(np.cos(a + k*.42)*(1.12 - k*.17), [.0, .42, .62, .55][k], np.sin(a + k*.42)*(1.12 - k*.17)) for k in range(4)]; rac.append(tube(courbe(pts, 9), [.13, .14, .14, .13, .12, .1, .09, .07, .04], 7, bosses(i), ECORCE*.95, True, 1.2))
    m = joint(o + rac); h = hauteurs([m], 4, 4, 32); a = ciel(h, 4, 4, 32, m.P + m.N*.05, portee=1.0); m.C[:, :3] *= (.4 + .65*a)[:, None]
    a = np.linspace(0, 2*np.pi, 25); P = np.r_[[(0, .34, 0)], np.c_[np.cos(a)*.72, np.full(25, .34), np.sin(a)*.72]]; j = np.arange(1, 25); e = M(P, np.tile(V(0, 1, 0), (26, 1)), SEVE, np.c_[np.zeros(24, int), j, j+1], P[:, [0, 2]]); import allege; glb(S + "source.glb", {"bois": allege.visibles([(m, 0)], [m])[0], "ombre": allege.ombre([m], None, .12), "seve": e})
def petits():
    d, T = ico(2); g = perle(V(0, .2, 0), .2, 1.7, 2); glb(S + "goutte.glb", {"goutte": g})
    # cosse : gousse ventrue à quartiers, collerette de feuilles, fentes lumineuses
    rng = np.random.default_rng(3); n, k = 14, 31; P = []; C = []; W = []; U = []
    for i in range(n):
        f = i/(n-1); r = .42*np.sin(np.pi*(.06 + f*.9))**.6*(1 - .25*f)
        for j in range(k): t = j/(k-1)*2*np.pi; c = np.cos(5*t); q = r*(1 + .11*abs(np.cos(2.5*t))**.6); P.append((np.cos(t)*q, .08 + f*.82, np.sin(t)*q)); cr = max(0, 1 - abs(np.cos(2.5*t))*4); C.append(V(.80, .47, .30)*(.62 + .5*f)*(1 - .45*cr) + V(.2, .02, 0)*f); W.append((2.2*cr*np.sin(np.pi*f), 0)); U.append((j/(k-1), f))
    i = (np.arange(n-1)[:, None]*k + np.arange(k-1)).ravel(); P = np.array(P); a = P.reshape(n, k, 3); N = nrm(np.cross(np.gradient(a, axis=0) + 1e-6, np.gradient(a, axis=1))).reshape(-1, 3); N *= np.sign((N*(P - V(0, .5, 0))).sum())
    c = M(P, N, C, np.r_[np.c_[i, i+1, i+k], np.c_[i+1, i+k+1, i+k]], U, W); lv = [feuille_grande((np.cos(t)*.22, .06, np.sin(t)*.22), (np.cos(t), .42, np.sin(t)), (0, 1, 0), .56, .36, ((.18, .34, .16), (.5, .72, .3)), .6) for t in np.arange(6)*1.047]
    ti = tube(courbe([(0, .86, 0), (.03, .98, 0), (.12, 1.06, .02)], 5), [.06, .05, .045, .04, .03], 6, None, V(.45, .5, .22)); glb(S + "cosse.glb", {"cosse": joint([c, ti] + lv)})
    # rejeton : petit champignon tourelle
    pi = tube(courbe([(0, 0, 0), (.02, .25, 0), (0, .55, .02)], 7), [.3, .25, .21, .19, .18, .19, .2], 12, None, V(.95, .88, .74), False, 0, .15); n, k = 9, 25; P = []; C = []
    for i in range(n):
        f = i/(n-1)
        for j in range(k): t = j/(k-1)*2*np.pi; r = .52*np.sin(f*np.pi*.5)**.8; P.append((np.cos(t)*r, .98 - .5*f**2.6 - .02, np.sin(t)*r)); C.append(V(.90, .22, .2)*(1.08 - .35*f))
    i = (np.arange(n-1)[:, None]*k + np.arange(k-1)).ravel(); P = np.array(P); N = nrm(np.c_[P[:, 0]*1.6, np.full(len(P), .55), P[:, 2]*1.6]); T = np.r_[np.c_[i, i+1, i+k], np.c_[i+1, i+k+1, i+k]]; chap = M(P, N, C, T)
    a = np.linspace(0, 2*np.pi, 25); D = np.r_[np.c_[np.cos(a)*.52, np.full(25, .46), np.sin(a)*.52], np.c_[np.cos(a)*.17, np.full(25, .52), np.sin(a)*.17]]; j = np.arange(24); des = M(D, np.tile(V(0, -1, 0), (50, 1)), V(.78, .62, .5), np.r_[np.c_[j, j+1, j+25], np.c_[j+1, j+26, j+25]])
    pts = []
    for f, t, r in ((.0, 0, .13), (.5, .4, .1), (.55, 1.7, .12), (.48, 2.9, .1), (.55, 4.2, .11), (.52, 5.4, .1), (.82, 1.0, .07), (.84, 2.3, .08), (.82, 3.6, .07), (.84, 4.9, .08)):
        R = .52*np.sin(f*np.pi*.5)**.8; c = V(np.cos(t)*R, .965 - .5*f**2.6, np.sin(t)*R); nn = nrm(V(c[0]*1.6, .55, c[2]*1.6)); dd, TT = ico(1); q = dd*r; q -= nn*((q @ nn)[:, None])*.72; pts.append(M(c + q, dd, V(1, .96, .88), TT))
    yeux = [M(ico(1)[0]*V(.045, .065, .03) + V(x, .33, .235), ico(1)[0], V(.12, .08, .08), ico(1)[1]) for x in (-.085, .085)]; glb(S + "rejeton.glb", {"rejeton": joint([pi, chap, des] + pts + yeux)})
if __name__ == "__main__":
    n = tous(); source(); petits(); print({k: len(m.T) for k, m in n.items()})
