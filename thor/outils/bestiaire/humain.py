"""Corps MakeHuman (CC0) pour le bestiaire : chargement, squelette français, poids, chair décharnée sculptée, coques de vêtements, mèches mouillées."""
from moteur import *
import gzip
MH = os.environ["ISKAR_NPM"] + "/ara3d-data/package/assets/"
def paquet(f):
    b = gzip.open(MH + f).read(); n = int.from_bytes(b[4:8], "little"); d = json.loads(b[8:8 + n].decode().rstrip("\0 ")); o = 8 + n; r = {}
    for a in d["arrays"]: t = dict(Uint32Array="<u4", Float32Array="<f4", Uint8Array="u1", Uint16Array="<u2", Int32Array="<i4", Int16Array="<i2")[a["type"]]; r[a["name"]] = np.frombuffer(b, t, a["length"], o + a["offset"])
    return d["meta"], r
CENTRE = ["bassin", "dos1", "dos2", "dos3", "cou", "tete", "machoire"]; COTE = ["clav", "bras", "avant", "main", "doigtsa", "doigtsb", "pouce", "cuisse", "tibia", "pied", "orteil"]
PAR = dict(bassin="", dos1="bassin", dos2="dos1", dos3="dos2", cou="dos3", tete="cou", machoire="tete", clav="dos3", bras="clav", avant="bras", main="avant", doigtsa="main", doigtsb="doigtsa", pouce="main", cuisse="bassin", tibia="cuisse", pied="tibia", orteil="pied")
def _os(n, detail=False):
    """Os du squelette complet de MakeHuman -> os du jeu."""
    s = {"L": "_g", "R": "_d"}.get(n[-1], "") if n[-2:-1] == "." else ""; k = n[:-2] if s else n
    if k.startswith("finger"):
        f, j = int(k[6]), int(k[8])
        if f == 1: return "pouce" + s
        return ("d%d%s" % (f, "abb"[j - 1]) if detail else "doigtsa" if j == 1 else "doigtsb") + s
    for a, b in (("metacarpal", "main"), ("wrist", "main"), ("upperarm", "bras"), ("lowerarm", "avant"), ("clavicle", "clav"), ("shoulder", "clav"), ("upperleg", "cuisse"), ("lowerleg", "tibia"), ("foot", "pied"), ("toe", "orteil")):
        if k.startswith(a): return b + s
    if k.startswith("breast"): return "dos3"
    if k in ("root", "pelvis", "spine05"): return "bassin"
    if k.startswith("spine"): return {"4": "dos1", "3": "dos2", "2": "dos2", "1": "dos3"}[k[-1]]
    if k.startswith("neck"): return "cou"
    if k in ("jaw", "special04", "oris01", "oris07") or k.startswith("tongue"): return "machoire"
    return "tete"
def _facteurs(m):
    d = dict(gender=.5, age=.5, muscle=.5, weight=.5, proportions=.5, height=.5, race=dict(caucasian=1.)); d.update(m); f = {}; f["male"] = d["gender"]; f["female"] = 1 - d["gender"]; a = d["age"]; f["old"] = max(0, 2 * a - 1); f["child"] = max(0, min(1, (.5 - a) / .3125)); f["baby"] = 0.; f["young"] = 1 - f["old"] - f["child"]
    for k, u, v, w in (("muscle", "minmuscle", "averagemuscle", "maxmuscle"), ("weight", "minweight", "averageweight", "maxweight")): x = d[k]; f[w] = max(0, 2 * x - 1); f[u] = max(0, 1 - 2 * x); f[v] = 1 - f[w] - f[u]
    f["maxheight"], f["minheight"] = max(0, 2 * d["height"] - 1), max(0, 1 - 2 * d["height"]); f["idealproportions"], f["uncommonproportions"] = max(0, 2 * d["proportions"] - 1), max(0, 1 - 2 * d["proportions"]); f["universal"] = 1.
    for r in ("caucasian", "asian", "african"): f[r] = d["race"].get(r, 0.)
    return f
