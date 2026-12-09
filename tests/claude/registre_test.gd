extends SceneTree
## Le Registre (Claude) : tests unitaires, persistance sur vrais fichiers et reprise après plantage.
## XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/claude/registre_test.gd
const R = preload("res://registre/registre.gd")
const E = preload("res://registre/epreuves.gd")
const Disque = preload("res://registre/disque.gd")
const CRASH_RUNS := 300

var failures := 0
var checks := 0

## Fichiers réels avec coupure de courant après n écritures (le reste est perdu).
class Coupe extends Disque.Fichiers:
	var budget := -1
	func _init(d: String) -> void:
		super(d)
	func _go() -> bool:
		if budget == 0:
			return false
		if budget > 0:
			budget -= 1
		return true
	func write(n: String, off: int, data: PackedByteArray) -> void:
		if _go():
			super(n, off, data)
	func truncate(n: String, s: int) -> void:
		if _go():
			super(n, s)
	func remove(n: String) -> void:
		if _go():
			super(n)

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("registre: " + msg)

func ok(db, sql: String, p := []) -> Dictionary:
	var r: Dictionary = db.exec(sql, p)
	check(r.ok, "%s -> %s" % [sql, r.error])
	return r

func fails(db, sql: String, needle: String) -> void:
	var r: Dictionary = db.exec(sql)
	check(not r.ok and (r.error as String).contains(needle), "%s devait échouer avec « %s » : %s" % [sql, needle, r.error if not r.ok else "succès"])

func one(db, sql: String, p := []):
	var r := ok(db, sql, p)
	return r.rows[0][0] if r.ok and r.rows.size() > 0 else "<aucune ligne>"

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	basics()
	constraints()
	transactions()
	growth()
	files()
	file_crash()
	crashes()
	print("registre checks %d, failures %d (%d ms)" % [checks, failures, Time.get_ticks_msec() - t0])
	quit(0 if failures == 0 else 1)

func basics() -> void:
	var db = R.en_memoire()
	check(db.error == "", "ouverture en mémoire : " + db.error)
	ok(db, "CREATE TABLE veilleurs (id INTEGER PRIMARY KEY, nom TEXT NOT NULL, nuits INTEGER, peur REAL)")
	ok(db, "INSERT INTO veilleurs (nom, nuits, peur) VALUES (?, ?, ?), ('Ferrand', 9, 0.5)", ["Odile", 11, 0.25])
	check(one(db, "SELECT count(*) FROM veilleurs") == 2, "deux lignes")
	check(one(db, "SELECT nom FROM veilleurs WHERE id = 2") == "Ferrand", "rowid auto")
	check(one(db, "SELECT typeof(nuits) FROM veilleurs WHERE nom = '%s'" % "Odile") == "integer", "affinité INTEGER")
	ok(db, "INSERT INTO veilleurs (nom, nuits, peur) VALUES ('Soline', '7', 1)")
	check(one(db, "SELECT typeof(nuits) || typeof(peur) FROM veilleurs WHERE nom = 'Soline'") == "integerreal", "affinités sur texte et entier")
	var q: Array = db.query("SELECT nom, nuits FROM veilleurs WHERE nuits > ? ORDER BY nuits DESC", [8])
	check(q.size() == 2 and q[0].nom == "Odile" and q[1].nuits == 9, "query() en dictionnaires : %s" % str(q))
	ok(db, "CREATE INDEX v_nuits ON veilleurs(nuits)")
	var r := ok(db, "SELECT nom FROM veilleurs WHERE nuits >= 9")
	check((r.plan as String).contains("v_nuits"), "plan par index : " + r.plan)
	check(r.rows.size() == 2, "recherche par index")
	check(one(db, "SELECT 7 / 2") == 3 and one(db, "SELECT 7.0 / 2") == 3.5 and one(db, "SELECT 1 / 0") == null, "arithmétique SQLite")
	check(one(db, "SELECT 'a' || NULL") == null and one(db, "SELECT NULL IS NULL") == 1, "NULL")
	check(one(db, "SELECT CASE WHEN 2 > 1 THEN 'oui' ELSE 'non' END") == "oui", "CASE")
	check(one(db, "SELECT group_concat(nom, '/') FROM veilleurs") == "Odile/Ferrand/Soline", "group_concat")
	ok(db, "PRAGMA user_version = 3")
	check(one(db, "PRAGMA user_version") == 3, "user_version (version de sauvegarde)")
	fails(db, "SELEC 1", "syntaxe")
	fails(db, "SELECT x FROM veilleurs", "colonne inconnue")
	fails(db, "SELECT * FROM personne", "table inconnue")
	fails(db, "SELECT count(*) FROM veilleurs WHERE sum(nuits) > 1", "agrégat")
	fails(db, "INSERT INTO veilleurs (nom) VALUES (?)", "paramètres")
	check(one(db, "PRAGMA integrity_check") == "ok", "intégrité")

