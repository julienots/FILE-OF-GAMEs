package fr.aube.reveil

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.Shader
import android.os.SystemClock
import android.util.AttributeSet
import android.view.MotionEvent
import android.view.View
import android.view.animation.DecelerateInterpolator
import android.view.animation.PathInterpolator
import kotlin.math.sin
import kotlin.random.Random

/**
 * Ciel vivant : dégradé nuit → aube → matin, étoiles qui scintillent puis s'effacent,
 * halo d'horizon, soleil, deux lignes de collines.
 * En mode [interactive], on fait monter le soleil en glissant vers le haut : c'est le geste de réveil.
 */
class SkyView @JvmOverloads constructor(ctx: Context, attrs: AttributeSet? = null) : View(ctx, attrs) {

    var dawn = 0.1f
        set(v) { field = v.coerceIn(0f, 1f); invalidate() }
    var sunRise = 0.05f
        set(v) { field = v; invalidate() }
    var showStars = true
    /** Position horizontale du soleil (0..1). */
    var sunX = 0.5f
    var interactive = false
    var onRaised: (() -> Unit)? = null
    var onDrag: ((Float) -> Unit)? = null

    var dragProgress = 0f
        private set
    private var raised = false
    private var downY = 0f
    private var dragging = false
    private var anim: ValueAnimator? = null

