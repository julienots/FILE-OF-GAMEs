"""Step 2 of the sailor pipeline (run with Blender's Python, bpy):
morphed MakeHuman body (body.npz from mh_body.py) -> rigged, clothed, textured sailor exported as glTF.
usage: python build_sailor.py body.npz out_dir [--elder] [--preview]"""
import bpy, bmesh, json, math, sys, os
import numpy as np
from mathutils import Vector, Matrix

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
NPZ, OUT = ARGS[0], ARGS[1]
ELDER = '--elder' in ARGS
PREVIEW = '--preview' in ARGS
HEIGHT = 1.76 if not ELDER else 1.72
os.makedirs(OUT, exist_ok=True)

D = np.load(NPZ, allow_pickle=False)
V = D['v'].copy(); VT = D['vt']; FV = D['fv']; FT = D['ft']
BONES = json.loads(str(D['bones'])); WEIGHTS = json.loads(str(D['weights']))

# ------------------------------------------------------------------ units / axes
used = np.unique(FV[FV >= 0])
ymin = V[used, 1].min(); ymax = V[used, 1].max()
S = HEIGHT / (ymax - ymin)

def smooth_weights(obj, factor=0.5, repeat=12, limit=4):
    """Laplacian-smooth every vertex group over the mesh edges, keep the 4 strongest, normalise."""
    import numpy as np
    me = obj.data
    nv = len(me.vertices); ng = len(obj.vertex_groups)
    if ng == 0 or nv == 0:
        return
    W = np.zeros((nv, ng), dtype=np.float64)
    for v in me.vertices:
        for ge in v.groups:
            if ge.group < ng:
                W[v.index, ge.group] = ge.weight
    ed = np.zeros(len(me.edges) * 2, dtype=np.int64)
    me.edges.foreach_get('vertices', ed)
    ed = ed.reshape(-1, 2)
    # the solidify inner shell is only joined to the outer one at the rims: link every vertex to its
    # close neighbours across the gap so both shells end up with the same weights (else the inner
    # shell pokes through the outer one at the elbow)
    from scipy.spatial import cKDTree
    co = np.zeros(nv * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    pairs = cKDTree(co).query_pairs(r=0.011, output_type='ndarray')
    if len(pairs):
        ed = np.concatenate([ed, pairs.astype(np.int64)])
    deg = np.bincount(ed.ravel(), minlength=nv).astype(np.float64)
    deg[deg == 0] = 1.0
    for _ in range(repeat):
        acc = np.zeros_like(W)
        np.add.at(acc, ed[:, 0], W[ed[:, 1]])
        np.add.at(acc, ed[:, 1], W[ed[:, 0]])
        W = W * (1.0 - factor) + (acc / deg[:, None]) * factor
    # inner shell vertex i+n is the solidify copy of outer vertex i: give it exactly the same weights
    n = int(obj.get('shell_n', 0))
    if n and nv >= 2 * n:
        d = np.linalg.norm(co[n:2 * n] - co[:n], axis=1)
        print(obj.name, 'shell pairing: median gap', float(np.median(d)), 'max', float(d.max()))
        if np.median(d) < 0.02:
            W[n:2 * n] = W[:n]
    order = np.argsort(-W, axis=1)
    keep = np.zeros_like(W, dtype=bool)
    np.put_along_axis(keep, order[:, :limit], True, axis=1)
    W[~keep] = 0.0
    W[W < 1e-4] = 0.0
    tot = W.sum(axis=1, keepdims=True); tot[tot == 0] = 1.0
    W /= tot
    for gi, vg in enumerate(obj.vertex_groups):
        idx = np.nonzero(W[:, gi] > 0.0)[0]
        allv = list(range(nv))
        vg.remove(allv)
        for i in idx:
            vg.add([int(i)], float(W[i, gi]), 'REPLACE')

def to_bl(p):  # MakeHuman (x, y up, z front) -> Blender (x, y back->front = -z, z up); feet at 0
    return Vector(((p[0]) * S, -(p[2]) * S, (p[1] - ymin) * S))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ------------------------------------------------------------------ body mesh
remap = -np.ones(len(V), dtype=np.int64); remap[used] = np.arange(len(used))
me = bpy.data.meshes.new('Body')
verts = [to_bl(V[i]) for i in used]
faces = [[int(remap[i]) for i in f if i >= 0] for f in FV]
me.from_pydata(verts, [], faces)
me.update()
uvl = me.uv_layers.new(name='UVMap')
li = 0
for fi, poly in enumerate(me.polygons):
    tl = [t for t in FT[fi] if t >= 0]
    for k, loop in enumerate(poly.loop_indices):
        uvl.data[loop].uv = VT[tl[k]] if k < len(tl) else (0, 0)
body = bpy.data.objects.new('Body', me)
scene.collection.objects.link(body)
for p in me.polygons:
    p.use_smooth = True

# ------------------------------------------------------------------ skeleton (simplified for mobile)
KEEP_PREFIX = ('root', 'spine', 'neck', 'head', 'clavicle', 'shoulder01', 'upperarm', 'lowerarm', 'wrist',
               'metacarpal', 'finger', 'pelvis', 'upperleg', 'lowerleg', 'foot', 'toe1-1')
def kept(b):
    return b.startswith(KEEP_PREFIX)
def keep_ancestor(b):
    while b is not None and not kept(b):
        b = BONES[b]['parent']
    return b

arm_data = bpy.data.armatures.new('Rig')
rig = bpy.data.objects.new('Rig', arm_data)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='EDIT')
order = []
def visit(b):
    if b in order: return
    p = BONES[b]['parent']
    if p is not None: visit(p)
    order.append(b)
