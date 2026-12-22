"""Épouvantail de la ferme des Aubrac : modelé, peint et cuit ici, sans ressource externe.
python -I tools/assets/make_scarecrow.py  ->  kit/haunt/epouvantail.glb + _col.jpg, _nor.jpg"""
import bpy, math, random, sys, os
from mathutils import Vector, noise, Matrix
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../kit/haunt/")
random.seed(1887)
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

# --- Matières peintes (Z = haut, face vers -Y) ------------------------------------------------------------------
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

HEAD = Vector((.012, -.03, 1.80))
EYES = [HEAD + Vector((-.058, -.135, .03)), HEAD + Vector((.052, -.137, .018))]
wood = material("bois", (.05, .035, .024), (.17, .12, .08), wood=True, bump=.9)
sack = material("sac", (.20, .145, .08), (.40, .31, .19), weave=62., bump=.45,
    extra=[(e, .034, .010, (.003, .002, .002)) for e in EYES] + [(e, .042, .05, (.34, .22, .15)) for e in EYES] + [(HEAD + Vector((0, -.13, -.062)), .02, .075, (.36, .15, .11))])
coat = material("veste", (.035, .033, .035), (.115, .10, .088), bump=.55, scale=22.)
felt = material("feutre", (.022, .017, .014), (.085, .066, .05), scale=16., bump=.5)
straw = material("paille", (.22, .15, .05), (.55, .42, .19), scale=30., bump=.3)
cord = material("corde", (.10, .07, .04), (.30, .23, .14), scale=60., bump=1.)

def nz(p, s, k=0.): return noise.noise(Vector((p[0] * s + k, p[1] * s, p[2] * s)))

# --- Poteau et traverse -----------------------------------------------------------------------------------------
tube("poteau", [Vector((.012 * math.sin(i * .9), .02 * math.sin(i * .6), -.12 + i * .205)) for i in range(11)], lambda t, a: .046 - .008 * t + .006 * math.sin(a * 3 + t * 9), 9, wood)
tube("bras", [Vector((-.92 + i * .23, .03 + .012 * math.sin(i * 1.7), 1.47 + .012 * i + .01 * math.sin(i * 2.1))) for i in range(9)], lambda t, a: .031 + .005 * math.sin(a * 2 + t * 12), 8, wood)

# --- Veste : buste creux, plis, ourlet déchiqueté, manches qui pendent sous la traverse --------------------------
vs, fs = [], []
N, K = 44, 17
prof = [(.50, .30), (.58, .292), (.68, .272), (.78, .25), (.88, .228), (.96, .212), (1.02, .20), (1.10, .212), (1.18, .226), (1.26, .236), (1.34, .238), (1.42, .228), (1.48, .20), (1.53, .155), (1.57, .112), (1.60, .088), (1.635, .10)]
for k, (z, r) in enumerate(prof):
    for j in range(N):
        a = math.tau * j / N
        fold = (.034 * math.sin(a * 7 + 1.3 * math.sin(a * 2)) + .018 * math.sin(a * 13 + 2)) * max(0., (1.05 - z) / .55)
        p = Vector((math.cos(a) * (r + fold) * 1.05, math.sin(a) * (r + fold) * .62, z))
        q = nz(p, 6.) * .028 + nz(p, 14., 5.) * .010
        p += Vector((math.cos(a), math.sin(a), 0)) * q
        if k < 2: p.z += (.10 * nz((math.cos(a) * 2.6, math.sin(a) * 2.6, 1), 2.2) + .05 * abs(math.sin(a * 5.5))) * (1. if k == 0 else .45)
        if abs(math.cos(a)) > .8 and 1.36 < z < 1.5: p.x *= 1.06
        vs.append(p)
for k in range(K - 1):
    for j in range(N):
        a = math.tau * (j + .5) / N
        if k < 5 and abs(((a - math.pi * 1.5 + math.pi) % math.tau) - math.pi) < .16 * (5 - k) / 5: continue   # pans ouverts devant
        if k < 2 and j in (5, 6, 19, 30, 31): continue                                                      # accrocs
        fs.append((k * N + j, k * N + (j + 1) % N, (k + 1) * N + (j + 1) % N, (k + 1) * N + j))
