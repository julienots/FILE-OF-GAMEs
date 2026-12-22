"""Le Sans-Visage : trop grand, trop maigre, sur quatre membres interminables ; la tête lisse s'ouvre en quatre lèvres dentées."""
from common import *
from cloth import Wardrobe


def body():
    h = mh.Human(gender=1, age=.8, muscle=.5, weight=.02, height=.6, scale=1.28, targets={
        "torso/torso-muscle-pectoral-decr": 1, "stomach/stomach-tone-incr": 1, "torso/torso-scale-horiz-decr": .4})
    p = mh.Pose(h, root=(0, 1.30, .60), root_rot=(-62, 0, 0))
    for b, a, s in zip(["spine05", "spine04", "spine03", "spine02", "spine01"],
                       [(0, .75, -.8), (0, .55, -1), (0, .12, -1), (0, -.30, -1), (0, -.55, -1)], [1.25, 1.3, 1.3, 1.15, 1.1]):
        p.a[b] = a
        p.s[b] = s
        p.t[b] = 1.38
    for b, a in zip(["neck01", "neck02", "neck03"], [(0, -.35, -1), (0, 0, -1), (0, .25, -1)]):
        p.a[b] = a
        p.s[b] = 1.7
        p.t[b] = .82
    p.a["head"] = (0, .9, -.5)
    for s, k in ((".R", 1), (".L", -1)):
        f = lambda q: [q[0] * k, q[1], q[2]]
        p.a["clavicle" + s] = f((.8, .30, -.45))
        p.limb(s, mh.ARM, [f((.64, 1.80, -.34)), f((.72, .17, -1.12))], (1.4, 1.35))
        p.a["wrist" + s] = f((.10, -.36, -.9))
        p.s["wrist" + s] = 1.25
        p.t["wrist" + s] = 1.2
        p.fingers(s, [f((-.75, -.25, -.55)), f((-.32, -.05, -1)), f((0, 0, -1)), f((.3, -.05, -1)), f((.65, -.1, -.8))],
                  curl=(-.18, .12, .75), stretch=1.75, thick=1.2, palm=f((.1, -.25, -1)))
        p.limb(s, mh.LEG, [f((.54, 1.60, .08)), f((.48, .19, .98))], (1.12, 1.2))
        p.a["foot" + s] = f((.18, -.42, -1))
        p.s["foot" + s] = 1.2
    p.go()
    return h, p


C = A_([0, 1.56, -1.24])            # centre de la gueule
PET = [np.radians(a) for a in (45, 135, 225, 315)]


def pdir(a):
    return A_([np.cos(a), np.sin(a), 0.])


def petal(a):
    d = pdir(a)
    return [C + d * .085 + A_([0, 0, .07]), C + d * .165 + A_([0, 0, -.06]), C + d * .185 + A_([0, 0, -.17]), C + d * .15 + A_([0, 0, -.29])]


