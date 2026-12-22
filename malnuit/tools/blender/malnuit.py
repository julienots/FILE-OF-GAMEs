"""La Malnuit : suaire, tête creuse, bras trop longs. python3 tools/blender/malnuit.py -> models/malnuit.glb
Couleur de sommet : R occlusion, G souplesse de l'étoffe (0 cousu, 1 bout libre), B lueur (yeux, gorge), A réservé."""
import bpy, bmesh, math, os, sys
from mathutils import Vector, noise, Matrix
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'models', 'malnuit.glb')
bpy.ops.wm.read_factory_settings(use_empty=True)
col = bpy.context.scene.collection
def ss(a, b, x): t = max(0, min(1, (x-a)/(b-a))); return t*t*(3-2*t)
def lerp(a, b, t): return a+(b-a)*t
def interp(pts, x):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if x <= x1: return lerp(y0, y1, ss(x0, x1, x))
    return pts[-1][1]
# Avant = +Y (devient -Z dans Godot). Hauteur en Z.
OS = {  # nom: (tête, queue, parent)
 'racine': ((0, 0, .9), (0, 0, 1.15), None), 'buste': ((0, 0, 1.15), (0, .03, 1.58), 'racine'), 'cou': ((0, .03, 1.58), (0, .10, 1.74), 'buste'),
 'tete': ((0, .10, 1.74), (0, .14, 2.02), 'cou'), 'machoire': ((0, .12, 1.80), (0, .27, 1.66), 'tete')}
for s, n in ((-1, 'g'), (1, 'd')):
    OS['bras_'+n] = ((s*.19, .02, 1.56), (s*.36, .02, 1.17), 'buste'); OS['avant_'+n] = ((s*.36, .02, 1.17), (s*.40, .22, .74), 'bras_'+n)
    OS['main_'+n] = ((s*.40, .22, .74), (s*.40, .29, .61), 'avant_'+n)
    for k in range(5):
        a = (k-1.7)*.34; b = Vector((s*(.40+.035*(k-1.7)), .29+.004*k, .62)) if k < 4 else Vector((s*.355, .27, .69))
        d = Vector((s*math.sin(a)*.6, .42, -.75)).normalized() if k < 4 else Vector((-s*.7, .5, -.5)).normalized()
        l = [.13, .16, .155, .13, .10][k]; m = b+d*l; e = m+(d+Vector((0, .15, -.35))).normalized()*l*1.05
        OS[f'doigt{k}a_'+n] = (tuple(b), tuple(m), 'main_'+n); OS[f'doigt{k}b_'+n] = (tuple(m), tuple(e), f'doigt{k}a_'+n)
def objet(nom, verts, faces, poids, coul, lisse=True):
    m = bpy.data.meshes.new(nom); m.from_pydata(verts, [], faces); m.validate(); o = bpy.data.objects.new(nom, m); col.objects.link(o)
    a = m.color_attributes.new('Col', 'BYTE_COLOR', 'POINT')
    for i, c in enumerate(coul): a.data[i].color = (*[max(0, min(1, x)) for x in c], 1)
    for b in OS: o.vertex_groups.new(name=b)
    for i, w in enumerate(poids):
        for b, k in w.items():
            if k > .001: o.vertex_groups[b].add([i], k, 'REPLACE')
    for p in m.polygons: p.use_smooth = lisse
    return o
# ---------------------------------------------------------------- suaire
NA, NH = 72, 64
prof = [(0, .00), (.03, .10), (.10, .165), (.17, .185), (.235, .165), (.275, .15), (.31, .20), (.36, .265), (.45, .27), (.6, .29), (.8, .37), (1, .50)]
verts, coul, poids, faces, idx = [], [], [], [], {}
H = 2.13
for j in range(NH+1):
    t = j/NH; r0 = interp(prof, t)
    for i in range(NA):
        a = math.tau*i/NA; dx, dy = math.sin(a), math.cos(a)      # a = 0 : devant
        z = H*(1-t*.97)
        # plis : fins en haut, profonds en bas
        pli = math.sin(a*9+2.2*math.sin(t*5)+1.3*math.sin(a*2))*.5+math.sin(a*17+t*7)*.22+noise.noise(Vector((dx*2, dy*2, t*4)))*.7
        amp = lerp(.012, .075, ss(.28, 1, t)) if t > .06 else .004
        r = r0+amp*pli
        ex, ey = 1.0, .86
        if t < .27: ex = .84; ey = 1.12
        if .27 < t < .45: ex = lerp(.86, 1.05, ss(.27, .34, t)); ey = lerp(1.1, .66, ss(.27, .36, t))
        x, y = dx*r*ex, dy*r*ey
        y += .07*(1-ss(.0, .3, t))+.02*ss(.0, .3, t)-.34*ss(.5, 1, t)**1.6*(1 if dy < 0 else .72)
        if t < .28: y += .05*max(0, dy)*math.sin(math.pi*t/.28)         # capuche avancée
        # pointe de capuche qui tombe en arrière
        if t < .12: y -= .10*(1-ss(0, .12, t)); z += .02*(1-ss(0, .1, t))
        z += .035*noise.noise(Vector((dx*3, dy*3, 7)))*ss(.6, 1, t)
        idx[j, i] = len(verts); verts.append((x, y, z))
        souple = ss(.42, 1, t); ao = .55+.45*ss(-.8, .8, pli)
        coul.append((ao, souple, 0))
        w = {}
        kt = 1-ss(.2, .285, t); kb = ss(.2, .285, t)*(1-ss(.5, .7, t)); kr = max(0, 1-kt-kb)
        w['tete'] = kt; w['buste'] = kb; w['racine'] = kr
        poids.append(w)
