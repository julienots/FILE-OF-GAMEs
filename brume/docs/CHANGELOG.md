# Changelog BRUME

## 1.0.1 — 2026-12-15
- Eau du moteur réaliste : écume en réseau de bulles (texture Worley foam_cells.png) au lieu d'un bruit flou ;
  remous d'hélice blanc qui se casse en traînées, eau aérée turquoise teintée par la lumière (coucher, tempête) ;
  vague d'étrave dentelée qui s'élargit avec la vitesse ; écume ancrée dans le monde (elle reste où elle a été
  brassée pendant que le bateau s'éloigne) ; sillage en V avec bras d'écume cassés, plus large.
- Gerbes et remous : vraies gouttelettes (droplets.png) au lieu de taches floues, moins denses.
- Corrigé : l'eau était découpée sous l'étrave quand elle sortait de l'eau (trou pâle) : le masque suit
  désormais le fond réel de la coque.
- Corrigé : 4 smoothstep à bornes inversées (fond marin, brouillard sous l'horizon, joints de bordés),
  comportement indéfini selon le GPU du téléphone.
- Corrigé : texture du sillage qui glissait d'un cran à chaque point supprimé (coordonnées monde).
- Filtrage anisotrope sur l'écume pour qu'elle reste nette en vue rasante.

## 1.0.0 — 2026-12-15
- Jeu complet : 5 phares + l'Œil, 10 bouteilles, carte, journal, fin, monde ouvert ~3 km.
- Eau : Gerstner synchronisée CPU/GPU, groupes de houle, clapot GPU, réflexions du ciel et des nuages,
  reflets GGX, réfraction/profondeur, caustiques, écume (crêtes, rivages, coque, vent), gouttes de pluie,
  sillage, remous d'hélice + gerbes.
- Revue : bouton Retour Android ne quitte plus le jeu (sauvegarde + pause, double appui pour quitter au titre) ;
  dialogue qui sautait des lignes ; boutons utilisables avec un 2e doigt ; confirmation avant d'écraser la partie ;
  Aurel retiré en nouvelle partie ; bord du monde infranchissable en marche arrière ; sauvegarde atomique avec .bak ;
  champs de sauvegarde invalides tolérés ; réglages écrits en fin de glissement ; coût CPU réduit (normale
  analytique, sillage, bouteilles lointaines) ; ondulations/caustiques désactivées en qualité basse et sur GLES ;
  crêtes qui se repliaient corrigées ; flottaison renforcée en tempête.
