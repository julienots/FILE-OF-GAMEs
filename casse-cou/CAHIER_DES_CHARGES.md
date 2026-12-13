# CASSE-COU · Cahier des charges

Bac à sable physique pour mobile : un héros volant à super-pouvoirs dont le corps est un **ragdoll actif**. Il vole, frappe, lance et se crashe. À chaque gros choc, le jeu passe tout seul au **ralenti**, le corps encaisse de façon réaliste, puis le héros **se relève tout seul**.

Référence envoyée par le développeur : un reel de prototype Unreal (« Mostly Ouch — Active Ragdoll, Auto Slow-mo, Auto recovery »). On reprend ces **mécaniques** et ce ressenti. Le héros, le décor, le nom et les visuels sont originaux.

## 1. Boucle de jeu

1. Décoller d'une falaise, prendre de la vitesse, raser les arbres.
2. Percuter un rocher, le sol ou un mannequin → bascule en ragdoll, ralenti automatique, caméra qui se rapproche, son étouffé.
3. Le corps roule, rebondit et se protège avec les bras (muscles actifs), puis s'arrête.
4. Relevé animé : sur le ventre, appui sur les bras ; sur le dos, roulade et relevé ; à genoux puis debout.
5. On recommence, on teste les pouvoirs sur les mannequins et les objets.

Pas de sang, pas de mort : c'est burlesque (« Aïe ! »), comme un cascadeur.

## 2. Plateforme

| Point | Choix |
|---|---|
| Cible | Android milieu de gamme (Chrome), paysage. Fonctionne aussi au clavier et à la souris sur PC. |
| Techno | HTML5, Three.js r187 et Rapier 0.21 (physique WASM) embarqués dans `vendor/`. Fonctionne hors ligne, sans CDN. |
| Performance | 60 i/s visés, physique à pas fixe de 1/60 s, qualité adaptative et réglage Bas / Moyen / Haut. |
| Sauvegarde | `localStorage` pour les réglages, les records et les défis. |
| Isolement | Dossier `casse-cou/` avec `.gdignore`, sans impact sur le projet Godot du dépôt. |

## 3. Monde (pas de ville)

Une vallée sauvage d'environ 600 × 600 m :
- collines douces, falaises, un pic rocheux pour plonger, un lac peu profond avec plage ;
- forêts de pins et de feuillus qui ondulent au vent, herbe animée près du joueur, rochers et éboulis ;
- terrain de jeu : tour de guet en bois, rampes, piles de caisses, tonneaux, rondins, quilles géantes, rochers qui roulent ;
- heure dorée, brume de vallée, nuages, oiseaux, poussière dans la lumière.

## 4. Le héros

- Corps en 11 segments (bassin, torse, tête, bras, avant-bras, cuisses, tibias) avec costume, emblème lumineux et cape en tissu simulé.
- **Mode animé** : animation procédurale complète (repos qui respire, marche, course, sprint, saut, chute, vol stationnaire, vol rapide, atterrissage, coups, lancer), plus l'inclinaison dans les virages.
- **Mode ragdoll actif** : corps physique Rapier dont les muscles (couple PD vers une pose de protection) gardent une tenue crédible. Articulations limitées : genoux, coudes, cou, épaules, hanches.
- **Transitions** : la bascule animé → ragdoll garde la vitesse de chaque membre. Le retour ragdoll → animé se fait par un relevé qui part de la pose exacte au sol.

## 5. Déclencheurs de ragdoll

- Impact en vol ou en chute au-dessus d'un seuil (sol, rocher, arbre, structure).
- Coup ou objet reçu, onde de choc proche, explosion de tonneau.
- Bouton « Lâcher » : le héros se laisse tomber volontairement.
- **Sous le seuil**, le héros encaisse debout : buste qui part en arrière ou sur le côté, bras qui moulinent, genoux qui plient, petit recul et « aïe » léger. C'est la partie « active » du ragdoll actif.
- Le **ralenti automatique** se déclenche selon la violence du choc (0,2× pendant environ 0,8 s, puis retour progressif). Un bouton permet aussi un ralenti manuel.

## 6. Pouvoirs

| Pouvoir | Effet |
|---|---|
| Vol | Double saut ou bouton Vol ; le joystick pousse dans l'axe caméra ; turbo avec traînée et bang. |
| Super-saut | Saut chargé jusqu'à 40 m. |
| Coup | Combo de poings ; les mannequins et objets sont projetés. |
| Onde de choc | Frappe au sol ou piqué depuis le ciel : souffle radial, poussière, mannequins au tapis. |
| Télékinésie | Attrape l'objet ou le mannequin visé, le fait flotter, le lance. |
| Rayon | Rayon d'énergie qui repousse tout ce qu'il touche. |

Barre d'énergie qui se recharge.

## 7. Mannequins

Des mannequins d'entraînement avec le même ragdoll actif : ils se promènent, réagissent, volent, se relèvent en grognant. Ils servent de cibles et de compteurs (« Aïe » cumulés).

## 8. Son (synthèse Web Audio, sans fichier)

Vent selon la vitesse, souffle de décollage, bang, impacts graves et secs selon la force, craquements de bois, éclaboussures, grognements « aïe » synthétisés, oiseaux, nappe musicale. Le ralenti filtre et ralentit les sons. Bouton muet.

## 9. Interface

- Écran titre, Jouer, Réglages (qualité, sensibilité, inversion Y, son, vibrations), Commandes, Pause.
- HUD : énergie, vitesse, altitude, compteur « AÏE », record du plus gros choc, défis.
- Tactile : joystick à gauche, caméra en glissant à droite, boutons Saut/Vol, Descendre, Coup, Onde, Télékinésie, Rayon, Turbo, Ralenti, Lâcher.
- Clavier : ZQSD/WASD, souris, Espace, Ctrl, clic gauche (coup), clic droit (télékinésie), F (onde), R (rayon), Maj (turbo), T (ralenti), G (lâcher), Échap.

## 10. Défis

Plus gros choc (km/h) · 3 rebonds sur un seul crash · Atteindre 200 m d'altitude · Faire tomber les 10 quilles · Projeter 20 mannequins · Atterrir dans le lac depuis 100 m · Faire 1 km de vol en rase-mottes.

## 11. Qualité et tests

- Aucune erreur dans la console. Reprise propre après une mise en arrière-plan. Perte de contexte WebGL gérée.
- Le ragdoll ne doit jamais exploser, traverser le sol ni rester bloqué : temps maximal au sol, puis téléportation de secours.
- Test Playwright `tests/claude/casse_cou_smoke.mjs` : démarrage, vol, crash, ralenti, relevé, captures, zéro erreur.
- Moins de 120 appels de rendu par image.

## 12. Hors périmètre de cette version

Multijoueur, achats, histoire. Modèles importés : le héros est procédural, ce qui le garde léger et parfaitement aligné sur le ragdoll.
