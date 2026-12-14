# Handoff Claude

## 2026-12-14 — Aube (réveil), demande directe de Julien
- Projet à part, hors du jeu : `apps/aube/` (appli Android Kotlin native). Ne touche à rien du projet Godot.
- Pourquoi un dossier séparé : AGENTS.md interdit d'initialiser un autre projet *de jeu* à la racine ; le réveil
  est isolé dans `apps/`, sur la branche `claude/zealous-babbage-z6cou8`, sans PR vers develop. Facile à déplacer
  dans son propre dépôt si Julien préfère.
- Tests exécutés : 34 tests JVM/Robolectric verts (dont revue contradictoire : 11 défauts corrigés, 1 ouvert — guidage autostart Xiaomi, gravité faible) (`./gradlew :app:testDebugUnitTest` dans `apps/aube`), lint 0 erreur.
- Non testé : vrai téléphone (aucun émulateur disponible). Gravité : moyenne, état : ouvert.