def visage(i, j):
    a = math.tau*((i+.5)%NA)/NA; a = a if a < math.pi else a-math.tau; t = (j+.5)/NH
    return abs(a)/.80 < math.sqrt(max(0, 1-((t-.155)/.083)**2))
def dechire(i, j):
    t = (j+.5)/NH
    if t < .72: return False
    k = noise.noise(Vector((math.sin(math.tau*i/NA)*5, math.cos(math.tau*i/NA)*5, 3)))*.5+.5*math.sin(i*1.9)*.6+.3*math.sin(i*.7+1)
    return t > .90+.13*k or (t > .76 and noise.noise(Vector((i*.45, j*.32, 9))) > .47)
for j in range(NH):
    for i in range(NA):
        if visage(i, j) or dechire(i, j): continue
        faces.append((idx[j, i], idx[j, (i+1) % NA], idx[j+1, (i+1) % NA], idx[j+1, i]))
suaire = objet('suaire', verts, faces, poids, coul)
# lambeaux volants
lv, lf, lc, lw = [], [], [], []
import random; random.seed(7)
for k in range(26):
    a = random.random()*math.tau; t0 = random.uniform(.5, .86); j = int(t0*NH); b = Vector(verts[idx[j, int(a/math.tau*NA) % NA]]); d = Vector((math.sin(a), math.cos(a), 0))
    b += d*.012; l = random.uniform(.35, .85); w = random.uniform(.03, .075); s = d.cross(Vector((0, 0, 1))); n = 9; base = len(lv)
    for q in range(n+1):
        u = q/n; p = b+Vector((0, -.32*u*u, -l*u))+d*(.10*math.sin(u*2.6))+s*.05*math.sin(u*5+k)
        for e in (-1, 1): lv.append(tuple(p+s*e*w*(1-u**1.7)*(1+.2*math.sin(q*2+k)))); lc.append((.7, min(1, ss(.4, 1, t0)+u*.9), 0)); lw.append({'racine': ss(.4, .6, t0), 'buste': 1-ss(.4, .6, t0)})
    for q in range(n): lf.append((base+q*2, base+q*2+1, base+q*2+3, base+q*2+2))
lamb = objet('lambeaux', lv, lf, lw, lc)
# camail : épaulière de drap qui couvre l'attache des bras
cv, cf, cc, cw = [], [], [], []; NC, MC = 72, 14
for j in range(MC+1):
    t = j/MC
    for i in range(NC):
        a = math.tau*i/NC; dx, dy = math.sin(a), math.cos(a); pl = math.sin(a*11+t*3)*.5+noise.noise(Vector((dx*3, dy*3, t*3+20)))
        rx = interp([(0, .15), (.35, .27), (.7, .335), (1, .36)], t)+.02*pl*t; ry = interp([(0, .165), (.35, .20), (1, .27)], t)+.02*pl*t
        z = 1.70-.05*ss(0, .3, t)-interp([(0, 0), (.35, .05), (1, .36)], t)+.03*pl*t-.10*max(0, dy)*t*t-.055*max(0, dy)-.12*max(0, -dy)*t*t
        cv.append((dx*rx, dy*ry+.04-.02*t, z)); cc.append((.5+.5*ss(-.8, .8, pl), .55*ss(.55, 1, t), 0))
        q = ss(.5, .95, abs(dx))*ss(.35, 1, t)*.65; cw.append({'buste': 1-q, 'bras_'+('d' if dx > 0 else 'g'): q})
for j in range(MC):
    for i in range(NC):
        if j >= MC-1 and noise.noise(Vector((i*.37, 4, 2))) > .1: continue
        cf.append((j*NC+i, j*NC+(i+1) % NC, (j+1)*NC+(i+1) % NC, (j+1)*NC+i))
