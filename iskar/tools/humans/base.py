"""Corps MakeHuman (MPFB, CC0) : macros, cibles de visage, squelette allégé, poids. Sortie en tableaux numpy.
Repère de travail : celui de Blender (z en haut, le corps regarde vers -Y)."""
import bpy, numpy as np, json, os, math
import addon_utils

BONES = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "jaw", "lids"]
for _s in "lr":
    BONES += [b + "_" + _s for b in ("clavicle", "upperarm", "lowerarm", "hand", "fingers_a", "fingers_b", "thumb", "thigh", "calf", "foot", "ball")]
PARENT = {"pelvis": "", "spine_01": "pelvis", "spine_02": "spine_01", "spine_03": "spine_02", "neck_01": "spine_03", "head": "neck_01", "jaw": "head", "lids": "head"}
for _s in "lr":
    for a, b in (("clavicle", "spine_03"), ("upperarm", "clavicle"), ("lowerarm", "upperarm"), ("hand", "lowerarm"), ("fingers_a", "hand"),
                 ("fingers_b", "fingers_a"), ("thumb", "hand"), ("thigh", "pelvis"), ("calf", "thigh"), ("foot", "calf"), ("ball", "foot")):
        PARENT[a + "_" + _s] = b if b in PARENT and not b.endswith("_l") and not b.endswith("_r") and b in ("spine_03", "pelvis") else b + "_" + _s
BI = {b: i for i, b in enumerate(BONES)}

DOIGTS = [f + "_0%d" % i for f in ("index", "middle", "ring", "pinky", "thumb") for i in (1, 2, 3)]
def doigts():
    """Main complète : trois os par doigt, en plus des os regroupés que lisent les animations."""
    for s in "lr":
        for d in DOIGTS:
            n = d + "_" + s
            if n not in BI: BI[n] = len(BONES); BONES.append(n); PARENT[n] = "hand_" + s if d.endswith("01") else d[:-1] + str(int(d[-1]) - 1) + "_" + s

def start():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"; s.cycles.device = "CPU"
    s.render.threads_mode = "FIXED"; s.render.threads = 2

def merge_bone(name):
    """Os du rig game_engine -> os allégé."""
    n = name.replace("Root", "pelvis")
    s = n[-2:] if n[-2:] in ("_l", "_r") else ""
    k = n[:-2] if s else n
    if n in BI: return n
    for f in ("index", "middle", "ring", "pinky"):
        if k.startswith(f): return ("fingers_a" if k.endswith("01") else "fingers_b") + s
    if k.startswith("thumb"): return "thumb" + s
    return n

