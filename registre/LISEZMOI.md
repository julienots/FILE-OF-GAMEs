# Le Registre — moteur SQL maison (Claude)

Base de données écrite de zéro en GDScript pour les jeux Super Essence. Tourne dans l'APK Android
et dans un export web Godot. Aucune dépendance. Validée contre SQLite par des épreuves aléatoires.

## Utilisation dans un jeu
```gdscript
const Registre = preload("res://registre/registre.gd")
var db = Registre.ouvrir("partie.reg")          # user://registre/partie.reg
if db.error != "": push_error(db.error)
db.exec("CREATE TABLE IF NOT EXISTS veilleurs (id INTEGER PRIMARY KEY, nom TEXT NOT NULL, nuits INTEGER)")
db.exec("INSERT INTO veilleurs (nom, nuits) VALUES (?, ?)", ["Odile", 3])   # paramètres « ? »
var lignes: Array = db.query("SELECT nom FROM veilleurs WHERE nuits > ?", [2])  # [{"nom": "Odile"}]
db.exec("BEGIN"); ...; db.exec("COMMIT")         # plusieurs écritures atomiques
db.exec("PRAGMA user_version = 2")               # version de format de sauvegarde
db.close()
```
`exec()` renvoie `{ok, error, columns, rows, changes, plan, pages}`. Hors `BEGIN`, chaque instruction est
atomique et durable. Dans une transaction, une instruction en erreur est annulée seule.

## Architecture
| Fichier | Rôle |
|---|---|
| `valeur.gd` | valeurs (NULL, INTEGER 64 bits, REAL, TEXT), comparaisons exactes entier/réel, affinités, texte des réels comme SQLite, encodage binaire |
| `disque.gd` | `Fichiers` (user://) et `Memoire` (tests, coupure de courant simulée avec écritures déchirées) |
| `pages.gd` | pages de 4096 octets, cache, journal d'annulation avec empreinte SHA-256, points de reprise par instruction |
| `arbre.gd` | B+tree (tables : clé rowid ; index : valeurs + rowid), division par octets, racine fixe, vérification de structure |
| `sql.gd` | analyse lexicale et syntaxique, précédence de SQLite |
| `registre.gd` | catalogue, contraintes, planificateur (rowid / index, égalité et plages), exécution, agrégats |
| `epreuves.gd` | épreuves différentielles et de plantage (CI et écran Épreuves) |
| `oracle/generer.py` | générateur de scénarios aléatoires exécutés dans SQLite (résultats attendus) |
| `console.gd` | écran Console / Tables / Épreuves, ouvert par le bouton REGISTRE de l'écran de chargement |

### Format du fichier
Page 1 : en-tête (`REGISTRE v1`, taille de page, nombre de pages, format, compteur de modifications, `user_version`).
Page 2 : racine du catalogue (nom → genre, table, page racine, définition). Chaque table et chaque index est un B+tree.

### Reprise après plantage
Écritures différées jusqu'au COMMIT, puis : (1) journal des images d'origine + SHA-256, synchronisé ;
(2) pages modifiées écrites dans la base, synchronisée ; (3) suppression du journal = validation.
À l'ouverture, un journal valide est rejoué (retour à l'état d'avant) ; un journal déchiré est ignoré.

## SQL pris en charge (v1)
`CREATE TABLE [IF NOT EXISTS]` (types, `INTEGER PRIMARY KEY` = rowid, autre `PRIMARY KEY` = index unique,
`NOT NULL`), `CREATE [UNIQUE] INDEX`, `DROP TABLE/INDEX`, `INSERT … VALUES` (plusieurs lignes),
`SELECT [DISTINCT] … FROM … WHERE … GROUP BY … HAVING … ORDER BY … LIMIT … OFFSET`, `UPDATE`, `DELETE`,
`BEGIN/COMMIT/ROLLBACK`, `PRAGMA user_version | integrity_check | page_count`.
Expressions : arithmétique, comparaisons, `AND/OR/NOT`, `IS [NOT] NULL`, `[NOT] BETWEEN`, `[NOT] IN (liste)`,
`[NOT] LIKE`, `||`, `CASE`, paramètres `?`. Fonctions : abs, length, lower, upper, typeof, coalesce, ifnull,
nullif, min/max, substr, trim, round, replace, instr, random ; agrégats count, sum, total, avg, min, max,
group_concat, `DISTINCT` dans un agrégat.

## Limites connues (v1)
- Pas de jointure, sous-requête, vue, déclencheur, `ALTER TABLE`, BLOB, `CAST`, `DEFAULT`.
- Pages libérées non réutilisées (pas de liste libre ni de VACUUM) ; les feuilles vides restent en place.
- Une ligne fait au plus 1200 octets (pas de pages de débordement).
- Toute la requête est matérialisée en mémoire : pensé pour des sauvegardes de jeu (milliers de lignes).
- `flush()` de Godot ne garantit pas un vrai fsync matériel sur Android : la reprise est prouvée sur coupure
  simulée et sur vrais fichiers en CI, pas sur un téléphone débranché.
- `round()` n'imite pas exactement l'arrondi de SQLite (hors épreuves).

## Tests
```
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/claude/registre_test.gd       # unitaires, fichiers, 300 coupures
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/claude/registre_diff_test.gd  # contre SQLite
python3 registre/oracle/generer.py --graine 7 --scenarios 40 --pas 200 --sortie /tmp/cas.json
REGISTRE_CASES=/tmp/cas.json godot --headless -s tests/claude/registre_diff_test.gd
```
