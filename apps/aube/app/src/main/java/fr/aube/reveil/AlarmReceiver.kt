package fr.aube.reveil

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class AlarmReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_RING = "fr.aube.reveil.alarm.RING"
        const val ACTION_PREWAKE = "fr.aube.reveil.alarm.PREWAKE"
    }

    override fun onReceive(ctx: Context, intent: Intent) {
        val wakeAt = intent.getLongExtra(WakeService.EXTRA_WAKE_AT, System.currentTimeMillis())
        val snoozed = intent.getBooleanExtra(WakeService.EXTRA_SNOOZED, false)
        val p = Prefs(ctx)

        when (intent.action) {
            ACTION_PREWAKE -> {
                if (wakeAt < p.skipUntil) return
                safeStart(ctx, WakeService.ACTION_PREWAKE, wakeAt, false)
            }
            ACTION_RING -> {
                // Déjà levé pendant l'aube (diffusion partie avant l'annulation) : on ne resonne pas.
                if (!snoozed && wakeAt < p.skipUntil) return
                if (!snoozed) {
                    p.lastRingWakeAt = wakeAt
                    // On programme tout de suite le suivant : même si l'appli plante, demain sonnera.
                    if (p.days == 0) { p.enabled = false; AlarmScheduler.reschedule(ctx) }
                    else AlarmScheduler.reschedule(ctx, wakeAt + 1_000L)
                }
                safeStart(ctx, WakeService.ACTION_RING, wakeAt, snoozed)
            }
        }
    }

    /** Si le système refuse le service (ex. alarme inexacte Android 12), la notif sonne d'elle-même. */
    private fun safeStart(ctx: Context, action: String, wakeAt: Long, snoozed: Boolean) {
        try {
            WakeService.start(ctx, action, wakeAt, snoozed)
        } catch (e: Exception) {
            if (action == WakeService.ACTION_RING) WakeService.fallbackAlarmNotification(ctx)
        }
    }
}

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        WakeService.restoreStaleVolume(ctx)
        AlarmScheduler.reschedule(ctx)
    }
}