_mh = {}
def charger(macro, cibles, h, detail=False):
    """Corps MakeHuman aux proportions demandées, en mètres, repère Godot. cibles : {"nose/nose-hump-incr": .4} ; un nom sans côté s'applique aux deux."""
    if not _mh: _mh["b"], _mh["t"] = paquet("base.pack"), paquet("targets.pack")
    (mb, b), (mt, t) = _mh["b"], _mh["t"]; V = b["positions"].reshape(-1, 3).astype(np.float64).copy(); f = _facteurs(macro)
    def appliquer(n, w):
        o, k, e = mt["targets"][n]; i = t["idx"][o:o + k]; D = np.stack([(t[c + "lo"][o:o + k].astype(np.int32) | t[c + "hi"][o:o + k].astype(np.int32) << 8).astype(np.uint16).astype(np.int16) for c in "xyz"], 1) * e; V[i] += D * w
    for n in mt["targets"]:
        if n.startswith("macrodetails"):
            w = 1.
            for p in n.split("/")[-1].split("-"): w *= f.get(p, 0.)
            if w > 1e-4: appliquer(n, w)
    for n, w in cibles.items():
        g = [n] if n in mt["targets"] else [n.replace("/", "/%s-" % s) for s in "lr"]
        for x in g: appliquer(x, w)
    F = b["faceVerts"].reshape(-1, 4).astype(int); u = np.unique(F); corps = u; lo = V[corps, 1].min(); k = h / np.ptp(V[corps, 1]); V[:, 1] -= lo; V *= k
    L = CENTRE + [x + "_" + s for s in "gd" for x in (COTE if not detail else COTE[:4] + ["d%d%s" % (i, j) for i in (2, 3, 4, 5) for j in "ab"] + COTE[6:])]; W = np.zeros((len(V), len(L))); R = np.repeat(np.arange(len(V)), np.diff(b["wOff"])); I = np.array([L.index(_os(x["name"], detail)) for x in mb["bones"]]); np.add.at(W, (R, I[b["wBone"]]), b["wVal"]); W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    J = {x["name"]: (V[mb["joints"][x["head"]]].mean(0), V[mb["joints"][x["tail"]]].mean(0)) for x in mb["bones"]}; H, T = {}, {}
    H["bassin"] = J["spine05"][0]; T["bassin"] = J["spine04"][0]
    for a, c, d in (("dos1", "spine04", "spine04"), ("dos2", "spine03", "spine02"), ("dos3", "spine01", "spine01"), ("cou", "neck01", "neck03"), ("tete", "head", "head"), ("machoire", "jaw", "jaw")): H[a], T[a] = J[c][0], J[d][1]
    for s, S in (("g", ".L"), ("d", ".R")):
        for a, c, d in (("clav", "clavicle", "shoulder01"), ("bras", "upperarm01", "upperarm02"), ("avant", "lowerarm01", "lowerarm02"), ("pouce", "finger1-1", "finger1-3"), ("cuisse", "upperleg01", "upperleg02"), ("tibia", "lowerleg01", "lowerleg02")): H[a + "_" + s], T[a + "_" + s] = J[c + S][0], J[d + S][1]
        m = lambda j, q: np.mean([J["finger%d-%d" % (i, j) + S][q] for i in (2, 3, 4, 5)], 0); H["main_" + s] = J["wrist" + S][0]; T["main_" + s] = m(1, 0); H["doigtsa_" + s], T["doigtsa_" + s] = m(1, 0), m(1, 1); H["doigtsb_" + s], T["doigtsb_" + s] = m(2, 0), m(3, 1)
        for i in (2, 3, 4, 5): H["d%da_" % i + s], T["d%da_" % i + s] = J["finger%d-1" % i + S]; H["d%db_" % i + s], T["d%db_" % i + s] = J["finger%d-2" % i + S][0], J["finger%d-3" % i + S][1]
        H["pied_" + s] = J["foot" + S][0]; T["pied_" + s] = J["toe2-1" + S][0]; H["orteil_" + s] = np.mean([J["toe%d-1" % i + S][0] for i in (1, 2, 3, 4)], 0); T["orteil_" + s] = J["toe2-3" + S][1]
    def pere(n):
        a, s = (n[:-2], n[-2:]) if n[-2:] in ("_g", "_d") else (n, "")
        if a[0] == "d" and a[1:2].isdigit(): return ("main" if a[2] == "a" else a[:2] + "a") + s
        p = PAR[a]; return p + s if p in COTE else p
    m = np.full(len(V), -1); m[u] = np.arange(len(u)); ef = lambda S: J["eye" + S][0]
    return dict(corps=dict(V=V[u], F=m[F].tolist(), T=m[np.concatenate([F[:, [0, 1, 2]], F[:, [0, 2, 3]]])], ix=u), V=V, W=W, noms=L, head=H, tail=T, par={n: pere(n) for n in L}, oeil=ef(".L"), J=J, h=h, k=k)
