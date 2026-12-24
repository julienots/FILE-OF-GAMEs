"""Mesure chaque fichier livré et écrit data/sons.json. python verifier.py [--rapport]
db est calculé : niveau voulu en jeu (CIBLES, en LUFS momentanés à la source) moins sonie mesurée, plafonné à 0.
Musiques et ambiances portent leur niveau dans le fichier (db = 0) : scripts/son.gd ne leur applique pas db, et retire 3 dB aux ambiances. Pour une musique, un premier temps frappé après un silence est voulu : seul le saut au raccord compte. Contrôles : crête, attaque, raccord des boucles, durée, nombre de variantes."""
import sys, collections
from base import *
# nom: (variantes, niveau voulu, portée m, boucle)
C_ = """marteau_lancer 3 -17 60|marteau_vol 1 -21 60 b|marteau_retour 1 -20 80 b|marteau_attrape 3 -12.5 90|marteau_coup 4 -13 70|marteau_pierre 4 -14 80|marteau_souffle 4 -21 30|poing 4 -14.5 50|parade 2 -15 60|parade_parfaite 2 -14 70|execution 2 -12.5 70|os_brise 3 -18 40|chair 4 -18 40|saisir 2 -18 40|esquive 2 -22 25
eclair 5 -11.5 220|eclair_loin 3 -17 0|tonnerre_proche 3 -13 0|tonnerre_loin 5 -21 0|arc 5 -25 25|arc_boucle 1 -27 25 b|orage_boucle 1 -22 0 b|tornade_boucle 1 -16 120 b|impact_sol 3 -12 150|onde 3 -13 140|explosion 3 -11.5 220|gravats 4 -20 50|bois_casse 3 -16 80|pierre_casse 3 -15 90|pilier_tombe 2 -13 150
teleport 2 -15 80|gravite 1 -15 90|telekinesie 1 -19 60|rocher_leve 1 -16 80|temps_lent 1 -15 0|temps_stop 1 -14 0|temps_reprise 1 -13.5 0|lance 3 -17 100|einherjar 1 -14 120|bouclier 1 -16 60|jugement 1 -11.5 250|matiere 1 -17 70|faille_ouvre 1 -14.5 120|faille_boucle 1 -21 50 b|doubles 1 -16 80|desintegre 1 -16 80|chaines 2 -17 80|prescience 1 -18 0|muraille 1 -14 120|trou_noir 1 -15 150 b|trou_noir_fin 1 -12 250|absorbe 1 -16 80|meteore_chute 1 -15 250|distorsion 1 -16 90|ciel 1 -12.5 0|efface 1 -14 120|reconstruit 1 -15 120|colosse 1 -12 200|arme_cosmique 1 -12.5 150|ultime_silence 1 -17 0|ultime_impact 1 -8 0
transfo_1 1 -12 0|transfo_2 1 -11.5 0|transfo_3 1 -11.5 0|transfo_4 1 -11.5 0|transfo_5 1 -11.5 0|transfo_6 1 -10.5 0|aura_2 1 -26 30 b|aura_3 1 -26 30 b|aura_4 1 -26 30 b|aura_5 1 -25 30 b|aura_6 1 -25 30 b
pas_pierre 5 -24 30|pas_boue 5 -24 30|pas_neige 5 -24.5 30|pas_eau 4 -23.5 30|saut 2 -20 35|atterrit 3 -18.5 45|atterrit_lourd 2 -13.5 100|vol_boucle 1 -21 0 b|supersonique 1 -12.5 250|effort 5 -20 35|cri_guerre 3 -14 120|douleur 3 -18 40|souffle_heros 1 -29 12 b
draugr_idle 4 -22 28|draugr_attaque 3 -16.5 50|draugr_mort 3 -18 50|spectre_murmure 4 -23 25|spectre_attaque 2 -16 50|spectre_mort 2 -18 50|jotunn_pas 3 -15 140|jotunn_cri 3 -13 220|jotunn_mort 2 -13 200|varg_grogne 3 -20 40|varg_attaque 3 -16.5 50|varg_mort 2 -18 50|varg_hurle 2 -19 300|rampant_clic 4 -26 25|rampant_cri 2 -16 55|rampant_mort 2 -18 50|heimdall_cri 3 -13 160|heimdall_cor 1 -12.5 300|mere_cri 3 -13 160|mere_corde 3 -20 60|hrungnir_cri 3 -12 300|hrungnir_pas 2 -12.5 250|serpent_cri 3 -12 400|serpent_eau 2 -14 250|nidhogg_cri 3 -12 300|nidhogg_souffle 2 -13.5 160|regard_respire 1 -27 0 b|regard_present 3 -31 0|regard_cri 3 -11.5 0|regard_oeil 3 -18 0
amb_pluie 1 -26 0 b|amb_vent 1 -27 0 b|amb_foret 1 -27 0 b|amb_blizzard 1 -23 0 b|amb_ocean 1 -24 0 b|amb_racines 1 -28 0 b|amb_vide 1 -26 0 b|amb_sanctuaire 1 -27 0 b|amb_grondement 1 -26 0 b
ui_valide 1 -23 0|ui_retour 1 -24 0|ui_ouvre 1 -23 0|ui_ferme 1 -24 0|ui_glisse 1 -29 0|ui_choix 1 -22 0|ui_niveau 1 -17 0|ui_quete 1 -20 0|ui_mort 1 -14 0|ui_secret 1 -20 0|ui_sauve 1 -25 0
mus_titre 1 -19 0 b|mus_asgard 1 -25 0 b|mus_foret 1 -26 0 b|mus_montagnes 1 -25 0 b|mus_helheim 1 -25 0 b|mus_racines 1 -30 0 b|mus_vide 1 -27 0 b|mus_sanctuaire 1 -25 0 b|mus_combat 1 -20 0 b|mus_boss_1 1 -19 0 b|mus_boss_2 1 -18.5 0 b|mus_final 1 -18 0 b|mus_fin 1 -20 0|mus_mort 1 -19 0"""
CIBLES = {}
for e in C_.replace("\n", "|").split("|"): p = e.split(); CIBLES[p[0]] = (int(p[1]), float(p[2]), int(p[3]), len(p) > 4)
IMPACTS = "marteau_attrape marteau_coup marteau_pierre poing parade parade_parfaite execution os_brise chair saisir eclair tonnerre_proche arc impact_sol onde explosion gravats bois_casse pierre_casse pas_pierre pas_boue pas_neige pas_eau saut atterrit atterrit_lourd jotunn_pas hrungnir_pas lance bouclier ultime_impact effort douleur ui_valide ui_retour ui_ouvre ui_ferme ui_glisse ui_choix".split()
def raccord(x):
    """Rapport entre le saut au raccord et la pente habituelle (99,9e centile) ; et écart de niveau en dB autour du raccord."""
    d = np.abs(np.diff(x, axis=1)); s = np.abs(x[:, 0] - x[:, -1]).max(); k = N(.25); a, b = x[:, -k:].std(), x[:, :k].std(); return s / (np.quantile(d, .999) + 1e-9), 20 * np.log10((b + 1e-6) / (a + 1e-6))
