# From Blender to a game engine (Godot 4.x focus, mobile)

## Before export
- `rig_audit.py` with no error: transforms applied, symmetric bones, deform tree connected, max 4 influences, weights normalised, no unweighted vertex.
- Deform bone budget on mobile: keep humanoids under about 70-120 deform bones (fingers and face are the first to cut for distant NPCs).
- Actions named for the engine (`walk`, `run`, `idle_breath`, `turn_l_90`), one action per clip, each starting and ending on the same pose if it loops. Push each action to an NLA track or mark it with a fake user so it exports.
- Bake constraints into DEF bones at export (the glTF exporter samples them when "Always Sample Animations" is on).

## glTF 2.0 export (File > Export > glTF)
- Format: `.glb`. Include: selected objects or visible.
- Data > Armature: **Export Deformation Bones Only** on (control and MCH bones stay in Blender). Requires the connected DEF tree.
- Animation: export all actions (or NLA tracks), sampling rate matching the scene fps, **Always Sample Animations** on, optimise animation size on.
- Shape keys on for faces and correctives; shape key animation if visemes are keyed.
- +Y up conversion on (default). The character faces -Y in Blender so it faces the engine's forward after conversion; check once in the engine.

## Godot import (Advanced Import Settings)
- Select the `Skeleton3D`, Retarget > `bone_map`: new BoneMap with the `SkeletonProfileHumanoid` preset for humanoids. Map bones, then enable rest fixing options so clips from different rigs share one skeleton (Godot docs, "Retargeting 3D Skeletons").
- Animations: set loop mode per clip on import, root motion through `AnimationMixer.root_motion_track` pointing at the root bone.
- Mobile: compress animations on import, LOD for distant NPCs, fewer bones per LOD where possible.

## Runtime polish
- Foot IK on terrain: a custom `SkeletonModifier3D` (see 03-terrain-adaptive-rig.md) after the animation.
- Look-at for NPC heads and eyes with angle limits and smoothing.
- Footstep audio per surface from the footstep JSON or animation method tracks, with the ground's surface tag.
- Validate on a real mid-range phone: frame time, skinning cost with many NPCs, no foot sliding at gameplay speed.
