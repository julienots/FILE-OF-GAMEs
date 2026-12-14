package fr.aube.reveil

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RadialGradient
import android.graphics.Shader
import android.graphics.Typeface
import android.util.AttributeSet
import android.view.View
import android.view.animation.LinearInterpolator
import kotlin.math.PI
import kotlin.math.cos

/** Guide de respiration : 3 cycles, inspire 4 s / expire 6 s. Le cercle grossit et se rétracte. */
class BreathView @JvmOverloads constructor(ctx: Context, attrs: AttributeSet? = null) : View(ctx, attrs) {

    private val cycles = 3
    private val inhale = 4f
    private val exhale = 6f
    private var t = 0f
    private var anim: ValueAnimator? = null

    private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    private val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE; color = 0x55FFFFFF; strokeWidth = 2f * resources.displayMetrics.density
    }
    private val text = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0xFFFFFFFF.toInt(); textAlign = Paint.Align.CENTER
        textSize = 18f * resources.displayMetrics.scaledDensity
        typeface = Typeface.create("sans-serif-light", Typeface.NORMAL)
    }
    private val small = Paint(text).apply { textSize = 13f * resources.displayMetrics.scaledDensity; alpha = 170 }

    fun start(onDone: () -> Unit) {
        anim?.cancel()
        val total = cycles * (inhale + exhale)
        anim = ValueAnimator.ofFloat(0f, total).apply {
            duration = (total * 1000).toLong()
            interpolator = LinearInterpolator()
            addUpdateListener { t = it.animatedValue as Float; invalidate() }
            addListener(object : android.animation.AnimatorListenerAdapter() {
                override fun onAnimationEnd(a: android.animation.Animator) { onDone() }
            })
            start()
        }
    }

    override fun onDetachedFromWindow() { anim?.cancel(); super.onDetachedFromWindow() }

    override fun onDraw(c: Canvas) {
        val cycle = inhale + exhale
        val local = t % cycle
        val n = (t / cycle).toInt().coerceAtMost(cycles - 1) + 1
        val inhaling = local < inhale
        // Courbe en cosinus : douce aux extrémités
        val k = if (inhaling) (1 - cos(PI * local / inhale)) / 2 else (1 + cos(PI * (local - inhale) / exhale)) / 2
        val cx = width / 2f; val cy = height / 2f
        val maxR = minOf(width, height) * 0.42f
        val r = maxR * (0.38f + 0.62f * k.toFloat())
        fill.shader = RadialGradient(cx, cy, r, intArrayOf(0x66FFE2B0, 0x33FFB070, 0x10FF8A7A), floatArrayOf(0f, 0.7f, 1f), Shader.TileMode.CLAMP)
        c.drawCircle(cx, cy, r, fill)
        c.drawCircle(cx, cy, maxR, ring)
        c.drawText(if (inhaling) "Inspire" else "Expire", cx, cy + text.textSize * 0.35f, text)
        c.drawText("$n / $cycles", cx, cy + text.textSize * 1.6f, small)
    }
}
