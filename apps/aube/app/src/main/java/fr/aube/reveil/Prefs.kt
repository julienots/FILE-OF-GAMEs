package fr.aube.reveil

import android.content.Context
import android.content.SharedPreferences

class Prefs(ctx: Context) {
    private val sp: SharedPreferences = storage(ctx).getSharedPreferences(NAME, Context.MODE_PRIVATE)

    companion object {
        private const val NAME = "aube"
        @Volatile private var migrated = false

        /** Stockage protégé par l'appareil : lisible au redémarrage avant le premier déverrouillage. */
        private fun storage(ctx: Context): Context {
            val app = ctx.applicationContext ?: ctx
            val dp = app.createDeviceProtectedStorageContext()
            if (!migrated) {
                synchronized(this) {
                    if (!migrated) { runCatching { dp.moveSharedPreferencesFrom(app, NAME) }; migrated = true }
                }
            }
            return dp
        }
    }

    private fun int(k: String, d: Int) = sp.getInt(k, d)
    private fun put(k: String, v: Int) = sp.edit().putInt(k, v).apply()

    var hour: Int get() = int("hour", 7); set(v) = put("hour", v)
    var minute: Int get() = int("minute", 0); set(v) = put("minute", v)
    /** bit 0 = lundi … bit 6 = dimanche ; 0 = une fois. */
    var days: Int get() = int("days", 0b0011111); set(v) = put("days", v)
    var prewakeMin: Int get() = int("prewake", 10); set(v) = put("prewake", v)
    var streak: Int get() = int("streak", 0); set(v) = put("streak", v)
    var bestStreak: Int get() = int("best", 0); set(v) = put("best", v)

    var enabled: Boolean
        get() = sp.getBoolean("enabled", false)
        set(v) = sp.edit().putBoolean("enabled", v).apply()
    var vibrate: Boolean
        get() = sp.getBoolean("vibrate", true)
        set(v) = sp.edit().putBoolean("vibrate", v).apply()
    var snoozeAllowed: Boolean
        get() = sp.getBoolean("snooze", false)
        set(v) = sp.edit().putBoolean("snooze", v).apply()
    var askedNotif: Boolean
        get() = sp.getBoolean("askedNotif", false)
        set(v) = sp.edit().putBoolean("askedNotif", v).apply()

    var name: String
        get() = sp.getString("name", "") ?: ""
        set(v) = sp.edit().putString("name", v.trim()).apply()

    var nextWakeAt: Long
        get() = sp.getLong("nextWakeAt", 0L)
        set(v) = sp.edit().putLong("nextWakeAt", v).apply()
    var lastOnTimeDay: Long
        get() = sp.getLong("lastOnTimeDay", -1L)
        set(v) = sp.edit().putLong("lastOnTimeDay", v).apply()
    var lastWakeAt: Long
        get() = sp.getLong("lastWakeAt", 0L)
        set(v) = sp.edit().putLong("lastWakeAt", v).apply()
    /** Levé pendant l'aube : ne pas reprogrammer avant cette date. */
    var skipUntil: Long
        get() = sp.getLong("skipUntil", 0L)
        set(v) = sp.edit().putLong("skipUntil", v).apply()
    /** Dernier réveil effectivement déclenché : plancher anti-double sonnerie (recul d'horloge réseau). */
    var lastRingWakeAt: Long
        get() = sp.getLong("lastRingWakeAt", 0L)
        set(v) = sp.edit().putLong("lastRingWakeAt", v).apply()
    /** Volume alarme d'origine, persisté pour le restaurer même si le processus est tué. */
    var savedVolume: Int
        get() = sp.getInt("savedVolume", -1)
        set(v) = sp.edit().putInt("savedVolume", v).commit().let { }
    var lastOnTime: Boolean
        get() = sp.getBoolean("lastOnTime", false)
        set(v) = sp.edit().putBoolean("lastOnTime", v).apply()
}
