---
name: "splash-super-essence"
description: "À appliquer à CHAQUE appli ou jeu : intro Super Essence Studio avec le logo officiel, puis chargement propre au projet, et règles d'identité visuelle et de lore du studio."
---

# Super Essence Studio : démarrage et identité

## 1. Le logo officiel (ne jamais le redessiner)
- Texte « SuperEssence. » : « Super » en blanc #FEFEFE, « Essence. » en jaune #FCCC24, police arrondie très épaisse, ombre portée gris foncé décalée vers le bas à droite.
- Fond de l'intro : noir pur #000000.
- Fichiers (pack super-essence-skills.zip, dossier assets/ de ce skill) :
  - `super-essence-logo.png` : logo complet détouré (1021x216, fond transparent).
  - `super-essence-mot.png` et `super-essence-point.png` : le mot et le point séparés (720x152, même cadrage) pour animer le point à part.
  - `demarrage-template.html` : intro + écran de chargement de référence, avec `WORD_SRC` et `DOT_SRC` à remplacer par les images (chemin ou data URI).
- Si ces fichiers ne sont pas dans le projet, demander à l'utilisateur le logo ou le pack. Ne jamais charger le logo depuis internet, ne jamais changer ses couleurs, ne jamais l'étirer.

## 2. Séquence de démarrage obligatoire (environ 2,4 s)
1. 0,15 s : le mot « SuperEssence » apparaît avec un rebond (échelle 0,62 → 1, courbe à dépassement).
2. 0,72 s : le point jaune tombe d'en haut et rebondit, un anneau jaune s'élargit et disparaît.
3. 1,05 s : un reflet blanc balaie le mot (masqué par la forme du logo).
4. 1,1 s : « STUDIO » en petites capitales blanches à 72 % d'opacité, lettres espacées, apparaît sous le logo.
5. 2,35 s : fondu au noir 0,35 s, puis écran de chargement du projet.
- Un toucher passe l'intro uniquement après un premier visionnage complet (`localStorage` dans un try/catch).
- Respecter `prefers-reduced-motion` : simple fondu, sans rebond ni reflet.
- Attendre que les images soient décodées avant de lancer l'animation, pour éviter un saut.

## 3. Écran de chargement du projet
- Logo, palette, typographie et emblème PROPRES au projet. Jamais le noir, le blanc et le jaune du studio comme couleurs principales.
- Vraie barre de progression reliée au chargeur de ressources (`setProgress(0..100)`).
- Une phrase du lore du projet qui change pendant l'attente.
- Bouton « Toucher pour jouer » d'au moins 48 px de haut quand tout est chargé.
- Zones sûres respectées (`env(safe-area-inset-*)`).

## 4. Implémentation
- HTML seul : reprendre `demarrage-template.html`.
- Phaser : une scène `SplashScene` avant `BootScene`, qui reproduit le même minutage avec des tweens (mot, point, anneau, texte), puis `this.scene.start('Boot')`.
- Android Kotlin : l'API SplashScreen (androidx.core:core-splashscreen) pour le lancement système sur fond noir, puis un écran Compose qui rejoue la séquence du point 2, puis l'écran de chargement du projet.

## 5. Lore du studio (à garder court)
Avant les mondes, il y avait la Veilleuse, une petite flamme qui se souvenait de tout. Chaque goutte d'Essence qui tombe de sa mèche devient un monde. Chaque jeu est une de ces gouttes : un monde fini, avec ses règles et son caractère. Le point jaune du logo est cette goutte. Chaque projet écrit ensuite SON propre lore, sans personnage ni nom existants.

## 6. Direction artistique : différente à CHAQUE projet
Le studio a une identité (l'intro, le logo, le lore), PAS un style graphique unique. Chaque projet doit avoir un look qui lui est propre et qui ne ressemble pas au précédent.

1. **Choisir une direction** dans `references/directions-artistiques.md` (14 directions très différentes) en partant du thème du projet : le sujet dicte le style, pas l'habitude. On peut en mélanger deux.
2. **Proposer 3 directions contrastées** à l'utilisateur (une ligne chacune + 5 couleurs) avant de coder, sauf s'il en a déjà imposé une.
3. **Règle anti-répétition** : comparer avec le dernier projet (demander à l'utilisateur ou lire le `DIRECTION.md` des projets existants). Au moins 4 des 7 axes doivent changer :
   formes (rond, anguleux, organique, pixel) · typographie (arrondie, condensée, serif, mono, bitmap) · palette (sombre, claire, 2 couleurs, saturée, sourde) · matière (plat, papier, grain, chrome, encre, 3D) · boutons · mise en page (cartes, grille éditoriale, plein écran, HUD) · mouvement et sons.
4. **Écrire `DIRECTION.md`** à la racine du projet : nom de la direction, 7 axes, 5 couleurs, 2 polices, un motif récurrent, un symbole. Ce fichier sert à la règle anti-répétition du projet suivant.
5. Le style « jouet » (formes rondes, contours épais, ombres à paliers, boutons en relief) n'est plus le style par défaut : c'est UNE direction parmi d'autres, à ne jamais utiliser deux projets de suite.

Constantes de qualité, quelle que soit la direction :
- Hiérarchie nette : un élément principal par écran, le reste en retrait.
- Retour visuel et sonore à chaque appui, cohérent avec la direction (un bouton papier se froisse, un bouton HUD clignote, un bouton jouet rebondit).
- Deux polices maximum, embarquées localement (fontsource via npm), dont une très lisible pour le texte.
- 5 couleurs maximum, contraste lisible (WCAG AA pour le texte).
- Icônes dessinées dans le style de la direction, jamais d'emoji dans l'interface.

## 7. Interdits (look « fait par une IA » ou « toujours pareil »)
- Dégradés violet-bleu, verre flou partout, cartes blanches arrondies identiques.
- Textes de remplissage vagues, noms génériques répétés (Aether, Nova, Lumina).
- Écrans sans hiérarchie, tout au même poids visuel.
- Illustrations de styles de trait différents dans un même jeu.
- Réutiliser par réflexe le même look d'un projet à l'autre : fond ardoise sombre + accent orange + titres arrondis + boutons 3D à ombre basse.
- Toujours la même structure d'écran (en-tête, grille de tuiles 2 colonnes, barre d'onglets en bas) quand le projet permet autre chose.

Inspirations autorisées : l'esprit d'une époque, d'un mouvement graphique ou d'un média (affiche suisse, manga, risographie, instruments de bord, jeux 8 bits…). Jamais de copie d'un personnage, d'un logo ou d'un dessin existant.