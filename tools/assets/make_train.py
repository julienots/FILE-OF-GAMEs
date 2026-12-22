"""Le train de 23 h 40 : locomotive-tender de ligne secondaire et voiture à voyageurs, modelées et cuites ici.
python -I tools/assets/make_train.py -> kit/haunt/train.glb (loco, essieu, bielle, voiture, portes, voyageurs) + train_col.jpg, train_nor.jpg
Le nez est en y = 0 et regarde -Y (donc +Z dans Godot) ; dessus du rail à z = .235."""
import bpy, math, random, os
from mathutils import Vector, noise, Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, "../../kit/haunt/"); HUM = os.path.join(HERE, "../../kit/human/")
random.seed(2340)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
parts = []

def mesh(name, verts, faces, mat, smooth=True):
    m = bpy.data.meshes.new(name); m.from_pydata(verts, [], faces); m.update()
    o = bpy.data.objects.new(name, m); sc.collection.objects.link(o)
    m.materials.append(mat)
    for p in m.polygons: p.use_smooth = smooth
    parts.append(o); return o

def tube(name, path, radius, n, mat, shape=None, cap=True):
    """Tube le long d'une liste de points ; radius(t, a) ; shape = (sx, sy) aplatit la section."""
    vs, fs = [], []
    k = len(path)
    side = None
    for i, p in enumerate(path):
        d = (path[min(i + 1, k - 1)] - path[max(i - 1, 0)]).normalized()
        if side is None: side = d.cross(Vector((0, 1, 0)) if abs(d.y) < .9 else Vector((1, 0, 0))).normalized()
        side = (side - d * side.dot(d)).normalized()
        up = d.cross(side)
        for j in range(n):
            a = math.tau * j / n
            r = radius(i / (k - 1), a)
            s = shape or (1, 1)
            vs.append(p + side * math.cos(a) * r * s[0] + up * math.sin(a) * r * s[1])
    for i in range(k - 1):
        for j in range(n):
            fs.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
    if cap:
        fs.append(tuple(range(n))[::-1]); fs.append(tuple((k - 1) * n + j for j in range(n)))
    return mesh(name, vs, fs, mat)