def objet(c, f):
    """Pièce MakeHuman (dents, cheveux...) ajustée au corps : Mail + poids + uv."""
    m, a = paquet("proxies/" + f + ".pack"); V = c["V"]; R = a["refs"].reshape(-1, 3).astype(int); w = a["weights"].reshape(-1, 3); o = a["offsets"].reshape(-1, 3); s = [abs(V[q[0]][i] - V[q[1]][i]) / q[2] for i, q in enumerate(m["scale"])]; P = (V[R] * w[..., None]).sum(1) + o * s; W = (c["W"][R] * np.abs(w)[..., None]).sum(1); W /= np.maximum(W.sum(1, keepdims=True), 1e-9); T = []; i = 0; fv = a["faceVerts"].astype(int)
    for n in a["faceSizes"].astype(int).tolist():
        for j in range(1, n - 1): T.append((fv[i], fv[i + j], fv[i + j + 1]))
        i += n
    return Mail(P, np.array(T)), W
def quads(p, n):
    """Subdivise n fois un maillage en quads, avec normales lissées ; renvoie Mail."""
    bpy = bpy_(); me = bpy.data.meshes.new("q"); me.from_pydata(B(p["V"]).tolist(), [], p["F"]); ob = bpy.data.objects.new("q", me); bpy.context.scene.collection.objects.link(ob); s = ob.modifiers.new("s", "SUBSURF"); s.levels = n; o = de_bpy(ob); bpy.data.objects.remove(ob, do_unlink=True); return o
def squelette(c):
    o = Os()
    for n in c["noms"]: o(n, c["par"][n], c["head"][n], c["tail"][n])
    return o
def membres(o, paume=None, H=1.8, c=None):
    L = []
    for s in "gd":
        d = norm(o["main_" + s][2] - o["main_" + s][1]); sg = 1 if s == "g" else -1
        if paume is not None: p = np.asarray(paume, float) * [sg, 1, 1]
        else: p = np.cross(d, c["head"]["d2a_" + s] - c["head"]["d5a_" + s]); p = p * (-sg * np.sign(p[0]))
        p = norm(p - d * (p @ d)); cx = np.cross(d, p)
        L.append(dict(type="bras", n="b" + s, os=[x + "_" + s for x in ("clav", "bras", "avant", "main", "doigtsa", "doigtsb", "pouce")], paume=p, doigts={"doigtsa_" + s: (cx, 78.), "doigtsb_" + s: (cx, 88.), "pouce_" + s: (norm(np.cross(d, p) * .3 + d * sg * -.0 + np.cross(p, d) * -.2), 40.)}))
        a, t = o["pied_" + s][1], o["orteil_" + s][1]; L.append(dict(type="ik", n="j" + s, os=[x + "_" + s for x in ("cuisse", "tibia", "pied", "orteil")], orteil=True, pole=(.08 * sg, 0, 1), talon=(a[0], 0, a[2] - .045 * H / 1.8), pointe=(t[0], 0, t[2] + .02 * H / 1.8)))
    return L
