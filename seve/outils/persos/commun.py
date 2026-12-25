"""Pièces et gestes partagés : squelette commun, corps, mains, pieds, yeux, gestes de base."""
from atelier import *
from gestes import *

def squelette(P, bassin=.47, torse=.60, cou=.94, sommet=1.6, epaule=(.19, .01, .86), coude=(.35, .03, .70), poignet=(.46, -.02, .56), main=.15,
              hanche=(.13, 0, .44), genou=(.15, -.03, .26), cheville=(.16, .02, .09), pointe=.19, oeil=None, sourcil=None, oreille=None, queue=None, machoire=None, extra_1=None, extra_2=None, arme=True, canon=None, canon_os='torse'):
    """Les points sont donnés côté gauche (+X)."""
    P.ose("racine", (0, 0, 0), (0, 0, .2), None); P.ose("bassin", (0, 0, bassin), (0, 0, torse), "racine"); P.ose("torse", (0, 0, torse), (0, 0, cou), "bassin"); P.ose("tete", (0, 0, cou), (0, 0, sommet), "torse")
    if machoire: P.ose("machoire", machoire[0], machoire[1], "tete")
    if oeil: P.ose2("paupiere", oeil, (oeil[0], oeil[1], oeil[2] + .1), "tete")
    if sourcil: P.ose2("sourcil", sourcil, (sourcil[0], sourcil[1], sourcil[2] + .08), "tete")
    if oreille: P.ose2("oreille", oreille[0], oreille[1], "tete")
    P.ose2("bras", epaule, coude, "torse"); P.ose2("avant_bras", coude, poignet, "bras"); u = norm(A(*poignet) - A(*coude)); P.ose2("main", poignet, tuple(A(*poignet) + u * main), "avant_bras")
    P.ose2("cuisse", hanche, genou, "bassin"); P.ose2("jambe", genou, cheville, "cuisse"); P.ose2("pied", cheville, (cheville[0] + .02, -pointe, .03), "jambe")
    if queue:
        for i in range(3): P.ose(f"queue_{i + 1}", queue[i], queue[i + 1], "bassin" if i == 0 else f"queue_{i}")
    if arme is True: arme = (-poignet[0] - u[0] * main * .55, poignet[1] + u[1] * main * .55, poignet[2] + u[2] * main * .55)
    if arme:
        P.ose("arme", arme, (arme[0], arme[1] - .25, arme[2]), "main_d"); c = canon or (0, -.5, 0); c = (arme[0] + c[0], arme[1] + c[1], arme[2] + c[2]); P.ose("canon", c, (c[0], c[1] - .08, c[2]), "arme"); P.p_arme = A(*arme)
    else:
        c = canon or (0, -.35, cou - .1); P.ose("canon", c, (c[0], c[1] - .08, c[2]), canon_os)
    for n, e in (("extra_1", extra_1), ("extra_2", extra_2)):
        if e: P.ose(n, e[1], e[2], e[0])
    P.J = dict(bassin=bassin, torse=torse, cou=cou, epaule=epaule, coude=coude, poignet=poignet, hanche=hanche, genou=genou, cheville=cheville, pointe=pointe, u=u)

def poing(P, r=.1, doigts=3, pouce=True, long=1.0, gros=1.0):
    """Main gauche refermée : paume ronde, doigts repliés bien séparés, pouce par-dessus."""
    M = A(*P.J["poignet"]); u = P.J["u"]; a = A(0, -1, 0); a = norm(a - u * (a @ u)); l = np.cross(u, a)  # a : avant, l : largeur
    c = M + u * r * .75; f = [ell(c, (r * .92, r * .8, r * .95), np.stack([l, a, u], 1))]
    for i in range(doigts):
        x = (i - (doigts - 1) / 2) * r * 1.86 / doigts; k = c + l * x * 1.0 + u * r * (.78 * long) + a * r * .1; b = c + l * x + u * r * (.98 * long) + a * r * .72; e = c + l * x * .95 + u * r * .38 + a * r * 1.12
        f += [U(.015, cone(k, b, r * .33 * gros, r * .345 * gros), cone(b, e, r * .345 * gros, r * .29 * gros))]
    if pouce: f += [cone(c - l * r * .75 + u * r * .1 + a * r * .3, c - l * r * .45 + u * r * .42 + a * r * 1.18, r * .33 * gros, r * .29 * gros)]
    return U(.011, *f), M - .22, M + .24