def material(name, dark, light, weave=0.0, scale=9.0, rough=.9, bump=.5, wood=False, extra=None):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; N = nt.nodes; L = nt.links
    b = N["Principled BSDF"]; b.inputs["Roughness"].default_value = rough
    co = N.new("ShaderNodeTexCoord").outputs["Object"]
    def nz(s, d=5., stretch=None):
        t = N.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = s; t.inputs["Detail"].default_value = d
        src = co
        if stretch:
            mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch; L.new(co, mp.inputs[0]); src = mp.outputs[0]
        L.new(src, t.inputs["Vector"]); return t.outputs[0]
    def ramp(x, a, c, lo=.35, hi=.68):
        r = N.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].position = lo; r.color_ramp.elements[1].position = hi
        r.color_ramp.elements[0].color = (*a, 1); r.color_ramp.elements[1].color = (*c, 1); L.new(x, r.inputs[0]); return r.outputs[0]
    def mul(a, c, f=1.):
        x = N.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs[0].default_value = f
        L.new(a, x.inputs[6]); L.new(c, x.inputs[7]); return x.outputs[2]
    col = ramp(nz(scale, 8.), dark, light)
    h = nz(scale * 4, 6.)
    if wood:
        g = nz(14., 6., (6., 6., .35)); col = mul(col, ramp(g, (.25, .22, .2), (1, 1, 1), .4, .6)); h = g
    if weave:
        hs = []
        for ax in ((1., .3, 0.), (0., .3, 1.)):
            w = N.new("ShaderNodeTexWave"); w.inputs["Scale"].default_value = weave; w.inputs["Distortion"].default_value = 1.2; w.inputs["Detail"].default_value = 1.
            mp = N.new("ShaderNodeMapping")
            mp.inputs["Rotation"].default_value = (0, 0 if ax[0] else math.pi / 2, 0); L.new(co, mp.inputs[0]); L.new(mp.outputs[0], w.inputs[0]); hs.append(w.outputs[1])
        mx = N.new("ShaderNodeMath"); mx.operation = "MAXIMUM"; L.new(hs[0], mx.inputs[0]); L.new(hs[1], mx.inputs[1]); h = mx.outputs[0]
        col = mul(col, ramp(h, (.45, .42, .38), (1, 1, 1), .25, .8), .75)
    # Taches d'humidité et moisissures, coulures verticales.
    col = mul(col, ramp(nz(3.2, 4.), (.28, .26, .2), (1, 1, 1), .36, .55))
    col = mul(col, ramp(nz(7., 3., (1.6, 1.6, .16)), (.42, .38, .33), (1, 1, 1), .4, .56), .8)
    ao = N.new("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = .11; ao.samples = 12
    col = mul(col, ramp(ao.outputs["AO"], (.1, .08, .07), (1, 1, 1), .25, .95))
    for at, r, soft, tone in (extra or []):
        v = N.new("ShaderNodeVectorMath"); v.operation = "DISTANCE"; v.inputs[1].default_value = at; L.new(co, v.inputs[0])
        n = N.new("ShaderNodeMath"); n.operation = "MULTIPLY_ADD"; n.inputs[1].default_value = .016; L.new(nz(70., 3.), n.inputs[0]); L.new(v.outputs["Value"], n.inputs[2])
        col = mul(col, ramp(n.outputs[0], tone, (1, 1, 1), r + .008, r + .008 + soft))
    bp = N.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump; bp.inputs["Distance"].default_value = .004
    L.new(h, bp.inputs["Height"]); L.new(bp.outputs[0], b.inputs["Normal"]); L.new(col, b.inputs["Base Color"])
    return m

def painted(name, tone, worn=.5, **k):
    """Laque écaillée : la couleur saute par plaques et laisse le bois gris."""
    m = material(name, tuple(c * .72 for c in tone), tone, **k); nt = m.node_tree; N = nt.nodes; L = nt.links
    b = N["Principled BSDF"]; old = b.inputs["Base Color"].links[0].from_socket
    co = N.new("ShaderNodeTexCoord").outputs["Object"]
    t = N.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = k.get("scale", 9.) * .9; t.inputs["Detail"].default_value = 9.; t.inputs["Roughness"].default_value = .68; L.new(co, t.inputs[0])
    r = N.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].position = 1. - worn; r.color_ramp.elements[1].position = 1.012 - worn; L.new(t.outputs[0], r.inputs[0])
    x = N.new("ShaderNodeMix"); x.data_type = "RGBA"; x.inputs[7].default_value = (.12, .092, .066, 1); L.new(r.outputs[0], x.inputs[0]); L.new(old, x.inputs[6]); L.new(x.outputs[2], b.inputs["Base Color"])
    return m
def lathe(name, prof, n, mats, pick=lambda k, j: 0, wave=None, arc=None):
    vs, fs, ids = [], [], []
    for k, (r, z) in enumerate(prof):
        for j in range(n):
            a = math.tau * j / n; dr, dz = wave(k, j, a) if wave else (0, 0)
            vs.append(Vector((math.cos(a) * (r + dr), math.sin(a) * (r + dr), z + dz)))
    for k in range(len(prof) - 1):
        for j in range(n): fs.append((k * n + j, k * n + (j + 1) % n, (k + 1) * n + (j + 1) % n, (k + 1) * n + j)); ids.append(pick(k, j))
    o = mesh(name, vs, fs, mats[0], False)
    for m in mats[1:]: o.data.materials.append(m)
    for p, i in zip(o.data.polygons, ids): p.material_index = i
    return o


