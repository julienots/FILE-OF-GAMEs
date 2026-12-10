package com.superessence.fenetres.ui

import android.provider.Settings
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.superessence.fenetres.Prefs
import com.superessence.fenetres.calc.CalcResult
import com.superessence.fenetres.calc.Evaluator
import com.superessence.fenetres.overlay.WindowKind
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext

val Lore = listOf(
    "Au-dessus de Pignon-Haut, les lucarnes ne restent jamais fermées.",
    "Chaque lucarne qui s'échappe d'un toit devient une petite fenêtre volante.",
    "Les Lucarniers les apprivoisent : l'une retient les mots, l'autre compte tout.",
    "Elles flottent par-dessus le reste, sans jamais cacher ce qui compte.",
    "Rangées d'un geste, elles attendent en bulle au bord de l'écran.",
)

@Composable
fun LoadingScreen(prefs: Prefs, onReady: () -> Unit) {
    val ctx = LocalContext.current
    var progress by remember { mutableFloatStateOf(0f) }
    val shown by animateFloatAsState(progress, tween(260), label = "progression")
    var ready by remember { mutableStateOf(false) }
    var loreIdx by remember { mutableIntStateOf(0) }

    LaunchedEffect(Unit) {
        // Vraies étapes de chargement, chacune fait avancer la barre.
        val steps: List<suspend () -> Unit> = listOf(
            { withContext(Dispatchers.IO) { prefs.note.length } },
            { withContext(Dispatchers.IO) { WindowKind.entries.forEach { prefs.loadRect(it.name) } } },
            { withContext(Dispatchers.Default) { check(Evaluator.evaluate("2+3*4") == CalcResult.Ok(14.0)) } },
            { Settings.canDrawOverlays(ctx) },
        )
        steps.forEachIndexed { i, step ->
            step()
            progress = (i + 1f) / steps.size
        }
        delay(400) // laisse la barre finir son animation
        ready = true
    }
    LaunchedEffect(Unit) {
        while (true) { delay(1900); loreIdx = (loreIdx + 1) % Lore.size }
    }

    Box(Modifier.fillMaxSize().background(C.Encre).windowInsetsPadding(WindowInsets.safeDrawing).padding(24.dp)) {
        Column(
            Modifier.fillMaxSize(),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
        ) {
            Emblem(Modifier.size(132.dp), tilt = -4f)
            Spacer(Modifier.height(20.dp))
            BasicText("Fenêtres Flottantes", style = titre(32.sp).copy(textAlign = TextAlign.Center))
            Spacer(Modifier.height(6.dp))
            BasicText("Des outils qui restent par-dessus tout", style = corps(16.sp, C.Papier.copy(alpha = 0.75f)).copy(textAlign = TextAlign.Center))
            Spacer(Modifier.height(36.dp))
            Box(
                Modifier.widthIn(max = 300.dp).fillMaxWidth().height(16.dp)
                    .background(C.ArdoiseSombre, RoundedCornerShape(8.dp))
                    .border(2.dp, C.Ardoise, RoundedCornerShape(8.dp))
                    .padding(3.dp)
            ) {
                Box(Modifier.fillMaxHeight().fillMaxWidth(shown.coerceIn(0.02f, 1f)).background(C.Menthe, RoundedCornerShape(5.dp)))
            }
            Spacer(Modifier.height(8.dp))
            BasicText("${(shown * 100).toInt()} %", style = corps(14.sp, C.Papier.copy(alpha = 0.6f)))
            Spacer(Modifier.height(22.dp))
            AnimatedContent(loreIdx, transitionSpec = { fadeIn(tween(400)) togetherWith fadeOut(tween(300)) }, label = "lore") { i ->
                BasicText(
                    Lore[i],
                    style = corps(15.sp, C.Papier.copy(alpha = 0.85f)).copy(fontStyle = FontStyle.Italic, textAlign = TextAlign.Center),
                    modifier = Modifier.widthIn(max = 320.dp).heightIn(min = 44.dp),
                )
            }
            Spacer(Modifier.height(28.dp))
            Box(Modifier.heightIn(min = 60.dp)) {
                androidx.compose.animation.AnimatedVisibility(ready, enter = fadeIn() + scaleIn(initialScale = 0.8f)) {
                    ReliefButton("Toucher pour commencer", C.Corail, C.CorailSombre, C.Encre,
                        Modifier.widthIn(min = 240.dp), onClick = onReady)
                }
            }
        }
    }
}
