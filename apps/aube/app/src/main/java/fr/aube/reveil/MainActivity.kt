package fr.aube.reveil

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.app.TimePickerDialog
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.text.Editable
import android.text.TextWatcher
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.View
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.Switch
import android.widget.TextView
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import java.time.format.DateTimeFormatter

class MainActivity : Activity() {

    private lateinit var p: Prefs
    private lateinit var clock: TextView
    private lateinit var next: TextView
    private lateinit var enabled: Switch
    private lateinit var daysRow: LinearLayout
    private lateinit var daysLabel: TextView
    private lateinit var preRow: LinearLayout
    private lateinit var bedtime: TextView
    private lateinit var warn: TextView
    private val preOptions = intArrayOf(0, 5, 10, 15, 20)
    private val hm = DateTimeFormatter.ofPattern("HH:mm")

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        if (Build.VERSION.SDK_INT >= 29) window.isNavigationBarContrastEnforced = false
        setContentView(R.layout.activity_main)
        p = Prefs(this)

        val content = findViewById<View>(R.id.content)
        ViewCompat.setOnApplyWindowInsetsListener(content) { v, ins ->
            val bars = ins.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.ime())
            v.setPadding(v.paddingLeft, bars.top + dp(20), v.paddingRight, bars.bottom + dp(28))
            ins
        }
        findViewById<SkyView>(R.id.sky).apply { dawn = 0.16f; sunRise = 0.04f }

        clock = findViewById(R.id.clock)
        next = findViewById(R.id.next)
        enabled = findViewById(R.id.enabled)
        daysRow = findViewById(R.id.days)
        daysLabel = findViewById(R.id.daysLabel)
        preRow = findViewById(R.id.prewake)
        bedtime = findViewById(R.id.bedtime)
        warn = findViewById(R.id.warn)

        clock.setOnClickListener { pickTime() }
        enabled.isChecked = p.enabled
        enabled.setOnCheckedChangeListener { v, on ->
            v.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
            p.enabled = on; apply(true)
        }

        buildDays()
        buildPrewake()

        val name = findViewById<EditText>(R.id.name)
        name.setText(p.name)
        name.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
            override fun onTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
            override fun afterTextChanged(s: Editable?) { p.name = s?.toString() ?: "" }
        })
        findViewById<Switch>(R.id.vibrate).apply {
            isChecked = p.vibrate
            setOnCheckedChangeListener { _, on -> p.vibrate = on }
        }
        findViewById<Switch>(R.id.snooze).apply {
            isChecked = p.snoozeAllowed
            setOnCheckedChangeListener { _, on -> p.snoozeAllowed = on }
        }
        findViewById<TextView>(R.id.preview).setOnClickListener {
            it.performHapticFeedback(Haptics.confirm)
            WakeService.start(this, WakeService.ACTION_PREVIEW)
        }
        warn.setOnClickListener { fixPermission() }
    }

    override fun onResume() {
        super.onResume()
        // Un réveil sonne mais l'écran plein n'a pas pu s'afficher : on y va.
        val s = WakeService.session
        if (s != null && !s.ended) { startActivity(Intent(this, WakeActivity::class.java)); return }
        if (Build.VERSION.SDK_INT >= 33 && !p.askedNotif &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            p.askedNotif = true
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        }
        apply()
        clock.removeCallbacks(refresher)
        clock.postDelayed(refresher, 20_000L)
    }

    override fun onPause() { clock.removeCallbacks(refresher); super.onPause() }

    private val refresher = object : Runnable {
        override fun run() { refreshInfo(); clock.postDelayed(this, 20_000L) }
    }

    override fun onRequestPermissionsResult(rc: Int, perms: Array<out String>, res: IntArray) {
        super.onRequestPermissionsResult(rc, perms, res); refreshWarning()
    }

    /** Enregistre + replanifie + rafraîchit l'affichage. */
    private fun apply(userEdit: Boolean = false, timeChanged: Boolean = false) {
        if (timeChanged) p.skipUntil = 0L
        if (userEdit) AlarmScheduler.cancelSnooze(this)
        AlarmScheduler.reschedule(this)
        clock.text = "%02d:%02d".format(p.hour, p.minute)
        enabled.isChecked = p.enabled
        clock.alpha = if (p.enabled) 1f else 0.55f
        for (i in 0 until 7) daysRow.getChildAt(i).isActivated = p.days and (1 shl i) != 0
        daysLabel.text = AlarmMath.daysLabel(p.days)
        for (i in preOptions.indices) preRow.getChildAt(i).isActivated = preOptions[i] == p.prewakeMin
        val bt = AlarmMath.bedtimes(p.hour, p.minute)
        bedtime.text = "Couche-toi vers ${bt[0].format(hm)} (9 h) ou ${bt[1].format(hm)} (7 h 30) " +
            "pour finir un cycle de sommeil pile au réveil."
        refreshInfo()
        refreshWarning()
    }

    private fun refreshInfo() {
        next.text = if (!p.enabled || p.nextWakeAt == 0L) "Réveil désactivé"
        else {
            val pre = if (p.prewakeMin > 0) " · l'aube commence ${p.prewakeMin} min avant" else ""
            "Sonne dans ${AlarmMath.formatIn(p.nextWakeAt - System.currentTimeMillis())}$pre"
        }
    }

    private fun refreshWarning() {
        val nm = getSystemService(NotificationManager::class.java)
        val msg = when {
            Build.VERSION.SDK_INT >= 33 &&
                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED ->
                "Autorise les notifications, sinon le réveil ne pourra pas s'afficher en plein écran. Touche ici."
            !AlarmScheduler.canExact(this) ->
                "Autorise les alarmes exactes pour sonner à la minute près. Touche ici."
            Build.VERSION.SDK_INT >= 34 && !nm.canUseFullScreenIntent() ->
                "Autorise l'affichage plein écran pour voir l'aube écran verrouillé. Touche ici."
            else -> null
        }
        warn.visibility = if (msg == null || !p.enabled) View.GONE else View.VISIBLE
        warn.text = msg ?: ""
    }

    private fun fixPermission() {
        val uri = Uri.parse("package:$packageName")
        val intent = when {
            Build.VERSION.SDK_INT >= 33 &&
                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED ->
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            !AlarmScheduler.canExact(this) && Build.VERSION.SDK_INT >= 31 ->
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, uri)
            Build.VERSION.SDK_INT >= 34 -> Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, uri)
            else -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, uri)
        }
        runCatching { startActivity(intent) }
            .onFailure { startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, uri)) }
    }

    private fun pickTime() {
        TimePickerDialog(this, R.style.Aube_Picker, { _, h, m ->
            val changed = h != p.hour || m != p.minute
            p.hour = h; p.minute = m; p.enabled = true
            apply(true, changed)
            clock.performHapticFeedback(Haptics.confirm)
        }, p.hour, p.minute, true).show()
    }

    private fun buildDays() {
        val letters = listOf("L", "M", "M", "J", "V", "S", "D")
        val names = listOf("lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche")
        daysRow.removeAllViews()
        for (i in 0 until 7) {
            val tv = TextView(this).apply {
                text = letters[i]
                contentDescription = names[i]
                gravity = Gravity.CENTER
                textSize = 15f
                setTextColor(resources.getColorStateList(R.color.chip_text, theme))
                background = getDrawable(R.drawable.bg_day)
                setOnClickListener {
                    it.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                    p.days = p.days xor (1 shl i); apply(true)
                }
            }
            val size = dp(40)
            daysRow.addView(tv, LinearLayout.LayoutParams(0, size, 1f).apply { setMargins(dp(3), 0, dp(3), 0) })
        }
    }

    private fun buildPrewake() {
        preRow.removeAllViews()
        for (v in preOptions) {
            val tv = TextView(this).apply {
                text = if (v == 0) "Non" else "$v min"
                gravity = Gravity.CENTER
                textSize = 14f
                setTextColor(resources.getColorStateList(R.color.chip_text, theme))
                background = getDrawable(R.drawable.bg_chip)
                setOnClickListener {
                    it.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                    p.prewakeMin = v; apply(true)
                }
            }
            preRow.addView(tv, LinearLayout.LayoutParams(0, dp(38), 1f).apply { setMargins(dp(3), 0, dp(3), 0) })
        }
    }

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()
}
