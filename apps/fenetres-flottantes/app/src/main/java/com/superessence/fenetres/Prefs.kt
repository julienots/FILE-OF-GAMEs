package com.superessence.fenetres

import android.content.Context
import com.superessence.fenetres.overlay.WinRect

/**
 * Données persistantes. SharedPreferences écrit de façon atomique (fichier de secours),
 * une coupure brutale ne laisse donc jamais un fichier à moitié écrit.
 */
class Prefs(context: Context) {
    private val sp = context.applicationContext.getSharedPreferences("ff_prefs", Context.MODE_PRIVATE)

    init { migrate() }

    private fun migrate() {
        val v = sp.getInt(KEY_VERSION, 0)
        if (v < SAVE_VERSION) sp.edit().putInt(KEY_VERSION, SAVE_VERSION).apply()
    }

    var introSeen: Boolean
        get() = sp.getBoolean("intro_vue", false)
        set(value) { sp.edit().putBoolean("intro_vue", value).apply() }

    var soundOn: Boolean
        get() = sp.getBoolean("sons", true)
        set(value) { sp.edit().putBoolean("sons", value).apply() }

    var notifAsked: Boolean
        get() = sp.getBoolean("notif_demandee", false)
        set(value) { sp.edit().putBoolean("notif_demandee", value).apply() }

    var note: String
        get() = sp.getString("note_texte", "") ?: ""
        set(value) { sp.edit().putString("note_texte", value).apply() }

    fun saveNoteNow(value: String) { sp.edit().putString("note_texte", value).commit() }

    fun str(key: String, def: String = ""): String = sp.getString(key, def) ?: def
    fun putStr(key: String, value: String) { sp.edit().putString(key, value).apply() }
    fun long(key: String): Long = sp.getLong(key, 0L)
    fun putLong(key: String, value: Long) { sp.edit().putLong(key, value).apply() }
    fun bool(key: String, def: Boolean = false): Boolean = sp.getBoolean(key, def)
    fun putBool(key: String, value: Boolean) { sp.edit().putBoolean(key, value).apply() }

    var videoUri: String
        get() = str("video_uri")
        set(value) { putStr("video_uri", value); putLong("video_pos", 0L) }

    fun loadRect(kind: String): WinRect? {
        if (!sp.contains("$kind.w")) return null
        return WinRect(sp.getInt("$kind.x", 0), sp.getInt("$kind.y", 0), sp.getInt("$kind.w", 0), sp.getInt("$kind.h", 0))
    }

    fun saveRect(kind: String, r: WinRect) {
        sp.edit().putInt("$kind.x", r.x).putInt("$kind.y", r.y).putInt("$kind.w", r.w).putInt("$kind.h", r.h).apply()
    }

    companion object {
        const val SAVE_VERSION = 1
        private const val KEY_VERSION = "version_sauvegarde"
    }
}