V = Vector; R = .235
iron = material("fer", (.012, .013, .014), (.055, .054, .052), scale=5., bump=.5)
rust = material("rouille", (.045, .018, .008), (.16, .065, .025), scale=7., bump=.9)
brass = material("laiton", (.07, .055, .025), (.20, .15, .06), scale=6., bump=.3)
red = painted("traverse", (.30, .02, .015), .42, scale=4., bump=.4)
body = painted("caisse", (.035, .055, .042), .36, scale=2.4, bump=.4)
wood = material("bois", (.045, .034, .024), (.15, .11, .075), wood=True, bump=.8)
roofm = material("toit", (.03, .03, .03), (.10, .095, .09), scale=3., bump=.5)
seat = painted("velours", (.17, .022, .018), .30, scale=6., bump=.5)
glass = material("vitre", (.006, .008, .009), (.02, .024, .026), scale=5., bump=.1)

def place(o, m): o.data.transform(m); return o
AX = Matrix.Rotation(math.pi / 2, 4, "X")     # axe Z -> axe -Y
def along(name, prof, n, mats, at, pick=lambda k, j: 0):   # tour d'axe Y ; prof = [(rayon, recul)]
    o = lathe(name, [(r, -y) for r, y in prof], n, mats, pick); place(o, Matrix.Translation(at) @ AX); o.data.flip_normals() if False else None; return o
def across(name, prof, n, mats, at, pick=lambda k, j: 0):  # tour d'axe X
    return place(lathe(name, prof, n, mats, pick), Matrix.Translation(at) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
def slab(name, lo, hi, mat, bev=.012, top=None):
    """Tôle ou poutre aux arêtes adoucies."""
    me = bpy.data.meshes.new(name); (x0, y0, z0), (x1, y1, z1) = lo, hi; t = top or 0
    me.from_pydata([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0 + t, y0, z1), (x1 - t, y0, z1), (x1 - t, y1, z1), (x0 + t, y1, z1)], [], [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
    o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); me.materials.append(mat); parts.append(o)
    if bev: b = o.modifiers.new("b", "BEVEL"); b.width = bev; b.segments = 1; bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier="b")
    return o
def rivets(pts, nrm, r=.011):
    vs, fs = [], []; n = V(nrm).normalized(); u = n.orthogonal().normalized(); v = n.cross(u)
    for p in pts:
        b = len(vs); vs += [V(p) + (u * math.cos(a) + v * math.sin(a)) * r for a in (0, math.tau / 4, math.tau / 2, math.tau * .75)] + [V(p) + n * r * .8]
        fs += [(b + k, b + (k + 1) % 4, b + 4) for k in range(4)]
    return mesh("rivets", vs, fs, iron)

# --- Locomotive -------------------------------------------------------------------------------------------------
Z = 1.86; B = .66
along("chaudiere", [(.02, .40), (.30, .385), (.54, .40), (.60, .43), (.60, .46), (.70, .47), (.70, .55), (.68, .57), (.68, 1.28), (.70, 1.30), (.70, 1.36), (B, 1.38), (B, 2.2), (B + .014, 2.21), (B + .014, 2.29), (B, 2.30), (B, 3.2), (B + .014, 3.21), (B + .014, 3.29), (B, 3.30), (B, 4.5)], 28, [iron, brass], V((0, 0, Z)), lambda k, j: 1 if k in (13, 17) else 0)
for a in range(12):   # crampons de la porte de boîte à fumée
    q = math.tau * a / 12; d = V((math.cos(q), 0, math.sin(q))); tube("crampon", [V((0, .40, Z)) + d * .52, V((0, .375, Z)) + d * .62], lambda t, a: .022, 5, iron)
