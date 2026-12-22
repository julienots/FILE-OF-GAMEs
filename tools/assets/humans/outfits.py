"""Tenue de chaque rôle. Une fonction par personnage : w = garde-robe (wardrobe.py)."""
from .mats import cloth as C, leather as L, flat
LINEN, WOOL, CORD, FLEECE, CABAN, COTTON, VELVET, JACQ, SATIN = "rough_linen", "poly_wool_herringbone", "ribbed_corduroy", "knitted_fleece", "caban", "cotton_jersey", "velour_velvet", "floral_jacquard", "crepe_satin"

def paysan(w):
    w.trousers(C(CORD, "4a3d2c", .3, .6), leg=.034); w.boots(L("3a2718"), .26)
    w.shirt(C(LINEN, "b8a98a", .4, .5, ground=0, tint=0), collar=True); g = w.bodice(C(WOOL, "4b4436", .35, .5, ground=0), neck_v=.20, points=.03); w.buttons(g, "6b5a34", 5, w.T.waist - .01, w.T.waist + .19)
    w.scarf(C(COTTON, "7a2f22", .3, .4, ground=0), tails=False, tris=200, fat=.014, r=.060); w.hat(C(WOOL, "3b352c", .3, .5, ground=0), "casquette")
def fermier(w):
    w.trousers(C(WOOL, "3f3a34", .35, .7), leg=.036); w.boots(L("2f2016"), .30)
    w.shirt(C(LINEN, "a39a84", .4, .6, ground=0, tint=0)); j = w.bodice(C(FLEECE, "4d4030", .3, .6, ground=0), "vest", ample=.030, over_arm=True, opening=.035, bottom=w.T.hip - .02, tris=1050, sleeve=.026); w.straps(L("3a2718"), .09, .004, .03)
    w.hat(C("hessian_230", "a8894f", .22, .5, ground=0, tint=0), "paille", L("4a3420", .6, .4, 0))
def jeune(w):
    w.trousers(C(LINEN, "5a5344", .4, .6), leg=.030); w.boots(L("443021"), .20)
    w.shirt(C(LINEN, "c4b89c", .4, .4, ground=0), sleeve=.018, cut=.66, open_=.10); w.waistband(C(LINEN, "534c3e", .4, .5, ground=0), h=.05); w.straps(L("4b2f1c", .6, .3, 0), .085, .004, .032)
    w.scarf(C(COTTON, "3f4f58", .3, .4, ground=0), tails=False, tris=200, fat=.013, r=.062)
def forgeron(w):
    w.trousers(C(WOOL, "33302c", .35, .7), leg=.034); w.boots(L("2a1c13"), .28)
    w.shirt(C(LINEN, "8f8570", .4, .7, ground=0), sleeve=.024, cut=.56, open_=.09); w.apron(L("4a3020", .55, .8, .4), bottom=.42, spread=1.0, bib=True, bow=False, tris=420)
def paysanne(w):
    w.boots(L("2c1e15"), .36, tris=300); w.skirt(C(WOOL, "4c4a55", .35, .6), flare=.20, pleats=20, depth=.014)
    w.shirt(C(LINEN, "b5a98e", .4, .5, ground=0, tint=0), sleeve=.026); b = w.bodice(C(FLEECE, "4a2d28", .3, .5, ground=0), "corsage", ample=.018, neck_v=.13, vw=.08, bottom=w.T.waist - .02); w.buttons(b, "3a2a1c", 7, w.T.waist, w.T.waist + .22, r=.005)
    w.apron(C(LINEN, "a59c86", .4, .7, tint=0), bottom=.22); w.shawl(C(WOOL, "5b4a3a", .3, .5, ground=0), low=.20); w.coif(C(LINEN, "c9c0aa", .4, .35, ground=0, tint=0))
def fille(w):
    w.boots(L("3a281b"), .36, tris=300); w.skirt(C(LINEN, "5b3b34", .4, .55), flare=.21, pleats=24, depth=.013, bottom=.07)
    w.shirt(C(LINEN, "cbbfa6", .4, .35, ground=0, tint=0), sleeve=.020, cut=.80, open_=.07); b = w.bodice(C(WOOL, "33403a", .3, .45, ground=0), "corsage", ample=.017, neck_v=.17, vw=.10, points=.02); w.buttons(b, "c8b48a", 6, w.T.waist, w.T.waist + .14, x=.014, r=.004)
    w.apron(C(LINEN, "8f8671", .4, .7, tint=0), bottom=.34, spread=.95, tris=320)
