package com.superessence.fenetres.overlay

import android.annotation.SuppressLint
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.graphics.Typeface
import android.text.Editable
import android.text.InputType
import android.text.TextWatcher
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import com.superessence.fenetres.R
import com.superessence.fenetres.calc.Evaluator
import com.superessence.fenetres.tools.Converter

@SuppressLint("ClickableViewAccessibility")
class ConverterWindow(ctx: Context, wm: android.view.WindowManager, onClosed: (FloatingWindow) -> Unit) :
    FloatingWindow(ctx, WindowKind.CONVERT, wm, onClosed) {

    override val title = "Convertisseur"
    override val iconRes = R.drawable.ic_convert
    override val accent = Pal.MENTHE
    override val accentDark = Pal.MENTHE_SOMBRE
    override val tintIcon = true
    override val defaultWdp = 310
    override val defaultHdp = 470
    override val minWdp = 250
    override val minHdp = 340

    private var cat = Converter.category(prefs.str("conv_cat", "longueur"))
    private var from = cat.units.firstOrNull { it.id == prefs.str("conv_de") } ?: cat.units[0]
    private var to = cat.units.firstOrNull { it.id == prefs.str("conv_vers") } ?: cat.units[1]

    private lateinit var cats: ChipRow
    private lateinit var froms: ChipRow
    private lateinit var tos: ChipRow
    private lateinit var input: EditText
    private lateinit var result: TextView

    override fun createContent(): View {
        val col = LinearLayout(ctx).apply { orientation = LinearLayout.VERTICAL; setPadding(ctx.dp(8), ctx.dp(8), ctx.dp(8), ctx.dp(8)) }
        cats = ChipRow(ctx, Pal.CORAIL, Pal.CORAIL_SOMBRE)
        froms = ChipRow(ctx, Pal.MENTHE, Pal.MENTHE_SOMBRE)
        tos = ChipRow(ctx, Pal.MENTHE, Pal.MENTHE_SOMBRE)

        col.addView(cats.view, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(52)))
        col.addView(ctx.label("De"), LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply { topMargin = ctx.dp(6) })
        col.addView(froms.view, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(52)))

        input = EditText(ctx).apply {
            setText(prefs.str("conv_valeur", "1"))
            inputType = InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_FLAG_DECIMAL or InputType.TYPE_NUMBER_FLAG_SIGNED
            setTextColor(Pal.ENCRE)
            textSize = 22f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            background = roundRect(ctx, 0xFFFFFBF0.toInt(), 12, Pal.ARDOISE, 2)
            setPadding(ctx.dp(12), 0, ctx.dp(12), 0)
            hint = "Valeur"
            setOnTouchListener { _, e -> if (e.actionMasked == MotionEvent.ACTION_DOWN) requestKeyboard(this); false }
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
                override fun onTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
                override fun afterTextChanged(s: Editable?) { compute() }
            })
        }
        val swap = ReliefKey(ctx, "Inverser", Pal.PAPIER, Pal.PAPIER_SOMBRE, Pal.ENCRE, 15f) { val t = from; from = to; to = t; rebuild() }
        val line = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            addView(input, LinearLayout.LayoutParams(0, ctx.dp(52), 1f))
            addView(swap, LinearLayout.LayoutParams(ctx.dp(96), ctx.dp(52)).apply { leftMargin = ctx.dp(6) })
        }
        col.addView(line, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply { topMargin = ctx.dp(4) })

        col.addView(ctx.label("Vers"), LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply { topMargin = ctx.dp(6) })
        col.addView(tos.view, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(52)))

        result = TextView(ctx).apply {
            gravity = Gravity.CENTER
            setTextColor(Pal.PAPIER)
            background = roundRect(ctx, Pal.ENCRE, 12, Pal.ARDOISE_SOMBRE, 2)
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            maxLines = 2
            setAutoSizeTextTypeUniformWithConfiguration(14, 28, 1, TypedValue.COMPLEX_UNIT_SP)
            setPadding(ctx.dp(10), ctx.dp(4), ctx.dp(10), ctx.dp(4))
            isClickable = true
            contentDescription = "Résultat, toucher pour copier"
            setOnClickListener { copy() }
        }
        col.addView(result, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(68)).apply { topMargin = ctx.dp(8) })
        footer.text = "Toucher le résultat pour le copier"
        rebuild()
        return ScrollView(ctx).apply { isFillViewport = true; addView(col) }
    }

    private fun rebuild() {
        cats.set(Converter.categories.map { it.id to it.label }, cat.id) { id ->
            cat = Converter.category(id); from = cat.units[0]; to = cat.units[1]; rebuild()
        }
        froms.set(cat.units.map { it.id to it.label }, from.id) { id -> from = cat.units.first { it.id == id }; rebuild() }
        tos.set(cat.units.map { it.id to it.label }, to.id) { id -> to = cat.units.first { it.id == id }; rebuild() }
        compute()
    }

    private fun compute() {
        val v = Converter.parse(input.text.toString())
        result.text = if (v == null) "Entre un nombre" else
            "${Evaluator.display(Converter.convert(v, cat, from, to))} ${to.label}"
        prefs.putStr("conv_cat", cat.id); prefs.putStr("conv_de", from.id); prefs.putStr("conv_vers", to.id)
        prefs.putStr("conv_valeur", input.text.toString())
    }

    private fun copy() {
        val v = Converter.parse(input.text.toString()) ?: return
        val txt = Evaluator.display(Converter.convert(v, cat, from, to)).replace('−', '-')
        (ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager).setPrimaryClip(ClipData.newPlainText("Conversion", txt))
        Toast.makeText(ctx, "Copié : $txt", Toast.LENGTH_SHORT).show()
    }
}