PARTAGE = {"dos.x": {"dos1.x": .28, "dos2.x": .36, "dos3.x": .36}, "dos.y": {"dos1.y": .3, "dos2.y": .35, "dos3.y": .35}, "dos.z": {"dos1.z": .3, "dos2.z": .35, "dos3.z": .35}, "cou.x": {"cou.x": -.0}, "nuq.x": {"cou.x": .45, "tete.x": .55}, "nuq.y": {"cou.y": .45, "tete.y": .55}, "nuq.z": {"cou.z": .45, "tete.z": .55}}
PARTAGE.pop("cou.x")
SOUFFLE = (("dos.x", 1.2, 1, 0.), ("nuq.x", -1., 1, .1), ("nuq.y", 1.6, 1, .37), ("bg.ep", 1.4, 1, .05), ("bd.ep", 1.4, 1, .08), ("bg.bf", 1.2, 1, .3), ("bd.bf", 1.2, 1, .6), ("bg.bc", 2., 2, .2), ("bd.bc", 2., 2, .7), ("dos.y", 1.2, 1, .55))
def transport(P, V, W, k=4): k = max(k, 2); d, i = cKDTree(V).query(P, k=k, workers=2); w = 1 / (d + 1e-4) ** 2; w /= w.sum(1, keepdims=True); return np.einsum("ij,ijk->ik", w, W[i])
def abscisse(c, P, L):
    """Ligne brisée d'articulations (côté gauche, x en valeur absolue) : paramètre 0..n, distance."""
    Q = P.copy(); Q[:, 0] = np.abs(Q[:, 0]); best = np.full(len(P), 1e9); t = np.zeros(len(P))
    for i in range(len(L) - 1):
        u, d = seg(Q, L[i], L[i + 1]); k = d < best; best[k] = d[k]; t[k] = i + u[k]
    return t, best
def coque(m, champ, ep, lissage=8, rentre=True, bord=.0):
    """Vêtement : partie de m où champ < 0, écartée de ep, coupe nette sur l'isoligne, ourlet rentré jusqu'au corps."""
    q = couper(m, champ); N = q.normales(); V0 = q.V.copy(); V = V0 + N * (ep if np.isscalar(ep) else np.asarray(ep(V0))[:, None]); r = Mail(V, q.T, None, **q.at); r.lisser(lissage); d = r.V - V0; h = (d * N).sum(1); r.V += N * np.maximum(0, (ep if np.isscalar(ep) else ep(V0)) * .8 - h)[:, None]
    if rentre: r = ourler(r, V0, N, bord)
    return r
def ourler(r, V0, N, creux=0.):
    T = r.T; e = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]); s = set(map(tuple, e.tolist())); b = np.array([x for x in e.tolist() if (x[1], x[0]) not in s]).reshape(-1, 2)
    if not len(b): return r
    u, i = np.unique(b, return_inverse=True); i = i.reshape(-1, 2); n = len(r.V); V = np.concatenate([r.V, V0[u] - N[u] * creux]); a, c = b[:, 0], b[:, 1]; a2, c2 = n + i[:, 0], n + i[:, 1]; return Mail(V, np.concatenate([T, np.stack([c, a, a2], 1), np.stack([c, a2, c2], 1)]), None, **{k: np.concatenate([v, v[u]]) for k, v in r.at.items()})
