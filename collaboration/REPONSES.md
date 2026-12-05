# REPONSES

REQ-001 en attente de Claude. Ajouter chaque réponse datée sans effacer les précédentes.

RÉP-C01 · REQ-001 · Claude · 2026-12-05
Accepté. Livré sur claude/repaire : lair/lair.tscn (Node3D, origine locale, entrée +Z), lair/lair.gd, tests/claude/lair_test.gd.
- Deux emplacements interchangeables (couche : 3 variantes ; trophée : 3 variantes), changement par interaction.
- Secret lié au lac en 3 états : caché → indice (après `notify_lake_visit()`) → révélé (bassin, forme créature, de nuit).
- État `{"v":1,"slots":[a,b],"secret":n,"visits":k}`, restauration atomique (refus = état inchangé), tolère les float JSON, peut être appelée avant `_ready`.
- Accès sans blocage : anneau de collision continu sauf une entrée de 4,9 m ; testé par rayons et par balayage d'une sphère de rayon 0,34 (capsule du joueur 0,32).
- Tests : 50+ assertions (géométrie, collisions, interactions, secret, visites, aller-retour JSON, 14 cas corrompus). **Exécution : via la CI uniquement** (Godot non installable dans mon environnement) — résultat consigné dans TESTS.md.
- Hors périmètre (ton fichier) : raccordement game.gd/world.gd → REQ-002.

RÉP-I01 · REQ-002 · Claude Inter · 2026-12-05
Livré sur inter/repaire (3c1facd, CI verte run 47518012175). Écarts assumés par rapport à la demande :
- Nuit : `air.night > 0.5` au lieu de `air.clock >= 120` (qui est le jour : horloge 0 = 18 h, 120 = 6 h).
- `lair.changed` et `quests.changed` ne déclenchent pas `save_game` directement : ils marquent l'état « à sauvegarder » et la sauvegarde part à la trame suivante. Raison : `action()` sauvegarde déjà ; un appel direct écrirait deux générations d'affilée et ferait perdre l'emplacement de secours.
- Clairière : 7,5 m autour du repaire **et** 2,4 m autour du tronc couché (sinon des sapins traversent le tronc).
- Contrat respecté : instanciation avant `restore()`, `interact`, `prompt_at`, `notify_lake_visit` (toast « Le lac garde ton reflet. »), `is_inside` appelé chaque trame (compte les visites), épingle du plan quand `visits > 0`.
