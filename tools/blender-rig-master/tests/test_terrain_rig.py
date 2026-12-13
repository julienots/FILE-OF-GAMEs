"""Headless test of the Terrain Adaptive Rig.

Run with Blender as a Python module (pip install bpy) or with Blender itself:
    python tools/blender-rig-master/tests/test_terrain_rig.py
    blender -b -P tools/blender-rig-master/tests/test_terrain_rig.py

Builds a leg-IK character walking on flat ground, a bumpy sloped terrain with
rock, mud, a puddle painted in a texture mask and a wet zone stored as a mesh
attribute, bakes, then checks every planted frame against independent ray casts.
"""

import math
import os
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "blender"))

import terrain_adaptive_rig as tar  # noqa: E402
from terrain_adaptive_rig import core  # noqa: E402

FPS = 30
FRAMES = (1, 96)
SPEED = 1.0          # m/s
PERIOD = 1.0         # s per full cycle
STANCE = 0.6
REST = 0.10          # ankle height above the sole
PUDDLE_Y = (0.45, 1.05)  # puddle band painted in the rock mask
WET_Y = 1.2              # mud is wet beyond this (mesh attribute)
FAILS = []


def check(ok, msg):
    print(("  ok   " if ok else "  FAIL ") + msg)
    if not ok:
        FAILS.append(msg)


def height(x, y):
    return (0.16 * y + 0.12 * math.sin(1.7 * x + 0.4) * math.cos(1.3 * y)
            + 0.035 * math.sin(7.0 * x + 3.0 * y))


def build_terrain():
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=160, y_subdivisions=160, size=8.0)
    ob = bpy.context.object
    ob.name = "Terrain"
    me = ob.data
    for v in me.vertices:
        v.co.z = height(v.co.x, v.co.y)
    rock = bpy.data.materials.new("Rock_Cliff")
    mud = bpy.data.materials.new("Boue_Chemin")
    me.materials.append(rock)
    me.materials.append(mud)
    for p in me.polygons:
        p.material_index = 1 if p.center.x < 0.0 else 0

    # puddle mask on the rock: white band for y in [0.45, 1.05] m
    img = bpy.data.images.new("PuddleMask", 64, 256, alpha=False, float_buffer=True)
    px = []
    for j in range(256):
        y = (j + 0.5) / 256 * 8.0 - 4.0
        val = 1.0 if PUDDLE_Y[0] <= y <= PUDDLE_Y[1] else 0.0
        for _ in range(64):
            px += [val, val, val, 1.0]
    img.pixels.foreach_set(px)
    rock["tar_mask_image"] = img.name
    rock["tar_mask_preset"] = "water"

    # wet zone on the mud, as a point attribute (y > 1.4 m)
    att = me.attributes.new("tar_wetness", "FLOAT", "POINT")
    for i, v in enumerate(me.vertices):
        att.data[i].value = 1.0 if v.co.y > WET_Y else 0.0
    me.update()
    return ob


def build_character():
    bpy.ops.object.armature_add(enter_editmode=True)
    ob = bpy.context.object
    ob.name = "Walker"
    arm = ob.data
    eb = arm.edit_bones
    eb.remove(eb[0])

    def bone(name, head, tail, parent=None, connect=False, deform=True):
        b = eb.new(name)
        b.head, b.tail = head, tail
        b.parent = eb[parent] if parent else None
        b.use_connect = connect
        b.use_deform = deform
        return b

    bone("root", (0, 0, 0), (0, 0.4, 0), deform=False)
    bone("torso", (0, 0, 0.95), (0, 0, 1.2), "root", deform=False)
    bone("pelvis", (0, 0, 0.95), (0, 0, 1.1), "torso")
    for side, x in (("L", 0.1), ("R", -0.1)):
        bone("thigh." + side, (x, 0, 0.92), (x, 0.03, 0.52), "pelvis")
        bone("shin." + side, (x, 0.03, 0.52), (x, 0, REST), "thigh." + side, connect=True)
        bone("foot." + side, (x, 0, REST), (x, 0.14, 0.02), "shin." + side, connect=True)
        bone("foot_ik." + side, (x, 0, REST), (x, 0.16, REST), "root", deform=False)
        bone("knee_pole." + side, (x, 0.8, 0.55), (x, 0.9, 0.55), "root", deform=False)
    bpy.ops.object.mode_set(mode="POSE")
    for side in "LR":
        ik = ob.pose.bones["shin." + side].constraints.new("IK")
        ik.target, ik.subtarget, ik.chain_count = ob, "foot_ik." + side, 2
        ik.pole_target, ik.pole_subtarget, ik.pole_angle = ob, "knee_pole." + side, math.radians(90)
        cr = ob.pose.bones["foot." + side].constraints.new("COPY_ROTATION")
        cr.target, cr.subtarget = ob, "foot_ik." + side
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def animate(ob):
    """Flat-ground walk: feet stay still in world space during stance."""
    stride = SPEED * PERIOD
    for f in range(FRAMES[0], FRAMES[1] + 1):
        t = (f - FRAMES[0]) / FPS
        root_y = SPEED * t - 1.4
        pb = ob.pose.bones["root"]
        pb.location = (0, root_y, 0)  # bone local Y is world Y here (bone along +Y)
        pb.keyframe_insert("location", frame=f)
        # knees stay bent like a real walk: pelvis 7 cm under the rest pose
        bob = -0.07 + 0.02 * math.cos(4 * math.pi * t / PERIOD)
        tb = ob.pose.bones["torso"]
        tb.location = (0, bob, 0)  # torso local Y is world Z
        tb.keyframe_insert("location", frame=f)
        for side, phase in (("L", 0.0), ("R", 0.5)):
            u = (t / PERIOD + phase) % 1.0
            half = stride * STANCE / 2
            if u < STANCE:
                y = half - (u / STANCE) * 2 * half
                lift = 0.0
            else:
                s = (u - STANCE) / (1 - STANCE)
                y = -half + (0.5 - 0.5 * math.cos(math.pi * s)) * 2 * half
                lift = 0.13 * math.sin(math.pi * s) ** 1.5
            fb = ob.pose.bones["foot_ik." + side]
            # foot_ik rest axes: X world X, Y world Y, Z world Z
            fb.location = (0, y, lift)
            fb.keyframe_insert("location", frame=f)
            fb.rotation_mode = "QUATERNION"
            fb.keyframe_insert("rotation_quaternion", frame=f)