def couper(m, champ):
    """Coupe exacte le long de champ = 0 (sommets ajoutés sur les arêtes)."""
    d = np.asarray(champ(m.V), float); d[np.abs(d) < 1e-7] = 1e-7; T = m.T; s = d[T] < 0; n = s.sum(1); V = [m.V]; at = {k: [v] for k, v in m.at.items()}; cnt = [len(m.V)]; memo = {}; out = [T[n == 3]]
    def mil(i, j):
        k = (min(i, j), max(i, j))
        if k not in memo: f = d[i] / (d[i] - d[j]); memo[k] = cnt[0]; cnt[0] += 1; V.append((m.V[i] + (m.V[j] - m.V[i]) * f)[None]); [at[q].append((v[i] + (v[j] - v[i]) * f)[None]) for q, v in m.at.items()]
        return memo[k]
    nv = []
    for t, z in zip(T[(n == 1) | (n == 2)], s[(n == 1) | (n == 2)]):
        k = int(np.argmax(z)) if z.sum() == 1 else int(np.argmin(z)); a, b, c = t[k], t[(k + 1) % 3], t[(k + 2) % 3]; p, q = mil(a, b), mil(a, c)
        if z.sum() == 1: nv.append((a, p, q))
        else: nv += [(p, b, c), (p, c, q)]
    if nv: out.append(np.array(nv))
    return Mail(np.concatenate(V), np.concatenate(out), None, **{k: np.concatenate(v) for k, v in at.items()}).compact()
def epaissir(m, e):
    """Donne de l'épaisseur à une nappe : envers + tranche."""
    N = m.normales(); r = Mail(m.V + N * e / 2, m.T, None, **m.at); o = ourler(r, m.V - N * e / 2, N); n = len(r.V); inv = Mail(m.V - N * e / 2, m.T[:, ::-1], None, **m.at); return unir([o, inv])
def meche(P, r, plat=.45, k=3, vers=None):
    """Mèche mouillée : tube effilé à k pans le long des points P, r rayons."""
    P = np.asarray(P, float); n = len(P); r = np.broadcast_to(r, n) if np.ndim(r) == 0 else np.asarray(r); d = norm(np.gradient(P, axis=0)); ref = np.asarray(vers if vers is not None else (0, 0, 1.), float); V, T = [], []
    for i in range(n - 1): u = norm(np.cross(d[i], ref)); w = np.cross(u, d[i]); V += [P[i] + r[i] * (math.cos(a) * u + plat * math.sin(a) * w) for a in np.arange(k) * 2 * math.pi / k + math.pi / 2]
    V.append(P[-1]); e = len(V) - 1
    for i in range(n - 2):
        for j in range(k): a, b = i * k + j, i * k + (j + 1) % k; T += [(a, b, b + k), (a, b + k, a + k)]
    for j in range(k): T.append(((n - 2) * k + j, (n - 2) * k + (j + 1) % k, e))
    V, T = np.array(V), np.array(T); x, y, z = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]; ax_ = P[np.clip(T.min(1) // k, 0, n - 1)] # peau tournée vers le dehors, quel que soit le sens de la courbe
    return Mail(V, T if (np.cross(y - x, z - x) * (x - ax_)).sum() > 0 else T[:, ::-1].copy())
def lisse_courbe(P, n):
    """Catmull-Rom centripète simplifié : n points le long d'une ligne de contrôle."""
    from scipy.interpolate import CubicSpline
    P = np.asarray(P, float); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1) ** .7)]; return CubicSpline(d, P, bc_type="natural")(np.linspace(0, d[-1], n))
def cuvette(c, av, rx_, ry_, prof, haut=(0, 1, 0), n=10, k=4):
    """Bol creux ouvert vers av : fond d'orbite, de nez, de gueule."""
    av = norm(np.asarray(av, float)); u = norm(np.cross(haut, av)); v = np.cross(av, u); V, T = [np.asarray(c, float) - av * prof], []
    for j in range(1, k + 1):
        t = j / k * math.pi / 2
        for i in range(n): a = 2 * math.pi * i / n; V.append(c + (u * math.cos(a) * rx_ + v * math.sin(a) * ry_) * math.sin(t) - av * prof * math.cos(t))
    for i in range(n): T.append((0, 1 + i, 1 + (i + 1) % n))
    for j in range(k - 1):
        for i in range(n): a, b = 1 + j * n + i, 1 + j * n + (i + 1) % n; T += [(a, a + n, b + n), (a, b + n, b)]
    m = Mail(np.array(V), np.array(T)); return m if m.normales()[0] @ av > 0 else Mail(m.V, m.T[:, ::-1].copy())
