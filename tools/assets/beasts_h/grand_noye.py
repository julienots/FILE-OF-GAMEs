"""Le Grand Noyé : neuf mètres de noyés soudés. Sculpté au cinquième, agrandi à l'export."""
from common import *
from cloth import Wardrobe
K = 5.0
HEAD = ("head", "jaw", "oris*", "eye*", "levator*", "orbi*", "oculi*", "risor*", "tempor*", "special*", "tongue*")


def body():
    h = mh.Human(gender=1, age=.8, muscle=.55, weight=.80, height=.5, scale=1.06, targets={
        "stomach/stomach-pregnant-incr": .6, "torso/torso-muscle-pectoral-decr": .6, "head/head-fat-decr": .8, "head/head-age-incr": .8,
        "expression/units/caucasian/mouth-open": 1.})
    p = mh.Pose(h, root=(0, .93, .06), root_rot=(-6, 0, 0))
    for b, a, s in zip(["spine05", "spine04", "spine03", "spine02", "spine01"],
                       [(0, 1, .02), (.02, 1, -.12), (.02, 1, -.38), (0, 1, -.70), (0, 1, -1.0)], [1.1, 1.15, 1.15, 1.05, 1.0]):
        p.a[b], p.s[b], p.t[b] = a, s, 1.12
    for b, a in zip(["neck01", "neck02", "neck03"], [(.02, .35, -1), (.05, .20, -1), (.06, .30, -1)]):
        p.a[b], p.s[b], p.t[b] = a, 1.25, 1.1
    p.a["head"], p.t["head"], p.s["head"] = (.10, 1, -.35), 1.10, 1.10
    p.r["jaw"] = (-12, 0, 0)
    for s, k in ((".R", 1), (".L", -1)):
        f = lambda q: [q[0] * k, q[1], q[2]]
        p.a["clavicle" + s] = f((1, -.02, -.25))
        p.limb(s, mh.ARM, [f((.42, .97, -.24 - .02 * k)), f((.36, .47, -.40 + .03 * k))], (1.12, 1.25))
        p.a["wrist" + s], p.s["wrist" + s], p.t["wrist" + s] = f((-.02, -1, -.18)), 1.3, 1.35
        p.fingers(s, [f((-.45, -.8, -.45)), f((-.18, -1, -.22)), f((-.04, -1, -.12)), f((.10, -1, -.06)), f((.24, -1, .02))],
                  curl=(0, .02, .05), stretch=1.55, thick=1.25, palm=f((0, -1, -.18)))
        p.limb(s, mh.LEG, [f((.215, .52, -.10 - .03 * k)), f((.19, .085, .045))], (1.1, 1.3), (12, 8))
        p.a["foot" + s], p.s["foot" + s], p.t["foot" + s] = f((.14, -.42, -1)), 1.15, 1.3
    p.go()
    return h, p


FACES = [(.80, .55, .42, 20), (.62, -.70, .38, -25), (.45, .30, .36, 8), (.92, -.25, .34, 60), (.30, -.45, .34, -50), (.70, 1.35, .36, 30), (.50, -1.5, .38, -15), (.22, .75, .32, 80)]


