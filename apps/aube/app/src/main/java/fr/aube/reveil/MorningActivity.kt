package fr.aube.reveil

import android.app.Activity
import android.app.KeyguardManager
import android.os.Build
import android.os.Bundle
import android.view.HapticFeedbackConstants
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import java.text.SimpleDateFormat
import java.time.LocalDate
import java.util.Date
import java.util.Locale

object MorningLines {
    /** Phrases courtes, sobres. Une par jour, sans répétition rapprochée. */
    val lines = listOf(
        "Ton corps a récupéré toute la nuit. Il est prêt, toi aussi.",
        "Le plus dur, c'était de se lever. C'est fait.",
        "Un verre d'eau, la lumière du jour, et la machine démarre.",
        "Personne ne t'oblige à être au top tout de suite. Juste à avancer.",
        "Les bonnes journées commencent souvent par une petite victoire. Tu viens d'en avoir une.",
        "La régularité bat la motivation. Tu es là, à l'heure.",
        "Dix minutes de calme maintenant valent mieux qu'une heure de course plus tard.",
        "Respire, étire-toi, et prends la journée dans l'ordre.",
        "Hier est fini. Aujourd'hui est encore entier.",
        "Tes muscles ont réparé ce que tu leur as demandé hier. Remercie-les en bougeant un peu.",
        "Commence par une chose simple. Le reste suivra.",
        "Lève la tête, ouvre les volets. Le jour fait la moitié du travail.",
        "Ce matin compte autant que les autres. Fais-le bien.",
        "Pas besoin d'être pressé pour être efficace.",
    )

    fun forDay(epochDay: Long): String = lines[Math.floorMod(epochDay * 7L + 3L, lines.size.toLong()).toInt()]
}

class MorningActivity : Activity() {

    private data class Step(val title: String, val sub: String, val breath: Boolean = false)

    private val steps = listOf(
        Step("Un grand verre d'eau", "Tu sors de 7 à 9 h sans boire."),
        Step("Ouvre les volets", "La lumière du jour cale ton horloge interne."),
        Step("3 respirations profondes", "Inspire 4 s, expire 6 s. Touche pour commencer.", breath = true),
        Step("60 s de mobilité", "Cercles d'épaules, chat-vache, squat profond tenu."),
    )
    private val done = BooleanArray(steps.size)

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        if (Build.VERSION.SDK_INT >= 27) setShowWhenLocked(true)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        if (Build.VERSION.SDK_INT >= 29) window.isNavigationBarContrastEnforced = false
        setContentView(R.layout.activity_morning)

        val sky = findViewById<SkyView>(R.id.sky)
        sky.dawn = 0.86f
        sky.sunRise = 1.04f
        sky.sunX = 0.84f
        sky.showStars = false

        val root = findViewById<View>(R.id.content)
        ViewCompat.setOnApplyWindowInsetsListener(root) { v, ins ->
            val bars = ins.getInsets(WindowInsetsCompat.Type.systemBars())
            v.setPadding(v.paddingLeft, bars.top + dp(28), v.paddingRight, bars.bottom + dp(28))
            ins
        }

        val p = Prefs(this)
        val now = Date()
        val hour = SimpleDateFormat("H", Locale.FRANCE).format(now).toInt()
        val hello = if (hour < 12) "Bonjour" else "Salut"
        findViewById<TextView>(R.id.hello).text = if (p.name.isNotEmpty()) "$hello ${p.name}." else "$hello."
        findViewById<TextView>(R.id.date).text =
            SimpleDateFormat("EEEE d MMMM", Locale.FRANCE).format(now).replaceFirstChar { it.titlecase(Locale.FRANCE) }

        val summary = findViewById<TextView>(R.id.summary)
        if (p.lastWakeAt > 0 && System.currentTimeMillis() - p.lastWakeAt < 3 * 3600_000L) {
            val at = SimpleDateFormat("HH:mm", Locale.FRANCE).format(Date(p.lastWakeAt))
            summary.text = if (p.lastOnTime) "Levé à $at, à l'heure." else "Levé à $at."
        } else summary.visibility = View.GONE

        val streak = findViewById<TextView>(R.id.streak)
        streak.text = when {
            p.streak <= 0 -> "Demain, on lance une série."
            p.streak == 1 -> "1 matin à l'heure. Le début d'une série."
            else -> "${p.streak} matins à l'heure d'affilée" + if (p.bestStreak > p.streak) " · record ${p.bestStreak}" else ""
        }

        findViewById<TextView>(R.id.quote).text = MorningLines.forDay(LocalDate.now().toEpochDay())

        val list = findViewById<LinearLayout>(R.id.steps)
        val breath = findViewById<BreathView>(R.id.breath)
        val inf = LayoutInflater.from(this)
        steps.forEachIndexed { i, st ->
            val row = inf.inflate(R.layout.item_step, list, false) as ViewGroup
            title0(row).text = st.title
            row.findViewById<TextView>(R.id.sub).text = st.sub
            val check = row.findViewById<View>(R.id.check)
            val title = row.findViewById<TextView>(R.id.title)
            fun mark(v: Boolean) {
                done[i] = v
                check.isActivated = v
                title.alpha = if (v) 0.6f else 1f
                updateFooter()
            }
            row.setOnClickListener {
                it.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                if (st.breath && !done[i]) {
                    breath.visibility = View.VISIBLE
                    breath.start { mark(true); breath.postDelayed({ breath.visibility = View.GONE }, 600) }
                } else mark(!done[i])
            }
            list.addView(row)
        }

        findViewById<TextView>(R.id.go).setOnClickListener {
            val km = getSystemService(KeyguardManager::class.java)
            if (km.isKeyguardLocked) {
                km.requestDismissKeyguard(this, object : KeyguardManager.KeyguardDismissCallback() {
                    override fun onDismissSucceeded() { finishAndRemoveTask() }
                    override fun onDismissCancelled() { finishAndRemoveTask() }
                    override fun onDismissError() { finishAndRemoveTask() }
                })
            } else finishAndRemoveTask()
        }
        updateFooter()
    }

    private fun updateFooter() {
        val n = done.count { it }
        val go = findViewById<TextView>(R.id.go)
        go.text = if (n == steps.size) "Prêt. C'est parti" else "C'est parti"
    }

    private fun title0(row: View): TextView = row.findViewById(R.id.title)

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()
}
