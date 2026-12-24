#!/usr/bin/env python3
"""Télécharge les enregistrements libres dont « Avant l'œuf » tire ses sons, en vérifiant la licence de chacun.
Usage : python3 outils/sources_sons.py DOSSIER_CACHE [motif]
Seules les licences CC0, domaine public et CC BY passent. Le fichier licences.json du cache garde auteur, licence et adresse.
Les banques d'instruments (VSCO 2 CE et VCSL, CC0, github.com/sgossner) se clonent à part dans le même cache."""
import sys, os, re, json, time, subprocess, urllib.request, urllib.parse
from concurrent.futures import ThreadPoolExecutor
AGENT = {'User-Agent': 'audio-fetch/1.0 (generic client)'}
RL, SSE, GT, DC = 'Red_Library_', 'SSE_Library_', 'GOLD_TAPE_', 'Designers-Choice-Collection-'
# clé : (dépôt archive.org, début ou morceau du nom de fichier[, début en s, durée en s])
ARCHIVE = {
    # poules, coqs, poussins
    'p_agitees': (RL+'Animals_Birds', 'R01-09'), 'p_voix': (RL+'Animals_Birds', 'R01-55'), 'p_cris': (RL+'Animals_Birds', 'R01-57'), 'p_pres': (RL+'Animals_Birds', 'R01-58'),
    'p_poulailler': (RL+'Animals_Birds', 'R01-60'), 'p_poussins': (RL+'Animals_Birds', 'R01-72'), 'p_glousse': (RL+'Animals_Birds', 'R05-05'), 'p_cour': (RL+'Animals_Birds', 'R24-06'),
    'p_bassecour': (GT+'16_17_18_Ambience', 'G17-03'), 'coq_1': (RL+'Animals_Birds', 'R01-73'), 'coq_2': (GT+'12_Animals', 'G12-24'), 'coq_3': ('aporee_66561_76966', '.mp3'), 'coq_4': ('aporee_22531_26140', '.mp3'),
    'p_mkh': ('aporee_52839_60371', '.mp3'), 'p_abbaye': ('aporee_63385_72922', '.mp3'), 'p_brahma': ('aporee_58997_67704', '.mp3'), 'p_peur': ('aporee_29624_34088', '.mp3'), 'p_garage': ('aporee_64058_73872', '.mp3'),
    'p_mange': ('aporee_28793_33167', '.mp3'), 'p_deux': ('aporee_16284_18878', '.mp3'), 'p_verger': ('aporee_69010_80078', '.mp3', 0, 600), 'p_enclos': ('aporee_66292_76650', '.mp3', 0, 900), 'p_musee': ('aporee_68985_80050', '.mp3'),
    'p_esserres': ('aporee_30055_34566', '.mp3'), 'cour_sauveterre': ('aporee_61465_70697', '.mp3'), 'cour_ploezal': ('aporee_60110_69044', '.mp3'),
    # renard, chien, vache, cloches
    'renard_pluie': ('aporee_19236_22327', '.mp3'), 'renard_chasse': ('aporee_47460_53932', '.mp3'), 'chien_loin': (SSE+'ANIMALS', 'Distant dogs barking'), 'chien_gemit': (SSE+'ANIMALS', 'Dog whines; whimpers'), 'chien_grogne': (SSE+'ANIMALS', 'Dog barks; growls; whines'), 'chiens_battent': (GT+'12_Animals', 'G12-07'),
    'vache_1': (GT+'12_Animals', 'G12-16'), 'vache_2': ('aporee_32209_37006', '.mp3'), 'vache_3': ('aporee_32865_37766', '.mp3'), 'cloche_1': ('aporee_60274_69227', '.mp3'), 'cloche_2': ('aporee_69472_80881', '.mp3'),
    # ailes
    'aile_1': (GT+'12_Animals', 'G12-31'), 'aile_2': (RL+'Animals_Birds', 'R21-40b'), 'aile_3': (GT+'21_Birds', 'G21-05'), 'aile_4': (SSE+'BELLS', 'Bird wings flapping quickly'), 'aile_5': (SSE+'BIRDS', 'Goose wing flaps'), 'aile_6': (DC+'Wings', 'Pigeon, Flap Away'),
    # terre, paille, pas, bois
    'paille': (RL+'Foley_Props_2', 'R18-06'), 'terre_bouge': (RL+'Foley_Props_2', 'R19-20'), 'terre_lutte': (RL+'Foley_Props_1', 'R09-55'), 'terre_pelle': (SSE+'DIRT_SAND', 'Digging with shovel'), 'terre_tombe': (SSE+'DIRT_SAND', 'Falling rock'),
    'pas_terre': (RL+'Footsteps_4', 'R19-19'), 'pas_chemin': (RL+'Footsteps_4', 'R19-18'), 'pas_inegal': (RL+'Footsteps_3', 'R11-22'), 'pas_dehors': (RL+'Footsteps_2', 'R10-39'), 'pas_feuilles': (RL+'Footsteps_2', 'R10-44'), 'pas_herbe': (RL+'Footsteps_2', 'R10-48'),
    'bois_batons': (RL+'Foley_Props_2', 'R22-29'), 'bois_leger': (RL+'Foley_Props_2', 'R22-34'), 'bois_craque': (GT+'27_Creaks', 'G27-05'), 'bois_calme': (GT+'27_Creaks', 'G27-12'), 'bois_eclats': (RL+'Creaks', 'R27-16'), 'bois_brindille': (DC+'Wood', 'Twig, Small Medium'), 'bois_branche': (DC+'Wood', 'Branch, Snaps'), 'bois_table': (RL+'Foley_Props_2', 'R19-09'), 'bois_bloc': (DC+'Musical', 'Wood Block, Hits'), 'plancher': (RL+'Creaks', 'R29-31'),
    # ferme
    'porte_1': (RL+'Creaks', 'R09-15'), 'porte_2': (RL+'Creaks', 'R09-33'), 'porte_3': (RL+'Creaks', 'R09-19'), 'porte_4': (GT+'31_Doors', 'G31-24'), 'porte_5': (SSE+'DOORS', 'opens slowly with extreme'), 'porte_6': (DC+'Doors', 'Shed, Open'), 'verrou_1': (RL+'Machines_2', 'R18-26'), 'verrou_2': (SSE+'DOORS', 'Short door latch'), 'verrou_3': (SSE+'DOORS', 'Sliding wooden door'), 'verrou_4': (RL+'Doors', 'R09-41'),
    'seau_1': (DC+'Metal', 'Bucket, Pick Up'), 'seau_2': (DC+'Metal', 'Big Metal Pail'), 'seau_3': (DC+'Metal', 'CU_Bucket, Drop_'), 'seau_4': (RL+'Footsteps_4', 'R11-47'), 'lanterne_1': (DC+'Equipment', 'Outdoor Lantern'), 'lanterne_2': (DC+'Metal', 'METLMisc-Blue'), 'grain_1': (DC+'Musical', 'Egg Shakers, Shaking'), 'grain_2': (DC+'Rocks', 'Small Stones, Kicked'), 'grain_3': (GT+'57_Space_Flight_Chatter', 'G57-03'),
    'fusil_1': (SSE+'GUNS', 'GUNShotg_Shotgun'), 'fusil_2': (SSE+'GUNS', 'Classic western shotgun'), 'fusil_3': (RL+'Guns_Misc', 'R11-57'), 'fusil_4': (GT+'35_Gun_Shots', 'G35-03'),
    'siffle_1': (DC+'Whistles', 'Short, Silly Tune'), 'siffle_2': (SSE+'WHISTLES', 'Wolf whistles'), 'homme_cri_1': (RL+'Voices_Men_1', 'R21-09'), 'homme_cri_2': (RL+'Voices_Men_1', 'R21-11'), 'homme_cri_3': (RL+'Voices_Men_1', 'R15-49'), 'homme_halete': (DC+'Human', 'Gasps, Short'), 'homme_souffle': (RL+'Voices_Men_1', 'R15-30'), 'homme_grogne': (RL+'Voices_Men_1', 'R15-31'), 'homme_toux': (RL+'Voices_Men_1', 'R15-24'),
    'homme_lit': ('les_contes_de_la_becasse_0809_librivox', '_64kb.mp3', 30, 240),
    # chair, os, gueules
    'os_celeri': (DC+'Gore', 'Celery'), 'os_chair': (DC+'Gore', 'Flesh Crunching'), 'os_cou': (DC+'Gore', 'Neck, Snap'), 'os_crac': (DC+'Gore', 'Snap, Crackle'), 'sang': (DC+'Gore', 'Bottle Spilling'), 'sang_suce': (DC+'Gore', 'Vampire'), 'os_batons': (RL+'Foley_Props_4', 'R27-09'), 'os_crepite': (RL+'Foley_Props_4', 'R04-38'), 'avale': (DC+'Human', 'Swallow, Liquid'), 'mache': (RL+'Voices_Mixed', 'R15-28'), 'dechire': (DC+'Cloth', 'CLOTHRip-CU_Single'), 'velcro': (DC+'Cloth', 'Mitt, Velcro, Slow'), 'boue': (RL+'Footsteps_4', 'R25-21'),
    'lion_mange': (SSE+'ANIMALS', 'Lion eating'), 'lion_bref': (SSE+'ANIMALS', 'Short lion roars'), 'tigre': (GT+'12_Animals', 'G12-45'), 'fauves': (GT+'12_Animals', 'G12-29'), 'alligator': (GT+'12_Animals', 'G12-01'), 'elephant': (RL+'Animals_Misc', 'R01-33'), 'demon': (DC+'Creatures', 'Roars, Demonic'), 'ours': (RL+'Animals_Misc', 'R19-13'), 'ventre': (DC+'Human', 'Stomach Growling 04'),
    # éléments
    'goutte': (DC+'Water', 'On Metal Bucket'), 'bulles': (RL+'Water_2', 'R25-04'), 'vent_epi': ('aporee_14377_16731', '.mp3'), 'vent_ble': ('aporee_14327_16677', '.mp3'), 'vent_mais': ('aporee_70231_81834', '.mp3'),
    'nuit_1': ('aporee_61465_70804', '.mp3'), 'nuit_2': ('aporee_50823_57982', '.mp3'), 'nuit_3': ('aporee_70552_82256', '.mp3'), 'hulotte_1': ('aporee_52802_60322', '.mp3'), 'hulotte_2': ('aporee_35874_55825', '.mp3'),
    'aube_1': ('aporee_60883_69985', '.mp3'), 'aube_2': ('aporee_59753_68597', '.mp3'), 'aube_3': ('aporee_26064_30147', '.mp3'), 'hirondelles': (RL+'Animals_Birds', 'R30-36'), 'jour_dc': (DC+'Ambiences', 'Hot Summer Day'), 'mouches': (RL+'Animals_Misc', 'R27-36'),
    # ---- deuxième lot : le fermier, le vol, la ville, l'armée, la Terre, l'espace
    'ampoule': (GT+'26_Crashes', 'G26-03'), 'globe_verre': (GT+'26_Crashes', 'G26-11-'), 'vitre_1': (RL+'Crashes', 'R28-11'), 'vitre_2': (RL+'Crashes', 'R28-12'), 'vitre_3': (RL+'Crashes', 'R28-13'), 'vitre_4': (RL+'Crashes', 'R28-09'), 'vitre_5': (GT+'26_Crashes', 'G26-07'), 'verre_petit': (SSE+'GLASS', 'Small & medium'), 'verre_grand': (SSE+'GLASS', 'Large pane'),
    'homme_peur': (RL+'Voices_Men_1', 'R15-33'), 'homme_respire': (RL+'Voices_Men_1', 'R15-52'), 'hommes_crient': (RL+'Voices_Men_2', 'R24-03'), 'arme_charge': (SSE+'GUNS', 'Loading shotgun; indoors'), 'arme_vide': (SSE+'GUNS', 'Cock and fire empty'), 'corps_terre': (GT+'24_Body_Falls', 'G24-02'), 'corps_bois': (GT+'24_Body_Falls', 'G24-06'), 'corps_sac': (RL+'Impacts', 'R28-56'), 'ricochet_1': (SSE+'BULLETS', 'Rifle ricochets'), 'plateau_tole': (GT+'26_Crashes', 'G26-11a'),
    'oies_1': ('aporee_65005_75088', '.mp3', 0, 240), 'oies_3': ('aporee_71818_83878', '.mp3', 0, 240), 'drapeau': (DC+'Cloth', 'Flag, Large'), 'toile_claque': (DC+'Cloth', 'Swish, Impact'), 'air_coups_1': (RL+'Air_Industry', 'R28-07'), 'vent_haut': (GT+'55_56_Weather-Wind', 'G56-23'), 'vent_rafale': (GT+'55_56_Weather-Wind', 'G56-14'), 'vent_ouragan': (GT+'55_56_Weather-Wind', 'G56-18'), 'vent_gronde': (SSE+'WIND', 'Whistling wind; good rumble'),
    'foule_panique_1': (SSE+'CROWDS', 'Large group of adults and children panicking'), 'foule_panique_2': (SSE+'CROWDS', 'Medium distance panic'), 'foule_panique_3': (GT+'28_29_30_Crowds', 'G30-78'), 'foule_femmes': (GT+'28_29_30_Crowds', 'G29-60'), 'foule_horreur': (SSE+'CROWDS', 'Horrified crowd reaction'), 'foule_reagit': (RL+'Crowds_Outdoor', 'R28-29'),
    'cri_h_1': (SSE+'VOICES', 'VOXScrm_Male scream'), 'cri_h_3': (DC+'Voices', 'Scream, Man 02'), 'cri_f_1': (RL+'Voices_Women', 'R21-30'), 'cri_f_2': (SSE+'VOICES', 'Woman screams_'),
    'klaxon_1': (RL+'Bells_Horns_Whistles', 'R12-41'), 'klaxon_2': (RL+'Bells_Horns_Whistles', 'R12-42'), 'klaxon_3': (RL+'Bells_Horns_Whistles', 'R12-43'), 'klaxon_4': (RL+'Bells_Horns_Whistles', 'R12-50'), 'klaxons_foule': (SSE+'VEHICLES', 'Many car horns'),
    'tole_1': (SSE+'VEHICLES', 'Heavy automobile crash'), 'tole_2': (SSE+'VEHICLES', 'Heavy short car crash'), 'tole_5': (RL+'Crashes', 'R29-28'), 'tole_6': (RL+'Crashes', 'R25-09'), 'tole_crie': (RL+'Metal', 'R16-42'), 'tole_grince': (RL+'Metal', 'R16-30'), 'tuyaux': (GT+'26_Crashes', 'G26-10'),
    'immeuble_1': (GT+'26_Crashes', 'G26-13'), 'briques': (GT+'26_Crashes', 'G26-04'), 'beton': (GT+'26_Crashes', 'G26-06'), 'pierre_lourde': (SSE+'ROCKS', 'Heavy stone'), 'eboulis_1': (GT+'43_Seismic_Effects', 'G43-02'), 'eboulis_5': (SSE+'NATURAL_DISASTER', 'NATDAval_Landslide_'), 'eboulis_leger': (GT+'43_Seismic_Effects', 'G43-03'), 'bois_long': (RL+'Creaks', 'R27-16'), 'arbre_tombe': (GT+'26_Crashes', 'G26-24'),
    'grosse_cloche_1': ('aporee_72919_85133', '.mp3', 0, 120), 'glas': ('aporee_68551_79422', '.mp3', 0, 120), 'train_1': (SSE+'TRAINS', 'French steam train'), 'train_3': (GT+'47_48_49_Trains', 'G48-09'), 'avale_os': (RL+'Sci-Fi', 'R15-53'),
    'tir_1': (SSE+'GUNS', 'Rifle shots with good reverb'), 'tir_2': (SSE+'GUNS', 'Exterior pistol shots with long'), 'tir_3': (SSE+'GUNS', 'Mountain rifle'), 'mitraille_1': (SSE+'GUNS', 'Machine gun bursts with echo'), 'mitraille_3': (RL+'Guns_Machine', 'R12-10'), 'canon_1': (GT+'33_Explosions_and_War', 'G33-05'), 'canon_2': (RL+'Guns_Artillery', 'R12-36'), 'canon_3': (SSE+'GUNS', 'Big cannon with reverb'), 'canon_4': (SSE+'GUNS', '6 inch navel'), 'obus_1': (RL+'Guns_Artillery', 'R18-04'), 'obus_3': (GT+'33_Explosions_and_War', 'G33-11'),
    'explose_1': (RL+'Explosions', 'R09-52'), 'explose_2': (RL+'Explosions', 'R09-53'), 'explose_4': (RL+'Explosions', 'R28-38'), 'explose_5': (RL+'Explosions', 'R29-33'), 'explose_6': (RL+'Explosions', 'R30-01'), 'explose_7': (GT+'33_Explosions_and_War', 'G33-20'), 'explose_8': (GT+'33_Explosions_and_War', 'G33-24'), 'explose_9': (RL+'Explosions', 'R30-06'), 'seisme_1': (RL+'Explosions', 'R29-03'), 'volcan_1': (SSE+'NATURAL_DISASTER', 'debris and lava; 3'), 'volcan_4': (GT+'43_Seismic_Effects', 'G43-10'), 'lave_1': (SSE+'GEOTHERMAL', 'Volcano and lava flow'), 'lave_2': (SSE+'GEOTHERMAL', 'Scifi lava bubbling'),
    'avion_1': (GT+'04_Aircraft-WWII_Fighters', 'G04-21'), 'avion_2': (DC+'Aircraft', 'Corsair By'), 'avion_3': (GT+'08_09_10_11_Aircraft-Jets', 'G09-16'), 'avion_plonge': (GT+'04_Aircraft-WWII_Fighters', 'G04-17'), 'helico_1': (GT+'36_Helicopters', 'G36-22'), 'char_1': (GT+'15_Tanks_Bulldozers', 'G15-22'), 'char_2': (GT+'15_Tanks_Bulldozers', 'G15-24'), 'char_3': (GT+'15_Tanks_Bulldozers', 'G15-26'), 'sirene_1': (SSE+'ALARMS', 'Hand Cranked siren'), 'sirene_3': (GT+'44_Sirens', 'G44-02'),
    'fusee_1': (GT+'43_Seismic_Effects', 'G43-15'), 'fusee_3': (GT+'43_Seismic_Effects', 'G43-13'), 'glace_1': (DC+'Ice', 'Breaking'), 'glace_2': (DC+'Ice', 'Crackle, Creak'), 'glace_3': (SSE+'NATURAL_DISASTER', 'Ice avalanche'), 'feu_1': (RL+'Fire', 'R09-70'), 'feu_3': (SSE+'FIRE', 'Fire burning with rumble'), 'feu_4': (RL+'Fire', 'R09-58'), 'lance_flammes': (SSE+'FIRE', 'Flame thrower'), 'navire_craque': (RL+'Creaks', 'R28-03'), 'porte_geante': (RL+'Creaks', 'R29-47'),
    'rue_1': (RL+'Ambience_3', 'R25-11'), 'tram_1': (GT+'16_17_18_Ambience', 'G18-09'), 'tram_2': (SSE+'TRAINS', 'Streetcar with bell'), 'pas_ville': (GT+'16_17_18_Ambience', 'G17-31'), 'voix_francaises': (GT+'28_29_30_Crowds', 'G30-64'), 'village_1': ('aporee_37701_43157', '.mp3', 0, 400), 'village_2': ('aporee_40429_46169', '.mp3', 0, 300), 'enfants_loin': (RL+'Crowds_Children', 'R08-12'), 'vieille_auto': (RL+'Cars_2', 'R03-50'),
    'radio_espace': (GT+'57_Space_Flight_Chatter', 'G57-10'), 'radio_morse': (GT+'32_Electricity', 'G32-21'), 'cabine': (RL+'Aircraft_Misc', 'R02-44'), 'aurores': ('auroral_chorus_2_cd', '10Track10'), 'sifflements': ('auroral_chorus_2_cd', '11Track11'), 'aurores_graves': ('auroral_chorus_2_cd', '19Track19'), 'trou_noir': ('data-sonification-black-hole-at-the-center-of-the-perseus-galaxy-cluster-x-ray.mp-3', '.mp3'), 'tonnerre_3': (DC+'Weather', 'Thunder, Rumble, Muffled, LFE'),}
