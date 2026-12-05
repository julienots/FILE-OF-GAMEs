# Fiche concept — THE THING IN THE WOODS
*Skill `preview-avant-build`, étapes 1 et 2. Statut : **EN ATTENTE DE VALIDATION (Julien)**.*

## Pitch
Tu es la Chose des bois de Vaulsombre : le jour tu marches parmi les villageois sous forme humaine pour apprendre leurs peurs, la nuit tu deviens la créature et tu fais vivre au village la plus longue nuit de son histoire — sans jamais toucher personne.

## Boucle de jeu
- **30 secondes** : repérer un habitant, choisir un pouvoir adapté à sa phobie (lumières qui s'éteignent, murmures, objet qui flotte, apparition), déclencher, regarder sa réaction (fuite, cri, évanouissement comique, prière), récolter l'**Effroi**. Ne pas rester trop longtemps dans sa lumière : le Chasseur patrouille.
- **5 minutes** : une nuit = un objectif (mission principale ou secondaire). Les rumeurs se propagent le lendemain : ceux qui ont entendu l'histoire ont déjà peur. Retour au repaire avant l'aube.
- **1 semaine** : arbre de compétences (pouvoirs, transformations, apparences), repaire personnalisé, 6 fragments de mémoire cachés, 3 fins (Exode, Légende, Retour), mode bac à sable.

## Public et plateforme
Ados/adultes (12+ : peur atmosphérique, humour, aucun gore). Android hors ligne, paysage, sessions de 5 à 30 min. Jouable aussi au navigateur (tests, démo).

## Ce qui le différencie
- On ne tue pas : on **raconte une histoire au village**. La peur est une simulation (peur individuelle, mémoire, habituation, rumeurs, réactions collectives).
- Double vie jour/nuit : l'enquête humaine rend la créature plus efficace (connaître une phobie double l'effet).
- Risque/récompense : se montrer rapporte gros mais rend le village courageux (veilles, battues, lampes allumées toute la nuit).
- Les habitants changent vraiment : couvre-feu, fenêtres barricadées, départs, autel offert à la Chose.

## Direction artistique — 3 propositions contrastées
*Catalogue `splash-super-essence/references/directions-artistiques.md`. Le monde 3D reste atmosphérique (brume, lune, lanternes) ; la direction pilote l'interface, la palette d'éclairage, les icônes et les cinématiques.*

| | A. Gravure folklorique (Manga/encre × Aquarelle) | B. Théâtre d'ombres en papier (Papier découpé) | C. Risographie nocturne (Risographie 2 couleurs) |
|---|---|---|---|
| Ambiance | Livre de contes ancien imprimé à l'encre, hachures, tache de sang-de-bœuf pour l'alerte | Silhouettes découpées, couches de carton éclairées par derrière, comme un spectacle de veillée | Affiche de cinéma bis imprimée en 2 encres décalées, grain, trames |
| 5 couleurs | `#0E1110` encre · `#E8E1CF` vélin · `#8C1C13` sang-de-bœuf · `#4F6B5A` lichen · `#C9A25A` lanterne | `#14100D` nuit · `#3A2A20` carton · `#D98E32` feu de veillée · `#E9D9B8` papier huilé · `#5E7C8A` brume | `#101820` encre nuit · `#2EC4B6` sarcelle · `#FF5F1F` orange sodium · `#EDE6D6` papier · `#6B5B95` violet passé (accent unique, pas de dégradé) |
| Forme dominante | Cadres gravés, coins rognés, bords irréguliers | Formes découpées, bords dentelés, superpositions | Aplats bruts, superposition décalée de 2 px |
| Typographie | IM Fell English (titres) + Atkinson Hyperlegible | Fraunces 800 + Nunito Sans | Archivo Black + IBM Plex Sans |
| Boutons | Cachet d'encre qui s'imprime à l'appui | Étiquette de carton qui se soulève | Aplat dont la 2e couche se recale à l'appui |
| Symbole | Deux yeux en amande dans une couronne de ronces | Ombre d'une main aux doigts trop longs | Lune barrée de trois griffures |
| Sons UI | Plume qui gratte, tampon | Papier froissé, souffle de bougie | Clic de tampon, bourdonnement de néon |

