package fr.aube.reveil

import android.app.AlarmManager
import android.content.Intent
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowAlarmManager
import java.time.Instant
import java.time.ZoneId

/** Intégration : ce qui est réellement confié à AlarmManager. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class SchedulerTest {
    private val app = RuntimeEnvironment.getApplication()
    private val am = app.getSystemService(AlarmManager::class.java)
    private val shadow: ShadowAlarmManager get() = shadowOf(am)
    private val p = Prefs(app)

    @Before fun setUp() {
        p.enabled = true; p.hour = 7; p.minute = 0; p.days = 0b1111111; p.prewakeMin = 10; p.skipUntil = 0; p.lastRingWakeAt = 0
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
    }

    @Test fun withoutExactPermissionStillSchedules() {
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
        AlarmScheduler.reschedule(app)
        assertNotNull("même sans permission exacte, une alarme doit exister", ringAlarm())
    }

    private fun alarms() = shadow.scheduledAlarms
    private fun ringAlarm() = alarms().firstOrNull { shadowOf(it.operation).savedIntent.action == AlarmReceiver.ACTION_RING }
    private fun preAlarm() = alarms().firstOrNull { shadowOf(it.operation).savedIntent.action == AlarmReceiver.ACTION_PREWAKE }

    @Test fun schedulesAlarmClockAndPrewake() {
        AlarmScheduler.reschedule(app)
        val ring = ringAlarm(); val pre = preAlarm()
        assertNotNull("pas de sonnerie programmée", ring)
        assertNotNull("pas d'aube programmée", pre)
        assertNotNull("doit être un AlarmClock (exact + icône)", ring!!.alarmClockInfo)
        assertEquals(p.nextWakeAt, ring.triggerAtMs)
        assertEquals(p.nextWakeAt - 600_000L, pre!!.triggerAtMs)
        val local = Instant.ofEpochMilli(ring.triggerAtMs).atZone(ZoneId.systemDefault())
        assertEquals(7, local.hour); assertEquals(0, local.minute)
    }

    @Test fun rescheduleDoesNotDuplicate() {
        repeat(5) { AlarmScheduler.reschedule(app) }
        assertEquals(2, alarms().size)
    }

    @Test fun disableCancelsEverything() {
        AlarmScheduler.reschedule(app)
        p.enabled = false
        AlarmScheduler.reschedule(app)
        assertTrue(alarms().isEmpty())
        assertEquals(0L, p.nextWakeAt)
    }

    @Test fun wokeDuringDawnSkipsThisMorning() {
        AlarmScheduler.reschedule(app)
        val today = p.nextWakeAt
        p.skipUntil = today + 1_000L
        AlarmScheduler.reschedule(app) // ex. ouverture de l'appli juste après
        assertEquals(today + 24 * 3600_000L, p.nextWakeAt, 3600_000.0.toLong().toDouble())
        assertTrue(p.nextWakeAt > today)
    }

    @Test fun noPrewakeWhenDisabled() {
        p.prewakeMin = 0
        AlarmScheduler.reschedule(app)
        assertNotNull(ringAlarm()); assertNull(preAlarm())
    }

    @Test fun receiverRingReschedulesNextDayFirst() {
        AlarmScheduler.reschedule(app)
        val wakeAt = p.nextWakeAt
        val i = Intent(app, AlarmReceiver::class.java).setAction(AlarmReceiver.ACTION_RING)
            .putExtra(WakeService.EXTRA_WAKE_AT, wakeAt)
        AlarmReceiver().onReceive(app, i)
        assertTrue("demain doit déjà être programmé", p.nextWakeAt > wakeAt)
        assertTrue(p.enabled)
    }

    @Test fun onceAlarmDisablesItselfWhenRinging() {
        p.days = 0
        AlarmScheduler.reschedule(app)
        val i = Intent(app, AlarmReceiver::class.java).setAction(AlarmReceiver.ACTION_RING)
            .putExtra(WakeService.EXTRA_WAKE_AT, p.nextWakeAt)
        AlarmReceiver().onReceive(app, i)
        assertFalse(p.enabled)
        assertNull(ringAlarm())
    }

    private fun assertEquals(expected: Long, actual: Long, tolerance: Double) =
        assertTrue("attendu ~$expected, obtenu $actual", kotlin.math.abs(expected - actual) <= tolerance)

    @Test fun ringIgnoredWhenAlreadyUpDuringDawn() {
        AlarmScheduler.reschedule(app)
        val wakeAt = p.nextWakeAt
        p.skipUntil = wakeAt + 1_000L
        AlarmReceiver().onReceive(app, Intent(app, AlarmReceiver::class.java).setAction(AlarmReceiver.ACTION_RING)
            .putExtra(WakeService.EXTRA_WAKE_AT, wakeAt))
        assertTrue("aucun service ne doit démarrer", shadowOf(app).peekNextStartedService() == null)
    }

    @Test fun clockStepBackAfterRingDoesNotRingTwice() {
        AlarmScheduler.reschedule(app)
        val wakeAt = p.nextWakeAt
        AlarmReceiver().onReceive(app, Intent(app, AlarmReceiver::class.java).setAction(AlarmReceiver.ACTION_RING)
            .putExtra(WakeService.EXTRA_WAKE_AT, wakeAt))
        // TIME_SET : l'horloge recule juste avant 7:00 → BootReceiver replanifie depuis "maintenant"
        AlarmScheduler.reschedule(app, wakeAt - 5_000L)
        assertTrue("7:00 ne doit pas être reprogrammé le même jour", p.nextWakeAt > wakeAt)
    }

    @Test fun disablingCancelsPendingSnooze() {
        AlarmScheduler.scheduleSnooze(app, 5)
        assertEquals(1, alarms().count { shadowOf(it.operation).savedIntent.getBooleanExtra(WakeService.EXTRA_SNOOZED, false) })
        p.enabled = false
        AlarmScheduler.reschedule(app)
        assertTrue(alarms().isEmpty())
    }
}
