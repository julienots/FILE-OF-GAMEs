"""Morphologie de Thor."""
from base import *
def LR(**k): return {"%s/%s-%s" % (n.split("__")[0], s, n.split("__")[1].replace("_", "-")): v for n, v in k.items() for s in "lr"}
MACRO = {"macrodetails/caucasian-male-young": .66, "macrodetails/caucasian-male-old": .34}
for age, wa in (("young", .66), ("old", .34)):
    for po, wp in (("averageweight", .5), ("maxweight", .5)): MACRO["macrodetails/universal-male-%s-maxmuscle-%s" % (age, po)] = wa * wp; MACRO["macrodetails/proportions/male-%s-maxmuscle-%s-idealproportions" % (age, po)] = wa * wp * .8
CIBLES = {"torso/torso-vshape-incr": .7, "torso/torso-muscle-pectoral-incr": .8, "torso/torso-muscle-dorsi-incr": .8, "torso/torso-scale-horiz-incr": .35, "torso/torso-scale-depth-incr": .25, "neck/neck-scale-horiz-incr": .9, "neck/neck-scale-depth-incr": .5, "neck/neck-back-scale-depth-incr": .6, "stomach/stomach-tone-incr": 1.,
          "head/head-rectangular": .30, "head/head-oval": .15, "head/head-age-incr": .55, "head/head-scale-horiz-incr": .12, "head/head-scale-depth-incr": .15, "chin/chin-width-incr": .5, "chin/chin-bones-incr": .6, "chin/chin-prominent-incr": .3,
          "forehead/forehead-scale-vert-decr": .3, "forehead/forehead-trans-forward": .2, "eyebrows/eyebrows-trans-down": .7, "eyebrows/eyebrows-angle-down": .5, "eyebrows/eyebrows-trans-forward": .5, "nose/nose-hump-incr": .6, "nose/nose-scale-vert-incr": .2, "nose/nose-width2-incr": .4, "nose/nose-volume-incr": .3, "nose/nose-greek-incr": .2, "mouth/mouth-angles-down": .35}
CIBLES.update(LR(cheek__cheek_bones_incr=.8, cheek__cheek_inner_decr=.6, eyes__eye_height2_decr=.45, eyes__eye_bag_incr=.6, eyes__eye_scale_decr=.10, armslegs__lowerarm_muscle_incr=1., armslegs__upperarm_muscle_incr=1., armslegs__upperarm_scale_horiz_incr=.45, armslegs__upperarm_scale_depth_incr=.45, armslegs__lowerarm_scale_depth_incr=.3, armslegs__upperarm_shoulder_muscle_incr=1., armslegs__hand_scale_incr=.35, armslegs__upperleg_muscle_incr=.6, armslegs__lowerleg_muscle_incr=.8, armslegs__foot_scale_incr=.2))
def corps_thor(taille=2.10):
    m, _ = (None, None); from base import _cib; import base; base.cible("nose/nose-hump-incr"); t = base._cib[0]["targets"]; man = [k for k in {**MACRO, **CIBLES} if k not in t]
    if man: print("cibles absentes", man)
    b = Corps({k: v for k, v in MACRO.items() if k in t}, {k: v for k, v in CIBLES.items() if k in t}, taille); return b
