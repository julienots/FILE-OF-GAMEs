"""Step 1 of the sailor pipeline: MakeHuman (CC0) base mesh + macro targets -> morphed body,
skeleton joint positions and skin weights. Output: an .npz read by build_sailor.py (Blender).
usage: python3 mh_body.py <makehuman data dir> <out.npz>"""
import json, os, sys
import numpy as np

DATA, OUT = sys.argv[1], sys.argv[2]

def load_obj(path):
    v, vt, faces, groups = [], [], [], []
    g = None
    for line in open(path):
        if line.startswith('v '):
            v.append([float(x) for x in line.split()[1:4]])
        elif line.startswith('vt '):
            vt.append([float(x) for x in line.split()[1:3]])
        elif line.startswith('g '):
            g = line.split()[1]
        elif line.startswith('f '):
            fv, ft = [], []
            for tok in line.split()[1:]:
                p = tok.split('/')
                fv.append(int(p[0]) - 1)
                ft.append(int(p[1]) - 1 if len(p) > 1 and p[1] else -1)
            faces.append((fv, ft))
            groups.append(g)
    return np.array(v), np.array(vt), faces, groups

v, vt, faces, fgroups = load_obj(os.path.join(DATA, '3dobjs/base.obj'))
print('base verts', len(v), 'faces', len(faces))

def target(rel, w):
    if w <= 1e-6:
        return
    p = os.path.join(DATA, 'targets', rel)
    n = 0
    for line in open(p):
        if not line[0].isdigit():
            continue
        a = line.split()
        v[int(a[0])] += w * np.array([float(a[1]), float(a[2]), float(a[3])])
        n += 1

# --- macro modifiers: middle-aged, fit, slightly heavy male fisherman (about 45 years)
age = {'young': 0.69, 'old': 0.31}
muscle = {'averagemuscle': 0.75, 'maxmuscle': 0.25}
weight = {'averageweight': 0.85, 'maxweight': 0.15}
for a, wa in age.items():
    target(f'macrodetails/caucasian-male-{a}.target', wa)
    for m, wm in muscle.items():
        for w_, ww in weight.items():
            target(f'macrodetails/universal-male-{a}-{m}-{w_}.target', wa * wm * ww)
            target(f'macrodetails/height/male-{a}-{m}-{w_}-maxheight.target', wa * wm * ww * 0.25)
            target(f'macrodetails/proportions/male-{a}-{m}-{w_}-idealproportions.target', wa * wm * ww * 0.7)

skel = json.load(open(os.path.join(DATA, 'rigs/default.mhskel')))
def joint(name):
    idx = skel['joints'][name]
    return v[idx].mean(axis=0)
bones = {}
for b, d in skel['bones'].items():
    bones[b] = {'head': joint(d['head']).tolist(), 'tail': joint(d['tail']).tolist(), 'parent': d['parent'],
                'plane': [joint(p).tolist() for p in skel['planes'][d['rotation_plane']]] if d.get('rotation_plane') in skel['planes'] else None}
wts = json.load(open(os.path.join(DATA, 'rigs/default_weights.mhw')))['weights']

# --- eyes proxy (mhclo fitting: barycentric on 3 base verts + scaled offset)
def fit_proxy(mhclo):
    base = os.path.dirname(mhclo)
    scales = {}; refs = []; objf = None
    in_verts = False
    for line in open(mhclo):
        a = line.split()
        if not a or a[0].startswith('#'): continue
        if a[0] in ('x_scale', 'y_scale', 'z_scale'):
            i1, i2, dist = int(a[1]), int(a[2]), float(a[3])
            ax = 'xyz'.index(a[0][0])
            scales[ax] = abs(v[i1][ax] - v[i2][ax]) / dist
        elif a[0] == 'obj_file':
            objf = os.path.join(base, a[1])
        elif a[0] == 'verts':
            in_verts = True
        elif in_verts and len(a) >= 9 and a[0].isdigit():
            refs.append(([int(a[0]), int(a[1]), int(a[2])], [float(a[3]), float(a[4]), float(a[5])], [float(a[6]), float(a[7]), float(a[8])]))
        elif in_verts and len(a) == 1 and a[0].isdigit():
            refs.append(([int(a[0])] * 3, [1.0, 0, 0], [0, 0, 0]))
    pv, pvt, pf, _ = load_obj(objf)
    out = np.zeros((len(refs), 3))
    for k, (ids, ws, offs) in enumerate(refs):
        out[k] = ws[0] * v[ids[0]] + ws[1] * v[ids[1]] + ws[2] * v[ids[2]] + np.array([offs[0] * scales[0], offs[1] * scales[1], offs[2] * scales[2]])
    return out, pvt, pf
ev, evt, ef = fit_proxy(os.path.join(DATA, 'eyes/high-poly/high-poly.mhclo'))
print('eyes verts', len(ev), 'faces', len(ef))

body_faces = [(f, t) for (f, t), g in zip(faces, fgroups) if g == 'body']
print('body faces', len(body_faces), 'height (units)', v[:, 1].max() - v[:, 1].min())
np.savez_compressed(OUT, v=v, vt=vt,
    fv=np.array([f + [-1] * (4 - len(f)) for f, t in body_faces]),
    ft=np.array([t + [-1] * (4 - len(t)) for f, t in body_faces]),
    bones=json.dumps(bones), weights=json.dumps(wts),
    ev=ev, evt=evt, efv=np.array([f + [-1] * (4 - len(f)) for f, t in ef]), eft=np.array([t + [-1] * (4 - len(t)) for f, t in ef]))
print('ok')