for s in (-1, 1): tube("penture", [V((-.50, .37, Z + s * .22)), V((.18, .355, Z + s * .16))], lambda t, a: .026, 5, iron, (1, .5))
tube("volant", [V((0, .36, Z)), V((0, .27, Z))], lambda t, a: .03, 8, brass)
tube("levier", [V((-.17, .30, Z - .05)), V((.17, .30, Z + .05))], lambda t, a: .014, 6, brass)
place(lathe("cheminee", [(.30, 0), (.24, .07), (.185, .16), (.175, .5), (.20, .82), (.27, 1.02), (.30, 1.06), (.30, 1.12), (.25, 1.12), (.20, .9)], 18, [iron, brass], lambda k, j: 1 if k in (6, 7) else 0), Matrix.Translation((0, .92, Z + .60)))
place(lathe("dome", [(.34, 0), (.29, .07), (.27, .16), (.27, .42), (.24, .54), (.16, .62), (.0, .65)], 18, [brass, iron], lambda k, j: 1 if k < 2 else 0), Matrix.Translation((0, 2.62, Z + .58)))
place(lathe("sabliere", [(.24, 0), (.21, .06), (.20, .24), (.15, .33), (.0, .36)], 14, [iron]), Matrix.Translation((0, 1.78, Z + .60)))
for x in (-.07, .07): place(lathe("soupape", [(.05, 0), (.05, .2), (.03, .24), (.03, .40), (.0, .42)], 8, [brass]), Matrix.Translation((x, 3.75, Z + .62)))
tube("sifflet", [V((.24, 4.1, Z + .56)), V((.24, 4.1, Z + .92))], lambda t, a: .026 + .016 * (t > .5), 8, brass)
for s in (-1, 1):
    tube("main", [V((s * .74, .62, Z + .28)), V((s * .74, 2.4, Z + .28)), V((s * .74, 4.4, Z + .28))], lambda t, a: .014, 5, brass)
    for y in (.7, 1.9): tube("tenon", [V((s * .60, y, Z + .24)), V((s * .75, y, Z + .28))], lambda t, a: .013, 5, brass)
    tube("vapeur", [V((s * .22, 1.0, Z + .56)), V((s * .62, 1.0, Z + .34)), V((s * .82, .98, Z - .3)), V((s * .98, .96, .98))], lambda t, a: .052, 8, iron)
    # Cylindre, glissière, caisse à eau rivetée.
    along("cylindre", [(.0, .52), (.17, .52), (.23, .55), (.23, .60), (.205, .62), (.205, 1.24), (.23, 1.26), (.23, 1.31), (.0, 1.33)], 14, [iron], V((s * 1.04, 0, R + .56)))
    tube("tige", [V((s * 1.04, .36, R + .56)), V((s * 1.04, .54, R + .56))], lambda t, a: .05, 7, iron)
    slab("glissiere", (s * 1.04 - .035, 1.3, R + .64), (s * 1.04 + .035, 2.15, R + .68), iron, .006)
    slab("caisse_eau", (min(s * .62, s * 1.24), 1.72, 1.24), (max(s * .62, s * 1.24), 4.52, 2.22), body, .035)
    x = s * 1.243; pts = [(x, 1.80 + k * .11, z) for k in range(25) for z in (1.31, 2.15)] + [(x, y, 1.42 + k * .11) for k in range(7) for y in (1.80, 2.72, 3.6, 4.44)]; rivets(pts, (s, 0, 0))
    slab("longeron", (s * .52 - .03, .42, R + .42), (s * .52 + .03, 6.45, R + .86), iron, .01)
    slab("tablier", (min(s * .5, s * 1.26), .2, 1.17), (max(s * .5, s * 1.26), 6.5, 1.21), iron, .008)
    slab("bord", (s * 1.25 - .012, .2, 1.08), (s * 1.25 + .012, 6.5, 1.21), red, .005)
    tube("tampon", [V((s * .62, .16, .98)), V((s * .62, -.10, .98)), V((s * .62, -.13, .98))], lambda t, a: .085 if t < .55 else .19, 12, iron)
    for k in range(3): slab("marche", (s * 1.12 - .13, 6.0, .42 + k * .26), (s * 1.12 + .13, 6.32, .44 + k * .26), iron, .004)
    slab("chasse", (s * .72 - .05, .22, R + .05), (s * .72 + .05, .27, R + .75), iron, .008)
    tube("lanterne_f", [V((s * .86, .16, 1.22)), V((s * .86, .16, 1.46))], lambda t, a: .085, 8, brass)