def pied(P, l=.105, L=.2, h=.09, orteils=3, k=.03, griffe=0):
    C = A(*P.J["cheville"]); y = -P.J["pointe"]; f = [ell((C[0] + .005, (C[1] + y) / 2 + .02, h * .62), (l * .95, L * .86, h * .82)), ell((C[0], C[1] + .01, h * .75), (l * .78, l * .85, h))]
    for i in range(orteils):
        x = (i - (orteils - 1) / 2) * l * 1.35 / max(orteils - 1, 1); f.append(ell((C[0] + .008 + x, y + .045 + abs(x) * .28, h * .48), (l * .44, l * .55, h * .52)))
    return I(.02, U(k, *f), plan((0, 0, .004), (0, 0, -1))), (C[0] - l * 1.7, y - .1, -.03), (C[0] + l * 1.7, C[1] + L, h * 2.4)

def oeil(P, c, r, iris="iris", ouvert=38, penche=10, regard=(-.10, .02), gros=.64, pup=.34, blanc="blanc", paup="poil", sous=False, tris=150, sx=.88, fente=1.0, ep=1.085):
    """Œil gauche et sa paupière (os paupiere_x). penche>0 : air décidé (bord interne plus bas)."""
    c = A(*c); R3 = A(r * sx, r, r)
    def peint(p, n, pal):
        d = p - c * np.where(p[:, :1] < 0, A(-1, 1, 1), 1); d = d / R3; cote = np.where(p[:, 0] < 0, -1, 1); x = d[:, 0] - regard[0] * cote; z = d[:, 2] - regard[1]; dev = d[:, 1] < 0
        q = np.hypot(x, z * .94); e = .035; C = mel(pal[blanc], pal[blanc] * A(.72, .78, .92), ss(.1, .95, d[:, 2])); C = mel(C, pal[blanc] * A(.7, .74, .86), ss(.75, 1.0, np.hypot(d[:, 0], d[:, 2])))
        I_ = pal[iris]; clair = np.clip(I_ * 1.35 + .12, 0, 1); ci = mel(clair, I_ * .55, ss(-.45, .4, z)); ci = mel(ci, I_ * .3, ss(gros - .16, gros - .03, q)); C = mel(C, ci, (1 - ss(gros - e, gros + e, q)) * dev)
        qp = np.hypot(x / fente, z * .94); C = mel(C, A(.05, .03, .06), (1 - ss(pup - e, pup + e, qp)) * dev)
        C = mel(C, A(1, 1, 1), (1 - ss(.15, .21, np.hypot(x + .22, z - .30))) * dev); C = mel(C, A(1, 1, 1) * .92, (1 - ss(.06, .11, np.hypot(x - .24, z + .24))) * dev * .85); return C
    P.piece2("oeil", bille(c, R3, 16, 11, front=((.3, -1, .15), .02)), "tete", peint, mat=.85, dens=2.0, occ=.55, lum=.06)
    def paupiere(el, tilt, e=ep):
        d = rot(0, tilt, 0) @ A(0, -np.cos(np.radians(el)), np.sin(np.radians(el))); return I(.006, S(.004, ell(c, R3 * e), ell(c, R3 * .985)), plan(c, -d))
    b = r * 1.25
    def peau(p, n, pal): q = np.abs(np.linalg.norm((p - c * np.where(p[:, :1] < 0, A(-1, 1, 1), 1)) / R3, axis=1)); return mel(pal["cil"], pal[paup] if isinstance(paup, str) else paup(p, n, pal), ss(1.0, 1.045, q))
    P.piece2("paupiere", mailler(paupiere(90 + ouvert, penche), c - b, c + b, tris * 1.7), "paupiere_{c}", peau, mat=.15, occ=.5)
    if sous: P.piece2("sous_oeil", mailler(paupiere(-90 - 46, -penche * .3, ep * .985), c - b, c + b, tris), "tete", peau, mat=.1, occ=.5)

def face(f, x, z, e=0.0, y0=-1.2):
    """Point de la surface avant de f à l'aplomb (x, z), décalé de e vers l'extérieur."""
    y = y0
    for _ in range(90):
        d = float(f(A([x, y, z]))[0])
        if d < 1e-3: break
        y += max(d * .7, 1e-3)
        if y > .6: break
    if y > .6:   # rayon passé à côté : on se rabat sur la surface la plus proche
        q = A(x, -.2, z)
        for _ in range(20): q = q - f(q[None])[0] * grad(f, q[None])[0]
        q = q + grad(f, q[None])[0] * e; return tuple(q)
    return (x, y - e, z)
