package com.superessence.fenetres

import com.superessence.fenetres.overlay.Geometry
import com.superessence.fenetres.overlay.WinRect
import org.junit.Assert.assertEquals
import org.junit.Test

class GeometryTest {
    @Test fun resteDansEcran() {
        assertEquals(WinRect(780, 1500, 300, 400), Geometry.clamp(WinRect(2000, 3000, 300, 400), 1080, 1900, 200, 200))
        assertEquals(WinRect(0, 0, 300, 400), Geometry.clamp(WinRect(-50, -80, 300, 400), 1080, 1900, 200, 200))
    }
    @Test fun tailleMinimale() { assertEquals(WinRect(10, 10, 200, 250), Geometry.clamp(WinRect(10, 10, 20, 30), 1080, 1900, 200, 250)) }
    @Test fun ecranPlusPetitQueMinimum() { assertEquals(WinRect(0, 0, 150, 100), Geometry.clamp(WinRect(40, 40, 600, 900), 150, 100, 200, 250)) }
    @Test fun rotationPaysage() {
        // Fenêtre posée en bas en portrait, puis l'écran passe en paysage.
        assertEquals(WinRect(100, 600, 700, 500), Geometry.clamp(WinRect(100, 1300, 700, 500), 2200, 1100, 200, 200))
    }
    @Test fun zoneNulle() { assertEquals(WinRect(0, 0, 1, 1), Geometry.clamp(WinRect(5, 5, 50, 50), 0, 0, 10, 10)) }
}