slab("traverse", (-1.28, .08, .74), (1.28, .20, 1.20), red, .012)
rivets([(-1.2 + k * .2, .078, z) for k in range(13) for z in (.80, 1.14)], (0, -1, 0), .015)
tube("crochet", [V((0, .1, .98)), V((0, -.06, .98)), V((0, -.10, 1.05)), V((0, -.04, 1.09))], lambda t, a: .035, 6, iron)
for k in range(5): tube("chaine", [V((-.02 if k % 2 else .02, -.03, .90 - k * .075)), V((.02 if k % 2 else -.02, -.03, .82 - k * .075))], lambda t, a: .020, 5, rust)
# Phare : boîtier sur son support, au-dessus de la boîte à fumée.
along("phare", [(.0, .34), (.20, .32), (.23, .24), (.23, .06), (.26, .04), (.26, .0), (.21, .0), (.19, .05), (.0, .06)], 16, [iron, brass, glass], V((0, 0, 2.72)), lambda k, j: 1 if k in (3, 4, 5) else (2 if k > 6 else 0))
slab("support", (-.14, .10, 2.42), (.14, .34, 2.52), iron, .01)
# Abri du mécanicien.
def wallpanel(name, x, y0, y1, z0, z1, hole, mat, t=.03):      # tôle percée d'une baie
    hy0, hy1, hz0, hz1 = hole
    for lo, hi in (((y0, z0), (y1, hz0)), ((y0, hz1), (y1, z1)), ((y0, hz0), (hy0, hz1)), ((hy1, hz0), (y1, hz1))):
        if hi[0] - lo[0] > .01 and hi[1] - lo[1] > .01: slab(name, (x - t, lo[0], lo[1]), (x + t, hi[0], hi[1]), mat, .006)
for s in (-1, 1): wallpanel("abri", s * 1.22, 4.5, 6.5, 1.2, 3.02, (5.05, 5.85, 2.12, 2.85), body)
for y in (4.52, 6.48):
    slab("fronton", (-1.22, y - .02, 1.2), (1.22, y + .02, 2.15), body, .006); slab("fronton", (-1.22, y - .02, 2.75), (1.22, y + .02, 3.12), body, .006)
    for a, b in ((-1.22, -.95), (-.45, .45), (.95, 1.22)): slab("fronton", (a, y - .02, 2.15), (b, y + .02, 2.75), body, .006)
def roof(name, y0, y1, half, z, rise, mat, n=12, th=.035):
    vs = []; fs = []
    for y in (y0, y1):
        for q in (0, -th):
            for k in range(n + 1): u = -1 + 2 * k / n; vs.append(V((u * half, y, z + q + rise * (1 - abs(u) ** 2.4))))
    m = n + 1
    for k in range(n): fs += [(k, k + 1, 2 * m + k + 1, 2 * m + k), (m + k + 1, m + k, 3 * m + k, 3 * m + k + 1), (k + 1, k, m + k, m + k + 1), (2 * m + k, 2 * m + k + 1, 3 * m + k + 1, 3 * m + k)]
    fs += [(0, 2 * m, 3 * m, m), (n, m + n, 3 * m + n, 2 * m + n)]
    return mesh(name, vs, fs, mat)
roof("toit_abri", 4.35, 6.68, 1.36, 3.05, .30, roofm)
slab("soute", (-1.2, 6.5, 1.2), (1.2, 6.62, 2.3), iron, .012)
loco = parts; parts = []

