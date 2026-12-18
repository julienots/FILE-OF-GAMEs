# BRUME 1.1 « Les Profondeurs » — Cahier des charges

Demande du développeur : encore plus réaliste ; un calamar géant qui nous chasse dans l'eau, des requins
et d'autres créatures ; un vrai lore « chill » ; acheter de nouveaux bateaux, y compris de guerre ;
tout améliorer progressivement (progression au fur et à mesure).

## 1. Boucle de jeu
Naviguer → gagner des **couronnes** (monnaie de Vesper) → acheter/réparer/améliorer au **chantier** →
aller plus loin, dans les zones dangereuses (Brume, eaux profondes, nuit) → plus de couronnes.
L'histoire des phares reste la colonne vertébrale ; chaque phare rallumé rend sa région plus sûre.

Sources de couronnes (toutes testables, sans hasard bloquant) :
| Source | Gain | Où |
|---|---|---|
| Caisses à la dérive (cargaison perdue) | 25–60 | partout, réapparaissent, plus en Brume |
| Bancs de poissons (oiseaux qui tournent) | 15–40 par prise, rester lent dans le banc 4 s | près des côtes |
| Phare rallumé | 150 (+300 pour l'Œil) | phares |
| Bouteille trouvée | 30 | bouteilles |
| Requin vaincu (bateau armé) | 80 | zones à requins |
| Calamar géant repoussé | 600 (puis 250) | eaux profondes / Brume |
| Épave fouillée | 120, une fois chacune | 4 épaves |

## 2. Flotte (chantier d'Ysolde, port de Vesper ; achat = le bateau actif change)
Toutes les coques dérivent de l'enveloppe du skiff, mises à l'échelle (sx, sy, sz) : la flottabilité,
le masque d'eau, l'écume de coque et les collisions restent exacts.
| Bateau | Type | Échelle (l,h,L) | Long. | Vitesse max | Coque PV | Arme | Prix |
|---|---|---|---|---|---|---|---|
| La Sterne | skiff à clins, hors-bord | 1,1,1 | 5,1 m | 1× | 100 | aucune (fusée éclairante) | départ |
| Le Goéland | vedette rapide en bois verni, petite cabine | 1.1,1.1,1.35 | 6,9 m | 1.35× | 140 | fusée | 450 |
| Le Dogue | patrouilleur blindé acier, harpon-canon à la proue | 1.35,1.3,1.6 | 8,2 m | 1.15× | 260 | harpon | 1400 |
| La Vigie | canonnière garde-côte, timonerie ouverte, canon de pont + harpon | 1.6,1.45,2.0 | 10,2 m | 1.25× | 420 | canon + harpon | 3200 |
Le marin reste visible à la barre sur tous les bateaux (poste de barre ouvert).

Améliorations (par bateau, 3 niveaux chacune, prix croissants) : **Moteur** (+12 % poussée/niv),
**Coque** (+25 % PV/niv), **Arme** (+30 % dégâts, cadence/niv ; fusées : +1 charge), **Projecteur** (portée lumière nuit).
Réparation de coque au port : 1 couronne / PV.

## 3. Créatures
- **Requins (requin-taupe du Nord, ~3,5 m)** : 2–4 par zone à requins (récifs, Brume, nuit). Patrouillent
  (aileron visible, sillage), repèrent le bateau à 60 m, encerclent puis chargent : coup de coque (8–14 PV,
  secousse, gerbe). Fuient après 2–3 attaques ou si touchés. Corps animé (ondulation de la colonne, queue,
  mâchoire qui s'ouvre à l'attaque), plongent et refont surface.
- **Le calamar géant — « la Mère-Encre »** : chasse en eaux profondes, loin des phares allumés, surtout la nuit
  ou en Brume. Approche sous l'eau (ombre géante + bulles + grondement), surgit, poursuit le bateau, lance des
  tentacules qui frappent la coque (15–25 PV) ou agrippent (le bateau ralentit et tangue ; mettre plein gaz +
  tourner pour s'arracher). Jet d'encre noire dans l'eau en fuite. Repoussée par les dégâts (harpon/canon) ou
  par la lumière d'un phare allumé (elle ne franchit pas son rayon) ; abandonne si on rentre au port.
  8 bras + 2 longues tentacules animés procéduralement (chaînes d'os, ondulation, ciblage du bateau).
- **Ambiance (inoffensifs)** : globicéphales/marsouins qui accompagnent l'étrave de jour, méduses
  luminescentes la nuit.

Naufrage : PV à 0 → fondu, Mara est ramenée au dernier port, perd 20 % de ses couronnes, coque réparée à 30 %.

## 4. Combat (tactile)
Bouton **Tirer** contextuel (apparaît si une créature est dans l'arc de l'arme et à portée).
Visée assistée : la tourelle suit la cible la plus proche dans l'arc ; harpon (projectile balistique, 40 m),
canon (obus, 90 m, gerbe d'eau énorme, recul, fumée). Fusée éclairante (Sterne/Goéland) : effraie les
requins 20 s, éloigne la Mère-Encre 8 s. Rechargement visible (anneau sur le bouton).

## 5. Lore « chill » (ajouts, sans casser l'histoire des phares)
Vesper vit au rythme des marées : le port, la charpentière **Ysolde** (chantier, bateaux, blagues sèches),
**le vieux Brann** (pêcheur, raconte les créatures), la cantine de Kerhaven. Ton apaisé : on pêche, on
récupère des caisses, on regarde le coucher de soleil. Les créatures sont « les choses que la Brume a
réveillées » ; la Mère-Encre est la plus vieille, elle garde l'Œil. Quand l'Œil est rallumé, elle se calme
et ne chasse plus que la nuit en Brume résiduelle (le jeu continue après la fin, en mode libre).
Nouvelles lignes de dialogue : arrivée au chantier, premier achat, premier requin, première rencontre
avec la Mère-Encre, naufrage, chaque nouveau bateau. Journal : onglet « Bestiaire ».

## 6. Interface
HUD : compteur de couronnes, barre de coque (PV), bouton Tirer/Fusée avec rechargement, alerte
« Quelque chose sous la coque… » (vibration). Chantier : écran plein avec cartes des bateaux (aperçu,
stats en barres, prix, Acheter/Choisir), améliorations, réparer. Tout lisible au pouce.

## 7. Réalisme / technique
- Modèles bateaux et créatures construits sous Blender (bpy), textures PBR bakées, exportés en glb.
- Créatures : skinning + animation procédurale dans Godot ; interaction eau (éclaboussures, sillage,
  écume quand elles crèvent la surface), ombre sous l'eau.
- Perf : créatures limitées (≤ 4 requins + 1 calamar actifs), LOD/visibilité, rien à plus de 250 m.
- Sauvegarde v2 compatible v1 (migration) : couronnes, bateaux possédés, bateau actif, niveaux, PV,
  épaves fouillées, bestiaire.

## 8. Tests (obligatoires avant livraison)
- Headless : économie (gains, achats refusés si fonds insuffisants, pas de solde négatif), migration
  sauvegarde v1→v2, sauvegarde hostile (valeurs absurdes bornées), stats de chaque bateau (flottabilité
  stable 5 min tempête pour chaque échelle), IA requin/calamar (pas de NaN, restent dans l'eau, ne
  traversent pas les îles, abandonnent au port), dégâts/naufrage/respawn, projectiles.
- Rendu (lavapipe) : autoplay complet + captures de chaque bateau, requin, calamar, chantier ; zéro
  SCRIPT/SHADER ERROR. Bench perf avec créatures actives.
