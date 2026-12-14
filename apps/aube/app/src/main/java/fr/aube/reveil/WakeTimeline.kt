package fr.aube.reveil

import kotlin.math.pow

enum class Phase { PREWAKE, RING, INSIST, MISSED }

/**
 * Courbe d'un réveil : aube (avant l'heure) puis sonnerie, insistance, abandon.
 * Toutes les durées en ms. Pure, testée en JVM.
 */
class WakeTimeline(
    val startMs: Long,
    val wakeAtMs: Long,
    val rampMs: Long = 90_000L,
    val insistAfterMs: Long = 240_000L,
    val giveUpAfterMs: Long = 20 * 60_000L,
) {
    private val hadPrewake = wakeAtMs - startMs > 5_000L
    /** Sans aube, on démarre plus bas pour ne pas agresser. */
    private val ringFrom = if (hadPrewake) 0.55f else 0.30f

    fun prewakeProgress(now: Long): Float {
        if (!hadPrewake) return 1f
        val span = (wakeAtMs - startMs).coerceAtLeast(1L)
        return ((now - startMs).toFloat() / span).coerceIn(0f, 1f)
    }

    fun intensity(now: Long): Float {
        if (now < wakeAtMs) return 0.04f + 0.50f * prewakeProgress(now).pow(1.6f)
        val e = now - wakeAtMs
        return when {
            e < rampMs -> ringFrom + (0.95f - ringFrom) * (e.toFloat() / rampMs)
            e < insistAfterMs -> 0.95f
            else -> 1f
        }
    }

    fun phase(now: Long): Phase {
        val e = now - wakeAtMs
        return when {
            e < 0 -> Phase.PREWAKE
            e < insistAfterMs -> Phase.RING
            e < giveUpAfterMs -> Phase.INSIST
            else -> Phase.MISSED
        }
    }

    /** Niveau visuel du ciel 0 (nuit) → 1 (jour). */
    fun dawn(now: Long): Float {
        if (now < wakeAtMs) return 0.04f + 0.66f * prewakeProgress(now).pow(1.3f)
        val e = (now - wakeAtMs).toFloat()
        return (0.70f + 0.20f * (e / rampMs).coerceIn(0f, 1f))
    }
}