def world_bvh(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    return BVHTree.FromObject(ob, dg)


def ground_at(bvh, x, y):
    loc, nor, _, _ = bvh.ray_cast(Vector((x, y, 50)), Vector((0, 0, -1)))
    return loc


def fcurve_values(action, path, index, frames):
    bag = action.layers[0].strips[0].channelbag(action.slots[0])
    fc = bag.fcurves.find(path, index=index)
    return [fc.evaluate(f) for f in frames]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    tar.register()
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start, scene.frame_end = FRAMES
    terrain = build_terrain()
    ob = build_character()
    animate(ob)
    src = ob.animation_data.action
    frames = list(range(FRAMES[0], FRAMES[1] + 1))
    path = 'pose.bones["foot_ik.L"].location'
    before = fcurve_values(src, path, 2, frames)

    print("bake")
    res = core.bake(scene, ob, ["foot_ik.L", "foot_ik.R"], "torso", [terrain])
    after_src = fcurve_values(src, path, 2, frames)
    check(before == after_src, "source action left untouched")
    check(ob.animation_data.action is res["action"] and res["action"] is not src, "result written to a copy")

    bvh = BVHTree.FromObject(terrain, bpy.context.evaluated_depsgraph_get())
    tracks = {t.name: t for t in res["tracks"]}
    leg = sum(ob.data.bones[b].length for b in ("thigh.L", "shin.L"))

    worst_contact, worst_tilt, worst_clip, worst_reach = 0.0, 0.0, 0.0, 0.0
    sinks = {"rock": [], "water": [], "mud": [], "mud_wet": []}
    planted_frames = 0
    for i, f in enumerate(frames):
        scene.frame_set(f)
        mw = ob.matrix_world
        for side in "LR":
            t = tracks["foot_ik." + side]
            m = mw @ ob.pose.bones["foot_ik." + side].matrix
            pos, up = m.translation, (m.to_quaternion() @ Vector((0, 0, 1)))
            fwd = (m.to_quaternion() @ Vector((0, 1, 0)))
            w, sink = t.weight[i], t.sink[i]
            # 1. evaluated pose matches the baked target
            err = (pos - t.out[i].translation).length
            if err > 1e-4:
                check(False, "frame %d %s evaluated pose drifts %.5f m" % (f, side, err))
            # 2. no sole point enters the ground deeper than the sink
            sd = fwd.cross(up).normalized()  # lateral axis of the (tilted) sole
            sole = pos - up * REST
            gaps = []
            for off in (Vector(), -fwd * 0.06, fwd * 0.16, -sd * 0.045, sd * 0.045):
                q = sole + off
                g = ground_at(bvh, q.x, q.y)
                if g is not None:
                    gaps.append(q.z + sink - g.z)   # >= 0 means above the sunk surface
            worst_clip = max(worst_clip, -min(gaps))
            # 3. reach
            hip = mw @ ob.pose.bones["thigh." + side].head
            tip = mw @ ob.pose.bones["shin." + side].tail
            knee = mw @ ob.pose.bones["shin." + side].head
            worst_reach = max(worst_reach, (hip - pos).length / leg)
            if (tip - pos).length > 0.005:
                check(False, "frame %d %s IK did not reach (%.3f m)" % (f, side, (tip - pos).length))
            heading = Vector((fwd.x, fwd.y, 0)).normalized()
            if (knee - (hip + pos) / 2).dot(heading) < -0.01:
                check(False, "frame %d %s knee bends backwards" % (f, side))
            leg_n = (pos - hip).cross(heading).normalized()  # normal of the leg plane
            if abs((knee - hip).dot(leg_n)) > 0.02:
                check(False, "frame %d %s knee leaves the leg plane by %.3f m"
                      % (f, side, abs((knee - hip).dot(leg_n))))
            if w < 0.97:
                continue
            planted_frames += 1
            # 4. contact: the rigid sole touches the sunk surface at its lowest point
            worst_contact = max(worst_contact, abs(min(gaps)))
            # 5. tilt: compare to an independent 4-probe plane
            h = ground_at(bvh, sole.x - fwd.x * 0.06, sole.y - fwd.y * 0.06)
            to = ground_at(bvh, sole.x + fwd.x * 0.16, sole.y + fwd.y * 0.16)
            a = ground_at(bvh, sole.x - sd.x * 0.045, sole.y - sd.y * 0.045)
            b = ground_at(bvh, sole.x + sd.x * 0.045, sole.y + sd.y * 0.045)
            n = (to - h).cross(b - a).normalized()
            if n.z < 0:
                n.negate()
            rough = {"rock": 2.5, "water": 0.3, "mud": 0.5}.get(t.surface[i], 1.0)
            worst_tilt = max(worst_tilt, math.degrees(up.angle(n)) - rough)
            surf = t.surface[i]
            if surf == "mud" and sole.y > WET_Y:
                surf = "mud_wet"
            if surf in sinks:
                sinks[surf].append(sink)

    print("measures")
    check(planted_frames > 40, "planted frames measured: %d" % planted_frames)
    check(worst_contact < 0.002, "planted sole contact error %.4f m (< 2 mm)" % worst_contact)
    check(worst_tilt < 1.5, "foot tilt vs terrain beyond roughness %.2f deg (< 1.5)" % worst_tilt)
    check(worst_clip < 0.002, "worst sole penetration %.4f m (< 2 mm), all frames" % worst_clip)
    check(worst_reach < 0.995, "max leg stretch %.3f of leg length" % worst_reach)

    avg = {k: (sum(v) / len(v) if v else None) for k, v in sinks.items()}
    print("  sinks", {k: (round(v, 4) if v is not None else None) for k, v in avg.items()},
          {k: len(v) for k, v in sinks.items()})
    check(avg["rock"] is not None and avg["rock"] < 0.003, "rock barely sinks")
    check(avg["mud"] is not None and 0.035 < avg["mud"] < 0.07, "mud sinks about 6 cm")
    check(avg["water"] is not None and avg["water"] > 0.02, "texture puddle on rock sinks")
    check(avg["mud_wet"] is not None and avg["mud_wet"] > avg["mud"] + 0.01, "wet attribute deepens mud")

    plants = [e for e in res["events"] if e["type"] == "plant"]
    surfaces = sorted({e["surface"] for e in plants})
    print("  footsteps", len(plants), surfaces)
    check(len(plants) >= 4, "footstep plants exported")
    check({"rock", "mud"} <= set(surfaces), "footsteps carry the surface")
    dz = res["body_offset"]
    check(max(dz) - min(dz) > 0.1, "body follows terrain height (range %.3f m)" % (max(dz) - min(dz)))
    raw = [min(t.out[i].translation.z - t.mat[i].translation.z for t in res["tracks"]) for i in range(len(dz))]
    extra = [r - d for r, d in zip(raw, dz)]
    check(max(extra) < 0.05 and sum(extra) / len(extra) < 0.015,
          "body does not over-crouch (max %.3f m, mean %.3f m below need)" % (max(extra), sum(extra) / len(extra)))
    jerk = max(abs(dz[i + 1] - 2 * dz[i] + dz[i - 1]) for i in range(1, len(dz) - 1))
    check(jerk < 0.01, "body offset is smooth (max 2nd diff %.4f m)" % jerk)

    print("determinism")
    ob.animation_data.action = src
    res2 = core.bake(scene, ob, ["foot_ik.L", "foot_ik.R"], "torso", [terrain], action_suffix="_b")
    diff = max((a.translation - b.translation).length
               for t1, t2 in zip(res["tracks"], res2["tracks"]) for a, b in zip(t1.out, t2.out))
    check(diff < 1e-9, "two bakes are identical (%.2e)" % diff)

    print("operator")
    ob.animation_data.action = src
    s = scene.tar
    s.armature = ob
    bpy.context.view_layer.objects.active = ob
    bpy.ops.tar.detect_bones()
    check((s.foot_left, s.foot_right, s.body) == ("foot_ik.L", "foot_ik.R", "torso"), "controls detected")
    col = bpy.data.collections.new("Ground")
    scene.collection.children.link(col)
    col.objects.link(terrain)
    s.ground = col
    check(bpy.ops.tar.bake() == {"FINISHED"}, "bake operator finished")
    bpy.context.view_layer.objects.active = terrain
    terrain.active_material_index = 1
    s.preset = "snow"
    bpy.ops.tar.assign_preset()
    check(terrain.data.materials[1]["tar_preset"] == "snow", "surface preset assigned")

    tar.unregister()
    out = os.environ.get("TAR_SAVE")
    if out:
        bpy.ops.wm.save_as_mainfile(filepath=out)
    print("\n%s: %d failure(s)" % ("PASS" if not FAILS else "FAIL", len(FAILS)))
    return 1 if FAILS else 0


if __name__ == "__main__":
    code = main()
    sys.stdout.flush()
    os._exit(code)
