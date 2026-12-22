"""Manège de la foire Barnave : charpente modelée ici, chevaux cabrés tirés de la statue CC0 du catalogue (Poly Haven).
python -I tools/assets/make_carousel.py  ->  kit/haunt/manege.glb (« manege », « cheval ») + _col.jpg, _nor.jpg"""
import bpy, math, random, os
from mathutils import Vector, noise, Matrix
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../kit/haunt/"); PROPS = os.path.join(HERE, "../../kit/props/")
random.seed(1140)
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
red = painted("rouge", (.36, .03, .025), .40, scale=3.5, bump=.3)
cream = painted("creme", (.52, .44, .30), .40, scale=3.5, bump=.3)
gold = painted("dore", (.42, .26, .07), .42, scale=6., bump=.3)
teal = painted("bleu", (.035, .10, .105), .40, scale=3.5, bump=.3)
wood = material("bois", (.06, .045, .032), (.20, .145, .095), wood=True, bump=.8)
glass = material("miroir", (.010, .013, .016), (.035, .042, .048), scale=5., bump=.1)
coat = painted("robe", (.56, .50, .40), .375, scale=7., bump=.25)
mane = material("crin", (.02, .014, .01), (.07, .05, .036), scale=16., bump=.4)
leather = painted("selle", (.33, .025, .02), .38, scale=9., bump=.3)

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