for b in BONES: visit(b)
ebs = {}
for b in order:
    if not kept(b): continue
    d = BONES[b]
    eb = arm_data.edit_bones.new(b)
    eb.head = to_bl(d['head']); eb.tail = to_bl(d['tail'])
    if (eb.tail - eb.head).length < 1e-4:
        eb.tail = eb.head + Vector((0, 0, 0.02))
    if d['plane']:
        a, bb, c = [to_bl(p) for p in d['plane']]
        n = (bb - a).cross(c - a)
        if n.length > 1e-8:
            eb.align_roll(n.normalized())
    pa = keep_ancestor(d['parent']) if d['parent'] else None
    if pa: eb.parent = ebs[pa]
    ebs[b] = eb
bpy.ops.object.mode_set(mode='OBJECT')

def bind(obj, weights):
    for b, lst in weights.items():
        vg = obj.vertex_groups.get(b) or obj.vertex_groups.new(name=b)
        for vi, w in lst:
            vg.add([vi], w, 'ADD')
    mod = obj.modifiers.new('Armature', 'ARMATURE'); mod.object = rig
    obj.parent = rig

bw = {}
for b, lst in WEIGHTS.items():
    k = keep_ancestor(b)
    if k is None: continue
    for vi, w in lst:
        r = remap[vi]
        if r >= 0:
            bw.setdefault(k, []).append((int(r), w))
bind(body, bw)
print('bones kept', len(arm_data.bones), 'body verts', len(me.vertices), 'faces', len(me.polygons))

def save_preview(path, cam_loc, target, lens=50, res=(800, 1000)):
    cam = bpy.data.objects.get('Cam') or bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam'))
    if cam.name not in scene.collection.objects: scene.collection.objects.link(cam)
    cam.location = cam_loc
    d = Vector(target) - Vector(cam_loc)
    cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    cam.data.lens = lens
    scene.camera = cam
    if not bpy.data.objects.get('Sun'):
        sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN'))
        sun.data.energy = 3.0; sun.rotation_euler = (0.9, 0.2, 0.6)
        scene.collection.objects.link(sun)
        w = bpy.data.worlds.new('W'); scene.world = w; w.use_nodes = True
        w.node_tree.nodes['Background'].inputs[0].default_value = (0.55, 0.62, 0.7, 1)
        w.node_tree.nodes['Background'].inputs[1].default_value = 0.8
    scene.render.engine = 'CYCLES'; scene.cycles.samples = 24; scene.cycles.device = 'CPU'
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


# ------------------------------------------------------------------ eyes
EV = D['ev']; EVT = D['evt']; EFV = D['efv']; EFT = D['eft']
eme = bpy.data.meshes.new('Eyes')
eme.from_pydata([to_bl(p) for p in EV], [], [[int(i) for i in f if i >= 0] for f in EFV])
euv = eme.uv_layers.new(name='UVMap')
for fi, poly in enumerate(eme.polygons):
    tl = [t for t in EFT[fi] if t >= 0]
    for k, loop in enumerate(poly.loop_indices):
        euv.data[loop].uv = EVT[tl[k]]
    poly.use_smooth = True
eyes = bpy.data.objects.new('Eyes', eme)
scene.collection.objects.link(eyes)
bind(eyes, {'head': [(i, 1.0) for i in range(len(EV))]})

# ------------------------------------------------------------------ helpers
bm_body = bmesh.new(); bm_body.from_mesh(me); bm_body.verts.ensure_lookup_table()
bm_body.normal_update()
BODY_N = [v.normal.copy() for v in bm_body.verts]
BODY_P = [v.co.copy() for v in bm_body.verts]
dom = ['' for _ in range(len(me.vertices))]
domw = [0.0] * len(me.vertices)
for b, lst in bw.items():
    for vi, w in lst:
        if w > domw[vi]:
            domw[vi] = w; dom[vi] = b
def J(name, end='head'):
    return to_bl(BONES[name][end])
def is_any(b, prefixes):
    return b.startswith(tuple(prefixes))
HANDS = ('wrist', 'metacarpal', 'finger')
HEAD = ('head', 'neck02', 'neck03')
FEET = ('foot', 'toe')
ARMS = ('clavicle', 'shoulder', 'upperarm', 'lowerarm')
LEGS = ('upperleg', 'lowerleg')

def smoothstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)

EDGES = np.array([(e.vertices[0], e.vertices[1]) for e in me.edges])
def taubin(P, iters, lam=0.5, mu=-0.53):
    n = len(P)
    deg = np.bincount(EDGES.ravel(), minlength=n).astype(float)[:, None]
    deg[deg == 0] = 1
    for it in range(iters):
        for f in (lam, mu):
            acc = np.zeros_like(P)
            np.add.at(acc, EDGES[:, 0], P[EDGES[:, 1]])
            np.add.at(acc, EDGES[:, 1], P[EDGES[:, 0]])
            P = P + f * (acc / deg - P)
    return P

