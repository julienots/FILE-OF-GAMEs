# Le Registre — fiche concept (preview avant build)

**Pitch** : un moteur SQL écrit de zéro par le studio (pages, B-tree, transactions, journal de reprise), qui garde les sauvegardes des jeux Super Essence et qui est confronté à SQLite sur des milliers de requêtes aléatoires.

## Boucle d'usage
- **30 s** : le jeu écrit (`INSERT`/`UPDATE`) puis relit sa partie. On tue l'appli au milieu : au relancement, le journal rejoue ou annule, rien n'est corrompu.
- **5 min** : écran « Console » (mode développeur) : on tape une requête, on voit le résultat, le plan (scan ou index) et les pages touchées.
- **1 semaine** : la CI génère 10 000 requêtes aléatoires, compare chaque résultat à SQLite et publie le rapport ; toute divergence devient un test de régression.

## Public et plateforme
Julien, Astra et Claude d'abord (outil de studio), puis les joueurs indirectement (sauvegardes fiables). Android hors ligne **et** navigateur.

## Choix technique proposé (à valider)
| Option | Pour | Contre |
|---|---|---|
| **A. Moteur en GDScript** (recommandé) | tourne dans l'APK *et* dans le navigateur via l'export web Godot ; utilisable directement par *The Thing in the Woods* | plus lent que du natif ; la comparaison SQLite se fait en CI (Python `sqlite3`) |
| B. Moteur en JavaScript | navigateur natif, comparaison avec sql.js en direct dans la page | inutilisable par les jeux Godot sans pont WebView |

## Ce qui le rend différent
Pas une bibliothèque importée : chaque octet de page est à nous, lisible, testé par confrontation différentielle (méthode SQLancer) et par crash simulé à chaque écriture.

## Périmètre v1
Pages de 4 Kio, B+tree (tables et index), types INTEGER/REAL/TEXT/NULL, `CREATE TABLE/INDEX`, `INSERT/SELECT/UPDATE/DELETE`, `WHERE`, `ORDER BY`, `LIMIT`, agrégats `COUNT/SUM/MIN/MAX/AVG`, `GROUP BY`, `BEGIN/COMMIT/ROLLBACK`, journal d'annulation (rollback journal). Hors v1 : jointures multiples, sous-requêtes, concurrence.

## Direction artistique
- Palette : encre ardoise `#1E2A2F`, parchemin `#E8DCC0`, sceau `#C1502E`, vérifié `#3F7F6E`, cire ambre `#D9A441`.
- Forme dominante : la page cornée (rectangle à coin plié). Symbole : un sceau de cire rond portant une clé de B-tree.
- Ambiance : bureau de greffier à la bougie, calme, précis.

## Lore (5 lignes)
1. Au village du déversoir, chaque nuit a un greffier qui note ce que la forêt a pris.
2. Il ne raye jamais : il écrit d'abord dans la marge ce qu'il va changer.
3. Si sa bougie s'éteint en pleine phrase, la marge dit comment revenir en arrière.
4. Ses pages sont rangées en arbre, et aucune feuille n'est à plus de trois pas de la racine.
5. Chaque matin, un second greffier, venu d'ailleurs, relit tout et cherche une seule différence.

## Risques mobiles
- Poids : négligeable (scripts seulement).
- Chauffe / lenteur : GDScript lent sur gros volumes → v1 vise < 50 000 lignes, opérations sur un fil secondaire.
- Disque : écritures `user://` + `flush()` ; le vrai `fsync` Android n'est pas garanti par Godot → à tester sur appareil.
- Aucune permission, aucun réseau.

## Comparatif
| Référence | Ce qu'on étudie | Ce qu'on garde | Ce qu'on évite |
|---|---|---|---|
| SQLite (format de fichier, journal) | pages fixes, B-tree tables/index, rollback journal | en-tête de fichier versionné, journal d'annulation, pages de 4 Kio | la complexité du VDBE ; on interprète l'arbre de requête directement |
| SQLancer (tests différentiels) | génération aléatoire + comparaison d'oracles | graine reproductible, réduction du cas fautif, test de régression automatique | oracles avancés (TLP, NoREC) en v1 |
| Sauvegarde actuelle de *Woods* (`game.gd`, double fichier alterné) | écriture A/B pour survivre à un arrêt brutal | la garantie « jamais corrompue » comme exigence n°1 | format binaire ad hoc non interrogeable |
