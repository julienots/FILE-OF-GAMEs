package fr.aube.reveil

import java.time.DayOfWeek
import java.time.LocalTime
import java.time.ZonedDateTime
import kotlin.math.ceil

/** Logique pure (sans Android) : testée en JVM. */
object AlarmMath {

    /** bit 0 = lundi … bit 6 = dimanche. Masque 0 = une seule fois. */
    fun dayEnabled(mask: Int, dow: DayOfWeek): Boolean = mask and (1 shl (dow.value - 1)) != 0

    /**
     * Prochaine occurrence strictement après [now]. Reconstruit la date jour par jour
     * pour rester juste lors des changements d'heure (heure d'été / d'hiver).
     */
    fun nextTrigger(now: ZonedDateTime, hour: Int, minute: Int, mask: Int): ZonedDateTime {
        val t = LocalTime.of(hour, minute)
        for (d in 0..7) {
            val date = now.toLocalDate().plusDays(d.toLong())
            val cand = ZonedDateTime.of(date, t, now.zone)
            if (!cand.isAfter(now)) continue
            if (mask == 0 || dayEnabled(mask, date.dayOfWeek)) return cand
        }
        return ZonedDateTime.of(now.toLocalDate().plusDays(1), t, now.zone)
    }

    /** Début de l'aube, ou null si trop proche / désactivée (le réveil principal sonne quand même). */
    fun prewakeStart(wakeAtMs: Long, prewakeMin: Int, nowMs: Long): Long? {
        if (prewakeMin <= 0) return null
        val s = wakeAtMs - prewakeMin * 60_000L
        return if (s > nowMs + 15_000L) s else null
    }

    /** Heures de coucher pour finir un cycle de 90 min au réveil (6 puis 5 cycles). */
    fun bedtimes(hour: Int, minute: Int, fallAsleepMin: Int = 15): List<LocalTime> =
        listOf(6, 5).map { LocalTime.of(hour, minute).minusMinutes(it * 90L + fallAsleepMin) }

    fun formatIn(ms: Long): String {
        val totalMin = ceil(ms.coerceAtLeast(0) / 60_000.0).toLong()
        val h = totalMin / 60
        val m = totalMin % 60
        return when {
            h == 0L -> "$m min"
            m == 0L -> "$h h"
            else -> "$h h ${"%02d".format(m)}"
        }
    }

    /** Série de matins à l'heure. Tolère jusqu'à 3 jours d'écart (week-end sans réveil). */
    fun updateStreak(streak: Int, lastDay: Long, today: Long, onTime: Boolean): Int = when {
        !onTime -> 0
        lastDay == today -> streak.coerceAtLeast(1)
        lastDay >= 0 && today - lastDay in 1..3 -> streak + 1
        else -> 1
    }

    fun daysLabel(mask: Int): String {
        if (mask == 0) return "Une seule fois"
        if (mask == 0b1111111) return "Tous les jours"
        if (mask == 0b0011111) return "En semaine"
        if (mask == 0b1100000) return "Le week-end"
        val names = listOf("lun", "mar", "mer", "jeu", "ven", "sam", "dim")
        return names.filterIndexed { i, _ -> mask and (1 shl i) != 0 }.joinToString(" · ")
    }
}
