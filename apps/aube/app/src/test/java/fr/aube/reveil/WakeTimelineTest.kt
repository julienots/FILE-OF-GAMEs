package fr.aube.reveil

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class WakeTimelineTest {
    private val start = 0L
    private val wake = 600_000L
    private val tl = WakeTimeline(start, wake)

    @Test fun intensityIsMonotonic() {
        var prev = -1f
        var t = 0L
        while (t < wake + 600_000L) {
            val i = tl.intensity(t)
            assertTrue("intensité qui baisse à $t", i >= prev - 1e-6f)
            assertTrue(i in 0f..1f)
            prev = i
            t += 1_000L
        }
    }

    @Test fun quietBeforeLoudAt() {
        assertTrue(tl.intensity(0) < 0.06f)
        assertTrue(tl.intensity(wake - 1) < 0.56f)
        assertTrue(tl.intensity(wake + 90_000L) >= 0.95f - 1e-4f)
        assertEquals(1f, tl.intensity(wake + 300_000L), 1e-6f)
    }

    @Test fun phases() {
        assertEquals(Phase.PREWAKE, tl.phase(wake - 1))
        assertEquals(Phase.RING, tl.phase(wake))
        assertEquals(Phase.INSIST, tl.phase(wake + 240_000L))
        assertEquals(Phase.MISSED, tl.phase(wake + 20 * 60_000L))
    }

    @Test fun noPrewakeStartsSofter() {
        val direct = WakeTimeline(wake, wake)
        assertEquals(0.30f, direct.intensity(wake), 1e-4f)
        assertEquals(Phase.RING, direct.phase(wake))
    }

    @Test fun dawnRises() {
        assertTrue(tl.dawn(0) < 0.1f)
        assertTrue(tl.dawn(wake) >= 0.7f)
        assertTrue(tl.dawn(wake + 200_000L) <= 0.9f + 1e-4f)
    }
}