def build():
    b = Build("grand_noye")
    h, p = body()
    b.h = h
    b.fl = fl = Flesh(h, 2)
    H, F = h.pH, b.F
    F.add(fl.solid(.004), 0)
    b.sp = sp = Spine(b, [H[k] for k in ("root", "spine05", "spine04", "spine03", "spine02", "spine01", "neck01")], up=(0, .4, 1))
    # Masse gonflée d'eau : ventre, bosse, membres engorgés.
    F.add(Ball((0, 1.05, -.10), (.20, .20, .19)), .08)
    F.add(Ball(sp.at(.80)[0] + sp.at(.80)[1] * .07, (.19, .15, .15)), .10)
    for s, x, _ in SIDES:
        F.add(Tube([H["lowerarm01" + s], H["lowerarm01" + s] * .55 + H["wrist" + s] * .45, H["wrist" + s]], [.052, .062, .046]), .04)
        F.add(Tube([H["lowerleg01" + s] + A_([0, .03, 0]), H["lowerleg01" + s] * .55 + H["foot" + s] * .45 + A_([0, 0, .02]), H["foot" + s]], [.078, .082, .062]), .05)
        F.add(Ball(H["upperarm01" + s] + A_([.02 * x, .01, 0]), (.085, .08, .085)), .06)
    sp.knobs(F, .10, 1., .050, 1.1, k=.02)
    # Noyés qui poussent sous la peau du dos et des flancs.
    b.fc = []
    for i, (t, a, k, tw) in enumerate(FACES):
        c, n = sp.at(t)
        d = n * np.cos(a) + A_([np.sin(a), 0, 0])
        q = fl.surf(c, d, .03) + d * (.03 if .6 < t else .012)
        b.fc.append((q, d, k, mask(F, q, d, k, tw, i % 2, .55 + .1 * (i % 4), [1., .6, .9, .5][i % 4])))
    # Bras de noyés soudés qui sortent du dos et des côtes.
    rng = np.random.default_rng(6)
    b.reach = []
    for t, a, L in ((.72, .15, .17), (.52, 1.1, .16), (.60, -1.15, .18), (.36, -.1, .14), (.86, -.75, .15), (.80, .95, .16)):
        c, n = sp.at(t)
        d = n * np.cos(a) + A_([np.sin(a), 0, 0])
        q = fl.surf(c, d, .03)
        e = q + d * L * .55 + A_([0, .02, 0])
        w = e + d * L * .25 + A_([rng.normal() * .03, -.35 * L, -.02])
        F.add(Tube([q - d * .03, e, w], [.024, .0155, .0115]), .018)
        for j in range(4):
            g = w + (w - e) / np.linalg.norm(w - e) * .042 + A_([(j - 1.5) * .010, rng.normal() * .004, rng.normal() * .006])
            F.add(Tube([w, (w + g) / 2 + A_([(j - 1.5) * .005, .004, 0]), g], [.0075, .0056, .0042]), .006)
        b.reach.append((q, e, w))
    # Cage thoracique ouverte sur le devant : fosse sombre où l'on voit encore des visages.
    c, n = sp.at(.62)
    b.pit = [sp.at(.46)[0] - sp.at(.46)[1] * .10, c - n * .10, sp.at(.76)[0] - sp.at(.76)[1] * .10]
    far = [fl.surf(sp.at(t)[0], -sp.at(t)[1], .03) for t in (.46, .62, .76)]
    F.cut(Tube([q * .55 + r * .45 for q, r in zip(far, b.pit)], [.055, .085, .055]), .015)
    F.cut(Tube(far, [.050, .092, .050]), .015)
    q = b.pit[1] + A_([.02, -.02, .015])
    b.fc.append((q, -n, .42, mask(F, q, -n, .42, 14, 0, .6, 1., sink=-.02)))
    # Orbites crevées, gueule défoncée.
    k = h.scale
    b.eye = []
    for x in (-1, 1):
        e = hp(h, (.031 * x, 1.606, -.128))
        F.cut(Ball(on(h, "head", e), .021 * k), .008)
        F.cut(Ball(on(h, "head", e + A_([0, 0, .022]) * k), .018 * k), .006)
        q = on(h, "head", e + A_([0, .001, .036]) * k)
        F.add(Ball(q, .0165 * k), .0)
        b.eye.append(q)
    F.cut(Tube([on(h, "head", hp(h, (0, 1.545, -.080))), on(h, "head", hp(h, (0, 1.522, -.17)))], [.027, .031]), .008)
    b.mesh(.0050)
    V = b.V
    tors = b.grp("spine*", "clavicle*", "shoulder*", "breast*")
    sp.ribs(tors, .42, .92, .012, .052, belly=0)
    sinews(b, .9)
    log("relief")
    veins(b, limb_veins(b, (4, 5, 4, 5)) + [(sp.at(.35)[0] + A_([.12 * x, 0, -.1]), (0, 1, -.2), .5, 9, .08) for x in (-1, 1)] + [(H["head"], (0, 1, 0), .2, 8, .06)], r=.0042, push=.0026)
    b.push(fbm(V, .10, 3, 1) * .008 + ridge(V, .045, 3, 5) * .0022)
    # Peau détrempée qui glisse en plis, puis balanes par colonies.
    V = b.V
    sag = np.abs(np.sin(V[:, 1] * 62 + 3.4 * noise(V, .10, 6))) ** .5
    b.push((sag - .75) * .0040 * ss(-.1, .4, noise(V, .22, 7)), 1)
    V = b.V
    co = b.co = ss(.60, .70, fbm(V, .13, 3, 61) * .5 + .5 + .10 * ss(.9, .1, V[:, 1])) * (1 - .8 * b.grp(*HEAD))
    d, i = cells(V, .021, 9)
    cone = ss(.62, .22, d[:, 0]) - 1.25 * ss(.24, .10, d[:, 0])
    b.cone = cone * co
    b.push(co * cone * .0085)
    # Pantalon de marin pourri, du ventre aux genoux.
    V = b.V
    tt = np.full(len(V), 9.)
    for s, _, _ in SIDES:
        a = limbc(V, H["lowerleg01" + s], H["foot" + s])[0]
        tt = np.where(b.grp("lowerleg01" + s, "lowerleg02" + s) > .5, a, np.where(b.grp("upperleg01" + s, "upperleg02" + s, "pelvis*", "root", "spine05") > .5, -.6, tt))
    b.tr = wrap(b, (tt < 5) * 1., np.where(tt < .0, V[:, 1] - 1.0, tt - .35), 0, .80, (.007, .008))
    return b


