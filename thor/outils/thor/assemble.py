"""Cuisson et assemblage de Thor : planches 2048, maillages, squelette, animations. usage : assemble.py [vite] [sans_anims]"""
import sys, time, os, pickle; from tenue import *
SORTIE = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); PERSOS = SORTIE + "/modeles/persos/"; TMP = "/tmp/claude-0/s/447737256512/scratchpad/cuisson/"; os.makedirs(TMP, exist_ok=True)
VITE = "vite" in sys.argv
def cuire_groupe(L, S, chemin, sc=None, alpha=False, n=40, fiss=True, dist=.35):
    """Peint chaque pièce sur sa version sculptée, allège, range, cuit."""
    t0 = time.time(); Q = []
    for p in L:
        R0 = p.R; p.R = p.R // 2 if VITE else p.R; t = Toile(p); p.peint(t); mat = t.finir(); q = getattr(p, 'bas', None) or allege(p, p.tris); q.mat = mat; q.N = None if p.N is None or q is not p else p.N; p.R = R0; Q.append(q)
    print("  peint %.0f s" % (time.time() - t0), {q.nom: len(q.T) for q in Q}, flush=True); O = planche_uv(Q, S); [miroir(q) for q in Q if q.sym]; sc = sc or scene([(q.V, q.T) for q in Q if not q.alpha]); G = cuire(Q, O, S, sc, dist, 8 if VITE else n)
    if fiss: O["ma"][..., 1] = fissures(G, Q, S, O["k"])
    ecrit(O, chemin, S, alpha); print("  %s : %d triangles, %d sommets, %.0f s" % (os.path.basename(chemin), len(G["T"]), len(G["P"]), time.time() - t0), flush=True); return G, Q
def squelette():
    """Repères de repos : origine à l'articulation, axes du monde (rotations nulles) ; arme_r / arme_l orientées dans la paume."""
    H0 = {k: np.array(v) for k, v in H.items()}; T0 = {}
    for s, g in (("l", 1), ("r", -1)):
        P = lambda n: H[n + "_" + s]; F = norm(P("middle_01") - P("hand")); K = P("index_01") - P("pinky_01"); K = norm(K - F * (K @ F)); N_ = np.cross(F, K) * g; pa = norm(np.cross(K, F)); pa = pa if pa @ (P("thumb_02") - P("hand")) > 0 or True else -pa
        T0[s] = (F, K, pa)
    return H0, T0
if __name__ == "__main__":
    import poils as po
    L = toutes(); sel = [a[2:] for a in sys.argv if a.startswith('p=')]; L = [p for p in L if not sel or p.nom in sel]; G, Q = cuire_groupe(L, 2048, TMP + "thor"); pickle.dump((G, [(q.nom, q.V, q.T) for q in Q]), open(TMP + "corps.pkl", "wb"))