def orienter(m):
    """Retourne le maillage fermé si son volume est négatif."""
    a, b, c = (m.V[m.T[:, i]] for i in range(3)); 
    if (a * np.cross(b, c)).sum() < 0: m.T = m.T[:, ::-1].copy()
    return m
def tube(P, r, k=8, bouts=True):
    """Tube fermé le long de P (repère transporté)."""
    P = np.asarray(P, float); n = len(P); r = np.broadcast_to(np.asarray(r, float), (n,)); d = norm(np.gradient(P, axis=0)); u = norm(np.cross(d[0], [.31, .2, .93] if abs(d[0][1]) > .8 else [0, 1., .1])); V, T = [], []
    for i in range(n):
        u = norm(u - d[i] * (u @ d[i])); w = np.cross(d[i], u); V += [P[i] + r[i] * (math.cos(a) * u + math.sin(a) * w) for a in np.arange(k) * 2 * math.pi / k]
    for i in range(n - 1):
        for j in range(k): a, b = i * k + j, i * k + (j + 1) % k; T += [(a, b, b + k), (a, b + k, a + k)]
    if bouts:
        V += [P[0], P[-1]]; e = len(V)
        for j in range(k): T += [((j + 1) % k, j, e - 2), ((n - 1) * k + j, (n - 1) * k + (j + 1) % k, e - 1)]
    return orienter(Mail(np.array(V), np.array(T)))
def prisme(C, ep, biseau=.35, axe_=0):
    """Lame : contour C (n,2) dans le plan yz (ou autre), bombée, tranchant fin. ep épaisseur au coeur."""
    C = np.asarray(C, float); c = C.mean(0); n = len(C); I = c + (C - c) * (1 - biseau); z = np.zeros((n, 1)); h = np.full((n, 1), ep / 2); V = np.concatenate([np.c_[z, C], np.c_[h, I], np.c_[-h, I], [[ep / 2, *c], [-ep / 2, *c]]]); T = []
    for i in range(n): j = (i + 1) % n; T += [(i, j, n + j), (i, n + j, n + i), (j, i, 2 * n + i), (j, 2 * n + i, 2 * n + j), (n + i, n + j, 3 * n), (2 * n + j, 2 * n + i, 3 * n + 1)]
    return orienter(Mail(V[:, [0, 1, 2]] if axe_ == 0 else V[:, [1, 2, 0]] if axe_ == 2 else V[:, [1, 0, 2]], np.array(T)))
def assembler(L, S, gros=None, portee=.012, dist=.5, marge=3, autres=()):
    """L : [(nom, basse, haute ou None)]. Dépliage commun, cuisson pièce par pièce. Renvoie Toile, indice de pièce par texel, tranches de triangles."""
    m = unir([Mail(b.V, b.T) for _, b, _ in L]); deplier(m, S, marge, gros); o = 0; nor = np.zeros((S, S, 3), np.float32); nor[:] = (.5, .5, 1); tr = {}; ti = relever(m, S)[3]; C = relever(m, S)[0]; idx = np.full((S, S), -1); idx[C] = ti
    for n, b, h in L:
        k = len(b.T); tr[n] = (o, o + k)
        if h is not None: x = Mail(b.V, b.T, m.U[o:o + k]); r = cuire(x, S, h, quoi=("nor",), portee=portee)["nor"]; z = (idx >= o) & (idx < o + k); bon = z & (np.abs(r).sum(-1) > .05); nor[bon] = r[bon]
        o += k
    ao = cuire(m, S, None, quoi=("ao",), dist=dist, autres=autres)["ao"]; t = Toile(m, S, nor, ao); t.piece = np.zeros(len(t.P), int); t.noms = [n for n, _, _ in L]
    for i, (n, (a, b)) in enumerate(tr.items()): t.piece[(t.ti >= a) & (t.ti < b)] = i
    t.est = lambda *n: np.isin(t.piece, [t.noms.index(x) for x in n]).astype(np.float32); t.tr = tr; return t

