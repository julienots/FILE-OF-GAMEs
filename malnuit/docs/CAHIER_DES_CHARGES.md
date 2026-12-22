# MALNUIT · cahier des charges

Jeu mobile (Android, Godot 4.5.1, hors ligne). Tu es un cauchemar. Tu hantes un bourg, tu casses les vies une par une.

## 1. Le pitch
Sombreval, novembre 1911. Élie Garance, allumeur de réverbères, a disparu une nuit. Sept foyers se sont réunis autour de son lit, chacun avec une mèche de ses propres cheveux, et ont noué tous les cauchemars du bourg à son nom. Élie est devenu la Malnuit : une ombre qui n'a plus ni corps ni nom. Elle se réveille avec une seule envie, leur rendre leurs nuits.

Sept maisons, sept nœuds. Pour défaire un nœud, il faut briser ceux qui le gardent. Chaque nœud rend un morceau de mémoire, et la mémoire n'est pas celle qu'on attend : Élie était d'accord. Rose, qu'il aimait, mourait de la Veille, une insomnie qui tue. Il a pris les cauchemars pour qu'elle dorme. Le bourg avait promis de garder son nom. Le bourg l'a effacé.
Deux fins : rendre la nuit, ou régner.

## 2. Style
Horreur folklorique réaliste. Bougies, lampes à huile, bois noirci, brume bleue. Une seule couleur vive dans le jeu : la flamme. Tout ce qui appartient à la Malnuit est noir absolu avec deux yeux pâles. Pas de gore. La peur vient du noir, du silence et de ce que les habitants racontent.
Rien de « cubique » : toits qui s'affaissent, poutres tordues, murs qui penchent, interface en encre et fumée.

## 3. Boucle
Nuit (les gens dorment) → cauchemars, bruits, apparitions. Jour (les gens vivent) → on gâche les repas, on casse ce qu'ils aiment, on les monte les uns contre les autres. Effroi gagné → pouvoirs. Maison brisée → nœud → souvenir → maison suivante, de plus en plus méfiante.

## 4. Système de peur
- Peur (0-100) : monte vite, redescend. À 100, terreur : la personne hurle et fuit.
- Raison (100-0) : ne remonte presque jamais. À 0, la personne est brisée, et sa vie avec.
- Le noir multiplie, la lumière protège. Être seul aggrave. Répéter le même tour lasse : varier rapporte.
- Chaque habitant tient à un objet. Le détruire coûte cher à sa raison.

## 5. Pouvoirs
Hanter (lancer, renverser, casser, claquer une porte, souffler une flamme), Apparition, Murmure (attirer, ou semer la discorde), Fracas (toute la pièce), Entrer dans un rêve. Neuf améliorations.

## 6. Le rêve
Sur un dormeur : on entre dans son rêve. Un morceau de monde suspendu, des lueurs heureuses à éteindre, une Veilleuse de lumière qui protège le rêveur. Tout éteindre = réveil en hurlant, grosse perte de raison.

## 7. Menace
La lumière bénite. L'abbé Anselme sort avec sa lanterne dès que le bourg a assez peur, va là où ça crie, et brûle l'essence. Le soleil brûle aussi, dehors. À zéro : dispersion, retour à la maison vide.

## 8. Habitants
Quinze personnes, horaires, occupations, chemins réels (escaliers, portes, rue). Elles entendent, vont voir, rallument, parlent, fuient chez les voisins, se recouchent.

## 9. Film d'ouverture
En temps réel dans le moteur, avec les vrais personnages : l'allumeur dans la rue, la chambre, les sept, l'ombre qui se lève, le lit vide. Passable.

## 10. Critères de réception
1. Partie complète faisable du film aux deux fins, prouvée par un robot qui joue.
2. Aucune erreur de script. Sauvegarde et reprise, fichier abîmé toléré.
3. Aucun habitant bloqué sur deux cycles complets.
4. Tactile à deux doigts, interface lisible sur 20:9, encoche comprise.
5. APK arm64 signé. Cible Galaxy A26 : 30 images/s minimum, réglage de qualité.
6. Captures relues à l'œil : film, chaque maison, jour, nuit, rêve, menus.
