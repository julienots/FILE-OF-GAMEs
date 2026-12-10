package com.superessence.fenetres.overlay

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.content.res.Configuration
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.view.WindowManager
import android.widget.Toast
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import com.superessence.fenetres.R
import com.superessence.fenetres.ui.MainActivity
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

/** Service de premier plan qui garde les fenêtres affichées par-dessus les autres applis. */
class FloatingService : Service() {

    companion object {
        private const val ACTION_OPEN = "ouvrir"
        private const val ACTION_CLOSE_ALL = "tout_fermer"
        private const val EXTRA_KIND = "type"
        private const val EXTRA_URI = "uri"
        private const val CHANNEL = "fenetres"
        private const val NOTIF_ID = 7

        private val _open = MutableStateFlow<Set<WindowKind>>(emptySet())
        val openWindows: StateFlow<Set<WindowKind>> = _open

        fun open(ctx: Context, kind: WindowKind, data: android.net.Uri? = null) {
            val i = Intent(ctx, FloatingService::class.java).setAction(ACTION_OPEN).putExtra(EXTRA_KIND, kind.name)
            if (data != null) i.putExtra(EXTRA_URI, data.toString())
            ContextCompat.startForegroundService(ctx, i)
        }

        fun closeAll(ctx: Context) {
            if (_open.value.isEmpty()) return
            ctx.startService(Intent(ctx, FloatingService::class.java).setAction(ACTION_CLOSE_ALL))
        }
    }

    private lateinit var wm: WindowManager
    private val windows = linkedMapOf<WindowKind, FloatingWindow>()

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        wm = getSystemService(WINDOW_SERVICE) as WindowManager
        createChannel()
        val type = if (Build.VERSION.SDK_INT >= 34) ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE else 0
        ServiceCompat.startForeground(this, NOTIF_ID, buildNotification(), type)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_OPEN -> {
                val kind = intent.getStringExtra(EXTRA_KIND)?.let { runCatching { WindowKind.valueOf(it) }.getOrNull() }
                val uri = intent.getStringExtra(EXTRA_URI)?.let { android.net.Uri.parse(it) }
                if (kind != null) show(kind, uri)
            }
            ACTION_CLOSE_ALL -> closeEverything()
        }
        stopIfEmpty()
        return START_NOT_STICKY
    }

    private fun show(kind: WindowKind, uri: android.net.Uri?) {
        windows[kind]?.let {
            it.bringToFront()
            if (uri != null) (it as? VideoWindow)?.load(uri)
            return
        }
        if (!Settings.canDrawOverlays(this)) {
            Toast.makeText(this, "Autorisation d'affichage par-dessus les applis manquante", Toast.LENGTH_LONG).show()
            return
        }
        val w = when (kind) {
            WindowKind.NOTES -> NotepadWindow(this, wm, ::onWindowClosed)
            WindowKind.CALC -> CalculatorWindow(this, wm, ::onWindowClosed)
            WindowKind.TIMER -> TimerWindow(this, wm, ::onWindowClosed)
            WindowKind.CONVERT -> ConverterWindow(this, wm, ::onWindowClosed)
            WindowKind.VIDEO -> VideoWindow(this, wm, ::onWindowClosed)
            WindowKind.APPS -> AppsWindow(this, wm, ::onWindowClosed)
        }
        if (w.attach()) {
            if (uri != null) (w as? VideoWindow)?.load(uri)
            windows[kind] = w
            publish()
        } else {
            Toast.makeText(this, "Impossible d'afficher la fenêtre", Toast.LENGTH_LONG).show()
        }
    }

    private fun onWindowClosed(w: FloatingWindow) {
        windows.remove(w.kind)
        publish()
        stopIfEmpty()
    }

    private fun closeEverything() {
        windows.values.toList().forEach { it.detach() }
        windows.clear()
        publish()
    }

    private fun stopIfEmpty() {
        if (windows.isEmpty()) {
            ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
            stopSelf()
        }
    }

    private fun publish() {
        _open.value = windows.keys.toSet()
        if (windows.isNotEmpty()) {
            val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            try { nm.notify(NOTIF_ID, buildNotification()) } catch (_: SecurityException) {}
        }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        windows.values.forEach { it.onScreenChanged() }
    }

    override fun onDestroy() {
        closeEverything()
        super.onDestroy()
    }

    private fun createChannel() {
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL, "Fenêtres ouvertes", NotificationManager.IMPORTANCE_LOW).apply {
                description = "Indique quand des fenêtres flottantes sont affichées"
                setShowBadge(false)
            }
        )
    }

    private fun buildNotification(): Notification {
        val n = windows.size
        val text = when (n) {
            0 -> "Ouverture…"
            1 -> "1 fenêtre ouverte"
            else -> "$n fenêtres ouvertes"
        }
        val openApp = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val closeAll = PendingIntent.getService(
            this, 1, Intent(this, FloatingService::class.java).setAction(ACTION_CLOSE_ALL),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_notif)
            .setContentTitle("Fenêtres Flottantes")
            .setContentText(text)
            .setOngoing(true)
            .setSilent(true)
            .setContentIntent(openApp)
            .addAction(0, "Tout fermer", closeAll)
            .build()
    }
}
