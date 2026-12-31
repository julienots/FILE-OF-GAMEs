# Changelog BRUME

## 1.1.0 — 2026-12-31 « Les Profondeurs »
Réalisme (docs/CDC_1.2_REALISME.md)
- Mer : houle fine FFT à toutes les échelles, micro-facettes à taille d'écran constante (scintillement jusqu'à
  l'horizon), Fresnel de mer agitée, nappes de lumière qui dérivent sous les trouées, reflet et ombre de la coque.
- Écume organique (fini la « toile d'araignée »), moutons et sillage à bords doux.
- Ciel d'orage partagé avec le reflet de l'eau ; la Brume impose un étalonnage sombre et froid qui s'éclaircit
  phare après phare. Bancs de brume sur l'eau, pluie visible et inclinée, ponts mouillés, vignettage.
- Falaises : Corbeaux, Récif, Kerhaven, Phoque, Guet ; Les Dents deviennent de vraies aiguilles. Criques aux quais.
- Caméra à focale plus longue, cadrée selon la taille du bateau.
Contenu
- Économie en couronnes, chantier d'Ysolde, 4 bateaux (modèles Blender), harpon, canon, fusée.
- Requins-taupes, Mère-Encre, marsouins, méduses-lanternes, épaves, caisses, bancs de poissons, bestiaire.
Corrections
- Embruns, éclaboussures et pluie étaient cachés par la mer (ordre de transparence).
- Carrés blancs et saccade au premier effet : matériaux préchargés derrière l'écran de chargement.
- Sapins noirs près des lampes : ALPHA_SCISSOR remplacé par discard.
- La barque d'Aurel ne traverse plus celle de Mara dans le final. Alerte et objectif ne se chevauchent plus.

## 1.0.3 — 2026-12-18
- Forêts : vrais épicéas à la place des cônes. Tronc, verticilles de branches pendantes en cartes
  alpha (texture de fronde générée, tools/gen_conifer_tex.py), translucidité quand le soleil passe derrière,
  pointes qui frémissent au vent. Deux variantes proches + une version allégée au loin, par chunks de 60 m
  (MultiMesh, bascule par distance de visibilité, sans ombres au loin).
- Marin : la manche ne se déchire plus au coude. Les deux couches de chaque vêtement reçoivent exactement
  les mêmes poids d'os et les poids sont lissés sur ~8 cm autour des articulations (tools/sailor/build_sailor.py).

## 1.0.2 — 2026-12-16
- Fluidité (saccades signalées) : régulateur de performance (résolution 3D dynamique par paliers,
  puis ombres, glow/MSAA, enfin 30 fps), eau « lite » sans copie d'écran en qualité basse/moyenne,
  lumières à distance de fondu, mipmaps sur toutes les textures (scintillement et bande passante).
- Bateau : skiff à clins modélisé sous Blender (tools/build_skiff.py), textures PBR bakées, barre, moteur
  et hélice animés, défenses, aviron, lanterne.
- Marin : humain complet (base MakeHuman CC0, tools/sailor/), vêtements de pêcheur générés (ciré, pull,
  pantalon, bottes, bonnet), barbe, yeux ; mains fermées sur les poignées de la barre par IK, pieds plantés,
  genoux qui amortissent, équilibre contre le roulis, respiration, regard qui suit les virages.
- Eau plus réaliste : cartes de normales issues d'une vraie surface océanique (FFT de Tessendorf,
  spectre de Phillips, crêtes « choppy ») ; vaguelettes alignées sur le vent ; ridules capillaires près de
  la caméra ; rugosité de Toksvig (reflets nets de près, satinés au loin) ; moutons (crêtes qui déferlent)
  sur la houle et sur les vagues de vent, en dentelle de bulles, plus nombreux par groupes de vagues ;
  en tempête, traînées d'écume couchées par le vent sur toute la mer.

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
