package com.superessence.fenetres.ui

import android.provider.Settings
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.Easing
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.imageResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.superessence.fenetres.Prefs
import com.superessence.fenetres.R
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private val Overshoot = CubicBezierEasing(0.34f, 1.56f, 0.64f, 1f)
private val BounceOut = Easing { t ->
    val n = 7.5625f; val d = 2.75f
    when {
        t < 1f / d -> n * t * t
        t < 2f / d -> { val u = t - 1.5f / d; n * u * u + 0.75f }
        t < 2.5f / d -> { val u = t - 2.25f / d; n * u * u + 0.9375f }
        else -> { val u = t - 2.625f / d; n * u * u + 0.984375f }
    }
}

// Cadrage commun des deux images (720 x 152) et position du point dans ce cadre.
private const val FRAME_W = 720f
private const val FRAME_H = 152f
private const val DOT_X = 680f
private const val DOT_Y = 88.5f
private const val DOT_R = 15f
private val Jaune = Color(0xFFFCCC24)

/** Intro Super Essence Studio (≈ 2,4 s). Toucher pour passer seulement après un premier visionnage complet. */
@Composable
fun StudioIntro(prefs: Prefs, onDone: () -> Unit) {
    val ctx = LocalContext.current
    val reduced = remember {
        Settings.Global.getFloat(ctx.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
    }
    val canSkip = remember { prefs.introSeen }
    // imageResource décode les images avant la première image : pas de saut au démarrage.
    val word: ImageBitmap = ImageBitmap.imageResource(R.drawable.se_mot)
    val dot: ImageBitmap = ImageBitmap.imageResource(R.drawable.se_point)

    val wordScale = remember { Animatable(if (reduced) 1f else 0.62f) }
    val wordAlpha = remember { Animatable(0f) }
    val dotDrop = remember { Animatable(if (reduced) 0f else -1f) }
    val dotAlpha = remember { Animatable(0f) }
    val ring = remember { Animatable(0f) }
    val shine = remember { Animatable(-0.3f) }
    val studio = remember { Animatable(0f) }
    val fade = remember { Animatable(0f) }
    var done by remember { mutableStateOf(false) }
    val finish = { if (!done) { done = true; onDone() } }

    LaunchedEffect(Unit) {
        if (reduced) {
            launch { wordAlpha.animateTo(1f, tween(400)) }
            launch { dotAlpha.animateTo(1f, tween(400)) }
            launch { studio.animateTo(0.72f, tween(400)) }
            delay(2000)
        } else {
            launch { delay(150); launch { wordAlpha.animateTo(1f, tween(200)) }; wordScale.animateTo(1f, tween(560, easing = Overshoot)) }
            launch { delay(720); dotAlpha.snapTo(1f); dotDrop.animateTo(0f, tween(620, easing = BounceOut)) }
            launch { delay(945); ring.animateTo(1f, tween(620, easing = FastOutSlowInEasing)) }
            launch { delay(1050); shine.animateTo(1.3f, tween(700, easing = LinearEasing)) }
            launch { delay(1100); studio.animateTo(0.72f, tween(450)) }
            delay(2350)
        }
        fade.animateTo(1f, tween(350))
        prefs.introSeen = true
        finish()
    }

    Box(
        Modifier.fillMaxSize().background(Color.Black)
            .clickable(remember { MutableInteractionSource() }, indication = null, enabled = canSkip) { finish() },
        contentAlignment = Alignment.Center,
    ) {
        BoxWithConstraints(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            val logoW = minOf(maxWidth * 0.84f, 400.dp)
            val logoH = logoW * (FRAME_H / FRAME_W)
            val dropPx = with(LocalDensity.current) { (maxHeight / 2).toPx() }
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Box(Modifier.size(logoW, logoH)) {
                    Image(
                        word, contentDescription = "Super Essence",
                        modifier = Modifier.matchParentSize()
                            .graphicsLayer {
                                scaleX = wordScale.value; scaleY = wordScale.value
                                alpha = wordAlpha.value
                                compositingStrategy = CompositingStrategy.Offscreen
                            }
                            .drawWithContent {
                                drawContent()
                                // reflet blanc masqué par la forme du logo (SrcAtop)
                                val x = shine.value * size.width
                                val band = size.width * 0.12f
                                drawRect(
                                    Brush.linearGradient(
                                        listOf(Color.Transparent, Color.White.copy(alpha = 0.8f), Color.Transparent),
                                        start = Offset(x - band, 0f), end = Offset(x + band, size.height),
                                    ),
                                    blendMode = BlendMode.SrcAtop,
                                )
                            },
                    )
                    Canvas(Modifier.matchParentSize()) {
                        val p = ring.value
                        if (p > 0f && p < 1f) {
                            val k = size.width / FRAME_W
                            drawCircle(
                                Jaune.copy(alpha = (1f - p) * 0.85f),
                                radius = DOT_R * k * (1f + p * 3.2f),
                                center = Offset(DOT_X * k, DOT_Y * k),
                                style = Stroke(width = 3.dp.toPx() * (1f - p * 0.6f)),
                            )
                        }
                    }
                    Image(
                        dot, contentDescription = null,
                        modifier = Modifier.matchParentSize().graphicsLayer {
                            translationY = dotDrop.value * dropPx
                            alpha = dotAlpha.value
                        },
                    )
                }
                Spacer(Modifier.height(14.dp))
                BasicText(
                    "STUDIO",
                    style = TextStyle(color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Bold, letterSpacing = 0.5.em),
                    modifier = Modifier.alpha(studio.value),
                )
            }
        }
        Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = fade.value)))
    }
}
