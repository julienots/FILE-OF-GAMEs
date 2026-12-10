package com.superessence.fenetres.calc

import java.math.BigDecimal
import java.math.MathContext

sealed class CalcResult {
    data class Ok(val value: Double) : CalcResult()
    data class Err(val message: String) : CalcResult()
}

/**
 * Évaluateur d'expressions arithmétiques (descente récursive).
 * Opérateurs internes : + - * /, parenthèses, moins unaire, décimales avec '.' ou ','.
 */
object Evaluator {

    private class Fail(msg: String) : Exception(msg)

    fun evaluate(input: String): CalcResult {
        val src = input.replace(',', '.').filterNot { it.isWhitespace() }
        if (src.isEmpty()) return CalcResult.Err("Expression vide")
        return try {
            val p = Parser(src)
            val v = p.expr()
            if (p.pos != src.length) throw Fail("Expression incomplète")
            if (v.isNaN() || v.isInfinite()) throw Fail("Résultat trop grand")
            CalcResult.Ok(if (v == 0.0) 0.0 else v)
        } catch (e: Fail) {
            CalcResult.Err(e.message ?: "Erreur")
        }
    }

    private class Parser(val s: String) {
        var pos = 0
        var depth = 0

        fun expr(): Double {
            var v = term()
            while (pos < s.length && (s[pos] == '+' || s[pos] == '-')) {
                val op = s[pos++]
                val r = term()
                v = if (op == '+') v + r else v - r
            }
            return v
        }

        fun term(): Double {
            var v = factor()
            while (pos < s.length && (s[pos] == '*' || s[pos] == '/')) {
                val op = s[pos++]
                val r = factor()
                if (op == '/') {
                    if (r == 0.0) throw Fail("Division par zéro")
                    v /= r
                } else v *= r
            }
            return v
        }

        fun factor(): Double {
            if (pos >= s.length) throw Fail("Expression incomplète")
            return when (s[pos]) {
                '-' -> { pos++; -factor() }
                '+' -> { pos++; factor() }
                '(' -> {
                    pos++
                    if (++depth > 200) throw Fail("Trop de parenthèses")
                    val v = expr()
                    if (pos >= s.length || s[pos] != ')') throw Fail("Parenthèse non fermée")
                    pos++; depth--
                    v
                }
                else -> number()
            }
        }

        fun number(): Double {
            val start = pos
            var dots = 0
            while (pos < s.length && (s[pos].isDigit() || s[pos] == '.')) {
                if (s[pos] == '.') dots++
                pos++
            }
            if (start == pos) throw Fail("Expression incomplète")
            if (dots > 1) throw Fail("Nombre invalide")
            val txt = s.substring(start, pos)
            if (txt == ".") throw Fail("Nombre invalide")
            return txt.toDouble()
        }
    }

    /** Valeur interne (point décimal, jamais de notation scientifique). */
    fun plain(v: Double): String {
        val bd = BigDecimal(v).round(MathContext(12)).stripTrailingZeros()
        val s = if (bd.signum() == 0) "0" else bd.toPlainString()
        return s
    }

    /** Valeur affichée : virgule décimale, notation scientifique pour les extrêmes. */
    fun display(v: Double): String {
        val a = kotlin.math.abs(v)
        val s = if (a != 0.0 && (a >= 1e15 || a < 1e-9)) {
            BigDecimal(v).round(MathContext(8)).stripTrailingZeros().toString().replace("E+", "E")
        } else plain(v)
        return s.replace('.', ',').replace('-', '−')
    }
}