body = mesh("veste", vs, fs, coat)
for s in (-1, 1):
    path = [Vector((s * (.13 + .62 * t), .028, 1.455 + (.012 * s * t * 4) + .012 * math.sin(t * 7) - .035 * t * t)) for t in [i / 13 for i in range(14)]]
    def rad(t, a, s=s):
        hang = max(0., -math.cos(a - (math.pi * .5 if True else 0)))
        return (.098 - .012 * t + .03 * t * t) * (1 + .10 * math.sin(t * 34 + a * 2) + .07 * math.sin(t * 19 - a * 3)) + .012 * nz((t * 4, math.cos(a), math.sin(a) + s), 2.) + (.02 * math.sin(a * 5) if t > .9 else 0)
    o = tube("manche", path, rad, 18, coat, cap=False)
    for v in o.data.vertices:   # l'étoffe tombe sous la traverse
        d = v.co.z - 1.46
        if d < 0: v.co.z += d * .55
for (z, r, w) in ((1.03, .222, .014), (1.612, .098, .012)):
    ring = [Vector((math.cos(a) * r * (1.02 if z < 1.2 else 1.), math.sin(a) * r * (.66 if z < 1.2 else .8), z + .012 * math.sin(a * 2 + 1))) for a in [math.tau * i / 26 for i in range(27)]]
    tube("corde", ring, lambda t, a, w=w: w * (1 + .22 * math.sin(a * 3 + t * 150)), 6, cord, cap=False)
tube("bout", [Vector((.05 + .012 * math.sin(i), -.155 - .01 * i, 1.03 - i * .055)) for i in range(6)], lambda t, a: .011 - .003 * t, 6, cord)

# --- Tête : sac bourré, fronces au cou, orbites enfoncées, bouche recousue ---------------------------------------
bpy.ops.mesh.primitive_uv_sphere_add(segments=36, ring_count=24, radius=1.); h = bpy.context.object; h.name = "tete"
h.data.materials.append(sack)
for v in h.data.vertices:
    p = v.co.copy(); a = math.atan2(p.y, p.x)
    q = Vector((p.x * .142, p.y * .150, p.z * .168))
    low = max(0., -p.z - .35) / .65
    q.x *= 1 - .50 * low; q.y *= 1 - .50 * low; q.z -= .035 * low
    q *= 1 + .10 * low * math.sin(a * 11 + 1) + .05 * nz(p, 1.7) + .03 * nz(p, 4., 3.)
    q.x += .012 * p.z
    w = HEAD + q
    for e in EYES:
        d = (w - e).length
        w.y += .045 * math.exp(-(d / .034) ** 2)
    m = abs(w.z - (HEAD.z - .062 + 2.2 * (w.x - HEAD.x) ** 2))
    if p.y < -.2 and abs(w.x - HEAD.x) < .085: w.y += .014 * math.exp(-(m / .010) ** 2)
    w.y -= .010 * math.exp(-((w - HEAD - Vector((0, -.15, -.015))).length / .03) ** 2)   # bosse du nez
    v.co = w
for p in h.data.polygons: p.use_smooth = True
parts.append(h)
bpy.context.view_layer.update()
def front(x, z):
    ok, at, n, i = h.ray_cast(Vector((x, -1, z)), Vector((0, 1, 0))); return at if ok else Vector((x, -.17, z))
for i in range(11):   # points de couture en travers de la bouche
    x = HEAD.x - .078 + i * .0156; z = HEAD.z - .062 + 2.2 * (x - HEAD.x) ** 2
    t = .012 + .004 * random.random(); k = random.uniform(-.004, .004)
    a, b = front(x - k, z + t), front(x + k, z - t)
    mid = (a + b) / 2 + Vector((0, -.007, 0))
    tube("point", [a + Vector((0, .003, 0)), mid, b + Vector((0, .003, 0))], lambda t, a: .0036, 5, felt)
seam = [front(HEAD.x - .02 + .006 * math.sin(i), HEAD.z + .05 + i * .016) + Vector((0, -.001, 0)) for i in range(6)]
tube("cicatrice", seam, lambda t, a: .0026, 5, felt)
for i in range(5):
    p = seam[i]; tube("point", [p + Vector((-.011, .002, .002)), p + Vector((0, -.004, 0)), p + Vector((.011, .002, -.002))], lambda t, a: .0022, 5, felt)

