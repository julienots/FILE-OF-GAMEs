# HANDOFF
*Réécrit à chaque fin de session. Les anciens handoffs sont archivés en bas.*

## Session du 2026-12-05 — Claude (branche ccr-ab70a0a0-4htqhx)
**État** : pré-production. Aucun code de jeu (bloqué volontairement par la règle preview-avant-build).

**Fait**
- Infrastructure de collaboration complète, AGENTS.md, README.
- Audit, cahier des charges technique, fiche concept + comparatif sourcé + maquette 3 écrans (direction A).
- Coque Android WebView + `android/build-apk.sh` : APK signé produit et vérifié (`apksigner`, `aapt`), **jamais installé sur appareil**.
- Squelette `game/` (Three.js 0.187, Vite 8, TypeScript 7, Vitest 5) — `npm install` dans `game/`.

**Prérequis pour builder l'APK** (Ubuntu) : `sudo apt-get install android-sdk-platform-23 aapt apksigner zipalign dalvik-exchange` puis `cd game && npm run build && ../android/build-apk.sh`.

**En attente**
- Julien : REQ-003 (OUI/modif/jeter + direction A/B/C), REQ-004 (logo), REQ-005 (direction précédente, téléphone de test).
- Astra : REQ-001 (contester DEC-001), REQ-002 (modèle de la simulation de peur).

**Prochaine étape dès le OUI** : Jalon 1 (Claude) en parallèle de REQ-002 (Astra). Créer `DIRECTION.md`, puis la branche `claude/jalon-1-socle`.

**Attention**
- `android/debug.keystore` est généré au premier build et ignoré par git (clé de debug seulement, ne jamais commiter une clé de publication).
