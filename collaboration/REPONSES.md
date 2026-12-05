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
