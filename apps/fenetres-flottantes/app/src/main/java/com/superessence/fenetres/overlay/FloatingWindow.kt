package com.superessence.fenetres.overlay

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.InsetDrawable
import android.os.Build
import android.text.TextUtils
import android.view.Gravity
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.WindowManager
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import com.superessence.fenetres.Prefs
import com.superessence.fenetres.R
import kotlin.math.abs

enum class WindowKind { NOTES, CALC, TIMER, CONVERT, VIDEO, APPS }

/**
 * Fenêtre flottante générique : barre de titre (déplacer), réduire en bulle, fermer,
 * poignée de redimensionnement, clavier activé seulement quand on écrit.
 */
@SuppressLint("ClickableViewAccessibility")
abstract class FloatingWindow(
    protected val ctx: Context,
    val kind: WindowKind,
    private val wm: WindowManager,
    private val onClosed: (FloatingWindow) -> Unit,
) {
    protected abstract val title: String
    protected abstract val iconRes: Int
    protected abstract val accent: Int
    protected abstract val accentDark: Int
    protected abstract val defaultWdp: Int
    protected abstract val defaultHdp: Int
    protected abstract val minWdp: Int
    protected abstract val minHdp: Int
    protected abstract fun createContent(): View
    /** Couleur du texte et des icônes de la barre de titre. */
    protected open val barText: Int = Pal.ENCRE
    /** Teinter l'icône de titre (icônes monochromes). */
    protected open val tintIcon: Boolean = false
    protected open fun onDetached() {}

    protected val prefs = Prefs(ctx)
    private val shadowX = ctx.dp(3)
    private val shadowY = ctx.dp(5)

    private val root = OutsideAwareFrame(ctx, ::releaseKeyboard)
    private val panel = LinearLayout(ctx)
    private val bubble = FrameLayout(ctx)
    protected val footer = TextView(ctx)

    private var minimized = false
    private var focusable = false
    private var attached = false
    private var expanded = WinRect(0, 0, 0, 0)

    @Suppress("DEPRECATION")
    val lp = WindowManager.LayoutParams(
        0, 0,
        WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
            WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH,
        PixelFormat.TRANSLUCENT,
    ).apply {
        gravity = Gravity.TOP or Gravity.START
        softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
        title = "FenetreFlottante:${kind.name}"
    }

    /** Ajoute la fenêtre à l'écran. Retourne false si le système refuse (autorisation retirée). */
    fun attach(): Boolean {
        build()
        val (aw, ah) = area()
        val i = kind.ordinal
        val def = WinRect(
            x = (aw - ctx.dp(defaultWdp)) / 2 + ctx.dp(18) * (i % 3 - 1),
            y = ctx.dp(56) + ctx.dp(30) * i,
            w = ctx.dp(defaultWdp), h = ctx.dp(defaultHdp),
        )
        expanded = clampExpanded(prefs.loadRect(kind.name) ?: def)
        applyRect(expanded)
        return try {
            wm.addView(root, lp)
            attached = true
            top = this
            true
        } catch (e: RuntimeException) {
            false
        }
    }

    fun detach() {
        onDetached()
        if (!attached) return
        attached = false
        if (top === this) top = null
        try { wm.removeViewImmediate(root) } catch (_: RuntimeException) {}
    }

    /** Remet la fenêtre au premier plan (et la rouvre si elle était en bulle). */
    fun bringToFront() {
        if (minimized) setMinimized(false)
        if (!attached || top === this) return
        top = this
        try {
            wm.removeViewImmediate(root)
            wm.addView(root, lp)
        } catch (_: RuntimeException) {}
    }

    /** Appelé après une rotation ou un changement de taille d'écran. */
    fun onScreenChanged() {
        if (minimized) {
            val s = bubbleSize()
            val (aw, ah) = area()
            val r = Geometry.clamp(WinRect(lp.x, lp.y, s, s), aw, ah, s, s)
            lp.x = r.x; lp.y = r.y
        } else {
            expanded = clampExpanded(WinRect(lp.x, lp.y, lp.width, lp.height))
            applyRect(expanded)
        }
        update()
    }

    // ---------- construction ----------

    private fun build() {
        root.background = InsetDrawable(roundRect(ctx, 0x59000000, 18), shadowX, shadowY, 0, 0)
        root.clipChildren = false

        panel.orientation = LinearLayout.VERTICAL
        panel.background = roundRect(ctx, Pal.PAPIER, 18, Pal.ENCRE, 3)
        panel.clipToOutline = true
        root.addView(panel, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT).apply {
            rightMargin = shadowX; bottomMargin = shadowY
        })

        // Barre de titre
        val bar = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setBackgroundColor(accent)
            setPadding(ctx.dp(12), 0, 0, 0)
        }
        bar.addView(ImageView(ctx).apply { setImageResource(iconRes); if (tintIcon) setColorFilter(barText) }, LinearLayout.LayoutParams(ctx.dp(22), ctx.dp(22)))
        bar.addView(TextView(ctx).apply {
            text = title
            setTextColor(barText)
            textSize = 16f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            setPadding(ctx.dp(8), 0, ctx.dp(4), 0)
        }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        bar.addView(barButton(R.drawable.ic_minimize, "Réduire en bulle") { setMinimized(true) }, LinearLayout.LayoutParams(ctx.dp(48), ctx.dp(48)))
        bar.addView(barButton(R.drawable.ic_close, "Fermer") { close() }, LinearLayout.LayoutParams(ctx.dp(48), ctx.dp(48)))
        makeDraggable(bar, onTap = { bringToFront() })
        panel.addView(bar, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(48)))
        // trait de séparation à deux tons
        panel.addView(View(ctx).apply { setBackgroundColor(accentDark) }, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(3)))

        panel.addView(createContent(), LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))

        // Pied : info + poignée de redimensionnement
        val foot = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setBackgroundColor(Pal.PAPIER_SOMBRE)
        }
        footer.apply {
            setTextColor(Pal.ARDOISE)
            textSize = 13f
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            setPadding(ctx.dp(12), 0, ctx.dp(4), 0)
        }
        foot.addView(footer, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        val grip = GripView(ctx).apply { contentDescription = "Redimensionner" }
        makeResizable(grip)
        foot.addView(grip, LinearLayout.LayoutParams(ctx.dp(56), ctx.dp(48)))
        panel.addView(foot, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(48)))

        // Bulle (état réduit)
        bubble.background = reliefBackground(ctx, accent, accentDark, 32)
        bubble.contentDescription = "Rouvrir : $title"
        bubble.addView(ImageView(ctx).apply { setImageResource(iconRes); if (tintIcon) setColorFilter(barText) }, FrameLayout.LayoutParams(ctx.dp(28), ctx.dp(28), Gravity.CENTER).apply { bottomMargin = ctx.dp(3) })
        bubble.visibility = View.GONE
        root.addView(bubble, FrameLayout.LayoutParams(bubbleSize() - shadowX, bubbleSize() - shadowY))
        makeDraggable(bubble) { Feedback.click(bubble); setMinimized(false) }
    }

    private fun barButton(icon: Int, desc: String, action: () -> Unit) = ImageView(ctx).apply {
        setImageResource(icon)
        setColorFilter(barText)
        scaleType = ImageView.ScaleType.CENTER
        contentDescription = desc
        isClickable = true
        isSoundEffectsEnabled = false
        background = android.graphics.drawable.RippleDrawable(
            android.content.res.ColorStateList.valueOf(0x33000000), null, null)
        setOnClickListener { Feedback.click(this); action() }
    }

    // ---------- état ----------

    fun close() {
        detach()
        onClosed(this)
    }

    private fun setMinimized(m: Boolean) {
        if (m == minimized) return
        releaseKeyboard()
        minimized = m
        val (aw, ah) = area()
        if (m) {
            expanded = WinRect(lp.x, lp.y, lp.width, lp.height)
            panel.visibility = View.GONE
            root.background = null
            bubble.visibility = View.VISIBLE
            val s = bubbleSize()
            // la bulle se pose au coin haut-droit de la fenêtre
            val r = Geometry.clamp(WinRect(lp.x + lp.width - s, lp.y, s, s), aw, ah, s, s)
            applyRect(r)
        } else {
            bubble.visibility = View.GONE
            panel.visibility = View.VISIBLE
            root.background = InsetDrawable(roundRect(ctx, 0x59000000, 18), shadowX, shadowY, 0, 0)
            // la fenêtre réapparaît là où est la bulle
            val s = bubbleSize()
            expanded = clampExpanded(expanded.copy(x = lp.x + s - expanded.w, y = lp.y))
            applyRect(expanded)
            saveRect()
        }
        update()
    }

    private fun bubbleSize() = ctx.dp(64) + shadowY

    /** Rend la fenêtre capable de recevoir le clavier, le temps d'écrire. */
    protected fun requestKeyboard(target: EditText) {
        if (!focusable) {
            focusable = true
            lp.flags = lp.flags and WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE.inv()
            update()
        }
        target.requestFocus()
        target.postDelayed({
            val imm = ctx.getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
            imm.showSoftInput(target, InputMethodManager.SHOW_IMPLICIT)
        }, 80)
    }

    /** Touche en dehors ou retour : on rend le clavier aux autres applis. */
    protected fun releaseKeyboard() {
        if (!focusable) return
        focusable = false
        val imm = ctx.getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
        imm.hideSoftInputFromWindow(root.windowToken, 0)
        root.findFocus()?.clearFocus()
        lp.flags = lp.flags or WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE
        update()
    }

    private fun update() {
        if (!attached) return
        try { wm.updateViewLayout(root, lp) } catch (_: RuntimeException) {}
    }

    private fun applyRect(r: WinRect) {
        lp.x = r.x; lp.y = r.y; lp.width = r.w; lp.height = r.h
    }

    private fun clampExpanded(r: WinRect): WinRect {
        val (aw, ah) = area()
        return Geometry.clamp(r, aw, ah, ctx.dp(minWdp), ctx.dp(minHdp))
    }

    private fun saveRect() {
        if (!minimized) prefs.saveRect(kind.name, WinRect(lp.x, lp.y, lp.width, lp.height))
    }

    /** Zone utilisable (écran moins barres système et encoche), en pixels. */
    private fun area(): Pair<Int, Int> {
        return if (Build.VERSION.SDK_INT >= 30) {
            val m = wm.currentWindowMetrics
            val ins = m.windowInsets.getInsetsIgnoringVisibility(
                WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
            (m.bounds.width() - ins.left - ins.right) to (m.bounds.height() - ins.top - ins.bottom)
        } else {
            val dm = ctx.resources.displayMetrics
            val id = ctx.resources.getIdentifier("status_bar_height", "dimen", "android")
            val sb = if (id > 0) ctx.resources.getDimensionPixelSize(id) else 0
            dm.widthPixels to (dm.heightPixels - sb)
        }
    }

    // ---------- gestes ----------

    private fun makeDraggable(handle: View, onTap: (() -> Unit)?) {
        val slop = ViewConfiguration.get(ctx).scaledTouchSlop
        var sx = 0f; var sy = 0f; var ox = 0; var oy = 0; var dragging = false
        handle.setOnTouchListener { _, e ->
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    sx = e.rawX; sy = e.rawY; ox = lp.x; oy = lp.y; dragging = false
                    if (onTap != null && handle === bubble) handle.isPressed = true
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = e.rawX - sx; val dy = e.rawY - sy
                    if (!dragging && (abs(dx) > slop || abs(dy) > slop)) { dragging = true; handle.isPressed = false }
                    if (dragging) {
                        val (aw, ah) = area()
                        val r = Geometry.clamp(WinRect(ox + dx.toInt(), oy + dy.toInt(), lp.width, lp.height), aw, ah, 1, 1)
                        lp.x = r.x; lp.y = r.y
                        update()
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    handle.isPressed = false
                    if (dragging) saveRect() else onTap?.invoke()
                    true
                }
                MotionEvent.ACTION_CANCEL -> { handle.isPressed = false; true }
                else -> false
            }
        }
    }

    private fun makeResizable(grip: View) {
        var sx = 0f; var sy = 0f; var ow = 0; var oh = 0
        grip.setOnTouchListener { _, e ->
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> { sx = e.rawX; sy = e.rawY; ow = lp.width; oh = lp.height; grip.isPressed = true; true }
                MotionEvent.ACTION_MOVE -> {
                    val (aw, ah) = area()
                    val wanted = WinRect(lp.x, lp.y, ow + (e.rawX - sx).toInt(), oh + (e.rawY - sy).toInt())
                    // on agrandit sans déplacer : limite = bord droit / bas de l'écran
                    val r = Geometry.clamp(wanted.copy(x = 0, y = 0), aw - lp.x, ah - lp.y, ctx.dp(minWdp), ctx.dp(minHdp))
                    lp.width = r.w; lp.height = r.h
                    update()
                    true
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    grip.isPressed = false
                    expanded = clampExpanded(WinRect(lp.x, lp.y, lp.width, lp.height))
                    applyRect(expanded); update(); saveRect()
                    true
                }
                else -> false
            }
        }
    }

    companion object {
        /** Fenêtre actuellement au premier plan (évite de recréer la surface vidéo pour rien). */
        private var top: FloatingWindow? = null
    }

    /** Racine qui signale les touchers extérieurs et la touche retour. */
    private class OutsideAwareFrame(ctx: Context, val onOutside: () -> Unit) : FrameLayout(ctx) {
        override fun dispatchTouchEvent(ev: MotionEvent): Boolean {
            if (ev.actionMasked == MotionEvent.ACTION_OUTSIDE) { onOutside(); return true }
            return super.dispatchTouchEvent(ev)
        }

        override fun dispatchKeyEvent(event: KeyEvent): Boolean {
            if (event.keyCode == KeyEvent.KEYCODE_BACK && event.action == KeyEvent.ACTION_UP) { onOutside(); return true }
            return super.dispatchKeyEvent(event)
        }
    }

    /** Poignée de coin dessinée (trois traits diagonaux). */
    private class GripView(ctx: Context) : View(ctx) {
        private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Pal.ARDOISE; strokeWidth = ctx.dp(2.5f).toFloat(); strokeCap = Paint.Cap.ROUND
        }
        override fun onDraw(canvas: Canvas) {
            val r = width - context.dp(12f).toFloat()
            val b = height - context.dp(10f).toFloat()
            val step = context.dp(7f).toFloat()
            paint.alpha = if (isPressed) 255 else 200
            for (i in 1..3) canvas.drawLine(r - step * i, b, r, b - step * i, paint)
        }
        override fun drawableStateChanged() { super.drawableStateChanged(); invalidate() }
    }
}
