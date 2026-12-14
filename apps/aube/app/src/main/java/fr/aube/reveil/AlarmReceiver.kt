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
            ACTION_PREWAKE -> WakeService.start(ctx, WakeService.ACTION_PREWAKE, wakeAt)
            ACTION_RING -> {
                if (!snoozed) {
                    // On programme tout de suite le suivant : même si l'appli plante, demain sonnera.
                    if (p.days == 0) { p.enabled = false; AlarmScheduler.reschedule(ctx) }
                    else AlarmScheduler.reschedule(ctx, wakeAt + 1_000L)
                }
                WakeService.start(ctx, WakeService.ACTION_RING, wakeAt, snoozed)
            }
        }
    }
}

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        AlarmScheduler.reschedule(ctx)
    }
}
