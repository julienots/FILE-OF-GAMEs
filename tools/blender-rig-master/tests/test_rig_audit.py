"""Headless test of rig_audit: a clean rig passes, each injected fault is caught.

    python tools/blender-rig-master/tests/test_rig_audit.py
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "blender"))
sys.path.insert(0, HERE)

import rig_audit  # noqa: E402
import test_terrain_rig as scene_kit  # noqa: E402

FAILS = []


def check(ok, msg):
    print(("  ok   " if ok else "  FAIL ") + msg)
    if not ok:
        FAILS.append(msg)


def skin(ob):
    bpy.ops.mesh.primitive_cylinder_add(radius=0.06, depth=0.4, location=(0.1, 0.0, 0.3))
    leg = bpy.context.object
    leg.parent = ob
    mod = leg.modifiers.new("Armature", "ARMATURE")
    mod.object = ob
    shin = leg.vertex_groups.new(name="shin.L")
    shin.add([v.index for v in leg.data.vertices], 1.0, "REPLACE")
    return leg


def codes(ob, **kw):
    return {f["code"] for f in rig_audit.audit(ob, **kw) if f["severity"] in {"error", "warn"}}


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ob = scene_kit.build_character()
    leg = skin(ob)

    found = rig_audit.audit(ob)
    rig_audit.report(found)
    bad = {f["code"] for f in found if f["severity"] == "error"}
    check(not bad, "clean rig has no error (%s)" % (", ".join(sorted(bad)) or "none"))
    check("mirror_missing" not in codes(ob) and "mirror_position" not in codes(ob), "clean rig is symmetric")
    check("deform_parent" in codes(ob), "pelvis under non-deform torso is reported for deform-only export")
    check(rig_audit.mirror_name("foot_ik.L") == "foot_ik.R" and rig_audit.mirror_name("Arm_Left") == "Arm_Right"
          and rig_audit.mirror_name("Leg") is None, "mirror names")

    ob.pose.bones["shin.L"].constraints["IK"].pole_target = None
    check("ik_pole" in codes(ob), "missing pole target caught")
    ob.scale = (2.0, 2.0, 2.0)
    check("object_scale" in codes(ob), "unapplied object scale caught")
    ob.scale = (1.0, 1.0, 1.0)

    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    ob.data.edit_bones["thigh.R"].head.x -= 0.03
    bpy.ops.object.mode_set(mode="OBJECT")
    check("mirror_position" in codes(ob), "asymmetric bone caught")

    leg.vertex_groups["shin.L"].remove([0])
    check("unweighted" in codes(ob), "unweighted vertex caught")
    for name in ("thigh.L", "foot.L", "pelvis", "shin.R"):
        g = leg.vertex_groups.new(name=name)
        g.add([5], 0.2, "REPLACE")
    check("influences" in codes(ob), "more than 4 influences caught")
    leg.modifiers.clear()
    check("no_modifier" in codes(ob), "skinned mesh without armature modifier caught")

    print("\n%s: %d failure(s)" % ("PASS" if not FAILS else "FAIL", len(FAILS)))
    return 1 if FAILS else 0


if __name__ == "__main__":
    code = main()
    sys.stdout.flush()
    os._exit(code)