def sourcil(P, pts, rs, coul="cil", tris=130, sur=None, e=.012):
    """sur : forme sur laquelle poser le sourcil (points (x, z))."""
    if sur is not None: pts = [face(sur, *q, e) for q in pts]
    P.piece2("sourcil", mailler(courbe(pts, rs), np.min(pts, 0) - .06, np.max(pts, 0) + .06, tris), "sourcil_{c}", coul, mat=.05, occ=.4)

def corps(P, ventre=((0, -.01, .60), (.2, .165, .2)), poitrine=((0, 0, .80), (.19, .15, .15)), bras=(.075, .062, .06), jambes=(.1, .085, .075), k=.05, plus=()):
    R = dict(torse=poitrine[1][0] * .86, bassin=ventre[1][0] * .86, bras=bras[0] * .85, avant_bras=bras[1] * .85, cuisse=jambes[0] * .8, jambe=jambes[1] * .8)
    for o in P.os: P.rayons.setdefault(o, R.get(o, R.get(o[:-2], 0)))
    J = P.J; e, c, m, h, g, a = (A(*J[x]) for x in ("epaule", "coude", "poignet", "hanche", "genou", "cheville"))
    return U(k, ell(*ventre), ell(*poitrine), *plus, miroir(U(.03, cone(e, c, bras[0], bras[1]), cone(c, m, bras[1], bras[2]))), miroir(U(.03, cone(h, g, jambes[0], jambes[1]), cone(g, a, jambes[1], jambes[2]))))
OS_CORPS = (["bassin", "torse", "bras_g", "bras_d", "avant_bras_g", "avant_bras_d", "cuisse_g", "cuisse_d", "jambe_g", "jambe_d"], .055)

