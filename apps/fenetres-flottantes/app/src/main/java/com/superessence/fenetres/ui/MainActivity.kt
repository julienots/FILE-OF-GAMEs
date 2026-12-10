package com.superessence.fenetres.ui

import android.graphics.Color
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.tween
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import com.superessence.fenetres.Prefs

enum class Stage { INTRO, CHARGEMENT, ACCUEIL }

class MainActivity : ComponentActivity() {
    companion object { const val EXTRA_PICK_VIDEO = "choisir_video" }

    /** Incrémenté quand la fenêtre vidéo demande à choisir un fichier. */
    private val pickVideo = androidx.compose.runtime.mutableIntStateOf(0)

    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.getBooleanExtra(EXTRA_PICK_VIDEO, false)) pickVideo.intValue++
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(Color.TRANSPARENT),
        )
        val direct = intent.getBooleanExtra(EXTRA_PICK_VIDEO, false)
        if (direct && savedInstanceState == null) pickVideo.intValue++
        setContent { AppRoot(pickVideo.intValue, direct) }
    }
}

@Composable
fun AppRoot(pickVideo: Int, direct: Boolean) {
    val ctx = LocalContext.current
    val prefs = remember { Prefs(ctx) }
    // rememberSaveable : une rotation ne rejoue pas l'intro.
    var stage by rememberSaveable { mutableStateOfStage(if (direct) Stage.ACCUEIL else Stage.INTRO) }
    // une demande de choix de vidéo saute l'intro
    androidx.compose.runtime.LaunchedEffect(pickVideo) { if (pickVideo > 0) stage = Stage.ACCUEIL }
    Crossfade(stage, animationSpec = tween(300), label = "etapes") { s ->
        when (s) {
            Stage.INTRO -> StudioIntro(prefs) { stage = Stage.CHARGEMENT }
            Stage.CHARGEMENT -> LoadingScreen(prefs) { stage = Stage.ACCUEIL }
            Stage.ACCUEIL -> HomeScreen(prefs, pickVideo)
        }
    }
}

private fun mutableStateOfStage(s: Stage) = androidx.compose.runtime.mutableStateOf(s)
