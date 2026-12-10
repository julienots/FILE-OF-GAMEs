package com.superessence.fenetres.overlay

import android.content.Context
import android.graphics.Typeface
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.TextView

fun Context.row(vararg views: View, gapDp: Int = 6, heightDp: Int = 52): LinearLayout =
    LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        views.forEachIndexed { i, v ->
            addView(v, LinearLayout.LayoutParams(0, dp(heightDp), 1f).apply { if (i > 0) leftMargin = dp(gapDp) })
        }
    }

fun Context.label(text: String, sp: Float = 13f, color: Int = Pal.ARDOISE, bold: Boolean = true) = TextView(this).apply {
    this.text = text
    textSize = sp
    setTextColor(color)
    if (bold) typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
}

/** Rangée de pastilles défilante ; la pastille choisie est en couleur. */
class ChipRow(private val ctx: Context, private val accent: Int, private val accentDark: Int) {
    val view = HorizontalScrollView(ctx).apply { isHorizontalScrollBarEnabled = false }
    private val inner = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
    init { view.addView(inner, ViewGroup.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.MATCH_PARENT)) }

    fun set(items: List<Pair<String, String>>, selected: String, onPick: (String) -> Unit) {
        inner.removeAllViews()
        var selView: View? = null
        for ((id, text) in items) {
            val on = id == selected
            val k = ReliefKey(ctx, text, if (on) accent else Pal.PAPIER, if (on) accentDark else Pal.PAPIER_SOMBRE, Pal.ENCRE, 15f) { onPick(id) }
            k.setPadding(ctx.dp(14), k.paddingTop, ctx.dp(14), k.paddingBottom)
            inner.addView(k, LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ctx.dp(48)).apply { rightMargin = ctx.dp(6) })
            if (on) selView = k
        }
        selView?.let { v -> view.post { view.smoothScrollTo(maxOf(0, v.left - ctx.dp(24)), 0) } }
    }
}