BODY_SMOOTH = None
def make_garment(name, keep_vert, cuts, offset_fn, smooth=8, thickness=0.006, voxel=None, decimate=None, ref_smooth=True):
    bm = bm_body.copy()
    bm.verts.ensure_lookup_table()
    # offset every vertex first (indices still match the body), then delete and cut
    for v in bm.verts:
        src = v.index
        v.co = BODY_P[src] + BODY_N[src] * offset_fn(BODY_P[src], dom[src])
    if smooth:
        # strong blur (cloth does not follow muscles), then push back out so it never sinks into the body
        P = np.array([v.co[:] for v in bm.verts])
        P = taubin(P, smooth, lam=0.5, mu=0.0)
        BP = BODY_SMOOTH if ref_smooth else np.array([p[:] for p in BODY_P]); BN = BODY_NS if ref_smooth else np.array([n[:] for n in BODY_N])
        minoff = np.array([offset_fn(BODY_P[i], dom[i]) for i in range(len(BP))])[:, None] * 0.8
        for it in range(3):
            d = ((P - BP) * BN).sum(axis=1, keepdims=True)
            P = P + BN * np.maximum(minoff - d, 0.0)
            P = taubin(P, 4)
        for v in bm.verts:
            v.co = Vector(P[v.index])
    kill = [f for f in bm.faces if not all(keep_vert(v.index) for v in f.verts)]
    bmesh.ops.delete(bm, geom=kill, context='FACES')
    bm.verts.ensure_lookup_table()
    for cut in cuts:
        pt, nrm = cut[0], cut[1]
        region = cut[2] if len(cut) > 2 else None  # optional predicate limiting the cut to one limb
        if region:
            faces = [f for f in bm.faces if all(region(v.co) for v in f.verts)]
            geom = list({v for f in faces for v in f.verts}) + list({e for f in faces for e in f.edges}) + faces
        else:
            geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=pt, plane_no=nrm, clear_outer=True)
    # drop tiny islands left by the cuts
    bm.verts.ensure_lookup_table()
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context='VERTS')
    gme = bpy.data.meshes.new(name)
    bm.to_mesh(gme); bm.free()
    obj = bpy.data.objects.new(name, gme)
    scene.collection.objects.link(obj)
    for p in gme.polygons: p.use_smooth = True
    bpy.context.view_layer.objects.active = obj
    for o in bpy.context.selected_objects: o.select_set(False)
    obj.select_set(True)
    if thickness:
        m = obj.modifiers.new('Solid', 'SOLIDIFY')
        m.thickness = thickness; m.offset = -1.0; m.use_rim = True; m.use_even_offset = False
        n_outer = len(obj.data.vertices)
        bpy.ops.object.modifier_apply(modifier='Solid')
        if not voxel and not decimate:
            obj['shell_n'] = n_outer
    if voxel:
        m = obj.modifiers.new('Remesh', 'REMESH')
        m.mode = 'VOXEL'; m.voxel_size = voxel; m.use_smooth_shade = True
        bpy.ops.object.modifier_apply(modifier='Remesh')
        m = obj.modifiers.new('Smooth2', 'SMOOTH')
        m.iterations = 6; m.factor = 0.6
        bpy.ops.object.modifier_apply(modifier='Smooth2')
    if decimate:
        m = obj.modifiers.new('Dec', 'DECIMATE')
        m.ratio = decimate
        bpy.ops.object.modifier_apply(modifier='Dec')
    for p in obj.data.polygons: p.use_smooth = True
    return obj

BODY_SMOOTH = taubin(np.array([p[:] for p in BODY_P]), 25, lam=0.5, mu=0.0)
BODY_NS = taubin(np.array([n[:] for n in BODY_N]), 25, lam=0.5, mu=0.0)
BODY_NS /= np.maximum(np.linalg.norm(BODY_NS, axis=1, keepdims=True), 1e-6)
# key landmarks
neck_base = J('neck01'); neck_dir = (J('neck01', 'tail') - J('neck01')).normalized()
wristL = J('wrist.L'); wristR = J('wrist.R')
fadirL = (J('lowerarm02.L', 'tail') - J('lowerarm01.L')).normalized()
fadirR = (J('lowerarm02.R', 'tail') - J('lowerarm01.R')).normalized()
eyeL = J('eye.L'); eyeR = J('eye.R'); eye_z = (eyeL.z + eyeR.z) * 0.5
knee_z = J('lowerleg01.L').z
hip_z = J('upperleg01.L').z
print('landmarks: neck', neck_base, 'eye_z', eye_z, 'knee_z', knee_z, 'hip_z', hip_z)

# --- oilskin jacket: hangs to mid-thigh, loose at the waist, cuffs just above the wrist
hem_z = hip_z - 0.04
def jacket_off(p, b):
    if is_any(b, ('upperarm', 'lowerarm', 'shoulder')):
        return 0.024
    # boxy oilskin: loose from the chest down, hangs straight over the belly and hips
    return 0.026 + 0.03 * smoothstep(1.32, 1.05, p.z)
jacket = make_garment('Jacket',
    lambda i: not is_any(dom[i], HANDS + ('head', 'neck03') + FEET + ('lowerleg',)),
    [(neck_base + neck_dir * 0.035, neck_dir),
     (wristL - fadirL * 0.035, fadirL, lambda c: c.x > 0.12), (wristR - fadirR * 0.035, fadirR, lambda c: c.x < -0.12),
     (Vector((0, 0, hem_z)), Vector((0, 0, -1)))],
    jacket_off, smooth=150, thickness=0.007)

# --- trousers: straight canvas work trousers, tucked into the boots
boot_top = knee_z - 0.13
def pants_off(p, b):
    return 0.014 + 0.006 * smoothstep(knee_z + 0.15, knee_z - 0.05, p.z)
pants = make_garment('Trousers',
    lambda i: not is_any(dom[i], HANDS + ARMS + HEAD + FEET),
    [(Vector((0, 0, hip_z + 0.10)), Vector((0, 0, 1))), (Vector((0, 0, boot_top - 0.04)), Vector((0, 0, -1)))],
    pants_off, smooth=20, thickness=0.005, ref_smooth=False)