camail = objet('camail', cv, cf, cw, cc)
# manches : du drap qui pend de l'épaule au poignet
mv, mf, mc, mw = [], [], [], []
for s, n in ((-1, 'g'), (1, 'd')):
    P = [Vector(OS['bras_'+n][0])+Vector((-s*.05, 0, .03)), Vector(OS['bras_'+n][1]), Vector(OS['avant_'+n][1])]
    N = 18; R = 18; base = len(mv)
    for j in range(N+1):
        t = j/N; q = P[0].lerp(P[1], t*2) if t < .5 else P[1].lerp(P[2], (t-.5)*2*.86)
        ax = ((P[1]-P[0]) if t < .4 else (P[2]-P[1]) if t > .6 else (P[2]-P[0])).normalized(); u = ax.cross(Vector((0, 1, .3))).normalized(); v = ax.cross(u)
        for i in range(R):
            a = math.tau*i/R; r = lerp(.085, .12, t)+.012*math.sin(a*5+t*6)+.01*math.sin(a*8)
            p = q+(u*math.cos(a)+v*math.sin(a))*r
            bas = max(0, -(u*math.cos(a)+v*math.sin(a)).z); p.z -= bas*.42*ss(.35, 1, t)**1.5*(1+.25*math.sin(i*2.1)); p.y -= bas*.06*t
            mv.append(tuple(p)); mc.append((.55+.45*(math.sin(a*5+t*6)*.5+.5), bas*ss(.4, 1, t)*.8, 0))
            k = ss(.4, .6, t); e0 = 1-ss(0, .16, t); mw.append({'buste': e0*.7, 'bras_'+n: (1-k)*(1-e0*.7), 'avant_'+n: k})
    for j in range(N):
        for i in range(R):
            if j == N-1 and i % 3 == 0: continue
            mf.append((base+j*R+i, base+j*R+(i+1) % R, base+(j+1)*R+(i+1) % R, base+(j+1)*R+i))
manche = objet('manches', mv, mf, mw, mc)
# ---------------------------------------------------------------- tête : sphère creusée
bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=32, radius=1)
C = Vector((0, .125, 1.845))
hv, hc, hw = [], [], []
for v in bm.verts:
    d = v.co.normalized(); x, y, z = d; p = Vector((x*.098, y*.115, z*.135))
    if z < 0: p.x *= 1-.42*(-z)**1.3; p.z *= 1.32; p.y *= 1-.1*(-z)
    av = ss(.1, .7, y); g = 0
    for s in (-1, 1):
        e = math.hypot((x-s*.40)/.27, (z-.10)/.24); k = (1-ss(.35, 1.05, e))*av; p.y -= .06*k; g = max(g, (1-ss(.12, .34, math.hypot((x-s*.39)/.27, (z-.07)/.24)))*av)
        ar = math.exp(-(((x-s*.42)/.3)**2+((z-.38)/.10)**2))*av; p.y += .012*ar
        jo = math.exp(-(((x-s*.55)/.16)**2+((z+.28)/.13)**2))*av; p.y += .016*jo
        cr = math.exp(-(((x-s*.42)/.2)**2+((z+.55)/.2)**2))*av; p.y -= .018*cr; p.x -= s*.008*cr
    ne = (1-ss(.3, 1, math.hypot(x/.13, (z+.17)/.15)))*av; p.y -= .022*ne
    bo = (1-ss(.45, 1, math.hypot(x/.23, (z+.60)/.17)))*av; p.y -= .07*bo
    ri = math.sin(z*42+6*abs(x))*.0012*av; p.y += ri
    v.co = p+C; ao = 1-.8*max(bo, ne, 1-ss(.3, 1, min(math.hypot((x-.4)/.27, (z-.1)/.24), math.hypot((x+.4)/.27, (z-.1)/.24)))*1.0 if av > .3 else 0)
    hc.append((max(.04, ao), 1, g)); m = ss(-.50, -.68, z) if True else 0; hw.append({'machoire': m, 'tete': 1-m})
