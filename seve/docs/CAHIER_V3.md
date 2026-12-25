# SÈVE 3.0 « Tous ensemble » : cahier des charges

Demande de Julien (25/12/2026) : « Fait pour y jouer en ligne et rajoute 10 nouveaux personnages et 3 mythique puissant et stylé ».

Rien de la 2.0 ne se perd : une sauvegarde 1.0 ou 2.0 s'ouvre avec tout son contenu, et tout le jeu reste jouable sans réseau. Les cahiers 1.0 et 2.0 restent valables (direction artistique, technique, contrats). Jamais d'argent, ni dans le jeu, ni pour le faire tourner.

## 1. Jouer en ligne
### Ce que le joueur voit
- Un bouton **En ligne** sur l'accueil. Quatre portes : **Partie rapide** (on cherche du monde, les places vides sont prises par des habitués), **Créer un salon** (code de 6 signes à donner à ses amis, bouton copier), **Rejoindre** (on tape le code), **Même Wi-Fi** (les salons proches s'affichent tout seuls, marche sans internet).
- **Le salon** : 6 places, chacun choisit son héros et son habillage, change de camp, se dit prêt. L'hôte choisit le mode et l'arène et lance. On voit la qualité du lien de chacun.
- **En partie** : les vrais joueurs ont une marque à côté du nom. Émotes seulement, pas de texte libre (rien à modérer). Un joueur qui décroche est remplacé par un habitué, il peut revenir dans la même partie. Si l'hôte s'en va, la partie se finit quand même.
- **Après** : résultats communs, gains normaux, « Rejouer ensemble » ramène au salon.
- Modes jouables : les six modes de combat et Nuit blanche. Pas l'Aventure.
- Honnêteté : un habitué n'est jamais présenté comme un vrai joueur. Si personne n'est là, on le dit.

### Comment ça marche
- **Simulation partagée** : chaque téléphone fait tourner le même `Combat` au pas fixe de 1/30 s. L'hôte reçoit les gestes de tous, les range par pas et les renvoie. Les habitués pensent chez l'hôte, leurs gestes voyagent comme ceux des joueurs. Le hasard vient d'une graine commune.
- **Corrections** : l'hôte envoie l'état vrai (positions, vie, sève, score, état du mode) plusieurs fois par seconde. Deux téléphones qui divergent se recollent sans saut visible.
- **Réactivité** : le héros du joueur bouge tout de suite chez lui, sans attendre l'hôte.
- **Liens**, du meilleur au plus sûr : Wi-Fi local en UDP ; internet en direct (UDP percé, adresse apprise par STUN) ; sinon relais par un courtier public gratuit. Le courtier sert aussi à se trouver. Plusieurs courtiers en secours.
- **Sûreté** : messages chiffrés avec une clé tirée du code du salon (six signes), et signés avec un secret propre à chaque paire hôte-invité : avoir le code ne permet pas de parler au nom d'un autre. Aucun texte libre ne voyage, seulement des numéros de réplique, tailles et valeurs vérifiées, aucun objet désérialisé, noms filtrés, versions identiques exigées. L'adresse IP n'est vue que par les gens du même salon.

## 2. Raretés
commun, rare, épique, légendaire, **mythique**. Un mythique ne sort que des cosses royales et de l'ambre (900), avec sa propre garantie. Carte, lumière et son d'ouverture à part. Il est un peu plus fort que les autres (55 à 60 % de victoires visés), jamais imbattable.

