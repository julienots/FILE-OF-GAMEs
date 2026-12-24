"""Résolution des poses de Thor : bassin, buste, regard, prise du marteau, bras et jambes en cinématique inverse, doigts, mouvements secondaires."""
import numpy as np, math; from scipy.spatial.transform import Rotation as Ro; from scipy.interpolate import PchipInterpolator
from base import *; from os_repos import repos, paume
n_ = lambda v: v / max(1e-9, np.linalg.norm(v)); E = lambda y, x, z: Ro.from_euler("YXZ", [y, x, z], degrees=True).as_matrix(); I3 = np.eye(3); AX = lambda a, d: Ro.from_rotvec(n_(np.asarray(a, float)) * math.radians(d)).as_matrix()
def swing(a, b):
    """Plus courte rotation de a vers b."""
    a, b = n_(a), n_(b); v = np.cross(a, b); s = np.linalg.norm(v); c = a @ b
    if s < 1e-8: return I3 if c > 0 else AX(np.cross(a, [.3, .9, .2]), 180)
    return Ro.from_rotvec(v / s * math.atan2(s, c)).as_matrix()
def torsion(R, a):
    """Angle de la rotation R autour de l'axe a (radians)."""
    q = Ro.from_matrix(R).as_quat(); p = q[:3] @ a; t = 2 * math.atan2(p, q[3]); return (t + math.pi) % (2 * math.pi) - math.pi