**Recommandation de Claude : A (Gravure folklorique)** — c'est la plus lisible au soleil sur un petit écran (vélin clair sur encre), elle colle au registre « légende de village » et contraste fortement avec le style « jouet » historique du studio.
*Règle anti-répétition : je ne connais pas la direction du projet précédent → à confirmer par Julien.*

## Lore (5 lignes)
Vaulsombre est un village de schiste bâti au bord de l'Étang Noir, au cœur de la forêt de la Grève-aux-Loups.
Il y a quarante ans, le jeune bûcheron Élian Varenne a disparu sous le vieux chêne foudroyé ; on n'a retrouvé que sa hache.
Depuis, les habitants ont oublié la forêt : on coupe, on clôture, on ne laisse plus d'offrandes à la lisière.
La forêt s'éveille dans un corps fait d'écorce, de cornes et d'yeux d'ambre — et ce corps a les souvenirs d'Élian.
Effrayer le village, c'est l'obliger à se souvenir ; reste à savoir ce que tu feras de cette peur.

## Risques techniques mobile
| Risque | Mesure |
|---|---|
| Moteur : Godot/Unity non téléchargeables depuis l'environnement cloud (hôtes bloqués) | Three.js (WebGL2) + coque Android WebView native, APK compilé sans Gradle (déjà prouvé). Décision DEC-001, contestable. |
| Performances WebView vs natif | 4 niveaux de qualité, résolution dynamique, instanciation, LOD, IA à fréquence réduite au loin, 1 seule lumière avec ombre |
| Chauffe/batterie | Plafond 30/60 FPS, pause du rendu en arrière-plan |
| Poids APK | Modèles et textures générés procéduralement, sons synthétisés (Web Audio) → APK visé < 15 Mo |
| Permissions | Aucune (pas de réseau, pas de stockage externe ; sauvegarde locale) |
| Assets 3D « vrais modèles » | Modélisation procédurale détaillée (géométries fusionnées, pas de cubes nus) ; modèles glTF sous licence CC0 ajoutables plus tard |

## Comparatif (étape 2)
| Référence | Ce qu'on étudie | Ce qu'on garde | Ce qu'on évite |
|---|---|---|---|
| **Ghost Master** (2003) | Effrayer des habitants avec des pouvoirs ; la peur rapporte une ressource qui finance des pouvoirs plus forts | Petites peurs → ressource → grosses peurs ; trop effrayer fait fuir les cibles (risque/récompense) | Contrôles lourds de jeu de gestion, stratégie réduite au timing (critiqué) |
| **Carrion** (2020) | Fantasme « je suis le monstre », déplacements organiques | Puissance ressentie de la créature, animations organiques, retours en flash-back humains | Répétitivité et absence d'horreur réelle (critiquées) ; flash-backs qui cassent le rythme |
| **Untitled Goose Game** (2019) | Habitants à routines, liste d'objectifs, humour | Routines horlogères perturbables, objectifs lisibles, ton espiègle, réactions comiques | Durée très courte ; pas de conséquences durables (chez nous le village évolue) |

Sources : [GameSpot — Ghost Master](https://www.gamespot.com/reviews/ghost-master-review/1900-6074005/), [Gameslikefinder — Ghost Master](https://gameslikefinder.com/review/ghost-master/), [PC Gamer — Carrion](https://www.pcgamer.com/carrion-review), [GameSpot — Carrion](https://Gamespot.com/reviews/carrion-review/1900-6417515/), [PC Gamer — Untitled Goose Game](https://www.pcgamer.com/untitled-goose-game-review/), [GDC Vault — Untitled Goose Game narrative review](https://media.gdcvault.com/gdc2020/GameNarrativeReview/MaryArroz-UntitledGooseGame-paper.pdf).