def grandmere(w):
    w.boots(L("1f1713"), .36, tris=300); w.skirt(C(FLEECE, "2e2a2c", .3, .6), flare=.18, pleats=18, depth=.013)
    b = w.bodice(C(FLEECE, "332d2f", .3, .5, ground=0), "robe", ample=.018, over_arm=True, sleeve=.018, bottom=w.T.waist - .03, tris=780); w.buttons(b, "15110f", 9, w.T.waist, w.T.neck - .06, r=.005); w.collar(C(LINEN, "b3aa98", .4, .3, ground=0, tint=0), .022, .012, gap=.012)
    w.shawl(C("wool_boucle", "3f3b3a", .5, .5, ground=0), low=.26, ample=.034, tris=620); w.coif(C(LINEN, "bfb6a2", .4, .4, ground=0, tint=0))
def bourgeois(w):
    w.trousers(C(WOOL, "2c2b2f", .3, .15, ground=.1), leg=.022, bottom=.06); w.boots(L("120f0e", .28, .1, .1), .14, tris=240)
    w.shirt(C(COTTON, "d0c8b8", .3, .1, ground=0, tint=0), sleeve=.012); g = w.bodice(C(JACQ, "5a3a2c", .35, .1, ground=0), neck_v=.19, points=.03); w.buttons(g, "a88b45", 6, w.T.waist - .01, w.T.waist + .20, r=.006)
    j = w.bodice(C(WOOL, "26252a", .3, .15, ground=0), "redingote", ample=.030, over_arm=True, opening=.055, bottom=w.T.waist - .03, tris=950, sleeve=.014); w.lapels(j, C(VELVET, "1c1a1e", .3, .1, ground=0), opening=.055)
    w.skirt(C(WOOL, "26252a", .3, .15, ground=.1), bottom=w.T.knee + .04, flare=.09, pleats=0, depth=0, opening=.38, tris=560, weight="coat", name="basque", over=.010); w.collar(C(VELVET, "1c1a1e", .3, .1, ground=0), .045, .035, gap=.024, open_=.75)
    w.scarf(C(SATIN, "3a1a1c", .3, .05, ground=0), tails=False, tris=170, fat=.011, r=.056)
def bourgeoise(w):
    w.boots(L("120f0e", .3, .1, .1), .36, tris=300); w.skirt(C(VELVET, "2e1520", .3, .15, ground=.15, rough=.75), flare=.26, pleats=26, depth=.016, train=.10, tris=1500, bottom=.03)
    b = w.bodice(C(VELVET, "2e1520", .3, .1, ground=0, rough=.75), "corsage", ample=.013, over_arm=True, sleeve=.012, bottom=w.T.waist - .03, tris=820, points=.05); w.buttons(b, "8b7236", 11, w.T.waist - .02, w.T.neck - .05, r=.005)
    w.collar(C("quatrefoil_jacquard_fabric", "c9bda6", .15, .05, ground=0, tint=0), .034, .0, gap=.010, open_=.10); w.waistband(C(SATIN, "1a1014", .3, .05, ground=0), h=.045)
def heritier(w):
    w.trousers(C(WOOL, "4a4640", .3, .1, ground=.1), leg=.020, bottom=.06); w.boots(L("1a1310", .3, .1, .1), .14, tris=240)
    w.shirt(C(COTTON, "d8d0c2", .3, .05, ground=0, tint=0), sleeve=.022); g = w.bodice(C(SATIN, "3c4438", .35, .1, ground=0), neck_v=.18, points=.03); w.buttons(g, "b39a55", 6, w.T.waist - .01, w.T.waist + .20, r=.006)
    j = w.bodice(C(WOOL, "3a322c", .3, .15, ground=0), "veste", ample=.028, over_arm=True, opening=.06, bottom=w.T.hip - .04, tris=1050, sleeve=.012); w.lapels(j, C(WOOL, "352d28", .3, .1, ground=0), opening=.06); w.collar(C(WOOL, "352d28", .3, .1, ground=0), .040, .032, gap=.022, open_=.75)
    w.scarf(C(SATIN, "28323c", .3, .05, ground=0), tails=False, tris=170, fat=.011, r=.055)