# Plateau : marche, moulure dorée, lames rayonnantes.
lathe("socle", [(4.40, 0), (4.40, .16), (4.46, .19), (4.46, .27), (4.36, .30), (4.34, .36)], 64, [red, gold], lambda k, j: 1 if k in (1, 2, 3) else (0 if j // 4 % 2 else 0))
lathe("plancher", [(4.34, .36), (2.6, .368), (.72, .37)], 64, [wood])
for k in range(32):   # joints entre lames
    a = math.tau * k / 32; d = Vector((math.cos(a), math.sin(a), 0))
    tube("joint", [d * .74 + Vector((0, 0, .368)), d * 4.33 + Vector((0, 0, .362))], lambda t, a: .008, 4, mane, cap=False)
# Fût : huit miroirs ternis dans des cadres dorés, panneaux peints dessous.
lathe("fut", [(.80, .36), (.80, .52), (.70, .56), (.70, 1.42), (.76, 1.46), (.76, 1.56), (.68, 1.60), (.68, 2.95), (.76, 3.0), (.80, 3.12), (.98, 3.36), (1.10, 3.62)], 8, [gold, teal, glass, red], lambda k, j: {2: 1 + 2 * (j % 2), 6: 2, 9: 3, 10: 1}.get(k, 0))
for j in range(8):
    a = math.tau * j / 8; d = Vector((math.cos(a), math.sin(a), 0))
    tube("arete", [d * .72 + Vector((0, 0, z)) for z in (.5, 1.2, 2.2, 3.05)], lambda t, a: .034 + .006 * math.sin(t * 40), 6, gold)
# Charpente du toit et chapiteau : vingt-quatre laizes qui pendent entre les bras, lambrequin festonné.
for j in range(12):
    a = math.tau * j / 12; d = Vector((math.cos(a), math.sin(a), 0))
    tube("bras", [d * .5 + Vector((0, 0, 3.55)), d * 2.5 + Vector((0, 0, 3.72)), d * 4.45 + Vector((0, 0, 3.74))], lambda t, a: .045, 5, wood)
n = 96
def sag(k, j, a):
    u = (j % 8) / 8; s = math.sin(u * math.pi); f = [0, .35, .8, 1., .7, .1, 0][min(k, 6)]
    return (0, -.10 * s * f)
lathe("toile", [(4.56, 3.78), (3.8, 4.02), (2.9, 4.30), (2.0, 4.60), (1.1, 4.94), (.35, 5.26), (.05, 5.36)], n, [red, cream], lambda k, j: j // 4 % 2, sag)
o = lathe("dessous", [(.05, 5.33), (.35, 5.23), (1.1, 4.90), (2.0, 4.56), (2.9, 4.26), (3.8, 3.98), (4.54, 3.76)], n, [red, cream], lambda k, j: j // 4 % 2, lambda k, j, a: sag(6 - k, j, a))
def scallop(k, j, a):
    return (0, -.13 * abs(math.sin(j / 4 * math.pi)) if k == 0 else 0)
lathe("lambrequin", [(4.60, 3.44), (4.63, 3.62), (4.60, 3.80)], n, [cream, red, gold], lambda k, j: 2 if k == 1 and False else (j // 4 + 1) % 2, scallop)
lathe("lambrequin2", [(4.585, 3.80), (4.615, 3.62), (4.585, 3.44)], n, [cream, red], lambda k, j: (j // 4 + 1) % 2, lambda k, j, a: scallop(2 - k, j, a))
lathe("jonc", [(4.62, 3.76), (4.68, 3.79), (4.62, 3.84), (4.57, 3.80)], 48, [gold])
lathe("fleuron", [(.10, 5.30), (.16, 5.40), (.07, 5.50), (.13, 5.62), (.05, 5.78), (.0, 5.98)], 10, [gold])

# --- Cheval -----------------------------------------------------------------------------------------------------
ride = parts; parts = []
before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=PROPS + "props.glb")
new = [x for x in bpy.data.objects if x not in before]
src = next(x for x in new if x.name.startswith("cheval_bronze") and x.type == "MESH")
me = src.data.copy(); me.transform(src.matrix_world); [bpy.data.objects.remove(x) for x in new if x.name]
me.materials.clear(); me.materials.append(coat); me.materials.append(mane)
horse = bpy.data.objects.new("cheval", me); sc.collection.objects.link(horse)
import bmesh
bm = bmesh.new(); bm.from_mesh(me)
z0 = min(v.co.z for v in bm.verts); H = max(v.co.z for v in bm.verts) - z0
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, z0 + H * .165), plane_no=(0, 0, 1), clear_inner=True)
bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary])
bmesh.ops.triangulate(bm, faces=bm.faces[:])
K = 1.45 / H
c = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
for v in bm.verts: v.co = Vector(((v.co.x - c.x) * K, (v.co.y - c.y) * K, (v.co.z - c.z) * K))
xs = [v.co.x for v in bm.verts]; ys = [v.co.y for v in bm.verts]; print("cheval", min(xs), max(xs), min(ys), max(ys))
bm.to_mesh(me); bm.free(); me.validate()
for p in me.polygons: p.use_smooth = True
nimg = bpy.data.images.load(PROPS + "props2_nor.jpg"); nimg.colorspace_settings.name = "Non-Color"
nt = coat.node_tree; t = nt.nodes.new("ShaderNodeTexImage"); t.image = nimg; uvn = nt.nodes.new("ShaderNodeUVMap"); uvn.uv_map = me.uv_layers[0].name; nt.links.new(uvn.outputs[0], t.inputs[0])
nm = nt.nodes.new("ShaderNodeNormalMap"); nm.uv_map = me.uv_layers[0].name; nt.links.new(t.outputs[0], nm.inputs["Color"])
bump = next(x for x in nt.nodes if x.type == "BUMP"); nt.links.new(nm.outputs[0], bump.inputs["Normal"])
parts.append(horse)
tube("mat", [Vector((0, 0, -1.6 + i * .21)) for i in range(21)], lambda t, a: .026 + .005 * math.sin(a * 2 + t * 130), 8, gold)
OLDUV = me.uv_layers[0].name

def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); o = bpy.context.object; o.name = name; o.data.name = name; return o
A = join(ride, "manege"); B = join([horse] + parts[1:], "cheval")
for o in (A, B):
    while len(o.data.uv_layers) and o is A: o.data.uv_layers.remove(o.data.uv_layers[0])
    u = o.data.uv_layers.new(name="cuisson"); o.data.uv_layers.active = u; u.active_render = True
bpy.ops.object.select_all(action="DESELECT"); A.select_set(True); B.select_set(True); bpy.context.view_layer.objects.active = A
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=1.1, island_margin=.002); bpy.ops.object.mode_set(mode="OBJECT")
# Le cheval, vu de près, prend un tiers de la planche ; le manège le reste.
def fit(o, x, y, w, h):
    d = o.data.uv_layers["cuisson"].data; us = [q.uv.copy() for q in d]
    a = [min(q[i] for q in us) for i in (0, 1)]; b = [max(q[i] for q in us) for i in (0, 1)]
    for q, u in zip(d, us): q.uv = (x + (u[0] - a[0]) / (b[0] - a[0]) * w, y + (u[1] - a[1]) / (b[1] - a[1]) * h)
for o in (B, A):
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=1.1, island_margin=.003); bpy.ops.object.mode_set(mode="OBJECT")
fit(B, .002, .702, .996, .296); fit(A, .002, .002, .996, .694)
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 5
imgs = {}
for kind in ("col", "nor"):
    img = imgs[kind] = bpy.data.images.new(kind, 1536, 1536); img.colorspace_settings.name = "sRGB" if kind == "col" else "Non-Color"
    for m in {m for o in (A, B) for m in o.data.materials}:
        n = m.node_tree.nodes.new("ShaderNodeTexImage"); n.image = img; n.select = True; m.node_tree.nodes.active = n
    sc.render.bake.use_pass_direct = sc.render.bake.use_pass_indirect = False; sc.render.bake.use_pass_color = True
    for i, o in enumerate((A, B)):
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
        sc.render.bake.use_clear = i == 0
        bpy.ops.object.bake(type="DIFFUSE" if kind == "col" else "NORMAL", margin=4, use_clear=i == 0)
    img.filepath_raw = OUT + "manege_%s.jpg" % kind; img.file_format = "JPEG"; sc.render.image_settings.quality = 88; img.save()
for o in (A, B):
    o.data.materials.clear()
    for l in [l for l in o.data.uv_layers if l.name != "cuisson"]: o.data.uv_layers.remove(l)
    o.select_set(True); print(o.name, "triangles", sum(len(p.vertices) - 2 for p in o.data.polygons))
bpy.ops.export_scene.gltf(filepath=OUT + "manege.glb", use_selection=True, export_materials="NONE", export_yup=True)
