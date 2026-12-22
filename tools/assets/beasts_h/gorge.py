"""La Gorge : un ventre énorme fendu d'une gueule verticale ; sous la peau poussent les visages de ceux qu'elle a avalés."""
from common import *
from cloth import Wardrobe
C = A_([0, 1.34, -.04])             # centre du sac
R0 = A_([.86, .84, .98])
MAW = [A_([0, 1.98, -.74]), A_([0, 1.72, -.95]), A_([0, 1.34, -1.05]), A_([0, .96, -.97]), A_([0, .70, -.80])]
MR = [.03, .13, .19, .15, .03]


def body():
    h = mh.Human(gender=1, age=.7, muscle=.85, weight=1., height=.35, scale=1.12, targets={
        "stomach/stomach-pregnant-incr": 1, "expression/units/caucasian/mouth-open": .7})
    p = mh.Pose(h, root=(0, 1.30, .60), root_rot=(-50, 0, 0))
    for b, a, s in zip(["spine05", "spine04", "spine03", "spine02", "spine01"],
                       [(0, .95, -1), (0, .8, -1), (0, .6, -1), (0, .5, -1), (0, .45, -1)], [1.55, 1.6, 1.6, 1.5, 1.3]):
        p.a[b], p.s[b] = a, s
    for b, a in zip(["neck01", "neck02", "neck03"], [(.03, .95, -1), (.10, .55, -1), (.12, .05, -1)]):
        p.a[b], p.s[b], p.t[b] = a, 5.6, .85
    p.a["head"], p.t["head"], p.s["head"] = (.28, .75, -.50), 1.05, 1.05
    for s, k in ((".R", 1), (".L", -1)):
        f = lambda q: [q[0] * k, q[1], q[2]]
        p.a["clavicle" + s] = f((1, .1, -.15))
        p.limb(s, mh.ARM, [f((1.00, .86, -.86)), f((.80, .15, -.98))], (1.25, 1.35))
        p.a["wrist" + s], p.s["wrist" + s], p.t["wrist" + s] = f((.10, -.30, -.95)), 1.2, 1.35
        p.fingers(s, [f((-.8, -.2, -.6)), f((-.36, -.05, -1)), f((0, 0, -1)), f((.34, -.05, -1)), f((.7, -.1, -.75))],
                  curl=(0, .02, .3), stretch=1.2, thick=1.35, palm=f((.1, -.2, -1)))
        p.limb(s, mh.LEG, [f((.88, .74, .42)), f((.76, .17, .92))], (1.05, 1.15))
        p.a["foot" + s], p.s["foot" + s], p.t["foot" + s] = f((.35, -.42, -1)), 1.1, 1.2
    p.go()
    return h, p


# (direction depuis le centre du sac, taille, rotation propre)
FACES = [((1.0, .30, -.10), 1.25, 15), ((.85, -.30, -.62), 1.05, -30), ((-1.0, .05, -.30), 1.3, -12), ((-.80, .62, .28), 1.1, 35), ((.55, .85, .30), 1.2, -20),
         ((-.35, .55, .95), 1.2, 170), ((.62, .10, .85), 1.1, 60), ((-.75, -.35, .62), 1.05, -70), ((-.62, .50, -.72), .95, 25)]


def faces(b):
    """Masques humains (bouche ouverte, paupières closes) poussés de l'intérieur contre la peau."""
    b.fc = []
    for i, (d, k, tw) in enumerate(FACES):
        d = A_(d, float) / np.linalg.norm(d)
        n = d / R0
        n /= np.linalg.norm(n)
        ts = np.arange(.3, 1.6, .004)
        f = b.F(C + d * ts[:, None])
        q = C + d * ts[np.nonzero(f < 0)[0][-1]]
        e = .02
        n = A_([b.F((q + e * v)[None])[0] - b.F((q - e * v)[None])[0] for v in np.eye(3)])
        n /= np.linalg.norm(n)
        R = mask(b.F, q, n, k, tw, i % 2, .55 + .1 * (i % 4), [1., .7, .9, .4][i % 4], sink=.012, blend=.055, grow=.006)
        b.fc.append((q, n, k, R))


