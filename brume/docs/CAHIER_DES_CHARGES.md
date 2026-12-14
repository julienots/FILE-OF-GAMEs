# BRUME — La Dernière Barque — Cahier des charges

## Pitch
Jeu mobile Android hors ligne en 3D. Tu pilotes une petite barque à moteur en bois, debout à la barre,
dans un archipel nordique noyé sous une brume surnaturelle. Monde ouvert de ~3 km × 3 km.

## Lore
Archipel de Vesper. Il y a trois hivers, les cinq phares se sont éteints la même nuit et la Brume est montée.
Les bateaux ne rentrent plus. Mara, 19 ans, petite-fille d'Aurel le dernier gardien (disparu en mer),
reprend sa vieille barque, *La Sterne*. Les bouteilles qu'Aurel a jetées à la mer racontent ce qu'il a compris :
la Brume se nourrit de l'oubli, et les phares ne sont pas que des lampes, ils « se souviennent » de ceux qui naviguent.
Chaque phare rallumé repousse la Brume sur sa région. Le dernier, l'Œil, au centre, ne s'allume que quand les cinq brillent.
Fin : Mara rallume l'Œil, la Brume se lève, et dans le faisceau apparaît la barque d'Aurel qui rentre au port.

## Piliers
1. Eau de très haute qualité : vagues de Gerstner synchronisées CPU/GPU, fresnel, réflexion du ciel analytique,
   diffusion sous-surface sur les crêtes, écume sur crêtes et rivages, normales de détail, sillage, éclaboussures.
2. Sensation de navigation : flottabilité 4 points (tangage, roulis, pilonnement), inertie, dérive, gouvernail
   efficace seulement avec de la vitesse, marche arrière, collisions côtes amorties.
3. Personnage visible à la barre : bras en IK à deux os sur les poignées du volant, équilibre contre la houle,
   tête qui regarde dans le virage, respiration.
4. Ambiance : cycle jour/nuit, tempêtes (pluie, éclairs, tonnerre, houle x2), brume dynamique, phares à faisceaux tournants,
   lanterne de bord la nuit, musique générative selon jour/nuit/tempête, mouettes, cloche.
5. Zéro bug : simulation sans moteur physique (déterministe, bornée), sauvegarde atomique, tests headless automatisés.

## Contenu
- 5 îles à phare + île centrale de l'Œil + îlots/rochers. Pontons d'accostage.
- 10 bouteilles (journal d'Aurel), boussole avec cible, carte, journal.
- Menu titre, pause, réglages (qualité Basse/Moyenne/Haute, sensibilité caméra, inversion, son, musique), crédits.

## Contrôles tactiles
- Gauche : volant à tourner au doigt (retour progressif au centre).
- Droite : manette des gaz verticale (arrière / point mort / avant).
- Glisser au centre : orbite caméra ; pincer : zoom. Boutons : Carte, Journal, Pause, Accoster (contextuel).
- Clavier (debug) : ZQSD/WASD, souris.

## Technique
Godot 4.5.1, renderer Mobile (Vulkan), arm64, paysage, 60 FPS visés, maillage d'eau LOD avec raccords sans fissure.
Tout est généré procéduralement (géométrie, textures bruitées, sons de synthèse).

## Tests (tests/)
- Cohérence vagues CPU (hauteur invariante à la périodicité 600 s, recherche inverse convergente).
- Simulation bateau 10 min à tous les régimes et tempête : pas de NaN, reste au-dessus de l'eau, ne traverse pas les îles.
- Sauvegarde/chargement aller-retour, sauvegarde corrompue ignorée.
- Progression du scénario complète (5 phares -> Œil -> fin).
- Lancement complet du jeu en rendu (Xvfb + lavapipe) sans erreur ni avertissement de script, captures d'écran.
