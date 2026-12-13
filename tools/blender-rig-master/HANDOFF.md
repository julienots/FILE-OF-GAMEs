# Passation · Claude · 2026-12-13

## Demande de Julien
Un agent téléchargeable pour Claude et ChatGPT, expert en control rig Blender et en animation de personnages et de PNJ, avec des rigs qui suivent le sol et réagissent aux textures et à ses variations.

## Livré (branche `claude/festive-feynman-3wx1u0`)
- `tools/blender-rig-master/` : extension Terrain Adaptive Rig, `rig_audit.py`, cinq références, prompt de l'agent, `build.py`, paquets dans `dist/`, tests headless.
- `.claude/agents/blender-rig-master.md` : sous-agent Claude Code, généré par `build.py`.

## Périmètre et fichiers partagés
- Aucun fichier du jeu modifié : ni `project.godot`, ni les scripts racine, ni `lair/`, `narrative/` ou `tests/claude/`.
- `collaboration/` n'existe que sur `astra/veilleurs`. Je ne l'ai pas créé sur ma branche, pour éviter un conflit d'ajout lors de la fusion. Cette note en tient lieu. À reporter dans `collaboration/CHANGELOG.md` au moment de l'intégration.

## Tests exécutés (Blender 5.3.1 en module Python)
| Test | Résultat |
|---|---|
| `tests/test_terrain_rig.py` | PASS (0 échec) |
| `tests/test_rig_audit.py` | PASS |
| `tests/test_regressions.py` | PASS |
| `tests/test_jump.py` (saut sur rebord 80 cm, boue) | PASS |
| Installation de `dist/terrain_adaptive_rig.zip` comme extension | OK, panneau enregistré |

Pas de test sur Blender 4.2 à 4.3 (non installé). La compatibilité des actions à slots passe par `getattr`, mais elle n'a pas été vérifiée.

## Revue indépendante
Un agent séparé a fait une revue contradictoire. Il a confirmé 10 défauts, tous corrigés et couverts par `test_regressions.py`. Les plus graves :
- l'action source était perdue à l'enregistrement : elle avait 0 utilisateur ;
- les pieds s'accrochaient à une surface située au-dessus du trajet ;
- l'angle Euler faisait un tour complet aux bords d'un bake partiel ;
- le bake était accepté sans os de corps, ce qui cassait la garantie de portée.

## Ajout 2 · toutes les animations
Demande de Julien : « même les animations de saut et toutes animations ».
- Phases aériennes (sauts, vol de course, chutes) : rampe balistique entre le sol de l'appel et celui de la réception, plafond de marche étendu par la levée du pied, enfoncement d'impact à la réception, événements `takeoff` / `land`.
- Référence `knowledge/06-all-animations.md` : sauts et physique, réceptions et roulades, accroupi, rampé, escalade, calisthenics, combat, actions de PNJ, nage, transitions, et tableau des contacts par type d'animation.

## Défauts et limites connus
| Gravité | État | Sujet |
|---|---|---|
| Faible | Ouvert | Les orteils ne se plient pas séparément : tout le pied épouse le plan du sol. |
| Faible | Ouvert | Le torse n'est pas penché en pente : la correction se fait à la main ou avec un calque. |
| Faible | Ouvert | Les contraintes Child Of sur les contrôles de pied doivent être désactivées pendant le bake. |
| Moyen | Ouvert | Les mains en appui (escalade, rampé, pompes, handstand) ne sont pas adaptées au sol par le bake : seuls les pieds le sont. Il faut les caler à la main. |
| Info | Ouvert | Il manque l'équivalent runtime Godot (`SkeletonModifier3D`). Il est documenté dans `knowledge/03`, mais pas codé. |

## Suite possible
Coder le modificateur Godot de pieds sur terrain dans `tests/claude/` ou dans un dossier à convenir avec Astra, une fois `astra/veilleurs` fusionnée.
