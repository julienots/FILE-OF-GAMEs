package com.superessence.fenetres

import com.superessence.fenetres.calc.CalcResult
import com.superessence.fenetres.calc.Evaluator
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class EvaluatorTest {
    private fun ok(e: String) = (Evaluator.evaluate(e) as CalcResult.Ok).value
    private fun err(e: String) = (Evaluator.evaluate(e) as CalcResult.Err).message

    @Test fun priorites() { assertEquals(14.0, ok("2+3*4"), 0.0) }
    @Test fun parentheses() { assertEquals(20.0, ok("(2+3)*4"), 0.0) }
    @Test fun moinsUnaire() { assertEquals(-6.0, ok("-2*3"), 0.0); assertEquals(5.0, ok("2-(-3)"), 0.0) }
    @Test fun virgule() { assertEquals(3.75, ok("1,5+2,25"), 1e-12) }
    @Test fun divisionParZero() { assertEquals("Division par zéro", err("5/0")); assertEquals("Division par zéro", err("5/(2-2)")) }
    @Test fun incomplet() { assertTrue(Evaluator.evaluate("2+") is CalcResult.Err); assertTrue(Evaluator.evaluate("(2+3") is CalcResult.Err) }
    @Test fun nombreInvalide() { assertEquals("Nombre invalide", err("1.2.3")) }
    @Test fun flottants() { assertEquals("0,3", Evaluator.display(ok("0.1+0.2"))) }
    @Test fun affichageEntier() { assertEquals("1000000", Evaluator.display(1_000_000.0)) }
    @Test fun affichageNegatif() { assertEquals("−2,5", Evaluator.display(-2.5)) }
    @Test fun grandsNombres() { assertTrue(Evaluator.display(1e20).contains("E")) }
    @Test fun zeroNegatif() { assertEquals("0", Evaluator.display(ok("-0*5"))) }
    @Test fun tropGrand() { assertEquals("Résultat trop grand", err("999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999*999999999999999")) }
    @Test fun imbricationProfonde() { assertTrue(Evaluator.evaluate("(".repeat(500) + "1" + ")".repeat(500)) is CalcResult.Err) }
}
