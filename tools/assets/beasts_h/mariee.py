"""La Mariée : renversée sur quatre membres, le ventre au ciel, la tête à l'envers, le sourire fendu jusqu'aux oreilles."""
from common import *
from cloth import Wardrobe
HEAD = ("head", "jaw", "oris*", "eye*", "levator*", "orbi*", "oculi*", "risor*", "tempor*", "special*")


def body():
    h = mh.Human(gender=0, age=.62, muscle=.42, weight=.05, height=.55, scale=1.14, targets={
        "stomach/stomach-tone-incr": 1, "head/head-fat-decr": 1,
        "expression/units/caucasian/mouth-open": .35, "expression/units/caucasian/eye-left-opened-up": 1, "expression/units/caucasian/eye-right-opened-up": 1})
    p = mh.Pose(h, root=(0, .98, .42), root_rot=(-70, 180, 0))
    for b, a, s in zip(["spine05", "spine04", "spine03", "spine02", "spine01"],
                       [(0, .50, -1), (0, .30, -1), (.03, .02, -1), (.02, -.30, -1), (0, -.55, -1)], [1.3, 1.35, 1.35, 1.2, 1.1]):
        p.a[b], p.s[b], p.t[b] = a, s, 1.12
    for b, a in zip(["neck01", "neck02", "neck03"], [(.02, -.75, -.8), (.04, -.9, -.45), (.05, -1, -.2)]):
        p.a[b], p.s[b], p.t[b] = a, 1.45, .92
    p.a["head"], p.w["head"], p.t["head"], p.s["head"] = (-.16, -1, .10), 0, 1.15, 1.15
    for s in (".R", ".L"):
        p.go()
        k = np.sign(h.pH["upperarm01" + s][0])
        f = lambda q: [q[0] * k, q[1], q[2]]
        p.limb(s, mh.ARM, [f((.60, 1.52, -.62)), f((.60, .14, -1.02))], (1.25, 1.2))
        p.a["wrist" + s], p.s["wrist" + s], p.t["wrist" + s] = f((.12, -.30, -.95)), 1.2, 1.15
        p.fingers(s, [f((-.8, -.2, -.5)), f((-.34, -.05, -1)), f((0, 0, -1)), f((.32, -.05, -1)), f((.68, -.1, -.75))],
                  curl=(-.10, .06, .6), stretch=1.55, thick=1.1, palm=f((.1, -.2, -1)))
        p.limb(s, mh.LEG, [f((.52, 1.56, .72)), f((.46, .16, 1.08))], (1.1, 1.15))
        p.a["foot" + s], p.s["foot" + s] = f((.15, -.40, 1)), 1.1
    p.go()
    return h, p


