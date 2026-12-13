"""Jump onto a ledge: crouch, take-off, 0.6 s flight over a rock, landing in mud
80 cm higher, recovery. Checks contacts, ballistic flight, ledge reach, impact.

    python tools/blender-rig-master/tests/test_jump.py
"""

import math
import os
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "blender"))
sys.path.insert(0, HERE)

import test_terrain_rig as kit  # noqa: E402
from terrain_adaptive_rig import core  # noqa: E402

FPS = 30
FRAMES = (1, 70)
TAKEOFF, LAND = 25, 43          # first and last airborne frames are 26..42
Y0, Y1 = -0.7, 0.8              # feet before / after
LEDGE = 0.8
G = 9.81
FAILS = []


def check(ok, msg):
    print(("  ok   " if ok else "  FAIL ") + msg)
    if not ok:
        FAILS.append(msg)


def height(y):
    t = min(max((y - 0.35) / 0.15, 0.0), 1.0)
    ledge = LEDGE * t * t * (3 - 2 * t)
    rock = 0.15 * math.exp(-((y + 0.1) / 0.12) ** 2)
    return ledge + rock


def build_terrain():
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=60, y_subdivisions=300, size=6.0)
    ob = bpy.context.object
    ob.name = "Ledge"
    for v in ob.data.vertices:
        v.co.z = height(v.co.y)
    ob.data.materials.append(bpy.data.materials.new("Grass_Field"))
    ob.data.materials.append(bpy.data.materials.new("Boue_Rebord"))
    for p in ob.data.polygons:
        p.material_index = 1 if p.center.y > 0.45 else 0
    ob.data.update()
    return ob


def smooth(a, b, f0, f1, f):
    t = min(max((f - f0) / (f1 - f0), 0.0), 1.0)
    return a + (b - a) * t * t * (3 - 2 * t)


def body_z(f):
    """Pelvis offset of the source clip, authored on flat ground."""
    T = (LAND - TAKEOFF) / FPS
    if f <= 12:
        return -0.05
    if f <= 21:
        return smooth(-0.05, -0.26, 12, 21, f)          # anticipation crouch
    if f <= TAKEOFF:
        return smooth(-0.26, -0.03, 21, TAKEOFF, f)     # push
    if f < LAND:
        t = (f - TAKEOFF) / FPS
        v0 = G * T / 2
        return -0.03 + v0 * t - 0.5 * G * t * t         # ballistic
    if f <= 49:
        return smooth(-0.03, -0.30, LAND, 49, f)        # absorb the landing
    return smooth(-0.30, -0.05, 49, 64, f)


