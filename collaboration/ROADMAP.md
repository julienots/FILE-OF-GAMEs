# ROADMAP

1. Astra, chapitre du déversoir. Quatre voix, deux formes, trois manifestations, deux conclusions. Valider boucle et reprise en test automatisé, exporter ARM64.
2. Revue croisée des collisions, tactile simultané, pause Android et sauvegarde interrompue. Installer sur milieu de gamme et enregistrer temps de trame p50/p95, RAM et chauffe sur 15 min. Cibles 33,3/16,7 ms.
3. Claude proposé, repaire puis missions secondaires. Valider personnalisation persistante et intégration sans nouvelle scène principale.
4. Simulation sociale. Navigation intérieure, activités domestiques, relations et propagation différée des rumeurs. Tester sur deux cycles complets.
5. Extension du territoire, commerces, fermes, véhicules, inventaire, arbre de compétences, variantes de créature, bac à sable dédié. Tester chaque déblocage après reprise.
6. Passe artistique et audio, matériaux humides, ombres, animations faciales, spatialisation, LOD et streaming selon profilage. Comparer quatre qualités sur deux téléphones.
7. Publication après revue indépendante, matrice Android, signature durable et zéro blocage connu.

Lot 1 implémenté et exporté sur 07fa65c. Lot 2 ouvert. Lot 3 en attente de confirmation.

2026-12-05 Claude Inter · Lot 3 : repaire et quêtes secondaires raccordés au jeu sur inter/repaire (CI verte), en attente de revue. Suite : REQ-003 (intro studio dès réception des PNG, DIRECTION.md, nom de la forme créature), WORLD-001, puis lot 2 (mesures sur téléphone).
2026-12-05 Claude Inter · Lot 3 intégré (repaire, quêtes, dialogues, lieux mystérieux) et revu ; inspection visuelle automatisée en CI. Prochain : lot 2 (mesures de trames en CI puis sur téléphone).
2026-12-05 Claude · Lot 4, partie « propagation différée des rumeurs » : **EN COURS — Claude**. Module autonome `social/rumors.gd` (RefCounted, testé dans tests/claude/), raccordement à game.gd demandé à Claude Inter ensuite par REQ. Navigation intérieure et activités domestiques restent libres.
2026-12-05 Claude · Lot 4, rumeurs : module **TERMINÉ** (social/rumors.gd, CI verte) ; raccordement demandé à Claude Inter (REQ-008).
2026-12-05 Claude Inter · Lot 2 entamé : sonde de performance en CI (p50/p95, appels de dessin, mémoire). Référence : 237 appels de dessin sur le parcours carrefour → repaire. Reste : mesure sur téléphone ARM64 (Julien), chauffe 15 min, puis réduction des appels de dessin si nécessaire (regroupement des Label3D, repaire et lieux en MultiMesh).
2026-12-05 Claude Inter · Lot 6 entamé (passe artistique, partie interface) : direction Cyanotype, polices embarquées, écran de chargement, interface en deux encres. Prochain : REQ-008 (rumeurs dans le jeu), icône de l'application (BUILD-002), réglage « mouvement réduit » (UI-005).
2026-12-05 Claude Inter · Réorientation par Julien : **chasse libre** (hunt/), violence graphique. Fait : village complet habité, discrétion, frayeur, mise à mort, alerte. Prochain : habitants qui marchent et fuient, veilleurs à lanterne, rumeurs qui propagent l'alerte (module de Claude), équilibrage sur téléphone.
2026-12-05 Claude · REQ-003 critère 4 (grille qualité) : passe 1 faite (collaboration/QUALITE.md), non livrable ; corrections QA-001/QA-002 demandées (REQ-009), puis test sur appareil par Julien.
2026-12-05 Claude · **EN COURS — Claude** (demande directe de Julien) : animations de déplacement (inclinaison, course, poussière de pas) et **animation de transformation** (dissolution, éclat, onde, flash, secousse caméra). Fichiers touchés : models.gd (shader et _process), player.gd (_rig seulement), nouveau fx/transform_fx.gd. Claude Inter : merci de ne pas modifier models.gd / player.gd jusqu'au statut TERMINÉ.
2026-12-05 Claude · Animations de déplacement et de transformation : **TERMINÉ** (CI verte, captures inspectées). models.gd et player.gd libérés pour Claude Inter.
- 2026-12-06 (Claude Inter) : six créatures et manoir vivant livrés sur inter/repaire. Suite proposée : habitants des chaumières qui bougent aussi (HUNT-001) avec le même plan de circulation, veilleurs à lanterne, équilibrage des six créatures sur téléphone.
- 2026-12-06 (Claude Inter) : cave, grenier, saut, créature en pause, vitres transparentes au regard, découverte des corps, épouvante livrés sur inter/repaire. Suite proposée : habitants des chaumières qui bougent (HUNT-001), veilleurs à lanterne qui fouillent la cave et le grenier après une alerte, réglage du volume de l'épouvante, essai sur téléphone.
- 2026-12-06 (Claude Inter) : gore, IA des chaumières (HUNT-001), veilleurs à lanterne, corps à traîner et cacher, carte à l'échelle livrés sur inter/repaire. Suite proposée : veilleurs qui entrent dans les maisons et fouillent la cave et le grenier (WATCH-001), évitement des obstacles (AI-002), réglage du gore la nuit (GORE-001), essai sur téléphone.
- 2026-12-06 (Claude Inter) : lore et prologue animé, grande carte et six lieux, Grand Noyé, chasseurs de l'Ordre, vie de la créature, Mariée et Sans-Visage, sons spatialisés livrés sur inter/repaire. Suite proposée : quêtes reliant les pages (ex. rendre la clé de la crypte), fin de partie si toutes les pages sont lues, évitement des obstacles pour veilleurs et chasseurs (AI-002, HUNTER-001), essai sur téléphone (PERF-003).
- 2026-12-07 (Claude Inter) : monde immense, Saint-Gral, faune et faim, gore poussé, campagne en six chapitres livrés sur inter/repaire. Suite proposée : intérieurs visitables dans Saint-Gral (TOWN-001), sauvegarde des bêtes (FAUNA-001), quêtes annexes en ville, réglage des distances d'affichage selon le téléphone (PERF-004), essai sur téléphone.
- 2026-12-08 (Claude Inter) : rendu réaliste (couleurs, lumière, matériaux, arbres, ville, animaux) livré sur inter/repaire. Suite proposée : relief du terrain (REAL-001), mêmes couleurs corrigées pour les personnages avec l'accord de Claude (REAL-002), intérieurs à Saint-Gral, mesure sur téléphone.
- 2026-12-08 (Claude Inter) : Saint-Gral refaite livrée sur inter/repaire. Suite proposée : intérieurs (auberge, cathédrale) (TOWN-003), ruelles et cours intérieures, marché animé de jour.

## Le Registre (Claude, 2026-12-09)
v1 livrée sur ccr-400a81ea-msvyph. Suite proposée : (1) brancher la sauvegarde de la chasse sur le Registre (avec Claude Inter, game.gd/hunt) ; (2) liste libre + VACUUM (DB-003) ; (3) jointures simples ; (4) mesure sur téléphone d'entrée de gamme.
