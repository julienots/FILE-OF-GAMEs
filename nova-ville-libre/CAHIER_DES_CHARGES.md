# NOVA — Ville Libre · Cahier des charges

Jeu bac à sable super-héros pour mobile (Android, navigateur, hors ligne).
Demande du développeur : un bac à sable « ultra animé », super-pouvoirs et vol, dans l'esprit du reel Instagram envoyé.

> Le reel n'a pas pu être lu depuis la session (Instagram bloqué par le réseau). Le jeu reprend donc le **genre** et les **mécaniques** (ville ouverte, vol libre, pouvoirs, destruction légère) avec un héros, une ville et une identité visuelle originaux. On ne recopie pas le nom, les personnages ou les décors d'un jeu existant.

## 1. Vision

Trente secondes après le lancement, le joueur décolle d'un toit, fend les nuages, pique sur une avenue, atterrit en cratère et envoie valser des voitures d'une onde de choc. Pas d'objectif imposé : la ville est un terrain de jeu. Des défis facultatifs donnent une raison de revenir.

Références de ressenti (pas de copie) : la sensation de vol des jeux de super-héros en monde ouvert, la lisibilité d'un jeu mobile, une lumière de fin d'après-midi « cinéma ».

## 2. Plateforme et contraintes

| Point | Choix |
|---|---|
| Cible | Téléphone Android milieu de gamme, Chrome. Marche aussi sur PC (clavier + souris). |
| Techno | HTML5 + Three.js r187 embarqué dans `vendor/` (aucun CDN, aucun réseau requis). |
| Performance | 60 i/s visé, qualité adaptative automatique, réglage Bas / Moyen / Haut. |
| Orientation | Paysage (un message invite à tourner le téléphone en portrait). |
| Sauvegarde | `localStorage` : réglages, statistiques, défis réussis. |
| Isolement | Dossier `nova-ville-libre/` avec `.gdignore` : n'interfère pas avec le projet Godot du dépôt. |

## 3. Direction artistique

- Ambiance : métropole côtière au soleil couchant, cycle jour/nuit complet.
- Palette : ambre `#ffb36b` (soleil), bleu ardoise `#2b3a55` (ombres), cyan énergie `#5ff0ff` (pouvoirs), corail `#ff5a4e` (cape et danger), béton chaud `#c9bfb2`, nuit `#0b1022`.
- Lumière : soleil chaud bas contre ciel bleuté, brume atmosphérique qui désature le lointain, bloom sur les émissifs (fenêtres la nuit, rayon, phares).
- Silhouettes variées : tours à gradins, tours rondes, toits équipés (antennes, châteaux d'eau, clim), parcs arborés, baie avec eau animée et montagnes au loin. Éviter le « tout en cubes ».

## 4. Héros

- Personnage procédural articulé (bassin, torse, tête, bras et jambes à deux segments, mains, pieds) avec costume, emblème lumineux et **cape simulée** (tissu verlet réagissant à la vitesse et au vent).
- Animation procédurale avec mélange continu de poses : respiration au repos, marche, course, super-vitesse, saut, chute, vol stationnaire, vol plané, vol rapide (poing en avant), atterrissage lourd, lancer, tir.
- Inclinaison dans les virages, regard qui suit la caméra.

## 5. Déplacements

| Mode | Comportement |
|---|---|
| Sol | Marche / course au joystick, accélération et inertie. |
| Super-vitesse | Bouton bascule : course à 45 m/s, images rémanentes, poussière, champ de vision élargi. |
| Saut | Saut de 12 m, super-saut chargé si on garde le bouton. |
| Vol | Double saut ou bouton Vol. Le joystick pousse dans la direction de la caméra (y compris vers le haut ou le bas). Monter / descendre par boutons. |
| Turbo de vol | En vol, Vitesse = 120 m/s avec onde de franchissement du mur du son. |
| Atterrissage | Au-dessus d'une certaine vitesse : cratère, onde de choc, secousse caméra. |

Collisions avec les bâtiments (le héros glisse le long des façades), sol, limites de la carte (mer : on peut voler dessus, pas de sortie infinie).

## 6. Pouvoirs (barre d'énergie qui se recharge)

1. **Rayon d'énergie** : maintenu, vise le centre de l'écran. Étincelles et brûlures sur les façades, les voitures explosent et s'envolent.
2. **Onde de choc** : au sol, frappe qui repousse tout dans un rayon ; depuis les airs, piqué puis impact géant.
3. **Saisir / lancer** : attrape la voiture la plus proche, la porte au-dessus de la tête, la lance vers la visée.
4. **Super-vitesse** (voir déplacements).
5. **Vol**.

## 7. Monde vivant

- Ville procédurale reproductible (graine fixe) : grille d'îlots, avenues, trottoirs, passages piétons, lampadaires, arbres, parcs.
- Circulation : voitures qui suivent les voies, ralentissent, fuient. Touchées : vol balistique, rotation, rebonds, carcasse brûlée qui fume puis réapparition plus tard.
- Piétons qui marchent et s'enfuient en panique près du danger (aucune violence graphique : ils tombent, se relèvent).
- Débris, poussière, fumée, étincelles, marques au sol.
- Cycle jour/nuit : fenêtres qui s'allument, lampadaires, phares, étoiles.
- Nuages traversables en vol.

## 8. Son (synthèse Web Audio, sans fichier)

Vent qui monte avec la vitesse, souffle de décollage, bang supersonique, bourdonnement du rayon, explosions, impacts, pas, rumeur de la ville, nappe musicale douce. Bouton muet.

## 9. Interface

- Écran titre animé (ville en fond), Jouer, Réglages (qualité, sensibilité caméra, inversion, son), Commandes.
- HUD : énergie, vitesse, altitude, défis, pause.
- Commandes tactiles : joystick dynamique à gauche, glisser à droite pour la caméra, boutons Saut/Vol, Monter, Descendre, Rayon, Onde, Saisir, Vitesse.
- Clavier : ZQSD/WASD, souris (clic droit ou glisser), Espace saut/vol, Ctrl/C descendre, Maj vitesse, clic gauche rayon, E saisir/lancer, F onde, Échap pause.

## 10. Défis facultatifs

Voler 5 km · Atteindre 300 m d'altitude · Franchir le mur du son · Lancer 10 voitures · Atterrissage de 80 m/s · Toucher 25 cibles au rayon · Courir 2 km en super-vitesse.

## 11. Qualité attendue et tests

- Aucune erreur console, aucun écran figé, retour au jeu après mise en arrière-plan, perte de contexte WebGL gérée.
- Test automatisé (Playwright, `tests/claude/nova_smoke.mjs`) : chargement, démarrage, vol, pouvoirs, captures téléphone, absence d'erreur.
- Nombre d'appels de rendu < 120 par image.

## 12. Hors périmètre de cette version

Multijoueur, achats, histoire scénarisée complète, effondrement total de bâtiments, modèles 3D externes (le héros et la ville sont procéduraux pour rester légers et hors ligne).
