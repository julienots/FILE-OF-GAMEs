package com.superessence.fenetres.overlay

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.graphics.Typeface
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import com.superessence.fenetres.R
import com.superessence.fenetres.calc.CalcInput
import com.superessence.fenetres.calc.CalcResult
import com.superessence.fenetres.calc.Evaluator

class CalculatorWindow(ctx: Context, wm: android.view.WindowManager, onClosed: (FloatingWindow) -> Unit) :
    FloatingWindow(ctx, WindowKind.CALC, wm, onClosed) {

    override val title = "Calculatrice"
    override val iconRes = R.drawable.ic_calc
    override val accent = Pal.CORAIL
    override val accentDark = Pal.CORAIL_SOMBRE
    override val defaultWdp = 290
    override val defaultHdp = 500
    override val minWdp = 240
    override val minHdp = 440

    private val input = CalcInput()
    private lateinit var exprView: TextView
    private lateinit var resultView: TextView
    private var lastResult: String? = null

    override fun createContent(): View {
        val col = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(ctx.dp(8), ctx.dp(8), ctx.dp(8), ctx.dp(6))
        }

        val screen = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.END or Gravity.CENTER_VERTICAL
            background = roundRect(ctx, Pal.ENCRE, 12, Pal.ARDOISE_SOMBRE, 2)
            setPadding(ctx.dp(12), ctx.dp(6), ctx.dp(12), ctx.dp(6))
            isClickable = true
            contentDescription = "Résultat, toucher pour copier"
            setOnClickListener { copyResult() }
        }
        exprView = TextView(ctx).apply {
            setTextColor(Pal.PAPIER)
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            gravity = Gravity.END
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.START
            setAutoSizeTextTypeUniformWithConfiguration(14, 30, 1, TypedValue.COMPLEX_UNIT_SP)
        }
        resultView = TextView(ctx).apply {
            setTextColor(Pal.MENTHE)
            textSize = 17f
            gravity = Gravity.END
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.START
        }
        screen.addView(exprView, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(38)))
        screen.addView(resultView, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        col.addView(screen, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(84)).apply { bottomMargin = ctx.dp(6) })

        val pad = LinearLayout(ctx).apply { orientation = LinearLayout.VERTICAL }
        val rows = listOf(
            listOf("C", "(", ")", "÷"),
            listOf("7", "8", "9", "×"),
            listOf("4", "5", "6", "−"),
            listOf("1", "2", "3", "+"),
            listOf("0", ",", "DEL", "="),
        )
        for (r in rows) {
            val row = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL }
            for (k in r) row.addView(key(k), LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.MATCH_PARENT, 1f).apply {
                setMargins(ctx.dp(3), ctx.dp(3), ctx.dp(3), ctx.dp(3))
            })
            pad.addView(row, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        }
        col.addView(pad, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        refresh(null)
        return col
    }

    private fun key(k: String): View {
        val action: () -> Unit = {
            var res: CalcResult? = null
            when (k) {
                "C" -> input.clear()
                "(" -> input.open()
                ")" -> input.close()
                "÷" -> input.op('/')
                "×" -> input.op('*')
                "−" -> input.op('-')
                "+" -> input.op('+')
                "," -> input.dot()
                "DEL" -> input.back()
                "=" -> res = input.equals()
                else -> input.digit(k[0])
            }
            refresh(res)
        }
        return when (k) {
            "=" -> ReliefKey(ctx, "=", Pal.CORAIL, Pal.CORAIL_SOMBRE, Pal.ENCRE, 26f, action)
            "C" -> ReliefKey(ctx, "C", Pal.ARDOISE, Pal.ARDOISE_SOMBRE, Pal.PAPIER, 20f, action)
            "÷", "×", "−", "+", "(", ")" -> ReliefKey(ctx, k, Pal.MENTHE, Pal.MENTHE_SOMBRE, Pal.ENCRE, 22f, action)
            "DEL" -> android.widget.FrameLayout(ctx).apply {
                // touche effacer : icône dessinée sur une touche en relief
                val base = ReliefKey(ctx, "", Pal.ARDOISE, Pal.ARDOISE_SOMBRE, Pal.PAPIER, 20f, action)
                base.contentDescription = "Effacer le dernier caractère"
                addView(base, android.widget.FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
                addView(ImageView(ctx).apply {
                    setImageResource(R.drawable.ic_back); setColorFilter(Pal.PAPIER)
                    isClickable = false; importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
                }, android.widget.FrameLayout.LayoutParams(ctx.dp(26), ctx.dp(26), Gravity.CENTER).apply { bottomMargin = ctx.dp(5) })
            }
            else -> ReliefKey(ctx, k, Pal.PAPIER, Pal.PAPIER_SOMBRE, Pal.ENCRE, 22f, action)
        }
    }

    private fun refresh(res: CalcResult?) {
        exprView.text = input.display().ifEmpty { "0" }
        when (res) {
            is CalcResult.Ok -> { lastResult = Evaluator.display(res.value); resultView.text = "" }
            is CalcResult.Err -> { resultView.setTextColor(Pal.CORAIL); resultView.text = res.message }
            null -> {
                val p = input.preview()
                resultView.setTextColor(if (p is CalcResult.Err) Pal.CORAIL else Pal.MENTHE)
                resultView.text = when (p) {
                    is CalcResult.Ok -> "= " + Evaluator.display(p.value)
                    is CalcResult.Err -> p.message
                    null -> ""
                }
                if (!input.justEvaluated) lastResult = (p as? CalcResult.Ok)?.let { Evaluator.display(it.value) }
            }
        }
        footer.text = if (lastResult != null) "Toucher l'écran pour copier" else "Glisse le coin pour agrandir"
    }

    private fun copyResult() {
        val r = lastResult ?: input.display().takeIf { it.isNotEmpty() && input.justEvaluated }
        if (r == null) { Toast.makeText(ctx, "Pas encore de résultat", Toast.LENGTH_SHORT).show(); return }
        val cm = ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        cm.setPrimaryClip(ClipData.newPlainText("Résultat", r.replace('−', '-')))
        Toast.makeText(ctx, "Résultat copié : $r", Toast.LENGTH_SHORT).show()
    }
}