# --- Chapeau affaissé -------------------------------------------------------------------------------------------
vs, fs = [], []; N = 40
prof = [(.128, .118), (.20, .108), (.262, .098), (.30, .092), (.232, .112), (.150, .122), (.140, .150), (.130, .215), (.112, .258), (.085, .272), (.05, .262), (0., .235)]
for k, (r, z) in enumerate(prof):
    for j in range(N):
        a = math.tau * j / N; brim = max(0., (r - .14) / .16)
        droop = -.05 * brim * brim * (1 + .9 * math.sin(a * 2 + .6) + .5 * math.sin(a * 3 + 2)) + .012 * brim * math.sin(a * 9)
        rr = r * (1 + .06 * brim * math.sin(a * 5 + 1)) + .012 * nz((math.cos(a), math.sin(a), z * 4), 2.5)
        dz = -.035 * math.exp(-((math.cos(a) * r) / .05) ** 2) if k >= 9 else 0
        vs.append(HEAD + Vector((math.cos(a) * rr * 1.02, math.sin(a) * rr * 1.06, z + droop + dz - .012)))
for k in range(len(prof) - 1):
    for j in range(N): fs.append((k * N + j, k * N + (j + 1) % N, (k + 1) * N + (j + 1) % N, (k + 1) * N + j))
hat = mesh("chapeau", vs, fs, felt)
hat.data.transform(Matrix.Translation(HEAD) @ Matrix.Translation((0, .012, .022)) @ Matrix.Rotation(-.17, 4, "X") @ Matrix.Rotation(-.13, 4, "Y") @ Matrix.Translation(-HEAD))

# --- Paille : poignets, col, ourlet, trous ----------------------------------------------------------------------
vs, fs = [], []
def blade(p, d, l, w=.006):
    s = d.cross(Vector((random.random() - .5, random.random() - .5, random.random() - .5))).normalized() * w
    bend = Vector((0, 0, -l * random.uniform(.05, .35)))
    i = len(vs); mid = p + d * l * .55 + bend * .3; vs.extend([p - s, p + s, mid + s * .8, mid - s * .8, p + d * l + bend])
    fs.extend([(i, i + 1, i + 2, i + 3), (i + 3, i + 2, i + 4)])
def rnd(k): return Vector((random.gauss(0, k), random.gauss(0, k), random.gauss(0, k)))
for s in (-1, 1):
    for i in range(70): blade(Vector((s * .68, .028, 1.435)) + rnd(.03), (Vector((s, 0, -.25)) + rnd(.33)).normalized(), random.uniform(.12, .30))
for i in range(60):
    a = random.random() * math.tau; blade(Vector((math.cos(a) * .07, math.sin(a) * .055, 1.60)), (Vector((math.cos(a), math.sin(a), .35)) + rnd(.35)).normalized(), random.uniform(.06, .15))
for i in range(90):
    a = random.random() * math.tau; blade(Vector((math.cos(a) * .2, math.sin(a) * .11, .74 + random.random() * .1)), (Vector((math.cos(a) * .35, math.sin(a) * .3, -1)) + rnd(.25)).normalized(), random.uniform(.16, .36))
for i in range(22): blade(HEAD + Vector((random.uniform(-.13, .13), random.uniform(-.05, .1), .10)), (Vector((random.uniform(-1, 1), -.2, -.55)) + rnd(.2)).normalized(), random.uniform(.05, .13), .004)
mesh("paille", vs, fs, straw, False)

# --- Un seul maillage, dépliage, cuisson ------------------------------------------------------------------------
bpy.ops.object.select_all(action="DESELECT")
for o in parts: o.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.join(); o = bpy.context.object; o.name = "epouvantail"
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=.004); bpy.ops.object.mode_set(mode="OBJECT")
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 6
S = 1024
for kind in ("col", "nor"):
    img = bpy.data.images.new(kind, S, S); img.colorspace_settings.name = "sRGB" if kind == "col" else "Non-Color"
    for m in o.data.materials:
        n = m.node_tree.nodes.new("ShaderNodeTexImage"); n.image = img; m.node_tree.nodes.active = n
    if kind == "col":
        for m in o.data.materials: pass
        sc.render.bake.use_pass_direct = sc.render.bake.use_pass_indirect = False; sc.render.bake.use_pass_color = True
        bpy.ops.object.bake(type="DIFFUSE", margin=6)
    else: bpy.ops.object.bake(type="NORMAL", margin=6)
    img.filepath_raw = OUT + "epouvantail_%s.jpg" % kind; img.file_format = "JPEG"; sc.render.image_settings.quality = 90; img.save()
o.data.materials.clear()
bpy.ops.export_scene.gltf(filepath=OUT + "epouvantail.glb", use_selection=True, export_materials="NONE", export_yup=True)
print("triangles", sum(len(p.vertices) - 2 for p in o.data.polygons))