def build():
    b = Build("sans_visage")
    h, p = body()
    fl = Flesh(h, 2, drop=["head", "jaw", "oris*", "eye*", "levator*", "orbi*", "oculi*", "risor*", "special*", "tempor*", "tongue*"])
    H, T = h.pH, h.pT
    F = b.F
    F.add(fl.solid(.002), 0)
    # Cou, crâne lisse, quatre lèvres.
    F.add(Tube([H["neck02"] + A_([0, 0, .06]), H["neck03"] + A_([0, .02, 0]), A_([0, 1.60, -1.05])], [.075, .068, .092]), .06)
    F.add(Ball((0, 1.625, -1.11), (.135, .15, .18)), .05)
    for a in PET:
        F.add(Tube(petal(a), [.075, .118, .100, .022], flat=(pdir(a), .24)), .035)
    F.cut(Tube([C + A_([0, .01, .10]), C + A_([0, 0, -.02]), C + A_([0, 0, -.2])], [.045, .092, .12]), .02)
    # Échine : vertèbres qui percent.
    sp = [h.pH[k] for k in ("spine05", "spine04", "spine03", "spine02", "spine01")] + [h.pH["neck01"], h.pH["neck02"], h.pH["neck03"]]
    c, t = S.curve(sp, .01)
    b.spine = c
    tg = np.gradient(c, axis=0)
    tg /= np.linalg.norm(tg, axis=1, keepdims=True)
    L = np.cumsum(np.r_[0, np.linalg.norm(np.diff(c, axis=0), axis=1)])
    b.vert = []
    for i, s in enumerate(np.arange(.03, L[-1], .073)):
        k = np.searchsorted(L, s)
        k = min(k, len(c) - 1)
        up = np.cross(tg[k], [1, 0, 0])
        up *= np.sign(up[1]) or 1
        q = fl.surf(c[k], up, .025)
        b.vert.append(q)
        F.add(Ball(q + up * .004, (.017, .021, .026)), .026)
    # Os des coudes, genoux, poignets, chevilles.
    for s, x in ((".R", 1), (".L", -1)):
        for j, r in (("lowerarm01", .050), ("lowerleg01", .068), ("wrist", .038), ("foot", .046)):
            F.add(Ball(H[j + s], (r, r * 1.15, r)), .05)
        F.add(Ball(H["lowerarm01" + s] + A_([.01 * x, .03, .035]), .026), .04)
        F.add(Ball(H["lowerleg01" + s] + A_([.0, .035, -.035]), (.045, .04, .045)), .04)
        q = H["upperarm01" + s]
        F.add(Ball(q + A_([.01 * x, .02, 0]), .06), .06)
    b.fl, b.h = fl, h
    log("champ prêt")
    V, N = b.mesh(.005)
    g = b.grp
    H = h.pH
    tors = g("spine*", "clavicle*", "shoulder*", "breast*")
    # Côtes : crêtes inclinées de part et d'autre de l'échine.
    d, k = cKDTree(c).query(V, workers=S.WK)
    along = L[k]
    lat = np.abs(V[:, 0])
    under = ss(.02, -.05, V[:, 1] - c[k, 1])
    rib = .5 + .5 * np.cos((along - lat * .55 - under * .05) * 2 * np.pi / .062 + .5 * noise(V, .2, 3))
    rm = tors * ss(.045, .075, lat) * ss(L[-1] * .30, L[-1] * .40, along) * ss(L[-1] * .80, L[-1] * .70, along)
    b.push(rm * ((rib ** 1.4) * .016 - .011))
    # Ventre creusé sous les côtes.
    b.push(-tors * ss(L[-1] * .40, L[-1] * .28, along) * ss(L[-1] * .06, L[-1] * .16, along) * under * .035, 6)
    # Tendons et muscles étirés.
    e = np.zeros(len(V))
    for s in (".R", ".L"):
        for (x, y, n, am, o) in (("upperarm01", "lowerarm01", 6, .0085, 1), ("lowerarm01", "wrist", 7, .0085, 2), ("upperleg01", "lowerleg01", 7, .010, 3), ("lowerleg01", "foot", 6, .009, 4)):
            m = g(x + s, x.replace("01", "02") + s)
            e += m * sinew(b.V, H[x + s], H[y + s], n, am, o + len(s) + (s == ".L") * 7)
        # Tendons de la main, jusqu'aux phalanges.
    b.push(e, 1)
    hand = g("wrist*", "metacarpal*", "finger*", "foot*", "toe*")
    tl = Lines()
    for s in (".R", ".L"):
        for i in range(1, 5):
            tl.add([fl.surf(H["wrist" + s] * .7 + H["finger%d-1%s" % (i + 1, s)] * .3, (0, 1, .1), .015), fl.surf(H["finger%d-1%s" % (i + 1, s)], (0, 1, 0), .012)], .006)
    d, r, _ = tl.near(b.V)
    b.push(hand * np.exp(-(d / .006) ** 2) * .005)
    log("relief")
    # Veines.
    rng = np.random.default_rng(3)
    tree = cKDTree(b.V)
    vl = Lines()
    for s in (".R", ".L"):
        for x, y, n in (("upperarm01", "lowerarm01", 3), ("lowerarm01", "wrist", 4), ("upperleg01", "lowerleg01", 3), ("lowerleg01", "foot", 4)):
            a, z = H[x + s], H[y + s]
            for i in range(n):
                st = a + (z - a) * rng.uniform(.02, .45) + rng.normal(size=3) * .06
                walk(b.V, b.N, tree, st, z - a, rng.uniform(.4, .8), rng, .012, .5, .0055, .07, vl)
    for i in range(16):
        st = c[rng.integers(len(c) // 5, len(c) - 5)] + A_([rng.choice([-1, 1]) * .12, rng.uniform(-.1, .12), 0])
        walk(b.V, b.N, tree, st, rng.normal(size=3) * [.6, .6, 1], .4, rng, .010, .7, .0045, .14, vl)
    for i in range(12):
        a = rng.uniform(0, 6.28)
        walk(b.V, b.N, tree, A_([.1 * np.cos(a), 1.62 + .12 * np.sin(a), -1.0]), (0, 0, -1), .32, rng, .008, .6, .0035, .16, vl)
    b.vl = vl
    log("veines")
    d, r, _ = vl.near(b.V, .05)
    vein = np.exp(-(d / np.maximum(r, 1e-4) / 1.1) ** 2) * (d < 1)
    b.push(vein * .0028)
    # Peau distendue : ondulations, plis aux articulations.
    b.push(fbm(b.V, .12, 3, 1) * .005 + ridge(b.V * [1, 1, 1], .05, 2, 5) * .0016)
    # Haillon de pantalon : bassin et cuisses jusqu'au tiers.
    tr = trouser(b, g)
    fold = ridge(b.V * [1, .45, 1], .10, 2, 9) - .4 + .5 * fbm(b.V, .05, 2, 4)
    b.push(tr * (.013 + .012 * fold), 1)
    b.tr = tr
    return b


def trouser(b, g):
    """Masque du haillon noir : bassin et cuisses, bord déchiqueté."""
    H = b.h.pH
    V = b.V
    leg = g("upperleg*", "pelvis*", "root", "spine05")
    m = np.zeros(len(V))
    tt = np.full(len(V), -1.)
    for s in (".R", ".L"):
        t, r, ph = limbc(V, H["upperleg01" + s], H["lowerleg01" + s])
        ok = g("upperleg01" + s, "upperleg02" + s) > .5
        tt = np.where(ok, t, tt)
    ed = tt - .55 - .30 * noise(V, .13, 4) - .16 * noise(V, .035, 5)
    m = leg * ss(.012, -.012, ed)
    hole = ss(.66, .70, fbm(V, .11, 3, 8) * .5 + .5 + .10 * (tt > .1))
    up = ss(-.02, .02, noise(V, .12, 6) * .06 + .07 - (V[:, 2] * -1 + .52) )
    return (m > .5) * (1 - hole) * up


SKIN = A_([.66, .62, .56])


def teeth(b):
    rng = np.random.default_rng(5)
    for a in PET:
        d = pdir(a)
        side = A_([-d[1], d[0], 0])
        c, t = S.curve(petal(a), .002)
        w = S.radii([.075, .118, .100, .022], t)
        for sg in (-1, 1):
            for j in range(9):
                u = .22 + .085 * j
                k = int(np.searchsorted(t, u))
                q = c[k] + side * sg * w[k] * .86 - d * .008
                l = rng.uniform(.030, .062) * (1.15 - .5 * abs(u - .55))
                ax = -d * .75 - side * sg * .35 + A_([0, 0, -.35 + rng.normal() * .2])
                ax /= np.linalg.norm(ax)
                b.spikes.append(B.spike(q, q + ax * l, .0075, bend=A_([0, 0, -.008]), n=5, rings=2) + ("dent",))
        for j in range(5):       # seconde rangée, au creux de la lèvre
            u = .30 + .12 * j
            k = int(np.searchsorted(t, u))
            for sg in (-.45, .45):
                q = c[k] + side * sg * w[k] - d * .024
                b.spikes.append(B.spike(q, q - d * rng.uniform(.018, .034) + A_([0, 0, -.012]), .006, n=5, rings=2) + ("dent",))
    for j in range(16):          # couronne au fond de la gorge
        a = 2 * np.pi * j / 16
        d = pdir(a)
        q = C + d * .078 + A_([0, 0, .035])
        b.spikes.append(B.spike(q, q - d * .036 + A_([0, 0, -.018]), .006, n=5, rings=2) + ("dent",))


def claws(b):
    H, T = b.h.pH, b.h.pT
    for s in (".R", ".L"):
        for i in range(5):
            q, e = H["finger%d-3%s" % (i + 1, s)], T["finger%d-3%s" % (i + 1, s)]
            d = (e - q) / np.linalg.norm(e - q)
            b.spikes.append(B.spike(e - d * .012 + A_([0, .004, 0]), e + d * .045 + A_([0, -.010, 0]), .0085, n=6, rings=3) + ("griffe",))
        for i in range(5):
            n = "toe%d-%d%s" % (i + 1, 2 if i == 0 else 3, s)
            q, e = H[n], T[n]
            d = (e - q) / np.linalg.norm(e - q)
            b.spikes.append(B.spike(e - d * .006 + A_([0, .006, 0]), e + d * .022, .007, n=5, rings=2) + ("griffe",))


def finish(b, vs):
    V = b.V
    d, r, _ = b.vl.near(V, .05)
    vein = np.exp(-(d / np.maximum(r, 1e-4) / 1.3) ** 2) * (d < 1)
    # Intérieur de la gueule : côté axe des pétales et gorge.
    q = V - C
    rad = np.hypot(q[:, 0], q[:, 1])
    inw = -(b.N[:, 0] * q[:, 0] + b.N[:, 1] * q[:, 1]) / np.maximum(rad, 1e-4)
    ins = ss(-.05, .25, inw + .25 * noise(V, .02, 2)) * (V[:, 2] < -1.08) * (rad < .235)
    ins = np.maximum(ins, (V[:, 2] < -1.08) * (V[:, 2] > -1.32) * (rad < .10))
    ins = S.blur(ins, b.M, 3)
    # Plaies : la peau a craqué sur l'échine et les flancs.
    w = ss(.52, .66, fbm(V, .16, 4, 31) * .5 + .5 + .10 * b.grp("spine*")) * (1 - b.tr) * (V[:, 2] > -.75) * np.clip(b.grp('spine*', 'clavicle*', 'shoulder*', 'breast*') + .35 * (noise(V, .4, 77) > .25), 0, 1)
    ins = np.maximum(ins, w)
    b.push(-w * .006, 1)
    A = np.stack([vein, b.tr, b.curv(14), ins, np.zeros(len(V))], 1)
    keep = np.clip(.25 + .6 * (V[:, 2] < -1.02) * (V[:, 1] > 1.2) + .5 * b.grp("wrist*", "metacarpal*", "finger*", "toe*"), 0, 1)
    b.low(10800, keep, dens=lambda v: 1 + .7 * ((v[:, 2] < -1.0) & (v[:, 1] > 1.2)))
    H = b.h.pH
    joints = [(H[k + s], r) for s in (".R", ".L") for k, r in (("lowerarm01", .16), ("lowerleg01", .18), ("wrist", .14), ("foot", .14), ("upperarm01", .18))]

    def post(P, N, A, c, ro, gl, ao):
        return c, ro, A[:, 3] * ss(-1.18, -1.10, P[:, 2]) * (np.hypot(P[:, 0], P[:, 1] - C[1]) < .1) * .5, ao
    det, col = flesh_paint(b, base="958d80", joints=joints, post=post)
    b.bake(A, col, det, S.Occ(b.F))
    r = rig(b).finish()
    w = Wardrobe(b.V, b.N, r)
    # Restes d'habit noir : pans cousus aux hanches, lambeaux de veste sur le dos, col arraché.
    h0 = H["upperleg01.R"][1]
    w.panel([(-.17, h0 + .13, .58), (0, h0 + .16, .70), (.17, h0 + .13, .58)], .62, tint="2b2a30", nu=10, nv=8, gather=1.3, fall=(0, -1, .35), seed=1)
    for x in (-1, 1):
        w.panel([(.20 * x, h0 + .10, .55), (.21 * x, h0 + .16, .34), (.15 * x, h0 + .16, .16)], .50, tint="29282e", nu=7, nv=6, gather=1.35, seed=2 + x, part=(.0, .6) if x > 0 else (.4, 1))
    sp = b.spine
    q = [b.fl.surf(sp[int(len(sp) * t)], (0, 1, 0), .03) for t in (.42, .56, .68)]
    for x in (-1, 1):
        w.panel([p + A_([.03 * x, .02, 0]) for p in q], .46, tint="26252b", nu=8, nv=7, gather=1.15, fall=(x, -.2, .1), seed=5 + x, part=(.1, .9), soft=.8)
    cl, n = w.mesh()
    b.export(r, extra=[cl])
    log("total", len(b.lf) + n, "triangles")
    if "vue" in sys.argv:
        b.shot(vs, res=420, extra=[w.view])


def rig(b):
    H, T = b.h.pH, b.h.pT
    r = B.Rig()
    r.add("bassin", H["root"], to=H["spine04"], r=.13)
    r.add("ventre", H["spine04"], "bassin", r=.10)
    r.add("torse", H["spine03"], "ventre", r=.12)
    r.add("epaules", H["spine01"], "torse", to=H["neck01"], r=.12)
    r.add("cou", H["neck01"], "epaules", r=.07)
    r.add("cou2", H["neck03"], "cou", r=.06)
    r.add("tete", (0, 1.62, -1.02), "cou2", to=(0, 1.62, -1.17), r=.13)
    for i, a in enumerate(PET):
        d = pdir(a)
        r.add("levre%d" % i, C + d * .115 + A_([0, 0, .02]), "tete", to=petal(a)[3], r=.07)
    for s, n in ((".R", "D"), (".L", "G")):
        r.add("bras" + n, H["upperarm01" + s], "epaules", to=H["lowerarm01" + s], r=.055)
        r.add("avantbras" + n, H["lowerarm01" + s], "bras" + n, to=H["wrist" + s], r=.045)
        r.add("main" + n, H["wrist" + s], "avantbras" + n, to=H["finger3-1" + s], r=.04)
        for i in range(5):
            r.add("doigt%d%s" % (i + 1, n), H["finger%d-1%s" % (i + 1, s)], "main" + n, to=H["finger%d-2%s" % (i + 1, s)], r=.016)
            r.add("griffe%d%s" % (i + 1, n), H["finger%d-2%s" % (i + 1, s)], "doigt%d%s" % (i + 1, n), to=T["finger%d-3%s" % (i + 1, s)], r=.014)
        r.add("cuisse" + n, H["upperleg01" + s], "bassin", to=H["lowerleg01" + s], r=.075)
        r.add("tibia" + n, H["lowerleg01" + s], "cuisse" + n, to=H["foot" + s], r=.055)
        r.add("pied" + n, H["foot" + s], "tibia" + n, to=H["toe2-1" + s], r=.045)
        r.add("orteils" + n, H["toe2-1" + s], "pied" + n, to=T["toe2-3" + s], r=.04)
    return r


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "pose":
        h, p = body()
        view.render([(h.pv, h.f, None)], OUT + "/sv_pose", view.turn((0, 1.1, 0), 5.4, 1.6, (180, 90, 0, 215), 32), res=480, samples=8)
        sys.exit()
    b = build()
    teeth(b)
    claws(b)
    vs = [((1.1, 1.9, 4.6), (0, 1.1, 0), 36), ((-4.6, 1.5, 0), (0, 1.1, 0), 36), ((-1.0, 1.7, -2.6), (0, 1.45, -1.0), 28), ((.7, 2.2, 1.6), (0, 1.4, -.1), 45)]
    if "hi" in sys.argv:
        b.preview(views=vs, res=420)
        sys.exit()
    finish(b, vs)
