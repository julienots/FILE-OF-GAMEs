package com.superessence.fenetres.overlay

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.LayerDrawable
import android.graphics.drawable.StateListDrawable
import android.media.AudioManager
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.animation.OvershootInterpolator
import android.widget.TextView
import com.superessence.fenetres.Prefs
import kotlin.math.roundToInt

/** Palette du projet (5 couleurs + teintes sombres pour les contours à deux tons). */
object Pal {
    const val ENCRE = 0xFF1B2B34.toInt()
    const val PAPIER = 0xFFF3E9D2.toInt()
    const val PAPIER_SOMBRE = 0xFFD5C39E.toInt()
    const val CORAIL = 0xFFF06B4F.toInt()
    const val CORAIL_SOMBRE = 0xFFB8462F.toInt()
    const val MENTHE = 0xFF7FC8A9.toInt()
    const val MENTHE_SOMBRE = 0xFF4E9479.toInt()
    const val ARDOISE = 0xFF3B4A55.toInt()
    const val ARDOISE_SOMBRE = 0xFF26313A.toInt()
}

fun Context.dp(v: Number): Int = (v.toFloat() * resources.displayMetrics.density).roundToInt()

object Feedback {
    fun click(v: View) {
        v.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
        if (Prefs(v.context).soundOn) {
            val am = v.context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            am.playSoundEffect(AudioManager.FX_KEY_CLICK, 0.5f)
        }
    }
}

fun roundRect(ctx: Context, color: Int, radiusDp: Int, strokeColor: Int? = null, strokeDp: Int = 2) =
    GradientDrawable().apply {
        setColor(color)
        cornerRadius = ctx.dp(radiusDp).toFloat()
        if (strokeColor != null) setStroke(ctx.dp(strokeDp), strokeColor)
    }

/** Fond « en relief » : face + socle sombre, la face descend quand on appuie. */
fun reliefBackground(ctx: Context, face: Int, shade: Int, radiusDp: Int = 12): StateListDrawable {
    val d = ctx.dp(3)
    fun layers(pressed: Boolean) = LayerDrawable(
        arrayOf(roundRect(ctx, shade, radiusDp, Pal.ENCRE), roundRect(ctx, face, radiusDp, Pal.ENCRE))
    ).apply {
        setLayerInset(0, 0, d, 0, 0)
        if (pressed) setLayerInset(1, 0, d, 0, 0) else setLayerInset(1, 0, 0, 0, d)
    }
    return StateListDrawable().apply {
        addState(intArrayOf(android.R.attr.state_pressed), layers(true))
        addState(intArrayOf(), layers(false))
    }
}

@SuppressLint("ViewConstructor", "ClickableViewAccessibility")
class ReliefKey(
    ctx: Context, label: String, face: Int, shade: Int, textColor: Int,
    textSp: Float = 22f, private val onPress: () -> Unit,
) : TextView(ctx) {
    private val d = ctx.dp(3)

    init {
        text = label
        gravity = Gravity.CENTER
        setTextColor(textColor)
        textSize = textSp
        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        background = reliefBackground(ctx, face, shade)
        minHeight = ctx.dp(48)
        minimumHeight = ctx.dp(48)
        isClickable = true
        isSoundEffectsEnabled = false
        includeFontPadding = false
        maxLines = 1
        setPadding(ctx.dp(6), 0, ctx.dp(6), d * 2)
        setOnClickListener { Feedback.click(this); onPress() }
        setOnTouchListener { _, e ->
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> animate().scaleX(0.94f).scaleY(0.94f).setDuration(60).setInterpolator(null).start()
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL ->
                    animate().scaleX(1f).scaleY(1f).setDuration(220).setInterpolator(OvershootInterpolator(3f)).start()
            }
            false
        }
    }

    override fun drawableStateChanged() {
        super.drawableStateChanged()
        // Le texte suit la face quand elle s'enfonce.
        if (isPressed) setPadding(paddingLeft, d * 2, paddingRight, 0)
        else setPadding(paddingLeft, 0, paddingRight, d * 2)
    }
}
