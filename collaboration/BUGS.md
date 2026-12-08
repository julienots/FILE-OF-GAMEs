# Suivi
- UI-001 haute, corrigé. Libellés décalés par retour à la ligne avant dimensionnement. Rendus contrôlés après correction.
- AUDIO-001 moyenne, ouvert. Avertissement ObjectDB à la fermeture accélérée de tests/weather.gd sous 4.7.2. Vérifier libération des flux et mémoire en session longue.
- WORLD-001 basse, ouvert. Lac traversable à pied. Prévoir rive et collision adaptée.
- BUILD-001 bloquant sur première exécution. Export Android refusé pour configuration. Suivre les exécutions Actions suivantes.
BUILD-001 résolu dans 07fa65c. Export ARM64 et apksigner verify réussis.

## Le ciel est bas · Claude · 2026-12-08
- CIEL-001 haute, corrigé. Mur plein derrière la porte du local vélos et derrière la porte de service : passages infranchissables. Ouvertures percées, couvert par ciel_world_test (six seuils, deux sens).
- CIEL-002 haute, corrigé. Local du toit plus bas (1,6 m) que le joueur (1,75 m). Porte portée à 2,2 m.
- CIEL-003 haute, corrigé. Bordures de trottoir de 14 cm infranchissables. Marche d'escalier ajoutée au joueur (32 cm max).
- CIEL-004 moyenne, corrigé. Nora bloquait la passerelle étroite des coulisses. Elle attend désormais sur les dalles, par une brèche du garde-corps.
- CIEL-005 moyenne, corrigé. Rendu filmic du mode Compatibility qui brûlait l'herbe au soleil ; couleurs de sommets lues en linéaire. Passage en linéaire et sRGB, contrôlé en capture.
- CIEL-006 moyenne, corrigé. Taille minimale des commandes calculée à 2 880 px quand la fenêtre est inconnue. Échelle par défaut et plafond à un sixième de la hauteur.
- CIEL-007 basse, ouvert. Avertissement « ObjectDB instances leaked » à la sortie des tests (comme AUDIO-001). Sans effet observé en jeu.
- CIEL-008 moyenne, ouvert. Aucune mesure sur appareil : temps de trame, mémoire, chauffe, tactile réel, encoches, retour Android réel, sons écoutés par un humain.
- CIEL-009 basse, ouvert. Les tests de partie téléportent le joueur entre les lieux d'une séquence ; seuls la chicane, le hall, les seuils et la passerelle sont parcourus à pied. Parcours complet à pied à vérifier à la main.
- CIEL-010 basse, ouvert. Les habitants sont des corps cinématiques : ils peuvent pousser le joueur dans un passage étroit. Non observé en test, à surveiller.

## Ce qui demeure · Claude · 2026-12-08
- DEM-001 haute, corrigé. Fiche de ville vide et démesurée : Label à retour à la ligne mesurés avant mise en page. Réduction différée de la fiche, Label en largeur pleine. Contrôlé en capture.
- DEM-002 moyenne, corrigé. Jauge d'Essence et « Souvenir de toi » superposées. Nouvelle disposition, contrôlée en capture.
- DEM-003 moyenne, corrigé. Un monde relu divergeait au bout de quelques mois (flottants tronqués par JSON). Sauvegarde en précision complète, couvert par demeure_sim_test.
- DEM-004 basse, corrigé. Tous les événements annuels datés « Givre ». L'année est étalée sur ses douze mois.
- DEM-005 haute, ouvert. Aucun essai sur téléphone ni émulateur (pas de KVM dans la session) : tactile réel, pincement, retour Android, mise en arrière-plan puis reprise, temps de trame, chauffe, sons jamais écoutés.
- DEM-006 moyenne, ouvert. L'APK embarque Woods et Ciel (export_filter all_resources) : 28 Mo. Filtrer les ressources par préréglage.
- DEM-007 basse, ouvert. La nuit, les fenêtres et phares sont teintés par le CanvasModulate : lumières ternes.
- DEM-008 basse, ouvert. Relief peint à 4 pixels par case : escaliers visibles au zoom maximal.
- DEM-009 basse, ouvert. Le monde atteint le plafond de 72 villes vers l'an 80 ; ensuite seules les villes grossissent. Équilibrage à revoir avec Julien.
- DEM-010 basse, ouvert. Pas de notification pendant l'absence (aucun module Android ajouté) ; le récapitulatif s'affiche au retour.
- DEM-011 basse, ouvert. Avertissements de fuite ObjectDB/RID à la sortie des tests (comme CIEL-007), sans effet observé.