# --- rubber boots and knit beanie: convex hulls of offset body points (that is their real shape)
def hull_obj(name, pts, cap_cut, subdiv=2, smooth_it=4, dec=None):
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in pts]
    bmesh.ops.convex_hull(bm, input=vs)
    bm.verts.ensure_lookup_table()
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context='VERTS')
    # remove the flat cap where the hull closes the opening (boot top / beanie rim)
    pt, nrm = cap_cut
    cap = [f for f in bm.faces if all((v.co - pt).dot(nrm) > -0.004 for v in f.verts)]
    bmesh.ops.delete(bm, geom=cap, context='FACES')
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=subdiv, use_grid_fill=True, smooth=0.0)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    # isotropic-ish remesh by repeated edge subdivision, then Taubin smoothing with the rim pinned
    for it in range(3):
        long_e = [e for e in bm.edges if e.calc_length() > 0.025]
        if not long_e: break
        bmesh.ops.subdivide_edges(bm, edges=long_e, cuts=1, use_grid_fill=False)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.verts.ensure_lookup_table(); bm.verts.index_update()
    E = np.array([(e.verts[0].index, e.verts[1].index) for e in bm.edges])
    P = np.array([v.co[:] for v in bm.verts]); pin = np.array([v.is_boundary for v in bm.verts])
    P0 = P.copy()
    deg = np.bincount(E.ravel(), minlength=len(P)).astype(float)[:, None]; deg[deg == 0] = 1
    for it in range(smooth_it):
        for f in (0.5, -0.53):
            acc = np.zeros_like(P); np.add.at(acc, E[:, 0], P[E[:, 1]]); np.add.at(acc, E[:, 1], P[E[:, 0]])
            P = P + f * (acc / deg - P); P[pin] = P0[pin]
    for v in bm.verts: v.co = Vector(P[v.index])
    gme = bpy.data.meshes.new(name); bm.to_mesh(gme); bm.free()
    obj = bpy.data.objects.new(name, gme); scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    for o in bpy.context.selected_objects: o.select_set(False)
    obj.select_set(True)
    if dec:
        m = obj.modifiers.new('Dec', 'DECIMATE'); m.ratio = dec
        bpy.ops.object.modifier_apply(modifier='Dec')
    m = obj.modifiers.new('Solid', 'SOLIDIFY'); m.thickness = 0.005; m.offset = -1.0; m.use_rim = True
    bpy.ops.object.modifier_apply(modifier='Solid')
    for p in obj.data.polygons: p.use_smooth = True
    return obj

boot_parts = []
for side in (1, -1):
    pts = []
    for i, b in enumerate(dom):
        if is_any(b, FEET + ('lowerleg',)) and BODY_P[i].z < boot_top + 0.01 and BODY_P[i].x * side > 0:
            p = BODY_P[i] + BODY_N[i] * (0.009 + 0.01 * smoothstep(boot_top - 0.12, boot_top, BODY_P[i].z))
            p.z = max(p.z, -0.004)  # flat sole
            pts.append(p)
    boot_parts.append(hull_obj('Boot' + ('L' if side > 0 else 'R'), pts, (Vector((0, 0, boot_top)), Vector((0, 0, 1))), subdiv=0, smooth_it=30, dec=0.18))
bpy.ops.object.select_all(action='DESELECT')
for o in boot_parts: o.select_set(True)
bpy.context.view_layer.objects.active = boot_parts[0]
bpy.ops.object.join()
boots = boot_parts[0]; boots.name = 'Boots'

hy = J('head').y
# rim just above the brows at the front, down to the occiput at the back
hat_cut_pt = Vector((0, hy, eye_z + 0.0125)); hat_cut_n = Vector((0, -0.425, -1)).normalized()
pts = []
for i, b in enumerate(dom):
    if b == 'head' and (BODY_P[i] - hat_cut_pt).dot(hat_cut_n) < 0.0:
        pts.append(BODY_P[i] + BODY_N[i] * 0.012)
hat = hull_obj('Beanie', pts, (hat_cut_pt, hat_cut_n), subdiv=0, smooth_it=20, dec=0.45)
# folded brim: push the lowest band of the beanie outward a little
for v in hat.data.vertices:
    d = -(v.co - hat_cut_pt).dot(hat_cut_n)
    if d < 0.045:
        c = Vector((0, J('head').y, v.co.z))
        out = Vector((v.co.x, v.co.y - J('head').y, 0))
        if out.length > 1e-4:
            v.co += out.normalized() * 0.006 * (1 - d / 0.045)

# --- sweater roll neck visible at the jacket collar
collar = make_garment('Sweater',
    lambda i: is_any(dom[i], ('neck01', 'neck02', 'spine01', 'clavicle')),
    [(neck_base + neck_dir * 0.075, neck_dir), (neck_base - neck_dir * 0.02, -neck_dir)],
    lambda p, b: 0.012, smooth=10, thickness=0.006)

# hide body skin that is fully covered by clothes (saves triangles, avoids poke-through)
bmb = bmesh.new(); bmb.from_mesh(me)
cover = []
for f in bmb.faces:
    ok = True
    for v in f.verts:
        b = dom[v.index]; z = v.co.z
        inside = False
        if is_any(b, ('spine', 'pelvis', 'clavicle', 'shoulder', 'upperarm', 'breast', 'root')) and hem_z + 0.04 < z:
            inside = True
        if is_any(b, ('lowerarm',)) and (v.co - (wristL if v.co.x > 0 else wristR)).length > 0.09:
            inside = True
        if is_any(b, ('upperleg', 'pelvis', 'root')) and boot_top + 0.03 < z < hip_z + 0.12:
            inside = True
        if is_any(b, ('lowerleg', 'foot', 'toe')) and z < boot_top - 0.03:
            inside = True
        if is_any(b, ('lowerleg', 'upperleg')) and boot_top - 0.1 < z < hem_z:
            inside = True
        if not inside:
            ok = False; break
    if ok: cover.append(f)