def build():
    b = Build("gorge")
    h, p = body()
    b.h = h
    b.fl = fl = Flesh(h, 2)
    H, F = h.pH, b.F
    F.add(fl.solid(.003), 0)
    b.sp = Spine(b, [H[k] for k in ("spine05", "spine04", "spine03", "spine02", "spine01", "neck01")])
    # Outre affaissée : bosse, poches de graisse, lobes de part et d'autre de la fente.
    F.add(Ball(C + A_([0, .02, .06]), (.70, .66, .84)), .12)
    F.add(Ball((.04, .98, .06), (.80, .50, .78)), .10)
    F.add(Ball((-.05, 1.86, .16), (.44, .32, .50)), .14)
    for x, y, z, r in ((.52, 1.08, .34, .42), (-.56, 1.02, .22, .44), (.50, 1.52, .18, .36), (-.46, 1.60, .30, .34), (.24, .80, -.36, .36), (-.26, .78, -.30, .38), (.10, 1.30, .74, .34), (-.22, .96, .70, .32)):
        F.add(Ball((x, y, z), (r, r * .86, r)), .045)
    for x in (-1, 1):
        F.add(Ball((.36 * x, 1.32, -.50), (.36, .60, .46), mh.axis((0, 14 * x, 0))), .09)
    b.sp.knobs(F, .02, 1., .10, 1.9, k=.05)
    for s, x, _ in SIDES:
        F.add(Tube([C + A_([.45 * x, .15, -.35]), H["upperarm01" + s] * .5 + H["lowerarm01" + s] * .5, H["lowerarm01" + s]], [.24, .17, .10]), .08)
        F.add(Tube([C + A_([.42 * x, -.05, .45]), H["upperleg01" + s] * .4 + H["lowerleg01" + s] * .6, H["lowerleg01" + s]], [.30, .20, .12]), .08)
        F.add(Tube([H["lowerarm01" + s], H["lowerarm01" + s] * .6 + H["wrist" + s] * .4, H["wrist" + s]], [.10, .105, .058]), .04)
        F.add(Tube([H["lowerleg01" + s], H["lowerleg01" + s] * .6 + H["foot" + s] * .4, H["foot" + s]], [.12, .12, .068]), .04)
    faces(b)
    b.eye = eyes(b, .0125)
    # La gueule : lèvres bourrelées, fosse profonde.
    lip = []
    for x in (-1, 1):
        q = [m + A_([x * r * 1.05, 0, .06 if 0 < i < 4 else .02]) for i, (m, r) in enumerate(zip(MAW, MR))]
        lip.append(q)
        F.add(Tube(q, [.05, .085, .10, .085, .05]), .05)
    F.cut(Tube([m + A_([0, 0, .10]) for m in MAW], [r * 1.02 for r in MR]), .035)
    F.cut(Tube([m + A_([0, 0, -.10]) for m in MAW], [r * .95 for r in MR]), .03)
    F.cut(Tube([m + A_([0, 0, .34]) for m in MAW[1:4]], [.15, .22, .16]), .04)
    b.mesh(.0078)
    V = b.V
    sac = b.sac = ss(1.25, 1.02, np.linalg.norm((V - C) / R0, axis=1)) 
    sinews(b, 1.1)
    log("relief")
    # Peau trop tendue : vergetures en éventail autour de la fente et sous le ventre.
    st = np.abs(np.sin(V[:, 1] * 34 + 7 * noise(V, .30, 3) + 3 * noise(V, .11, 4))) ** .6
    fz = np.max([ss(.20 * k, .12 * k, np.linalg.norm(V - q, axis=1)) for q, n, k, _ in b.fc], 0)
    b.push(-(1 - st) * .007 * sac * (1 - fz) * ss(-.1, .5, noise(V, .4, 5)) + sac * (1 - fz) * fbm(V, .30, 2, 6) * .030, 1)
    veins(b, [(C + A_([.5 * x, y, z]), (x, -.3, z * .2), 1.0, 6, .22) for x in (-1, 1) for y, z in ((.6, .3), (.1, -.7), (-.3, .5), (.4, -.5))] + limb_veins(b, (3, 3, 2, 3)), r=.009, push=.006)
    b.push(fbm(V, .22, 3, 1) * .012 + ridge(V, .09, 2, 5) * .003)
    V = b.V
    # Restes de pantalon et de chemise éclatés.
    tt = np.full(len(V), 9.)
    for s, _, _ in SIDES:
        a = limbc(V, H["lowerleg01" + s], H["foot" + s])[0]
        tt = np.where(b.grp("lowerleg01" + s, "lowerleg02" + s) > .5, a, np.where(b.grp("upperleg01" + s, "upperleg02" + s, "pelvis*", "root") > .5, -.6, tt))
    lo = ss(.55, .25, V[:, 1] - C[1] + .25) * ss(.0, .35, V[:, 2])
    b.tr = wrap(b, np.maximum((tt < 5) * 1., lo), np.where(tt < 5, tt - .55, V[:, 1] - 1.05), 0, .74, (.012, .014))
    return b


