"""Télécharge les matières et modèles CC0 de Poly Haven utilisés par le jeu.
Usage : python fetch_polyhaven.py DOSSIER"""
import json, os, sys, urllib.request, concurrent.futures as cf
OUT = sys.argv[1]
UA = {"User-Agent": "game-asset-build/1.0"}
# Ordre = numéro de couche dans le tableau de textures (kit/surface.gd). Ne pas réordonner.
LAYERS = ["medieval_wood", "weathered_planks", "worn_plaster_wall", "grey_plaster_02", "clay_roof_tiles_02", "roof_slates_02",
 "medieval_blocks_02", "old_stone_wall", "cobblestone_floor_08", "mossy_rock", "pine_bark", "bark_willow", "old_wood_floor",
 "decrepit_wallpaper", "rough_linen", "dirty_carpet", "rusty_metal_02", "brown_leather", "red_brick", "large_grey_tiles",
 "forrest_ground_01", "forest_leaves_03", "leaves_forest_ground", "brown_mud_leaves_01", "stony_dirt_path", "rocky_trail",
 "farm_soil", "thatch_roof_angled", "moss_wood", "burned_ground_01", "dark_paneled_wood", "worn_mossy_plasterwall"]
MODELS = """fir_tree_01 pine_tree_01 fir_sapling_medium dead_tree_trunk dead_tree_trunk_02 tree_stump_01 tree_stump_02 fern_02 grass_medium_01
grass_medium_02 grass_bermuda_01 shrub_02 shrub_04 nettle_plant moss_01 root_cluster_01 root_cluster_02 boulder_01 rock_07 rock_09 rock_moss_set_01 rock_moss_set_02
dry_branches_medium_01 bark_debris_01 periwinkle_plant tree_small_02 island_tree_02 stone_01
Sofa_01 ArmChair_01 GothicBed_01 GothicCabinet_01 GothicCommode_01 gothic_coffee_table old_bed_frame Rockingchair_01 vintage_grandfather_clock_01
mantel_clock_01 ornate_mirror_01 fancy_picture_frame_01 fancy_picture_frame_02 hanging_picture_frame_01 Chandelier_01 lantern_chandelier_01
wooden_bookshelf_worn decorative_book_set_01 book_encyclopedia_set_01 WoodenTable_01 WoodenTable_02 WoodenChair_01 dining_chair_02 wooden_stool_01
painted_wooden_cabinet painted_wooden_bench ClassicNightstand_01 vintage_oil_lamp brass_candleholders wooden_candlestick barrel_stove vintage_suitcase treasure_chest
wine_barrel_01 wine_bottles_01 wooden_barrels_01 wooden_crate_01 wooden_crate_02 wooden_bucket_01 wicker_basket_01 brass_pot_01 jug_01 wooden_bowl_01
horse_statue_01 marble_bust_01 gothic_statue large_iron_gate large_castle_door stone_fire_pit Lantern_01 wooden_lantern_01 street_rat
vintage_day_bed vintage_cabinet_01 medical_box metal_stool_01 vintage_crutches_01 old_gas_mask spinning_wheel_01 wooden_axe_03 rusted_spade_01 machete picke_dirty_01 wooden_ladder
bolt_action_rifle_7_62 bull_head lion_head dining_table side_table_01 tea_set_01 ceramic_vase_02 potted_plant_02 modular_wooden_pier ship_pinnace cannon_01""".split()
def get(url, path):
    if os.path.exists(path) and os.path.getsize(path) > 0: return
    os.makedirs(os.path.dirname(path), exist_ok=True)
    for k in range(4):
        try:
            d = urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60).read()
            open(path + ".part", "wb").write(d); os.replace(path + ".part", path); return
        except Exception as e: err = e
    print("ÉCHEC", url, err)
def files(a): return json.loads(urllib.request.urlopen(urllib.request.Request("https://api.polyhaven.com/files/" + a, headers=UA), timeout=60).read())
def tex(a):
    f = files(a)
    for k, n in (("Diffuse", "diff"), ("nor_gl", "nor"), ("Rough", "rough"), ("AO", "ao")):
        if k in f: get(f[k]["1k"]["jpg"]["url"], f"{OUT}/tex/{a}/{n}.jpg")
        elif k != "AO": print("absent", a, k, list(f))
def model(a):
    try: f = files(a)["gltf"]["1k"]["gltf"]
    except Exception as e: print("modèle absent", a, e); return
    get(f["url"], f"{OUT}/models/{a}/{a}.gltf")
    for rel, i in f["include"].items(): get(i["url"], f"{OUT}/models/{a}/{rel}")
if __name__ == "__main__":
    with cf.ThreadPoolExecutor(12) as ex:
        js = [ex.submit(tex, a) for a in LAYERS] + [ex.submit(model, a) for a in MODELS]
        for j in js:
            if j.exception(): print(j.exception())
