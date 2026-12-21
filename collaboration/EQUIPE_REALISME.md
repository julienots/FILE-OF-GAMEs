# Tournant réaliste : contrat commun des chantiers

Lire aussi : `CAHIER_REALISME.md`, `../AGENTS.md`, `../models.gd` (ancien rendu, à remplacer).

## Environnement
- Godot : `/tmp/claude-0/s/406207233336/scratchpad/godot/Godot_v4.5.1-stable_linux.x86_64`
- Blender en module Python : `/tmp/claude-0/s/406207233336/scratchpad/bl/bin/python` (bpy 5.1.2, numpy, scipy, pillow)
- MPFB (humains MakeHuman) : sources `/tmp/claude-0/s/406207233336/scratchpad/mh/mpfb2`, exemple qui marche `/tmp/claude-0/s/406207233336/scratchpad/mhtest/t.py` (extension `bl_ext.user_default.mpfb`). Paquets CC0 : `/tmp/claude-0/s/406207233336/scratchpad/mh/packs/*.zip` (certains finissent de se télécharger : vérifier l'intégrité du zip avant usage).
- Captures de mouvement CMU : `/tmp/claude-0/s/406207233336/scratchpad/mocap/cmu` (dépôt partiel : `git show HEAD:data/016/16_15.bvh > fichier`, index dans `cmu-mocap-index-text.txt`).
- Matières et modèles Poly Haven CC0 : `/tmp/claude-0/s/406207233336/scratchpad/ph/tex/NOM/{diff,nor,rough,ao}.jpg`, `/tmp/claude-0/s/406207233336/scratchpad/ph/models/NOM/NOM.gltf`.
- Rendu réel : `xvfb-run -a -s "-screen 0 1280x720x24" GODOT --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 -s script.gd`
- Machine partagée (4 cœurs, 15 Go, pas de GPU) : `nice -n 10`, deux fils au plus par tâche, une seule tâche lourde à la fois. Fichiers temporaires dans un sous-dossier à ton nom de `/tmp/claude-0/s/406207233336/scratchpad`. Ne pas toucher aux fichiers des autres, ne tuer que ses propres processus.

## Règles
- Travailler dans sa copie de travail git, commits descriptifs, **sans pousser** : l'intégration est faite par le chef de chantier.
- Commits terminés par `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>` et `Claude-Session: https://claude.ai/code/session_01LYPPgQEpXWTPNro5jvqudN`. Aucun nom de modèle ailleurs.
- Uniquement des assets CC0 ou créés ici. Chaque source est listée dans `kit/<lot>/SOURCES.md`. Rien de payant, aucun compte.
- Scripts de fabrication dans `tools/assets/` (rejouables), résultats dans `kit/<lot>/`.
- Convention : 1 unité = 1 m, sol en y = 0, l'être regarde vers **-Z**, humain ≈ 1,75 m.
- Rendu `gl_compatibility` pour téléphone moyen (Galaxy A26) : une matière par maillage si possible, `res://kit/skin.gdshader` pour tout être vivant (uniforms `gore`, `dissolve`, `wet`, `glow` obligatoires). Textures 1024 au plus pour une créature, 512 pour un habitant, importées en VRAM compressé (`compress/mode=2`) avec mipmaps.
- Pas de nudité, rien de sexuel : corps des monstres couverts de haillons, écorchés, ou sans détail. Pas d'enfant : tous les personnages sont adultes.
- Qualité attendue : se comparer à un vrai jeu d'horreur du commerce. Aucune facette, aucun placeholder. **Regarder** ses captures (outil Read) sous plusieurs angles, de jour et de nuit, corriger, recommencer. Rapport honnête : ce qui est testé, ce qui ne l'est pas.
- Commandes lentes : découper et lancer en parallèle ce qui est indépendant, en restant dans la limite de fils ci-dessus.

## Interfaces livrées
- Habitants `kit/human/human.gd` : `extends Node3D` ; `variant:int` et `role:String` réglés avant `add_child` ; `speed, fright, gore, sitting` ; `pose:String` (« auto », « sleep », « dead », « cower », « work », « aim »…) ; `bloody(x)` ; s'anime dans `_process`, garde sa pose si `set_process(false)`.
- Créatures `kit/beasts/<nom>.gd` : `extends Node3D` ; `animate(delta, speed, phase, clock, fright, lean, bank)` appelé chaque image par models.gd ; `strike()` lance l'attaque ; `set_fx(gore, dissolve, wet, glow)` ; `cry()` ouvre la gueule.
- Végétation `kit/flora/flora.gd` : fonctions statiques qui rendent des `Mesh` prêts pour MultiMesh, avec leur matière et leur version lointaine.