def finish(b, vs):
    V, H, h = b.V, b.h.pH, b.h
    vein = mask_lines(b, b.vl)
    c, t = S.curve(MAW, .004)
    rr = S.radii(MR, t)
    d, i = cKDTree(c).query(V, workers=S.WK)
    deep = ss(1.55, 1.05, d / np.maximum(rr[i], .05) + .12 * noise(V, .05, 3))
    inn = deep * (V[:, 2] < -.35)
    wound = sores(b, (1 - b.tr) * b.sac, .63, .13)
    ins = np.maximum(inn, wound)
    b.push(-wound * .010 + inn * ridge(V, .06, 3, 41) * .010, 1)
    ey = np.max([ss(.0150, .0136, np.linalg.norm(V - e, axis=1)) for e in b.eye], 0)
    b.tag = {}
    rng = np.random.default_rng(9)
    # Trois rangs de crocs plantés dans les lèvres, tournés vers la fente.
    for x in (-1, 1):
        own = "levreD" if x > 0 else "levreG"
        for row in range(3):
            for j in range(15 if row == 0 else 11):
                u = (j + .5 + .3 * rng.normal()) / (15 if row == 0 else 11) * .92 + .04
                k = int(np.clip(u, .03, .97) * (len(c) - 1))
                m, r = c[k], rr[k]
                L = (.05 + .13 * np.sin(np.pi * u)) * rng.uniform(.65, 1.25) * (1 - .22 * row)
                p = m + A_([x * (r + .035), 0, .025 + .085 * row])
                e = p + A_([-x * L, rng.normal() * .02, -.035 + .02 * rng.normal()])
                b.tag[len(b.spikes)] = own
                b.spikes.append(B.spike(p, e, .009 + .075 * L, A_([0, 0, .012]), n=6, rings=3) + ("dent",))
    human_teeth(b, b.tag, n=8)
    claws(b, .040, .014)
    A = np.stack([vein, b.tr, b.curv(16), ins, np.zeros(len(V)), ey], 1)
    head = b.grp("head", "jaw", "oris*", "eye*", "levator*", "orbi*", "oculi*", "risor*", "tempor*", "special*")
    fk = np.max([ss(.16 * k, .10 * k, np.linalg.norm(V - q, axis=1)) for q, n, k, _ in b.fc], 0)
    keep = np.clip(.15 + .8 * head + .6 * fk + .5 * inn + .4 * b.grp("wrist*", "metacarpal*", "finger*", "toe*"), 0, 1)
    b.low(10200, keep, cap=(np.maximum(head, inn), .42), dens=lambda v: 1 + .7 * (np.min([np.linalg.norm(v - q, axis=1) / k for q, n, k, _ in b.fc], 0) < .13) + .8 * (np.linalg.norm(v - H["head"], axis=1) < .2))
    joints = [(H[k + s], r) for s in (".R", ".L") for k, r in (("lowerarm01", .2), ("wrist", .15), ("foot", .15), ("lowerleg01", .2))]

    def post(P, N, A, c, ro, gl, ao):
        # Peau amincie sur les visages : livide sur les arêtes, sombre dans les creux.
        for q, n, k, R in b.fc:
            w = ss(.155 * k, .08 * k, np.linalg.norm(P - q, axis=1)) * (1 - A[:, 3]) * (1 - A[:, 1])
            c = lerp(c, lerp(c * [.55, .42, .48], np.minimum(c * [1.25, 1.18, 1.05], 1), ss(-.8, .8, A[:, 2])), w * .8)
        e = A[:, 5]
        c = lerp(c, rgb("b5b29c"), e)
        # Fond de la fosse presque noir.
        c = lerp(c, c * .25, ss(-.72, -.50, P[:, 2]) * A[:, 3] * (np.abs(P[:, 0]) < .3) * (P[:, 2] < -.2))
        gl = .5 * e
        return c, lerp(ro, .15, e), gl, ao
    det, col = flesh_paint(b, base="8d7a6c", joints=joints, dirt=.45, cloth="4a3d30", mould="241d16", post=post, scale=1.6, tones=(("9a8f86", .6, .5, -.2, .6), ("7d4f52", .35, .60, .0, .55), ("8c8a5a", .3, .35, .15, .6)))
    b.bake(A, col, det, S.Occ(b.F))
    r, mp = human_rig(b, [("bassin", "root", .20), ("ventre", "spine04", .20), ("torse", "spine03", .2), ("epaules", "spine01", .2), ("cou", "neck01", .07), ("cou2", "neck03", .06)])
    r.add("sac", C + A_([0, 0, .1]), "ventre", to=C + A_([0, -.25, -.2]), r=.42)
    for x, n in ((1, "D"), (-1, "G")):
        r.add("levre" + n, MAW[2] + A_([x * .34, 0, .22]), "sac", to=MAW[2] + A_([x * .22, 0, .0]), r=.13)
    r.finish()
    nm = r.names

    def fix(v, kind):
        return np.full(len(v), -1)
    # Le ventre suit le sac, les bords de la gueule suivent leurs lèvres.
    mp = [m for m in mp if m[1] not in ("bassin", "ventre", "torse", "epaules")]
    w = Wardrobe(b.V, b.N, r)
    for x in (-1, 1):
        q = [b.fl.surf(C, (x * .9, y, z), .05) if False else surf(b, (x * a, y, z)) for a, y, z in ((.9, .35, -.35), (1., .30, .05), (.9, .32, .45), (.55, .35, .8))]
        w.panel(q, .62, "toile", "5a5142", nu=12, nv=7, gather=1.15, fall=(x * .4, -1, .1), seed=2 + x, gap=.02, soft=.8, part=(0, 1) if x > 0 else (1, 0))
    for x in (-1, 1):
        q = [surf(b, (x * a, y, z)) for a, y, z in ((.15, .75, .25), (.5, .7, .1), (.8, .45, -.15))]
        w.panel(q, .40, "toile", "51493b", nu=7, nv=5, gather=1.2, fall=(x * .4, -.6, -.5), seed=6 + x, gap=.02, soft=.8, part=(.1, .7))
    # Bave et glaires en fils dans la gueule.
    rng = np.random.default_rng(3)
    for i in range(6):
        u = rng.uniform(.25, .8)
        m = c[int(u * (len(c) - 1))]
        q = m + A_([rng.uniform(-.12, .12), 0, -.06])
        w.ribbon([q, q + A_([.01, -.12, -.01]), q + A_([0, -.30 - .15 * rng.random(), 0])], [.030, .02, .012], "soie", "a08a72", n=4, part=(.2, .6), face=(0, 0, 1), stick=False, seed=i)
    R = h.pR["head"]
    for i in range(9):
        a = np.radians(-140 + 280 * i / 8)
        o = on(h, "head", hp(h, [.05 * np.sin(a), 1.69, -.02 + .055 * np.cos(a)]))
        q = b.fl.surf(o, R @ A_([np.sin(a), .4, np.cos(a)]), .03)
        w.ribbon([q, q + A_([.05 * np.sin(a), -.03, .06 * np.cos(a) + .02]), q + A_([.09 * np.sin(a), -.20, .10 * np.cos(a) + .03])], [.03, .04, .02], tint="4a3f35", n=4,
                 part=(i % 5 * .2, i % 5 * .2 + .2), face=R @ A_([np.sin(a), 0, np.cos(a)]), seed=i, stick=False)
    cl, m = w.mesh()
    b.export(r, extra=[cl], mhmap=mp, tag=b.tag)
    log("total", len(b.lf) + m, "triangles")
    if "vue" in sys.argv:
        b.shot(vs, res=420, extra=[w.view])


def surf(b, d):
    """Peau vue du centre du sac."""
    d = A_(d, float) / np.linalg.norm(d)
    q = b.V - C
    t = q @ d
    e = np.linalg.norm(q - t[:, None] * d, axis=1) / np.maximum(t, .1)
    k = np.where((t > 0), e, 9).argmin()
    return b.V[k] + b.N[k] * .02


if __name__ == "__main__":
    vs = [((1.3, 2.2, 5.4), (0, 1.1, .1), 32), ((-5.4, 1.5, 0), (0, 1.1, .0), 34), ((-1.6, 1.4, -4.2), (0, 1.1, -.3), 34)]
    if "pose" in sys.argv:
        h, p = body()
        view.render([(h.pv, h.f, None)], OUT + "/gorge_pose", vs, res=480, samples=8)
        sys.exit()
    b = build()
    if "hi" in sys.argv:
        b.preview(views=vs, res=480)
        sys.exit()
    finish(b, vs)
