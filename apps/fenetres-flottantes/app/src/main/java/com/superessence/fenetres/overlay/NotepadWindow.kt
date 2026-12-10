package com.superessence.fenetres.overlay

import android.annotation.SuppressLint
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.text.Editable
import android.text.TextWatcher
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.Toast
import com.superessence.fenetres.R

@SuppressLint("ClickableViewAccessibility", "SetTextI18n")
class NotepadWindow(ctx: Context, wm: android.view.WindowManager, onClosed: (FloatingWindow) -> Unit) :
    FloatingWindow(ctx, WindowKind.NOTES, wm, onClosed) {

    override val title = "Bloc-notes"
    override val iconRes = R.drawable.ic_note
    override val accent = Pal.MENTHE
    override val accentDark = Pal.MENTHE_SOMBRE
    override val defaultWdp = 300
    override val defaultHdp = 380
    override val minWdp = 220
    override val minHdp = 240

    private val main = Handler(Looper.getMainLooper())
    private lateinit var edit: EditText
    private var confirmClear = false
    private val save = Runnable { prefs.note = edit.text.toString(); refreshFooter(saved = true) }
    private val cancelConfirm = Runnable { confirmClear = false; clearKey.text = "Effacer" }
    private lateinit var clearKey: ReliefKey

    override fun createContent(): View {
        val col = LinearLayout(ctx).apply { orientation = LinearLayout.VERTICAL }

        val tools = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(ctx.dp(8), ctx.dp(8), ctx.dp(8), ctx.dp(2))
        }
        val copy = ReliefKey(ctx, "Copier tout", Pal.MENTHE, Pal.MENTHE_SOMBRE, Pal.ENCRE, 15f) { copyAll() }
        clearKey = ReliefKey(ctx, "Effacer", Pal.PAPIER, Pal.PAPIER_SOMBRE, Pal.CORAIL_SOMBRE, 15f) { onClear() }
        tools.addView(copy, LinearLayout.LayoutParams(0, ctx.dp(48), 1f).apply { rightMargin = ctx.dp(6) })
        tools.addView(clearKey, LinearLayout.LayoutParams(0, ctx.dp(48), 1f))
        col.addView(tools, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))

        edit = EditText(ctx).apply {
            setText(prefs.note)
            hint = "Écris ici… tout est enregistré tout seul."
            setHintTextColor(0x993B4A55.toInt())
            setTextColor(Pal.ENCRE)
            textSize = 17f
            gravity = Gravity.TOP or Gravity.START
            background = null
            setPadding(ctx.dp(14), ctx.dp(10), ctx.dp(14), ctx.dp(10))
            isVerticalScrollBarEnabled = true
            setOnTouchListener { _, e ->
                if (e.actionMasked == MotionEvent.ACTION_DOWN) requestKeyboard(this)
                false
            }
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
                override fun onTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
                override fun afterTextChanged(s: Editable?) {
                    refreshFooter(saved = false)
                    main.removeCallbacks(save)
                    main.postDelayed(save, 400)
                }
            })
        }
        col.addView(edit, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        refreshFooter(saved = true)
        return col
    }

    private fun refreshFooter(saved: Boolean) {
        val n = edit.text.length
        val count = if (n <= 1) "$n caractère" else "$n caractères"
        footer.text = if (saved) "$count · enregistré" else "$count · enregistrement…"
    }

    private fun copyAll() {
        val text = edit.text.toString()
        if (text.isEmpty()) { Toast.makeText(ctx, "Rien à copier pour l'instant", Toast.LENGTH_SHORT).show(); return }
        val cm = ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        cm.setPrimaryClip(ClipData.newPlainText("Bloc-notes", text))
        Toast.makeText(ctx, "Note copiée", Toast.LENGTH_SHORT).show()
    }

    private fun onClear() {
        if (edit.text.isEmpty()) return
        if (!confirmClear) {
            confirmClear = true
            clearKey.text = "Confirmer ?"
            main.postDelayed(cancelConfirm, 3000)
        } else {
            main.removeCallbacks(cancelConfirm)
            confirmClear = false
            clearKey.text = "Effacer"
            edit.setText("")
        }
    }

    override fun onDetached() {
        main.removeCallbacks(save)
        main.removeCallbacks(cancelConfirm)
        if (::edit.isInitialized) prefs.saveNoteNow(edit.text.toString())
    }
}
