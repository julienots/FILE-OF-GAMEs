# TESTS
*Ne noter que ce qui a réellement été exécuté. Date, auteur, commande, résultat.*

## 2026-12-05 — Claude
| Test | Commande | Résultat |
|---|---|---|
| Build APK de la coque (page HTML de test) | `android/build-apk.sh <dossier>` | OK — APK 62 Ko |
| Vérification de signature | `apksigner verify -v` | OK — v1, v2, v3 |
| Métadonnées APK | `aapt dump badging` | OK — package com.superessence.thingwoods, minSdk 23, targetSdk 34, icône présente |
| resources.arsc non compressé (exigence targetSdk ≥ 30) | `unzip -v` | OK — Stored |
| Maquette HTML rendue | capture Playwright (Chromium) | OK après correction d'un chevauchement titre/menu |
| Installation sur appareil Android | — | **NON TESTÉ** (pas d'appareil ni d'émulateur) |
| Jeu | — | **NON APPLICABLE** (aucun code de jeu) |

## Plan de tests (à mettre en place avec le code)
- Unitaires (Vitest) : simulation de peur, habituation, rumeurs, emplois du temps, A* de navigation, collisions 2D, sérialisation/migration des sauvegardes, arbre de compétences, conditions de missions.
- Fumée (Playwright) : démarrage sans erreur console, menu → partie, 60 s de jeu automatisé (déplacement, transformation, pouvoir), sauvegarde/rechargement, captures jour/nuit/pluie.
- Performance : temps de frame moyen/P95 par niveau de qualité (rendu logiciel = indicatif seulement ; chiffres réels sur appareil).
- Appareil : installation APK, démarrage, 30 min de jeu, chauffe, mémoire (à faire par Julien ou sur appareil fourni).
