package fr.aube.reveil

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.DayOfWeek
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZonedDateTime

class AlarmMathTest {
    private val paris = ZoneId.of("Europe/Paris")
    private fun at(y: Int, mo: Int, d: Int, h: Int, mi: Int) = ZonedDateTime.of(y, mo, d, h, mi, 0, 0, paris)
    private val week = 0b0011111

    @Test fun laterTodayWhenStillAhead() {
        // lundi 14/12/2026 06:00 → réveil 07:00 le jour même
        assertEquals(at(2026, 12, 14, 7, 0), AlarmMath.nextTrigger(at(2026, 12, 14, 6, 0), 7, 0, week))
    }

    @Test fun exactMinuteGoesToNextDay() {
        assertEquals(at(2026, 12, 15, 7, 0), AlarmMath.nextTrigger(at(2026, 12, 14, 7, 0), 7, 0, week))
    }

    @Test fun fridayEveningSkipsWeekend() {
        val n = AlarmMath.nextTrigger(at(2026, 12, 18, 22, 0), 7, 0, week)
        assertEquals(DayOfWeek.MONDAY, n.dayOfWeek)
        assertEquals(at(2026, 12, 21, 7, 0), n)
    }

    @Test fun onceMeansNextOccurrence() {
        assertEquals(at(2026, 12, 19, 9, 30), AlarmMath.nextTrigger(at(2026, 12, 18, 23, 0), 9, 30, 0))
    }

    @Test fun springForwardGapStillRings() {
        // 29/03/2026 : 02:00 → 03:00 à Paris. Réveil 02:30 → décalé à 03:30, pas sauté.
        val n = AlarmMath.nextTrigger(at(2026, 3, 29, 1, 0), 2, 30, 0b1111111)
        assertEquals(29, n.dayOfMonth)
        assertTrue(n.isAfter(at(2026, 3, 29, 1, 0)))
    }

    @Test fun fallBackKeepsLocalTime() {
        val n = AlarmMath.nextTrigger(at(2026, 10, 24, 23, 0), 7, 0, 0b1111111)
        assertEquals(LocalTime.of(7, 0), n.toLocalTime())
        assertEquals(25, n.dayOfMonth)
    }

    @Test fun afterBoundSkipsTodayWhenWokeEarly() {
        val wake = at(2026, 12, 14, 7, 0)
        val n = AlarmMath.nextTrigger(wake.plusSeconds(1), 7, 0, week)
        assertEquals(at(2026, 12, 15, 7, 0), n)
    }

    @Test fun prewake() {
        val wake = 10_000_000L
        assertEquals(wake - 600_000L, AlarmMath.prewakeStart(wake, 10, 0L))
        assertNull(AlarmMath.prewakeStart(wake, 0, 0L))
        assertNull(AlarmMath.prewakeStart(wake, 10, wake - 300_000L)) // déjà dans la fenêtre
    }

    @Test fun bedtimes() {
        assertEquals(listOf(LocalTime.of(21, 45), LocalTime.of(23, 15)), AlarmMath.bedtimes(7, 0))
        assertEquals(listOf(LocalTime.of(20, 45), LocalTime.of(22, 15)), AlarmMath.bedtimes(6, 0))
    }

    @Test fun formatIn() {
        assertEquals("8 h 05", AlarmMath.formatIn((8 * 60 + 5) * 60_000L))
        assertEquals("1 min", AlarmMath.formatIn(10_000L))
        assertEquals("2 h", AlarmMath.formatIn(120 * 60_000L))
    }

    @Test fun streak() {
        assertEquals(1, AlarmMath.updateStreak(0, -1, 100, true))
        assertEquals(4, AlarmMath.updateStreak(3, 99, 100, true))
        assertEquals(4, AlarmMath.updateStreak(3, 97, 100, true))  // vendredi → lundi
        assertEquals(1, AlarmMath.updateStreak(3, 90, 100, true))
        assertEquals(0, AlarmMath.updateStreak(5, 99, 100, false))
        assertEquals(3, AlarmMath.updateStreak(3, 100, 100, true)) // pas de double comptage
    }

    @Test fun daysLabel() {
        assertEquals("En semaine", AlarmMath.daysLabel(week))
        assertEquals("Une seule fois", AlarmMath.daysLabel(0))
        assertEquals("lun · mer", AlarmMath.daysLabel(0b101))
    }
}
