"""Regression tests for bugs found in independent review (one block per bug).

    python tools/blender-rig-master/tests/test_regressions.py
"""

import math
import os
import sys
import tempfile

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "blender"))
sys.path.insert(0, HERE)

import rig_audit  # noqa: E402
import test_terrain_rig as kit  # noqa: E402
from terrain_adaptive_rig import core  # noqa: E402

FAILS = []
FEET = ["foot_ik.L", "foot_ik.R"]


def check(ok, msg):
    print(("  ok   " if ok else "  FAIL ") + msg)
    if not ok:
        FAILS.append(msg)


def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.fps = kit.FPS
    sc.frame_start, sc.frame_end = kit.FRAMES
    ter = kit.build_terrain()
    ob = kit.build_character()
    kit.animate(ob)
    return sc, ter, ob


def source_survives_save():
    sc, ter, ob = fresh()
    name = ob.animation_data.action.name
    core.bake(sc, ob, FEET, "torso", [ter])
    path = os.path.join(tempfile.mkdtemp(), "orphan.blend")
    bpy.ops.wm.save_as_mainfile(filepath=path)
    bpy.ops.wm.open_mainfile(filepath=path)
    check(name in bpy.data.actions, "source action survives save and reload")


def overhang_ignored():
    sc, ter, ob = fresh()
    bpy.ops.mesh.primitive_plane_add(size=20, location=(0, 0, 2.2))
    roof = bpy.context.object
    res = core.bake(sc, ob, FEET, "torso", [ter, roof])
    top = max(m.translation.z for t in res["tracks"] for m in t.out)
    check(top < 1.0, "a surface 2.2 m overhead is ignored (highest foot %.2f m)" % top)


def partial_range_euler():
    sc, ter, ob = fresh()
    for side in "LR":
        pb = ob.pose.bones["foot_ik." + side]
        pb.rotation_mode = "XYZ"
        for f in range(kit.FRAMES[0], kit.FRAMES[1] + 1):
            pb.rotation_euler = (0.0, 0.0, 3.3 if f < 50 else 3.0)  # yaw near +-pi
            pb.keyframe_insert("rotation_euler", frame=f)
    core.bake(sc, ob, FEET, "torso", [ter], frame_start=10, frame_end=60)
    worst = 0.0
    for f in range(9, 62):
        sc.frame_set(f)
        a = ob.pose.bones["foot_ik.L"].rotation_euler.z
        sc.frame_set(f + 1)
        b = ob.pose.bones["foot_ik.L"].rotation_euler.z
        worst = max(worst, abs(b - a))
    check(worst < 0.5, "no euler spin at the edges of a partial bake (max yaw step %.3f rad)" % worst)


def body_required():
    sc, ter, ob = fresh()
    try:
        core.bake(sc, ob, FEET, None, [ter])
        check(False, "baking IK legs without a body control is refused")
    except ValueError:
        check(True, "baking IK legs without a body control is refused")


def audit_cases():
    sc, ter, ob = fresh()
    ob.rotation_mode = "QUATERNION"
    ob.rotation_quaternion = (math.cos(math.pi / 4), math.sin(math.pi / 4), 0, 0)
    check("object_rotation" in codes(ob), "quaternion-rotated rig is reported")
    ob.rotation_quaternion = (1, 0, 0, 0)

    empty = bpy.data.objects.new("Scaler", None)
    sc.collection.objects.link(empty)
    empty.scale = (0.01, 0.01, 0.01)
    ob.parent = empty
    bpy.context.view_layer.update()
    check("object_scale" in codes(ob), "scale inherited from a parent is reported")
    ob.parent = None
    bpy.context.view_layer.update()

    bpy.ops.mesh.primitive_cube_add(size=0.1)
    prop = bpy.context.object
    prop.parent, prop.parent_type, prop.parent_bone = ob, "BONE", "pelvis"
    found = codes(ob)
    check("no_modifier" not in found and "unweighted" not in found, "bone-parented prop is not a skinning error")

    check(rig_audit.mirror_name("mixamorig:LeftArm") == "mixamorig:RightArm", "Mixamo names mirror")
    check(rig_audit.mirror_name("LeftUpLeg") == "RightUpLeg", "Left/Right prefixes mirror")

    ob.pose.bones["shin.L"].constraints["IK"].target = None
    check("constraint_target" not in codes(ob), "targetless IK is not reported as broken")


def codes(ob):
    return {f["code"] for f in rig_audit.audit(ob) if f["severity"] in {"error", "warn"}}


def main():
    for fn in (source_survives_save, overhang_ignored, partial_range_euler, body_required, audit_cases):
        print(fn.__name__)
        fn()
    print("\n%s: %d failure(s)" % ("PASS" if not FAILS else "FAIL", len(FAILS)))
    return 1 if FAILS else 0


if __name__ == "__main__":
    code = main()
    sys.stdout.flush()
    os._exit(code)
