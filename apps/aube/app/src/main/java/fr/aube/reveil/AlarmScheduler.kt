package fr.aube.reveil

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import java.time.Instant
import java.time.ZoneId

object AlarmScheduler {
    private const val RC_RING = 1
    private const val RC_PREWAKE = 2
    private const val RC_SNOOZE = 3

    private fun am(ctx: Context) = ctx.getSystemService(AlarmManager::class.java)

    fun canExact(ctx: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am(ctx).canScheduleExactAlarms()

    private fun receiverPi(ctx: Context, rc: Int, action: String, wakeAt: Long, snoozed: Boolean = false): PendingIntent {
        val i = Intent(ctx, AlarmReceiver::class.java)
            .setAction(action)
            .putExtra(WakeService.EXTRA_WAKE_AT, wakeAt)
            .putExtra(WakeService.EXTRA_SNOOZED, snoozed)
        return PendingIntent.getBroadcast(ctx, rc, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    private fun showPi(ctx: Context): PendingIntent =
        PendingIntent.getActivity(
            ctx, 0, Intent(ctx, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    /**
     * (Re)planifie le prochain réveil après [afterMs].
     * On passe une borne > maintenant quand le réveil du jour vient d'être levé pendant l'aube,
     * pour ne pas le reprogrammer le même matin.
     */
    fun reschedule(ctx: Context, afterMs: Long = System.currentTimeMillis()) {
        val p = Prefs(ctx)
        val am = am(ctx)
        am.cancel(receiverPi(ctx, RC_RING, AlarmReceiver.ACTION_RING, 0))
        am.cancel(receiverPi(ctx, RC_PREWAKE, AlarmReceiver.ACTION_PREWAKE, 0))
        if (!p.enabled) { p.nextWakeAt = 0L; cancelSnooze(ctx); return }

        val zone = ZoneId.systemDefault()
        val after = Instant.ofEpochMilli(maxOf(afterMs, p.skipUntil, p.lastRingWakeAt + 1_000L)).atZone(zone)
        val next = AlarmMath.nextTrigger(after, p.hour, p.minute, p.days)
        val wakeAt = next.toInstant().toEpochMilli()
        p.nextWakeAt = wakeAt

        val ring = receiverPi(ctx, RC_RING, AlarmReceiver.ACTION_RING, wakeAt)
        if (canExact(ctx)) {
            am.setAlarmClock(AlarmManager.AlarmClockInfo(wakeAt, showPi(ctx)), ring)
        } else {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, wakeAt, ring)
        }

        val pre = AlarmMath.prewakeStart(wakeAt, p.prewakeMin, System.currentTimeMillis())
        if (pre != null) {
            val pi = receiverPi(ctx, RC_PREWAKE, AlarmReceiver.ACTION_PREWAKE, wakeAt)
            if (canExact(ctx)) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, pre, pi)
            else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, pre, pi)
        }
    }

    fun scheduleSnooze(ctx: Context, minutes: Int = 5) {
        val at = System.currentTimeMillis() + minutes * 60_000L
        val pi = receiverPi(ctx, RC_SNOOZE, AlarmReceiver.ACTION_RING, at, snoozed = true)
        val am = am(ctx)
        if (canExact(ctx)) am.setAlarmClock(AlarmManager.AlarmClockInfo(at, showPi(ctx)), pi)
        else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
    }

    fun cancelSnooze(ctx: Context) {
        am(ctx).cancel(receiverPi(ctx, RC_SNOOZE, AlarmReceiver.ACTION_RING, 0, true))
    }
}
