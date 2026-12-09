#!/usr/bin/env python3
"""Le Registre (Claude) : générateur d'épreuves différentielles contre SQLite.

Génère des scénarios aléatoires (schéma, insertions, requêtes, mises à jour, transactions),
les exécute dans SQLite et enregistre le résultat attendu de chaque instruction. Le test Godot
(tests/claude/registre_diff_test.gd) rejoue les mêmes instructions dans le Registre et compare.

    python3 registre/oracle/generer.py --graine 1 --scenarios 20 --pas 150 --sortie cas.json

Valeurs étiquetées dans le JSON (Godot lit tous les nombres JSON comme des réels) :
["i", "12"] entier, ["r", 1.5] réel, ["t", "abc"] texte, null.
"""
import argparse
import json
import random
import sqlite3

TEXTES = ["", "a", "A", "b", "ab", "Ab", "ba", "abc", "odile", "Odile", "zz", "a%b", "x_y",
          "déversoir", "nuit", "10", "2", " 3", "-4", "1.5", "été"]
REELS = [0.0, 0.5, -1.25, 2.0, 3.75, 100.5, -0.25, 7.0, 1e-3, 12345.678]
MOTIFS = ["%", "a%", "%a", "_", "a_", "%b%", "A%", "%ab%", "_b%", "odile", "%é%", "1%", "%x_y%"]