# --- Essieu moteur, bielle ----------------------------------------------------------------------------------------
W = .60
for s in (-1, 1):
    x = s * .72
    across("bandage", [(W - .07, -.055), (W, -.055), (W, .045), (W + .035, .05), (W + .035, .075), (W - .07, .075), (W - .07, -.055)], 28, [iron], V((x, 0, 0))) if s < 0 else across("bandage", [(W - .07, -.075), (W + .035, -.075), (W + .035, -.05), (W, -.045), (W, .055), (W - .07, .055), (W - .07, -.075)], 28, [iron], V((x, 0, 0)))
    across("moyeu", [(.0, -.09), (.13, -.09), (.14, 0), (.13, .09), (.0, .09)], 10, [iron], V((x, 0, 0)))
    for k in range(11):
        a = math.tau * (k + .5) / 11; d = V((0, math.cos(a), math.sin(a))); tube("rai", [V((x, 0, 0)) + d * .10, V((x, 0, 0)) + d * (W - .05)], lambda t, a: .032 - .010 * t, 5, red, (1, .8), cap=False)
    q = V((0, 0, 1)) if s > 0 else V((0, 1, 0)); u = V((0, 1, 0)) if s > 0 else V((0, 0, -1))     # manivelles calées à 90°
    vs = [V((x + e, 0, 0)) - q * r + u * r * w for e in (-.05, .05) for r, w in ((.50, -.35), (.52, 0), (.50, .35), (.22, 1.1), (.22, -1.1))]
    mesh("contrepoids", vs, [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5)] + [(k, k + 5, (k + 1) % 5 + 5, (k + 1) % 5) for k in range(5)], iron, False)
    tube("maneton", [V((x + s * .04, 0, 0)) + q * .30, V((x + s * .24, 0, 0)) + q * .30], lambda t, a: .055, 8, iron)
tube("axe", [V((-.8, 0, 0)), V((.8, 0, 0))], lambda t, a: .07, 8, iron)
essieu = parts; parts = []
slab("accouplement", (-.022, -.14, -.045), (.022, 2.70 + .14, .045), iron, .012)
for y in (0, 1.35, 2.70): across("tete", [(.0, -.04), (.095, -.04), (.095, .04), (.0, .04)], 10, [iron], V((0, y, 0)))
bielle = parts; parts = []

# --- Voiture : caisse en bois, neuf baies, plates-formes, bogies ------------------------------------------------------
L0, L1 = -4.85, 4.85; WY = [-3.4 + 1.7 * k for k in range(5)]
slab("chassis", (-1.2, L0, .86), (1.2, L1, 1.06), iron, .015)
for s in (-1, 1):
    x = s * 1.26
    slab("bas", (x - .025, L0 + .6, 1.02), (x + .025, L1 - .6, 1.80), body, .006); slab("haut", (x - .025, L0 + .6, 2.60), (x + .025, L1 - .6, 2.98), body, .006)
    edges = [L0 + .6] + [e for y in WY for e in (y - .55, y + .55)] + [L1 - .6]
    for k in range(0, len(edges), 2): slab("montant", (x - .025, edges[k], 1.80), (x + .025, edges[k + 1], 2.60), body, .006)
    for y in WY:      # cadres, jets d'eau, traverse à mi-hauteur
        for a, b in (((y - .60, 1.76), (y + .60, 1.81)), ((y - .60, 2.59), (y + .60, 2.64)), ((y - .60, 1.76), (y - .55, 2.64)), ((y + .55, 1.76), (y + .60, 2.64)), ((y - .02, 1.80), (y + .02, 2.60))): slab("cadre", (x + s * .01 - .022, a[0], a[1]), (x + s * .01 + .022, b[0], b[1]), wood, .005)
    for k in range(25): slab("frise", (x + s * .024 - .010, L0 + .68 + k * .348, 1.06), (x + s * .024 + .010, L0 + .705 + k * .348, 1.74), wood, 0)
    slab("filet", (x + s * .02 - .02, L0 + .6, 1.72), (x + s * .02 + .02, L1 - .6, 1.76), brass, .004)
    slab("marchepied", (s * 1.36 - .14, L0 + .7, .60), (s * 1.36 + .14, L1 - .7, .64), wood, .008)
    for y in (-3.6, -1.2, 1.2, 3.6): tube("equerre", [V((s * 1.18, y, .90)), V((s * 1.34, y, .62))], lambda t, a: .018, 5, iron)
