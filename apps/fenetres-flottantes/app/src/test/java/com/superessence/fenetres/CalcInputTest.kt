package com.superessence.fenetres

import com.superessence.fenetres.calc.CalcInput
import com.superessence.fenetres.calc.CalcResult
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class CalcInputTest {
    private fun type(s: String) = CalcInput().apply {
        for (c in s) when (c) {
            in '0'..'9' -> digit(c); '.' -> dot(); '(' -> open(); ')' -> close()
            '<' -> back(); 'C' -> clear(); '=' -> equals(); else -> op(c)
        }
    }

    @Test fun simple() { val c = type("12+3="); assertEquals("15", c.expr) }
    @Test fun remplaceOperateur() { assertEquals("5*", type("5+*").expr) }
    @Test fun unSeulPoint() { assertEquals("1.25", type("1.2.5").expr) }
    @Test fun pointSeul() { assertEquals("0.", type(".").expr) }
    @Test fun zerosEnTete() { assertEquals("7", type("007").expr) }
    @Test fun multiplicationImplicite() { assertEquals("2*(3)*4", type("2(3)4").expr) }
    @Test fun fermetureSansOuverture() { assertEquals("5", type("5)").expr) }
    @Test fun signeAuDebut() { assertEquals("-", type("-+").expr); assertEquals("-5", type("-5").expr) }
    @Test fun apresResultatChiffreRecommence() { assertEquals("4", type("2+2=4").expr) }
    @Test fun apresResultatOperateurContinue() { assertEquals("4*2", type("2+2=*2").expr) }
    @Test fun apercu() {
        val c = type("2+3*(4")
        assertEquals(14.0, (c.preview() as CalcResult.Ok).value, 0.0)
        assertNull(type("12").preview())
    }
    @Test fun egalSurErreurGardeSaisie() {
        val c = type("5/0")
        assertTrue(c.equals() is CalcResult.Err)
        assertEquals("5/0", c.expr)
    }
    @Test fun effacer() { assertEquals("", type("12+3C").expr); assertEquals("12", type("12+<").expr) }
    @Test fun affichage() { assertEquals("−1,5×2÷3", type("-1.5*2/3").display()) }
    @Test fun egalSurVide() { assertNull(CalcInput().equals()) }
    @Test fun resultatDecimal() { assertEquals("0.3", type("0.1+0.2=").expr) }
}