def finish(b, vs):
    V, H, h = b.V, b.h.pH, b.h
    k = h.scale
    vein = mask_lines(b, b.vl)
    c = S.curve(b.pit, .004)[0]
    front = ss(.0, -.03, b.sp.coord(V)[2])
    pit = ss(.135, .085, cKDTree(c).query(V, workers=S.WK)[0]) * front * ss(.1, -.5, b.curv(26))
    wound = sores(b, (1 - b.tr) * (1 - b.co), .63, .07)
    m = on(h, "head", hp(h, [0, 1.530, -.12]))
    mouth = ss(.050, .034, np.linalg.norm(V - m, axis=1)) * ss(-.5, -.1, -b.curv(8))
    ins = np.maximum.reduce([wound * .9, pit, mouth])
    b.push(-wound * .005, 1)
    ey = np.max([ss(.0205, .0180, np.linalg.norm(V - e, axis=1)) for e in b.eye], 0)
    b.tag = {}
    human_teeth(b, b.tag, n=12, L=.016, sharp=.4)
    claws(b, .016, .0075)
    # Côtes brisées qui bâillent autour de la fosse.
    for i, t in enumerate(np.linspace(.45, .80, 6)):
        q, n = b.sp.at(t)
        for x in (-1, 1):
            p0 = b.fl.surf(q, -n + A_([.95 * x, 0, 0]), .03) + n * .012
            e = b.fl.surf(q, -n + A_([.28 * x, 0, 0]), .03) - n * (.030 + .012 * (i % 3)) - A_([0, .030, 0])
            b.spikes.append(B.spike(p0, e, .0105, -n * .035 + A_([.012 * x, 0, 0]), n=5, rings=5, tip=.45) + ("os",))
    # Bois flotté planté dans le crâne.
    rng = np.random.default_rng(4)
    for x in (-1, 1):
        r = on(h, "head", hp(h, [.040 * x, 1.685, -.045]))
        f = on(h, "head", hp(h, [.115 * x, 1.830, -.03]))
        b.spikes.append(B.spike(r, f, .016, A_([.015 * x, 0, 0]), n=6, rings=4, tip=.6) + ("epine",))
        for d, L, q in ((A_([.75 * x, .8, .3]), .20, 1.), (A_([.1 * x, 1., -.45]), .15, .97), (A_([-.25 * x, .9, .5]), .09, .55), (A_([1. * x, .15, -.2]), .08, .75)):
            o = r + (f - r) * q
            b.spikes.append(B.spike(o, o + d / np.linalg.norm(d) * L * rng.uniform(.85, 1.15), .0095, A_([0, .012 * x, .01]), n=5, rings=4, tip=.15) + ("epine",))
    A = np.stack([vein, b.tr, b.curv(16), ins, np.zeros(len(V)), ey, b.co, b.cone, pit], 1)
    head = b.grp(*HEAD)
    hc = on(h, "head", hp(h, [0, 1.6, -.05]))
    fk = np.max([ss(.16 * q[2], .10 * q[2], np.linalg.norm(V - q[0], axis=1)) for q in b.fc], 0)
    rk = np.min([limbc_d(V, q) for q in b.reach], 0) < .035
    keep = np.clip(.2 + .8 * head + .55 * fk + .7 * rk + .35 * b.grp("wrist*", "metacarpal*", "finger*"), 0, 1)
    b.low(13800, keep, cap=(np.maximum.reduce([head, pit, fk]), .42), dens=lambda v: 1 + .9 * (np.linalg.norm(v - hc, axis=1) < .19))
    joints = [(H[q + s], .11) for s in (".R", ".L") for q in ("lowerarm01", "wrist", "foot")]

    def post(P, N, A, c, ro, gl, ao):
        e, co, cone, pit = A[:, 5:9].T
        # Vase et algues rases : plus denses vers le bas et sur le dessus des formes.
        al = ss(.05, .55, fbm(P * [1, .5, 1], .11, 4, 71) + .35 * N[:, 1] + .25 * ss(.8, .2, P[:, 1]))
        c = lerp(c, lerp(np.tile(rgb("2a3320"), (len(P), 1)), rgb("4c5a34"), ss(-.4, .6, fbm(P, .015, 3, 72))), al * .72 * (1 - A[:, 3]))
        drip = ss(.35, .75, fbm(P * [1, .10, 1], .022, 3, 73))
        c = lerp(c, rgb("1f2219"), drip * .55 * (1 - A[:, 3]))
        # Balanes calcaires, cratère noir.
        c = lerp(c, lerp(np.tile(rgb("6f6c5c"), (len(P), 1)), rgb("bdb79f"), ss(.1, .8, cone)), ss(.04, .22, np.abs(cone)) * co)
        c = lerp(c, rgb("12130f"), ss(-.02, -.30, cone) * co)
        ro = lerp(lerp(ro, .30, al * .6), .8, co * ss(.05, .3, cone))
        for q, n, kk, R in b.fc:
            w = ss(.155 * kk, .08 * kk, np.linalg.norm(P - q, axis=1))
            c = lerp(c, lerp(c * [.40, .36, .36], np.minimum(c * 1.1 + .16, 1), ss(-.8, .8, A[:, 2])), w * .75)
        for q, e_, w_ in b.reach:
            w = ss(.030, .015, limbc_d(P, (q + (e_ - q) * .3, e_, w_)))
            c = lerp(c, rgb("8d8c7e") * (.75 + .3 * noise(P, .02, 74)[:, None]), w * .75)
        c = lerp(c, c * .30, pit * ss(.2, -.8, A[:, 2]))
        # Orbites : trou noir, lueur verte au fond.
        d = np.min([np.linalg.norm(P - q, axis=1) for q in b.eye], 0)
        c = lerp(c, rgb("060807"), ss(.050, .030, d) * (1 - e))
        c = lerp(c, rgb("b9ffd8"), e)
        return c, ro, e, ao
    det, col = flesh_paint(b, base="7e8a80", joints=joints, dirt=.20, cloth="35362e", mould="222a1c", post=post, scale=.8, vein="2f3f4a",
                           tones=(("5f6d66", .30, .6, -.2, .6), ("5d4f5c", .18, .55, .05, .55), ("9a9474", .14, .4, .15, .6)), raw=("241013", "55302c"))
    b.bake(A, col, det, S.Occ(b.F))
    r, mp = human_rig(b, [("bassin", "root", .15), ("ventre", "spine04", .15), ("torse", "spine03", .15), ("epaules", "spine01", .15), ("cou", "neck01", .08), ("cou2", "neck03", .07)])
    r.finish()
    w = Wardrobe(b.V, b.N, r)
    sp = b.sp
    rng = np.random.default_rng(12)

    def alg(p, L, wd, out, i, tint=None):
        w.ribbon([p, p + out * .016 + A_([0, -L * .35, 0]), p + out * .012 + A_([rng.normal() * .015, -L, rng.normal() * .015])], [wd, wd * 1.15, wd * .6], "algue",
                 tint or ["5b6b38", "3f4d2c", "6d6a3a"][i % 3], n=4, part=(.0, 1) if i % 2 else (1, .0), face=out, seed=i, gap=.006, soft=.8)
    for i in range(34):
        t = rng.uniform(.18, .98)
        a = rng.uniform(-1.9, 1.9)
        c_, n = sp.at(t)
        d = n * np.cos(a) + A_([np.sin(a), 0, 0])
        alg(b.fl.surf(c_, d, .03) + d * .008, rng.uniform(.14, .34), .040, d / np.linalg.norm(d), i)
    for s, x, _ in SIDES:
        for q, e, m_ in (("upperarm01", "lowerarm01", 5), ("lowerarm01", "wrist", 6), ("upperleg01", "lowerleg01", 5), ("lowerleg01", "foot", 3)):
            for i in range(m_):
                o = H[q + s] + (H[e + s] - H[q + s]) * ((i + .5) / m_)
                a = rng.uniform(0, 6.28)
                d = A_([np.cos(a), .1, np.sin(a)])
                alg(b.fl.surf(o, d, .03), rng.uniform(.10, .24), .030, d, i + 3)
    for i in range(14):
        a = np.radians(-160 + 320 * i / 13)
        R = h.pR["head"]
        d = R @ A_([np.sin(a), .55, np.cos(a)])
        o = on(h, "head", hp(h, [.02 * np.sin(a), 1.68, -.03 + .03 * np.cos(a)]))
        alg(b.fl.surf(o, d, .03), rng.uniform(.14, .30), .028, A_([np.sin(a), .1, np.cos(a)]), i, "3c4427")
    # Filet de pêche en travers des épaules, haillons de voile à la ceinture.
    for x in (-1, 1):
        q = [b.fl.surf(sp.at(t)[0], sp.at(t)[1] * z + A_([x, 0, 0]), .03) + A_([.004 * x, 0, 0]) for t, z in ((.96, -.5), (.95, .3), (.84, 1.))]
        w.panel(q, .46, "dentelle", "4e4b3c", nu=8, nv=8, gather=1.2, fall=(x * .3, -1, 0), seed=x + 3, gap=.012, soft=.7)
        q = [b.fl.surf(A_([0, .985, .02]), (np.sin(a), 0, -np.cos(a)), .04) for a in np.linspace(x * .15, x * 2.6, 5)]
        w.panel(q, .36, "toile", "57523f", nu=9, nv=7, gather=1.35, fall=(x * .3, -1, 0), seed=x + 7, gap=.012, soft=.8, part=(0, 1) if x > 0 else (1, 0))
    cl, m2 = w.mesh()
    b.export(r, extra=[cl], mhmap=mp, tag=b.tag, scale=K)
    log("total", len(b.lf) + m2, "triangles")
    if "vue" in sys.argv:
        b.shot(vs, res=420, extra=[w.view])


def limbc_d(P, q):
    """Distance à une ligne brisée de trois points."""
    o = np.full(len(P), 9.)
    for a, e in ((q[0], q[1]), (q[1], q[2])):
        t = np.clip((P - a) @ (e - a) / ((e - a) @ (e - a)), 0, 1)
        o = np.minimum(o, np.linalg.norm(P - a - t[:, None] * (e - a), axis=1))
    return o


if __name__ == "__main__":
    vs = [((1.0, 1.5, 4.2), (0, .95, 0), 32), ((-4.2, 1.1, 0), (0, .95, 0), 32), ((-1.1, .9, -3.2), (0, 1.0, -.1), 36)]
    if "pose" in sys.argv:
        h, p = body()
        view.render([(h.pv, h.f, None)], OUT + "/grand_noye_pose", vs, res=480, samples=8)
        sys.exit()
    b = build()
    if "hi" in sys.argv:
        b.preview(views=vs, res=480)
        sys.exit()
    finish(b, vs)