def gestes_base(an, poids=1.0, attente=2.6, mains_libres=False, leve=(-.36, -.10, 1.28), joie=1.0, plus={}):
    """Gestes communs. poids : 0.7 léger, 1.4 lourd (amplitudes et temps)."""
    w = poids; T = attente; q = plus.get
    def aj(nom, d, p, b=False):
        for k, f in (q(nom) or {}).items():
            if k[0] in "=*" or k not in p: p[k] = f
            else: p[k] = som(p[k], f)
        an.clip(nom, d, p, b)
    # respiration, transfert d'appui, clignement, oreilles vivantes
    aj("attente", T, {"bassin": lambda t: A(.012 * np.sin(PI2 * t / T), 0, -.012 - .011 * w * np.sin(PI2 * 2 * t / T), 1.5, 1.6 * np.sin(PI2 * t / T), 2 * np.sin(PI2 * t / T + .5)), "torse": onde((2.2 * w, 0, 1.5), T / 2, .12), "tete": som(onde((-1.8, 0, 0), T / 2, .24), onde((0, 1.8, 4.5), T, .18)),
        "main_d": onde((0, 0, .013 * w), T / 2, .2), "main_g": onde((0, 0, .013 * w), T / 2, .22), "arme": onde((2.2, 0, 1.5), T / 2, .3), "paupiere": cligne(T * .33, T * .86, d=.17), "oreille": som(onde((3, 2, 0), T / 2, .3), lambda t: A(0, 14, 0) * np.exp(-((t - T * .62) / .05) ** 2)), "oreille_d": lambda t: A(0, -14, 0) * np.exp(-((t - T * .62) / .05) ** 2),
        "queue": som(onde((4, 0, 0), T / 2, .3), onde((0, 0, 13), T, .1)), "queue_bout": onde((3, 0, 9), T, .3), "extra_1": onde((2.5, 0, 2), T / 2, .35), "extra_2": onde((3, 0, 3), T / 2, .45)}, True)
    aj("touche", .34, {"torse": som(ressort(0, (-17 / w, 0, 7), 4, 8, .04)), "tete": ressort(.02, (-20 / w, 6, -9), 4, 8, .05), "bassin": ressort(0, (0, .04, -.02, -5, 0, 0), 4, 9, .04), "paupiere": cles((0, (0, 0)), (.05, (.75, .75)), (.2, (.6, .6)), (.34, (0, 0))), "sourcil": cles((0, (0, 0, 0)), (.05, (-.01, 16, 0)), (.34, (0, 0, 0))), "machoire": cles((0, 0), (.05, 14), (.34, 0)), "main_g": ressort(0, (.05, .05, .04), 4, 8), "main_d": ressort(0, (-.05, .05, .04), 4, 8), "oreille": ressort(.03, (26, 8, 0), 4, 6), "queue": ressort(.02, (22, 0, 12), 4, 6)})
    z = .24 * min(w, 1.3); d = 1.0
    aj("ko", d, {"racine": cles((0, (0, 0, 0, 0, 0, 0)), (.10, (0, .06, .10, -14, 0, 4)), (.26, (0, .22, .42 / w, -52, 5, 10)), (.44, (0, .42, z, -90, 3, 14)), (.55, (0, .46, z + .09 / w, -84, 0, 15)), (.68, (0, .48, z, -90, 0, 16)), (d, (0, .48, z - .01, -90, 0, 16))),
        "bassin": cles((0, (0, 0, 0, 0, 0, 0)), (.12, (0, .05, -.02, 18, 0, 0)), (.4, (0, 0, 0, -6, 0, 0)), (.6, (0, 0, 0, 3, 0, 0)), (d, (0,) * 6)), "torse": cles((0, (0, 0, 0)), (.1, (22, 0, 10)), (.3, (-14, 0, -8)), (.5, (8, 0, 0)), (d, (0, 0, 0))), "tete": cles((0, (0, 0, 0)), (.1, (-22, 0, 0)), (.3, (18, 0, 0)), (.46, (-16, 12, 8)), (.7, (-4, 14, 10)), (d, (-6, 16, 12))),
        "pied_g": cles((0, (0,) * 5), (.18, (.05, -.12, .05, 20, 0)), (.4, (.08, -.26, .16, -10, 10)), (.56, (.08, -.05, .0, 30, 20)), (d, (.07, -.02, -.01, 34, 26))), "pied_d": cles((0, (0,) * 5), (.18, (-.03, -.05, .02, 10, 0)), (.42, (-.08, -.32, .2, 0, 10)), (.6, (-.09, -.02, .02, 28, 22)), (d, (-.08, 0, 0, 30, 28))),
        "prise": cles((0, 0), (.08, -1), (d, -1)), "main_g": cles((0, (0, 0, 0)), (.14, (.16, -.02, .12)), (.36, (.2, -.16, .3)), (.52, (.3, .06, .12)), (d, (.3, .10, .06))), "main_d": cles((0, (0, 0, 0)), (.14, (-.14, -.05, .1)), (.38, (-.18, -.14, .24)), (.54, (-.24, .1, .06)), (d, (-.24, .14, .02))), "arme": cles((0, (0, 0, 0)), (.3, (-30, 0, -20)), (.54, (10, 0, -45)), (d, (0, 0, -55))),
        "paupiere": cles((0, (0, 0)), (.06, (.5, .5)), (.3, (.2, .2)), (.5, (1, 1)), (d, (1, 1))), "sourcil": cles((0, (0, 0, 0)), (.1, (.02, -14, 0)), (d, (.01, -10, 0))), "machoire": cles((0, 0), (.08, 20), (.5, 12), (d, 8)), "oreille": cles((0, (0, 0, 0)), (.2, (-26, 0, 0)), (.5, (24, 12, 0)), (d, (14, 14, 0))), "queue": cles((0, (0, 0, 0)), (.3, (40, 0, 0)), (d, (62, 0, 20)))})
    J = 1.3 + .2 * w; hs = .34 * joie / w; u = lambda *k: cles(*[(a * J, b) for a, b in k]); lv = A(*leve); gd = an.g["main_d"]; dv = lv - gd
    aj("victoire", J, {"racine": u((0, (0,) * 6), (.16, (0,) * 6), (.36, (0, 0, hs, 0, 0, 12)), (.40, (0, 0, hs, 0, 0, 14)), (.58, (0,) * 6), (1, (0,) * 6)), "bassin": u((0, (0, 0, -.02, 0, 0, 0)), (.15, (0, .02, -.13, 14, 0, 0)), (.26, (0, 0, .03, -5, 0, 0)), (.56, (0, 0, .0, 0, 0, 0)), (.65, (0, .01, -.12, 11, 0, 0)), (.8, (0, 0, .0, -2, 0, 0)), (1, (0, 0, -.02, 0, 0, 0))),
        "torse": u((0, (-5, 0, 0)), (.15, (15, 0, -7)), (.32, (-14, 0, 9)), (.6, (-3, 0, 5)), (.67, (10, 0, 0)), (.82, (-7, 0, 0)), (1, (-5, 0, 0))), "tete": u((0, (-7, 0, 0)), (.15, (10, 0, 0)), (.32, (-17, 0, -6)), (.66, (5, 5, 0)), (.82, (-9, -4, 0)), (1, (-7, 0, 0))),
        "pied_g": u((0, (.03, 0, 0, 0, 6)), (.17, (.03, 0, 0, 0, 6)), (.25, (.03, 0, .0, 26, 6)), (.38, (.09, .10, .06, 50, 6)), (.56, (.03, 0, .01, 5, 6)), (.59, (.03, 0, 0, 0, 6)), (1, (.03, 0, 0, 0, 6))), "pied_d": u((0, (-.03, 0, 0, 0, 6)), (.17, (-.03, 0, 0, 0, 6)), (.25, (-.03, 0, 0, 26, 6)), (.4, (-.07, .02, .15, 30, 6)), (.56, (-.03, 0, .01, 5, 6)), (.59, (-.03, 0, 0, 0, 6)), (1, (-.03, 0, 0, 0, 6))),
        "main_d": u((0, dv * .72), (.15, dv * .15), (.32, dv * 1.02), (.45, dv), (.66, dv * .55), (.82, dv * .8), (1, dv * .72)), "arme": u((0, (-52, 0, 0)), (.15, (-10, 0, 0)), (.34, (-80, 0, 0)), (.66, (-40, 0, 0)), (.82, (-60, 0, 0)), (1, (-52, 0, 0))), "prise": -1, "main_g": u((0, (.02, .0, .05)), (.15, (.1, .16, -.06)), (.33, (.12, -.05, .36)), (.66, (.05, -.05, .05)), (.82, (.03, -.02, .1)), (1, (.02, 0, .05))),
        "paupiere": u((0, (.1, .1)), (.2, (0, 0)), (.3, (.72, .72)), (.55, (.72, .72)), (.72, (.1, .1)), (1, (.1, .1))), "sourcil": u((0, (.012, -6, 0)), (.3, (.03, -8, 0)), (1, (.012, -6, 0))), "machoire": u((0, 9), (.15, 3), (.3, 24), (.55, 20), (.8, 9), (1, 9)), "oreille": u((0, (0, 0, 0)), (.2, (-16, 0, 0)), (.36, (22, 6, 0)), (.6, (-22, 0, 0)), (.8, (6, 0, 0)), (1, (0, 0, 0))), "queue": u((0, (0, 0, -14)), (.25, (-24, 0, 10)), (.4, (30, 0, 18)), (.62, (-26, 0, -6)), (.8, (8, 0, -18)), (1, (0, 0, -14))), "*etire": u((0, 1), (.15, .93), (.28, 1.07), (.42, 1), (.55, 1.05), (.65, .92), (.8, 1.02), (1, 1))}, True)
    T2 = 2.6; aj("defaite", T2, {"bassin": lambda t: A(0, .03, -.06 - .012 * np.sin(PI2 * t / T2), 5, 0, 0), "torse": som(lambda t: A(20, 0, 0), onde((3.5, 0, 0), T2, .1)), "tete": som(lambda t: A(17, 0, 0), onde((3, 0, 9), T2, .2)), "prise": -1, "main_g": som(lambda t: A(.02, -.03, -.13), onde((0, 0, .012), T2)), "main_d": som(lambda t: A(-.02, -.02, -.12), onde((0, 0, .012), T2)), "arme": lambda t: A(48, 0, -12), "paupiere": som(lambda t: A(.42, .42), cligne(1.3, d=.3)), "sourcil": lambda t: A(-.004, -19, 0), "oreille": lambda t: A(26, 20, 0), "queue": som(lambda t: A(26, 0, 0), onde((0, 0, 6), T2))}, True)
    aj("apparition", .8, {"racine": cles((0, (0, 0, 1.5, 0, 0, -150)), (.2, (0, 0, 0, 0, 0, -8)), (.32, (0, 0, 0, 0, 0, 2)), (.8, (0,) * 6)), "*etire": cles((0, 1.25), (.19, 1.22), (.27, .68), (.40, 1.13), (.54, .96), (.68, 1.01), (.8, 1)), "bassin": cles((0, (0,) * 6), (.2, (0,) * 6), (.28, (0, 0, -.14, 14, 0, 0)), (.44, (0, 0, .02, -4, 0, 0)), (.8, (0,) * 6)), "torse": cles((0, (-6, 0, 0)), (.28, (20, 0, 0)), (.46, (-9, 0, 0)), (.8, (0, 0, 0))), "tete": cles((0, (8, 0, 0)), (.3, (12, 0, 0)), (.5, (-10, 0, 0)), (.8, (0, 0, 0))),
        "pied_g": cles((0, (.02, .05, .02, 40, 0)), (.18, (.02, 0, 0, 0, 0)), (.8, (0,) * 5)), "pied_d": cles((0, (-.02, -.03, .08, 20, 0)), (.18, (-.02, 0, 0, 0, 0)), (.8, (0,) * 5)), "main_g": cles((0, (.12, 0, .22)), (.2, (.1, 0, .16)), (.32, (.05, 0, -.05)), (.8, (0, 0, 0))), "main_d": cles((0, (-.1, 0, .14)), (.2, (-.08, 0, .1)), (.32, (-.03, 0, -.05)), (.8, (0, 0, 0))), "oreille": cles((0, (30, 0, 0)), (.2, (30, 0, 0)), (.34, (-24, 0, 0)), (.55, (10, 0, 0)), (.8, (0, 0, 0))), "queue": cles((0, (50, 0, 0)), (.2, (46, 0, 0)), (.36, (-26, 0, 0)), (.6, (8, 0, 0)), (.8, (0, 0, 0)))})
    aj("depot", .5, {"torse": cles((0, (0, 0, 0)), (.10, (-9, 0, 0)), (.24, (17, 0, 0)), (.5, (0, 0, 0))), "tete": cles((0, (0, 0, 0)), (.12, (5, 0, 0)), (.26, (-8, 0, 0)), (.5, (0, 0, 0))), "prise": cles((0, 0), (.08, -1), (.38, -1), (.5, 0)), "main_g": cles((0, (0, 0, 0)), (.12, (.02, .02, .16)), (.25, (-.04, -.2, .1)), (.5, (0, 0, 0))), "main_d": cles((0, (0, 0, 0)), (.12, (-.04, .02, .06)), (.25, (-.02, -.04, .02)), (.5, (0, 0, 0))), "sourcil": cles((0, (0, 0, 0)), (.2, (.02, -6, 0)), (.5, (0, 0, 0))), "queue": ressort(.1, (-16, 0, 14), 3, 6), "oreille": ressort(.1, (-14, 0, 0), 4, 6)})
    M = 4.2; m = lambda *k: cles(*[(a * M, b) for a, b in k])
    aj("menu", M, {"bassin": lambda t: A(.028 * np.sin(PI2 * t / M), 0, -.014 - .010 * w * np.sin(PI2 * 3 * t / M), 0, 3.2 * np.sin(PI2 * t / M), 5 * np.sin(PI2 * t / M)), "torse": som(onde((2.2, 0, 0), M / 3, .12), m((0, (0, 0, 0)), (.35, (-3, -3, -8)), (.6, (2, 3, 9)), (1, (0, 0, 0)))), "tete": som(onde((-1.5, 0, 0), M / 3, .25), m((0, (0, 0, 0)), (.14, (-2, 0, 2)), (.24, (-3, 9, 16)), (.42, (-2, 10, 15)), (.52, (4, -4, -10)), (.72, (-3, -7, -12)), (.86, (0, 1, 1)), (1, (0, 0, 0)))),
        "main_d": som(onde((0, 0, .012), M / 3, .2)), "main_g": som(onde((0, 0, .012), M / 3, .22)), "arme": onde((3, 0, 3), M / 3, .3), "paupiere": cligne(M * .2, M * .47, M * .53, M * .82, d=.17), "sourcil": m((0, (0, 0, 0)), (.24, (.014, 0, 7)), (.42, (.014, 0, 7)), (.55, (0, 4, 0)), (.72, (.012, 0, -7)), (1, (0, 0, 0))), "oreille": onde((4, 3, 0), M / 3, .3), "queue": som(onde((5, 0, 0), M / 3, .3), onde((0, 0, 17), M / 2, .1)), "queue_bout": onde((3, 0, 12), M / 2, .28), "extra_1": onde((3, 0, 3), M / 3, .35), "extra_2": onde((4, 0, 4), M / 3, .45)}, True)

def livrer(P, an, **fiche):
    import sys
    P.construire()
    if not os.environ.get("ANIM"): P.peindre()   # ANIM=1 : gestes seuls, la peinture en place reste valable
    P.armature(); P.clips(an.clips); P.exporter(dict(vitesse_course=round(an.vitesse, 2), durees={n: round(c[0], 3) for n, c in an.clips.items()}, **fiche))