def clic(x):
    """Dépassement (dB) du raccord sur son voisinage au-dessus de 3 kHz ; 0 si le résidu reste sous -60 dBFS."""
    w = 0.; L = x.shape[1]
    for c in x:
        h = np.abs(F(np.concatenate([c, c]), 3000)); a = h[L - 150:L + 150].max(); b = max(np.quantile(h[max(0, L - 9000):L - 300], .999), np.quantile(h[L + 300:L + 9000], .999)); w = max(w, 20 * np.log10(a / (b + 1e-9))) if a > .001 else w
    return w
if __name__ == "__main__":
    fautes = []; J = {}; tot = 0; det = {}
    for nom, (n, cib, por, bcl) in CIBLES.items():
        L = [f"{AUDIO}/{nom}.ogg"] if n == 1 else [f"{AUDIO}/{nom}_{i+1}.ogg" for i in range(n)]; so_ = []
        for p in L:
            if not os.path.exists(p): fautes.append(f"MANQUE {os.path.basename(p)}"); continue
            x = decode(p); tot += os.path.getsize(p); b = os.path.basename(p)[:-4]; pic = np.abs(x).max(); s = sonie(x); so_.append(s); m = np.abs(x).max(0); att = np.argmax(m > pic * .1) / SR; dt = x.shape[1] / SR; ms = x.shape[0]
            if pic > 10 ** (-1 / 20): fautes.append(f"CRÊTE {b} {20*np.log10(pic):.2f}")
            if nom in IMPACTS and att > .010: fautes.append(f"ATTAQUE {b} {att*1000:.0f} ms")
            if (nom.startswith(("amb_", "mus_"))) != (ms == 2): fautes.append(f"VOIES {b} {ms}")
            r = (0, 0)
            if bcl: r = raccord(x); k = clic(x); k > 6 and fautes.append(f"CLIC {b} +{k:.1f} dB au raccord"); (r[0] > 1.6 or (abs(r[1]) > 6 and nom[:4] != "mus_")) and fautes.append(f"RACCORD {b} saut {r[0]:.2f} niveau {r[1]:.1f} dB")
            if abs(x.mean()) > .003: fautes.append(f"CONTINU {b}")
            det[b] = [round(dt, 2), round(20 * np.log10(pic), 2), round(s, 1), round(att * 1000, 1), round(r[0], 2), round(r[1], 1)]
        if so_: J[nom] = {"n": n, "db": round(min(0., cib - float(np.mean(so_))), 1), "boucle": bcl, "portee": por}
    json.dump(J, open(RACINE + "/data/sons.json", "w"), indent=0, ensure_ascii=False)
    TX = json.load(open(RACINE + "/data/textes.json")); dv = {}; vt = 0
    for i in TX:
        p = f"{AUDIO}/voix/{i}.ogg"
        if not os.path.exists(p): fautes.append("MANQUE voix " + i); continue
        x = decode(p); vt += os.path.getsize(p); dv[i] = round(x.shape[1] / SR, 2); np.abs(x).max() > .8913 and fautes.append(f"CRÊTE voix {i}")
    json.dump(dv, open(RACINE + "/data/voix.json", "w"), indent=0)
    json.dump(det, open(os.environ.get("THOR_MESURES", "/tmp/thor_mesures.json"), "w"))
    if "--rapport" in sys.argv: [print(k, *v) for k, v in det.items()]
    print(len(det), "sons,", len(dv), "voix,", round(tot / 1e6, 1), "+", round(vt / 1e6, 1), "Mo ;", len(fautes), "fautes"); print("\n".join(fautes))