bmesh.ops.delete(bmb, geom=cover, context='FACES')
bmb.to_mesh(me); bmb.free()
print('body faces after cover cut', len(me.polygons))

GARMENTS = [jacket, pants, boots, hat, collar]
for g in GARMENTS:
    print(g.name, 'faces', len(g.data.polygons))
# weights from the body (nearest surface interpolation)
for g in GARMENTS:
    bpy.context.view_layer.objects.active = g
    for o in bpy.context.selected_objects: o.select_set(False)
    g.select_set(True)
    m = g.modifiers.new('DT', 'DATA_TRANSFER')
    m.object = body; m.use_vert_data = True; m.data_types_verts = {'VGROUP_WEIGHTS'}
    m.vert_mapping = 'POLYINTERP_NEAREST'
    m.layers_vgroup_select_src = 'ALL'; m.layers_vgroup_select_dst = 'NAME'
    bpy.ops.object.datalayout_transfer(modifier='DT')
    bpy.ops.object.modifier_apply(modifier='DT')
    # smooth the transferred weights across the garment: nearest-surface transfer gives neighbouring
    # sleeve vertices to different arm bones and the elbow bend tore the sleeve open
    smooth_weights(g, factor=0.5, repeat=70, limit=4)
    am = g.modifiers.new('Armature', 'ARMATURE'); am.object = rig
    g.parent = rig

def flat_mat(name, col, rough=0.6):
    m = bpy.data.materials.new(name); m.use_nodes = True
    bsdf = m.node_tree.nodes['Principled BSDF']
    bsdf.inputs['Base Color'].default_value = (*col, 1); bsdf.inputs['Roughness'].default_value = rough
    return m

# ------------------------------------------------------------------ texturing
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tex_sailor as T
from PIL import Image
TEX_RES = 2048

# merge garments into one object (one material, one texture atlas); keep the garment id per face
GARMENT_IDS = {'Jacket': 0, 'Trousers': 1, 'Boots': 2, 'Beanie': 3, 'Sweater': 4}
for g in GARMENTS:
    g.data.materials.clear()
    for k in range(len(GARMENT_IDS)):
        g.data.materials.append(bpy.data.materials.get('G%d' % k) or bpy.data.materials.new('G%d' % k))
    gid = GARMENT_IDS[g.name]
    for poly in g.data.polygons:
        poly.material_index = gid
bpy.ops.object.select_all(action='DESELECT')
for g in GARMENTS: g.select_set(True)
bpy.context.view_layer.objects.active = jacket
bpy.ops.object.join()
clothes = jacket; clothes.name = 'Clothes'
bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(55), island_margin=0.004, area_weight=0.0, scale_to_bounds=True)
bpy.ops.mesh.select_all(action='DESELECT')
bpy.ops.object.mode_set(mode='OBJECT')
print('clothes faces', len(clothes.data.polygons))

def tri_data(obj):
    m = obj.data
    m.calc_loop_triangles()
    lt = m.loop_triangles
    n = len(lt)
    loops = np.zeros(n * 3, np.int64); lt.foreach_get('loops', loops)
    vidx = np.zeros(n * 3, np.int64); lt.foreach_get('vertices', vidx)
    mat = np.zeros(n, np.int64); lt.foreach_get('material_index', mat)
    co = np.zeros(len(m.vertices) * 3); m.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    vn = np.zeros(len(m.vertices) * 3); m.vertices.foreach_get('normal', vn); vn = vn.reshape(-1, 3)
    uv = np.zeros(len(m.loops) * 2); m.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)
    return uv[loops].reshape(n, 3, 2), co[vidx].reshape(n, 3, 3), vn[vidx].reshape(n, 3, 3), mat

def save_rgb(arr, path):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path)

# --- landmarks for the face
oris = [to_bl(BONES[b]['head']) for b in BONES if b.startswith('oris')]
MOUTH = sum(oris, Vector()) / len(oris)
CHIN = to_bl(BONES['jaw']['tail'])
HEADC = J('head')
EYEC = (eyeL + eyeR) * 0.5
print('mouth', MOUTH, 'chin', CHIN, 'eyes', EYEC)

