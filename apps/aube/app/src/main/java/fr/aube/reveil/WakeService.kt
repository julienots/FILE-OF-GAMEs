package fr.aube.reveil

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import java.time.LocalDate
import kotlin.math.abs
import kotlin.math.ceil

/** Lecture temps réel du synthé sur le flux ALARME. */
class SynthPlayer {
    val synth = Synth()
    private var track: AudioTrack? = null
    @Volatile private var running = false
    private var thread: Thread? = null

    fun start() {
        val sr = synth.sampleRate
        val min = AudioTrack.getMinBufferSize(sr, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_FLOAT)
        val t = AudioTrack.Builder()
            .setAudioAttributes(WakeService.alarmAttrs())
            .setAudioFormat(
                AudioFormat.Builder().setSampleRate(sr)
                    .setEncoding(AudioFormat.ENCODING_PCM_FLOAT)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build(),
            )
            .setBufferSizeInBytes(maxOf(min, 8192 * 4))
            .setTransferMode(AudioTrack.MODE_STREAM)
            .build()
        track = t
        running = true
        t.play()
        thread = Thread({
            Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO)
            val buf = FloatArray(1024)
            while (running) {
                synth.render(buf)
                if (t.write(buf, 0, buf.size, AudioTrack.WRITE_BLOCKING) < 0) break
            }
        }, "aube-synth").also { it.start() }
    }

    fun fadeOut() { synth.masterTarget = 0f }

    fun stop() {
        running = false
        thread?.join(600)
        runCatching { track?.stop() }
        runCatching { track?.release() }
        track = null
    }
}

enum class Outcome { DISMISSED, SNOOZED, MISSED }

class WakeService : Service() {

    class Session(val tl: WakeTimeline, val preview: Boolean, val snoozed: Boolean) {
        @Volatile var ended = false
        @Volatile var phase = Phase.PREWAKE
        val wakeAt get() = tl.wakeAtMs
    }