def build():
    b = Build("mariee")
    h, p = body()
    b.h = h
    b.fl = fl = Flesh(h, 2)
    H, F = h.pH, b.F
    # Poitrine effacée : le buste est un corset de côtes et de satin.
    F.add(fl.solid(.001), 0)
    b.sp = sp = Spine(b, [H[k] for k in ("spine05", "spine04", "spine03", "spine02", "spine01", "neck01")])
    b.eye = eyes(b, .0135)
    for s, x, _ in SIDES:
        for j, r in (("lowerarm01", .046), ("wrist", .034), ("lowerleg01", .060), ("foot", .042)):
            F.add(Ball(H[j + s], r), .045)
        F.add(Ball(H["lowerarm01" + s] + A_([0, .035, 0]), .026), .04)
    F.add(Tube([H["spine04"] + A_([0, .02, 0]), H["spine03"] + A_([0, .035, 0]), H["spine02"] + A_([0, .035, 0])], [.10, .125, .10], flat=((0, 1, 0), .62)), .05)
    # Sourire : entaille qui court d'une oreille à l'autre.
    k = h.scale
    b.smile = [on(h, "head", hp(h, q)) for q in ((-.066, 1.572, -.058), (-.052, 1.552, -.098), (-.026, 1.534, -.134), (0, 1.531, -.146), (.026, 1.534, -.134), (.052, 1.552, -.098), (.066, 1.572, -.058))]
    F.cut(Tube(b.smile, [.007, .012, .017, .019, .017, .012, .007]), .006)
    F.cut(Tube([on(h, "head", hp(h, [0, 1.536, -.07])), on(h, "head", hp(h, [0, 1.532, -.13]))], [.026, .022]), .01)
    b.mesh(.005)
    tors = b.grp("spine*", "clavicle*", "shoulder*", "breast*")
    b.handup = (0, 1, 0)
    sp.ribs(tors, .30, .92, .015, .062, belly=.03)
    sinews(b)
    log("relief")
    veins(b, limb_veins(b) + [(H["head"], (0, -1, 0), .3, 9, .09), (sp.at(.9)[0], (0, -.3, -1), .3, 6, .08)])
    b.push(fbm(b.V, .12, 3, 1) * .004 + ridge(b.V, .05, 2, 5) * .0014)
    V = b.V
    t, lat, dv = sp.coord(V)
    # Corsage : du bassin aux aisselles, manches arrachées, bas en lambeaux.
    bod = b.grp("spine*", "root", "pelvis*", "breast*", "clavicle*", "shoulder*", "upperleg01*")
    b.tr = wrap(b, bod, t - .93, 0, 2., (.012, .007))
    # Corset baleiné : bourrelets verticaux, taille étranglée, laçage au milieu du ventre.
    tors = ss(.04, .10, t) * ss(.90, .84, t) * b.tr * b.grp("spine*", "root", "pelvis*", "breast*", "clavicle*", "shoulder*")
    an = np.arctan2(V[:, 0] - 0, dv)
    b.bone = tors * np.abs(np.cos(an * 7)) ** 6
    b.lace = tors * ss(.16, .10, np.abs(an)) * ss(.25, .6, np.abs(np.cos(t * 62 + np.sign(an) * an * 9)))
    b.push(b.bone * .0075 + b.lace * .006 - tors * .016 * np.exp(-((t - .34) / .16) ** 2), 1)
    b.cors = tors
    for s, c in ((".R", .55), (".L", .15)):
        a = limbc(V, H["upperarm01" + s], H["lowerarm01" + s])[0]
        b.tr = np.maximum(b.tr, wrap(b, b.grp("upperarm*" if s == ".R" else "upperarm01.L", "clavicle" + s, "shoulder01" + s), a - c, 11, .74, (.008, .008)))
        a = limbc(V, H["lowerleg01" + s], H["foot" + s])[0]
        a = np.where(b.grp("upperleg*") > .5, -1, a)
        b.tr = np.maximum(b.tr, wrap(b, b.grp("upperleg01" + s, "upperleg02" + s, "lowerleg01" + s, "lowerleg02" + s), a - (.75 if s == ".L" else .25), 17, .62, (.004, .003)))
    return b