    private val bgPaint = Paint()
    private val glowPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val sunGlowPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val sunPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val starPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = 0xFFFFFFFF.toInt() }
    private val hillFar = Paint(Paint.ANTI_ALIAS_FLAG)
    private val hillNear = Paint(Paint.ANTI_ALIAS_FLAG)
    private val farPath = Path()
    private val nearPath = Path()

    private val starCount = 90
    private val stars = FloatArray(starCount * 4).also {
        val r = Random(7)
        for (i in 0 until starCount) {
            it[i * 4] = r.nextFloat()
            it[i * 4 + 1] = r.nextFloat().let { y -> y * y * 0.72f }   // plus dense en haut
            it[i * 4 + 2] = 0.6f + r.nextFloat() * 1.6f
            it[i * 4 + 3] = r.nextFloat() * 6.28f
        }
    }
    private val t0 = SystemClock.uptimeMillis()

    // Cache des dégradés : reconstruits seulement quand le ciel ou le soleil bougent.
    private var cacheD = -1f
    private var cacheCy = Float.NaN
    private var cacheW = 0f

    // Palettes (haut, milieu, bas) aux arrêts 0 / 0,35 / 0,7 / 1
    private val skyStops = floatArrayOf(0f, 0.35f, 0.7f, 1f)
    private val skyCols = arrayOf(
        intArrayOf(0xFF060A18.toInt(), 0xFF0E1530.toInt(), 0xFF1A2146.toInt()),
        intArrayOf(0xFF151A3D.toInt(), 0xFF35295A.toInt(), 0xFF7A4768.toInt()),
        intArrayOf(0xFF2A4378.toInt(), 0xFFB5637A.toInt(), 0xFFF2A35E.toInt()),
        intArrayOf(0xFF4F93D0.toInt(), 0xFF9CC6E6.toInt(), 0xFFF9D9A8.toInt()),
    )
    private val farCols = intArrayOf(0xFF111836.toInt(), 0xFF3C3258.toInt(), 0xFF5B5E86.toInt(), 0xFF7088AE.toInt())
    private val nearCols = intArrayOf(0xFF070B1C.toInt(), 0xFF1E1934.toInt(), 0xFF2F2D4E.toInt(), 0xFF3F5478.toInt())

    override fun onSizeChanged(w: Int, h: Int, ow: Int, oh: Int) {
        val W = w.toFloat(); val H = h.toFloat()
        farPath.reset()
        farPath.moveTo(0f, H * 0.80f)
        farPath.cubicTo(W * 0.22f, H * 0.735f, W * 0.42f, H * 0.83f, W * 0.62f, H * 0.785f)
        farPath.cubicTo(W * 0.80f, H * 0.745f, W * 0.92f, H * 0.775f, W, H * 0.765f)
        farPath.lineTo(W, H); farPath.lineTo(0f, H); farPath.close()
        nearPath.reset()
        nearPath.moveTo(0f, H * 0.865f)
        nearPath.cubicTo(W * 0.20f, H * 0.835f, W * 0.36f, H * 0.905f, W * 0.56f, H * 0.885f)
        nearPath.cubicTo(W * 0.76f, H * 0.865f, W * 0.88f, H * 0.825f, W, H * 0.85f)
        nearPath.lineTo(W, H); nearPath.lineTo(0f, H); nearPath.close()
    }

    override fun onDraw(c: Canvas) {
        val W = width.toFloat(); val H = height.toFloat()
        if (W <= 0f || H <= 0f) return
        val d = (dawn + dragProgress * 0.16f).coerceIn(0f, 1f)

        val r = W * 0.10f
        val rise = sunRise + dragProgress * 0.55f
        val cy = H * 0.97f - rise * H * 0.80f
        val cx = W * sunX
        val skyDirty = kotlin.math.abs(d - cacheD) > 0.0015f || W != cacheW
        val sunDirty = skyDirty || kotlin.math.abs(cy - cacheCy) > 0.5f || cacheCy.isNaN()
        if (skyDirty) rebuildSky(d, W, H)
        if (sunDirty) rebuildSun(d, cx, cy, r)
        cacheD = d; cacheCy = cy; cacheW = W

        // Ciel
        c.drawRect(0f, 0f, W, H, bgPaint)

        // Étoiles
        val sa = (1f - d / 0.5f).coerceIn(0f, 1f)
        val time = (SystemClock.uptimeMillis() - t0) / 1000f
        if (showStars && sa > 0.01f) {
            val dens = resources.displayMetrics.density
            for (i in 0 until starCount) {
                val tw = 0.55f + 0.45f * sin(time * (0.6f + (i % 5) * 0.25f) + stars[i * 4 + 3])
                starPaint.alpha = (255 * sa * tw * 0.85f).toInt()
                c.drawCircle(stars[i * 4] * W, stars[i * 4 + 1] * H, stars[i * 4 + 2] * dens * 0.6f, starPaint)
            }
        }

        // Halo d'horizon
        if (smooth(0.05f, 0.8f, d) > 0.005f) c.drawRect(0f, 0f, W, H, glowPaint)

        // Soleil
        c.drawCircle(cx, cy, r * 4.2f, sunGlowPaint)
        c.drawCircle(cx, cy, r, sunPaint)

        // Collines
        c.drawPath(farPath, hillFar)
        c.drawPath(nearPath, hillNear)

        // ~30 i/s suffisent au scintillement ; plein régime pendant le geste.
        if (isShown) {
            if (dragging || anim?.isRunning == true) postInvalidateOnAnimation() else postInvalidateDelayed(33L)
        }
    }

    private fun rebuildSky(d: Float, W: Float, H: Float) {
        val cols = IntArray(3) { k -> sample(d) { i -> skyCols[i][k] } }
        bgPaint.shader = LinearGradient(0f, 0f, 0f, H, cols, floatArrayOf(0f, 0.58f, 1f), Shader.TileMode.CLAMP)
        val ga = smooth(0.05f, 0.8f, d)
        glowPaint.shader = RadialGradient(
            W * 0.5f, H * 0.82f, W * 1.05f,
            intArrayOf(alpha(0xFFFFB46E.toInt(), 0.55f * ga), alpha(0xFFFF8C7A.toInt(), 0.18f * ga), 0),
            floatArrayOf(0f, 0.45f, 1f), Shader.TileMode.CLAMP,
        )
        hillFar.color = sample4(d, farCols)
        hillNear.color = sample4(d, nearCols)
    }

    private fun rebuildSun(d: Float, cx: Float, cy: Float, r: Float) {
        sunGlowPaint.shader = RadialGradient(
            cx, cy, r * 4.2f,
            intArrayOf(alpha(0xFFFFD69A.toInt(), 0.30f + 0.35f * d), alpha(0xFFFFB070.toInt(), 0.12f + 0.1f * d), 0),
            floatArrayOf(0f, 0.35f, 1f), Shader.TileMode.CLAMP,
        )
        sunPaint.shader = RadialGradient(
            cx, cy - r * 0.2f, r * 1.1f,
            intArrayOf(0xFFFFFBEF.toInt(), 0xFFFFE2A8.toInt(), 0xFFFFB866.toInt()),
            floatArrayOf(0f, 0.55f, 1f), Shader.TileMode.CLAMP,
        )
    }

    // ---------- geste ----------
    override fun onTouchEvent(e: MotionEvent): Boolean {
        if (!interactive || raised) return false
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> { anim?.cancel(); dragging = true; downY = e.y + dragProgress * height * 0.32f; return true }
            MotionEvent.ACTION_MOVE -> if (dragging) {
                dragProgress = ((downY - e.y) / (height * 0.32f)).coerceIn(0f, 1.15f)
                onDrag?.invoke(dragProgress)
                invalidate()
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> if (dragging) {
                dragging = false
                if (dragProgress >= 0.85f && e.actionMasked == MotionEvent.ACTION_UP) raise() else settle()
            }
        }
        return true
    }

    private fun raise() {
        raised = true
        performHapticFeedback(Haptics.confirm)
        animateDrag(1.45f, 900L, PathInterpolator(0.2f, 0f, 0f, 1f))
        onRaised?.invoke()
    }

    private fun settle() = animateDrag(0f, 380L, DecelerateInterpolator())

    private fun animateDrag(to: Float, ms: Long, interp: android.animation.TimeInterpolator) {
        anim?.cancel()
        anim = ValueAnimator.ofFloat(dragProgress, to).apply {
            duration = ms; interpolator = interp
            addUpdateListener { dragProgress = it.animatedValue as Float; onDrag?.invoke(dragProgress); invalidate() }
            start()
        }
    }

    /** Accessibilité (TalkBack) : double-tap = se lever. */
    override fun performClick(): Boolean {
        super.performClick()
        if (interactive && !raised) raise()
        return true
    }

    // ---------- couleurs ----------
    private inline fun sample(d: Float, col: (Int) -> Int): Int {
        for (i in 0 until skyStops.size - 1) {
            if (d <= skyStops[i + 1]) {
                val t = (d - skyStops[i]) / (skyStops[i + 1] - skyStops[i])
                return lerpColor(col(i), col(i + 1), t)
            }
        }
        return col(skyStops.size - 1)
    }

    private fun sample4(d: Float, cols: IntArray) = sample(d) { cols[it] }

    companion object {
        fun lerpColor(a: Int, b: Int, t: Float): Int {
            val u = t.coerceIn(0f, 1f)
            fun ch(s: Int) = (((a ushr s) and 0xFF) + (((b ushr s) and 0xFF) - ((a ushr s) and 0xFF)) * u).toInt()
            return (ch(24) shl 24) or (ch(16) shl 16) or (ch(8) shl 8) or ch(0)
        }

        fun alpha(c: Int, a: Float): Int = (((a.coerceIn(0f, 1f) * 255).toInt()) shl 24) or (c and 0xFFFFFF)

        fun smooth(e0: Float, e1: Float, x: Float): Float {
            val v = ((x - e0) / (e1 - e0)).coerceIn(0f, 1f)
            return v * v * (3f - 2f * v)
        }
    }
}
