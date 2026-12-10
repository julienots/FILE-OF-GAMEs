package com.superessence.fenetres.overlay

import android.annotation.SuppressLint
import android.app.ActivityOptions
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Rect
import android.graphics.drawable.Drawable
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.text.Editable
import android.text.TextWatcher
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.AdapterView
import android.widget.BaseAdapter
import android.widget.EditText
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ListView
import android.widget.TextView
import android.widget.Toast
import com.superessence.fenetres.R
import java.text.Normalizer

/** Lanceur flottant : ouvre n'importe quelle appli, en fenêtre si le téléphone le permet. */
@SuppressLint("ClickableViewAccessibility")
class AppsWindow(ctx: Context, private val wmgr: android.view.WindowManager, onClosed: (FloatingWindow) -> Unit) :
    FloatingWindow(ctx, WindowKind.APPS, wmgr, onClosed) {

    override val title = "Applis"
    override val iconRes = R.drawable.ic_apps
    override val accent = Pal.CORAIL
    override val accentDark = Pal.CORAIL_SOMBRE
    override val tintIcon = true
    override val defaultWdp = 280
    override val defaultHdp = 440
    override val minWdp = 220
    override val minHdp = 300

    private data class App(val label: String, val pkg: String, val activity: String, val key: String)

    private val main = Handler(Looper.getMainLooper())
    private var all = emptyList<App>()
    private var shown = emptyList<App>()
    private val icons = HashMap<String, Drawable?>()
    private var dead = false
    private val freeform: Boolean by lazy {
        ctx.packageManager.hasSystemFeature(PackageManager.FEATURE_FREEFORM_WINDOW_MANAGEMENT) ||
            Settings.Global.getInt(ctx.contentResolver, "enable_freeform_support", 0) != 0
    }
    private var inWindow = prefs.bool("apps_fenetre", true)

    private lateinit var search: EditText
    private lateinit var list: ListView
    private lateinit var modeKey: ReliefKey

    private val adapter = object : BaseAdapter() {
        override fun getCount() = shown.size
        override fun getItem(p: Int) = shown[p]
        override fun getItemId(p: Int) = p.toLong()
        override fun getView(p: Int, convert: View?, parent: ViewGroup): View {
            val row = (convert as? LinearLayout) ?: LinearLayout(ctx).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
                minimumHeight = ctx.dp(56)
                setPadding(ctx.dp(12), ctx.dp(4), ctx.dp(8), ctx.dp(4))
                addView(ImageView(ctx), LinearLayout.LayoutParams(ctx.dp(40), ctx.dp(40)))
                addView(TextView(ctx).apply {
                    setTextColor(Pal.ENCRE); textSize = 16f; maxLines = 2
                    setPadding(ctx.dp(12), 0, 0, 0)
                }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
            }
            val app = shown[p]
            (row.getChildAt(0) as ImageView).setImageDrawable(icon(app))
            (row.getChildAt(1) as TextView).text = app.label
            return row
        }
    }

    override fun createContent(): View {
        val col = LinearLayout(ctx).apply { orientation = LinearLayout.VERTICAL; setPadding(0, ctx.dp(8), 0, 0) }
        search = EditText(ctx).apply {
            hint = "Chercher une appli"
            setHintTextColor(0x993B4A55.toInt())
            setTextColor(Pal.ENCRE); textSize = 16f; maxLines = 1; isSingleLine = true
            background = roundRect(ctx, 0xFFFFFBF0.toInt(), 12, Pal.ARDOISE, 2)
            setPadding(ctx.dp(12), 0, ctx.dp(12), 0)
            setOnTouchListener { _, e -> if (e.actionMasked == MotionEvent.ACTION_DOWN) requestKeyboard(this); false }
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
                override fun onTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
                override fun afterTextChanged(s: Editable?) { filter() }
            })
        }
        col.addView(search, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(48)).apply {
            leftMargin = ctx.dp(8); rightMargin = ctx.dp(8)
        })
        if (freeform) {
            modeKey = ReliefKey(ctx, "", Pal.PAPIER, Pal.PAPIER_SOMBRE, Pal.ENCRE, 14f) {
                inWindow = !inWindow; prefs.putBool("apps_fenetre", inWindow); updateMode()
            }
            col.addView(modeKey, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(48)).apply {
                leftMargin = ctx.dp(8); rightMargin = ctx.dp(8); topMargin = ctx.dp(6)
            })
            updateMode()
        }
        list = ListView(ctx).apply {
            adapter = this@AppsWindow.adapter
            divider = null
            isVerticalScrollBarEnabled = true
            onItemClickListener = AdapterView.OnItemClickListener { _, v, p, _ -> Feedback.click(v); launch(shown[p]) }
        }
        col.addView(list, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f).apply { topMargin = ctx.dp(4) })
        footer.text = "Chargement des applis…"
        loadApps()
        return col
    }

    private fun updateMode() {
        modeKey.text = if (inWindow) "Ouverture : en fenêtre" else "Ouverture : plein écran"
    }

    private fun loadApps() {
        val pm = ctx.packageManager
        Thread {
            val res = try {
                pm.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)
                    .filter { it.activityInfo.packageName != ctx.packageName }
                    .map {
                        val label = it.loadLabel(pm).toString()
                        App(label, it.activityInfo.packageName, it.activityInfo.name, norm(label))
                    }
                    .sortedBy { it.key }
            } catch (_: RuntimeException) { emptyList() }
            main.post {
                if (dead) return@post
                all = res
                filter()
                footer.text = if (freeform) "${res.size} applis · le mode fenêtre dépend du téléphone"
                else "${res.size} applis · plein écran, tes outils restent par-dessus"
            }
        }.start()
    }

    private fun norm(s: String) = Normalizer.normalize(s.lowercase(), Normalizer.Form.NFD).replace(Regex("\\p{Mn}+"), "")

    private fun filter() {
        val q = norm(search.text.toString().trim())
        shown = if (q.isEmpty()) all else all.filter { it.key.contains(q) }
        adapter.notifyDataSetChanged()
    }

    private fun icon(app: App): Drawable? = icons.getOrPut(app.pkg + "/" + app.activity) {
        try { ctx.packageManager.getActivityIcon(android.content.ComponentName(app.pkg, app.activity)) } catch (_: Exception) { null }
    }

    private fun launch(app: App) {
        releaseKeyboard()
        val i = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
            .setClassName(app.pkg, app.activity)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
        val opts = if (freeform && inWindow) {
            val m = ctx.resources.displayMetrics
            val w = (m.widthPixels * 0.8f).toInt(); val h = (m.heightPixels * 0.55f).toInt()
            val x = (m.widthPixels - w) / 2; val y = (m.heightPixels - h) / 3
            ActivityOptions.makeBasic().setLaunchBounds(Rect(x, y, x + w, y + h)).toBundle()
        } else null
        try {
            ctx.startActivity(i, opts)
        } catch (_: RuntimeException) {
            Toast.makeText(ctx, "Impossible d'ouvrir ${app.label}", Toast.LENGTH_SHORT).show()
        }
    }

    override fun onDetached() {
        dead = true
        main.removeCallbacksAndMessages(null)
        icons.clear()
    }
}