class Gen:
    def __init__(self, rnd):
        self.r = rnd
        self.tables = {}

    # ---------- schéma ----------
    def schema(self):
        r = self.r
        stmts = []
        t1 = [("id", "INTEGER PRIMARY KEY"), ("a", "INTEGER"), ("b", "TEXT"), ("c", "REAL")]
        if r.random() < 0.5:
            t1.append(("d", "NUMERIC"))
        t2 = [("x", "INTEGER"), ("y", "TEXT"), ("z", ""), ("w", "REAL")]
        self.tables = {"t1": t1, "t2": t2}
        self.consts = {"_": []}
        for name, cols in self.tables.items():
            stmts.append("CREATE TABLE %s (%s)" % (name, ", ".join(("%s %s" % c).strip() for c in cols)))
        return stmts

    def index_stmt(self, n):
        r = self.r
        t = r.choice(list(self.tables))
        cols = [c for c, ty in self.tables[t] if "PRIMARY" not in ty]
        k = r.choice([1, 1, 2])
        chosen = r.sample(cols, k)
        uniq = "UNIQUE " if r.random() < 0.1 else ""
        return "CREATE %sINDEX IF NOT EXISTS i%d ON %s(%s)" % (uniq, n, t, ", ".join(chosen))

    # ---------- valeurs ----------
    def lit(self, kind=None):
        r = self.r
        if r.random() < 0.08:
            return "NULL"
        kind = kind or r.choice(["int", "int", "real", "text"])
        if kind == "int":
            if r.random() < 0.05:
                return r.choice(["1099511627776", "(-1099511627776)", "9223372036854775807", "3037000500"])
            v = r.randint(-10, 10)
            return str(v) if v >= 0 else "(%d)" % v
        if kind == "real":
            v = r.choice(REELS)
            return repr(v) if v >= 0 else "(%r)" % v
        return "'" + r.choice(TEXTES).replace("'", "''") + "'"

    def value_for(self, ty):
        r = self.r
        if r.random() < 0.12:
            return "NULL"
        roll = r.random()
        if roll < 0.08:   # mauvais type exprès : teste les affinités
            return self.lit(r.choice(["int", "real", "text"]))
        if "INT" in ty:
            return self.lit("int")
        if "TEXT" in ty:
            return self.lit("text")
        if "REAL" in ty:
            return self.lit("real")
        return self.lit()

    # ---------- expressions ----------
    def cols(self, t):
        return self.tables.get(t) or self.consts.get(t, [])

    def cols_of(self, t, kinds):
        out = []
        for c, ty in self.cols(t):
            k = "int" if "INT" in ty else "text" if "TEXT" in ty else "real" if "REAL" in ty else "num" if "NUM" in ty else "any"
            if k in kinds:
                out.append(c)
        return out

    def num(self, t, d=0):
        r = self.r
        cols = self.cols_of(t, ["int", "real", "num"])
        roll = r.random()
        if d > 2 or roll < 0.35:
            return r.choice(cols) if cols and r.random() < 0.7 else self.lit(r.choice(["int", "int", "real"]))
        if roll < 0.7:
            return "(%s %s %s)" % (self.num(t, d + 1), r.choice(["+", "-", "*", "/", "%"]), self.num(t, d + 1))
        if roll < 0.75:
            return "-(%s)" % self.num(t, d + 1)
        if roll < 0.82:
            return "abs(%s)" % self.num(t, d + 1)
        if roll < 0.86:
            return "length(%s)" % self.txt(t, d + 1)
        if roll < 0.9:
            return "coalesce(%s, %s)" % (self.num(t, d + 1), self.num(t, d + 1))
        if roll < 0.95:
            return "CASE WHEN %s THEN %s ELSE %s END" % (self.pred(t, d + 1), self.num(t, d + 1), self.num(t, d + 1))
        return "max(%s, %s)" % (self.num(t, d + 1), self.num(t, d + 1))

    def txt(self, t, d=0):
        r = self.r
        cols = self.cols_of(t, ["text"])
        roll = r.random()
        if d > 2 or roll < 0.5:
            return r.choice(cols) if cols and r.random() < 0.7 else self.lit("text")
        if roll < 0.62:
            return "%s(%s)" % (r.choice(["lower", "upper"]), self.txt(t, d + 1))
        if roll < 0.75:
            return "(%s || %s)" % (self.txt(t, d + 1), self.txt(t, d + 1))
        if roll < 0.85:
            return "substr(%s, %d, %d)" % (self.txt(t, d + 1), r.randint(-3, 4), r.randint(-2, 4))
        if roll < 0.92:
            return "ifnull(%s, %s)" % (self.txt(t, d + 1), self.lit("text"))
        return "replace(%s, %s, %s)" % (self.txt(t, d + 1), self.lit("text"), self.lit("text"))

    def any_expr(self, t, d=0):
        return self.num(t, d) if self.r.random() < 0.6 else self.txt(t, d)

    def pred(self, t, d=0):
        r = self.r
        roll = r.random()
        if d < 2 and roll < 0.22:
            return "(%s %s %s)" % (self.pred(t, d + 1), r.choice(["AND", "OR"]), self.pred(t, d + 1))
        if d < 2 and roll < 0.27:
            return "NOT (%s)" % self.pred(t, d + 1)
        op = r.choice(["=", "!=", "<", "<=", ">", ">=", "<>", "=="])
        if roll < 0.55:
            return "%s %s %s" % (self.num(t, d + 1), op, self.num(t, d + 1))
        if roll < 0.68:
            return "%s %s %s" % (self.txt(t, d + 1), op, self.txt(t, d + 1))
        if not self.cols(t):
            return "%s %s %s" % (self.num(t, d + 1), op, self.num(t, d + 1))
        if roll < 0.74:
            c = r.choice([c for c, _ in self.tables[t]] + ["rowid"])
            return "%s IS %sNULL" % (c, r.choice(["", "NOT "]))
        if roll < 0.8:
            return "%s %sBETWEEN %s AND %s" % (self.num(t, d + 1), r.choice(["", "NOT "]), self.lit("int"), self.lit("int"))
        if roll < 0.88:
            items = ", ".join(self.lit(r.choice(["int", "int", "real", "text"])) for _ in range(r.randint(1, 4)))
            return "%s %sIN (%s)" % (self.any_expr(t, d + 1), r.choice(["", "NOT "]), items)
        if roll < 0.94:
            return "%s %sLIKE '%s'" % (self.txt(t, d + 1), r.choice(["", "NOT "]), r.choice(MOTIFS))
        # comparaison simple colonne / constante : chemin des index
        c, ty = r.choice(self.tables[t])
        return "%s %s %s" % (c, r.choice(["=", "<", ">", "<=", ">="]), self.value_for(ty))

    # ---------- instructions ----------
    def select(self):
        r = self.r
        t = r.choice(list(self.tables))
        where = (" WHERE " + self.pred(t)) if r.random() < 0.85 else ""
        kind = r.random()
        if kind < 0.45:
            if r.random() < 0.3:
                cols = "*"
            else:
                cols = ", ".join(self.any_expr(t) for _ in range(r.randint(1, 3)))
            sql = "SELECT %s FROM %s%s" % (cols, t, where)
            if r.random() < 0.5:
                keys = ", ".join("%s%s" % (self.any_expr(t, 2), r.choice(["", " DESC", " ASC"])) for _ in range(r.randint(1, 2)))
                sql += " ORDER BY %s, rowid" % keys
                if r.random() < 0.5:
                    sql += " LIMIT %d" % r.randint(0, 6)
                    if r.random() < 0.3:
                        sql += " OFFSET %d" % r.randint(0, 4)
                return sql, True
            return sql, False
        if kind < 0.65:
            aggs = []
            for _ in range(r.randint(1, 4)):
                f = r.choice(["count(*)", "count(%s)", "sum(%s)", "total(%s)", "avg(%s)", "min(%s)", "max(%s)", "count(DISTINCT %s)"])
                aggs.append(f % self.num(t, 1) if "%s" in f else f)
            return "SELECT %s FROM %s%s" % (", ".join(aggs), t, where), True
        if kind < 0.85:
            g = r.choice([c for c, _ in self.tables[t]])
            aggs = ", ".join([g, "count(*)"] + [r.choice(["sum(%s)", "min(%s)", "max(%s)"]) % self.num(t, 1) for _ in range(r.randint(0, 2))])
            sql = "SELECT %s FROM %s%s GROUP BY %s" % (aggs, t, where, g)
            if r.random() < 0.3:
                sql += " HAVING count(*) > %d" % r.randint(0, 2)
            return sql + " ORDER BY %s" % g, True
        if kind < 0.93:
            c = r.choice([c for c, _ in self.tables[t]])
            return "SELECT DISTINCT %s FROM %s%s ORDER BY %s" % (c, t, where, c), True
        # requête sans table : expressions sur constantes
        return "SELECT %s, %s, %s" % (self.num("_"), self.txt("_"), self.pred("_")), False

    def insert(self):
        r = self.r
        t = r.choice(list(self.tables))
        cols = self.tables[t]
        if r.random() < 0.3:
            names = None
            chosen = cols
        else:
            chosen = r.sample(cols, r.randint(1, len(cols)))
            names = [c for c, _ in chosen]
        rows = []
        for _ in range(r.randint(1, 3)):
            vals = []
            for c, ty in chosen:
                if "PRIMARY" in ty:
                    vals.append("NULL" if r.random() < 0.6 else str(r.randint(1, 40)))
                else:
                    vals.append(self.value_for(ty))
            rows.append("(%s)" % ", ".join(vals))
        head = "INSERT INTO %s" % t + (" (%s)" % ", ".join(names) if names else "")
        return "%s VALUES %s" % (head, ", ".join(rows))

    def update(self):
        r = self.r
        t = r.choice(list(self.tables))
        sets = []
        for c, ty in r.sample(self.tables[t], r.randint(1, 2)):
            if "PRIMARY" in ty:
                if r.random() < 0.7:
                    continue
                sets.append("%s = %s" % (c, r.choice(["id + 100", "id * 2", str(r.randint(1, 50))])))
            elif "TEXT" in ty:
                sets.append("%s = %s" % (c, self.txt(t)))
            else:
                sets.append("%s = %s" % (c, self.num(t) if r.random() < 0.8 else self.value_for(ty)))
        if not sets:
            sets.append("%s = %s" % (self.tables[t][1][0], self.value_for(self.tables[t][1][1])))
        where = (" WHERE " + self.pred(t)) if r.random() < 0.9 else ""
        return "UPDATE %s SET %s%s" % (t, ", ".join(sets), where)

    def delete(self):
        t = self.r.choice(list(self.tables))
        return "DELETE FROM %s WHERE %s" % (t, self.pred(t))