bm.verts.ensure_lookup_table(); hv = [tuple(v.co) for v in bm.verts]; hf = [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free()
tete = objet('tete', hv, hf, hw, hc)
# UV du visage : direction depuis le centre du crâne, pour peindre bouche et orbites au pixel dans la matière.
uvl = tete.data.uv_layers.new(name='UVMap')
for lp in tete.data.loops:
    co = Vector(hv[lp.vertex_index])-C; dz = co.z/(.135*(1.32 if co.z < 0 else 1)); uvl.data[lp.index].uv = (co.x/.098*.5+.5, dz*.5+.5)
# ---------------------------------------------------------------- bras : tubes à sections variables, phalanges noueuses
bv, bf, bc, bw = [], [], [], []
def tube(pts, rs, ws, R=9, bout=True):
    base = len(bv); n = len(pts); prev = None
    for j, (p, r, w) in enumerate(zip(pts, rs, ws)):
        ax = (pts[min(j+1, n-1)]-pts[max(j-1, 0)]).normalized()
        u = ax.cross(prev if prev else Vector((0, 1, .2))).normalized() if prev is None else (prev-ax*prev.dot(ax)).normalized(); prev = u; v = ax.cross(u)
        for i in range(R):
            a = math.tau*i/R; bv.append(tuple(p+(u*math.cos(a)+v*math.sin(a))*r*(1+.12*math.sin(a*2+j)))); bc.append((.75+.25*math.sin(j*1.7), 0, 0)); bw.append(w)
    for j in range(n-1):
        for i in range(R): bf.append((base+j*R+i, base+j*R+(i+1) % R, base+(j+1)*R+(i+1) % R, base+(j+1)*R+i))
    bf.append(tuple(base+(n-1)*R+i for i in range(R)))
for s, n in ((-1, 'g'), (1, 'd')):
    A, B, M, F = [Vector(OS['bras_'+n][0]), Vector(OS['bras_'+n][1]), Vector(OS['avant_'+n][1]), Vector(OS['main_'+n][1])]
    pts, rs, ws = [], [], []
    for k in range(22):
        t = k/21*3
        if t <= 1: p = A.lerp(B, t); r = .036-.008*math.sin(t*math.pi)+.006*ss(.85, 1, t); w = {'bras_'+n: 1-.5*ss(.85, 1, t), 'avant_'+n: .5*ss(.85, 1, t)}
        elif t <= 2.: p = B.lerp(M, t-1); r = lerp(.034, .019, t-1)+.005*math.sin((t-1)*3); q = ss(1, 1.15, t)*.5+.5; w = {'bras_'+n: 1-q, 'avant_'+n: q}
        else: p = M.lerp(F, t-2); r = .020+.022*math.sin((t-2)*2.2); q = ss(2, 2.2, t); w = {'avant_'+n: 1-q, 'main_'+n: q}
        pts.append(p); rs.append(r); ws.append(w)
    tube(pts, rs, ws, 10)
    for k in range(5):
        a0, a1, _ = OS[f'doigt{k}a_'+n]; b0, b1, _ = OS[f'doigt{k}b_'+n]; a0, a1, b1 = Vector(a0), Vector(a1), Vector(b1); pts, rs, ws = [], [], []
        for q in range(13):
            t = q/12*2; p = (a0-(a1-a0)*.15).lerp(a1, t) if t < 1 else a1.lerp(b1, t-1); no = math.exp(-((t-1)/.12)**2)+.7*math.exp(-((t-.05)/.14)**2)
            r = lerp(.0125, .0015, (t/2)**1.6)+.004*no; w = ss(.85, 1.15, t); pts.append(p); rs.append(r); ws.append({f'doigt{k}a_'+n: 1-w, f'doigt{k}b_'+n: w})
        tube(pts, rs, ws, 7)
bras = objet('bras', bv, bf, bw, bc)
# ---------------------------------------------------------------- matières, squelette, export
def mat(n, double):
    m = bpy.data.materials.new(n); m.use_backface_culling = not double; return m
drap, chair = mat('drap', True), mat('chair', False)
for o, m in ((suaire, drap), (lamb, drap), (manche, drap), (camail, drap), (tete, chair), (bras, chair)): o.data.materials.append(m)
arm = bpy.data.armatures.new('Squelette'); ao = bpy.data.objects.new('Squelette', arm); col.objects.link(ao)
bpy.context.view_layer.objects.active = ao; bpy.ops.object.mode_set(mode='EDIT')
for n, (h, t, p) in OS.items():
    b = arm.edit_bones.new(n); b.head, b.tail = h, t
    if p: b.parent = arm.edit_bones[p]
bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.object.select_all(action='DESELECT')
for o in (lamb, camail, manche, tete, bras, suaire): o.select_set(True)
bpy.context.view_layer.objects.active = suaire; bpy.ops.object.join(); suaire.name = 'Malnuit'
bm = bmesh.new(); bm.from_mesh(suaire.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bm.to_mesh(suaire.data); bm.free()
md = suaire.modifiers.new('Squelette', 'ARMATURE'); md.object = ao; suaire.parent = ao
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_skins=True, export_animations=False, export_vertex_color='ACTIVE', export_all_vertex_colors=True, export_normals=True)
print('triangles', sum(len(p.vertices)-2 for p in suaire.data.polygons), 'sommets', len(suaire.data.vertices))
