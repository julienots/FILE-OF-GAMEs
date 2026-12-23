"""Animations d'Iskar. Locomotion : courbes d'angles articulaires de la course et de la marche humaines (hanche, genou, cheville, bassin, bras).
Pouvoirs : poses clés jouées avec anticipation, accélération et retard des mains. Sortie : JSON lu par ranger.gd. usage : gestes.py sortie.json"""
import json, sys, os, math, numpy as np
H = os.path.dirname(os.path.abspath(__file__)); REF = json.load(open(H + "/../humans/skeleton.json")); sys.path.insert(0, H + "/..")
B = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "jaw", "lids"]
for s in "lr": B += [b + "_" + s for b in ("clavicle", "upperarm", "lowerarm", "hand", "fingers_a", "fingers_b", "thumb", "thigh", "calf", "foot", "ball")]
PAR = {"pelvis": "", "spine_01": "pelvis", "spine_02": "spine_01", "spine_03": "spine_02", "neck_01": "spine_03", "head": "neck_01", "jaw": "head", "lids": "head"}
for s in "lr":
    for a, b in (("clavicle", "spine_03"), ("upperarm", "clavicle_"), ("lowerarm", "upperarm_"), ("hand", "lowerarm_"), ("fingers_a", "hand_"), ("fingers_b", "fingers_a_"), ("thumb", "hand_"), ("thigh", "pelvis"), ("calf", "thigh_"), ("foot", "calf_"), ("ball", "foot_")): PAR[a + "_" + s] = b + s if b.endswith("_") else b
P0 = {k: np.array(v, float) for k, v in REF["head"].items()}; Q0 = {k: np.array(v, float) for k, v in REF["tail"].items()}; R_ = math.pi / 180
def rx(a): c, s = math.cos(a * R_), math.sin(a * R_); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(a): c, s = math.cos(a * R_), math.sin(a * R_); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rz(a): c, s = math.cos(a * R_), math.sin(a * R_); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
def axe(u, a): u = u / np.linalg.norm(u); K = np.array([[0, -u[2], u[1]], [u[2], 0, -u[0]], [-u[1], u[0], 0]]); return np.eye(3) + math.sin(a * R_) * K + (1 - math.cos(a * R_)) * K @ K
def rep(d, n): d = d / np.linalg.norm(d); n = n - d * (n @ d); n /= np.linalg.norm(n); return np.stack([d, n, np.cross(d, n)], 1)
def quat(M):
    t = np.trace(M)
    if t > 0: s = math.sqrt(t + 1) * 2; q = [(M[2, 1] - M[1, 2]) / s, (M[0, 2] - M[2, 0]) / s, (M[1, 0] - M[0, 1]) / s, s / 4]
    else:
        i = int(np.argmax(np.diag(M))); j, k = (i + 1) % 3, (i + 2) % 3; s = math.sqrt(max(1e-9, M[i, i] - M[j, j] - M[k, k] + 1)) * 2; q = [0] * 4; q[i] = s / 4; q[j] = (M[j, i] + M[i, j]) / s; q[k] = (M[k, i] + M[i, k]) / s; q[3] = (M[k, j] - M[j, k]) / s
    return np.array(q)
# --- Pose : angles en degrés. Bras : f avant/haut (90 devant, 180 en l'air), a écart, c coude, v rotation du coude vers le dehors, p paume, w poignet, d doigts (0 ouverts, 1 poing)
DEF = dict(y=0., z=0., x=0., tan=0., lac=0., rou=0., dos=0., dosy=0., dosr=0., cou=0., couy=0., teter=0., mach=0.)
for s in "lr": DEF.update({k + s: v for k, v in dict(bf=4., ba=10., bc=14., bv=0., bp=0., bw=0., bd=.25, ep=0., epf=0., jh=0., ja=4., jt=6., jk=0., jc=0., jo=0.).items()})
def pose(**k): d = dict(DEF); d.update(k); return d
def deux(**k): return {a + s: v for a, v in k.items() for s in "lr"}
def resoudre(q):
    """Angles -> rotations globales de chaque os (repère du repos) et position du bassin."""
    G = {}; G["pelvis"] = ry(q["lac"]) @ rx(-q["tan"]) @ rz(q["rou"]); D = lambda k: ry(q["dosy"] * k) @ rx(-q["dos"] * k) @ rz(q["dosr"] * k)
    G["spine_01"] = G["pelvis"] @ D(.30); G["spine_02"] = G["spine_01"] @ D(.35); G["spine_03"] = G["spine_02"] @ D(.35); C = lambda k: ry(q["couy"] * k) @ rx(-q["cou"] * k) @ rz(q["teter"] * k); G["neck_01"] = G["spine_03"] @ C(.45); G["head"] = G["neck_01"] @ C(.55); G["jaw"] = G["head"] @ rx(-q["mach"]); G["lids"] = G["head"]
    for s in "lr":
        g = -1. if s == "l" else 1.; T = G["spine_03"]; G["clavicle_" + s] = T @ rz(q["ep" + s] * g) @ ry(q["epf" + s] * g)
        U = T @ rx(q["bf" + s]) @ rz(q["ba" + s] * g); d = U @ np.array([0, -1., 0]); n = axe(d, q["bv" + s] * -g) @ (U @ np.array([1., 0, 0])); l = axe(n, q["bc" + s]) @ d
        d0 = Q0["upperarm_" + s] - P0["upperarm_" + s]; d0 = P0["lowerarm_" + s] - P0["upperarm_" + s]; l0 = P0["hand_" + s] - P0["lowerarm_" + s]; n0 = np.cross(d0, l0)
        G["upperarm_" + s] = rep(d, n) @ rep(d0, n0).T; F = rep(l, n) @ rep(l0, n0).T; G["lowerarm_" + s] = axe(l, q["bp" + s] * g * .5) @ F; h0 = P0["fingers_a_" + s] - P0["hand_" + s]; M = axe(l, q["bp" + s] * g) @ F; w0 = np.cross(h0, np.array([0, 1., 0])); aw = M @ w0; G["hand_" + s] = axe(aw, q["bw" + s]) @ M
        c = q["bd" + s]; po = max(0., c - 1) / .5; c = min(c, 1.); af = G["hand_" + s] @ w0; G["fingers_a_" + s] = axe(af, -78 * c + 8 - 14 * po) @ G["hand_" + s]; G["fingers_b_" + s] = axe(af, -80 * c - 62 * po) @ G["fingers_a_" + s]; G["thumb_" + s] = axe(af, -48 * po) @ axe(G["hand_" + s] @ np.array([0, 1., 0]), g * (40 * c + 26 * po)) @ G["hand_" + s] # au-delà de 1 : poing serré
        L = G["pelvis"] @ rz(q["ja" + s] * g) @ rx(q["jh" + s]) @ ry(-q["jt" + s] * g); td = P0["calf_" + s] - P0["thigh_" + s]; cd = P0["foot_" + s] - P0["calf_" + s]; ax = np.array([-1., 0, 0]); d = L @ np.array([0, -1., 0]); n = L @ ax; G["thigh_" + s] = rep(d, n) @ rep(td, ax).T; l = axe(n, q["jk" + s]) @ d; K = rep(l, n); G["calf_" + s] = K @ rep(cd, ax).T; F = K @ rep(np.array([0, -1., 0]), ax).T; G["foot_" + s] = F @ rx(q["jc" + s]); G["ball_" + s] = G["foot_" + s] @ rx(q["jo" + s])
    return G