class Rig:
    def __init__(s, b):
        s.H0 = b.H; s.H, s.D = repos(b.H, b); s.C0 = np.array([0, 1.60, 0.]); s.pa = {k: paume(b.H, k) for k in "lr"}; s.V = b.V[:b.nb]; H = s.H; s.lu = {k: (np.linalg.norm(H["lowerarm_" + k] - H["upperarm_" + k]), np.linalg.norm(H["hand_" + k] - H["lowerarm_" + k])) for k in "lr"}; s.lj = {k: (np.linalg.norm(H["calf_" + k] - H["thigh_" + k]), np.linalg.norm(H["foot_" + k] - H["calf_" + k])) for k in "lr"}
        for k in "lr": s.D["arme_" + k] = s.D["arme_" + k]
    def pose(s, q):
        """q : paramètres -> (racine, rotations monde (n,3,3), positions (n,3))."""
        H = s.H; R = {}; P = {}; T = E(q["tour"], 0, 0)
        def fk(n): p = PARENT[n]; P[n] = P[p] + R[p] @ (H[n] - H[p])
        pel = H["pelvis"] + np.array(q["p"], float); Rp = E(*q["pr"])
        # Pieds au sol : le bassin descend si une jambe est trop courte
        pieds = {}
        for k in "lr":
            x, z, y, ya, pi = q["pg" if k == "l" else "pd"]; A = H["foot_" + k]; Rf = E(ya, pi, 0); piv = np.array([H["ball_" + k][0] - A[0], -A[1] + .004, H["ball_" + k][2] - A[2]]) if pi > 0 else np.array([0, -A[1], -.055]); c = E(ya, 0, 0) @ piv - Rf @ piv; mo = np.array([x, A[1] + y, z]) + c; Rl = Rf; pb = q["pb"]
            if pb > 0: ho = H["pelvis"] + Rp @ (mo - H["pelvis"]) + np.array(q["p"], float); mo = mo * (1 - pb) + ho * pb; Rl = Ro.from_matrix(np.stack([Rf, Rp @ Rf])).mean([1 - pb + 1e-6, pb + 1e-6]).as_matrix()
            pieds[k] = [mo, Rl, pi, y]
        for _ in range(4):
            for k in "lr":
                h = pel + Rp @ (H["thigh_" + k] - H["pelvis"]); d = pieds[k][0] - h; L = sum(s.lj[k]) * .992; e = np.linalg.norm(d)
                if e > L:
                    if q["pb"] < .5 and pieds[k][3] < .03 and abs(d[1]) > .2: hz = min(L * .98, math.hypot(d[0], d[2])); pel = pel + np.array([0, -(math.sqrt(L * L - hz * hz) * -1 + abs(d[1])), 0])
        R["pelvis"], P["pelvis"] = Rp, pel; ty, tp, tr = q["t"]
        for n, f in (("spine_01", .30), ("spine_02", .34), ("spine_03", .36)): R[n] = R[PARENT[n]] @ E(ty * f, tp * f, tr * f); fk(n)
        Rc = R["spine_03"]; c0 = P["spine_03"] + Rc @ (s.C0 - H["spine_03"]); ch = lambda v, w=0.: (c0 + Rc @ (np.asarray(v, float) - s.C0)) * (1 - w) + np.asarray(v, float) * w; cd = lambda v, w=0.: n_(n_(Rc @ np.asarray(v, float)) * (1 - w) + n_(np.asarray(v, float)) * w)
        Rh = E(*q["h"]); m = Ro.from_matrix(np.stack([Rc, Rh])); a = m[0].inv() * m[1]; v = a.as_rotvec(); an = np.linalg.norm(v); v = v * min(1, 1.15 / max(an, 1e-6)); R["neck_01"] = Rc @ Ro.from_rotvec(v * .42).as_matrix(); fk("neck_01"); R["head"] = Rc @ Ro.from_rotvec(v).as_matrix(); fk("head"); R["jaw"] = R["head"] @ E(0, q["m"] * 24, 0); fk("jaw"); R["lids"] = R["head"] @ E(0, q["pa"] * 34, 0); fk("lids")
        # Bras
        gd = ch(q["md"], q["mm"]); dd = cd(q["dm"], q["mm"]); sg = {}; gd[1] += q.get("leve", 0.)
        def ras(d, g, m=.105, l=.32):
            """La tête du marteau s'arrête au sol : le manche se redresse."""
            y = max(-1., min(1., (m - g[1]) / l))
            if d[1] >= y: return d
            h = np.array([d[0], 0, d[2]]); h = n_(h if np.linalg.norm(h) > .05 else np.array([0, 0, 1.])); return h * math.sqrt(1 - y * y) + np.array([0, y, 0])
        if q["libre"] < .5 and not q["pb"] > .5 and abs(q["tour"] % 360) < 1: gd[1] = max(gd[1], .14); dd = ras(dd, gd); au_sol_ = True
        else: au_sol_ = False
        for k in "rl":
            g = 1 if k == "l" else -1; F, K, N, _ = s.pa[k]; sgn = 1. if np.cross(F, K) @ N > 0 else -1.; off = H["arme_" + k] - H["hand_" + k]; tient = 1. - q["libre"] if k == "r" else q["deux"]
            pole = cd(q["cd" if k == "r" else "cg"], q["mm" if k == "r" else "gm"]); A0 = np.stack([F, K, N], 1); vis = ch(q["mg"], q["gm"]) if k == "l" else gd; vm = gd - dd * .145 if k == "l" else gd; d = dd
            # clavicule : suit la main
            R["clavicle_" + k] = Rc; fk("clavicle_" + k); ep0 = P["clavicle_" + k] + Rc @ (H["upperarm_" + k] - H["clavicle_" + k]); cib = vm * tient + vis * (1 - tient); u = Rc.T @ (cib - ep0); el = np.clip(math.degrees(math.atan2(u[1], math.hypot(u[0], u[2]) + .12)) + 25, -20, 115); av = np.clip(math.degrees(math.atan2(u[2], abs(u[0]) + .25)), -50, 70); cr_ = np.clip(-u[0] * g, 0, .6); R["clavicle_" + k] = Rc @ E(-g * (av * .16 + cr_ * 22), 0, g * (max(0, el) * .20 + q["ep"][0 if k == "r" else 1])); fk("upperarm_" + k); S = P["upperarm_" + k]
            l1, l2 = s.lu[k]; fo = n_(cib - S); Rm = None
            for it in range(5):
                # orientation de la main d'après l'avant-bras
                if tient > .001:
                    an = math.acos(np.clip(fo @ d, -1, 1)); lim = np.clip(an, math.radians(62), math.radians(122)); dk = d if abs(lim - an) < 1e-4 else n_(fo * math.cos(lim) + n_(d - fo * (fo @ d) + 1e-6 * np.array([.2, .3, 1.])) * math.sin(lim)); dk = ras(dk, gd) if au_sol_ else dk; f = n_(fo - dk * (fo @ dk)); Rt = np.stack([f, dk, sgn * np.cross(f, dk)], 1) @ A0.T
                w = 1 - tient
                if w > .001:
                    fv = np.asarray(q["dfd" if k == "r" else "dfg"], float); kf = min(1, np.linalg.norm(fv)); f = n_(fo * (1 - kf) + (cd(fv, q["gm"] if k == "l" else q["mm"]) * kf if kf > 1e-3 else 0)); nn = cd(q["nd" if k == "r" else "ng"], q["gm"] if k == "l" else q["mm"]); nn = n_(nn - f * (nn @ f)); Rl = np.stack([f, sgn * np.cross(nn, f), nn], 1) @ A0.T
                Rm = Rt if w <= .001 else Rl if tient <= .001 else Ro.from_matrix(np.stack([Rt, Rl])).mean([tient, w]).as_matrix()
                po = cib - Rm @ off * (tient if tient > 0 else 0); D = po - S; L = np.linalg.norm(D); L_ = np.clip(L, abs(l1 - l2) + .06, (l1 + l2) * .985); t = n_(D); a1 = (l1 * l1 + L_ * L_ - l2 * l2) / (2 * L_); hh = math.sqrt(max(0, l1 * l1 - a1 * a1)); pp = n_(pole - t * (pole @ t)); co = S + t * a1 + pp * hh; po2 = S + t * L_; fo = n_(fo * .35 + n_(po2 - co) * .65)
            fo = n_(po2 - co); a0, b0 = n_(H["lowerarm_" + k] - H["upperarm_" + k]), n_(H["hand_" + k] - H["lowerarm_" + k]); n0 = n_(np.cross(a0, b0)); u1 = n_(co - S); n1 = n_(np.cross(u1, fo)) if np.linalg.norm(np.cross(u1, fo)) > .02 else n_(np.cross(u1, pp)) * -1
            B = lambda a, n: np.stack([a, n, np.cross(a, n)], 1); Ru = B(u1, n1) @ B(a0, n0).T; Rl_ = B(fo, n1) @ B(b0, n0).T
            Rcl = R["clavicle_" + k]; sw = Rcl @ swing(a0, Rcl.T @ u1); tw = torsion(sw.T @ Ru, a0); R["upperarm_" + k] = sw @ AX(a0, math.degrees(tw) * .40); R["upperarm_twist_" + k] = sw @ AX(a0, math.degrees(tw) * .85); th = torsion(Rl_.T @ Rm, b0); R["lowerarm_" + k] = Rl_ @ AX(b0, math.degrees(th) * .12); R["lowerarm_twist_" + k] = Rl_ @ AX(b0, math.degrees(th) * .62); fk("upperarm_twist_" + k); fk("lowerarm_" + k); fk("lowerarm_twist_" + k); R["hand_" + k] = Rm; fk("hand_" + k); R["arme_" + k] = Rm @ s.D["arme_" + k]; fk("arme_" + k)
            # Doigts : flexion vers la paume, légère fermeture en éventail
            fe = q["fd" if k == "r" else "fg"]; ec = q["ec"]; ax = np.cross(F, N)
            for i, d_ in enumerate(DOIGTS):
                for j in (1, 2, 3):
                    n = "%s_0%d_%s" % (d_, j, k)
                    if i: an = fe * ((66, 86, 52)[j - 1] + (i - 2) * 5) + (1 - fe) * (4 + 3 * i) * (1 - ec) - (1 - fe) * ec * 6; r = AX(ax, an) @ (AX(N, (i - 2.4) * -5 * (1 - fe) * (1 + 1.4 * ec) * sgn) if j == 1 else I3)
                    else: r = AX(K, sgn * -1 * (fe * (4, 28, 34)[j - 1] - (1 - fe) * 4)) @ AX(np.cross(n_(H["thumb_02_" + k] - H["thumb_01_" + k]), N), fe * (26, 12, 8)[j - 1] - (1 - fe) * ec * 10)
                    R[n] = R[PARENT[n]] @ r; fk(n)
        # Jambes
        for k in "lr":
            g = 1 if k == "l" else -1; mo, Rf, pi, y = pieds[k]; fk("thigh_" + k); S = P["thigh_" + k]; l1, l2 = s.lj[k]; D = mo - S; L = np.linalg.norm(D); L_ = np.clip(L, .30, (l1 + l2) * .995); t = n_(D); pole = n_(Rf @ np.array([0, 0, 1.]) * [1, .3, 1]) + Rp @ np.array([g * (.10 + q["gen"][0 if k == "r" else 1]), .0, .9]); a1 = (l1 * l1 + L_ * L_ - l2 * l2) / (2 * L_); hh = math.sqrt(max(0, l1 * l1 - a1 * a1)); pp = n_(pole - t * (pole @ t)); co = S + t * a1 + pp * hh; po = S + t * L_
            a0, b0 = n_(H["calf_" + k] - H["thigh_" + k]), n_(H["foot_" + k] - H["calf_" + k]); z = np.array([0, 0, 1.]); n0 = n_(np.cross(a0, z)); u1, f1 = n_(co - S), n_(po - co); n1 = n_(np.cross(u1, pp)); B = lambda a, n: np.stack([a, n_(n - a * (a @ n)), np.cross(a, n_(n - a * (a @ n)))], 1); R["thigh_" + k] = B(u1, n1) @ B(a0, n0).T; R["calf_" + k] = B(f1, n1) @ B(b0, n0).T; fk("calf_" + k); R["foot_" + k] = Rf; fk("foot_" + k); R["ball_" + k] = Rf @ E(0, -max(0, pi) * (1 if y < .04 and q["pb"] < .5 else .25), 0); fk("ball_" + k)
        for n in BONES:
            if n not in R: R[n] = R[PARENT[n]]; fk(n)
        if abs(q["tour"]) > 1e-6: # tour complet autour du pied gauche
            c = np.array([q["pg"][0], 0, q["pg"][1]]) * q["axe"]; 
            for n in BONES: R[n] = T @ R[n]; P[n] = c + T @ (P[n] - c)
        return np.stack([R[n] for n in BONES]), np.stack([P[n] for n in BONES])
    def secondaire(s, RR, PP, fps, boucle, vent=(0, 0, 0), raideur=1.):
        """Barbe, queue de cheval et pans de jupe : masses pendulaires entraînées par le corps, avec collisions simples."""
        n = len(RR); H = s.H; tours = 3 if boucle else 1; vent = np.asarray(vent, float); SUB = 4; dt = 1 / fps / SUB; ch = lambda a, v: RR[a][BI["spine_03"]] @ (v - H["spine_03"]) + PP[a][BI["spine_03"]]
        def chaine(os_, bout, par, g, k, amort, rayon, cote):
            pts = [H[o] for o in os_] + [bout]; L = [np.linalg.norm(pts[i + 1] - pts[i]) for i in range(len(os_))]; ip = BI[par]; an = lambda a, p: PP[a][ip] + RR[a][ip] @ (p - H[par]); X = [an(0, p) for p in pts]; X0 = [x.copy() for x in X]; Rs = np.empty((n, len(os_), 3, 3))
            amorce = 20 if not boucle else 0
            for tour in range(tours + (1 if amorce else 0)):
                for a in range(n if not (amorce and tour == 0) else 1):
                    b_ = 0 if (amorce and tour == 0) else a; pr = (a - 1) % n if (boucle or a) else 0
                    for sub in range(SUB if not (amorce and tour == 0) else 160):
                        w = (sub + 1) / SUB if not (amorce and tour == 0) else 1.; mix = lambda p: an(pr, p) * (1 - w) + an(b_, p) * w if not (amorce and tour == 0) else an(0, p); X[0] = mix(pts[0]); X0[0] = X[0].copy(); O = PP[b_][BI["spine_03"]]; Rc = RR[b_][BI["spine_03"]]
                        for i in range(1, len(X)):
                            rp = mix(pts[i]); v = (X[i] - X0[i]) * (1 - amort); X0[i] = X[i].copy(); X[i] = X[i] + np.clip(v, -.05, .05) + (np.array([0, -9.81 * g, 0]) + vent + (rp - X[i]) * k * raideur) * dt * dt
                        for _ in range(3):
                            for i in range(1, len(X)):
                                d = X[i] - X[i - 1]; X[i] = X[i - 1] + d / max(1e-6, np.linalg.norm(d)) * L[i - 1]; l = Rc.T @ (X[i] - O) + H["spine_03"]
                                if l[1] < 1.86 and l[1] > 1.2:
                                    m = rayon(l)
                                    if l[2] * cote < m: l[2] = m * cote; X[i] = O + Rc @ (l - H["spine_03"])
                    if tour == tours - 1 + (1 if amorce else 0):
                        Rq = RR[a][ip]
                        for i in range(len(os_)): Rq = Rq @ swing(pts[i + 1] - pts[i], Rq.T @ (X[i + 1] - X[i])); Rs[a, i] = Rq
            for a in range(n):
                p = PP[a][ip] + RR[a][ip] @ (H[os_[0]] - H[par])
                for i, o in enumerate(os_): RR[a][BI[o]] = Rs[a, i]; PP[a][BI[o]] = p; p = p + Rs[a, i] @ (pts[i + 1] - pts[i])
        chaine(["barbe_01", "barbe_02", "barbe_03"], np.array([0, 1.50, .19]), "jaw", .9, 210., .13, lambda l: np.interp(l[1], [1.4, 1.60, 1.72, 1.8], [.215, .205, .165, .12]), 1); chaine(["natte_01", "natte_02", "natte_03"], np.array([0, 1.56, -.20]), "head", 1., 75., .11, lambda l: np.interp(l[1], [1.2, 1.5, 1.74, 1.86], [.20, .215, .20, .13]), -1)
        # Jupe : chaque pan suit la cuisse qui le pousse, avec retard et ballant
        an = np.zeros((n, 4))
        for a in range(n):
            Rp = RR[a][0]; g = Rp.T @ np.array([0, -1., 0]); av, ar = [], []
            for k in "lr": u = Rp.T @ (PP[a][BI["calf_" + k]] - PP[a][BI["thigh_" + k]]); av.append(math.atan2(u[2], max(.05, -u[1]))); u2 = u[0] * (1 if k == "l" else -1); (ar if 1 else 0).append(math.atan2(u2, max(.05, -u[1])))
            dr = max(0., Rp[1, 1]); gx, gz = math.atan2(g[0], -g[1] + 1e-6) if g[1] < 0 else 0, math.atan2(g[2], -g[1] + 1e-6) if g[1] < 0 else 0; an[a] = max(max(av) * .92 - .03, gz * .5 * dr), min(min(av) * .92 + .03, gz * .5 * dr), max(ar[0] - .06, gx * .4), min(-(ar[1] - .06), gx * .4)
        x = an[0].copy(); v = np.zeros(4); o = an.copy(); vz = math.atan2(vent[2], 9.81) * .35
        for t in range(tours):
            for a in range(n):
                for _ in range(4): x_ = an[a] + np.array([0, vz, 0, 0]); v += ((x_ - x) * 260 - v * 15) / fps / 4; x += v / fps / 4
                x[0] = max(x[0], an[a][0] - .02); x[1] = min(x[1], an[a][1] + .02); o[a] = x
        o = np.clip(o, -1.35, 1.5)
        for a in range(n):
            for i, nn in enumerate(("jupe_av", "jupe_ar", "jupe_l", "jupe_r")): RR[a][BI[nn]] = RR[a][0] @ (Ro.from_euler("x", -o[a][i]) if i < 2 else Ro.from_euler("z", o[a][i])).as_matrix(); PP[a][BI[nn]] = PP[a][0] + RR[a][0] @ (H[nn] - H["pelvis"])
        return RR, PP
    def locales(s, RR, PP):
        """Rotations monde -> quaternions locaux continus + translation du bassin."""
        n = len(RR); Q = np.empty((n, len(BONES), 4))
        for i, b in enumerate(BONES):
            p = PARENT[b]; L = RR[:, i] if not p else np.einsum("nji,njk->nik", RR[:, BI[p]], RR[:, i]); q = Ro.from_matrix(L).as_quat()
            for a in range(1, n):
                if q[a] @ q[a - 1] < 0: q[a] = -q[a]
            Q[:, i] = q
        return PP[:, 0], Q