for e in (-1, 1):
    y = e * 4.25
    for a, b in ((-1.26, -.52), (.52, 1.26)): slab("about", (a, y - .025, 1.05), (b, y + .025, 2.98), body, .006)
    slab("about", (-.52, y - .025, 2.90), (.52, y + .025, 2.98), body, .006)
    slab("garde", (-1.2, e * 4.82 - .02, 1.05), (1.2, e * 4.82 + .02, 1.09), iron, .005)
    for x in (-1.18, -.55, .55, 1.18): tube("balustre", [V((x, e * 4.8, 1.05)), V((x, e * 4.8, 2.98 if abs(x) > 1 else 1.95))], lambda t, a: .022, 6, iron)
    for a, b in ((-1.18, -.55), (.55, 1.18)): tube("lisse", [V((a, e * 4.8, 1.95)), V((b, e * 4.8, 1.95))], lambda t, a: .020, 5, iron)
    for s in (-1, 1): tube("tampon", [V((s * .62, e * 4.85, .96)), V((s * .62, e * 5.05, .96)), V((s * .62, e * 5.08, .96))], lambda t, a: .07 if t < .55 else .17, 10, iron)
    for dy in (-.62, .62):
        yy = e * 3.1 + dy
        for s in (-1, 1): across("roue", [(.0, -.05), (.10, -.05), (.12, -.03), (.33, -.02), (.37, -.05), (.40, -.05), (.40, .05), (.37, .05), (.33, .02), (.12, .03), (.10, .05), (.0, .05)], 18, [iron], V((s * .72, yy, R + .40)))
        tube("axe", [V((-.9, yy, R + .40)), V((.9, yy, R + .40))], lambda t, a: .05, 7, iron)
    for s in (-1, 1): slab("bogie", (s * .90 - .03, e * 3.1 - .95, R + .30), (s * .90 + .03, e * 3.1 + .95, R + .54), rust, .02)
roof("toit", L0 - .12, L1 + .12, 1.40, 2.95, .42, roofm, 14); roof("lanterneau", -3.6, 3.6, .52, 3.36, .16, roofm, 8)
for s in (-1, 1): slab("lanterneau_c", (s * .46 - .02, -3.5, 3.24), (s * .46 + .02, 3.5, 3.40), wood, .004)
slab("plancher", (-1.24, -4.25, 1.06), (1.24, 4.25, 1.10), wood, 0)
for y in WY:      # banquettes de part et d'autre du couloir : assise, dossier penché
    for x0, x1 in ((-1.20, -.42), (.42, 1.20)):
        slab("assise", (x0, y - .28, 1.50), (x1, y + .22, 1.58), seat, .02); slab("pied", (x0 + .04, y - .02, 1.1), (x0 + .08, y + .02, 1.5), iron, 0); slab("pied", (x1 - .08, y - .02, 1.1), (x1 - .04, y + .02, 1.5), iron, 0)
        o = slab("dossier", (x0, -.03, 0), (x1, .03, .62), seat, .02); place(o, Matrix.Translation((0, y + .22, 1.56)) @ Matrix.Rotation(-.16, 4, "X"))
voiture = parts; parts = []
for e in (-1, 1):      # portes : absentes sur l'épave
    y = e * 4.25; slab("porte", (-.50, y - .015, 1.05), (.50, y + .015, 1.95), wood, .006); slab("porte", (-.50, y - .015, 2.72), (.50, y + .015, 2.90), wood, .006)
    for a, b in ((-.50, -.40), (.40, .50)): slab("porte", (a, y - .015, 1.95), (b, y + .015, 2.72), wood, .006)
portes = parts; parts = []

