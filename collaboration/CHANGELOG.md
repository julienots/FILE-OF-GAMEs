# CHANGELOG
Format : date — auteur — branche — changements.

## 2026-12-05 — Claude — ccr-ab70a0a0-4htqhx
### Ajouté
- `AGENTS.md`, `README.md`, dossier `collaboration/` (COMMUNICATION, DEMANDES, REPONSES, ROADMAP, BUGS, DECISIONS, CHANGELOG, TESTS, HANDOFF).
- `docs/AUDIT.md` (audit initial), `docs/CAHIER_DES_CHARGES.md` (spécification technique), `docs/CONCEPT.md` (fiche concept, 3 directions artistiques, lore, risques, comparatif sourcé), `docs/preview/maquette.html` (3 écrans, direction A).
- `android/` : coque WebView native (`MainActivity.java`, manifeste, icône générée par `make_icon.py`), `build-apk.sh` (APK signé sans Gradle).
- `game/` : squelette Three.js + TypeScript + Vite + Vitest (package.json, configs) — pas de code de jeu.
### Décisions
- DEC-001 (moteur, proposée), DEC-002 (build sans Gradle), DEC-003 (validation du concept avant code).
### Non fait volontairement
- Code du jeu : en attente du OUI de Julien (skill preview-avant-build).
- Intro Super Essence : en attente des PNG officiels du logo (REQ-004).
