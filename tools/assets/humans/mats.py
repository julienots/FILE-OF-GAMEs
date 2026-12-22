"""Matières Blender des pièces en haute définition : chacune fournit couleur, rugosité et relief à cuire."""
import bpy, os
A = {}      # dossiers : skins, fab
class N:
    """Petit graphe de nœuds : n.add(type, entrées...)"""
    def __init__(s, name):
        s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.t = s.m.node_tree; s.t.nodes.clear()
        s.b = s("ShaderNodeBsdfPrincipled"); s.o = s("ShaderNodeOutputMaterial"); s.ln(s.b.outputs[0], s.o.inputs[0])
    def __call__(s, k, **kw):
        n = s.t.nodes.new(k)
        for a, v in kw.items(): setattr(n, a, v)
        return n
    def ln(s, a, b):
        if hasattr(a, "bl_idname") and "Socket" in a.bl_idname: s.t.links.new(a, b)
        else: b.default_value = (*a, 1) if isinstance(a, tuple) and len(a) == 3 and len(b.default_value) == 4 else a
    def attr(s, name, out=2): return s("ShaderNodeAttribute", attribute_name=name).outputs[{"col": 0, "vec": 1, "fac": 2}.get(out, out)]
    def noise(s, vec, scale, detail=3., rough=.55):
        n = s("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = scale; n.inputs["Detail"].default_value = detail; n.inputs["Roughness"].default_value = rough
        if vec is not None: s.ln(vec, n.inputs["Vector"])
        return n.outputs[0]
    def pos(s): return s("ShaderNodeNewGeometry").outputs["Position"]
    def ramp(s, x, a, b, c=0., d=1.):
        n = s("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP"); s.ln(x, n.inputs[0])
        for i, v in zip((1, 2, 3, 4), (a, b, c, d)): s.ln(v, n.inputs[i])
        return n.outputs[0]
    def math(s, op, a, b=0.):
        n = s("ShaderNodeMath", operation=op); s.ln(a, n.inputs[0]); s.ln(b, n.inputs[1]); return n.outputs[0]
    def mix(s, f, a, b, mode="MIX"):
        n = s("ShaderNodeMix", data_type="RGBA", blend_type=mode); s.ln(f, n.inputs[0]); s.ln(a, n.inputs[6]); s.ln(b, n.inputs[7]); return n.outputs[2]
    def img(s, path, vec=None, box=False, data=False):
        n = s("ShaderNodeTexImage"); n.image = bpy.data.images.load(path, check_existing=True)
        if data: n.image.colorspace_settings.name = "Non-Color"
        if box: n.projection = "BOX"; n.projection_blend = .25
        if vec is not None: s.ln(vec, n.inputs[0])
        return n.outputs[0]
    def scale(s, vec, k):
        n = s("ShaderNodeVectorMath", operation="SCALE"); s.ln(vec, n.inputs[0]); n.inputs["Scale"].default_value = k; return n.outputs[0]
    def lum(s, c): n = s("ShaderNodeRGBToBW"); s.ln(c, n.inputs[0]); return n.outputs[0]
    def bump(s, h, dist, strength=1., prev=None):
        n = s("ShaderNodeBump"); n.inputs["Strength"].default_value = strength; n.inputs["Distance"].default_value = dist; s.ln(h, n.inputs["Height"])
        if prev is not None: s.ln(prev, n.inputs["Normal"])
        return n.outputs[0]
    def done(s, col, rough, normal=None, tint=0.):
        s.ln(col, s.b.inputs["Base Color"]); s.ln(rough, s.b.inputs["Roughness"])
        if normal is not None: s.ln(normal, s.b.inputs["Normal"])
        s.m["tint"] = tint; return s.m

def rgb(h):
    h = h.lstrip("#"); f = lambda c: c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
    return tuple(f(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4))

def skin(path, sat=.8, val=.85, hair="3a2a20", stubble=0., red=.12, hue=.5):
    n = N("skin"); c = n.img(path); h = n("ShaderNodeHueSaturation"); h.inputs[0].default_value = hue; h.inputs["Saturation"].default_value = sat; h.inputs["Value"].default_value = val; n.ln(c, h.inputs["Color"])
    p = n.pos(); blot = n.noise(p, 60., 6., .7); col = n.mix(n.ramp(blot, .4, .85, 0., red * .55), h.outputs[0], rgb("8c3f33"))
    col = n.mix(n.math("MULTIPLY", n.attr("blush"), .30), col, rgb("9a4236"))
    st = n.noise(p, 1500., 1.); col = n.mix(n.math("MULTIPLY", n.math("MULTIPLY", n.attr("stubble"), stubble), n.ramp(st, .35, .62, .45, 1.)), col, rgb(hair))
    vm = n("ShaderNodeMapping"); vm.inputs["Scale"].default_value = (1., 1., .25); vm.inputs["Rotation"].default_value = (0, .5, 0); n.ln(n.attr("mirror", "vec"), vm.inputs[0])
    hs = n.noise(vm.outputs[0], 900., 2.); bm = n.math("MULTIPLY", n.attr("brow"), n.ramp(hs, .36, .54, .5, 1.)); col = n.mix(n.math("MINIMUM", bm, .92), col, rgb(hair))
    nr = n.bump(n.lum(c), .004, .55); nr = n.bump(n.noise(p, 700., 2.), .0006, .5, nr)
    ro = n.mix(n.attr("lip"), (.56,) * 3, (.36,) * 3); return n.done(col, n.lum(ro), nr)

def hair(col, col2=None, rough=.55):
    n = N("hair"); f = n.attr("flow", "vec"); a = n.noise(f, 1., 4., .7); b = n.noise(f, .12, 2.)
    c1 = rgb(col); c2 = rgb(col2) if col2 else tuple(x * 1.9 + .01 for x in c1); c0 = tuple(x * .35 for x in c1)
    c = n.mix(n.ramp(a, .33, .68), c0, c2); c = n.mix(n.ramp(b, .3, .7, 0., .5), c, c1)
    return n.done(c, rough, n.bump(a, .0035, .9))

def eye(col):
    n = N("eye"); d = n.attr("iris"); f = n.attr("flow", "vec"); iris = n.mix(n.noise(f, 24., 3.), rgb(col), tuple(x * 2.4 for x in rgb(col)))
    iris = n.mix(n.ramp(d, .36, .47), iris, tuple(x * .25 for x in rgb(col)))
    w = n.mix(n.ramp(n.noise(f, 7., 5.), .55, .75, 0., .5), rgb("c9beb0"), rgb("a05a4c")); w = n.mix(n.ramp(d, .6, .98), w, rgb("84584e"))
    c = n.mix(n.ramp(d, .46, .51), iris, w); c = n.mix(n.ramp(d, .17, .2), rgb("050505"), c); return n.done(c, .08)

def flat(col, rough=.5): n = N("flat"); return n.done(rgb(col), rough)

def cloth(tex, col, size=.35, dirt=.35, rough=None, contrast=.8, bump=.0016, tint=1., keep=0., ground=.55, stripes=None):
    """Étoffe scannée (Poly Haven), recolorée, avec usure et boue vers le bas. tint = part teintable par variante."""
    d = os.path.join(A["fab"], tex); n = N("cloth_" + tex); p = n.pos(); v = n.scale(p, 1. / size); dn = "diff.jpg" if os.path.exists(d + "/diff.jpg") else "ao.jpg"
    c = n.img(d + "/" + dn, v, True); l = n.lum(c); im = bpy.data.images.load(d + "/" + dn, check_existing=True)
    import numpy as np
    px = np.empty(len(im.pixels), np.float32); im.pixels.foreach_get(px); px = px.reshape(-1, 4)[::97, :3]; lin = np.where(px <= .04045, px / 12.92, ((px + .055) / 1.055) ** 2.4); mean = float(lin @ [.2126, .7152, .0722] @ np.ones(1)) if False else float((lin @ np.array([.2126, .7152, .0722])).mean())
    g = n.math("ADD", n.math("MULTIPLY", n.math("SUBTRACT", n.math("DIVIDE", l, max(mean, 1e-3)), 1.), contrast), 1.)
    mul = n("ShaderNodeCombineColor"); [n.ln(g, mul.inputs[i]) for i in range(3)]
    base = n.mix(1., rgb(col), mul.outputs[0], "MULTIPLY")
    if keep: base = n.mix(keep, base, c)
    if stripes:
        s2, w, axis = stripes; sx = n("ShaderNodeSeparateXYZ"); n.ln(p, sx.inputs[0]); q = n.math("PINGPONG", sx.outputs[axis], w); base = n.mix(n.ramp(q, w * .55, w * .7), base, rgb(s2))
    big = n.noise(p, 6., 5., .65); z = n("ShaderNodeSeparateXYZ"); n.ln(p, z.inputs[0])
    wear = n.math("MULTIPLY", n.ramp(big, .42, .72), dirt); base = n.mix(wear, base, n.mix(1., base, (.42, .36, .28), "MULTIPLY"))
    fade = n.math("MULTIPLY", n.ramp(n.noise(p, 3., 3.), .5, .8), dirt * .4); base = n.mix(fade, base, n.mix(1., base, (1.5, 1.45, 1.35), "MULTIPLY"))
    if ground: mud = n.math("MULTIPLY", n.math("MULTIPLY", n.ramp(z.outputs[2], .0, .42, 1., 0.), n.ramp(big, .3, .62)), ground); base = n.mix(mud, base, rgb("3a2d20"))
    nr = n.bump(l, bump, .8); r = rough if rough is not None else .88
    return n.done(base, r, nr, tint)

def leather(col, rough=.5, dirt=.5, ground=.6): return cloth("brown_leather", col, .3, dirt, rough, .7, .0025, .35, 0., ground)
