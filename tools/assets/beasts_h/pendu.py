"""Le Pendu : il rampe sur les bras, la nuque brisée, la tête à l'envers sous la poitrine, les jambes mortes à la traîne."""
from common import *
from cloth import Wardrobe


def body():
    h = mh.Human(gender=1, age=.72, muscle=.45, weight=.06, height=.55, scale=1.12, targets={
        "stomach/stomach-tone-incr": 1, "torso/torso-muscle-pectoral-decr": .8, "head/head-fat-decr": 1, "head/head-age-incr": .5,
        "expression/units/caucasian/mouth-open": .9, "expression/units/caucasian/eye-left-opened-up": 1, "expression/units/caucasian/eye-right-opened-up": 1})
    p = mh.Pose(h, root=(0, .52, .66), root_rot=(-80, 0, 0))
    for b, a, s in zip(["spine05", "spine04", "spine03", "spine02", "spine01"],
                       [(.03, .55, -1), (.05, .62, -1), (-.02, .48, -1), (-.05, .22, -1), (0, .0, -1)], [1.3, 1.35, 1.35, 1.2, 1.1]):
        p.a[b], p.s[b], p.t[b] = a, s, 1.12
    for b, a, t in zip(["neck01", "neck02", "neck03"], [(.02, -.55, -1), (.06, -1, -.45), (.05, -1, -.05)], (40, 50, 50)):
        p.a[b], p.s[b], p.t[b], p.w[b] = a, 1.75, .9, t
    p.a["head"], p.w["head"], p.t["head"], p.s["head"] = (-.10, -1, -.12), 40, 1.12, 1.12
    p.r["jaw"] = (0, 0, 0)
    for s, k in ((".R", 1), (".L", -1)):
        f = lambda q: [q[0] * k, q[1], q[2]]
        p.a["clavicle" + s] = f((.8, .42, -.25))
        p.limb(s, mh.ARM, [f((.62, 1.44, -.62)), f((.62, .13, -1.10))], (1.2, 1.2))
        p.a["wrist" + s], p.s["wrist" + s], p.t["wrist" + s] = f((.05, -.28, -.95)), 1.15, 1.15
        p.fingers(s, [f((-.8, -.2, -.5)), f((-.35, -.05, -1)), f((0, 0, -1)), f((.32, -.05, -1)), f((.7, -.1, -.75))],
                  curl=(-.05, .02, .55), stretch=1.35, thick=1.15, palm=f((.1, -.2, -1)))
    p.limb(".R", mh.LEG, [(.26, .16, 1.16), (.20, .10, 1.72)], (1.0, 1.0), (170, 0))
    p.limb(".L", mh.LEG, [(-.40, .20, 1.02), (-.86, .10, 1.30)], (1.0, 1.0), (150, 0))
    p.a["foot.R"], p.a["foot.L"] = (.16, -.12, 1), (-1, -.10, -.2)
    p.go()
    return h, p


def build():
    b = Build("pendu")
    h, p = body()
    b.h = h
    b.fl = fl = Flesh(h, 2)
    H, F = h.pH, b.F
    F.add(fl.solid(.001), 0)
    b.sp = sp = Spine(b, [H[k] for k in ("spine05", "spine04", "spine03", "spine02", "spine01", "neck01")])
    sp.knobs(F, .02, 1., .066)
    b.eye = eyes(b, .0135)
    for s, x, _ in SIDES:
        for j, r in (("lowerarm01", .05), ("wrist", .036), ("lowerleg01", .058), ("foot", .040)):
            F.add(Ball(H[j + s], r), .045)
        F.add(Ball(H["lowerarm01" + s] + A_([.01 * x, .035, .02]), .026), .04)
        # Omoplates saillantes.
        c, n = sp.at(.78)
        F.add(Ball(fl.surf(c + A_([.10 * x, 0, .02]), (0, 1, 0), .03) - A_([0, .012, 0]), (.052, .024, .085), mh.axis((0, 20 * x, -18 * x))), .035)
    # Vertèbres du cou déboîtées qui tendent la peau.
    F.add(Ball(H["neck02"] + A_([.045, .035, -.02]), .040), .04)
    F.add(Ball(H["neck02"] + A_([.01, .045, -.045]), .034), .03)
    # Gueule vidée.
    F.cut(Tube([on(h, "head", (0, 1.545 * h.scale, -.085 * h.scale)), on(h, "head", (0, 1.532 * h.scale, -.165 * h.scale))], [.024, .020]), .008)
    b.mesh(.005)
    tors = b.grp("spine*", "clavicle*", "shoulder*", "breast*")
    sp.ribs(tors, .30, .92, .018, .066, belly=.045)
    sinews(b)
    log("relief")
    veins(b, limb_veins(b) + [(sp.at(.5)[0] + A_([.1 * x, .05, 0]), (0, 0, -1), .4, 7, .1) for x in (-1, 1)] + [(H["head"], (0, -1, 0), .3, 8, .09)])
    b.push(fbm(b.V, .12, 3, 1) * .005 + ridge(b.V, .05, 2, 5) * .0016)
    # Pantalon de bure, chemise ouverte sur les côtes.
    V = b.V
    tt = np.full(len(V), .0)
    for s, _, _ in SIDES:
        a = limbc(V, H["lowerleg01" + s], H["foot" + s])[0]
        tt = np.where(b.grp("lowerleg01" + s, "lowerleg02" + s) > .5, a.clip(0), np.where(b.grp("foot" + s, "toe*") > .5, 2., tt))
    leg = np.maximum(b.grp("upperleg*", "pelvis*", "root", "lowerleg*"), b.grp("spine05"))
    b.tr = wrap(b, leg, tt - .52, 0, .70)
    t, lat, dv = sp.coord(V)
    sh = b.grp("spine01", "spine02", "clavicle*", "shoulder*", "upperarm01.R", "upperarm02.R")
    b.tr = np.maximum(b.tr, wrap(b, sh, .60 - t + .25 * noise(V, .18, 33), 20, .60))
    return b


