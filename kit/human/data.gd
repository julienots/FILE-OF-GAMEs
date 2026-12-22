extends RefCounted
## Fichier produit par tools/assets/make_humans.py : ne pas modifier à la main.
const BODIES := {
	"anselme": {"sex": "m", "scale": 1.03271, "lift": 0.00784, "height": 1.81, "eye": Vector3(-0.0301, 1.6944, -0.1303), "tris": 5907, "far": 1350},
	"bourgeois": {"sex": "m", "scale": 0.99536, "lift": 0.00303, "height": 1.76, "eye": Vector3(-0.0296, 1.6333, -0.1268), "tris": 5840, "far": 1349},
	"bourgeoise": {"sex": "f", "scale": 0.89617, "lift": 0.00807, "height": 1.67, "eye": Vector3(-0.0297, 1.5533, -0.1242), "tris": 6043, "far": 1349},
	"chasseur": {"sex": "m", "scale": 1.04526, "lift": 0.00287, "height": 1.83, "eye": Vector3(-0.031, 1.714, -0.1336), "tris": 5829, "far": 1348},
	"chasseuse": {"sex": "f", "scale": 0.93703, "lift": 0.0076, "height": 1.72, "eye": Vector3(-0.031, 1.605, -0.1282), "tris": 5832, "far": 1350},
	"domestique": {"sex": "f", "scale": 0.89029, "lift": 0.00661, "height": 1.63, "eye": Vector3(-0.0294, 1.5241, -0.1204), "tris": 5914, "far": 1349},
	"fermier": {"sex": "m", "scale": 0.96667, "lift": 0.01061, "height": 1.7, "eye": Vector3(-0.0289, 1.5862, -0.1211), "tris": 5838, "far": 1350},
	"fille": {"sex": "f", "scale": 0.90212, "lift": 0.00555, "height": 1.66, "eye": Vector3(-0.0298, 1.5441, -0.1192), "tris": 5911, "far": 1349},
	"forgeron": {"sex": "m", "scale": 1.03182, "lift": 0.00102, "height": 1.8, "eye": Vector3(-0.0305, 1.6918, -0.1321), "tris": 5823, "far": 1350},
	"garde": {"sex": "m", "scale": 1.02635, "lift": -0.00313, "height": 1.79, "eye": Vector3(-0.0303, 1.6818, -0.1324), "tris": 5837, "far": 1350},
	"grandmere": {"sex": "f", "scale": 0.83714, "lift": 0.01744, "height": 1.55, "eye": Vector3(-0.028, 1.4454, -0.1387), "tris": 5908, "far": 1350},
	"heritier": {"sex": "m", "scale": 1.02476, "lift": -0.00593, "height": 1.79, "eye": Vector3(-0.0301, 1.679, -0.1326), "tris": 5837, "far": 1350},
	"heritiere": {"sex": "f", "scale": 0.90442, "lift": 0.00592, "height": 1.66, "eye": Vector3(-0.0298, 1.5489, -0.1203), "tris": 5953, "far": 1350},
	"jeune": {"sex": "m", "scale": 1.0127, "lift": -0.00495, "height": 1.77, "eye": Vector3(-0.0298, 1.6588, -0.1308), "tris": 5236, "far": 1349},
	"paysan": {"sex": "m", "scale": 0.9858, "lift": -0, "height": 1.72, "eye": Vector3(-0.0291, 1.6162, -0.1265), "tris": 5836, "far": 1350},
	"paysanne": {"sex": "f", "scale": 0.88254, "lift": 0.00958, "height": 1.62, "eye": Vector3(-0.0292, 1.5137, -0.1265), "tris": 5943, "far": 1349},
	"veilleur": {"sex": "m", "scale": 1.01636, "lift": 0.00478, "height": 1.78, "eye": Vector3(-0.0302, 1.6672, -0.1292), "tris": 5832, "far": 1350},
	"veilleuse": {"sex": "f", "scale": 0.91563, "lift": 0.00868, "height": 1.68, "eye": Vector3(-0.0303, 1.5693, -0.1283), "tris": 5847, "far": 1350},
}
## Accessoires : position dans la main (repère de repos des os, commun à tous les corps).
const GRIPS := {
	"book": {"bone": "hand_l", "xf": Transform3D(Vector3(0.07088, -0.87695, 0.47533), Vector3(0.98552, -0.01202, -0.16912), Vector3(0.15403, 0.48043, 0.8634), Vector3(-0.00167, -0.16068, -0.03322))},
	"spoon": {"bone": "hand_r", "xf": Transform3D(Vector3(0.80284, 0.44704, -0.39447), Vector3(-0.58797, 0.70317, -0.39979), Vector3(0.09866, 0.55291, 0.82738), Vector3(0.01115, -0.03801, -0.08325))},
	"rifle": {"bone": "hand_r", "xf": Transform3D(Vector3(0.36664, 0.90541, -0.21402), Vector3(-0.917, 0.31284, -0.24746), Vector3(-0.15709, 0.28699, 0.94496), Vector3(-0.03157, -0.04513, -0.08149))},
	"lantern": {"bone": "hand_r", "xf": Transform3D(Vector3(0.80728, 0.23957, 0.53936), Vector3(0.18469, 0.76545, -0.61642), Vector3(-0.56053, 0.59723, 0.57369), Vector3(0.03588, -0.06847, -0.04183))},
}
## Vitesse naturelle des allures (m/s).
const GAITS := {"walk": 1.2634, "walk_old": 1.2634, "walk_worry": 0.6108, "run": 3.1764, "panic": 3.9545, "walk_rifle": 1.2634, "run_rifle": 3.1764}
const HIP := 0.94817