func constraints() -> void:
	var db = R.en_memoire()
	ok(db, "CREATE TABLE objets (code TEXT PRIMARY KEY, n INTEGER NOT NULL)")
	ok(db, "INSERT INTO objets VALUES ('lanterne', 1)")
	fails(db, "INSERT INTO objets VALUES ('lanterne', 2)", "UNIQUE")
	fails(db, "INSERT INTO objets VALUES ('cloche', NULL)", "NOT NULL")
	ok(db, "CREATE TABLE p (id INTEGER PRIMARY KEY, v)")
	ok(db, "INSERT INTO p VALUES (5, 'a')")
	fails(db, "INSERT INTO p VALUES (5, 'b')", "UNIQUE")
	fails(db, "INSERT INTO p VALUES ('x', 'b')", "datatype mismatch")
	# une instruction qui échoue à mi-chemin n'écrit rien
	fails(db, "INSERT INTO p VALUES (6, 'c'), (5, 'd')", "UNIQUE")
	check(one(db, "SELECT count(*) FROM p") == 1, "instruction atomique")
	fails(db, "INSERT INTO p VALUES (7, ?)".replace("?", "'%s'" % "x".repeat(2000)), "trop longue")
	check(one(db, "SELECT count(*) FROM p") == 1, "ligne trop longue refusée")

func transactions() -> void:
	var disk := Disque.Memoire.new()
	var db = R.en_memoire(disk)
	ok(db, "CREATE TABLE t (v INTEGER)")
	ok(db, "BEGIN")
	ok(db, "INSERT INTO t VALUES (1), (2)")
	ok(db, "CREATE TABLE u (w)")
	fails(db, "INSERT INTO t VALUES (?)", "paramètres")
	ok(db, "ROLLBACK")
	check(one(db, "SELECT count(*) FROM t") == 0, "ROLLBACK annule les lignes")
	fails(db, "SELECT * FROM u", "table inconnue")
	ok(db, "BEGIN")
	ok(db, "INSERT INTO t VALUES (3)")
	fails(db, "INSERT INTO nulle_part VALUES (1)", "table inconnue")
	ok(db, "INSERT INTO t VALUES (4)")
	# rien n'est sur le disque avant COMMIT
	var other = R.en_memoire(disk.snapshot())
	check(one(other, "SELECT count(*) FROM t") == 0, "écritures différées jusqu'au COMMIT")
	ok(db, "COMMIT")
	check(one(db, "SELECT sum(v) FROM t") == 7, "erreur dans une transaction : seule l'instruction est annulée")
	var again = R.en_memoire(disk)
	check(one(again, "SELECT sum(v) FROM t") == 7, "COMMIT durable")
	fails(db, "COMMIT", "aucune transaction")

