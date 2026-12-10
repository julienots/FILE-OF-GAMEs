package com.superessence.fenetres

import com.superessence.fenetres.tools.Converter
import com.superessence.fenetres.tools.StopwatchModel
import com.superessence.fenetres.tools.TimerModel
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ToolsTest {
    private fun conv(v: Double, cat: String, a: String, b: String): Double {
        val c = Converter.category(cat)
        return Converter.convert(v, c, c.units.first { it.id == a }, c.units.first { it.id == b })
    }

    @Test fun longueur() { assertEquals(160934.4, conv(1.0, "longueur", "mi", "cm"), 1e-6) }
    @Test fun masse() { assertEquals(2.20462262, conv(1.0, "masse", "kg", "lb"), 1e-6) }
    @Test fun temperatures() {
        assertEquals(212.0, conv(100.0, "temperature", "C", "F"), 1e-9)
        assertEquals(0.0, conv(273.15, "temperature", "K", "C"), 1e-9)
        assertEquals(-40.0, conv(-40.0, "temperature", "F", "C"), 1e-9)
    }
    @Test fun vitesse() { assertEquals(36.0, conv(10.0, "vitesse", "ms", "kmh"), 1e-9) }
    @Test fun donnees() { assertEquals(1.073741824, conv(1.0, "donnees", "gio", "go"), 1e-12) }
    @Test fun allerRetour() {
        for (c in Converter.categories) for (a in c.units) for (b in c.units) {
            val x = Converter.convert(Converter.convert(12.5, c, a, b), c, b, a)
            assertEquals("${c.id} ${a.id}->${b.id}", 12.5, x, 1e-9)
        }
    }
    @Test fun saisie() {
        assertEquals(1.5, Converter.parse("1,5")!!, 0.0)
        assertEquals(-3.0, Converter.parse("−3")!!, 0.0)
        assertNull(Converter.parse("-")); assertNull(Converter.parse("abc")); assertNull(Converter.parse(""))
    }

    @Test fun minuteur() {
        var t = 0L
        val m = TimerModel { t }
        assertFalse(m.start()) // rien à décompter
        m.add(60_000); assertTrue(m.start())
        t = 30_000; assertEquals(30_000, m.remaining()); assertFalse(m.consumeFinished())
        m.pause(); t = 100_000; assertEquals(30_000, m.remaining())
        m.start(); t = 130_000
        assertTrue(m.consumeFinished()); assertFalse(m.consumeFinished())
        assertEquals(0, m.remaining()); assertFalse(m.running)
    }
    @Test fun minuteurAjoutEnCours() {
        var t = 0L
        val m = TimerModel { t }
        m.add(10_000); m.start(); t = 5_000; m.add(60_000)
        assertEquals(65_000, m.remaining())
    }
    @Test fun formatMinuteur() {
        assertEquals("01:00", TimerModel.format(60_000)); assertEquals("00:01", TimerModel.format(1))
        assertEquals("1:00:00", TimerModel.format(3_600_000)); assertEquals("00:00", TimerModel.format(0))
    }
    @Test fun chrono() {
        var t = 0L
        val s = StopwatchModel { t }
        s.start(); t = 1_500; s.lap(); s.pause(); t = 9_000
        assertEquals(1_500, s.elapsed()); assertEquals(listOf(1_500L), s.laps)
        s.start(); t = 10_000; assertEquals(2_500, s.elapsed())
        assertEquals("00:02,50", StopwatchModel.format(2_500))
        s.reset(); assertEquals(0, s.elapsed()); assertTrue(s.laps.isEmpty())
    }
}