def finish(b, vs):
    V, H = b.V, b.h.pH
    vein = mask_lines(b, b.vl)
    wound = ss(.63, .73, fbm(V, .15, 4, 31) * .5 + .5) * (1 - b.tr) * b.grp("spine*", "upperarm*", "lowerarm*")
    # Sillon de la corde et bouche : chair noire.
    nk = np.linalg.norm(V - H["neck02"], axis=1)
    m = on(b.h, "head", A_([0, 1.538, -.12]) * b.h.scale)
    mouth = ss(.036, .024, np.linalg.norm((V - m), axis=1)) * ss(-.6, -.2, -b.curv(8))
    ins = np.maximum.reduce([wound, .75 * ss(.10, .055, nk + .02 * noise(V, .03, 2)), mouth])
    b.push(-wound * .006, 1)
    ey = np.max([ss(.0165, .0150, np.linalg.norm(V - e, axis=1)) for e in b.eye], 0)
    b.tag = {}
    human_teeth(b, b.tag, n=11)
    claws(b, .030, .008)
    A = np.stack([vein, b.tr, b.curv(14), ins, np.zeros(len(V)), ey], 1)
    head = b.grp("head", "jaw", "oris*", "eye*", "levator*", "orbi*", "oculi*", "risor*", "tempor*", "special*")
    keep = np.clip(.2 + .8 * head + .5 * b.grp("wrist*", "metacarpal*", "finger*", "toe*"), 0, 1)
    hc = H["head"] + A_([0, -.1, 0])
    b.low(11000, keep, dens=lambda v: 1 + .9 * (np.linalg.norm(v - hc, axis=1) < .24))
    joints = [(H[k + s], r) for s in (".R", ".L") for k, r in (("lowerarm01", .15), ("wrist", .13), ("foot", .12))] + [(H["neck02"], .16)]

    def post(P, N, A, c, ro, gl, ao):
        e = A[:, 5]
        d = np.min([np.linalg.norm(P - q, axis=1) for q in b.eye], 0)
        c = lerp(c, lerp(np.tile(rgb("b9b8a4"), (len(P), 1)), rgb("6d1d18"), .5 * ss(.3, .8, ridge(P, .006, 2, 3))), e)
        # Regard blanc, prunelle voilée.
        for q in b.eye:
            f = b.h.pR["head"] @ A_([0, 0, -1])
            k = ((P - q) @ f) / .0151
            c = lerp(c, rgb("6f7f86"), e * ss(.80, .86, k))
            c = lerp(c, rgb("14181a"), e * ss(.955, .97, k))
        hd = np.linalg.norm(P - hc, axis=1)
        c = lerp(c, c * [.72, .60, .70], .8 * ss(.26, .12, hd) * (1 - e))         # sang tombé dans la tête
        ring = (1 - e) * ss(.040, .020, d)
        c = lerp(c, rgb("231318"), ring * .8)
        return c, lerp(ro, .12, e), .55 * e, ao
    det, col = flesh_paint(b, base="7d837e", joints=joints, dirt=.42, cloth="4b4438", mould="25211b", post=post)
    b.bake(A, col, det, S.Occ(b.F))
    r, mp = human_rig(b, [("bassin", "root", .13), ("ventre", "spine04", .11), ("torse", "spine03", .12), ("epaules", "spine01", .12), ("cou", "neck01", .07), ("cou2", "neck03", .06)])
    for i in range(5):
        r.add("corde%d" % (i + 1), (.05 * (i % 2), .62 - .14 * i if i < 4 else .04, .80 + .36 * i), "corde%d" % i if i else "bassin", r=.0001)
    r.finish()
    w = Wardrobe(b.V, b.N, r)
    # Nœud coulant : trois tours, puis la corde coupée qui file sur le dos et traîne.
    nkc, ax = H["neck02"] * .6 + H["neck01"] * .4, H["neck02"] - H["neck01"]
    a_, u, v_ = frame(H["neck01"], H["neck02"], (0, 0, 1))
    lp = []
    for i in range(37):
        a = i / 12 * 2 * np.pi
        lp.append(nkc + (u * np.cos(a) + v_ * np.sin(a)) * .078 + a_ * (.026 * i / 12 - .03))
    lp = [q for q in lp]
    w.rope(lp, .014, sides=5, n=30, soft=0)
    back = [lp[-1]] + [b.fl.surf(b.sp.at(t)[0] + A_([.05 * np.sin(t * 9), 0, 0]), (0, 1, 0), .03) + A_([0, .022, 0]) for t in (.92, .7, .45, .2, .03)]
    tail = [(.03, .50, .86), (.06, .26, 1.12), (.0, .05, 1.45), (-.10, .025, 1.85), (.04, .025, 2.2), (-.02, .025, 2.45)]
    w.rope(back, .016, n=14, soft=0)
    i0 = len(w.p)
    w.rope([back[-1]] + tail, .017, n=16, soft=.0)
    # Chemise et ceinture en loques, cheveux trempés.
    sp = b.sp
    for x in (-1, 1):
        q = [fl_pt(b, sp, t, x) for t in (.90, .72, .52)]
        w.panel(q, .52, tint="6d675a", nu=8, nv=7, gather=1.2, fall=(x * .6, -1, .15), seed=x + 3, part=(.05, .95))
        q = [b.fl.surf(H["upperleg01" + (".R" if x > 0 else ".L")] + A_([.02 * x, 0, z]), (x, .35, 0), .04) for z in (-.10, .06, .22)]
        w.panel(q, .34, tint="4c4539", nu=6, nv=5, gather=1.3, fall=(x * .5, -1, .5), seed=x + 9, part=(.5, 1))
    R = b.h.pR["head"]
    rng = np.random.default_rng(2)
    for i in range(13):
        a = np.radians(-150 + 300 * i / 12)
        o = on(b.h, "head", A_([.055 * np.sin(a), 1.70, -.03 + .06 * np.cos(a)]) * b.h.scale)
        q = b.fl.surf(o, R @ A_([np.sin(a), .35, np.cos(a)]), .03)
        w.ribbon([q, q + A_([.02 * np.sin(a), -.10, .02 * np.cos(a)]), q + A_([.05 * np.sin(a) + rng.normal() * .03, -.20 - .1 * rng.random(), .05 * np.cos(a)])],
                 [.045, .055, .03], tint="5a4a3c", n=4, part=(i % 5 * .2, i % 5 * .2 + .2), face=R @ A_([np.sin(a), 0, np.cos(a)]), seed=i, stick=False)
    names = r.names

    def fix(an):
        f = np.full(len(an), -1)
        n0 = sum(len(p[0]) for p in w.p[:i0])
        m = np.arange(n0, n0 + len(w.p[i0][0]))
        zz = an[m, 2]
        f[m] = [names.index("corde%d" % int(np.clip(1 + (z - .80) / .36, 1, 5))) if z > .84 else names.index("bassin") for z in zz]
        return f
    cl, n = w.mesh(fix=fix)
    b.export(r, extra=[cl], mhmap=mp, tag=b.tag)
    log("total", len(b.lf) + n, "triangles")
    if "vue" in sys.argv:
        b.shot(vs, res=420, extra=[w.view])


def fl_pt(b, sp, t, x):
    c, n = sp.at(t)
    return b.fl.surf(c, n + A_([.9 * x, 0, 0]), .03)


if __name__ == "__main__":
    vs = [((1.1, 1.9, 4.6), (0, .7, .2), 32), ((-4.6, 1.3, 0), (0, .7, .2), 34), ((-.8, .8, -2.6), (0, .7, -.9), 32)]
    if "pose" in sys.argv:
        h, p = body()
        view.render([(h.pv, h.f, None)], OUT + "/pendu_pose", vs, res=480, samples=8)
        sys.exit()
    b = build()
    if "hi" in sys.argv:
        b.preview(views=vs, res=420)
        sys.exit()
    finish(b, vs)