def animate(ob):
    T = (LAND - TAKEOFF) / FPS
    for f in range(FRAMES[0], FRAMES[1] + 1):
        if f <= TAKEOFF:
            ry, lift = Y0, 0.0
        elif f < LAND:
            u = (f - TAKEOFF) / (LAND - TAKEOFF)
            ry = Y0 + (Y1 - Y0) * u
            lift = (body_z(f) + 0.03) + 0.18 * math.sin(math.pi * u)  # legs tuck in the air
        else:
            ry, lift = Y1, 0.0
        root = ob.pose.bones["root"]
        root.location = (0, ry, 0)
        root.keyframe_insert("location", frame=f)
        torso = ob.pose.bones["torso"]
        torso.location = (0, body_z(f), 0)
        torso.keyframe_insert("location", frame=f)
        for side in "LR":
            fb = ob.pose.bones["foot_ik." + side]
            fb.rotation_mode = "QUATERNION"
            fb.location = (0, 0, lift)
            fb.keyframe_insert("location", frame=f)
            fb.keyframe_insert("rotation_quaternion", frame=f)
    assert abs(T - 0.6) < 1e-9


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.fps = FPS
    sc.frame_start, sc.frame_end = FRAMES
    ter = build_terrain()
    ob = kit.build_character()
    animate(ob)
    frames = list(range(FRAMES[0], FRAMES[1] + 1))

    src_body = []
    for f in frames:
        sc.frame_set(f)
        src_body.append((ob.matrix_world @ ob.pose.bones["torso"].head).z)

    res = core.bake(sc, ob, ["foot_ik.L", "foot_ik.R"], "torso", [ter])
    print("flights", res["flights"])
    check(len(res["flights"]) == 1, "one flight detected")
    a, b = res["flights"][0]
    check(a is not None and b is not None and abs(a - TAKEOFF) <= 2 and abs(b - LAND) <= 2,
          "take-off %s and landing %s frames match the clip" % (a, b))

    bvh = BVHTree.FromObject(ter, bpy.context.evaluated_depsgraph_get())
    tracks = {t.name: t for t in res["tracks"]}
    leg = sum(ob.data.bones[n].length for n in ("thigh.L", "shin.L"))
    worst_contact = worst_clip = worst_reach = 0.0
    body = []
    for i, f in enumerate(frames):
        sc.frame_set(f)
        mw = ob.matrix_world
        body.append((mw @ ob.pose.bones["torso"].head).z)
        for side in "LR":
            t = tracks["foot_ik." + side]
            m = mw @ ob.pose.bones["foot_ik." + side].matrix
            pos, q = m.translation, m.to_quaternion()
            up, fwd = q @ Vector((0, 0, 1)), q @ Vector((0, 1, 0))
            sd = fwd.cross(up).normalized()
            sole = pos - up * kit.REST
            gaps = []
            for off in (Vector(), -fwd * 0.06, fwd * 0.16, -sd * 0.045, sd * 0.045):
                p = sole + off
                hit = bvh.ray_cast(Vector((p.x, p.y, 50)), Vector((0, 0, -1)))[0]
                gaps.append(p.z + t.sink[i] - hit.z)
            worst_clip = max(worst_clip, -min(gaps))
            if t.weight[i] > 0.97:
                worst_contact = max(worst_contact, abs(min(gaps)))
            hip = mw @ ob.pose.bones["thigh." + side].head
            tip = mw @ ob.pose.bones["shin." + side].tail
            worst_reach = max(worst_reach, (hip - pos).length / leg)
            if (tip - pos).length > 0.005:
                check(False, "frame %d %s IK misses by %.3f m" % (f, side, (tip - pos).length))

    check(worst_contact < 0.002, "take-off and landing sole contact %.4f m (< 2 mm)" % worst_contact)
    check(worst_clip < 0.002, "no penetration, worst %.4f m (rock, ledge edge)" % worst_clip)
    check(worst_reach < 0.995, "max leg stretch %.3f" % worst_reach)

    ia, ib = frames.index(a), frames.index(b)
    inner = range(ia + 5, ib - 4)
    dd_src = [src_body[k + 1] - 2 * src_body[k] + src_body[k - 1] for k in inner]
    dd_out = [body[k + 1] - 2 * body[k] + body[k - 1] for k in inner]
    err = max(abs(x - y) for x, y in zip(dd_src, dd_out))
    check(err < 0.0015, "flight stays ballistic: body acceleration error %.5f m/frame^2" % err)
    g_est = -sum(dd_out) / len(dd_out) * FPS * FPS
    check(abs(g_est - G) < 0.4, "gravity in flight %.2f m/s^2" % g_est)

    off = [t.out[k].translation.z - t.mat[k].translation.z for t in res["tracks"] for k in inner]
    lin = max(abs(off[k + 1] - 2 * off[k] + off[k - 1]) for k in range(1, len(inner) - 1))
    check(lin < 0.002, "airborne feet ignore the rock below (offset curvature %.4f m)" % lin)

    dz = res["body_offset"]
    check(abs(dz[0]) < 0.03, "body starts at ground level (%.3f)" % dz[0])
    end_sink = min(t.sink[-1] for t in res["tracks"])
    check(abs(dz[-1] - (LEDGE - end_sink)) < 0.03,
          "body ends on the ledge, sunk in the mud (%.3f m up, sink %.3f)" % (dz[-1], end_sink))

    sink = max(max(t.sink) for t in res["tracks"])
    check(sink > 0.07, "landing packs the mud deeper than walking (%.3f m > 0.07)" % sink)
    types = [e["type"] for e in res["events"]]
    land = [e for e in res["events"] if e["type"] == "land"]
    check("takeoff" in types and land, "take-off and land events exported")
    if land:
        check(abs(land[0]["airtime"] - 0.6) < 0.12 and land[0]["surface"] == "mud",
              "landing event: %.2f s in the air, on %s" % (land[0]["airtime"], land[0]["surface"]))

    out = os.environ.get("TAR_SAVE")
    if out:
        bpy.ops.wm.save_as_mainfile(filepath=out)
    print("\n%s: %d failure(s)" % ("PASS" if not FAILS else "FAIL", len(FAILS)))
    return 1 if FAILS else 0


if __name__ == "__main__":
    code = main()
    sys.stdout.flush()
    os._exit(code)
