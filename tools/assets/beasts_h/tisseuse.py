"""La Tisseuse : un buste de femme décharnée cousu sur quatre pattes d'araignée, un abdomen énorme et veiné."""
from common import *
from cloth import Wardrobe
AB = A_([0, 1.60, .98])
KN = [A_([.95, 2.52, -.56]), A_([.98, 2.46, .60])]
FT = [A_([1.50, .0, -.98]), A_([1.52, .0, .98])]
HP = [A_([.20, 1.50, -.20]), A_([.22, 1.50, .16])]
HEAD = ("head", "jaw", "oris*", "eye*", "levator*", "orbi*", "oculi*", "risor*", "tempor*", "special*", "tongue*")


def body():
    h = mh.Human(gender=0, age=.68, muscle=.40, weight=.03, height=.5, scale=1.30, targets={
        "stomach/stomach-tone-incr": 1, "head/head-fat-decr": 1,
        "expression/units/caucasian/mouth-open": 1., "expression/units/caucasian/eye-left-opened-up": .6, "expression/units/caucasian/eye-right-opened-up": .6})
    p = mh.Pose(h, root=(0, 1.58, -.10), root_rot=(-22, 0, 0))
    for b, a, s in zip(["spine05", "spine04", "spine03", "spine02", "spine01"],
                       [(0, 1, -.45), (.02, 1, -.42), (.01, 1, -.36), (0, 1, -.34), (0, 1, -.45)], [1.3, 1.4, 1.35, 1.15, 1.1]):
        p.a[b], p.s[b], p.t[b] = a, s, 1.02
    for b, a in zip(["neck01", "neck02", "neck03"], [(.02, 1, -.75), (.05, .9, -.9), (.05, .8, -1)]):
        p.a[b], p.s[b], p.t[b] = a, 1.45, .88
    p.a["head"], p.t["head"], p.s["head"] = (.10, 1, -.12), 1.12, 1.12
    p.r["jaw"] = (-16, 0, 0)
    for s, k in ((".R", 1), (".L", -1)):
        f = lambda q: [q[0] * k, q[1], q[2]]
        p.a["clavicle" + s] = f((.9, .1, -.15))
        p.limb(s, mh.ARM, [f((.58, 1.92, -.50)), f((.38, 1.46, -1.16))], (1.05, 1.1))
        p.a["wrist" + s], p.s["wrist" + s], p.t["wrist" + s] = f((-.05, -.75, -.65)), 1.2, 1.15
        p.fingers(s, [f((-.6, -.5, -.5)), f((-.25, -.8, -.6)), f((0, -.9, -.5)), f((.22, -.9, -.4)), f((.42, -.85, -.25))],
                  curl=(0, .1, .3), stretch=1.7, thick=1.1, palm=f((-.02, -.8, -.6)))
        p.limb(s, mh.LEG, [f((.16, 1.45, .25)), f((.16, 1.45, .55))], (1, 1))
    p.go()
    return h, p


def leg_pts(i, x):
    f = lambda q: q * [x, 1, 1]
    a, k, e = HP[i], KN[i], FT[i]
    z = np.sign(k[2])
    return [f(a), f(a * .5 + k * .5 + A_([.02, .10, .02 * z])), f(k), f(k * .62 + e * .38 + A_([.16, .10, .04 * z])), f(e + A_([-.02, .20, 0])), f(e + A_([.05, .015, .03 * z]))]