# clé : (observation iNaturalist, numéro du son) ; licence relue dans la fiche
INAT = {'r_%d' % s: (o, s) for o, s in [(189459584, 839122), (112606758, 402730), (45312133, 85380), (339889325, 1776014), (341566849, 1793749), (341566849, 1793750), (334279619, 1738179), (341566866, 1793764), (333642193, 1733580), (334747597, 1741271), (215171779, 1034455), (332507156, 1726931), (338106281, 1763347), (335231744, 1744812), (308188334, 1612132), (122405757, 475987), (263952120, 1323421), (168413716, 745105)]}
INAT.update({'g_%d' % s: (o, s) for o, s in [(223060797, 1096231), (223060797, 1096232), (223060797, 1096233), (261891862, 1308345), (359281605, 1933672), (250990750, 1247263), (233226946, 1150052), (362840462, 1961029), (362840425, 1961026), (332292005, 1725679), (21431316, 32734), (91768683, 293948), (91768706, 293949), (289662230, 1524177), (277278049, 1433834), (336201886, 1750637), (150471688, 610266), (13984545, 23797), (313027226, 1632233), (286762437, 1504698), (250437237, 1244314), (269768968, 1370203), (223784510, 1100760)]})
# oies sauvages en vol
INAT.update({'o_%d' % s: (o, s) for o, s in [(193804557, 859329), (349447221, 1856170)]})

