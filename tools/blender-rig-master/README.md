# Blender Rig Master

Un agent expert en control rigs Blender et en animation réaliste de personnages et de PNJ, livré avec de vrais outils testés :

- **Terrain Adaptive Rig** : une extension Blender 4.2+ qui pose chaque pas sur le vrai terrain. Le pied épouse la pente et les cailloux. Il s'enfonce selon la surface (boue, neige, sable) et glisse quand l'adhérence manque. Il réagit aux textures peintes et aux attributs du maillage. Le bassin compense sans jamais dépasser la longueur de jambe. Les pas sont exportés en JSON pour l'audio.
- **rig_audit.py** : un contrôle qualité du rig avant l'animation et avant l'export vers Godot ou le mobile.
- **Six références** : architecture de rig, animation réaliste chiffrée, adaptation au terrain, API Python Blender 4.2 à 5.x, export glTF vers Godot, et tous les types d'animation (sauts, chutes, escalade, calisthenics, combat, actions de PNJ, nage).

## Les paquets (`dist/`)

| Fichier | Pour | Installation |
|---|---|---|
| `blender-rig-master-claude-skill.zip` | claude.ai, app Claude | Paramètres > Capacités > Skills > Importer un skill, puis sélectionner le zip |
| `blender-rig-master-chatgpt.zip` | ChatGPT (GPT personnalisé ou Projet) | Suivre `SETUP.md` dans le zip : coller `INSTRUCTIONS.txt` et téléverser `knowledge/` |
| `terrain_adaptive_rig.zip` | Blender 4.2+ | Préférences > Extensions > menu déroulant > Installer depuis le disque |
| `.claude/agents/blender-rig-master.md` | Claude Code | Déjà installé dans ce dépôt. Pour l'avoir partout, le copier dans `~/.claude/agents/` |

Dans Claude Code, l'agent se lance tout seul sur une tâche de rig ou d'animation, ou à la demande : « utilise blender-rig-master pour… ».

## Reconstruire et tester

```bash
python3 tools/blender-rig-master/build.py            # régénère dist/ et l'agent Claude Code
pip install bpy                                      # Blender comme module Python (5.3.1 testé)
python tools/blender-rig-master/tests/test_terrain_rig.py
python tools/blender-rig-master/tests/test_rig_audit.py
python tools/blender-rig-master/tests/test_regressions.py
python tools/blender-rig-master/tests/test_jump.py
```

Le prompt de l'agent se trouve dans `agent/PROMPT.md` et le savoir dans `knowledge/`. Les trois formats sont générés à partir de ces fichiers : il suffit de modifier la source puis de relancer `build.py`.

## Résultats mesurés (terrain bosselé, pentes de 9 à 20°)

- Contact de la semelle posée : 0,0 mm d'erreur. Aucune pénétration du sol, sur toutes les frames.
- Inclinaison du pied à moins de 0,6° du plan du terrain mesuré indépendamment.
- Jambe tendue au plus à 98,5 %. Le bassin descend en moyenne 9 mm de plus que nécessaire, et la courbe reste lisse.
- Enfoncement : roche 0,3 mm, flaque peinte dans la texture 30 mm, boue 42 mm, boue mouillée (attribut) 65 mm.
- Deux bakes successifs donnent un résultat identique au bit près.
- Saut sur un rebord de boue 80 cm plus haut : contacts exacts à l'appel et à la réception, la gravité mesurée après bake est de 9,82 m/s², les pieds en vol ignorent le rocher, et la réception enfonce de 81 mm contre 60 mm en marchant (`saut-avant-apres.png`).
- L'extension s'installe dans Blender 5.3.1 via le gestionnaire d'extensions.

Voir `HANDOFF.md` pour les limites connues.