def build():
    b = Build("tisseuse")
    h, p = body()
    b.h = h
    b.fl = fl = Flesh(h, 2, drop=["upperleg*", "lowerleg*", "foot*", "toe*"])
    H, F = h.pH, b.F
    F.add(fl.solid(.001), 0)
    b.sp = sp = Spine(b, [H[k] for k in ("spine05", "spine04", "spine03", "spine02", "spine01", "neck01")], up=(0, .3, 1))
    sp.knobs(F, .02, 1., .066)
    b.eye = eyes(b, .0125, .010)
    # Thorax : le bassin se perd dans une masse où s'emboîtent les pattes.
    F.add(Ball((0, 1.50, .02), (.25, .19, .36)), .09)
    F.add(Tube([(0, 1.50, .20), (0, 1.52, .38), AB + A_([0, 0, -.45])], [.15, .085, .16]), .06)
    # Abdomen : outre veinée, plus lourde vers le bas.
    F.add(Ball(AB, (.54, .50, .72)), .08)
    F.add(Ball(AB + A_([0, -.14, .10]), (.50, .44, .60)), .12)
    F.add(Tube([AB + A_([0, -.10, .60]), AB + A_([0, -.16, .84])], [.16, .05]), .10)
    # Pontes et proies enkystées : bosses, et deux visages qui affleurent.
    rng = np.random.default_rng(3)
    for i in range(16):
        a, u = rng.uniform(-.4, 3.5), rng.uniform(-.55, .75)
        d = A_([np.cos(a), np.sin(a), 0]) * np.sqrt(1 - u * u)
        F.add(Ball(AB + (d + A_([0, 0, u])) * A_([.53, .50, .74]), rng.uniform(.07, .15)), .05)
    b.fc = []
    for d, k, tw in (((.80, .28, -.05), 1.25, 20), ((-.75, .42, .30), 1.35, -35), ((.10, .75, .62), 1.2, 160)):
        d = A_(d, float) / np.linalg.norm(d)
        ts = np.arange(.2, 1.3, .004)
        q = AB + d * ts[np.nonzero(b.F(AB + d * ts[:, None]) < 0)[0][-1]]
        n = A_([b.F((q + .02 * v)[None])[0] - b.F((q - .02 * v)[None])[0] for v in np.eye(3)])
        n /= np.linalg.norm(n)
        b.fc.append((q, n, k, mask(b.F, q, n, k, tw, 1, .7, 1., sink=.012, blend=.055, grow=.006)))
    b.legs = []
    for x in (1, -1):
        for i in range(2):
            q = leg_pts(i, x)
            b.legs.append((x, i, q))
            F.add(Tube(q, [.085, .056, .046, .036, .022, .010]), .05)
            F.add(Tube(q[:3], [.085, .074, .042]), .05)                                      # cuisse renflée
            F.add(Ball(q[2] + A_([.005 * x, .03, 0]), (.056, .066, .058)), .035)             # genou
            F.add(Ball(q[3], .046), .035)
            F.add(Ball(q[4], (.032, .036, .032)), .02)
            F.add(Ball(q[0] + (q[1] - q[0]) * .12, (.12, .12, .12)), .05)
    for s, x, _ in SIDES:
        F.add(Ball(H["lowerarm01" + s] + A_([.01 * x, 0, .02]), .040), .045)
        F.add(Ball(H["wrist" + s], .032), .04)
    F.cut(Tube([on(h, "head", hp(h, (0, 1.548, -.085))), on(h, "head", hp(h, (0, 1.525, -.17)))], [.026, .026]), .008)
    b.mesh(.0068)
    V = b.V
    tors = b.grp("spine*", "clavicle*", "shoulder*", "breast*") * ss(1.62, 1.75, V[:, 1])
    sp.ribs(tors, .25, .92, .016, .062, belly=.03, b0=.12)
    sinews(b, 1., SEGS[:2])
    log("relief")
    # Pattes : segments, sillons, chitine cannelée.
    b.legm = np.zeros(len(V))
    b.joint = np.zeros(len(V))
    for x, i, q in b.legs:
        c, t = S.curve(q, .006)
        d, k = cKDTree(c).query(V, workers=S.WK)
        m = ss(.14, .08, d) * ss(.06, .16, t[k])
        b.legm = np.maximum(b.legm, m)
        for u in (.40, .63, .86):
            b.joint = np.maximum(b.joint, m * np.exp(-((t[k] - u - .035) / .006) ** 2))
        ph = np.arctan2((V - c[k])[:, 1], (V - c[k])[:, 0] + (V - c[k])[:, 2])
        b.push(m * (np.abs(np.sin(ph * 3 + 9 * t[k] + noise(V, .2, 3))) ** .6 - .6) * .010 + m * ridge(V * [1, .35, 1], .05, 3, 21) * .006)
    b.push(-b.joint * .012, 1)
    ab = b.ab = ss(1.35, 1.05, np.linalg.norm((V - AB) / A_([.56, .60, .74]), axis=1)) * (V[:, 2] > .35)
    # Peau de l'abdomen : plis annulaires, plaques affaissées.
    fz = np.max([ss(.20 * k, .12 * k, np.linalg.norm(V - q, axis=1)) for q, n, k, _ in b.fc], 0)
    b.push(ab * (1 - fz) * ((np.abs(np.sin(V[:, 2] * 17 + 4.5 * noise(V, .3, 2) + 2 * noise(V, .1, 3))) ** .5 - .8) * .012 + fbm(V, .2, 3, 8) * .03), 1)
    vs = [(AB + A_([.3 * np.cos(a), .3 * np.sin(a), -.45]), (.5 * np.cos(a), .5 * np.sin(a), 1.), 1.2, 3, .07) for a in np.linspace(0, 6.28, 12)[:-1]]
    veins(b, vs + limb_veins(b, (3, 4, 0, 0))[:14] + [(H["head"], (0, -1, .1), .3, 8, .08)], r=.0085, push=.006)
    b.push(fbm(V, .2, 3, 1) * (.004 + .012 * ab) + ridge(V, .05, 2, 5) * .0018)
    V = b.V
    # Bandages de soie et de toile autour du buste ; rien n'est nu.
    t, lat, dv = sp.coord(V)
    bod = b.grp("spine*", "root", "pelvis*", "breast*", "clavicle*", "shoulder*") * (V[:, 2] < .30)
    b.tr = wrap(b, bod, t - .88, 0, 2., (.011, .004))
    band = np.abs(np.sin((V[:, 1] * 24 + V[:, 0] * 7 * np.sign(np.sin(V[:, 1] * 9)) + noise(V, .2, 9)))) ** .5
    b.push(b.tr * (band - .7) * .010, 1)
    a = limbc(V, H["lowerarm01.R"], H["wrist.R"])[0]
    b.tr = np.maximum(b.tr, wrap(b, b.grp("lowerarm*.R", "upperarm02.R"), np.where(b.grp("upperarm02.R") > .5, -1, a - .7), 13, .66, (.006, .004)))
    return b