def lit(u, n=3):
    for k in range(n):
        try: return urllib.request.urlopen(urllib.request.Request(u, headers=AGENT), timeout=120).read()
        except Exception as e:
            if k == n-1: raise
            time.sleep(4*(k+1))
_fiches = {}
def fiche(i):
    if i not in _fiches: _fiches[i] = json.loads(lit('https://archive.org/metadata/'+i))
    return _fiches[i]
def libre(l): return bool(re.search(r'publicdomain|/licenses/by/|^cc0$|^cc-by$', l or ''))
def convertit(brut, sortie, debut=None, duree=None):
    c = ['ffmpeg', '-y', '-loglevel', 'error'] + (['-ss', str(debut), '-t', str(duree)] if duree else []) + ['-i', brut, '-ar', '44100', '-c:a', 'pcm_s16le', sortie]
    subprocess.run(c, check=True)

def prend(k):
    sortie = os.path.join(CACHE, k+'.wav')
    try:
        if k in ARCHIVE:
            i, motif, *coupe = ARCHIVE[k]; f = fiche(i); m = f['metadata']; lic = m.get('licenseurl', '')
            noms = [a['name'] for a in f['files'] if a['name'].lower().endswith(('.wav', '.mp3', '.flac')) and motif in a['name']]
            if not noms: return k, None, 'introuvable : '+motif
            nom = sorted(noms)[0]; url = f'https://archive.org/download/{i}/'+urllib.parse.quote(nom)
            de = m.get('creator') or ('Bibliothèque USC Cinema / Sunset Editorial, versée par Craig Smith' if i.startswith((RL, SSE, GT)) else 'inconnu')
            info = dict(titre=(m.get('title', '')+' : '+os.path.basename(nom))[:200], auteur=de, licence=lic, page='https://archive.org/details/'+i)
        else:
            o, s = INAT[k]; r = json.loads(lit(f'https://api.inaturalist.org/v1/observations/{o}'))['results'][0]; coupe = []
            x = [a for a in r['sounds'] if a['id'] == s][0]; lic = x['license_code']; url = x['file_url']; nom = url.split('?')[0]
            u = r['user']; info = dict(titre=f"{r['taxon']['name']} (observation {o}, son {s})", auteur=u.get('name') or u['login'], licence=lic, page=f'https://www.inaturalist.org/observations/{o}')
        if not libre(lic): return k, None, 'licence refusée : '+str(lic)
        if not os.path.exists(sortie):
            b = os.path.join(CACHE, k+'.brut'+os.path.splitext(nom)[1]); open(b, 'wb').write(lit(url)); convertit(b, sortie, *coupe); os.remove(b)
        return k, info, 'ok'
    except Exception as e: return k, None, f'erreur : {e}'

if __name__ == '__main__':
    CACHE = os.path.abspath(sys.argv[1]); os.makedirs(CACHE, exist_ok=True); motif = sys.argv[2] if len(sys.argv) > 2 else ''
    J = os.path.join(CACHE, 'licences.json'); L = json.load(open(J)) if os.path.exists(J) else {}
    for i in {ARCHIVE[k][0] for k in ARCHIVE if motif in k}:
        try: fiche(i)
        except Exception as e: print(i, e)
    with ThreadPoolExecutor(4) as p:
        for k, info, etat in p.map(prend, [k for k in [*ARCHIVE, *INAT] if motif in k]):
            if info: L[k] = info
            if etat != 'ok': print(k, etat)
    json.dump(L, open(J, 'w'), ensure_ascii=False, indent=1, sort_keys=True); print(len(L), 'sources libres')