def points(G, root):
    X = {}
    for b in B:
        p = PAR[b]; X[b] = root if not p else X[p] + G[p] @ (P0[b] - P0[p])
    for s in "lr": X["talon_" + s] = X["foot_" + s] + G["foot_" + s] @ (np.array([P0["foot_" + s][0], 0, P0["foot_" + s][2] + .045]) - P0["foot_" + s]); X["pointe_" + s] = X["ball_" + s] + G["ball_" + s] @ (np.array([P0["ball_" + s][0], 0, P0["ball_" + s][2] - .06]) - P0["ball_" + s]); X["plante_" + s] = X["foot_" + s] + G["foot_" + s] @ (np.array([P0["ball_" + s][0], 0, P0["ball_" + s][2]]) - P0["foot_" + s])
    return X
def bas(X): return min(X[k + s][1] for k in ("talon_", "pointe_", "plante_") for s in "lr")
FPS = 30
def sortir(poses, sol=None, boucle=True, dy=None):
    """sol : fonction t -> hauteur du pied le plus bas (None : y absolu de la pose)."""
    rot, root = [], []; prev = {}
    for i, q in enumerate(poses):
        G = resoudre(q); r = P0["pelvis"] + np.array([q["x"], q["y"], q["z"]])
        if sol is not None: r[1] += sol(i / max(1, len(poses) - 1)) - bas(points(G, r)) + (dy(i / max(1, len(poses) - 1)) if dy else 0)
        L = []
        for b in B:
            M = G[PAR[b]].T @ G[b] if PAR[b] else G[b]; u = quat(M)
            if b in prev and prev[b] @ u < 0: u = -u
            prev[b] = u; L += [round(float(v), 5) for v in u]
        rot.append(L); root += [round(float(v), 5) for v in r]
    return dict(fps=FPS, loop=boucle, rot=rot, root=root)
