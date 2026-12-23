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

def skin(tone, sat=.8, val=.85, hair="3a2a20", stubble=0., red=.12, hue=.5):
    """Peau entierement calculee : teint, marbrures, rougeurs, taches, pores, barbe, sourcils."""
    n = N("skin"); p = n.pos(); t = rgb(tone); blot = n.noise(p, 60., 6., .7); wide = n.noise(p, 14., 3.)
    col = n.mix(n.ramp(wide, .3, .7), tuple(x * .88 for x in t), tuple(min(1, x * 1.08) for x in t)); deep = (t[0] * .72, t[1] * .42, t[2] * .36)
    col = n.mix(n.ramp(blot, .4, .85, 0., red), col, deep); sp = n.noise(p, 420., 2.); col = n.mix(n.ramp(sp, .66, .76, 0., .22), col, tuple(x * .5 for x in t))
    col = n.mix(n.math("MULTIPLY", n.attr("blush"), .42), col, deep); col = n.mix(n.math("MULTIPLY", n.attr("lip"), .75), col, (t[0] * .62, t[1] * .30, t[2] * .28))
    st = n.noise(p, 1500., 1.); col = n.mix(n.math("MULTIPLY", n.math("MULTIPLY", n.attr("stubble"), stubble), n.ramp(st, .35, .62, .45, 1.)), col, rgb(hair))
    vm = n("ShaderNodeMapping"); vm.inputs["Scale"].default_value = (1., 1., .25); vm.inputs["Rotation"].default_value = (0, .5, 0); n.ln(n.attr("mirror", "vec"), vm.inputs[0])
    hs = n.noise(vm.outputs[0], 900., 2.); bm = n.math("MULTIPLY", n.attr("brow"), n.ramp(hs, .36, .54, .5, 1.)); col = n.mix(n.math("MINIMUM", bm, .92), col, rgb(hair))
    nr = n.bump(sp, .0010, .5); nr = n.bump(n.noise(p, 700., 2.), .0006, .5, nr); ro = n.mix(n.attr("lip"), (.54,) * 3, (.36,) * 3); return n.done(col, n.lum(ro), nr)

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

def _seams(n, base, glow, seams):
    """Lignes et zones peintes par champ signe : seams = [(attribut, seuil, largeur, couleur, lueur)] ; largeur 0 = zone pleine au-dela du seuil."""
    em = (0., 0., 0.)
    for a, t, w, col, g in seams or []:
        f = n.attr(a); d = n.math("ABSOLUTE", n.math("SUBTRACT", f, t)) if w else None
        m = n.ramp(d, w * .75, w, 1., 0.) if w else n.ramp(f, t - .0012, t + .0012)
        base = n.mix(m, base, rgb(col)); em = n.mix(m, em, (g,) * 3)
    n.ln(em, n.b.inputs["Emission Color"]); n.b.inputs["Emission Strength"].default_value = 1.
    return base

def fabric(col, rough=.86, dirt=.25, weave=900., seams=None, ground=.3, metal=0., col2=None):
    """Tissu procedural : trame fine, usure, salissures basses."""
    n = N("fabric"); p = n.pos(); vm = n("ShaderNodeMapping"); vm.inputs["Scale"].default_value = (1., 1., .22); n.ln(p, vm.inputs[0]); wv = n.noise(vm.outputs[0], weave, 2.)
    base = n.mix(n.ramp(wv, .35, .65), tuple(x * .78 for x in rgb(col)), tuple(min(1, x * 1.18) for x in rgb(col)))
    big = n.noise(p, 6., 5., .65); base = n.mix(n.math("MULTIPLY", n.ramp(big, .42, .72), dirt), base, n.mix(1., base, (.42, .37, .3), "MULTIPLY"))
    base = n.mix(n.math("MULTIPLY", n.ramp(n.noise(p, 3., 3.), .5, .8), dirt * .5), base, n.mix(1., base, (1.5, 1.45, 1.38), "MULTIPLY"))
    if ground: z = n("ShaderNodeSeparateXYZ"); n.ln(p, z.inputs[0]); base = n.mix(n.math("MULTIPLY", n.math("MULTIPLY", n.ramp(z.outputs[2], 0., .4, 1., 0.), n.ramp(big, .3, .62)), ground), base, rgb("37302a"))
    base = _seams(n, base, 0, seams); return n.done(base, rough, n.bump(wv, .0012, .6), metal)

def leather(col, rough=.45, dirt=.3, ground=.4, seams=None):
    n = N("leather"); p = n.pos(); v = n("ShaderNodeTexVoronoi"); v.inputs["Scale"].default_value = 260.; n.ln(p, v.inputs["Vector"]); big = n.noise(p, 9., 5., .65)
    base = n.mix(n.math("MULTIPLY", n.ramp(big, .4, .7), dirt), rgb(col), tuple(min(1, x * 2.2 + .012) for x in rgb(col)))
    base = _seams(n, base, 0, seams); return n.done(base, rough, n.bump(v.outputs[0], .0012, .7, n.bump(big, .006, .4)), 0.)

def metal(col, rough=.34, wear=.5, seams=None, hammer=.5, metal=1., dirt=.3):
    """Plaque forgee : martelage, rayures, aretes eclaircies."""
    n = N("metal"); p = n.pos(); v = n("ShaderNodeTexVoronoi"); v.inputs["Scale"].default_value = 70.; n.ln(p, v.inputs["Vector"])
    vm = n("ShaderNodeMapping"); vm.inputs["Scale"].default_value = (1., .06, .3); vm.inputs["Rotation"].default_value = (.4, .3, .9); n.ln(p, vm.inputs[0]); sc = n.noise(vm.outputs[0], 700., 3.); big = n.noise(p, 10., 5., .65)
    g = n("ShaderNodeNewGeometry").outputs["Pointiness"]; edge = n.ramp(g, .505, .56)
    base = n.mix(n.math("MULTIPLY", n.ramp(big, .4, .7), dirt), rgb(col), tuple(x * .45 for x in rgb(col)))
    base = n.mix(n.math("MULTIPLY", n.ramp(sc, .58, .7), wear * .6), base, tuple(min(1, x * 1.7 + .05) for x in rgb(col))); base = n.mix(n.math("MULTIPLY", edge, wear), base, tuple(min(1, x * 2. + .08) for x in rgb(col)))
    base = _seams(n, base, 0, seams); r = n.lum(n.mix(n.ramp(big, .35, .7), (rough,) * 3, (min(1, rough * 1.6),) * 3))
    return n.done(base, r, n.bump(v.outputs[0], .003 * hammer, .6, n.bump(sc, .0008, .4)), metal)

def suit(col, rough=.5, seams=None, hexa=230., metal=.0, glossy=.0):
    """Combinaison technique : maille alveolaire, lignes et zones colorees."""
    n = N("suit"); p = n.pos(); v = n("ShaderNodeTexVoronoi", feature="DISTANCE_TO_EDGE"); v.inputs["Scale"].default_value = hexa; n.ln(p, v.inputs["Vector"]); e = n.ramp(v.outputs[0], .02, .12)
    base = n.mix(e, tuple(x * .55 for x in rgb(col)), rgb(col)); big = n.noise(p, 7., 4.); base = n.mix(n.math("MULTIPLY", n.ramp(big, .45, .75), .25), base, tuple(x * .6 for x in rgb(col)))
    base = _seams(n, base, 0, seams); return n.done(base, rough, n.bump(e, .0016, .6), metal)