def skin_textures(pos, nrm, mask):
    P = pos[mask]; N = nrm[mask]
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    face = (z > CHIN.z - 0.07) & (z < EYEC.z + 0.14)
    front = smoothstep_np(-0.1, -0.55, N[:, 1])
    base = np.array([0.74, 0.56, 0.46]) * np.ones((len(P), 1))
    tan = np.array([0.69, 0.49, 0.38])
    # weathered face and hands are more tanned than the rest
    expo = np.clip(face.astype(float) + (z < 1.0) * (ax > 0.2), 0, 1)[:, None]
    col = base * (1 - expo) + tan * expo
    blot = T.fbm(P * 38.0, 4)[:, None]
    col *= 0.93 + 0.14 * blot
    red = np.array([0.80, 0.44, 0.38])
    def gauss(c, r):
        return np.exp(-(((P - np.array(c)) ** 2).sum(1)) / (r * r))[:, None]
    cheeks = (gauss((0.042, EYEC.y + 0.01, EYEC.z - 0.035), 0.022) + gauss((-0.042, EYEC.y + 0.01, EYEC.z - 0.035), 0.022))
    nose = gauss((0.0, EYEC.y - 0.035, EYEC.z - 0.045), 0.016)
    ears = ((ax > 0.066) & face & (z > EYEC.z - 0.05) & (z < EYEC.z + 0.03)).astype(float)[:, None]
    col = col * (1 - 0.35 * np.clip(cheeks + nose + ears * 0.6, 0, 1)) + red * 0.35 * np.clip(cheeks + nose + ears * 0.6, 0, 1)
    # lips
    lip = ((x / 0.025) ** 2 + ((z - MOUTH.z) / 0.0085) ** 2 < 1.0) & (y < MOUTH.y + 0.012)
    lipm = lip.astype(float)[:, None] * front[:, None]
    col = col * (1 - 0.55 * lipm) + np.array([0.62, 0.36, 0.33]) * 0.55 * lipm
    # hair: eyebrows, short greying beard and moustache, sideburns/nape under the beanie
    strand = T.fbm(P * np.array([900.0, 900.0, 260.0]), 3)
    grey = (T.vnoise(P * 2400.0) > 0.72).astype(float)
    hair_col = np.stack([0.20 + 0.33 * grey, 0.15 + 0.33 * grey, 0.12 + 0.32 * grey], -1)
    bd = ((ax - 0.034) / 0.029) ** 2 + ((z - (EYEC.z + 0.022 - 0.008 * ((ax - 0.034) / 0.029) ** 2)) / 0.0048) ** 2
    brow_s = np.clip(1.2 - bd, 0, 1) * (ax > 0.008) * (N[:, 1] < -0.2) * smoothstep_np(0.007, 0.016, ax)
    # beard density: moustache over the lip, cheek line rising from the mouth corner to the sideburn,
    # soft fade under the jaw, nothing behind the ears
    t_side = smoothstep_np(0.028, 0.07, ax)
    top = np.where(ax < 0.028, MOUTH.z + 0.017, (MOUTH.z - 0.004) + (EYEC.z - 0.03 - MOUTH.z + 0.004) * t_side)
    noise_edge = (T.fbm(P * 220.0, 2) - 0.5) * 0.008
    d_top = smoothstep_np(top + 0.004, top - 0.006, z + noise_edge)
    d_bot = smoothstep_np(CHIN.z - 0.04, CHIN.z - 0.012, z + noise_edge)
    d_back = smoothstep_np(HEADC.y + 0.04, HEADC.y + 0.015, y)
    beard_s = d_top * d_bot * d_back * face * (1 - lipm[:, 0])
    side = (ax > 0.058) & (z > EYEC.z - 0.03) & (z < EYEC.z + 0.06) & (y > EYEC.y + 0.045) & (y < HEADC.y + 0.06)
    nape = (y > HEADC.y + 0.035) & (z > EYEC.z - 0.06) & (z < EYEC.z + 0.06) & face
    hair_mask = np.clip(np.maximum.reduce([brow_s, beard_s * 0.95, side.astype(float) * 0.9, nape.astype(float) * 0.9]), 0, 1) * (0.6 + 0.4 * strand)
    stubble = ((z < CHIN.z) & (z > CHIN.z - 0.07) & (y < HEADC.y)).astype(float) * 0.35 * (T.vnoise(P * 3000.0) > 0.5)
    hm = np.clip(hair_mask + stubble, 0, 1)[:, None]
    col = col * (1 - hm) + hair_col * hm
    # height: pores, fine wrinkles, hair strands
    h = T.fbm(P * 700.0, 2) * 0.35 + strand * hm[:, 0] * 0.9
    fore = ((z > EYEC.z + 0.035) & (z < EYEC.z + 0.075) & (N[:, 1] < -0.4)).astype(float)
    h += fore * 0.25 * np.sin(z * 2 * np.pi / 0.009 + T.fbm(P * 40.0, 2) * 3.0)
    rough = 0.52 - 0.08 * (nose[:, 0] + (fore > 0)) + 0.3 * hm[:, 0]
    return col, h, rough