func growth() -> void:
	var db = R.en_memoire()
	ok(db, "CREATE TABLE nuits (id INTEGER PRIMARY KEY, lieu TEXT, n INTEGER)")
	ok(db, "CREATE INDEX nuits_lieu ON nuits(lieu, n)")
	ok(db, "BEGIN")
	for i in 3000:
		db.exec("INSERT INTO nuits (lieu, n) VALUES (?, ?)", ["lieu %03d" % (i * 7919 % 400), i])
	ok(db, "COMMIT")
	check(one(db, "SELECT count(*) FROM nuits") == 3000, "3000 lignes")
	var r := ok(db, "SELECT n FROM nuits WHERE lieu = 'lieu 123' ORDER BY n")
	check(r.rows.size() == 8 and (r.plan as String).contains("nuits_lieu"), "recherche par index composite (%d lignes, %s)" % [r.rows.size(), r.plan])
	check(r.pages < 30, "index : peu de pages lues (%d)" % r.pages)
	var root: Dictionary = db.tree.node_at(db.tables["nuits"].root)
	check(not root.leaf, "l'arbre a grandi en profondeur")
	ok(db, "DELETE FROM nuits WHERE n % 3 = 0")
	ok(db, "UPDATE nuits SET lieu = 'déplacé' WHERE n % 5 = 1")
	check(one(db, "SELECT count(*) FROM nuits") == 2000, "suppression d'un tiers")
	check(one(db, "SELECT count(*) FROM nuits WHERE lieu = 'déplacé'") == one(db, "SELECT count(*) FROM nuits WHERE n % 5 = 1"), "mise à jour de clé d'index")
	check(db.check().is_empty(), "intégrité après croissance : %s" % str(db.check()))

func files() -> void:
	var dir := "user://registre_test"
	var db = R.ouvrir("partie.reg", dir)
	check(db.error == "", "ouverture fichier : " + db.error)
	ok(db, "CREATE TABLE IF NOT EXISTS sauvegarde (cle TEXT PRIMARY KEY, valeur)")
	ok(db, "INSERT INTO sauvegarde VALUES ('nuit', 4), ('lieu', 'déversoir'), ('peur', 0.75)")
	db.close()
	var db2 = R.ouvrir("partie.reg", dir)
	check(db2.error == "", "réouverture fichier : " + db2.error)
	check(one(db2, "SELECT valeur FROM sauvegarde WHERE cle = 'lieu'") == "déversoir", "persistance sur fichier")
	check(not FileAccess.file_exists(dir + "/partie.reg-journal"), "journal supprimé après COMMIT")
	db2.close()
	var f := FileAccess.open(dir + "/faux.reg", FileAccess.WRITE)
	f.store_buffer("pas un registre".to_utf8_buffer())
	var pad := PackedByteArray()
	pad.resize(8192)
	f.store_buffer(pad)
	f.close()
	var bad = R.ouvrir("faux.reg", dir)
	check(bad.error != "", "fichier étranger refusé")

## Coupure réelle sur fichiers : la transaction interrompue est annulée par le journal.
func file_crash() -> void:
	var dir := "user://registre_coupe"
	var d := Coupe.new(dir)
	var db = R.open_on(d, "c.reg")
	ok(db, "CREATE TABLE t (v TEXT)")
	ok(db, "INSERT INTO t VALUES ('avant')")
	var before := E.dump(db)
	# une grosse transaction, coupée après le journal et quelques pages
	db.exec("BEGIN")
	for i in 400:
		db.exec("INSERT INTO t VALUES (?)", ["ligne %d %s" % [i, "x".repeat(100)]])
	d.budget = 4   # remove, write du journal, sync, 1re page de la base
	db.exec("COMMIT")
	d.close()
	check(FileAccess.file_exists(dir + "/c.reg-journal"), "journal chaud laissé par la coupure")
	var db2 = R.open_on(Disque.Fichiers.new(dir), "c.reg")
	check(db2.error == "", "réouverture après coupure : " + db2.error)
	check(db2.recovered(), "journal rejoué")
	check(E.dump(db2) == before, "état d'avant la transaction restauré")
	check(db2.check().is_empty(), "intégrité après reprise")
	check(FileAccess.get_file_as_bytes(dir + "/c.reg").size() == db2.pager.page_count * 4096, "fichier tronqué à la taille validée")
	db2.close()

func crashes() -> void:
	var t0 := Time.get_ticks_msec()
	var bad := 0
	for s in CRASH_RUNS:
		var e := E.crash_once(1000 + s)
		if e != "":
			bad += 1
			check(false, "plantage : " + e)
	checks += 1
	print("registre: %d coupures de courant simulées, %d reprises correctes (%d ms)" % [CRASH_RUNS, CRASH_RUNS - bad, Time.get_ticks_msec() - t0])
