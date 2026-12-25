"""Projectiles de Mélie : une abeille ronde (clip « vol » en boucle) et une ruche de paille tressée qui dégouline de miel.
Pose de repos utilisable telle quelle : ailes ouvertes, regard vers -Y (soit +Z dans le jeu)."""
import sys; from atelier_c import *
from melie import miel_, contour_lisse, voile, repere
FIN[0] = 1.0
class Objet(PersoC):
    def finir(s, d, poses):
        s.construire(); s.peindre(48); s.armature(); s.clips({"vol": (d, poses, [1.0] * len(poses))}); S_ = atelier.SORTIE
        os.replace(f"{S_}/{s.nom}_0.webp", f"{S_}/{s.nom}.webp"); im = Image.open(f"{S_}/{s.nom}.webp"); s.matiere(f"{S_}/{s.nom}.webp"); print(s.nom, s.tris, "tris", im.size, s.V.min(0).round(3), s.V.max(0).round(3))
    def matiere(s, tex):
        """Export avec la texture dans le fichier et sans couleurs de sommets : le jeu prend la matière telle quelle."""
        import bpy, io; png = tex[:-5] + "_t.png"; Image.open(tex).save(png); m = bpy.data.materials.new(s.nom); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = .55; t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(png); nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
        s.obj.data.materials.clear(); s.obj.data.materials.append(m); bpy.context.scene.render.fps = 30
        for o in bpy.data.objects: o.select_set(True)
        f = f"{atelier.SORTIE}/{s.nom}.glb"; bpy.ops.export_scene.gltf(filepath=f, export_format="GLB", use_selection=True, export_yup=True, export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=True, export_skins=True, export_vertex_color="NONE", export_all_vertex_colors=False, export_image_format="WEBP", export_image_quality=90, export_rest_position_armature=True, export_influence_nb=4); os.remove(png)
        print(s.nom, round(os.path.getsize(f) / 1024), "Ko")
C0 = dict(poil=hexa("ffc02e"), raie=hexa("3f2318"), blanc=hexa("fffdf6"), noir=hexa("241410"), joue=hexa("ff8f6a"), aile=hexa("e4f6fd"), aile2=hexa("7fb8d8"), paille=hexa("f2cf7a"), paille2=hexa("a06f2c"), miel=hexa("ffa814"), miel2=hexa("d8660a"), bois=hexa("b9783f"), bois2=hexa("6e3f22"))
def abeille():
    P = Objet("abeille", .35); P.taille_tex = 256; P.palettes = [C0]; P.ose("racine", (0, 0, 0), (0, 0, .1), None); P.ose("corps", (0, 0, 0), (0, .12, 0), "racine")
    for c, m in (("g", 1), ("d", -1)): P.ose("aile_" + c, (.030 * m, .0, .075), (.17 * m, .05, .15), "corps")
    cy = -.075
    def p_c(p, n, L):
        x, y, z = p.T; c = mel(L["poil"], L["poil"] * A(.86, .62, .4), ss(.2, -.9, n[:, 2]) * .7); c = mel(c, L["raie"], ss(.40, .52, np.abs(((y - .012) / .072) % 1 - .5) * 2) * (y > -.030)); c = mel(c, np.minimum(c * 1.2 + .06, 1), ss(.5, 1, n[:, 2]) * .4)
        return c
    P.piece("ventre", mailler(U(.02, ell((0, .055, 0), (.092, .118, .088)), ell((0, cy, .012), (.088, .080, .082))), (-.12, -.18, -.11), (.12, .20, .12), 106, pas=.012), "corps", p_c)
    def p_o(p, n, L): q = np.abs(p[:, 0]); return mel(L["noir"], L["blanc"], ss(.020, .015, np.hypot(q - .045 + .012 * np.sign(p[:, 0]) * 0, p[:, 2] - .052)))
    P.piece2("oeil", bille((.046, -.128, .030), (.030, .026, .037), 6, 4), "corps", p_o, mat=.9, occ=.2)
    P.piece2("antenne", tube([(.028, -.115, .085), (.045, -.150, .135), (.052, -.185, .140)], [.008, .006, .015], 3, 2), "corps", "raie")
    P.piece("dard", tour([(.020, -.01), (.011, .03), (0, .062)], 4, (0, .160, -.005), base(A(0, 1, -.1), A(1, 0, 0))[:, [1, 2, 0]]), "corps", "raie")
    def aile(d, l, r):
        o, d, w, n = repere(A(.028, .005, .078), d, (.0, -.35, 1)); a = np.linspace(0, PI2, 7, endpoint=False) - np.pi / 2; X = np.stack([np.cos(a) * r, .52 + np.sin(a) * .5], 1); M = o + (d * X[:, 1:2] + w * X[:, :1]) * l; e = n * .004; V = np.vstack([M + e, M - e]); F = np.array([(0, i, i + 1) for i in range(1, 6)] + [(7, 7 + i + 1, 7 + i) for i in range(1, 6)]); return V, F, np.vstack([np.tile(n, (7, 1)), np.tile(-n, (7, 1))]), np.vstack([np.column_stack([X, np.full(7, k), np.zeros(7)]) for k in (1, 0)])
    def p_a(p, n, L, q): u, v = q[:, 0], q[:, 1] - .52; d = np.hypot(u / .30, v / .5); c = mel(L["aile"], L["aile2"], ss(.72, .92, d)); return mel(c, L["aile2"], trait(u, .020) * .7 + trait(np.abs(u) - .15 - .1 * v, .014) * .6)
    P.piece2("aile", aile(norm(A(1, .15, .45)), .215, .32), "aile_{c}", p_a, occ=.1, lum=.10, dens=1.3); P.piece2("ailette", aile(norm(A(.85, .75, .15)), .145, .32), "aile_{c}", p_a, occ=.1, lum=.10, dens=1.2)
    d = .4; poses = []
    for i in range(13): t = i / 12; s = np.sin(PI2 * 3 * t); poses.append({"racine": (np.eye(3), A(0, 0, 0)), "corps": (rot(3 * np.sin(PI2 * t), 0, 5 * np.sin(PI2 * t + 1)), A(0, 0, -.012 * s + .010 * np.sin(PI2 * t))), "aile_g": (rot(0, -30 * s, 8 * np.cos(PI2 * 3 * t)), A(0, 0, 0)), "aile_d": (rot(0, 30 * s, -8 * np.cos(PI2 * 3 * t)), A(0, 0, 0))})
    P.finir(d, poses)
