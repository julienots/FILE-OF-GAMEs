"""Les bâtiments singuliers : église, mairie, ferme, gare, silo, cathédrale, grands magasins, tours de 1960, ponts, tour de télévision."""
import math
import numpy as np
from shapely.geometry import Polygon, Point, box
import plan as P
from plan import u, R, relief
import bati as B
from bati import *

LIEUX = {}
MAGASINS = set()
CATHEDRALE = Polygon([(-112, -262), (-112, -214), (-28, -214), (-28, -262)])
def reserve():
	B.RES += [Polygon(rect((-40, 412), .12, 17, 40)), Polygon(rect((-72, 470), math.pi / 2, 20, 17)), Polygon(rect((214, 210), -math.pi / 2, 54, 20)), CATHEDRALE.buffer(4), P.PLACES[4][1].buffer(4)]
	for i, g in enumerate(P.ILOTS):
		if g.contains(Point(22, -226)) or g.contains(Point(50, -180)): MAGASINS.add(i)
def magasin(nom, g): 
	for f, b, coin in lots(g, 12.5, (14, 17)): haussmann(nom, f, b, coin=coin)
def batit(): pass
def modernes():
	for k, (c, a, w, d, n, l) in enumerate([((-318, -170), 1.2, 42, 13, 14, 1), ((-330, -250), 1.45, 36, 13, 17, 0), ((-262, -372), .5, 40, 13, 12, 1), ((-150, -470), .3, 46, 13, 16, 0), ((160, -478), -.4, 40, 13, 18, 1), ((262, -420), -.7, 34, 14, 20, 0), ((330, -300), 1.5, 44, 13, 13, 1), ((318, -190), 1.4, 30, 15, 19, 0), ((345, -120), 1.3, 38, 13, 12, 1)]): tour60("m%d" % (k // 2), c, a, w, d, n, l)
