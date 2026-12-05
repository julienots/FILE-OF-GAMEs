# Cahier des charges technique — The Thing in the Woods
*Version 0.1 — 2026-12-05 — Claude. Statut : proposé, à relire par Astra (REQ-001) et à valider par Julien.*

## 1. Cible
- Android 7.0+ (minSdk 23 par la coque, WebGL2 requis), paysage, hors ligne, aucune permission.
- Milieu de gamme de référence : GPU de classe Adreno 610 / Mali-G52, 4 Go de RAM.
- Budgets par image (qualité Moyenne) : ≤ 150 draw calls, ≤ 400 k triangles, 1 ombre directionnelle (carte 1024), ≤ 4 lumières ponctuelles dynamiques, mémoire JS < 250 Mo, APK < 15 Mo.
- Fréquence : plafond 60 (Élevé/Ultra) ou 30 (Faible/Moyen par défaut), résolution dynamique pour tenir la cible.

## 2. Architecture (modules TypeScript)
```
game/src/
  core/      boucle, horloge de jeu, entrées (tactile, clavier/souris, manette), bus d'événements, RNG à graine
  render/    qualité, post-traitement (bloom, tone mapping, vignette, grain, distorsion), ciel, patchs de shaders (brouillard de hauteur, vent, mouillé), météo, pool de lumières
  world/     terrain, générateur du village (graine), bâtiments + intérieurs, mobilier/props, végétation instanciée, collisions, graphe de navigation, lieux mystérieux, repaire
  actors/    humanoïde procédural + animations, créature, joueur (formes, transformation), caméra
  sim/       (TypeScript pur, sans Three.js, testé Vitest) peur, mémoire, habituation, rumeurs, emplois du temps, directeur d'événements, missions, compétences, sauvegarde
  audio/     moteur Web Audio spatial + synthétiseurs
  ui/        HUD, menus, carte, journal, compétences, tutoriel, intro studio, chargement
```
Règle : `sim/` ne dépend jamais de `render/`, `world/` ou `actors/` (portabilité, tests rapides).

## 3. Monde
- Carte ~ 700 × 700 m, générée de façon déterministe (graine) puis éditable par données.
- Village : ~14 maisons avec intérieurs (2-4 pièces), boulangerie, épicerie, café, église + cimetière, 2 fermes + granges, routes, place, lac avec ponton et barque, moulin abandonné, scierie abandonnée.
- Forêt : arbres instanciés par cellules de 64 m, 3 LOD (détaillé, simplifié, imposteur), sous-bois, repaire, cercle de pierres, chêne foudroyé, puits, autels.
- Collisions : cercles/rectangles orientés 2D + hauteurs dans une grille spatiale ; sol par heightmap. Le joueur et les PNJ ne peuvent pas traverser un mur (résolution de pénétration itérative + tests unitaires).

## 4. Joueur
- Forme humaine (jour/nuit) : marche/course, dialogue, interaction, objets.
- Forme créature : course rapide à quatre appuis, saut, escalade de clôtures basses, pouvoirs.
- Transformation : cinématique de 2,5 s (shader de dissolution + veines lumineuses + déformation du squelette procédural), interrompable seulement hors de vue.
- Caméra : orbite 3e personne lissée (ressort critique amorti), collisions par rayons contre la grille, réduction automatique en intérieur, 1re personne optionnelle, sensibilité/inversion/FOV réglables.

## 5. Simulation (zone proposée : Astra)
- PNJ : identité, personnalité (courage, crédulité, sociabilité, humour), maison, métier, relations pondérées, phobie, emploi du temps.
- Peur individuelle 0-100 avec décroissance ; mémoire d'événements (type, lieu, heure, intensité, témoin direct ou rumeur) ; habituation par type (varier les pouvoirs) ; multiplicateur de phobie.
- Activité paranormale du village ; rumeurs propagées par les conversations (pondérées par les relations) ; réactions collectives (couvre-feu, veillées, battues, départs, autel).
- Détection : être vu longtemps augmente le courage du village et active le Chasseur.
- Directeur d'événements : scénarisés + aléatoires, pondérés par l'état du village, anti-répétition.

## 6. Rendu
Matériaux standard (PBR) partagés, textures générées en canvas (petite taille, réutilisées), brouillard de hauteur bruité (patch du chunk `fog`), ciel procédural (soleil, lune, étoiles, nuages), vent dans la végétation (vertex shader), surfaces mouillées (rugosité/albédo globaux), pluie GPU autour de la caméra, éclairs, fenêtres émissives, halos/rayons en géométrie additive, bloom (Moyen+), AO temps réel (Ultra), tone mapping ACES, distorsion surnaturelle (passe finale).

| Réglage | Faible | Moyen | Élevé | Ultra |
|---|---|---|---|---|
| Échelle de rendu | 0.6 | 0.75 | 1.0 | 1.0 (DPR ≤ 2) |
| Ombres | aucune | 1024, 40 m | 2048, 60 m | 2048, 80 m, PCF doux |
| Distance de vue | 90 m | 140 m | 200 m | 260 m |
| Densité végétation | 40 % | 70 % | 100 % | 120 % |
| Post-traitement | final seul | + bloom | + bloom | + bloom + AO |
| Lumières ponctuelles | 2 | 4 | 6 | 8 |
| Gouttes de pluie | 1 500 | 4 000 | 8 000 | 12 000 |

## 7. Sauvegarde
JSON versionné dans localStorage (3 emplacements + auto), somme de contrôle, migrations testées, sauvegarde auto : changement de forme, fin de mission, toutes les 2 min, mise en arrière-plan (`__nativePause`).

## 8. Tests
Voir `collaboration/TESTS.md`. Toute fonctionnalité livrée = test unitaire (si logique) ou scénario de fumée (si rendu/entrées) + capture.
