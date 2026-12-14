package fr.aube.reveil

import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.Choreographer
import android.view.View
import android.view.WindowManager
import android.widget.TextView
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.pow
import kotlin.math.sin

class WakeActivity : Activity() {

    companion object { @Volatile var visible = false }

    private lateinit var sky: SkyView
    private lateinit var time: TextView
    private lateinit var date: TextView
    private lateinit var msg: TextView
    private lateinit var hint: TextView
    private lateinit var snooze: TextView
    private var leaving = false
    private val snoozeAllowed by lazy { Prefs(this).snoozeAllowed }
    private var lastBrightness = -1f
    private var lastMinute = -1L
    private val hhmm = SimpleDateFormat("HH:mm", Locale.FRANCE)
    private val dayFmt = SimpleDateFormat("EEEE d MMMM", Locale.FRANCE)

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        if (Build.VERSION.SDK_INT >= 27) { setShowWhenLocked(true); setTurnScreenOn(true) }
        @Suppress("DEPRECATION")
        window.addFlags(
            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                (if (Build.VERSION.SDK_INT < 27) WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON else 0),
        )
        WindowCompat.setDecorFitsSystemWindows(window, false)
        setContentView(R.layout.activity_wake)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            hide(WindowInsetsCompat.Type.systemBars())
            systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }

        sky = findViewById(R.id.sky)
        time = findViewById(R.id.time)
        date = findViewById(R.id.date)
        msg = findViewById(R.id.msg)
        hint = findViewById(R.id.hint)
        snooze = findViewById(R.id.snooze)

        sky.interactive = true
        sky.onDrag = { p -> hint.alpha = (1f - p * 1.4f).coerceIn(0f, 1f) }
        sky.onRaised = { wakeUp() }
        snooze.setOnClickListener {
            if (leaving) return@setOnClickListener
            leaving = true
            WakeService.start(this, WakeService.ACTION_SNOOZE)
            msg.text = "Dans 5 minutes. Pas une de plus."
            snooze.visibility = View.INVISIBLE
            hint.visibility = View.INVISIBLE
            time.postDelayed({ finishAndRemoveTask() }, 1400L)
        }
    }

    override fun onResume() {
        super.onResume()
        visible = true
        runCatching { getSystemService(android.app.NotificationManager::class.java).cancel(9) }
        Choreographer.getInstance().postFrameCallback(frame)
    }

    override fun onPause() {
        visible = false
        Choreographer.getInstance().removeFrameCallback(frame)
        super.onPause()
    }

    private val frame = object : Choreographer.FrameCallback {
        override fun doFrame(frameTimeNanos: Long) {
            update()
            Choreographer.getInstance().postFrameCallback(this)
        }
    }

    private fun update() {
        val s = WakeService.session
        if (s == null || (s.ended && !leaving)) { if (!leaving) finishAndRemoveTask(); return }
        if (leaving) return
        val now = System.currentTimeMillis()
        val phase = s.tl.phase(now)
        val dawn = s.tl.dawn(now)
        sky.dawn = dawn
        sky.sunRise = 0.06f + 0.30f * dawn

        val minute = now / 60_000L
        if (minute != lastMinute) {
            lastMinute = minute
            time.text = hhmm.format(Date(now))
            date.text = dayFmt.format(Date(now)).replaceFirstChar { it.titlecase(Locale.FRANCE) }
        }

        val wake = hhmm.format(Date(s.wakeAt))
        msg.text = when (phase) {
            Phase.PREWAKE -> "Ton réveil est à $wake.\nRien ne presse, laisse la lumière venir."
            Phase.RING -> "C'est l'heure."
            Phase.INSIST, Phase.MISSED -> "Allez, debout. Ta journée t'attend."
        }
        hint.text = if (phase == Phase.PREWAKE) "Déjà réveillé ? Lève le soleil" else "Glisse vers le haut pour lever le soleil"
        // Respiration douce de l'indice
        val pulse = 0.55f + 0.45f * (0.5f + 0.5f * sin(now / 650.0).toFloat())
        if (sky.dragProgress < 0.01f) hint.alpha = pulse

        val canSnooze = snoozeAllowed && !s.snoozed && !s.preview && phase != Phase.PREWAKE
        snooze.visibility = if (canSnooze) View.VISIBLE else View.GONE

        // Luminosité : simulateur d'aube
        val br = if (phase == Phase.PREWAKE) 0.02f + 0.83f * s.tl.prewakeProgress(now).pow(1.4f) else 0.85f
        if (kotlin.math.abs(br - lastBrightness) > 0.01f) {
            lastBrightness = br
            window.attributes = window.attributes.apply { screenBrightness = br }
        }
    }

    private fun wakeUp() {
        if (leaving) return
        leaving = true
        WakeService.start(this, WakeService.ACTION_DISMISS)
        hint.animate().alpha(0f).setDuration(250).start()
        snooze.animate().alpha(0f).setDuration(250).start()
        msg.animate().alpha(0f).setDuration(400).start()
        time.animate().translationY(-40f).alpha(0f).setStartDelay(150).setDuration(600).start()
        date.animate().translationY(-40f).alpha(0f).setStartDelay(150).setDuration(600).start()
        android.animation.ValueAnimator.ofFloat(sky.dawn, 0.9f).apply {
            duration = 900
            addUpdateListener { sky.dawn = it.animatedValue as Float }
            start()
        }
        sky.postDelayed({
            startActivity(Intent(this, MorningActivity::class.java))
            @Suppress("DEPRECATION")
            overridePendingTransition(android.R.anim.fade_in, android.R.anim.fade_out)
            finish()
        }, 950L)
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() { /* pas de sortie accidentelle */ }
}
