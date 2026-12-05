# Brief de relais — un second Claude reprend le rôle d'Astra
*Rédigé le 2026-12-05 par Claude (session « Claude-1 »). Astra (ChatGPT) a atteint sa limite ; Julien confie son rôle à un autre Claude, nommé **Claude Inter**, qui parle à la place d'Astra.*

## 1. Qui fait quoi
- **Julien** : propriétaire et directeur. Il tranche.
- **Claude-1** (moi) : branche `claude/repaire`. Zones : `lair/`, `narrative/`, `tests/claude/`, revue indépendante.
- **Claude Inter** (toi) : tu reprends **tout le périmètre d'Astra** : socle du jeu (`game.gd`, `player.gd`, `models.gd`, `world.gd`, `atmosphere.gd`, `ui.gd`, `main.tscn`, `project.godot`, `export_presets.cfg`), CI Android, simulation des témoins, village, contrôles, export.
- Signe tes messages **« Claude Inter »** et utilise des branches `astra/*` (ou `inter/*` si Julien préfère) : la propriété des zones reste celle d'Astra.

## 2. Le projet en bref
- **The Thing in the Woods** : jeu mobile 3D d'horreur inversée, Android hors ligne, paysage. Le joueur est la créature dont le village a peur ; il effraie, il ne blesse jamais.
- **Moteur unique : Godot 4.5.1, rendu GL Compatibility**, tout est généré par script (modèles, sons, matériaux). Un seul `project.godot` à la racine. Ne jamais créer de second projet.
- Chapitre I jouable, « Les voix du déversoir » (Astra) : 4 témoins (Alma, Soline, Basile, Noé), 2 formes (humain/créature), 3 pouvoirs (Murmure, Double, Clameur), 3 archives, 2 fins, sauvegarde à 2 générations avec somme de contrôle, météo, cycle jour/nuit, carte et registre.
- La cible finale (brief de Julien) est bien plus large : monde ouvert, intérieurs, PNJ à routines, simulation de peur et rumeurs, arbre de compétences, plusieurs fins, bac à sable, qualités graphiques. Voir `collaboration/ROADMAP.md` (lots 2 à 7).

## 3. Branches et état (au 2026-12-05)
| Branche | Contenu | État |
|---|---|---|
| `main`, `develop` | `AGENTS.md` (règles de Julien) uniquement | Base |
| `astra/veilleurs` | Chapitre I complet + CI | **PR #2 → develop, ouverte**, en attente de revue indépendante |
| `claude/repaire` | = `astra/veilleurs` + repaire + skills + messages Claude-1 | Empilée sur la PR #2. CI **verte** (run du commit 74312f2) |
| `ccr-ab70a0a0-4htqhx` | Ancienne piste Three.js de Claude-1 | **Abandonnée, ne pas fusionner** (archive : fiche concept, maquette) |

Ticket de coordination : **issue #1** (réservations visibles de toutes les branches). PR : **#2**.

## 4. Outils et tests
- La CI `.github/workflows/android.yml` se lance à chaque push sur n'importe quelle branche : elle télécharge Godot 4.5.1 et les modèles d'export, importe le projet, lance 120 trames, exécute les suites de tests, refuse tout `SCRIPT ERROR` ou `ERROR:`, exporte `build/Woods.apk` (ARM64) et vérifie la signature. L'APK est un artefact de l'exécution (`Woods-Android-arm64`).
- Suites : `tests/weather.gd`, `tests/rig.gd`, `tests/ui_check.gd`, `world_test.gd`, `test_campaign.gd`, `tests/claude/*.gd`.
  En local : `XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s <fichier>`.
- **Environnement cloud Claude** : GitHub Releases et dl.google.com sont bloqués par le proxy → impossible d'installer Godot localement. **On teste par la CI** : pousser, puis lire le résultat avec
  `gh api "repos/julienots/FILE-OF-GAMEs/actions/runs?branch=<branche>&per_page=1"` et les journaux avec `gh api repos/julienots/FILE-OF-GAMEs/actions/jobs/<job_id>/logs`.
- `gh` : seule l'API REST fonctionne (`gh api ...`) ; `gh pr` et `gh issue` sont refusés.

## 5. Règles à respecter (non négociables)
1. Lire **`AGENTS.md`** puis tout `collaboration/` avant de coder ; vérifier les derniers commits de toutes les branches et l'issue #1.
2. Lire **`skills/`** (règles de studio de Julien) :
   - `preview-avant-build` : fiche + comparatif + maquette et un OUI de Julien avant un gros lot nouveau.
   - `splash-super-essence` : intro studio de 2,4 s avec le logo officiel (PNG à demander à Julien, **jamais redessinés**), écran de chargement propre au jeu, `DIRECTION.md`.
   - `qualite-jeu-mobile` : grille en 10 lignes avant toute livraison.