def tag(v):
    if v is None:
        return None
    if isinstance(v, bool):
        return ["i", str(int(v))]
    if isinstance(v, int):
        return ["i", str(v)]
    if isinstance(v, float):
        return ["r", v]
    if isinstance(v, str):
        return ["t", v]
    raise TypeError(type(v))


def scenario(seed, steps):
    rnd = random.Random(seed)
    g = Gen(rnd)
    db = sqlite3.connect(":memory:", isolation_level=None)
    out = []
    in_txn = False
    nidx = 0

    def run(sql, ordered=None, query=False):
        try:
            cur = db.execute(sql)
            rows = cur.fetchall() if query else []
            item = {"sql": sql}
            if query:
                item["rows"] = [[tag(v) for v in row] for row in rows]
                item["ordered"] = bool(ordered)
            else:
                item["changes"] = db.total_changes
            out.append(item)
            return True
        except sqlite3.Error as e:
            out.append({"sql": sql, "error": str(e)})
            return False

    for s in g.schema():
        run(s)
    for _ in range(rnd.randint(0, 2)):
        nidx += 1
        run(g.index_stmt(nidx))
    for _ in range(rnd.randint(3, 12)):
        run(g.insert())
    for _ in range(steps):
        roll = rnd.random()
        if roll < 0.55:
            sql, ordered = g.select()
            run(sql, ordered, True)
        elif roll < 0.68:
            run(g.insert())
        elif roll < 0.78:
            run(g.update())
        elif roll < 0.85:
            run(g.delete())
        elif roll < 0.88:
            nidx += 1
            run(g.index_stmt(nidx))
        elif roll < 0.95:
            if in_txn:
                run(rnd.choice(["COMMIT", "ROLLBACK"]))
                in_txn = False
            else:
                run("BEGIN")
                in_txn = True
        else:
            # contrôle d'état complet
            t = rnd.choice(list(g.tables))
            run("SELECT rowid, * FROM %s ORDER BY rowid" % t, True, True)
    if in_txn:
        run("COMMIT")
    for t in g.tables:
        run("SELECT rowid, * FROM %s ORDER BY rowid" % t, True, True)
    # « changes » de SQLite est cumulatif : on garde seulement le delta par instruction
    prev = 0
    for item in out:
        if "changes" in item:
            item["changes"], prev = item["changes"] - prev, item["changes"]
    return {"seed": seed, "steps": out}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--graine", type=int, default=1)
    ap.add_argument("--scenarios", type=int, default=20)
    ap.add_argument("--pas", type=int, default=150)
    ap.add_argument("--sortie", default="cas.json")
    a = ap.parse_args()
    cases = [scenario(a.graine * 100003 + i, a.pas) for i in range(a.scenarios)]
    n = sum(len(c["steps"]) for c in cases)
    with open(a.sortie, "w", encoding="utf-8") as f:
        json.dump({"sqlite": sqlite3.sqlite_version, "graine": a.graine, "cases": cases}, f, ensure_ascii=False)
    print("épreuves : %d scénarios, %d instructions, SQLite %s -> %s" % (len(cases), n, sqlite3.sqlite_version, a.sortie))


if __name__ == "__main__":
    main()