def finish(b, vs):
    V, H, h = b.V, b.h.pH, b.h
    vein = mask_lines(b, b.vl)
    # Couture : bourrelet de chair recousue à la taille, là où le buste entre dans la bête.
    seam = np.exp(-((V[:, 1] - 1.70 - .03 * np.sin(np.arctan2(V[:, 2] + .08, V[:, 0]) * 3) + .1 * (V[:, 2] + .08)) / .022) ** 2) * (np.hypot(V[:, 0], V[:, 2] + .05) < .32)
    b.push(seam * .010, 2)
    V = b.V
    wound = sores(b, (1 - b.tr)) * (1 - b.legm) * (.35 + .65 * (V[:, 2] < .3))
    m = on(h, "head", hp(h, [0, 1.532, -.13]))
    mouth = ss(.052, .036, np.linalg.norm((V - m), axis=1)) * ss(-.5, -.1, -b.curv(8))
    ins = np.maximum.reduce([wound, .8 * seam * (1 - .5 * b.tr), mouth])
    tr = b.tr * (1 - ss(.3, .6, seam))
    ey = np.max([ss(.0152, .0138, np.linalg.norm(V - e, axis=1)) for e in b.eye], 0)
    b.tag = {}
    human_teeth(b, b.tag, n=12, L=.015, sharp=.2)
    # Mains : griffes ; pattes : crochets et soies raides.
    for s, _, _ in SIDES:
        for i in range(5):
            q, e = H["finger%d-3%s" % (i + 1, s)], h.pT["finger%d-3%s" % (i + 1, s)]
            d = (e - q) / np.linalg.norm(e - q)
            b.spikes.append(B.spike(e - d * .012, e + d * .06, .008, n=5, rings=3) + ("griffe",))
    rng = np.random.default_rng(8)
    for x, i, q in b.legs:
        c, t = S.curve(q, .01)
        z = np.sign(KN[i][2])
        for dz in (-1, 1):
            b.spikes.append(B.spike(q[4] + A_([.01 * x, -.14, .012 * dz]), A_([q[5][0] + .07 * x, .006, q[5][2] + .05 * dz]), .013, A_([0, .02, 0]), n=5, rings=3) + ("griffe",))
        for j in range(11):
            u = rng.uniform(.14, .82)
            k = int(u * (len(c) - 1))
            tg = c[min(k + 1, len(c) - 1)] - c[max(k - 1, 0)]
            tg /= np.linalg.norm(tg)
            o = np.cross(tg, rng.normal(size=3))
            o /= np.linalg.norm(o)
            rr = np.interp(t[k], np.linspace(0, 1, 6), [.08, .060, .046, .036, .022, .010]) * .8
            nm = "%s%s" % ("AB"[i], "D" if x > 0 else "G")
            b.tag[len(b.spikes)] = ("hanche" if t[k] < .40 else "tige" if t[k] < .84 else "crochet") + nm
            b.spikes.append(B.spike(c[k] + o * rr, c[k] + o * (rr + rng.uniform(.06, .13)) + tg * .06, .0065, n=3, rings=2, tip=.05) + ("epine",))
    A = np.stack([vein, tr, b.curv(16), ins, np.zeros(len(V)), ey, b.legm, b.ab, seam], 1)
    head = b.grp(*HEAD)
    hc = on(h, "head", hp(h, [0, 1.58, -.05]))
    keep = np.clip(.15 + .85 * head + .4 * b.grp("wrist*", "metacarpal*", "finger*") + .25 * b.legm, 0, 1)
    b.low(9000, keep, cap=(head, .27), dens=lambda v: 1 + 1.1 * (np.linalg.norm(v - hc, axis=1) < .22) - .25 * (v[:, 2] > .4))
    joints = [(H[k + s], r) for s in (".R", ".L") for k, r in (("lowerarm01", .12), ("wrist", .11))]

    def post(P, N, A, c, ro, gl, ao):
        e, lg, ab, sm = A[:, 5:9].T
        for q, n, k, R in b.fc:
            w = ss(.155 * k, .08 * k, np.linalg.norm(P - q, axis=1))
            c = lerp(c, lerp(rgb('2a1a1e') * np.ones((len(P), 1)), rgb('a39a8a') * np.ones((len(P), 1)), ss(-.7, .7, A[:, 2])), w * .9)
            ab = ab * (1 - w)
        # Des bras de femme à la chitine : la peau se tanne, noircit et luit.
        ch = lerp(np.tile(rgb("4d3a33"), (len(P), 1)), rgb("191314"), ss(-.3, .5, fbm(P * [1, .4, 1], .12, 4, 51)))
        ch = lerp(ch, rgb("7c5d4c"), ss(.2, 1.2, A[:, 2]) * .55)
        k = lg * ss(-.25, .35, fbm(P, .22, 3, 52) + 1.2 * lg - .7)
        c = lerp(c, ch, k)
        ro = lerp(ro, .36 + .12 * noise(P, .02, 53), k)
        # Abdomen : peau translucide, violacée, tachée de plaques sombres symétriques.
        sy = P * [0, 1, 1] + np.abs(P[:, :1]) * [1, 0, 0]
        c = lerp(c, lerp(np.tile(rgb("6b645d"), (len(P), 1)), rgb("3b2e33"), ss(-.4, .5, fbm(P, .30, 4, 54))), ab * .88)
        c = lerp(c, rgb("1d1417"), ab * .62 * ss(.02, .50, fbm(sy, .24, 3, 55) + .25 * ss(1.6, 2.1, P[:, 1])))
        c = lerp(c, rgb("2f3553"), ab * .7 * ss(.3, .9, A[:, 0]))
        ro = lerp(ro, .34, ab * .8)
        c = lerp(c, rgb("a9a493"), e)
        c = lerp(c, rgb("100c0c"), e * ss(.93, .95, np.max([((P - q) @ (h.pR["head"] @ A_([0, 0, -1]))) / .0138 for q in b.eye], 0)))
        # Fil noir de la suture.
        an = np.arctan2(P[:, 2] + .08, P[:, 0])
        c = lerp(c, rgb("0d0a0a"), ss(.3, .5, sm) * ss(.80, .93, np.abs(np.cos(an * 26 + P[:, 1] * 40))))
        return c, lerp(ro, .15, e), .45 * e, ao
    det, col = flesh_paint(b, base="857f75", kind="f", joints=joints, dirt=.25, cloth="8f8873", mould="4d3f2e", post=post)
    b.bake(A, col, det, S.Occ(b.F))
    r, mp = human_rig(b, [("bassin", "root", .20), ("ventre", "spine04", .10), ("torse", "spine03", .12), ("epaules", "spine01", .11), ("cou", "neck01", .06), ("cou2", "neck03", .05)], legs=False)
    r.add("abdomen", (0, 1.52, .36), "bassin", to=AB + A_([0, 0, .1]), r=.5)
    r.add("filiere", AB + A_([0, -.08, .45]), "abdomen", to=AB + A_([0, -.12, .8]), r=.25)
    for x, i, q in b.legs:
        n = "%s%s" % ("AB"[i], "D" if x > 0 else "G")
        r.add("hanche" + n, q[0], "bassin", to=q[2], r=.09)
        r.add("tige" + n, q[2], "hanche" + n, to=q[4], r=.075)
        r.add("crochet" + n, q[4], "tige" + n, to=q[5], r=.045)
    r.finish()
    mp = [m for m in mp if m[1] != "bassin"]
    w = Wardrobe(b.V, b.N, r)
    sp = b.sp
    # Haillons : tablier et pans de robe à la taille, châle déchiré, soie tendue vers l'abdomen.
    cen = A_([0, 1.72, -.10])

    def ring(y, a0, a1, m=5, o=0.):
        c0 = A_([0, y, sp.c[np.abs(sp.c[:, 1] - y).argmin(), 2]])
        return [b.fl.surf(c0, (np.sin(a), 0, -np.cos(a)), .03) + A_([np.sin(a), 0, -np.cos(a)]) * o for a in np.linspace(a0, a1, m)]
    for k, (a0, a1, L, pt) in enumerate(((-1.0, 1.0, .74, (0, 1)), (.9, 2.5, .60, (.1, .7)), (-2.5, -.9, .66, (.3, 1)))):
        am = (a0 + a1) / 2
        w.panel(ring(1.86, a0, a1), L, "toile", ["6e6452", "655b4b", "6a604e"][k], nu=9, nv=8, gather=1.55, fall=(np.sin(am) * .5, -1, -np.cos(am) * .5), seed=k + 1, soft=.8, part=pt, gap=.018)
    for x in (-1, 1):
        q = [b.fl.surf(sp.at(t)[0], A_([.75 * x, .25, z]), .03) for t, z in ((.93, -.8), (.96, .1), (.88, .9))]
        w.panel(q, .46, "toile", "5b5244", nu=7, nv=6, gather=1.25, fall=(x * .5, -1, .1), seed=8 + x, soft=.8, part=(.1, .8), gap=.014)
    for k in range(6):
        a = -1.2 + 2.4 * k / 5
        p0 = b.fl.surf(sp.at(.40 + .08 * (k % 3))[0], (np.sin(a), .1, np.cos(a)), .03)
        p1 = surf_ab(b, (np.sin(a) * .8, .75, -.35 + .25 * (k % 2)))
        w.ribbon([p0, (p0 + p1) / 2 + A_([0, -.05, 0]), p1], [.05, .035, .07], "soie", "a8a498", n=5, part=(0, 1), face=(0, 1, .2), stick=False, seed=k, soft=.15)
    # Chevelure trempée : elle tombe devant le visage et dans le dos.
    R = h.pR["head"]
    rng = np.random.default_rng(2)
    for i in range(30):
        a = np.radians(-172 + 344 * i / 29)                           # 0 = devant
        fr = np.cos(a)
        o = on(h, "head", hp(h, [.028 * np.sin(a), 1.715, -.035 - .030 * fr]))
        q = b.fl.surf(o, R @ A_([np.sin(a), .85, -fr]), .03)
        if abs(a) < .55 and i % 2:
            continue                                                    # la gueule doit se voir entre les mèches
        L = rng.uniform(.50, .80) if fr < .3 else rng.uniform(.30, .58)
        nar = .55 if abs(a) < .6 else 1.
        out = A_([np.sin(a), 0, -fr])
        side = A_([np.cos(a), 0, np.sin(a)]) * rng.normal() * .03
        w.ribbon([q + A_([0, .006, 0]), q + out * .062 + A_([0, -.08, 0]), q + out * .078 + side + A_([0, -L * .5, 0]), q + out * .055 + side * 2 + A_([0, -L, 0])],
                 A_([.026, .036, .034, .018]) * nar, tint=["4a392e", "5c4838", "3d3028"][i % 3], n=6, part=(i % 5 * .2, i % 5 * .2 + .2), face=out, seed=i, soft=.8, gap=.010, stick=True)
    nm = r.names
    nh = 11
    off = np.cumsum([0] + [len(p[0]) for p in w.p])

    def fix(an):
        f = np.full(len(an), -1)
        f[off[nh]:] = nm.index("tete")
        return f
    cl, m = w.mesh(fix=fix)
    b.export(r, extra=[cl], mhmap=mp, tag=b.tag)
    log("total", len(b.lf) + m, "triangles")
    if "vue" in sys.argv:
        b.shot(vs, res=420, extra=[w.view])


def surf_ab(b, d):
    d = A_(d, float) / np.linalg.norm(d)
    q = b.V - AB
    t = q @ d
    e = np.linalg.norm(q - t[:, None] * d, axis=1) / np.maximum(t, .1)
    k = np.where(t > 0, e, 9).argmin()
    return b.V[k] + b.N[k] * .01


if __name__ == "__main__":
    vs = [((1.6, 2.6, 6.2), (0, 1.5, .1), 32), ((-6.2, 1.9, 0), (0, 1.5, .1), 34), ((-1.6, 2.0, -4.4), (0, 1.6, -.2), 36)]
    if "pose" in sys.argv:
        h, p = body()
        view.render([(h.pv, h.f, None)], OUT + "/tisseuse_pose", vs, res=480, samples=8)
        sys.exit()
    b = build()
    if "hi" in sys.argv:
        b.preview(views=vs, res=480)
        sys.exit()
    finish(b, vs)