def finish(b, vs):
    V, H, h = b.V, b.h.pH, b.h
    vein = mask_lines(b, b.vl)
    limb = b.grp("upperarm*", "lowerarm*", "neck*")
    wound = sores(b, (1 - b.tr) * limb)
    d = cKDTree(S.curve(b.smile, .004)[0]).query(V, workers=S.WK)[0]
    mouth = ss(.026, .014, d + .004 * noise(V, .01, 2))
    ins = np.maximum(wound, mouth)
    b.push(-wound * .005, 1)
    ey = np.max([ss(.0170, .0154, np.linalg.norm(V - e, axis=1)) for e in b.eye], 0)
    # Dents tout le long de l'entaille : trop nombreuses, longues, irrégulières.
    b.tag = {}
    rng = np.random.default_rng(5)
    c, t = S.curve(b.smile, .002)
    up = h.pR["head"] @ A_([0, 1., 0])
    ctr = on(h, "head", hp(h, [0, 1.55, -.04]))
    for sg, own in ((1, "tete"), (-1, "machoire")):
        for i in range(24):
            u = (i + .5) / 24
            q = c[int(u * (len(c) - 1))]
            r = float(S.radii([.008, .013, .018, .020, .018, .013, .008], A_([u]))[0]) if False else np.interp(u, np.linspace(0, 1, 7), [.008, .013, .018, .020, .018, .013, .008])
            inn = (ctr - q) / np.linalg.norm(ctr - q)
            p = q + up * sg * (r + .003) + inn * .007
            e = q - up * sg * r * rng.uniform(.05, .55) + inn * rng.uniform(.0, .006) + rng.normal(size=3) * .001
            b.tag[len(b.spikes)] = own
            b.spikes.append(B.spike(p, e, rng.uniform(.0032, .0048), n=5, rings=2, tip=.3) + ("dent",))
    claws(b, .040, .0075)
    A = np.stack([vein, b.tr, b.curv(14), ins, np.zeros(len(V)), ey, b.cors, b.bone, b.lace], 1)
    head = b.grp(*HEAD)
    keep = np.clip(.2 + .8 * head + .5 * b.grp("wrist*", "metacarpal*", "finger*", "toe*"), 0, 1)
    hc = on(h, "head", hp(h, [0, 1.6, -.05]))
    b.low(9500, keep, cap=(head, .36), dens=lambda v: 1 + 1.0 * (np.linalg.norm(v - hc, axis=1) < .22))
    joints = [(H[k + s], r) for s in (".R", ".L") for k, r in (("lowerarm01", .14), ("wrist", .12), ("foot", .12), ("lowerleg01", .15))]

    def post(P, N, A, c, ro, gl, ao):
        e, cs, bn, lc = A[:, 5:9].T
        # Satin jauni du corset : sombre entre les baleines, coutures usées, lacet noir.
        c = lerp(c, c * [.58, .56, .56], cs * (1 - bn) * .8)
        c = lerp(c, rgb("4b1815"), cs * .75 * ss(.18, .5, fbm(P * [1, .6, 1], .16, 4, 81)))
        c = lerp(c, rgb("17120f"), ss(.25, .6, lc))
        ro = lerp(ro, .62, cs)
        d = np.min([np.linalg.norm(P - q, axis=1) for q in b.eye], 0)
        c = lerp(c, lerp(np.tile(rgb("c9c8b4"), (len(P), 1)), rgb("70211b"), .5 * ss(.3, .8, ridge(P, .006, 2, 3))), e)
        f = h.pR["head"] @ A_([0, 0, -1])
        for q in b.eye:
            k = ((P - q) @ f) / .0154
            c = lerp(c, rgb("8d9a9a"), e * ss(.84, .88, k))
            c = lerp(c, rgb("0c0d0e"), e * ss(.965, .98, k))
        # Fard noir qui a coulé vers le front, puisque la tête pend.
        up_ = (P - hc) @ up
        run = ss(.052, .018, d) + .8 * ss(.20, .55, fbm(P * [1, .10, 1], .010, 2, 8)) * ss(-.01, .03, up_) * ss(.10, .05, up_) * ss(.075, .03, np.abs((P - hc) @ (h.pR["head"] @ A_([1., 0, 0]))))
        hd = ss(.17, .11, np.linalg.norm(P - hc, axis=1))
        c = lerp(c, rgb("17100f"), np.clip(run, 0, 1) * .85 * (1 - e) * hd * (1 - A[:, 3]))
        return c, lerp(ro, .12, e), .55 * e, ao
    det, col = flesh_paint(b, base="8c8a7e", kind="f", joints=joints, dirt=.42, cloth="9b9484", mould="4a4230", post=post)
    b.bake(A, col, det, S.Occ(b.F))
    r, mp = human_rig(b, [("bassin", "root", .13), ("ventre", "spine04", .11), ("torse", "spine03", .12), ("epaules", "spine01", .12), ("cou", "neck01", .07), ("cou2", "neck03", .055)])
    # Traîne et voile : deux chaînes qui raclent le sol.
    hz = H["root"]
    for i in range(4):
        r.add("traine%d" % (i + 1), (0, [.80, .42, .10, .04][i], hz[2] + [.30, .52, .85, 1.25][i]), "traine%d" % i if i else "bassin", r=.0001)
    cr = on(h, "head", hp(h, [0, 1.73, -.0]))
    for i in range(3):
        r.add("voile%d" % (i + 1), (cr[0], max(cr[1] - .12 * i, .03), cr[2] + .06 + .30 * i), "voile%d" % i if i else "tete", r=.0001)
    r.finish()
    n = r.names
    w = Wardrobe(b.V, b.N, r)
    sp = b.sp
    mark = []

    def tagp(f0):
        mark.append((len(w.p) - 1, f0))
    # Jupe : la taille est un anneau autour du bassin ; le pan du dessus coule entre les cuisses jusqu'au sol.
    def ring(t_, a0, a1, m=5):
        c_, nn = sp.at(t_)
        return [b.fl.surf(c_, nn * np.cos(a) + A_([np.sin(a), 0, 0]), .035) for a in np.linspace(a0, a1, m)]
    X = w.panel(ring(.12, -1.25, 1.25), 1.55, "toile", "b3a98f", nu=14, nv=15, gather=1.7, fall=(0, .15, 1), seed=1, soft=.55, it=340)
    tagp("traine")
    for x in (-1, 1):
        w.panel(ring(.14, x * .9, x * 2.7), .80, "toile", "a59b82", nu=9, nv=8, gather=1.6, fall=(x * .3, -1, .5), seed=3 + x, part=(.0, .75) if x > 0 else (.25, 1), soft=.8)
        w.panel(ring(.17, x * .5, x * 2.4), .52, "dentelle", "c3baa2", nu=9, nv=6, gather=1.5, fall=(x * .6, -1, .4), seed=7 + x, part=(.0, .8), soft=.9, gap=.02)
    # Voile en loques, cousu à la couronne.
    R = h.pR["head"]
    rim = [b.fl.surf(on(h, "head", hp(h, [0, 1.68, -.02])), R @ A_([np.sin(a), .5, np.cos(a) * .9]), .03) for a in np.linspace(-1.9, 1.9, 7)]
    w.panel(rim, 1.25, "dentelle", "b9b09a", nu=12, nv=12, gather=1.9, fall=(0, -.5, 1), seed=11, soft=.7, it=300)
    tagp("voile")
    # Cheveux qui pendent, couronne de fleurs mortes.
    rng = np.random.default_rng(2)
    for i in range(22):
        a = np.radians(-165 + 330 * i / 21)
        o = on(h, "head", hp(h, [.050 * np.sin(a), 1.685, -.02 + .055 * np.cos(a)]))
        q = b.fl.surf(o, R @ A_([np.sin(a), .30, np.cos(a)]), .03)
        L = rng.uniform(.22, .36)
        w.ribbon([q, q + A_([.02 * np.sin(a), -.10, .03 * np.cos(a)]), q + A_([.05 * np.sin(a) + rng.normal() * .03, -L, .05 * np.cos(a)])],
                 [.022, .030, .016], tint="5a4c3e", n=4, part=(i % 5 * .2, i % 5 * .2 + .2), face=R @ A_([np.sin(a), 0, np.cos(a)]), seed=i, stick=False, soft=.9)
    off = np.cumsum([0] + [len(p[0]) for p in w.p])

    def fix(an):
        f = np.full(len(an), -1)
        X = np.vstack([p[0] for p in w.p])
        for i, k in mark:
            s = slice(off[i], off[i + 1])
            z = X[s]
            ch = [j for j, q in enumerate(n) if q.startswith(k)]
            root = n.index("bassin" if k == "traine" else "tete")
            free = np.concatenate([w.p[i][3][:, 3]])
            P0 = np.array([r.pos[j] for j in ch])
            d = np.linalg.norm(z[:, None] - P0[None], axis=2)
            q = np.array(ch)[d.argmin(1)]
            v = np.tile(np.linspace(0, 1, 16 if k == "traine" else 13), 15 if k == "traine" else 13)
            f[s] = np.where(v < (.22 if k == "traine" else .10), root, q)
        return f
    cl, m = w.mesh(fix=fix)
    b.export(r, extra=[cl], mhmap=mp, tag=b.tag)
    log("total", len(b.lf) + m, "triangles")
    if "vue" in sys.argv:
        b.shot(vs, res=420, extra=[w.view])


if __name__ == "__main__":
    vs = [((1.1, 1.9, 4.6), (0, .7, .2), 32), ((-4.6, 1.3, 0), (0, .7, .0), 34), ((-.8, .8, -2.6), (0, .7, -.6), 32)]
    if "pose" in sys.argv:
        h, p = body()
        view.render([(h.pv, h.f, None)], OUT + "/mariee_pose", vs, res=480, samples=8)
        sys.exit()
    b = build()
    if "hi" in sys.argv:
        b.preview(views=vs, res=420)
        sys.exit()
    finish(b, vs)
