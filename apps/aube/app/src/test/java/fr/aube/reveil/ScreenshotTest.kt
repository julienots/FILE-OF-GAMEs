package fr.aube.reveil

import android.graphics.Bitmap
import android.graphics.Canvas
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextView
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

/** Captures d'écran réelles (rendu natif) pour relecture visuelle. Pas d'assertion de pixels. */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w393dp-h852dp-xxhdpi")
class ScreenshotTest {

    private val dir = File(System.getProperty("aube.shots") ?: "build/shots").apply { mkdirs() }

    private fun save(v: View, name: String, w: Int = 1179, h: Int = 2556) {
        v.measure(View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY))
        v.layout(0, 0, w, h)
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        v.draw(Canvas(bmp))
        File(dir, "$name.png").outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    @Test fun main() {
        val p = Prefs(RuntimeEnvironment.getApplication())
        p.enabled = true; p.hour = 7; p.minute = 0
        val a = Robolectric.buildActivity(MainActivity::class.java).setup().get()
        save(a.window.decorView, "1-accueil")
        val scroll = (a.findViewById<View>(R.id.content).parent as View)
        scroll.scrollTo(0, 1400)
        save(a.window.decorView, "1b-accueil-bas")
    }

    private fun wake(dawn: Float, msg: String, hint: String, name: String, snooze: Boolean = false) {
        val ctx = Robolectric.buildActivity(MainActivity::class.java).setup().get()
        val root = LayoutInflater.from(ctx).inflate(R.layout.activity_wake, FrameLayout(ctx), false) as ViewGroup
        root.findViewById<SkyView>(R.id.sky).apply { this.dawn = dawn; sunRise = 0.06f + 0.30f * dawn }
        root.findViewById<TextView>(R.id.time).text = "06:58"
        root.findViewById<TextView>(R.id.date).text = "Lundi 14 décembre"
        root.findViewById<TextView>(R.id.msg).text = msg
        root.findViewById<TextView>(R.id.hint).text = hint
        root.findViewById<View>(R.id.snooze).visibility = if (snooze) View.VISIBLE else View.GONE
        save(root, name)
    }

    @Test fun wakeStates() {
        wake(0.06f, "Ton réveil est à 07:00.\nRien ne presse, laisse la lumière venir.", "Déjà réveillé ? Lève le soleil", "2-aube-debut")
        wake(0.45f, "Ton réveil est à 07:00.\nRien ne presse, laisse la lumière venir.", "Déjà réveillé ? Lève le soleil", "3-aube-milieu")
        wake(0.85f, "C'est l'heure.", "Glisse vers le haut pour lever le soleil", "4-sonnerie", snooze = true)
    }

    @Test fun morning() {
        val p = Prefs(RuntimeEnvironment.getApplication())
        p.name = "Julien"; p.streak = 4; p.bestStreak = 9
        p.lastWakeAt = System.currentTimeMillis() - 60_000L; p.lastOnTime = true
        val a = Robolectric.buildActivity(MorningActivity::class.java).setup().get()
        save(a.window.decorView, "5-matin")
    }
}