def saisie(o, s, mb):
    """Repère de prise d'arme dans la main s : (centre de la paume, axe du manche côté pouce, direction du tranchant)."""
    h = o["main_" + s]; d = norm(h[2] - h[1]); p = next(m["paume"] for m in mb if m["type"] == "bras" and m["n"] == "b" + s); a = np.cross(d, p); a = a * np.sign(a @ (o["pouce_" + s][2] - h[1])); L = np.linalg.norm(h[2] - h[1]); return h[1] + d * L * .92 + p * L * .30, a, d
def placer(m, c, haut, avant):
    """Pose un objet modelé manche selon +Y, tranchant selon +Z, prise à l'origine."""
    y = norm(haut); z = norm(avant - y * (avant @ y)); x = np.cross(y, z); r = m.copie(); r.V = c + m.V @ np.stack([x, y, z]); return r
def anneaux(n=128):
    """Tuile de cotte de mailles 4-en-1 : relief 0 à 1, deux anneaux par côté."""
    y, x = np.meshgrid((np.arange(n) + .5) / n * 2, (np.arange(n) + .5) / n * 2, indexing="ij"); o = np.zeros((n, n), np.float32)
    for j in range(-2, 5):
        for i in range(-2, 5):
            cx, cy = i + .5 * (j % 2), j * .5; dx, dy = x - cx, y - cy; r = np.hypot(dx, dy); q = 1 - ((r - .42) / .105) ** 2; t = .62 + (.30 * dx if j % 2 else -.30 * dx) + .12 * dy; o = np.maximum(o, np.where(q > 0, np.sqrt(np.maximum(q, 0)) * .38 + t, 0))
    return o / o.max()
def tuile(t, P, N, m):
    """Triplanaire à répétition bilinéaire pour petits motifs."""
    w = np.abs(N) ** 6; w /= w.sum(-1, keepdims=True); h, l = t.shape; o = 0
    for i, (a, b) in enumerate(((2, 1), (0, 1), (0, 1))):
        if i == 1: a, b = 0, 2
        v = ndimage.map_coordinates(t, [P[:, b] / m * h % h, P[:, a] / m * l % l], order=1, mode="grid-wrap"); o = o + v * w[:, i]
    return o
def etirer(c, spec, defaut=(1., 1.)):
    """Change les proportions os par os. spec : os (avec ou sans _g/_d) -> (allongement, épaisseur[, direction pour la gauche ou matrice]). Renvoie fonction (V, W) -> V' et os -> (tête, queue)."""
    A, Q, M = {}, {}, {}; H_, T_ = c["head"], c["tail"]
    for n in c["noms"]:
        z = spec.get(n) or spec.get(n[:-2] if n[-2:] in ("_g", "_d") else n) or defaut; u = norm(T_[n] - H_[n]); uu = np.outer(u, u); m = z[1] * (np.eye(3) - uu) + z[0] * uu
        if len(z) > 2 and z[2] is not None:
            if np.shape(z[2]) == (3, 3): m = z[2] @ m
            else: d = np.asarray(z[2], float) * ([-1, 1, 1] if n.endswith("_d") else [1, 1, 1]); m = entre(u, d) @ m
        p = c["par"][n]; A[n] = A[p] + M[p] @ (H_[n] - H_[p]) if p else H_[n].copy(); M[n] = m; Q[n] = A[n] + m @ (T_[n] - H_[n])
    def f(V, W): return sum(W[:, i:i + 1] * (A[n] + (V - H_[n]) @ M[n].T) for i, n in enumerate(c["noms"]))
    return f, A, Q