def cyc(K, x):
    """Courbe périodique passant par des couples (pourcentage, valeur), dérivées continues."""
    t = np.array([k[0] for k in K], float) / 100; v = np.array([k[1] for k in K], float); n = len(t); x = x % 1.; i = np.searchsorted(t, x, "right") - 1
    if i < 0: i = n - 1
    T = lambda j: t[j % n] + (j // n); V = lambda j: v[j % n]
    if x < t[0]: x += 1
    a, b = T(i), T(i + 1); m = lambda j: ((V(j + 1) - V(j)) / (T(j + 1) - T(j)) * (T(j) - T(j - 1)) + (V(j) - V(j - 1)) / (T(j) - T(j - 1)) * (T(j + 1) - T(j))) / (T(j + 1) - T(j - 1)); h = b - a; u = (x - a) / h; return (2 * u ** 3 - 3 * u ** 2 + 1) * V(i) + (u ** 3 - 2 * u ** 2 + u) * h * m(i) + (-2 * u ** 3 + 3 * u ** 2) * V(i + 1) + (u ** 3 - u ** 2) * h * m(i + 1)
ALL = {
 "walk": dict(d=1.06, app=.61, h=[(0, 29), (12, 24), (30, 6), (50, -13), (60, -8), (74, 18), (87, 31)], k=[(0, 5), (13, 19), (28, 9), (40, 5), (50, 14), (62, 42), (72, 60), (85, 28), (95, 5)], c=[(0, 1), (7, -6), (20, 4), (45, 11), (61, -19), (74, 0), (87, 4)], dos=2, bras=(-22, 17), coude=(12, 30), lac=5, rou=3.5, ecart=9, doigts=.32),
 "run": dict(d=.70, app=.36, h=[(0, 38), (15, 22), (36, -20), (46, -14), (60, 18), (75, 52), (86, 56), (95, 45)], k=[(0, 18), (13, 42), (26, 28), (36, 17), (48, 62), (61, 106), (72, 96), (85, 50), (95, 20)], c=[(0, 5), (15, 22), (36, -24), (48, -14), (70, 0), (90, 6)], dos=9, bras=(-52, 34), coude=(82, 104), lac=8, rou=5, ecart=13, doigts=.62, vol=.045),
 "walk_i": dict(d=1.14, app=.61, h=[(0, 28), (12, 23), (30, 6), (50, -14), (60, -9), (74, 17), (87, 30)], k=[(0, 4), (13, 16), (28, 7), (40, 4), (50, 13), (62, 40), (72, 58), (85, 26), (95, 4)], c=[(0, 3), (7, -6), (20, 4), (45, 12), (61, -20), (74, 0), (87, 6)], dos=-4, bras=(-20, 13), coude=(16, 30), lac=7, rou=4.5, ecart=17, doigts=.40, epaule=1.25, tete=-6),
 "sprint": dict(d=.52, app=.27, h=[(0, 34), (12, 14), (27, -25), (38, -22), (52, 16), (68, 66), (80, 74), (92, 48)], k=[(0, 22), (10, 38), (20, 26), (27, 16), (40, 70), (54, 122), (66, 116), (80, 66), (92, 24)], c=[(0, 0), (12, 20), (27, -30), (40, -22), (66, 4), (88, 4)], dos=15, bras=(-64, 42), coude=(80, 106), lac=11, rou=5, ecart=11, doigts=.5, vol=.075)}
def locomotion(n, fusil=False):
    a = ALL[n]; N = max(8, int(round(a["d"] * FPS))); P = []
    for i in range(N + 1):
        f = i / N; q = pose(dos=a["dos"] + 2 * math.sin(f * 4 * math.pi + .6)); 
        for s, o in (("r", 0.), ("l", .5)):
            x = f + o; q["jh" + s] = cyc(a["h"], x); q["jk" + s] = cyc(a["k"], x); q["jc" + s] = cyc(a["c"], x); q["ja" + s] = 1.5; q["jt" + s] = 7
        # Balancier : le bras accompagne la jambe opposée, avec un léger retard ; le coude se ferme en avant, s'ouvre en arrière.
        for s, o in (("r", .5), ("l", 0.)):
            w = math.cos((f + o) * 2 * math.pi - .22); lo, hi = a["bras"]; q["bf" + s] = (lo + hi) / 2 + (hi - lo) / 2 * w; w2 = math.cos((f + o) * 2 * math.pi - .75); q["bc" + s] = a["coude"][0] + (a["coude"][1] - a["coude"][0]) * (.5 + .5 * w2); q["ba" + s] = a["ecart"] * (.35 + .8 * (1 - w) * .5) + (4 if n[:4] == "walk" else 0); q["bv" + s] = -14 * (.5 + .5 * w) if n[:4] != "walk" else -4; q["bd" + s] = a["doigts"]; q["bp" + s] = 0; q["bw" + s] = 5 * w2; q["ep" + s] = 2; q["epf" + s] = -5 * w
        w = math.cos(f * 2 * math.pi - .1); q["lac"] = a["lac"] * w; q["dosy"] = -a["lac"] * 2.1 * a.get("epaule", 1.) * w; q["couy"] = a["lac"] * 1.0 * w; z = math.sin(f * 2 * math.pi + .35); q["rou"] = -a["rou"] * z; q["dosr"] = a["rou"] * 1.3 * z; q["teter"] = -a["rou"] * .3 * z; q["cou"] = -a["dos"] * .75 + a.get("tete", 0.); q["x"] = .018 * z * (1.4 if n[:4] == "walk" else .6)
        if fusil: q.update(FUSIL); q["dosy"] = q["dosy"] * .35 - 14; q["couy"] = 12 + q["couy"] * .3; q["bfr"] += 3 * z; q["bfl"] += 3 * z
        P.append(q)
    v = a.get("vol", 0.); ap = a["app"]
    def sol(t): u = (t % .5) ; return 0. if u <= ap or not v else v * 4 * ((u - ap) / (.5 - ap)) * (1 - (u - ap) / (.5 - ap))
    d = sortir(P, sol); R = []
    for i in range(N): # vitesse du pied d'appui : sert à caler l'animation sur le déplacement réel
        f = i / N
        if .06 < f < ap - .08: A, C = [points(resoudre(P[j]), np.zeros(3))["ball_r"][2] for j in (i, i + 1)]; R.append((C - A) * FPS * N / (a["d"] * FPS))
    d["vitesse"] = round(float(np.mean(R)), 3); return d
FUSIL = dict(bfr=26., bar=16., bcr=96., bvr=-28., bpr=30., bwr=0., bdr=.8, bfl=52., bal=-4., bcl=62., bvl=-20., bpl=70., bwl=0., bdl=.7, epl=4., epr=2.)
def ease(u, k): 
    if k == "l": return u
    if k == "in": return u ** 2.6
    if k == "out": return 1 - (1 - u) ** 3
    return u * u * (3 - 2 * u)
def cles(K, boucle=False, sol=True, vie=0., retard=.045, dur=None):
    """K : [(temps, pose, transition)]. Les mains et la tête suivent le geste avec un temps de retard."""
    D = dur or K[-1][0]; N = int(round(D * FPS)); P = []
    def val(k, t):
        t = min(max(t, K[0][0]), K[-1][0])
        for a, b in zip(K, K[1:]):
            if t <= b[0]: u = (t - a[0]) / max(1e-6, b[0] - a[0]); return a[1][k] + (b[1][k] - a[1][k]) * ease(u, b[2] if len(b) > 2 else "s")
        return K[-1][1][k]
    for i in range(N + 1):
        t = i / FPS; q = {}
        for k in DEF:
            r = retard if k[:2] in ("bw", "bd", "bp") or k in ("cou", "couy", "teter") else (retard * .5 if k[:2] == "bc" else 0); 
            if boucle: q[k] = sum(val(k, (t - r) % D) for _ in (0,))
            else: q[k] = val(k, t - r)
        if vie:
            w = 2 * math.pi * i / N; q["dos"] += -1.1 * vie * math.sin(w * round(D / 3.2)); q["cou"] += .9 * vie * math.sin(w * round(D / 3.2) + .4); q["couy"] += 3 * vie * math.sin(w + 1); q["dosy"] += 1.5 * vie * math.sin(w + .3)
            for s, o in (("l", 0), ("r", 1.7)): q["ep" + s] += 1.1 * vie * math.sin(w * round(D / 3.2)); q["bf" + s] += 1.2 * vie * math.sin(w + o); q["bc" + s] += 2 * vie * math.sin(w * 2 + o); q["bd" + s] += .05 * vie * math.sin(w * 2 + o * 2)
        P.append(q)
    return sortir(P, (lambda t: 0.) if sol else None, boucle)
# --- Postures de base
FIER = pose(dos=-3, cou=2, bfl=-4, bfr=0, bal=15, bar=16, bcl=20, bcr=24, bvl=16, bvr=16, bdl=.35, bdr=.42, epl=-1, epr=-1, jal=7, jar=7, jtl=14, jtr=16, jhl=4, jkl=6, jcl=2, jhr=-3, jkr=3, jcr=6, lac=-6, couy=4, dosy=3)
GARDE = pose(tan=6, dos=8, cou=-10, bfl=34, bfr=22, bal=26, bar=30, bcl=52, bcr=60, bvl=14, bvr=10, bpl=35, bpr=30, bdl=.42, bdr=.5, bwl=-12, bwr=-12, jhl=34, jkl=36, jcl=2, jal=9, jtl=8, jhr=2, jkr=30, jcr=28, jar=11, jtr=26, lac=-14, dosy=8, couy=8)
def g(base, **k): d = dict(base); d.update(k); return d
PLANE = pose(dos=-9, cou=-5, bfl=-4, bfr=6, bal=40, bar=36, bcl=24, bcr=30, bvl=26, bvr=22, bpl=-10, bpr=-10, bwl=20, bwr=24, bdl=.18, bdr=.22, jhl=24, jkl=46, jcl=-26, jal=5, jtl=6, jhr=-2, jkr=14, jcr=-34, jar=4, jtr=8, jol=-8, jor=-8)
FILE = pose(tan=66, dos=-10, cou=-48, bfl=-18, bfr=-14, bal=20, bar=22, bcl=12, bcr=16, bvl=10, bvr=10, bpl=40, bpr=40, bwl=-10, bwr=-10, bdl=.3, bdr=.35, jhl=6, jkl=20, jcl=-36, jal=3, jhr=-6, jkr=10, jcr=-38, jar=3)
def variantes(p, L, D, vie=.6, sol=True):
    """Boucle vivante : petites dérives entre des variantes proches de la même pose."""
    n = len(L); K = [(D * i / n, g(p, **L[i]), "s") for i in range(n)] + [(D, g(p, **L[0]), "s")]; return cles(K, True, sol, vie)
# --- Course d'Iskar : l'appui est calculé, pas dessiné. Le pied se pose sous le corps, recule à la vitesse du sol, le talon se lève ; entre deux appuis le bassin suit une vraie chute libre.
COURSE = {
 "run_i": dict(v=4.4, d=.66, a=.25, app=.24, H=(.888, .862, .900), leve=52, vol=1., nage=[(.14, -20, 48), (.34, 8, 98), (.54, 40, 96), (.72, 52, 66), (.88, 40, 36)], tan=5, dos=9, bras=(-42, 34), coude=(84, 104), ecart=(9, 15), lac=6, rou=2.5),
 "sprint_i": dict(v=7.2, d=.54, a=.27, app=.185, H=(.884, .856, .898), leve=58, vol=.9, nage=[(.13, -24, 58), (.32, 6, 118), (.52, 46, 118), (.70, 68, 84), (.87, 50, 42)], tan=11, dos=17, bras=(-56, 44), coude=(80, 108), ecart=(8, 16), lac=8, rou=2.5)}
def course(n):
    global FPS
    a = COURSE[n]; d, ap = a["d"], a["app"]; Lt = np.linalg.norm(P0["calf_r"] - P0["thigh_r"]); Ls = np.linalg.norm(P0["foot_r"] - P0["calf_r"]); br = P0["foot_r"] - np.array([P0["ball_r"][0], 0, P0["ball_r"][2]]); bf, by = -br[2], br[1]
    def hanche(x): u = x / ap; H0, H1, H2 = a["H"]; return (2 * (u - .5) * (u - 1)) * H0 + 4 * u * (1 - u) * H1 + 2 * u * (u - .5) * H2
    def appui(x):
        u = x / ap; ph = -3 * (1 - u) - a["leve"] * max(0., (u - .30) / .70) ** 1.7; w = ph * R_; Pf = a["a"] - a["v"] * d * x; A = np.array([Pf + bf * math.cos(w) - by * math.sin(w), bf * math.sin(w) + by * math.cos(w) - hanche(x)]); D = np.linalg.norm(A); D2 = min(D, (Lt + Ls) * .9985)
        k = 180 - math.degrees(math.acos((Lt * Lt + Ls * Ls - D2 * D2) / (2 * Lt * Ls))); al = math.degrees(math.acos((Lt * Lt + D2 * D2 - Ls * Ls) / (2 * Lt * D2))); return math.degrees(math.atan2(A[0], -A[1])) + al, k, ph, D - D2
    K = [(ap * i / 8,) + appui(ap * i / 8) for i in range(9)]; tend = max(k[4] for k in K); H = [(100 * k[0], k[1]) for k in K]; G_ = [(100 * k[0], k[2]) for k in K]; F = [(100 * k[0], k[3]) for k in K]
    for u, h, k in a["nage"]: x = ap + (1 - ap) * u; H.append((100 * x, h)); G_.append((100 * x, k)); F.append((100 * x, h - k + np.interp(u, [0, .14, .34, .6, .88, 1], [-34, -34, -14, 4, 6, 4])))
    vol_ = (.5 - ap) * d; mont = 9.81 * vol_ ** 2 / 8 * a["vol"]; FPS = 60; N = int(round(d * FPS)); P = []; tan = a["tan"]
    for i in range(N + 1):
        f = i / N; q = pose(tan=tan, dos=a["dos"] + 1.5 * math.cos((f - ap * .5) * 4 * math.pi))
        for s, o in (("r", 0.), ("l", .5)):
            x = (f + o) % 1.; h, k, ph = cyc(H, x), cyc(G_, x), cyc(F, x); q["jh" + s] = h + tan; q["jk" + s] = k; q["jc" + s] = ph - h + k; q["jo" + s] = min(46., max(0., -ph)) * float(np.interp(x, [0, ap, ap * 1.35, 1], [1, 1, 0, 0])); q["ja" + s] = .5; q["jt" + s] = 4
        for s, o in (("l", 0.), ("r", .5)): # le bras part avec la cuisse opposée ; frappe sèche vers l'arrière
            t = (f + o - .76) * 2 * math.pi; w = math.cos(t + .22 * math.sin(t)); w2 = .5 + .5 * math.cos(t - .35); lo, hi = a["bras"]; q["bf" + s] = (lo + hi) / 2 + (hi - lo) / 2 * w; q["bc" + s] = a["coude"][0] + (a["coude"][1] - a["coude"][0]) * w2; q["ba" + s] = a["ecart"][0] + (a["ecart"][1] - a["ecart"][0]) * (.5 - .5 * w); q["bv" + s] = -6 - 12 * (.5 + .5 * w); q["bd" + s] = 1.5; q["bp" + s] = 12; q["bw" + s] = 4; q["ep" + s] = -2; q["epf" + s] = -4 * w
        w = math.cos((f - .80) * 2 * math.pi); q["lac"] = a["lac"] * w; q["dosy"] = -a["lac"] * 2.1 * w; q["couy"] = a["lac"] * 1.1 * w; z = math.cos((f - ap * .5) * 2 * math.pi); q["rou"] = -a["rou"] * z; q["dosr"] = a["rou"] * 1.2 * z; q["teter"] = -a["rou"] * .2 * z; q["cou"] = -(a["dos"] + tan) * .80 - 2; q["x"] = .010 * z
        u = f % .5; y = hanche(u) if u <= ap else a["H"][2] + (a["H"][0] - a["H"][2]) * (u - ap) / (.5 - ap) + 4 * mont * ((u - ap) / (.5 - ap)) * (1 - (u - ap) / (.5 - ap)); q["y"] = y - P0["thigh_r"][1]; b_ = bas(points(resoudre(q), P0["pelvis"] + np.array([q["x"], q["y"], 0]))); q["y"] += -b_ if u <= ap else max(0., -b_); P.append(q)
    y = np.array([q["y"] for q in P[:-1]]); y = (np.roll(y, 1) + 2 * y + np.roll(y, -1)) / 4
    for i, q in enumerate(P): q["y"] = float(y[i % N])
    r = sortir(P); r["vitesse"] = a["v"]; FPS = 30; X = [points(resoudre(q), P0["pelvis"] + np.array([q["x"], q["y"], 0])) for q in P]; g_ = [-(X[i + 1]["plante_r"][2] - X[i]["plante_r"][2]) * 60 for i in range(1, int(ap * N) - 1)]
    print(n, "allonge manquante %.3f" % tend, "pied d'appui", [round(v, 1) for v in g_], "bassin %.3f" % (y.max() - y.min()), "enfoncement %.3f" % min(bas(x) for x in X)); return r
C = {}
for n in ("walk", "run", "sprint", "walk_i"): C[n] = locomotion(n)
for n in COURSE: C[n] = course(n)
C["walk_rifle"] = locomotion("walk", True); C["run_rifle"] = locomotion("run", True)
C["idle"] = variantes(FIER, [{}, dict(lac=-3, rou=1.6, x=.016, jhl=2, jkl=3, couy=-9, dosy=1), dict(lac=-7, rou=-1.4, x=-.014, jkr=7, jhr=0, couy=12, bcr=30, bdr=.55)], 9.6, 1.)
C["garde"] = variantes(GARDE, [{}, dict(tan=8, x=.02, jkl=41, jkr=26, bcl=58, couy=4), dict(tan=5, x=-.02, jkl=32, jkr=35, bcr=66, bfl=38)], 4.8, .7)
C["plane"] = variantes(PLANE, [{}, dict(jhl=32, jkl=58, jhr=4, jkr=20, bal=47, bfl=4, rou=2.5, y=.03, dos=-7), dict(jhl=17, jkl=36, jhr=-6, jkr=26, bar=45, bfr=18, rou=-2.5, y=-.02, bcr=22)], 5.4, .8, False)
# Vol debout : torse fier, un genou monté, l'autre jambe tendue derrière, bras écartés vers l'arrière. C'est l'allure normale ; il ne s'allonge qu'une fois lancé.
DEBOUT = pose(tan=9, dos=-13, cou=2, bfl=-20, bfr=-13, bal=27, bar=24, bcl=16, bcr=26, bvl=20, bvr=16, bpl=14, bpr=14, bwl=14, bwr=8, bdl=.22, bdr=.34, epl=-2, epr=-2, epfl=-8, epfr=-8, jhl=40, jkl=74, jcl=-32, jal=5, jtl=8, jol=-8, jhr=-13, jkr=13, jcr=-42, jar=4, jtr=8, jor=-10)
C["debout"] = variantes(DEBOUT, [{}, dict(jhl=45, jkl=82, jhr=-9, jkr=18, bal=32, bfl=-15, rou=2, dos=-11), dict(jhl=35, jkl=66, jhr=-16, jkr=9, bar=29, bfr=-18, rou=-2, dos=-15)], 3.8, .7, False)
RECUL = pose(tan=-9, dos=6, cou=6, bfl=34, bfr=26, bal=42, bar=46, bcl=34, bcr=30, bpl=20, bpr=20, bwl=26, bwr=28, bdl=.12, bdr=.12, jhl=46, jkl=52, jcl=-24, jal=6, jtl=8, jhr=20, jkr=34, jcr=-34, jar=6, jtr=10)
C["recul"] = variantes(RECUL, [{}, dict(jhl=40, jkl=60, jhr=26, bal=48), dict(jhl=50, jkl=46, jhr=15, bar=40)], 3.2, .7, False)
C["frein"] = cles([(0, DEBOUT), (.16, g(RECUL, tan=-22, dos=2, cou=12, bfl=46, bfr=40, bal=58, bar=62, bcl=24, bcr=22, jhl=62, jkl=48, jhr=38, jkr=40), "out"), (.40, g(RECUL, tan=-15, jhl=52, jkl=56), "s"), (.95, PLANE, "s")], sol=False)
C["file"] = variantes(FILE, [{}, dict(jhl=-4, jkl=10, jhr=5, jkr=20, bal=24, bfr=-18, rou=2), dict(jhl=8, jkl=24, jkr=6, bar=26, bfl=-22, rou=-2)], 2.4, .4, False)
REGNE = pose(dos=-7, cou=9, bfl=-10, bal=24, bcl=22, bvl=20, bdl=.30, bwl=14, bfr=16, bar=20, bcr=78, bvr=10, bpr=125, bwr=-14, bdr=.46, epl=-2, epr=2, jal=9, jar=9, jtl=16, jtr=20, jhl=8, jkl=9, jcl=2, jhr=-5, jkr=4, jcr=8, lac=-12, dosy=8, couy=6)
C["regne"] = variantes(REGNE, [{}, dict(bcr=86, bdr=.62, bwr=-8, x=.012, rou=1.2, couy=0), dict(bcr=70, bdr=.34, bfr=20, x=-.012, rou=-1.0, couy=10, bdl=.42)], 6.4, 1.)
FONCE = pose(tan=78, dos=-9, cou=-56, bfr=170, bar=3, bcr=5, bdr=1., bpr=30, epr=12, epfr=6, bfl=-16, bal=13, bcl=14, bdl=.95, bpl=40, jhl=1, jkl=6, jcl=-42, jal=2, jhr=22, jkr=52, jcr=-34, jar=2, dosr=5)
C["fonce"] = variantes(FONCE, [{}, dict(jhr=16, jkr=42, rou=3, bfr=173), dict(jhr=26, jkr=58, rou=-3, bal=16)], 1.6, .3, False)
C["chute"] = variantes(pose(tan=8, dos=10, cou=-14, bfl=50, bfr=38, bal=58, bar=64, bcl=38, bcr=44, bdl=.1, bdr=.1, bwl=18, bwr=18, jhl=40, jkl=62, jcl=-18, jhr=14, jkr=44, jcr=-22, jal=9, jar=9), [{}, dict(jhl=32, jkl=50, jhr=24, jkr=58, bfl=38, bfr=52), dict(jhl=46, jkl=70, bal=66)], 1.4, .3, False)
SAUT0 = pose(tan=14, dos=18, cou=-14, bfl=-42, bfr=-42, bal=16, bar=16, bcl=26, bcr=26, jhl=58, jkl=82, jcl=26, jhr=58, jkr=82, jcr=26, bdl=.6, bdr=.6)
SAUT1 = pose(tan=2, dos=-8, cou=10, bfl=128, bfr=120, bal=22, bar=24, bcl=26, bcr=30, jhl=-6, jkl=6, jcl=-36, jhr=-10, jkr=10, jcr=-38, jol=20, jor=20, bdl=.15, bdr=.15)
C["saut"] = cles([(0, SAUT0), (.10, SAUT1, "out"), (.42, pose(tan=4, dos=2, bfl=72, bfr=60, bal=44, bar=50, bcl=34, bcr=38, jhl=52, jkl=84, jcl=-10, jhr=10, jkr=48, jcr=-24), "s")], sol=False)
# Envol : il se ramasse, le sol cède, il monte bras ouverts vers le bas, menton haut, puis un genou se lève.
RAMASSE = pose(tan=24, dos=24, cou=-26, bfl=-34, bfr=-30, bal=30, bar=32, bcl=30, bcr=34, bdl=.9, bdr=.9, jhl=76, jkl=100, jcl=26, jhr=52, jkr=96, jcr=34, jal=12, jar=12, jtl=16, jtr=14)
TENDU = pose(tan=3, dos=-16, cou=-14, bfl=-24, bfr=-24, bal=20, bar=20, bcl=8, bcr=8, bvl=20, bvr=20, bpl=-30, bpr=-30, bwl=34, bwr=34, bdl=.05, bdr=.05, epl=-4, epr=-4, jhl=-4, jkl=6, jcl=-44, jol=16, jhr=-10, jkr=5, jcr=-46, jor=16)
C["envol"] = cles([(0, g(GARDE, dos=12)), (.13, RAMASSE, "s"), (.23, TENDU, "out"), (.62, g(TENDU, bal=26, bar=24, jhl=14, jkl=34, dos=-18), "s"), (1.15, DEBOUT, "s")], sol=False)
FREINE = pose(tan=-9, dos=12, cou=2, bfl=26, bfr=-16, bal=34, bar=34, bcl=36, bcr=36, bdl=.25, bdr=.3, jhl=31, jkl=26, jcl=6, jal=8, jtl=14, jhr=2, jkr=54, jcr=34, jar=9, jtr=22, lac=-18, dosy=14, couy=6)
C["freine"] = cles([(0, pose(tan=6, dos=8, jhl=38, jkl=20, jcl=6, jhr=-14, jkr=40, jcr=20, bfl=-20, bfr=26, bcl=50, bcr=70, bal=20, bar=20)), (.14, FREINE, "out"), (.32, g(FREINE, tan=-3, jhl=26, jkl=30, jkr=46), "s"), (.74, FIER, "s")])
HEROS = pose(tan=34, dos=20, cou=-34, bfl=-46, bfr=66, bal=34, bar=6, bcl=8, bcr=12, bdl=.1, bdr=1., bpr=40, bwl=-20, jhl=100, jkl=122, jcl=30, jal=20, jtl=24, jhr=22, jkr=118, jcr=-22, jor=52, jar=10, jtr=8, lac=10, dosy=-16, couy=10)
C["atterrit"] = cles([(0, pose(tan=10, jhl=50, jkl=56, jcl=8, jhr=36, jkr=48, jcr=6, bfl=20, bfr=30, bal=62, bar=62, bcl=24, bcr=24)), (.12, HEROS, "out"), (.52, g(HEROS, tan=36, dos=23, cou=-40), "s"), (1.05, FIER, "s")])
C["recoit"] = cles([(0, pose(jhl=26, jkl=34, jcl=6, jhr=18, jkr=30, jcr=10, bal=40, bar=40)), (.10, pose(tan=18, dos=22, cou=-16, bfl=22, bfr=18, bal=46, bar=48, bcl=40, bcr=42, jhl=66, jkl=88, jcl=24, jhr=56, jkr=82, jcr=28, jal=10, jar=10), "out"), (.46, FIER, "s")])
# --- Pouvoirs (haut du corps mêlé à la marche ; corps entier à l'arrêt)
def geste(n, K, **k): C[n] = cles(K, **k)
HALTE = g(GARDE, bfr=88, bar=8, bcr=8, bvr=0, bpr=0, bwr=66, bdr=.02, bfl=-22, bal=34, bcl=46, bdl=.55, dosy=26, lac=-24, couy=-6, epfr=14, dos=6)
geste("halte", [(0, g(GARDE, bfr=40, bcr=104, bwr=30, dosy=-8)), (.13, HALTE, "out"), (.55, g(HALTE, bfr=90), "l")]); C["halte_tient"] = variantes(HALTE, [{}, dict(bfr=91, bwr=62, bdr=.08, tan=7), dict(bfr=86, bar=5, bdr=0., dos=8)], 1.8, .5)
MONTE0 = g(GARDE, tan=16, dos=20, cou=-6, bfl=22, bfr=22, bal=20, bar=20, bcl=30, bcr=30, bpl=150, bpr=150, bdl=.35, bdr=.35, jhl=52, jkl=66, jhr=20, jkr=54, jcr=34)
LEVE = pose(dos=-16, cou=-4, bfl=128, bfr=134, bal=30, bar=32, bcl=36, bcr=32, bpl=120, bpr=120, bwl=26, bwr=26, bdl=.28, bdr=.32, jhl=12, jkl=12, jhr=-10, jkr=6, jcr=14, jal=9, jar=9, jtl=12, jtr=18, epl=9, epr=9, lac=-10)
geste("leve", [(0, g(GARDE)), (.18, MONTE0, "s"), (.74, LEVE, "s"), (1.1, g(LEVE, dos=-18, bfl=132, bfr=138), "s")]); C["leve_tient"] = variantes(LEVE, [{}, dict(bcl=42, bfl=123, dos=-14, bdl=.42), dict(bcr=40, bfr=128, dos=-18, bdr=.45)], 2.4, .7)
TIENT = g(GARDE, bfr=84, bar=14, bcr=30, bpr=120, bwr=18, bdr=.38, bfl=52, bal=30, bcl=54, bpl=110, bdl=.4, bwl=14, dos=2, dosy=10, tan=3)
geste("tient", [(0, g(GARDE, bfr=30, bcr=40, bpr=100, bdr=.1)), (.28, TIENT, "out")]); C["tient_boucle"] = variantes(TIENT, [{}, dict(bfr=90, bcr=24, bfl=58, bdr=.5), dict(bfr=79, bcr=36, bfl=47, bdl=.5)], 2.2, .6)
ARME_R = g(GARDE, bfr=70, bar=74, bcr=96, bvr=-30, bdr=.5, dosy=-46, lac=-18, bfl=70, bal=10, bcl=30, dos=-6, couy=36)
JET_R = g(GARDE, bfr=92, bar=-14, bcr=6, bwr=20, bdr=.04, dosy=38, lac=16, bfl=-34, bal=30, bcl=60, dos=20, tan=12, couy=-26, jhl=48, jkl=46, jhr=-16, jkr=16, jcr=34, epfr=18)
geste("lance_r", [(0, g(GARDE)), (.13, ARME_R, "s"), (.25, JET_R, "in"), (.42, g(JET_R, bfr=70, bar=-26, dosy=44), "out"), (.72, GARDE, "s")])
JET_L = g(GARDE, bfl=92, bal=-14, bcl=6, bwl=20, bdl=.04, dosy=-38, bfr=-30, bar=30, bcr=60, dos=18, tan=10, couy=26, epfl=18); geste("lance_l", [(0, g(GARDE)), (.13, g(GARDE, bfl=70, bal=74, bcl=96, dosy=46, dos=-6, couy=-36, bfr=70), "s"), (.25, JET_L, "in"), (.42, g(JET_L, bal=-26), "out"), (.72, GARDE, "s")])
for s, o, y in (("r", "l", 1), ("l", "r", -1)): # salve rapide : revers de la main
    A = g(GARDE, **{"bf" + s: 62, "ba" + s: 34, "bc" + s: 78, "bw" + s: -30, "bd" + s: .5, "dosy": -16 * y}); Z = g(GARDE, **{"bf" + s: 88, "ba" + s: 2, "bc" + s: 6, "bw" + s: 34, "bd" + s: .04, "bf" + o: 40, "bc" + o: 84, "ba" + o: 30, "dosy": 26 * y, "epf" + s: 12, "couy": -12 * y}); geste("tir_" + s, [(0, A), (.07, Z, "out"), (.17, Z, "l"), (.34, g(GARDE, **{"bf" + s: 60, "bc" + s: 60}), "s")])
CROIX = g(GARDE, bfl=66, bfr=62, bal=-34, bar=-32, bcl=96, bcr=100, bdl=.95, bdr=.95, dos=24, tan=12, cou=6, jhl=56, jkl=70, jkr=60, jhr=16, jcr=38)
ECLATE = pose(dos=-20, cou=-10, bfl=38, bfr=42, bal=88, bar=88, bcl=6, bcr=6, bwl=30, bwr=30, bdl=0., bdr=0., bvl=30, bvr=30, jhl=22, jkl=22, jhr=-14, jkr=12, jcr=22, jal=12, jar=13, epl=6, epr=6, mach=14)
geste("onde", [(0, GARDE), (.20, CROIX, "s"), (.30, ECLATE, "out"), (.62, g(ECLATE, dos=-22, bal=94, bar=94), "l"), (.98, GARDE, "s")])
OUVRE = g(GARDE, bfl=82, bfr=82, bal=46, bar=46, bcl=30, bcr=30, bdl=.12, bdr=.12, bpl=20, bpr=20, bwl=20, bwr=20, dos=-2); SERRE = g(GARDE, bfl=78, bfr=78, bal=-14, bar=-14, bcl=62, bcr=62, bdl=1., bdr=1., bwl=-14, bwr=-14, dos=18, tan=9, cou=-10, mach=10, epfl=12, epfr=12)
geste("ecrase", [(0, GARDE), (.18, OUVRE, "out"), (.34, g(OUVRE, bal=52, bar=52, bdl=.3, bdr=.3), "l"), (.62, SERRE, "in"), (.86, g(SERRE, bcl=70, bcr=70, dos=21), "out"), (1.15, GARDE, "s")])
AGRIPPE = g(GARDE, bfl=86, bfr=86, bal=-6, bar=-6, bcl=26, bcr=26, bdl=.7, bdr=.7, bpl=50, bpr=50, dos=10); DECHIRE = g(GARDE, bfl=60, bfr=60, bal=80, bar=80, bcl=52, bcr=52, bvl=34, bvr=34, bdl=1., bdr=1., dos=-18, cou=-2, mach=16, tan=0, epl=8, epr=8, bwl=-20, bwr=-20)
geste("dechire", [(0, GARDE), (.18, AGRIPPE, "out"), (.44, g(AGRIPPE, bcl=36, bcr=36, dos=16, bdl=.95, bdr=.95), "s"), (.62, DECHIRE, "in"), (.95, g(DECHIRE, dos=-21, bal=86, bar=86), "out"), (1.25, GARDE, "s")])
HAUT = pose(dos=-20, cou=-8, bfl=168, bfr=172, bal=12, bar=12, bcl=24, bcr=20, bdl=.85, bdr=.85, jhl=6, jkl=10, jhr=-8, jkr=6, epl=14, epr=14); ABAT = g(GARDE, tan=26, dos=30, cou=-26, bfl=44, bfr=44, bal=16, bar=16, bcl=10, bcr=10, bdl=.3, bdr=.3, bwl=30, bwr=30, jhl=72, jkl=92, jhr=26, jkr=76, jcr=36, mach=16)
geste("abat", [(0, GARDE), (.16, MONTE0, "s"), (.62, HAUT, "s"), (.98, g(HAUT, dos=-24), "s"), (1.14, ABAT, "in"), (1.45, g(ABAT, dos=33), "out"), (1.9, GARDE, "s")])
geste("appelle", [(0, GARDE), (.4, g(LEVE, bfr=168, bcr=12, bdr=.2, bpr=0, bfl=30, bcl=40, bal=40, cou=-30, dos=-14), "s"), (1.5, g(LEVE, bfr=174, bcr=8, bdr=.45, bpr=0, bfl=26, bcl=36, bal=44, cou=-34, dos=-18), "s"), (1.68, g(ABAT, bfl=-10, bal=36, bcl=40), "in"), (2.05, ABAT, "out"), (2.5, GARDE, "s")])
geste("jaillit", [(0, GARDE), (.20, g(MONTE0, bdl=1., bdr=1., tan=22, dos=28), "s"), (.36, g(LEVE, bdl=1., bdr=1., bcl=62, bcr=62, bfl=104, bfr=108, dos=-14), "in"), (.66, g(LEVE, bdl=1., bdr=1., bcl=56, bcr=56, bfl=110, bfr=114), "out"), (1.0, GARDE, "s")])
ROI = g(PLANE, dos=-18, cou=-10, bfl=34, bfr=34, bal=78, bar=78, bcl=20, bcr=20, bpl=140, bpr=140, bwl=10, bwr=10, bdl=.2, bdr=.2, epl=4, epr=4); C["souverain"] = variantes(ROI, [{}, dict(bal=86, bfl=42, bcr=28, dos=-22), dict(bar=86, bfr=42, bcl=28, y=.04)], 3.6, .7, False)
geste("dash", [(0, g(GARDE, tan=20)), (.08, pose(tan=48, dos=6, cou=-36, bfl=-52, bfr=-48, bal=24, bar=26, bcl=12, bcr=12, bdl=.3, bdr=.3, jhl=62, jkl=70, jcl=-10, jhr=-24, jkr=24, jcr=-30), "out"), (.26, pose(tan=44, dos=4, cou=-34, bfl=-56, bfr=-52, bal=28, bar=30, bcl=10, bcr=10, jhl=56, jkl=64, jcl=-12, jhr=-26, jkr=28, jcr=-30), "l"), (.42, GARDE, "s")], sol=False)
geste("touche_a", [(0, GARDE), (.06, g(GARDE, dos=-14, dosy=-30, cou=-16, couy=20, tan=-4, bal=44, bar=50, jhr=-12, jkr=20), "out"), (.34, GARDE, "s")]); geste("touche_b", [(0, GARDE), (.06, g(GARDE, dos=26, dosy=24, cou=20, couy=-18, tan=12, bfl=52, bcl=88, bcr=84), "out"), (.34, GARDE, "s")])
# --- Subir le magnétisme : soulevé par son armure, jambes battantes
S1 = pose(tan=-12, dos=-16, cou=-16, bfl=58, bfr=70, bal=44, bar=36, bcl=106, bcr=112, bdl=.6, bdr=.6, jhl=46, jkl=66, jcl=-22, jhr=-14, jkr=34, jcr=-30, mach=16, y=.0); C["souleve"] = cles([(0, S1), (.32, g(S1, jhl=-8, jkl=28, jhr=52, jkr=74, bfl=74, bfr=52, dosy=14, rou=6), "s"), (.62, g(S1, jhl=30, jkl=84, jhr=10, jkr=20, bal=70, bcl=60, dosy=-10, rou=-5), "s"), (.98, g(S1, jhl=0, jkl=20, jhr=44, jkr=80, bar=72, bcr=58, dosy=8), "s"), (1.3, S1, "s")], True, False)
V1 = pose(tan=-30, dos=-24, cou=-22, bfl=94, bfr=104, bal=52, bar=58, bcl=28, bcr=22, bdl=.1, bdr=.1, jhl=48, jkl=40, jcl=-16, jhr=22, jkr=56, jcr=-20, mach=20); C["projete"] = cles([(0, V1), (.3, g(V1, bfl=130, bfr=74, jhl=24, jhr=52), "s"), (.6, V1, "s")], True, False)
AT = pose(tan=80, dos=6, cou=-26, y=-.82, bfl=128, bfr=112, bal=24, bar=36, bcl=62, bcr=76, jhl=14, jkl=20, jcl=-40, jhr=30, jkr=62, jcr=-34); geste("releve", [(0, AT), (.45, pose(tan=52, dos=22, cou=-24, bfl=62, bfr=66, bal=16, bar=18, bcl=24, bcr=20, bwl=50, bwr=50, jhl=92, jkl=118, jcl=16, jhr=34, jkr=110, jcr=-26, jor=40), "s"), (.95, HEROS, "s"), (1.6, FIER, "s")])
# --- Jeu d'acteur (film)
GENOU = pose(tan=8, dos=26, cou=24, bfl=20, bfr=26, bal=10, bar=12, bcl=40, bcr=44, bdl=.3, bdr=.3, jhl=8, jkl=112, jcl=-26, jol=50, jhr=10, jkr=114, jcr=-26, jor=50, jal=8, jar=9); C["genou"] = variantes(GENOU, [{}, dict(dos=30, cou=28), dict(dos=23, cou=18, bcl=46)], 5., .9)
C["genou_cri"] = cles([(0, GENOU), (.5, g(GENOU, dos=32, cou=22, bdl=1., bdr=1., bcl=70, bcr=70), "s"), (.95, g(GENOU, tan=-4, dos=-24, cou=-26, bfl=36, bfr=36, bal=66, bar=66, bcl=52, bcr=52, bdl=1., bdr=1., mach=26, epl=8, epr=8), "in"), (2.6, g(GENOU, tan=-5, dos=-28, cou=-30, bfl=42, bfr=42, bal=74, bar=74, bcl=44, bcr=44, bdl=.3, bdr=.3, mach=28), "out"), (3.6, GENOU, "s")])
C["tend"] = variantes(pose(tan=8, dos=12, cou=-8, bfr=94, bar=2, bcr=12, bwr=0, bdr=.08, epfr=22, dosy=22, bfl=14, bcl=40, bal=22, jhl=34, jkl=28, jhr=-16, jkr=16, jcr=30, lac=8), [{}, dict(bfr=98, bdr=.0, tan=10), dict(bfr=91, bdr=.16)], 1.6, .8)
C["retenu"] = variantes(pose(tan=20, dos=2, cou=-14, bfl=-38, bfr=96, bal=40, bar=6, bcl=18, bcr=14, bdr=.05, bdl=.6, dosy=30, jhl=44, jkl=40, jhr=-8, jkr=36, jcr=40, mach=18), [dict(), dict(tan=26, bfr=104, dosy=36, jkl=52), dict(tan=14, bfr=90, dosy=22, jkr=48)], 1.2, 1.)
C["protege"] = variantes(pose(tan=14, dos=30, cou=22, bfl=72, bfr=70, bal=-10, bar=-8, bcl=88, bcr=92, bdl=.4, bdr=.4, jhl=40, jkl=52, jhr=22, jkr=46, jcr=22), [{}, dict(dos=34, cou=26)], 2.6, 1.)
json.dump(dict(bones=B, clips=C), open(sys.argv[1], "w")); print(len(C), "animations ;", {n: C[n]["vitesse"] for n in C if "vitesse" in C[n]})