def heritiere(w):
    w.boots(L("2a1c16", .35, .1, .1), .36, tris=300); w.skirt(C(COTTON, "8b8a86", .3, .1, ground=.2), flare=.24, pleats=30, depth=.013, tris=1500, bottom=.04, mass=.2)
    b = w.bodice(C(COTTON, "8b8a86", .3, .1, ground=0), "corsage", ample=.014, over_arm=True, sleeve=.022, bottom=w.T.waist - .03, tris=820); w.buttons(b, "cfc6b2", 10, w.T.waist - .01, w.T.neck - .05, r=.0045)
    w.collar(C("quatrefoil_jacquard_fabric", "d8cfbc", .15, .05, ground=0, tint=0), .020, .012, gap=.012, open_=.12); w.waistband(C(SATIN, "2b3947", .3, .05, ground=0, tint=0), h=.05); w.shawl(C("quatrefoil_jacquard_fabric", "4a4f5c", .2, .1, ground=0), low=.10, arm=.30, ample=.024, tris=420, front=.10)
def domestique(w):
    w.boots(L("15110f", .4, .2, .2), .36, tris=300); w.skirt(C(FLEECE, "1f1e22", .3, .2, ground=.2), flare=.20, pleats=22, depth=.012, bottom=.05)
    b = w.bodice(C(FLEECE, "1f1e22", .3, .2, ground=0), "robe", ample=.015, over_arm=True, sleeve=.015, bottom=w.T.waist - .03, tris=800); w.collar(C(COTTON, "d6d0c4", .3, .1, ground=0, tint=0), .026, .022, gap=.012, open_=.15)
    w.apron(C(COTTON, "cfc9bc", .3, .35, ground=.2, tint=0), bottom=.20, spread=1.25, bib=True, tris=420); w.coif(C(COTTON, "d6d0c4", .3, .1, ground=0, tint=0), puff=.012)
def veilleur(w):
    w.trousers(C(WOOL, "2d2a28", .35, .7), leg=.030); w.boots(L("241811"), .34)
    j = w.bodice(C(CABAN, "3a3a34", .3, .5, ground=0), "manteau", ample=.034, over_arm=True, bottom=w.T.waist - .03, tris=950, sleeve=.030); w.buttons(j, "7c6a3a", 5, w.T.waist + .02, w.T.neck - .09, x=.045, r=.009)
    w.skirt(C(CABAN, "3a3a34", .3, .5), bottom=.30, flare=.13, pleats=7, depth=.008, opening=.05, tris=720, weight="coat", name="pans", over=.014, bend=1.2); w.waistband(L("2e1e13"), h=.045, r=.008)
    w.shawl(C(CABAN, "33332e", .3, .5, ground=0), low=.13, arm=.40, ample=.046, tris=520, front=.035); w.collar(C(CABAN, "33332e", .3, .4, ground=0), .055, .0, gap=.032, open_=.5, flare=.01)
    w.scarf(C(COTTON, "5e5340", .3, .5, ground=0), tails=False, tris=200, fat=.018, r=.066); w.hat(C(CABAN, "1f1d1b", .3, .5, ground=0), "melon", L("3a2a1c", .5, .3, 0))
def veilleuse(w):
    w.boots(L("241811"), .22, tris=240); w.skirt(C(WOOL, "3a3634", .35, .7), flare=.17, pleats=18, depth=.012, bottom=.07)
    j = w.bodice(C(CABAN, "3b3b40", .3, .5, ground=0), "manteau", ample=.030, over_arm=True, bottom=w.T.waist - .03, tris=950, sleeve=.026); w.buttons(j, "7c6a3a", 5, w.T.waist + .02, w.T.neck - .09, x=.04, r=.009)
    w.skirt(C(CABAN, "3b3b40", .3, .5), bottom=w.T.knee - .05, flare=.17, pleats=7, depth=.008, opening=.05, tris=640, weight="coat", name="pans", over=.018, bend=1.2); w.waistband(L("2e1e13"), h=.045, r=.008)
    w.shawl(C(WOOL, "4a4038", .3, .5, ground=0), low=.18, ample=.042, tris=520); w.coif(C(FLEECE, "4c3a30", .3, .5, ground=0), frill=False, puff=.006, scarf=True)