def ruche():
    P = Objet("ruche", .9); P.taille_tex = 512; P.palettes = [C0]; P.ose("racine", (0, 0, 0), (0, 0, .2), None); P.ose("corps", (0, 0, .02), (0, 0, .5), "racine"); N_ = 9
    R_ = lambda h: .325 * np.sqrt(np.maximum(0, 1 - np.maximum(0, (h - .22) / .62) ** 2.3)) * (1 - .12 * ss(.22, 0, h)) + .012
    prof = []
    for i in range(N_):   # bourrelets de paille empilés
        z0, z1 = .05 + .083 * i, .05 + .083 * (i + 1); r = R_((z0 + z1) / 2)
        for k in (.0, .25, .75): prof.append((r - (.024 if k == 0 else 0) + .010 * (k == .25), z0 + (z1 - z0) * k))
    prof = [(0, .05)] + prof + [(.07, .800), (0, .806)]; pr = prof[::-1]; W = 22; an_ = np.linspace(0, PI2, W, endpoint=False)
    def p_p(p, n, L):
        a = np.arctan2(p[:, 0], -p[:, 1]); s = (p[:, 2] - .05) / .083; w = s % 1; i = np.floor(s); b = np.abs((a * 11 / np.pi * 1.6 + i * .5 + .9 * w) % 1 - .5) * 2; c = mel(L["paille2"], L["paille"], .35 + .65 * ss(.0, .5, np.sin(w * np.pi)) * (.72 + .28 * b)); c = mel(c, L["paille2"] * .5, ss(.10, .0, w) * .8 + ss(.95, 1, w) * .4); c = mel(c, L["paille2"] * .75, ss(.88, .98, b) * .7); c = mel(c, L["bois2"], usure(p, 9, 3) * .22)
        d = np.hypot(p[:, 0], (p[:, 2] - .235) * 1.0); f = p[:, 1] < 0; c = mel(c, L["bois"], ss(.112, .104, d) * f); c = mel(c, L["bois2"] * .7, trait(d - .106, .006) * f + trait(d - .082, .004) * f); return mel(c, L["noir"], ss(.080, .072, d) * f)
    P.piece("paille", tour(pr[::-1], W, (0, 0, 0)), "corps", p_p, mat=.05); P.piece("planche", mailler(I(.01, cyl((0, 0, .0), (0, 0, .055), .355, .015), lambda p: -1 + 0 * p[..., 0]), (-.38, -.38, -.03), (.38, .38, .09), 130, pas=.022), "corps", lambda p, n, L: mel(L["bois"], L["bois2"], fil_bois(p, (1, 0, 0), 40, 2) * .7 + ss(.02, .0, p[:, 2]) * .3), mat=.2)
    P.piece("seuil", mailler(boite((0, -.365, .085), (.105, .060, .016), .012), (-.14, -.45, .05), (.14, -.27, .12), 60, pas=.014), "corps", lambda p, n, L: mel(L["bois"], L["bois2"], fil_bois(p, (1, 0, 0), 50, 4) * .7)); P.piece("anneau", mailler(tore((0, 0, .835), .050, .019, (1, .3, 0)), (-.09, -.09, .74), (.09, .09, .92), 130, pas=.009), "corps", lambda p, n, L: mel(L["paille2"], L["paille"], .5 + .5 * np.sin(np.arctan2(p[:, 2] - .835, p[:, 0]) * 14)))
    def S_(a, z, e=0.0): r = R_(np.array([z]))[0] + e; return A(np.sin(a) * r, -np.cos(a) * r, z)
    cou = []
    for a, l, r in ((-.95, .30, .044), (-.42, .20, .036), (.18, .13, .040), (.62, .40, .048), (1.25, .22, .036), (1.95, .34, .044), (2.65, .20, .038), (3.45, .36, .046), (4.25, .24, .040), (4.8, .16, .034)): z = [.735, .735 - l * .33, .735 - l * .7, .735 - l]; cou.append(courbe([S_(a, h, .004) for h in z], [r * .8, r * .72, r * .75, r * 1.12]))
    cal = I(.012, S(.01, ell((0, 0, .60), (.285, .285, .235)), ell((0, 0, .55), (.24, .24, .20))), plan((0, 0, .715), (0, 0, -1))); P.piece("miel", mailler(U(.030, cal, *cou), (-.42, -.42, .26), (.42, .42, .87), 620, pas=.0135), "corps", lambda p, n, L: mel(mel(L["miel"], np.minimum(L["miel"] * 1.2 + .14, 1), ss(.3, .95, n[:, 2]) * .6), L["miel2"], ss(.25, -.8, n[:, 2]) * .6), mat=1.0, lum=.20)
    P.finir(.4, [{"racine": (np.eye(3), A(0, 0, 0)), "corps": (rot(2.5 * np.sin(PI2 * i / 12), 2.5 * np.cos(PI2 * i / 12), 0), A(0, 0, 0))} for i in range(13)])
if __name__ == "__main__":
    for f in sys.argv[1:] or ("abeille", "ruche"): globals()[f]()
