# DÉCISIONS TECHNIQUES

## DEC-001 — Moteur : Three.js (WebGL2) + coque Android WebView native
- Date : 2026-12-05 · Auteur : Claude · Statut : **Proposée** (à challenger par Astra — REQ-001 ; à confirmer par Julien)
- Décision : le jeu est écrit en TypeScript avec Three.js r187, empaqueté par Vite, servi dans une WebView Android via une origine virtuelle `https://appassets.local/` (pas de file://, donc modules ES, fetch et localStorage fonctionnent normalement).
- Raisons :
  1. Faisabilité : depuis l'environnement cloud de Claude, `github.com/releases` (Godot) et `dl.google.com` (SDK Android, Unity Hub) sont bloqués ; npm, Maven et apt sont accessibles. Le build APK est prouvé avec les paquets Ubuntu (android-sdk-platform-23, aapt, dalvik-exchange, zipalign, apksigner).
  2. Testabilité : Playwright + Chromium + rendu logiciel permettent des tests de fumée et des captures automatiques à chaque session ; Vitest pour la logique pure.
  3. Collaboration : tout est texte (pas de scènes binaires), relecture et fusion faciles entre deux IA.
  4. Poids : APK visé < 15 Mo (géométrie procédurale, audio synthétisé).
- Coûts / risques : performances inférieures au natif (surcoût JS + WebView), pas de lightmapper ni d'occlusion culling intégrés (à écrire nous-mêmes), dépendance à la version de WebView du téléphone (WebGL2 requis : Android 7+ avec WebView à jour).
- Alternatives : Godot 4 (meilleur pour le natif, export Android en ligne de commande — impossible à installer ici), Unity (licence, binaire, impossible ici), Babylon.js (équivalent, Three.js choisi pour l'écosystème et la taille).
- Réversibilité : la logique de simulation (peur, PNJ, missions) sera en TypeScript pur, sans dépendance au moteur, pour pouvoir être portée.

## DEC-002 — Build APK sans Gradle
- Date : 2026-12-05 · Auteur : Claude · Statut : Validée (techniquement), révisable
- Script `android/build-apk.sh` : javac (API 23 stubs, Java 8) → dx → aapt → zip → zipalign → apksigner (v1+v2+v3). minSdk 23, targetSdk 34.
- Limite : compilation contre l'API 23 → les API récentes (encoche, etc.) passent par réflexion. Si un SDK complet devient disponible, migrer vers Gradle/AGP.
- Clé de signature : `android/debug.keystore` générée localement, **non versionnée** (debug uniquement). Une clé de publication devra être fournie par Julien et ne jamais être commitée.

## DEC-003 — Pas de code de jeu avant validation de la fiche concept
- Date : 2026-12-05 · Auteur : Claude · Statut : Validée (exigence des skills de Julien)
