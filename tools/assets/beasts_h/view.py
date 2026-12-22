"""Aperçu Cycles (processeur, peu d'échantillons) d'un maillage numpy coloré par sommet."""
import bpy, numpy as np


def mesh(name, v, f, col=None, smooth=True):
    me = bpy.data.meshes.new(name)
    f = np.asarray(f)
    n = f.shape[1]
    me.vertices.add(len(v))
    me.vertices.foreach_set("co", np.asarray(v, np.float32).ravel())
    me.loops.add(f.size)
    me.loops.foreach_set("vertex_index", f.astype(np.int32).ravel())
    me.polygons.add(len(f))
    me.polygons.foreach_set("loop_start", np.arange(0, f.size, n, dtype=np.int32))
    me.update(calc_edges=True)
    me.validate()
    if smooth:
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    if col is not None:
        a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        a.data.foreach_set("color", np.concatenate([col, np.ones((len(v), 1))], 1).astype(np.float32).ravel())
    return me


def render(items, path, views, res=420, samples=12, night=False):
    """items : [(v, f, col)] ; views : [(pos, cible, champ)] ; une planche horizontale est écrite."""
    from PIL import Image
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.threads_mode = "FIXED"
    sc.render.threads = 2
    sc.render.resolution_x = sc.render.resolution_y = res
    sc.view_settings.view_transform = "Standard"
    m = bpy.data.materials.new("m")
    m.use_nodes = True
    nt = m.node_tree
    a = nt.nodes.new("ShaderNodeAttribute")
    a.attribute_name = "Col"
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = .5
    nt.links.new(a.outputs["Color"], b.inputs["Base Color"])
    for i, (v, f, c) in enumerate(items):
        v = np.asarray(v)
        if c is None:
            c = np.full((len(v), 3), .5)
        me = mesh("o%d" % i, np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1), f, c)
        me.materials.append(m)
        o = bpy.data.objects.new("o%d" % i, me)
        sc.collection.objects.link(o)
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.45, .5, .6, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = .35
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.2
    sun.data.angle = .1
    sc.collection.objects.link(sun)
    from mathutils import Vector
    shots = []
    for i, (p, t, fov) in enumerate(views):
        p, t = Vector((p[0], -p[2], p[1])), Vector((t[0], -t[2], t[1]))
        cam.location = p
        cam.rotation_euler = (t - p).to_track_quat("-Z", "Y").to_euler()
        cam.data.angle = np.radians(fov)
        d = (p - t).normalized()
        side = d.cross(Vector((0, 0, 1)))
        L = d * .5 + side * .8 + Vector((0, 0, .9))
        sun.rotation_euler = L.to_track_quat("Z", "Y").to_euler()
        sc.render.filepath = "%s_%d.png" % (path, i)
        bpy.ops.render.render(write_still=True)
        shots.append(Image.open(sc.render.filepath).convert("RGB"))
    W = Image.new("RGB", (res * len(shots), res))
    for i, s in enumerate(shots):
        W.paste(s, (res * i, 0))
    W.save(path + ".jpg", quality=90)


def turn(c, dist, h=None, angs=(0, 90, 180, 35), fov=40):
    """Vues autour d'un centre ; 0 = de face (l'être regarde vers -Z)."""
    r = []
    for a in angs:
        t = np.radians(a)
        r.append(((c[0] + np.sin(t) * dist, (c[1] if h is None else h), c[2] - np.cos(t) * dist), c, fov))
    return r
