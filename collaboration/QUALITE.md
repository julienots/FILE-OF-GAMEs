# Grille qualité jeu mobile (skill qualite-jeu-mobile)

REQ-003 critère 4 : à dérouler avant toute fusion vers `main`. Une ligne non validée bloque la fusion.

## Passe 1 · 2026-12-05 · Claude (relecture du code et des captures CI, run 47537871886 sur fd6efee)

Méthode : lecture du code (game.gd, ui.gd, player.gd, atmosphere.gd, studio/, project.godot, export_presets.cfg), captures CI (Xvfb/Mesa, 960×540 et 640×360) et sonde de performance de Claude Inter. **Aucun test sur téléphone** : rien de ce qui suit n'est vérifié sur appareil.

| # | Ligne | État | Constat | Reste à faire |
|---|---|---|---|---|
| 1 | Stabilité | **Non validé** (non testable ici) | Code présent : retour Android géré (`quit_on_go_back=false`, `WM_GO_BACK_REQUEST` → page précédente), pause automatique sur perte de focus (ui.gd l. 355, player.gd l. 69), sauvegarde sur `APPLICATION_PAUSED` et `WM_CLOSE_REQUEST` (game.gd l. 452). Orientation : paysage par défaut (aucune clé `handheld/orientation`). | Sur appareil : lancement à froid et à chaud, appel entrant, retour système, écran éteint/rallumé, rotation paysage ↔ paysage inversé, retour depuis le sélecteur d'applis. Envisager `display/window/handheld/orientation = sensor_landscape`. |
| 2 | Graphismes | **Non validé** | Captures 960×540 et 640×360 propres (aucun texte coupé, aucune texture manquante, intro et chargement corrects). **Aucune gestion de la zone sûre** (encoche, barre de gestes) : `DisplayServer.get_display_safe_area()` jamais lu → en paysage, l'encoche peut couvrir le panneau d'objectif (coin haut gauche) ou la manette. Formats 844×390 et 915×412 (2,16:1) jamais capturés. | QA-001 et QA-002 ci-dessous. |
| 3 | Mécaniques | **Non validé** | Boucle lisible dès le HUD (« Approche et parle », objectif). Tests automatiques : campagne, quêtes, repaire, lieux, intégration verts. Aucune partie réelle de 10 min jouée, ni partie « tordue ». | Partie de 10 min et partie tordue sur appareil (liste dans la section Appareil). |
| 4 | Contrôles | **Non validé** | **QA-001** : interface dessinée en 960×540 étirée (`canvas_items`, `expand`) → sur un téléphone paysage de 412 dp de haut, 1 unité = 0,76 dp : Plan/Pause (48 u) ≈ **36,6 dp**, Interagir/Muer/Choisir/Invoquer (54–56 u) ≈ 41–43 dp, « Toucher pour jouer » (56 u) ≈ 43 dp. Sous le minimum de 48 dp. Pas de geste caché ; jeu à deux mains (manette + actions), acceptable pour le genre. | QA-001. |
| 5 | Performance | **Non validé** | Sonde CI : sans rendu p50 6,9 ms ; rendu logiciel llvmpipe p50 60 ms (non représentatif). Appels de dessin réduits de 237 à 88 (fusion du décor). Aucune mesure sur GPU mobile, ni chauffe. | Mesure sur téléphone d'entrée de gamme : p50/p95, 15 min, température. |
| 6 | Données | **Validé par test automatique** (pas sur appareil) | Sauvegarde v2 : somme SHA-256, deux emplacements de génération, version, migration v1, module corrompu refusé sans perte du reste, taille plafonnée à 64 Kio ; chaque module (repaire, quêtes, dialogues, lieux, rumeurs) a une relecture atomique testée sur des dizaines de cas corrompus. | Sur appareil : tuer l'appli pendant une sauvegarde (forcer l'arrêt juste après une action), relancer. |
| 7 | Son | **Partiel** | Bouton « Son / coupé » dans les Réglages (bus maître muet). Volumes : pas de réglage, mixage codé (−9 / −2 dB, ambiances en fondu). | Sur appareil : équilibre, reprise après appel ou après une autre appli qui joue du son. Option : curseur de volume. |
| 8 | Finitions | **Partiel** | Écran de chargement conforme (barre réelle, lore, bouton). Textes français relus dans mes modules (dialogues, quêtes, lieux, rumeurs). **QA-003** : noms des témoins illisibles au-dessus des têtes (UI-006). Pas de message d'erreur visible si le chargement échoue (`push_error` seulement, boot.gd). | UI-006 ; message lisible en cas d'échec de chargement. |
| 9 | Identité | **Validé** (sur captures) | Intro Super Essence avec les PNG officiels et le minutage du skill ; direction Cyanotype choisie par Julien, DIRECTION.md complet ; aucun emoji ; pas de look générique. | — |
| 10 | Publication | **Non validé** | Icône absente (BUILD-002 / PUB-001), pas de captures de fiche, pas de description, pas de politique de confidentialité, pas de classification. Permission Internet désactivée (bien pour une appli hors ligne). Signature : clé de CI, pas de clé durable. | Icône, fiche Play, politique de confidentialité (même sans collecte), questionnaire de classification, clé de signature durable. Vérifier les exigences Google Play en vigueur au moment de publier (API cible, etc.). |

**Verdict de la passe 1 : non livrable vers `main`.** Bloquants : lignes 1, 2, 4, 5, 10 (dont QA-001 et l'icône), tests sur appareil.

### Défauts ouverts par cette passe
- **QA-001** (Majeure, zone ui.gd / boot.gd, Claude Inter) : cibles tactiles < 48 dp sur téléphone. Piste : calculer l'échelle réelle `DisplayServer.screen_get_scale()` / `screen_get_dpi()` au démarrage et agrandir les boutons (ou `content_scale_factor`) pour que chaque cible fasse ≥ 48 dp ; ajouter un test qui vérifie la taille en dp pour un écran 915×412 dp à 2,625 px/dp.
- **QA-002** (Majeure, ui.gd, Claude Inter) : zone sûre ignorée. Piste : décaler HUD et manette de `get_display_safe_area()` ; captures CI en 844×390 et 915×412 avec une fausse encoche de 32 px.
- **QA-003** = UI-006 (Mineure) : noms des témoins illisibles.

## Liste de gestes pour Julien (téléphone Android, APK de la CI)
1. Installer, lancer : intro studio, chargement, « Toucher pour jouer ». Noter le modèle du téléphone.
2. Toucher Plan, Pause, Interagir, Muer, Choisir, Invoquer avec le pouce : aucun raté ? (QA-001)
3. Regarder les coins : rien sous l'encoche ni sous la barre de gestes ? (QA-002)
4. Jouer 10 minutes : parler à Alma, se transformer, effrayer, aller au lac et au repaire. Le téléphone chauffe-t-il ? Ça saccade ?
5. Pendant la partie : bouton Accueil puis revenir ; recevoir un appel (ou mettre l'écran en veille) puis revenir ; tourner le téléphone à 180°.
6. Bouton Retour : en jeu (doit ouvrir la pause), au titre.
7. Forcer l'arrêt de l'appli juste après avoir changé la couche du repaire, relancer : la couche est-elle gardée ?
8. Réglages → Son coupé puis actif.
