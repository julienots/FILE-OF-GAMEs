package com.superessence.fenetres.overlay

import android.content.Context
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import com.superessence.fenetres.R
import com.superessence.fenetres.tools.StopwatchModel
import com.superessence.fenetres.tools.TimerModel

class TimerWindow(ctx: Context, wm: android.view.WindowManager, onClosed: (FloatingWindow) -> Unit) :
    FloatingWindow(ctx, WindowKind.TIMER, wm, onClosed) {

    override val title = "Minuteur"
    override val iconRes = R.drawable.ic_timer
    override val accent = Pal.PAPIER_SOMBRE
    override val accentDark = Pal.ARDOISE
    override val tintIcon = true
    override val defaultWdp = 290
    override val defaultHdp = 400
    override val minWdp = 250
    override val minHdp = 380

    private val clock = { SystemClock.elapsedRealtime() }
    private val timer = TimerModel(clock)
    private val chrono = StopwatchModel(clock)
    private var chronoMode = false
    private val main = Handler(Looper.getMainLooper())
    private var tone: ToneGenerator? = null
    private var alarmLeft = 0

    private lateinit var modes: ChipRow
    private lateinit var display: TextView
    private lateinit var timerPanel: View
    private lateinit var chronoPanel: View
    private lateinit var startKey: ReliefKey
    private lateinit var chronoStart: ReliefKey
    private lateinit var laps: TextView

    private val tick = object : Runnable {
        override fun run() {
            if (timer.consumeFinished()) startAlarm()
            refresh()
            if (timer.running || chrono.running || alarmLeft > 0) main.postDelayed(this, if (chronoMode) 50 else 200)
        }
    }

    private val alarm = object : Runnable {
        override fun run() {
            if (alarmLeft <= 0) return
            alarmLeft--
            try { tone?.startTone(ToneGenerator.TONE_CDMA_ALERT_CALL_GUARD, 1200) } catch (_: RuntimeException) {}
            vibrate()
            display.alpha = if (alarmLeft % 2 == 0) 1f else 0.35f
            main.postDelayed(this, 2000)
        }
    }

    override fun createContent(): View {
        val col = LinearLayout(ctx).apply { orientation = LinearLayout.VERTICAL; setPadding(ctx.dp(8), ctx.dp(8), ctx.dp(8), ctx.dp(6)) }
        modes = ChipRow(ctx, Pal.CORAIL, Pal.CORAIL_SOMBRE)
        col.addView(modes.view, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(52)))

        display = TextView(ctx).apply {
            gravity = Gravity.CENTER
            setTextColor(Pal.PAPIER)
            background = roundRect(ctx, Pal.ENCRE, 14, Pal.ARDOISE_SOMBRE, 2)
            typeface = android.graphics.Typeface.create(android.graphics.Typeface.MONOSPACE, android.graphics.Typeface.BOLD)
            maxLines = 1
            setAutoSizeTextTypeUniformWithConfiguration(18, 54, 1, TypedValue.COMPLEX_UNIT_SP)
            setPadding(ctx.dp(8), ctx.dp(4), ctx.dp(8), ctx.dp(4))
            isClickable = true
            contentDescription = "Temps"
            setOnClickListener { stopAlarm() }
        }
        col.addView(display, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(86)).apply { topMargin = ctx.dp(6); bottomMargin = ctx.dp(8) })

        // Minuteur
        startKey = ReliefKey(ctx, "Démarrer", Pal.CORAIL, Pal.CORAIL_SOMBRE, Pal.ENCRE, 17f) { toggleTimer() }
        timerPanel = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            addView(ctx.row(add("+30 s", 30_000), add("+1 min", 60_000), add("+5 min", 300_000)))
            addView(ctx.row(add("+10 min", 600_000), add("+1 h", 3_600_000)).apply { (layoutParams as? LinearLayout.LayoutParams)?.topMargin = 0 },
                LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply { topMargin = ctx.dp(6) })
            addView(ctx.row(startKey, ReliefKey(ctx, "Zéro", Pal.ARDOISE, Pal.ARDOISE_SOMBRE, Pal.PAPIER, 17f) { stopAlarm(); timer.reset(); refresh() }),
                LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply { topMargin = ctx.dp(6) })
        }
        // Chronomètre
        chronoStart = ReliefKey(ctx, "Démarrer", Pal.CORAIL, Pal.CORAIL_SOMBRE, Pal.ENCRE, 17f) { toggleChrono() }
        laps = TextView(ctx).apply { setTextColor(Pal.ARDOISE); textSize = 15f; setPadding(ctx.dp(6), ctx.dp(4), ctx.dp(6), 0) }
        chronoPanel = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            addView(ctx.row(chronoStart,
                ReliefKey(ctx, "Tour", Pal.MENTHE, Pal.MENTHE_SOMBRE, Pal.ENCRE, 17f) { chrono.lap(); refresh() },
                ReliefKey(ctx, "Zéro", Pal.ARDOISE, Pal.ARDOISE_SOMBRE, Pal.PAPIER, 17f) { chrono.reset(); refresh() }))
            addView(ScrollView(ctx).apply { addView(laps) }, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        }
        val panels = android.widget.FrameLayout(ctx)
        panels.addView(timerPanel); panels.addView(chronoPanel)
        col.addView(panels, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))

        tone = try { ToneGenerator(AudioManager.STREAM_ALARM, 90) } catch (_: RuntimeException) { null }
        setMode(false)
        return col
    }

    private fun add(label: String, ms: Long) = ReliefKey(ctx, label, Pal.PAPIER, Pal.PAPIER_SOMBRE, Pal.ENCRE, 16f) {
        stopAlarm(); timer.add(ms); refresh(); if (timer.running) schedule()
    }

    private fun setMode(c: Boolean) {
        chronoMode = c
        modes.set(listOf("m" to "Minuteur", "c" to "Chrono"), if (c) "c" else "m") { setMode(it == "c") }
        timerPanel.visibility = if (c) View.GONE else View.VISIBLE
        chronoPanel.visibility = if (c) View.VISIBLE else View.GONE
        refresh()
        schedule()
    }

    private fun toggleTimer() {
        stopAlarm()
        if (timer.running) timer.pause() else if (!timer.start()) footer.text = "Ajoute du temps d'abord (+30 s, +1 min…)"
        refresh(); schedule()
    }

    private fun toggleChrono() {
        if (chrono.running) chrono.pause() else chrono.start()
        refresh(); schedule()
    }

    private fun schedule() { main.removeCallbacks(tick); main.post(tick) }

    private fun refresh() {
        if (chronoMode) {
            display.text = StopwatchModel.format(chrono.elapsed())
            chronoStart.text = if (chrono.running) "Pause" else if (chrono.elapsed() > 0) "Reprendre" else "Démarrer"
            laps.text = chrono.laps.mapIndexed { i, t -> "Tour ${chrono.laps.size - i}   ${StopwatchModel.format(t)}" }.joinToString("\n")
        } else {
            display.text = if (alarmLeft > 0) "Terminé !" else TimerModel.format(timer.remaining())
            startKey.text = when {
                timer.running -> "Pause"
                timer.remaining() > 0 && timer.remaining() < timer.durationMs -> "Reprendre"
                else -> "Démarrer"
            }
        }
        footer.text = when {
            alarmLeft > 0 -> "Touche l'écran pour arrêter l'alarme"
            timer.running && chronoMode -> "Minuteur en cours : ${TimerModel.format(timer.remaining())}"
            chrono.running && !chronoMode -> "Chrono en cours : ${StopwatchModel.format(chrono.elapsed())}"
            else -> "Continue même si tu changes d'appli"
        }
        footer.ellipsize = TextUtils.TruncateAt.END
    }

    private fun startAlarm() {
        bringToFront()
        if (chronoMode) setMode(false)
        alarmLeft = 15
        main.removeCallbacks(alarm); main.post(alarm)
    }

    private fun stopAlarm() {
        if (alarmLeft == 0) return
        alarmLeft = 0
        main.removeCallbacks(alarm)
        try { tone?.stopTone() } catch (_: RuntimeException) {}
        display.alpha = 1f
        refresh()
    }

    @Suppress("DEPRECATION")
    private fun vibrate() {
        val v = ctx.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator ?: return
        if (v.hasVibrator()) v.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 300, 150, 300), -1))
    }

    override fun onDetached() {
        main.removeCallbacksAndMessages(null)
        alarmLeft = 0
        tone?.release(); tone = null
    }
}