def smoothstep_np(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def cloth_textures(pos, nrm, mid, mask):
    P = pos[mask]; N = nrm[mask]; G = mid[mask]
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    n = len(P)
    col = np.zeros((n, 3)); h = np.zeros(n); rough = np.zeros(n); metal = np.zeros(n)
    big = T.fbm(P * 7.0, 3)
    # --- jacket (oilskin)
    j = G == 0
    if j.any():
        Pj = P[j]
        folds = T.fbm(Pj * np.array([6.0, 6.0, 3.0]), 3) * 0.9 + T.ridge(Pj * np.array([9.0, 9.0, 22.0]), 2) * 0.35
        arm = (np.abs(Pj[:, 0]) > 0.2).astype(float)
        elbow = arm * T.ridge(Pj * np.array([30.0, 18.0, 18.0]), 2)
        hj = folds + elbow * 0.6
        c = np.array([0.86, 0.62, 0.10]) * (0.92 + 0.12 * big[j][:, None])
        # front placket with stitching and press studs
        frontj = N[j, 1] < -0.25
        plk = frontj & (np.abs(Pj[:, 0]) < 0.02) & (Pj[:, 2] < neck_base.z - 0.01)
        hj += plk * 0.6
        stitch = frontj & (np.abs(np.abs(Pj[:, 0]) - 0.017) < 0.0012) & (Pj[:, 2] < neck_base.z - 0.01)
        hj -= stitch * 0.5
        sz = ((Pj[:, 2] - hem_z - 0.045) % 0.095) - 0.0475
        studs = plk & (Pj[:, 0] ** 2 + sz ** 2 < 0.0055 ** 2)
        # pockets at the hips
        px = np.abs(Pj[:, 0]); pz = Pj[:, 2]
        pocket = frontj & (px > 0.05) & (px < 0.16) & (pz > hem_z + 0.03) & (pz < hem_z + 0.17)
        pedge = pocket & ((np.minimum(np.minimum(px - 0.05, 0.16 - px), np.minimum(pz - hem_z - 0.03, hem_z + 0.17 - pz))) < 0.004)
        flap = frontj & (px > 0.048) & (px < 0.162) & (pz > hem_z + 0.145) & (pz < hem_z + 0.19)
        hj += flap * 0.5 - pedge * 0.6
        # yoke seam across the back and sleeve seams
        yoke = (N[j, 1] > 0.2) & (np.abs(Pj[:, 2] - (neck_base.z - 0.12)) < 0.002)
        hj -= yoke * 0.6
        # wear: darker grime at the hem and cuffs, lighter scuffed creases
        grime = smoothstep_np(hem_z + 0.06, hem_z, pz) + arm * smoothstep_np(0.07, 0.0, np.minimum(
            np.linalg.norm(Pj - np.array(wristL[:]), axis=1), np.linalg.norm(Pj - np.array(wristR[:]), axis=1)) - 0.03)
        c = c * (1 - 0.25 * grime[:, None]) + np.array([0.32, 0.26, 0.12]) * 0.25 * grime[:, None]
        c = c * (1 + 0.035 * T.ridge(Pj * 30.0, 2)[:, None])
        c[studs] = [0.55, 0.55, 0.52]
        col[j] = c; h[j] = hj
        rough[j] = 0.34 + 0.18 * folds / 1.4 + 0.2 * grime
        metal[j] = studs * 0.9
    # --- trousers (navy canvas twill)
    t_ = G == 1
    if t_.any():
        Pt = P[t_]
        twill = np.sin((Pt[:, 0] + Pt[:, 1] + Pt[:, 2] * 1.0) * 2 * np.pi / 0.004) * 0.15
        knee = np.exp(-((Pt[:, 2] - knee_z) / 0.06) ** 2) * (N[t_, 1] < -0.3)
        folds = T.fbm(Pt * np.array([8.0, 8.0, 3.0]), 3) * 0.5 + T.ridge(Pt * np.array([18.0, 18.0, 45.0]), 2) * 0.5
        c = np.array([0.11, 0.14, 0.20]) * (0.9 + 0.2 * big[t_][:, None])
        c = c * (1 + 0.35 * knee[:, None])
        dirt = smoothstep_np(boot_top + 0.05, boot_top - 0.02, Pt[:, 2]) * T.fbm(Pt * 40.0, 2)
        c = c * (1 - 0.3 * dirt[:, None]) + np.array([0.25, 0.22, 0.18]) * 0.3 * dirt[:, None]
        col[t_] = c; h[t_] = folds + twill; rough[t_] = 0.85
    # --- rubber boots
    b_ = G == 2
    if b_.any():
        Pb = P[b_]
        sole = Pb[:, 2] < 0.028
        c = np.array([0.035, 0.036, 0.04]) * (0.9 + 0.2 * big[b_][:, None])
        mud = smoothstep_np(0.12, 0.0, Pb[:, 2]) * (T.fbm(Pb * 55.0, 3) > 0.5)
        c = c * (1 - mud[:, None] * 0.6) + np.array([0.33, 0.29, 0.24]) * 0.6 * mud[:, None]
        c[sole] = [0.06, 0.06, 0.06]
        tread = sole * (np.sin(Pb[:, 1] * 2 * np.pi / 0.012) > 0.3)
        hb = T.fbm(Pb * np.array([20, 20, 6.0]), 3) * 0.4 + tread * 0.6 + smoothstep_np(boot_top - 0.025, boot_top - 0.02, Pb[:, 2]) * 0.5
        col[b_] = c; h[b_] = hb; rough[b_] = np.where(sole, 0.85, 0.3 + 0.4 * mud)
    # --- knit beanie and sweater roll neck: rib knit
    for gid, base_c in ((3, [0.42, 0.09, 0.08]), (4, [0.36, 0.36, 0.35])):
        k = G == gid
        if not k.any(): continue
        Pk = P[k]
        ang = np.arctan2(Pk[:, 0] - (0 if gid == 3 else neck_base.x), Pk[:, 1] - (HEADC.y if gid == 3 else neck_base.y))
        rib = 0.5 + 0.5 * np.sin(ang * (110 if gid == 3 else 90))
        loops = T.vnoise(np.stack([ang * 60, Pk[:, 2] * 420, np.zeros(len(Pk))], -1))
        c = np.array(base_c) * (0.82 + 0.25 * rib[:, None] + 0.08 * loops[:, None])
        hk = rib * 0.7 + loops * 0.3
        if gid == 3:
            band = (-(Pk - np.array(hat_cut_pt[:])) @ np.array(hat_cut_n[:])) < 0.045
            hk += band * 0.4
            c = c * (1 + 0.12 * band[:, None])
        col[k] = c; h[k] = hk; rough[k] = 0.92
    return col, h, rough, metal

def build_textures(obj, kind):
    uvt, pt, nt, mt = tri_data(obj)
    pos, nrm, mid = T.rasterize(uvt, pt, nt, mt, TEX_RES)
    mask = mid >= 0
    H = W = TEX_RES
    alb = np.zeros((H, W, 3), np.float32); hgt = np.zeros((H, W), np.float32)
    rgh = np.zeros((H, W), np.float32); mtl = np.zeros((H, W), np.float32)
    if kind == 'skin':
        c, hh, rr = skin_textures(pos, nrm, mask)
        alb[mask] = c; hgt[mask] = hh; rgh[mask] = rr
        strength = 1.6
    else:
        c, hh, rr, mm = cloth_textures(pos, nrm, mid, mask)
        alb[mask] = c; hgt[mask] = hh; rgh[mask] = rr; mtl[mask] = mm
        strength = 1.3
    nmap = T.height_to_normal(hgt, mask, strength)
    return alb, nmap, rgh, mtl, mask

def bake_ao(obj, res=1024):
    img = bpy.data.images.new(obj.name + '_AO', res, res, alpha=False)
    mat = bpy.data.materials.new(obj.name + '_bake'); mat.use_nodes = True
    node = mat.node_tree.nodes.new('ShaderNodeTexImage'); node.image = img
    mat.node_tree.nodes.active = node
    saved = [m for m in obj.data.materials]
    saved_idx = [p.material_index for p in obj.data.polygons]
    obj.data.materials.clear(); obj.data.materials.append(mat)
    for p in obj.data.polygons: p.material_index = 0
    bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    scene.render.engine = 'CYCLES'; scene.cycles.samples = 48; scene.cycles.device = 'CPU'
    scene.render.bake.margin = 8
    bpy.ops.object.bake(type='AO')
    a = np.array(img.pixels[:], np.float32).reshape(res, res, 4)[::-1, :, 0]
    obj.data.materials.clear()
    for m in saved: obj.data.materials.append(m)
    for p, i in zip(obj.data.polygons, saved_idx): p.material_index = i
    return a

def apply_material(obj, name, alb, nmap, rgh, mtl, ao, mask):
    from PIL import Image as I
    aor = np.array(I.fromarray((ao * 255).astype(np.uint8)).resize((TEX_RES, TEX_RES), I.BILINEAR), np.float32) / 255.0
    alb = alb * (0.45 + 0.55 * aor[..., None])
    alb = T.dilate(alb, mask, 10); rgh = T.dilate(rgh, mask, 10); mtl = T.dilate(mtl, mask, 10)
    nmap = T.dilate(nmap, mask, 10)
    # albedo in sRGB for the PNG
    save_rgb(alb, os.path.join(OUT, name + '_albedo.png'))
    save_rgb(nmap, os.path.join(OUT, name + '_normal.png'))
    orm = np.stack([aor, rgh, mtl], -1)
    save_rgb(T.dilate(orm, mask, 10), os.path.join(OUT, name + '_orm.png'))
    mat = bpy.data.materials.new(name); mat.use_nodes = True
    nt = mat.node_tree; bsdf = nt.nodes['Principled BSDF']
    def img(path, cs):
        n = nt.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(path); n.image.colorspace_settings.name = cs
        return n
    a = img(os.path.join(OUT, name + '_albedo.png'), 'sRGB')
    nt.links.new(a.outputs['Color'], bsdf.inputs['Base Color'])
    nm = img(os.path.join(OUT, name + '_normal.png'), 'Non-Color')
    nn = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(nm.outputs['Color'], nn.inputs['Color'])
    nt.links.new(nn.outputs['Normal'], bsdf.inputs['Normal'])
    o = img(os.path.join(OUT, name + '_orm.png'), 'Non-Color')
    sep = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(o.outputs['Color'], sep.inputs['Color'])
    nt.links.new(sep.outputs['Green'], bsdf.inputs['Roughness']); nt.links.new(sep.outputs['Blue'], bsdf.inputs['Metallic'])
    obj.data.materials.clear(); obj.data.materials.append(mat)
    for p in obj.data.polygons: p.material_index = 0

ao_body = bake_ao(body); ao_cl = bake_ao(clothes)
alb, nmap, rgh, mtl, mask = build_textures(body, 'skin')
apply_material(body, 'SailorSkin', alb, nmap, rgh, mtl, ao_body, mask)
alb, nmap, rgh, mtl, mask = build_textures(clothes, 'cloth')
apply_material(clothes, 'SailorClothes', alb, nmap, rgh, mtl, ao_cl, mask)
# eyes: MakeHuman brown eye texture
emat = bpy.data.materials.new('SailorEyes'); emat.use_nodes = True
en = emat.node_tree.nodes.new('ShaderNodeTexImage')
en.image = bpy.data.images.load(os.path.join(os.path.dirname(NPZ), 'mhdata/eyes/materials/brown_eye.png'))
emat.node_tree.links.new(en.outputs['Color'], emat.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
emat.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 0.15
eyes.data.materials.clear(); eyes.data.materials.append(emat)
print('TEXTURES OK')

if False:
    for o, c, r in [(body, (0.62, 0.42, 0.32), 0.5), (jacket, (0.8, 0.55, 0.03), 0.35), (pants, (0.05, 0.07, 0.12), 0.8),
                    (boots, (0.02, 0.02, 0.02), 0.4), (hat, (0.35, 0.06, 0.05), 0.9), (collar, (0.25, 0.25, 0.26), 0.9), (eyes, (0.9, 0.9, 0.9), 0.2)]:
        o.data.materials.clear(); o.data.materials.append(flat_mat(o.name + 'M', c, r))

if PREVIEW:
    save_preview(os.path.join(OUT, 'stage2.png'), (1.2, -2.6, 1.3), (0, 0, 0.95))
    save_preview(os.path.join(OUT, 'stage2_face.png'), (0.25, -0.75, 1.62), (0, 0, 1.58), lens=60, res=(700, 700))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, 'sailor.blend'))
bpy.ops.object.select_all(action='DESELECT')
for o in (rig, body, clothes, eyes): o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'sailor_elder.glb' if ELDER else 'sailor.glb'), export_format='GLB', use_selection=True,
    export_skins=True, export_animations=False, export_yup=True, export_image_format='JPEG', export_image_quality=90,
    export_tangents=False, export_morph=False)
print('EXPORT OK')
print('STAGE1 OK')