    companion object {
        const val ACTION_PREWAKE = "fr.aube.reveil.svc.PREWAKE"
        const val ACTION_RING = "fr.aube.reveil.svc.RING"
        const val ACTION_PREVIEW = "fr.aube.reveil.svc.PREVIEW"
        const val ACTION_DISMISS = "fr.aube.reveil.svc.DISMISS"
        const val ACTION_SNOOZE = "fr.aube.reveil.svc.SNOOZE"
        const val EXTRA_WAKE_AT = "wakeAt"
        const val EXTRA_SNOOZED = "snoozed"
        const val CH_WAKE = "aube_wake"
        const val CH_INFO = "aube_info"
        private const val NOTIF = 7
        private const val NOTIF_MISSED = 8
        private const val NOTIF_ALERT = 9
        private const val NOTIF_FALLBACK = 10
        const val CH_FALLBACK = "aube_fallback"

        /** Restaure le volume alarme laissé au max par un processus tué en pleine sonnerie. */
        fun restoreStaleVolume(ctx: Context) {
            val p = Prefs(ctx)
            val v = p.savedVolume
            if (v >= 0 && session == null) {
                runCatching { ctx.getSystemService(AudioManager::class.java).setStreamVolume(AudioManager.STREAM_ALARM, v, 0) }
                p.savedVolume = -1
            }
        }

        /** Dernier recours si le service ne peut pas démarrer : notification qui sonne elle-même en boucle. */
        fun fallbackAlarmNotification(ctx: Context) {
            runCatching {
                val nm = ctx.getSystemService(NotificationManager::class.java)
                val uri = android.media.RingtoneManager.getDefaultUri(android.media.RingtoneManager.TYPE_ALARM)
                nm.createNotificationChannel(
                    NotificationChannel(CH_FALLBACK, "Réveil (secours)", NotificationManager.IMPORTANCE_HIGH).apply {
                        setSound(uri, alarmAttrs()); enableVibration(true)
                        lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                    },
                )
                val open = PendingIntent.getActivity(
                    ctx, 13, Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                val n = NotificationCompat.Builder(ctx, CH_FALLBACK)
                    .setSmallIcon(R.drawable.ic_notif)
                    .setContentTitle("C'est l'heure")
                    .setContentText("Touche pour arrêter.")
                    .setCategory(NotificationCompat.CATEGORY_ALARM)
                    .setPriority(NotificationCompat.PRIORITY_MAX)
                    .setFullScreenIntent(open, true)
                    .setContentIntent(open)
                    .setAutoCancel(true)
                    .build().apply { flags = flags or Notification.FLAG_INSISTENT }
                nm.notify(NOTIF_FALLBACK, n)
            }
        }

        @Volatile var session: Session? = null
            private set

        fun alarmAttrs(): AudioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()

        fun start(ctx: Context, action: String, wakeAt: Long = 0L, snoozed: Boolean = false) {
            val i = Intent(ctx, WakeService::class.java).setAction(action)
                .putExtra(EXTRA_WAKE_AT, wakeAt).putExtra(EXTRA_SNOOZED, snoozed)
            if (action == ACTION_DISMISS || action == ACTION_SNOOZE) ctx.startService(i)
            else ContextCompat.startForegroundService(ctx, i)
        }

        fun ensureChannels(ctx: Context) {
            val nm = ctx.getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(
                NotificationChannel(CH_WAKE, "Réveil", NotificationManager.IMPORTANCE_HIGH).apply {
                    description = "Affiche le réveil en plein écran"
                    setSound(null, null)
                    enableVibration(false)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                },
            )
            nm.createNotificationChannel(
                NotificationChannel(CH_INFO, "Infos", NotificationManager.IMPORTANCE_DEFAULT).apply {
                    description = "Réveil manqué"
                },
            )
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var player: SynthPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var focus: AudioFocusRequest? = null
    private var savedVolume = -1
    private var lastPhase: Phase? = null
    private var ringtone: android.media.Ringtone? = null

    private fun startFallbackRingtone() {
        runCatching {
            val uri = android.media.RingtoneManager.getDefaultUri(android.media.RingtoneManager.TYPE_ALARM)
                ?: android.media.RingtoneManager.getDefaultUri(android.media.RingtoneManager.TYPE_RINGTONE)
            ringtone = android.media.RingtoneManager.getRingtone(this, uri)?.apply {
                audioAttributes = alarmAttrs()
                if (Build.VERSION.SDK_INT >= 28) isLooping = true
                play()
            }
        }
        if (Prefs(this).vibrate) vibrate(longArrayOf(0, 500, 450), intArrayOf(0, 200, 0))
    }

    private val audio by lazy { getSystemService(AudioManager::class.java) }
    private val vibrator: Vibrator by lazy {
        if (Build.VERSION.SDK_INT >= 31) getSystemService(VibratorManager::class.java).defaultVibrator
        else @Suppress("DEPRECATION") getSystemService(Vibrator::class.java)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val now = System.currentTimeMillis()
        val wakeAt = intent?.getLongExtra(EXTRA_WAKE_AT, now) ?: now
        val snoozed = intent?.getBooleanExtra(EXTRA_SNOOZED, false) ?: false
        val current = session

        when (intent?.action) {
            ACTION_PREWAKE -> {
                if (current == null || current.ended || current.preview) {
                    if (current != null) teardown(stop = false)
                    begin(WakeTimeline(now, wakeAt), preview = false, snoozed = false)
                } else promoteForeground(current)
            }
            ACTION_RING -> {
                if (current != null && !current.preview && !snoozed && abs(current.wakeAt - wakeAt) < 120_000L) {
                    // Aube en cours : la timeline enchaîne seule. Session déjà levée : on ne resonne pas.
                    promoteForeground(current)
                } else {
                    if (current != null) teardown(stop = false)
                    // Sonnerie en retard (téléphone éteint…) : la timeline part de maintenant.
                    begin(WakeTimeline(now, now), preview = false, snoozed = snoozed)
                }
            }
            ACTION_PREVIEW -> {
                if (current != null) teardown(stop = false)
                begin(
                    WakeTimeline(now, now + 20_000L, rampMs = 15_000L, insistAfterMs = 32_000L, giveUpAfterMs = 60_000L),
                    preview = true, snoozed = false,
                )
            }
            ACTION_DISMISS -> finish(Outcome.DISMISSED)
            ACTION_SNOOZE -> finish(Outcome.SNOOZED)
            else -> if (current == null) stopSelf()
        }
        return START_NOT_STICKY
    }

    // ---------- cycle de vie d'une session ----------
    private fun begin(tl: WakeTimeline, preview: Boolean, snoozed: Boolean) {
        val s = Session(tl, preview, snoozed)
        session = s
        lastPhase = null
        ensureChannels(this)
        promoteForeground(s)

        wakeLock = getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "aube:wake")
            .apply { acquire((tl.wakeAtMs - tl.startMs).coerceAtLeast(0L) + tl.giveUpAfterMs + 3 * 60_000L) }

        focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            .setAudioAttributes(alarmAttrs()).build().also { audio.requestAudioFocus(it) }

        raiseVolumeTo(if (s.tl.phase(System.currentTimeMillis()) == Phase.PREWAKE) 0.45f else 0.7f)
        player = try {
            SynthPlayer().also { it.start() }
        } catch (e: Exception) {
            // Audio refusé par le HAL / audioserver : sonnerie système d'alarme, jamais le silence.
            startFallbackRingtone(); null
        }
        handler.post(tick)

        if (preview) {
            startActivity(Intent(this, WakeActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
    }

    private val tick = object : Runnable {
        override fun run() {
            val s = session ?: return
            if (s.ended) return
            val now = System.currentTimeMillis()
            val ph = s.tl.phase(now)
            s.phase = ph
            player?.synth?.target = s.tl.intensity(now)
            if (ph != lastPhase) { lastPhase = ph; onPhase(s, ph) }
            if (!s.ended) handler.postDelayed(this, 200L)
        }
    }

    private fun onPhase(s: Session, ph: Phase) {
        val vib = Prefs(this).vibrate
        when (ph) {
            Phase.PREWAKE -> Unit
            Phase.RING -> {
                raiseVolumeTo(0.7f)
                if (!WakeActivity.visible) alertAgain(s)
                if (vib) vibrate(longArrayOf(0, 220, 160, 220, 1900), intArrayOf(0, 70, 0, 45, 0))
                notify(s)
            }
            Phase.INSIST -> {
                raiseVolumeTo(1f)
                if (!WakeActivity.visible) alertAgain(s)
                if (vib) vibrate(longArrayOf(0, 500, 450), intArrayOf(0, 255, 0))
                notify(s)
            }
            Phase.MISSED -> finish(Outcome.MISSED)
        }
    }

    private fun finish(outcome: Outcome) {
        val s = session
        if (s == null) { stopSelf(); return }
        if (s.ended) return
        s.ended = true
        handler.removeCallbacks(tick)
        runCatching { vibrator.cancel() }

        if (!s.preview) {
            val p = Prefs(this)
            val now = System.currentTimeMillis()
            when (outcome) {
                Outcome.DISMISSED -> {
                    val onTime = now <= s.wakeAt + 5 * 60_000L
                    val today = LocalDate.now().toEpochDay()
                    p.streak = AlarmMath.updateStreak(p.streak, p.lastOnTimeDay, today, onTime)
                    if (onTime) p.lastOnTimeDay = today
                    p.bestStreak = maxOf(p.bestStreak, p.streak)
                    p.lastWakeAt = now
                    p.lastOnTime = onTime
                    AlarmScheduler.cancelSnooze(this)
                    if (now < s.wakeAt) {
                        // Levé pendant l'aube : on annule la sonnerie de ce matin.
                        if (p.days == 0) p.enabled = false
                        p.skipUntil = s.wakeAt + 1_000L
                        AlarmScheduler.reschedule(this)
                    }
                }
                Outcome.SNOOZED -> AlarmScheduler.scheduleSnooze(this, 5)
                Outcome.MISSED -> {
                    p.streak = 0
                    notifyMissed()
                }
            }
        }

        player?.fadeOut()
        val started = System.currentTimeMillis()
        handler.post(object : Runnable {
            override fun run() {
                val silent = player?.synth?.isSilent() ?: true
                if (silent || System.currentTimeMillis() - started > 3_000L) teardown()
                else handler.postDelayed(this, 80L)
            }
        })
    }

    /** [stop] = false quand une nouvelle session remplace l'ancienne dans le même service. */
    private fun teardown(stop: Boolean = true) {
        handler.removeCallbacksAndMessages(null)
        session?.ended = true
        player?.stop(); player = null
        runCatching { ringtone?.stop() }; ringtone = null
        runCatching { getSystemService(NotificationManager::class.java).cancel(NOTIF_ALERT) }
        runCatching { vibrator.cancel() }
        restoreVolume()
        focus?.let { audio.abandonAudioFocusRequest(it) }; focus = null
        wakeLock?.let { if (it.isHeld) it.release() }; wakeLock = null
        session = null
        if (stop) {
            ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
            stopSelf()
        }
    }

    override fun onDestroy() {
        if (session != null) teardown()
        super.onDestroy()
    }

    // ---------- volume / vibration ----------
    private fun raiseVolumeTo(frac: Float) {
        runCatching {
            val max = audio.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            val cur = audio.getStreamVolume(AudioManager.STREAM_ALARM)
            if (savedVolume < 0) {
                val stale = Prefs(this).savedVolume
                savedVolume = if (stale >= 0) stale else cur
                Prefs(this).savedVolume = savedVolume
            }
            val want = ceil(max * frac).toInt().coerceIn(1, max)
            if (cur < want) audio.setStreamVolume(AudioManager.STREAM_ALARM, want, 0)
        }
    }

    private fun restoreVolume() {
        if (savedVolume >= 0) runCatching { audio.setStreamVolume(AudioManager.STREAM_ALARM, savedVolume, 0) }
        savedVolume = -1
        Prefs(this).savedVolume = -1
    }

    private fun vibrate(timings: LongArray, amps: IntArray) {
        runCatching {
            if (!vibrator.hasVibrator()) return
            val effect = if (vibrator.hasAmplitudeControl()) VibrationEffect.createWaveform(timings, amps, 0)
            else VibrationEffect.createWaveform(timings, 0)
            @Suppress("DEPRECATION")
            vibrator.vibrate(effect, alarmAttrs())
        }
    }

    // ---------- notifications ----------
    private fun promoteForeground(s: Session) {
        val type = if (Build.VERSION.SDK_INT >= 29) ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK else 0
        ServiceCompat.startForeground(this, NOTIF, buildNotif(s), type)
    }

    private fun notify(s: Session) {
        runCatching { getSystemService(NotificationManager::class.java).notify(NOTIF, buildNotif(s)) }
    }

    private fun buildNotif(s: Session): Notification {
        val wakePi = PendingIntent.getActivity(
            this, 10, Intent(this, WakeActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_USER_ACTION),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val dismissPi = PendingIntent.getService(
            this, 11, Intent(this, WakeService::class.java).setAction(ACTION_DISMISS),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val hhmm = java.text.SimpleDateFormat("HH:mm", java.util.Locale.FRANCE).format(java.util.Date(s.wakeAt))
        val (title, text) = when (s.tl.phase(System.currentTimeMillis())) {
            Phase.PREWAKE -> "L'aube se lève" to "Réveil à $hhmm. Prends ton temps."
            Phase.RING -> "Il est $hhmm" to "C'est l'heure. Lève le soleil."
            else -> "Debout !" to "Ton réveil insiste."
        }
        return NotificationCompat.Builder(this, CH_WAKE)
            .setSmallIcon(R.drawable.ic_notif)
            .setContentTitle(title)
            .setContentText(text)
            .setColor(0xFFFFB86B.toInt())
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setFullScreenIntent(wakePi, true)
            .setContentIntent(wakePi)
            .addAction(0, "Je suis levé", dismissPi)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .build()
    }

    /** Nouvelle notification (autre id) : relance l'écran plein écran que l'utilisateur a quitté. */
    private fun alertAgain(s: Session) {
        runCatching {
            val n = buildNotif(s)
            getSystemService(NotificationManager::class.java).notify(NOTIF_ALERT, n)
        }
    }

    private fun notifyMissed() {
        runCatching {
            val n = NotificationCompat.Builder(this, CH_INFO)
                .setSmallIcon(R.drawable.ic_notif)
                .setContentTitle("Réveil manqué")
                .setContentText("Il a sonné 20 minutes sans réponse. Vérifie le volume ce soir.")
                .setColor(0xFFFFB86B.toInt())
                .setAutoCancel(true)
                .setContentIntent(
                    PendingIntent.getActivity(
                        this, 12, Intent(this, MainActivity::class.java),
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                    ),
                )
                .build()
            getSystemService(NotificationManager::class.java).notify(NOTIF_MISSED, n)
        }
    }
}