# --- Voyageurs : bustes tirés des habitants, dix par voiture, tous tournés vers le quai (+X Blender = +X Godot) -----------
import bmesh
CAST = ["grandmere", "bourgeois", "fille", "veilleur", "domestique", "fermier", "bourgeoise", "chasseur", "paysanne", "jeune"]
pale = material("noye", (.05, .062, .060), (.17, .19, .175), scale=12., bump=.3)
for k, n in enumerate(CAST):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=HUM + n + ".glb"); new = [o for o in bpy.data.objects if o not in before]
    src = max((o for o in new if o.type == "MESH"), key=lambda o: len(o.data.polygons)); me = bpy.data.meshes.new("buste"); bm = bmesh.new()
    bm.from_mesh(src.data); bm.transform(src.matrix_world); top = max(v.co.z for v in bm.verts)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < top - .74 or abs(v.co.x) > .27], context="VERTS"); bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.0015)
    for l in list(bm.loops.layers.uv): bm.loops.layers.uv.remove(l)
    for l in list(bm.verts.layers.deform): bm.verts.layers.deform.remove(l)
    cx = sum(v.co.y for v in bm.verts) / len(bm.verts)
    seat = (k % 2) * 2 - 1; y = WY[k // 2] + (.28 if k % 2 else -.28)
    bm.transform(Matrix.Translation((.62, y, 2.44 - top + random.uniform(-.05, .05))) @ Matrix.Rotation(math.pi / 2 + random.uniform(-.12, .12), 4, "Z") @ Matrix.Translation((0, -cx, 0)))
    bm.to_mesh(me); bm.free(); o = bpy.data.objects.new("buste", me); sc.collection.objects.link(o); me.materials.clear(); me.materials.append(pale)
    for p in me.polygons: p.use_smooth = True; p.material_index = 0
    bpy.context.view_layer.objects.active = o; d = o.modifiers.new("d", "DECIMATE"); d.ratio = min(1, 520 / max(1, len(me.polygons))); bpy.ops.object.modifier_apply(modifier="d"); parts.append(o)
    for x in new: bpy.data.objects.remove(x)
voyageurs = parts

def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); o = bpy.context.object; o.name = name; o.data.name = name; return o
O = [join(p, n) for p, n in ((loco, "loco"), (essieu, "essieu"), (bielle, "bielle"), (voiture, "voiture"), (portes, "portes"), (voyageurs, "voyageurs"))]
FIT = {"loco": (0, .52, 1, .48), "voiture": (0, .13, 1, .385), "essieu": (0, 0, .42, .125), "portes": (.43, 0, .09, .125), "bielle": (.53, 0, .10, .125), "voyageurs": (.64, 0, .36, .125)}
for o in O:
    for l in list(o.data.uv_layers): o.data.uv_layers.remove(l)
    o.data.uv_layers.new(name="cuisson"); bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    if o.name != "voyageurs": bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.uv.smart_project(angle_limit=1.1, island_margin=.0015); bpy.ops.object.mode_set(mode="OBJECT")
    x, y, w, h = FIT[o.name]; d = o.data.uv_layers[0].data; us = [q.uv.copy() for q in d]; a = [min(q[i] for q in us) for i in (0, 1)]; b = [max(q[i] for q in us) for i in (0, 1)]
    for q, u in zip(d, us): q.uv = (x + .002 + (u[0] - a[0]) / (b[0] - a[0]) * (w - .004), y + .002 + (u[1] - a[1]) / (b[1] - a[1]) * (h - .004))
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 4
for kind in ("col", "nor"):
    img = bpy.data.images.new(kind, 2048, 2048); img.colorspace_settings.name = "sRGB" if kind == "col" else "Non-Color"
    for m in {m for o in O for m in o.data.materials}:
        n = m.node_tree.nodes.new("ShaderNodeTexImage"); n.image = img; n.select = True; m.node_tree.nodes.active = n
    sc.render.bake.use_pass_direct = sc.render.bake.use_pass_indirect = False; sc.render.bake.use_pass_color = True
    for i, o in enumerate(O):
        for q in O: q.hide_render = q is not o      # chaque pièce cuit seule : elles se chevauchent à l'origine
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.bake(type="DIFFUSE" if kind == "col" else "NORMAL", margin=3, use_clear=i == 0)
    img.filepath_raw = OUT + "train_%s.jpg" % kind; img.file_format = "JPEG"; sc.render.image_settings.quality = 88; img.save()
for o in O: o.data.materials.clear(); o.select_set(True); print(o.name, "triangles", sum(len(p.vertices) - 2 for p in o.data.polygons))
bpy.ops.export_scene.gltf(filepath=OUT + "train.glb", use_selection=True, export_materials="NONE", export_yup=True)