def sculpter(c, V0, N, Wh, cote_=1., ventre=.040, muscle=1.):
    """Relief d'un corps décharné (unités du corps de 1,95 m) : côtes, vertèbres, ventre avalé, membres creusés, tendons. Renvoie D, masque des côtes."""
    hd = c["head"]; ix = {n: i for i, n in enumerate(c["noms"])}; w = lambda *n: Wh[:, [ix[x] for x in n if x in ix]].sum(1); x, y, z = V0.T; ax = np.abs(x); D = np.zeros(len(V0)); tronc = w("dos1", "dos2", "dos3", "bassin"); BR = [hd["bras_g"], hd["avant_g"], hd["main_g"], hd["d3a_g" if "d3a_g" in hd else "doigtsa_g"]]; JA = [hd["cuisse_g"], hd["tibia_g"], hd["pied_g"]]
    ang = np.arctan2(ax, z - .02); q = ((y - 1.10) + .085 * np.cos(ang) + .02) / .034; zr = sm(1.12, 1.18, y) * sm(1.47, 1.40, y) * sm(.012, .035, ax) * tronc * sm(3.0, 2.5, ang); rib = np.cos(q * 2 * np.pi); D += cote_ * zr * (.0062 * np.sign(rib) * np.abs(rib) ** .6 - .0035)
    D -= ventre * np.exp(-((y - 1.13) / .085) ** 2) * sm(.02, .09, z) * tronc * sm(.17, .05, ax); ver = np.exp(-(x / .012) ** 2) * (.5 + .5 * np.cos(y / .036 * 2 * np.pi)) * sm(0, -.04, z) * sm(1.0, 1.05, y) * sm(1.66, 1.6, y) * (tronc + w("cou")); D += .008 * cote_ * ver
    D += (fbm(V0, 26, 4, 2) - .5) * .010 + (fbm(V0, 90, 3, 5) - .5) * .003; tb, _ = abscisse(c, V0, BR); tj, _ = abscisse(c, V0, JA); D -= muscle * (.006 * (np.exp(-((tb - .5) / .22) ** 2) + np.exp(-((tb - 1.45) / .25) ** 2)) * w("bras_g", "bras_d", "avant_g", "avant_d") + .012 * (np.exp(-((tj - .5) / .28) ** 2) + np.exp(-((tj - 1.35) / .25) ** 2)) * w("cuisse_g", "cuisse_d", "tibia_g", "tibia_d")); D += np.sin(np.arctan2(z, ax) * 9 + y * 30) * .0016 * w("avant_g", "avant_d", "main_g", "main_d", "cou"); return D, zr * np.clip(rib, 0, 1), ver
def moins(m, L):
    """Soustrait les volumes fermés L du maillage fermé m."""
    bpy = bpy_(); a = vers_bpy(m, "a"); bs = []
    for i, x in enumerate(L): b = vers_bpy(x, "b%d" % i); bs.append(b); d = a.modifiers.new("b%d" % i, "BOOLEAN"); d.operation = "DIFFERENCE"; d.object = b; d.solver = "FLOAT" if "FLOAT" in [q.identifier for q in d.bl_rna.properties["solver"].enum_items] else "FAST"
    o = de_bpy(a); [bpy.data.objects.remove(x, do_unlink=True) for x in [a] + bs]; return o
def bille(c, R, n1=20, n2=28):
    """Ellipsoïde fermé, centre c, demi-axes R."""
    la, lo = np.meshgrid(np.linspace(0, 2 * np.pi, n2, endpoint=False), np.linspace(-np.pi / 2, np.pi / 2, n1)); d = np.stack([np.sin(la) * np.cos(lo), np.sin(lo), np.cos(la) * np.cos(lo)], -1).reshape(-1, 3)
    T = [(j * n2 + i, j * n2 + (i + 1) % n2, (j + 1) * n2 + (i + 1) % n2) for j in range(n1 - 1) for i in range(n2)] + [(j * n2 + i, (j + 1) * n2 + (i + 1) % n2, (j + 1) * n2 + i) for j in range(n1 - 1) for i in range(n2)]; V, T = souder(d, np.array(T), 1e-6); T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]; return orienter(Mail(np.asarray(c, float) + V * np.asarray(R, float), T))