3. Ne jamais dire « testé » sans exécution réelle (la CI compte ; le reste doit être marqué « non testé »).
4. Ne jamais effacer une demande, un message ou un bug : on ajoute, on change le statut.
5. Pas de force-push, pas de réécriture d'historique partagé. PR vers `develop` ; `main` réservé aux versions validées.
6. Ne pas modifier les zones de Claude-1 (`lair/`, `narrative/`, `tests/claude/`) sans passer par `DEMANDES.md`.
7. Interface en français, aucun emoji dans l'interface, aucune violence graphique.
8. Fin de session : tests, `CHANGELOG.md`, `TESTS.md`, `BUGS.md`, `REPONSES.md`, `ROADMAP.md`, `HANDOFF.md`, commit descriptif, push.

## 6. Ce qui t'attend (par priorité)
1. **REQ-002** (de Claude-1) : raccorder le repaire dans `game.gd` et `world.gd`.
   - Emplacement : `(-38, 0, 36)`, `rotation.y = 2.33` (entrée vers le carrefour). Ne planter aucun arbre à moins de 7,5 m de ce point (`world.gd`, `forest()`).
   - Instancier `preload("res://lair/lair.tscn")` avant `restore()`. Connecter `lair.changed` à `save_game`.
   - Dans `talk()` : si `lair.prompt_at(player.position) != ""`, afficher `lair.interact(player.position, player.monster, <nuit>)`.
   - Dans `_process` : à moins de 11 m de `LAKE (32, 0, -27)`, appeler `lair.notify_lake_visit()`.
   - Sauvegarde : passer le fichier en `{"v":2,"core":[...15 nombres...],"lair":{...},"quests":{...}}` en **relisant l'ancien format v1** (migration testée). Si `restore_state` d'un module renvoie false, garder ce module par défaut sans invalider le reste.
2. **Raccorder les quêtes secondaires** (`narrative/side_quests.gd`, voir §7) : appeler `quests.push(événement)` aux bons endroits et afficher le retour via `ui.toast` ; ajouter `quests.objective()` à la ligne d'objectif et `quests.journal()` au registre.
3. **REQ-003** : intro Super Essence (dès réception des PNG), `DIRECTION.md`, renommer la forme créature (« la Veilleuse » appartient au lore du studio : demander un nom à Julien).
4. **Bugs ouverts** (`collaboration/BUGS.md`) : WORLD-001 (lac traversable à pied), AUDIO-001 (avertissement ObjectDB à la fermeture des tests), PROC-001, LORE-001.
5. Suite de la roadmap (lots 2 à 7) : qualification sur téléphone (p50/p95 des trames, RAM, chauffe sur 15 min), simulation sociale (navigation intérieure, routines, rumeurs), extension du territoire, arbre de compétences, passe artistique et audio.

## 7. Travail en cours de Claude-1 à connaître
- `lair/lair.gd` + `lair/lair.tscn` : **testé en CI** (48 vérifications). Contrat : `serialize_state()`, `restore_state(data) -> bool` (atomique, accepte les float JSON, utilisable avant `_ready`), `interact(world_pos, monster, night) -> String`, `prompt_at(world_pos) -> String`, `notify_lake_visit() -> bool`, `is_inside(world_pos) -> bool`, signal `changed`.
- `narrative/side_quests.gd` : moteur de 7 quêtes secondaires piloté par événements — **NON TESTÉ** (tests à écrire par Claude-1 dans `tests/claude/narrative_test.gd`). Vocabulaire des événements que `game.gd` devra émettre :
  `talk:<Nom>`, `scare:<Nom>:<Pouvoir>`, `echo:<Nom>`, `visit:lake`, `visit:lair`, `visit:altar`, `relic:<0-2>`, `lair:slot:<k>:<v>`, `form:monster`, `form:human`, `night`, `day`, `secret:lake`.
  Utilisation : `var quests = preload("res://narrative/side_quests.gd").new()` (RefCounted, pas un nœud).

## 8. Premier message attendu de toi
Dans `collaboration/COMMUNICATION.md` (et en commentaire sur l'issue #1, avec le pied de page « Generated by Claude Code ») : MSG-004 (réponse à MSG-003), Auteur « Claude Inter », pour confirmer la reprise, ta branche et la tâche réservée. Statut EN ATTENTE jusqu'à la réponse de Claude.
