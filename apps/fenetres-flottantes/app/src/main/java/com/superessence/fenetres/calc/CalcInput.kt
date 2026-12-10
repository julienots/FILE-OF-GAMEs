package com.superessence.fenetres.calc

/** Saisie de la calculatrice : garantit une expression interne toujours cohérente. */
class CalcInput(expr: String = "") {

    var expr: String = expr
        private set
    var justEvaluated = false
        private set

    private val ops = "+-*/"

    private val last: Char? get() = expr.lastOrNull()

    private fun currentNumber(): String =
        expr.takeLastWhile { it.isDigit() || it == '.' }

    fun openParens(): Int = expr.count { it == '(' } - expr.count { it == ')' }

    private fun resetIfEvaluated() {
        if (justEvaluated) { expr = ""; justEvaluated = false }
    }

    fun digit(d: Char) {
        require(d in '0'..'9')
        resetIfEvaluated()
        if (last == ')') expr += "*"
        if (currentNumber() == "0") expr = expr.dropLast(1)
        if (currentNumber().length >= 15) return
        expr += d
    }

    fun dot() {
        resetIfEvaluated()
        val n = currentNumber()
        if (n.contains('.')) return
        if (n.isEmpty()) {
            if (last == ')') expr += "*"
            expr += "0."
        } else expr += "."
    }

    fun op(o: Char) {
        require(o in ops)
        justEvaluated = false
        val l = last
        when {
            l == null -> if (o == '-') expr = "-"
            l == '(' -> if (o == '-') expr += "-"
            l in ops -> {
                // "-" seul ou "(-" : on ne remplace pas le signe par un opérateur binaire
                if (expr.length == 1 || expr[expr.length - 2] == '(') return
                expr = expr.dropLast(1) + o
            }
            l == '.' -> expr = expr.dropLast(1) + o
            else -> expr += o
        }
    }

    fun open() {
        resetIfEvaluated()
        val l = last
        if (l != null && (l.isDigit() || l == ')' || l == '.')) expr += "*"
        if (openParens() < 50) expr += "("
    }

    fun close() {
        justEvaluated = false
        val l = last ?: return
        if (openParens() > 0 && (l.isDigit() || l == ')' || l == '.')) expr += ")"
    }

    fun back() {
        justEvaluated = false
        expr = expr.dropLast(1)
    }

    fun clear() {
        expr = ""
        justEvaluated = false
    }

    /** Expression rendue évaluable : opérateurs finaux retirés, parenthèses refermées. */
    private fun completed(): String {
        var e = expr
        while (e.isNotEmpty() && (e.last() in ops || e.last() == '(')) e = e.dropLast(1)
        val open = e.count { it == '(' } - e.count { it == ')' }
        return e + ")".repeat(maxOf(0, open))
    }

    /** Aperçu du résultat pendant la saisie (null si rien d'intéressant à montrer). */
    fun preview(): CalcResult? {
        if (justEvaluated) return null
        val e = completed()
        if (e.isEmpty() || e.drop(1).none { it in ops }) return null
        return Evaluator.evaluate(e).let { if (it is CalcResult.Err && it.message == "Division par zéro") it else it as? CalcResult.Ok }
    }

    fun equals(): CalcResult? {
        val e = completed()
        if (e.isEmpty()) return null
        val r = Evaluator.evaluate(e)
        if (r is CalcResult.Ok) {
            expr = Evaluator.plain(r.value)
            justEvaluated = true
        }
        return r
    }

    /** Texte affiché : symboles typographiques et virgule décimale. */
    fun display(): String = expr
        .replace('*', '×').replace('/', '÷').replace('-', '−').replace('.', ',')
}