def _hunter(w, skirt=False):
    w.trousers(C(WOOL, "1f1c1c", .35, .6), leg=.022); w.boots(L("1a120e", .42), .42, ample=.012, tris=420)
    w.shirt(C(LINEN, "8b8272", .4, .5, ground=0, tint=0)); g = w.bodice(L("2a1b14", .5, .5, 0), neck_v=.14, points=.02); w.buttons(g, "8d8a80", 6, w.T.waist, w.T.waist + .24, r=.007)
    j = w.bodice(L("1d1614", .48, .6, 0), "manteau", ample=.034, over_arm=True, opening=.05, bottom=w.T.waist - .03, tris=1000, sleeve=.022); w.lapels(j, L("241a16", .5, .4, 0), opening=.05)
    w.skirt(L("1d1614", .48, .6, .7), bottom=.24, flare=.17, pleats=6, depth=.010, opening=.30, tris=820, weight="coat", name="pans", over=.014, bend=1.0); w.collar(L("1d1614", .48, .4, 0), .06, .0, gap=.030, open_=.6, flare=.012)
    w.waistband(L("3a2516", .4, .4, 0), h=.05, r=.006, z=w.T.waist + .0); w.scarf(C(FLEECE, "7c1216", .3, .35, ground=0, tint=0), tails=True, tris=420, fat=.021, r=.068); w.hat(C(CABAN, "121113", .3, .4, ground=0, tint=0), "large", L("5a1014", .5, .3, 0), tilt=.12, tris=460)
def chasseur(w): _hunter(w)
def chasseuse(w): _hunter(w)
def anselme(w):
    w.boots(L("14100e"), .36, tris=300); w.skirt(C(CABAN, "141317", .3, .3, ground=.6, tint=0), bottom=.05, flare=.15, pleats=12, depth=.010, tris=1300, bend=.8, name="soutane")
    b = w.bodice(C(CABAN, "141317", .3, .3, ground=0, tint=0), "soutane", ample=.018, over_arm=True, sleeve=.026, bottom=w.T.waist - .03, tris=850); w.buttons(b, "2a282c", 14, w.T.waist, w.T.neck - .05, r=.0055); w.collar(C(COTTON, "c4beb0", .3, .1, ground=0, tint=0), .020, .0, gap=.009, open_=.12)
    w.waistband(C(SATIN, "5c0f14", .3, .2, ground=0, tint=0), h=.085); w.shawl(C(CABAN, "17161a", .3, .3, ground=0, tint=0), low=.10, arm=.38, ample=.034, tris=460, front=.02)
    w.scarf(C(FLEECE, "7c1216", .3, .3, ground=0, tint=0), tails=True, tris=380, fat=.015, r=.062); w.hat(C(CABAN, "111013", .3, .3, ground=0, tint=0), "saturne", C(SATIN, "4a0d11", .3, .1, ground=0, tint=0))
def garde(w):
    w.trousers(C(CORD, "a39c88", .25, .5, ground=.4, tint=0), leg=.012, ample=.009); w.boots(L("15100d", .35, .4), .46, ample=.013, tris=420)
    w.shirt(C(COTTON, "bdb5a2", .3, .3, ground=0, tint=0)); j = w.bodice(C(CABAN, "17223a", .3, .4, ground=0, tint=.3), "manteau", ample=.030, over_arm=True, bottom=w.T.waist - .03, tris=980, sleeve=.018); w.buttons(j, "b0923c", 7, w.T.waist + .01, w.T.neck - .08, x=.05, r=.009)
    w.skirt(C(CABAN, "17223a", .3, .4, tint=.3), bottom=w.T.knee - .04, flare=.13, pleats=5, depth=.008, opening=.10, tris=640, weight="coat", name="pans", over=.012, bend=1.2); w.collar(C(CABAN, "6a1418", .3, .3, ground=0, tint=0), .045, .0, gap=.020, open_=.16)
    w.waistband(L("c0b8a4", .6, .5, 0), h=.05, r=.007); w.baldric(L("c8c0ac", .6, .5, 0), 1); w.hat(C(CABAN, "131318", .3, .3, ground=0, tint=0), "tricorne", C(COTTON, "b9b09a", .3, .3, ground=0, tint=0), tris=480)
