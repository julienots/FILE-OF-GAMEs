package com.superessence.fenetres.ui

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.superessence.fenetres.overlay.Feedback

object C {
    val Encre = Color(0xFF1B2B34)
    val Papier = Color(0xFFF3E9D2)
    val PapierSombre = Color(0xFFD5C39E)
    val Corail = Color(0xFFF06B4F)
    val CorailSombre = Color(0xFFB8462F)
    val Menthe = Color(0xFF7FC8A9)
    val MentheSombre = Color(0xFF4E9479)
    val Ardoise = Color(0xFF3B4A55)
    val ArdoiseSombre = Color(0xFF26313A)
}

fun titre(size: TextUnit, color: Color = C.Papier) =
    TextStyle(color = color, fontSize = size, fontWeight = FontWeight.Black, letterSpacing = 0.2.sp)

fun corps(size: TextUnit = 16.sp, color: Color = C.Papier, weight: FontWeight = FontWeight.Normal) =
    TextStyle(color = color, fontSize = size, fontWeight = weight, lineHeight = size * 1.35f)

/** Bouton en relief : socle sombre, face qui s'enfonce, petit rebond, son et vibration. */
@Composable
fun ReliefButton(
    label: String,
    face: Color,
    shade: Color,
    textColor: Color,
    modifier: Modifier = Modifier,
    height: Dp = 56.dp,
    onClick: () -> Unit,
) {
    val src = remember { MutableInteractionSource() }
    val pressed by src.collectIsPressedAsState()
    val scale by animateFloatAsState(if (pressed) 0.96f else 1f, spring(dampingRatio = 0.4f, stiffness = 900f), label = "rebond")
    val view = LocalView.current
    val depth = 4.dp
    Box(
        modifier
            .heightIn(min = height)
            .scale(scale)
            .clickable(src, indication = null, role = Role.Button) { Feedback.click(view); onClick() },
    ) {
        Box(
            Modifier.matchParentSize().padding(top = depth)
                .background(shade, RoundedCornerShape(16.dp))
                .border(2.dp, C.Encre, RoundedCornerShape(16.dp))
        )
        Box(
            Modifier.matchParentSize()
                .padding(bottom = depth)
                .offset(y = if (pressed) depth else 0.dp)
                .background(face, RoundedCornerShape(16.dp))
                .border(2.dp, C.Encre, RoundedCornerShape(16.dp)),
            contentAlignment = Alignment.Center,
        ) {
            BasicText(label, style = corps(18.sp, textColor, FontWeight.Bold).copy(textAlign = TextAlign.Center),
                modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp))
        }
    }
}

/** Emblème « la Lucarne » : deux fenêtres arrondies superposées. */
@Composable
fun Emblem(modifier: Modifier, tilt: Float = 0f) {
    Canvas(modifier) {
        val u = size.minDimension / 60f
        rotate(tilt) {
            window(Offset(6 * u, 8 * u), Size(34 * u, 28 * u), u, C.Menthe, C.MentheSombre, lines = false)
            window(Offset(20 * u, 24 * u), Size(34 * u, 28 * u), u, C.Papier, C.Corail, lines = true)
        }
    }
}

private fun DrawScope.window(o: Offset, s: Size, u: Float, body: Color, bar: Color, lines: Boolean) {
    val r = CornerRadius(5 * u)
    drawRoundRect(Color.Black.copy(alpha = 0.3f), o + Offset(2 * u, 3 * u), s, r)
    drawRoundRect(body, o, s, r)
    drawRoundRect(bar, o, Size(s.width, 8 * u), r)
    drawRect(bar, o + Offset(0f, 4 * u), Size(s.width, 4 * u))
    drawRoundRect(C.Encre, o, s, r, style = Stroke(2.4f * u))
    drawLine(C.Encre, o + Offset(0f, 8 * u), o + Offset(s.width, 8 * u), 2f * u)
    if (lines) {
        drawLine(C.Ardoise, o + Offset(5 * u, 15 * u), o + Offset(24 * u, 15 * u), 2.4f * u, StrokeCap.Round)
        drawLine(C.Ardoise, o + Offset(5 * u, 21 * u), o + Offset(17 * u, 21 * u), 2.4f * u, StrokeCap.Round)
    }
}
