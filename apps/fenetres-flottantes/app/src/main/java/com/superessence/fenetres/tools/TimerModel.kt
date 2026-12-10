package com.superessence.fenetres.tools

/** Minuteur à rebours. L'horloge est injectée pour les tests. */
class TimerModel(private val now: () -> Long) {
    var durationMs = 0L
        private set
    private var endAt = 0L
    private var pausedRemaining = 0L
    var running = false
        private set

    fun add(ms: Long) {
        if (running) endAt += ms else pausedRemaining = (pausedRemaining + ms).coerceIn(0, MAX)
        if (running) endAt = minOf(endAt, now() + MAX)
        durationMs = remaining()
    }

    fun remaining(): Long = if (running) maxOf(0L, endAt - now()) else pausedRemaining

    fun start(): Boolean {
        if (running || pausedRemaining <= 0) return false
        endAt = now() + pausedRemaining
        running = true
        return true
    }

    fun pause() {
        if (!running) return
        pausedRemaining = remaining()
        running = false
    }

    fun reset() { running = false; pausedRemaining = 0; durationMs = 0 }

    /** Vrai une seule fois, au moment où le temps atteint zéro. */
    fun consumeFinished(): Boolean {
        if (running && endAt - now() <= 0) { running = false; pausedRemaining = 0; return true }
        return false
    }

    companion object {
        const val MAX = 100L * 3600_000L - 1000L
        fun format(ms: Long): String {
            val total = (ms + 999) / 1000 // arrondi au-dessus : 0:01 tant qu'il reste du temps
            val h = total / 3600; val m = (total % 3600) / 60; val s = total % 60
            return if (h > 0) "%d:%02d:%02d".format(h, m, s) else "%02d:%02d".format(m, s)
        }
    }
}

/** Chronomètre avec tours. */
class StopwatchModel(private val now: () -> Long) {
    private var startedAt = 0L
    private var accumulated = 0L
    var running = false
        private set
    val laps = mutableListOf<Long>()

    fun elapsed(): Long = accumulated + if (running) now() - startedAt else 0L
    fun start() { if (!running) { startedAt = now(); running = true } }
    fun pause() { if (running) { accumulated = elapsed(); running = false } }
    fun reset() { running = false; accumulated = 0; laps.clear() }
    fun lap() { if (running) laps.add(0, elapsed()) }

    companion object {
        fun format(ms: Long): String {
            val cs = (ms / 10) % 100; val s = (ms / 1000) % 60; val m = (ms / 60000) % 60; val h = ms / 3600000
            return if (h > 0) "%d:%02d:%02d,%02d".format(h, m, s, cs) else "%02d:%02d,%02d".format(m, s, cs)
        }
    }
}