class Body:
    def __init__(self, macro, targets, height=None):
        from bl_ext.user_default.mpfb.services.humanservice import HumanService
        from bl_ext.user_default.mpfb.services.targetservice import TargetService
        from bl_ext.user_default.mpfb.services.locationservice import LocationService
        m = dict(gender=.5, age=.5, muscle=.5, weight=.5, proportions=.55, height=.5, cupsize=.45, firmness=.5, race=dict(asian=0., caucasian=1., african=0.))
        m.update(macro)
        h = HumanService.create_human(mask_helpers=False, macro_detail_dict=m)
        for name, w in targets.items():
            p = TargetService.target_full_path(name)
            if not p: raise KeyError("cible inconnue " + name)
            TargetService.load_target(h, p, weight=w)
        rig = HumanService.add_builtin_rig(h, "game_engine")
        dg = bpy.context.evaluated_depsgraph_get()
        for md in list(h.modifiers): md.show_viewport = False
        dg.update()
        me = h.evaluated_get(dg).to_mesh()
        V = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", V); V = V.reshape(-1, 3)
        low = V[self._grp(h, "body")][:, 2].min(); V[:, 2] -= low
        k = 1.0
        body = self._grp(h, "body")
        if height: k = height / V[body][:, 2].max(); V *= k
        self.V = V
        self.faces = [tuple(p.vertices) for p in h.data.polygons]
        uv = np.empty(len(h.data.loops) * 2); h.data.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
        self.fuv = [uv[p.loop_start:p.loop_start + p.loop_total] for p in h.data.polygons]
        gi = {g.name: g.index for g in h.vertex_groups}
        W = np.zeros((len(V), len(BONES))); self.group = {}
        names = {g.index: g.name for g in h.vertex_groups}
        bones = {b.name for b in rig.data.bones}
        for v in h.data.vertices:
            for g in v.groups:
                n = names[g.group]
                if n in bones: W[v.index, BI[merge_bone(n)]] += g.weight
                elif g.weight > .5: self.group.setdefault(n, []).append(v.index)
        self.group = {k_: np.array(v) for k_, v in self.group.items()}
        jc = lambda n: V[self.group["joint-" + n]].mean(0)
        # Mâchoire et paupières : poids du squelette complet de MakeHuman.
        wj = json.load(open(os.path.join(LocationService.get_mpfb_data("rigs"), "standard", "weights.default.json")))["weights"]
        def pick(keys):
            o = np.zeros(len(V))
            for kk in keys:
                for i, w in wj.get(kk, []):
                    if i < len(V): o[i] += w
            return np.clip(o, 0, 1)
        jaw = pick(["jaw", "special04", "oris01", "oris07.L", "oris07.R", "tongue00", "tongue01", "tongue02", "tongue03", "tongue04"])
        lids = pick(["orbicularis03.L", "orbicularis03.R"])
        W[:, BI["jaw"]] = W[:, BI["head"]] * jaw; W[:, BI["head"]] *= 1 - jaw
        W[:, BI["lids"]] = W[:, BI["head"]] * lids; W[:, BI["head"]] *= 1 - lids
        s = W.sum(1); bad = s < 1e-6; W[bad, 0] = 1; W /= W.sum(1, keepdims=True)
        self.W = W
        H = {b.name: (np.array(b.head_local) - [0, 0, low]) * k for b in rig.data.bones}
        T = {b.name: (np.array(b.tail_local) - [0, 0, low]) * k for b in rig.data.bones}
        self.head, self.tail = {}, {}
        for b in BONES:
            if b in H: self.head[b], self.tail[b] = H[b], T[b]
        for s_ in "lr":
            f = [H["%s_01_%s" % (x, s_)] for x in ("index", "middle", "ring", "pinky")]; g = [H["%s_02_%s" % (x, s_)] for x in ("index", "middle", "ring", "pinky")]; e = [T["%s_03_%s" % (x, s_)] for x in ("index", "middle", "ring", "pinky")]
            self.head["fingers_a_" + s_] = np.mean(f, 0); self.tail["fingers_a_" + s_] = np.mean(g, 0)
            self.head["fingers_b_" + s_] = np.mean(g, 0); self.tail["fingers_b_" + s_] = np.mean(e, 0)
            self.head["thumb_" + s_] = H["thumb_01_" + s_]; self.tail["thumb_" + s_] = T["thumb_03_" + s_]
            # La main s'étire jusqu'aux doigts, plus lisible que l'os minuscule d'origine.
            self.tail["hand_" + s_] = np.mean(f, 0)
        self.eye = {"l": jc("l-eye"), "r": jc("r-eye")}
        em = (self.eye["l"] + self.eye["r"]) / 2
        self.head["lids"] = em; self.tail["lids"] = em + [0, -.03, 0]
        self.head["jaw"] = np.array([0, em[1] + .075 * k, em[2] - .045 * k]); self.tail["jaw"] = jc("jaw")
        self.mouth = jc("mouth"); self.top = V[body][:, 2].max(); self.chin = jc("jaw")
        self.eye_r = np.ptp(V[self.group["helper-l-eye"]][:, 2]) / 2
        self.k = k
        self.body_faces = self._faces_of("body")
        for o in (h, rig): bpy.data.objects.remove(o, do_unlink=True)
    def _grp(self, h, n):
        i = h.vertex_groups[n].index
        return np.array([v.index for v in h.data.vertices if any(g.group == i and g.weight > .5 for g in v.groups)])
    def _faces_of(self, n):
        s = np.zeros(len(self.V), bool); s[self.group[n]] = True
        return [i for i, f in enumerate(self.faces) if all(s[v] for v in f)]
    def faces_of(self, n): return self._faces_of(n)
    def sub(self, face_ids):
        """Sous-maillage : (sommets, faces, uv par face, indices d'origine)."""
        used = sorted({v for f in face_ids for v in self.faces[f]}); m = {v: i for i, v in enumerate(used)}
        return self.V[used], [tuple(m[v] for v in self.faces[f]) for f in face_ids], [self.fuv[f] for f in face_ids], np.array(used)
