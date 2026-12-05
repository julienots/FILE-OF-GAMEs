# Audit technique initial — 2026-12-05 (Claude)

## 1. Dépôt
- `julienots/FILE-OF-GAMEs` (public), branche par défaut `main`, **aucun commit** au moment de l'audit : pas de code, pas de documentation, pas d'assets fournis.
- Aucune trace de travail préalable de ChatGPT Astra → pas de conflit possible ; pas de branche `develop` (à créer à la première fusion).
- Documents de Julien disponibles : le brief de mission (conversation) et deux skills (`splash-super-essence`, `preview-avant-build`). Le pack logo n'est pas inclus.

## 2. Environnement de développement (côté Claude)
| Élément | Disponible | Remarque |
|---|---|---|
| Node 22, npm, registre npm | Oui | Three.js, Vite, TypeScript, Vitest installés |
| Java 21, javac | Oui | Compilation Java 8 pour Android |
| Chromium + Playwright, rendu logiciel (lavapipe/swiftshader) | Oui | Tests de fumée et captures possibles (FPS non représentatifs) |
| apt (Ubuntu) | Oui | android-sdk-platform-23, aapt/aapt2, dx, zipalign, apksigner installés |
| GitHub Releases (Godot), dl.google.com (SDK Android officiel) | **Non** (bloqué par le proxy) | Godot/Unity et Gradle+AGP officiels impossibles ici |
| Appareil Android / émulateur | **Non** | Aucune mesure réelle de FPS ni installation possible ici |

## 3. Conséquences
1. Moteur : Three.js/WebGL2 dans une WebView native (DEC-001), à challenger par Astra.
2. Le build APK est prouvé (pipeline sans Gradle, DEC-002). L'installation réelle reste **non vérifiée** (RISK-001).
3. Toute affirmation de performance devra venir d'un appareil réel (demande REQ-005).

## 4. Écarts entre le brief et le faisable — à arbitrer honnêtement
| Exigence du brief | Position |
|---|---|
| « Véritables modèles 3D », pas de cubes | Faisable par modélisation procédurale détaillée (géométries composées, chanfreins, détails, AO par sommets). Des modèles glTF CC0 externes ne sont pas téléchargeables d'ici sans source vérifiée. |
| Matériaux PBR, ombres douces, bloom, AO, reflets, rayons, pluie, surfaces mouillées | Faisable en WebGL2 avec niveaux de qualité ; AO en temps réel réservé à « Ultra », AO précalculée par sommets ailleurs ; reflets du lac par réflexion planaire simplifiée ou environnement. |
| Animations faciales, transformation cinématographique | Faisable en procédural (paupières, sourcils, bouche, tremblements) ; pas de motion capture. |
| Audio riche | Synthèse Web Audio (vent, pluie, forêt, pas par surface, rugissements, voix stylisées, musique dynamique) : zéro poids, mais réalisme limité par rapport à des enregistrements. Des sons CC0 pourront être ajoutés. |
| 60 FPS milieu de gamme | Objectif de conception ; à **mesurer** sur appareil avant toute affirmation. |
| Support manette | Gamepad API (WebView récentes) — à vérifier sur appareil. |
| Occlusion culling | Pas natif dans Three.js : découpage en cellules + portails simples (intérieurs visibles seulement près des portes/fenêtres). |

## 5. Risques principaux
1. Performances WebView sur milieu de gamme (mitigation : qualité adaptative, budget de draw calls < 150, 1 ombre directionnelle).
2. Ampleur du périmètre (monde ouvert + IA + histoire) → livrer par jalons jouables, chacun stable.
3. Collaboration asynchrone → propriété des zones dans ROADMAP, PR + relecture.