## 3. Héros (13 nouveaux, 29 au total)
Même squelette, mêmes noms d'animations, mêmes budgets que la 2.0.
| id | Nom | Rareté | Bête et allure | Attaque (`genre`) | Super |
|---|---|---|---|---|---|
| clapet | Clapet | rare | castor charpentier : dents énormes, queue plate en bardeau, tablier de cuir, crayon derrière l'oreille, scie circulaire en bois au poing | `scie` : une lame dentée qui file, reste à tourner sur place au bout, puis revient | Barrage : un mur de rondins sort du sol 6 s, arrête les tirs et les gens |
| zigzag | Zigzag | rare | lièvre coursier : très longues oreilles nouées en arrière, sac postal, guêtres, foulard rayé, jambes immenses | `ruade` : bond en avant et coup de pieds court, trois charges qui s'enchaînent | Express : trois ruées éclair, chacune visée sur l'adversaire le plus proche |
| musette | Musette | rare | blaireau accordéoniste : masque noir et blanc, casquette, gilet, gros accordéon feuillu qui s'étire | `note` : une onde de musique qui grossit et traverse | Grand bal : autour de lui les amis sont vifs et forts, les adversaires dansent malgré eux |
| melie | Mélie | épique | abeille apicultrice : corps rond rayé, voile de chapeau, ailes qui vibrent, enfumoir, louche à miel géante | `essaim` : trois abeilles qui cherchent leur cible et la piquent | Ruche : lance une ruche, flaque de miel qui ralentit et abeilles qui en sortent |
| bricole | Bricole | épique | raton laveur ferrailleur : lunettes à verres dépareillés, salopette, clé énorme, sac à dos à antenne et boulons | `rivet` : un boulon qui se plante et explode un peu après | Aimant : un gros aimant qui attire adversaires et sève en son centre |
| vesper | Vesper | épique | chauve-souris vampire : ailes en cape de velours, col montant, petits crocs, montre à gousset, oreilles énormes | `cri` : ultrason en cône qui traverse et lui rend de la vie | Nuée : se change en vol de chauves-souris, passe les murs et boit la vie au passage |
| nuance | Nuance | épique | caméléon peintre : yeux tournants, béret, blouse tachée, queue en spirale, palette | `langue` : coup de langue très long, attire un peu la cible | Copie : lance le super de l'adversaire le plus proche |
| rocaille | Rocaille | légendaire | tortue millénaire : un vrai jardin sur la carapace (bonsaï, cascade qui luit, petites pierres dressées), barbe de mousse, canne | `galet` : un gros rocher qui roule, traverse et ralentit en roulant | Toupie : rentre dans sa carapace, tourne, renvoie les tirs et bouscule 3 s |
| argus | Argus | légendaire | paon archer : traîne immense à ocelles lumineux, aigrette, plastron émaillé, arc en forme de lyre | `eventoeil` : cinq plumes qui s'ouvrent puis se resserrent sur la visée | La Roue : la traîne s'ouvre, éblouit ceux qui la regardent et tire un rayon par œil |
| kabuto | Kabuto | légendaire | scarabée rhinocéros samouraï : armure laquée, corne immense, élytres en plastron, nodachi | `iai` : coupe éclair en longue ligne fine, plus forte tout au bout | Mille coupes : traverse tout sur 8 m, les coupes tombent un instant après |
| ignis | Ignis | **mythique** | phénix : silhouette de feu et d'or, ailes à grandes rémiges incandescentes, longue queue de paon en flammes, masque d'or fendu, braises qui montent | `rémiges` (id `remiges`) : cinq lames de feu en éventail serré qui laissent une traînée brûlante | Renaissance : oiseau de feu géant qui traverse l'arène. **Passif** : une fois par vie longue, KO = un œuf de braise ; s'il n'est pas cassé en 2,5 s, Ignis renaît |
| abysse | Abysse | **mythique** | kraken capitaine : tête de poulpe aux motifs bioluminescents, manteau d'amiral ouvert, tricorne de corail, huit tentacules dont quatre portent le corps, lanterne d'abysse | `tentacule` : un tentacule jaillit du sol sur une ligne, soulève les touchés | Maelström : tourbillon de 4 m qui avale 3 s puis recrache |
| fenrir | Fenrir | **mythique** | loup géant spectral : pelage nuit et givre, chaînes brisées aux poignets, crinière de flammes froides violettes, runes qui luisent, lame de lune | `croc` : enchaînement de trois coups, le troisième est une grande faux de givre | Lune rouge : 6 s sous sa vraie forme, plus grand, plus rapide, chaque morsure soigne |

## 4. Contrats
### PERSOS
Contrats 1.0 et 2.0, plus : os `canon` ; clé de chaque héros dans `persos/fiches.json` ; danse `emote` ; parties lumineuses pour légendaires et mythiques (`lumiere`). Animations propres : `kabuto`, `vesper`, `rocaille`, `ignis` ont `super_boucle` et `super_fin` ; `ignis` a en plus un modèle `persos/oeuf_ignis.glb` (0,9 m, œuf de braise craquelé, clip `attente` et `eclosion`) ; `fenrir` a `tir_2` et `tir_3` ; `abysse` livre `persos/tentacule.glb` (2,6 m, clip `jaillit` de 0,9 s) ; `melie` livre `persos/abeille.glb` (0,35 m, moins de 300 triangles, clip `vol`) et `persos/ruche.glb` (0,9 m).
Un mythique est le sommet du jeu : silhouette qu'on reconnaît de loin et de dos, trois matières au moins, pièces souples, lumière qui vit, et un habillage qui change vraiment le personnage.
### SON
Suffixes habituels pour les 13 héros, `carte_mythique`, sons propres aux tirs et supers, réseau : `joueur_arrive`, `joueur_part`, `pret`, `trouve`, `cherche` (boucle discrète), `lien_perdu`. Un thème de salon `salon` d'au moins 75 s et une musique de combat `combat_f` avec sa tension.
### JEU ET RÉSEAU : chef d'orchestre
`scripts/reseau/` : `mqtt.gd` (courtier), `stun.gd`, `canal.gd` (liens, chiffrement, redondance), `salon.gd` (places, réglages, recherche), `lien.gd` (partie : gestes, pas, corrections).

## 5. Qualité
Tout ce que contrôlait la 2.0, sur 29 héros, plus :
- deux à six instances du jeu en même temps sur la machine, chacune son dossier de sauvegarde : salon, partie entière dans chaque mode, résultats identiques partout ;
- réseau abîmé exprès : 150 ms de délai, 40 ms de gigue, 8 % de pertes, coupures de 2 s ;
- départ d'un invité, retour, départ de l'hôte ;
- un téléphone volontairement décalé doit se recoller ;
- messages faux, trop longs, d'une autre version : refusés sans planter ;
- relecture contradictoire indépendante ;
- APK : viser 200 Mo.
