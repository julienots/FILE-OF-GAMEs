package com.superessence.fenetres.ui

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import com.superessence.fenetres.Prefs
import com.superessence.fenetres.R
import com.superessence.fenetres.overlay.Feedback
import com.superessence.fenetres.overlay.FloatingService
import com.superessence.fenetres.overlay.WindowKind

@Composable
fun HomeScreen(prefs: Prefs, pickVideo: Int = 0) {
    val ctx = LocalContext.current
    val view = LocalView.current
    var granted by remember { mutableStateOf(Settings.canDrawOverlays(ctx)) }
    var sound by remember { mutableStateOf(prefs.soundOn) }
    var pending by remember { mutableStateOf<WindowKind?>(null) }
    val open by FloatingService.openWindows.collectAsState()

    val notifLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { }
    val videoPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) {
            runCatching {
                ctx.contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            prefs.videoUri = uri.toString()
            FloatingService.open(ctx, WindowKind.VIDEO, uri)
        }
    }
    androidx.compose.runtime.LaunchedEffect(pickVideo) {
        if (pickVideo > 0) runCatching { videoPicker.launch(arrayOf("video/*")) }
    }

    fun askOverlay() {
        val i = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:${ctx.packageName}"))
        runCatching { ctx.startActivity(i) }.onFailure {
            ctx.startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION))
        }
    }

    fun launch(kind: WindowKind) {
        if (!Settings.canDrawOverlays(ctx)) { pending = kind; askOverlay(); return }
        if (Build.VERSION.SDK_INT >= 33 &&
            ContextCompat.checkSelfPermission(ctx, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED &&
            !prefs.notifAsked
        ) {
            prefs.notifAsked = true
            notifLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
        }
        if (kind == WindowKind.VIDEO && prefs.videoUri.isEmpty()) {
            runCatching { videoPicker.launch(arrayOf("video/*")) }
            return
        }
        FloatingService.open(ctx, kind)
    }

    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) {
        granted = Settings.canDrawOverlays(ctx)
        // retour des réglages : on ouvre l'outil demandé si l'autorisation vient d'être donnée
        val k = pending
        if (granted && k != null) { pending = null; launch(k) }
    }

    Box(Modifier.fillMaxSize().background(C.Encre)) {
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState())
                .windowInsetsPadding(WindowInsets.safeDrawing)
                .padding(horizontal = 20.dp, vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Emblem(Modifier.size(56.dp), tilt = -4f)
                Spacer(Modifier.width(12.dp))
                Column {
                    BasicText("Fenêtres Flottantes", style = titre(26.sp))
                    BasicText("par Super Essence Studio", style = corps(13.sp, C.Papier.copy(alpha = 0.6f)))
                }
            }
            BasicText(
                "Ouvre un outil : il reste par-dessus toutes tes applis. Déplace-le par sa barre, agrandis-le par le coin, réduis-le en bulle.",
                style = corps(16.sp, C.Papier.copy(alpha = 0.85f)),
            )

            if (!granted) PermissionCard(onAllow = ::askOverlay)

            ToolTile(
                "Bloc-notes", "Tes notes sont enregistrées toutes seules, même si l'appli est fermée.",
                R.drawable.ic_note, C.Menthe, C.MentheSombre, WindowKind.NOTES in open,
            ) { launch(WindowKind.NOTES) }
            ToolTile(
                "Calculatrice", "Le résultat s'affiche pendant que tu tapes. Touche l'écran pour le copier.",
                R.drawable.ic_calc, C.Corail, C.CorailSombre, WindowKind.CALC in open,
            ) { launch(WindowKind.CALC) }

            ToolTile(
                "Minuteur", "Compte à rebours avec alarme, et chronomètre avec tours.",
                R.drawable.ic_timer, C.PapierSombre, C.Ardoise, WindowKind.TIMER in open, tint = true,
            ) { launch(WindowKind.TIMER) }
            ToolTile(
                "Convertisseur", "Longueur, masse, température, volume, vitesse, surface, données, durée.",
                R.drawable.ic_convert, C.Menthe, C.MentheSombre, WindowKind.CONVERT in open, tint = true,
            ) { launch(WindowKind.CONVERT) }
            ToolTile(
                "Lecteur vidéo", "Une vidéo de ton téléphone dans une petite fenêtre, pendant que tu fais autre chose.",
                R.drawable.ic_video, C.Ardoise, C.ArdoiseSombre, WindowKind.VIDEO in open, tint = true, light = true,
            ) { launch(WindowKind.VIDEO) }
            ToolTile(
                "Applis", "Lance n'importe quelle appli depuis une fenêtre flottante, en fenêtre si ton téléphone le permet.",
                R.drawable.ic_apps, C.Corail, C.CorailSombre, WindowKind.APPS in open, tint = true,
            ) { launch(WindowKind.APPS) }

            Row(
                Modifier.fillMaxWidth().heightIn(min = 56.dp)
                    .toggleable(sound, role = Role.Switch) {
                        sound = it; prefs.soundOn = it
                        Feedback.click(view)
                    },
                verticalAlignment = Alignment.CenterVertically,
            ) {
                BasicText("Sons des touches", style = corps(17.sp, C.Papier, FontWeight.Bold), modifier = Modifier.weight(1f))
                Toggle(sound)
            }

            if (open.isNotEmpty()) {
                ReliefButton("Fermer toutes les fenêtres", C.Ardoise, C.ArdoiseSombre, C.Papier, Modifier.fillMaxWidth()) {
                    FloatingService.closeAll(ctx)
                }
            }
            Spacer(Modifier.height(8.dp))
        }
    }
}

@Composable
private fun PermissionCard(onAllow: () -> Unit) {
    Column(
        Modifier.fillMaxWidth()
            .background(C.Papier, RoundedCornerShape(18.dp))
            .border(3.dp, C.Corail, RoundedCornerShape(18.dp))
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        BasicText("Une autorisation est nécessaire", style = titre(19.sp, C.Encre))
        BasicText(
            "Pour flotter au-dessus des autres applis, Android demande l'autorisation « Superposition sur d'autres applis ». Active-la pour Fenêtres Flottantes, puis reviens ici.",
            style = corps(15.sp, C.Ardoise),
        )
        ReliefButton("Autoriser l'affichage", C.Corail, C.CorailSombre, C.Encre, Modifier.fillMaxWidth(), onClick = onAllow)
    }
}

@Composable
private fun ToolTile(
    name: String, desc: String, icon: Int, face: Color, shade: Color, isOpen: Boolean,
    tint: Boolean = false, light: Boolean = false, onOpen: () -> Unit,
) {
    val ink = if (light) C.Papier else C.Encre
    val view = LocalView.current
    Box(
        Modifier.fillMaxWidth().heightIn(min = 112.dp)
            .clickable(role = Role.Button, onClickLabel = "Ouvrir $name") { Feedback.click(view); onOpen() }
    ) {
        Box(Modifier.matchParentSize().padding(top = 5.dp).background(shade, RoundedCornerShape(20.dp)).border(2.dp, C.Encre, RoundedCornerShape(20.dp)))
        Row(
            Modifier.fillMaxWidth().padding(bottom = 5.dp).heightIn(min = 108.dp)
                .background(face, RoundedCornerShape(20.dp))
                .border(2.dp, C.Encre, RoundedCornerShape(20.dp))
                .padding(16.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.size(64.dp).background(C.Encre, CircleShape), contentAlignment = Alignment.Center) {
                Image(painterResource(icon), null, Modifier.size(34.dp), colorFilter = if (tint) ColorFilter.tint(C.Papier) else null)
            }
            Spacer(Modifier.width(14.dp))
            Column(Modifier.weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    BasicText(name, style = titre(21.sp, ink))
                    if (isOpen) {
                        Spacer(Modifier.width(8.dp))
                        BasicText("OUVERTE", style = corps(11.sp, if (light) C.Encre else C.Papier, FontWeight.Bold),
                            modifier = Modifier.background(ink, RoundedCornerShape(6.dp)).padding(horizontal = 6.dp, vertical = 2.dp))
                    }
                }
                Spacer(Modifier.height(4.dp))
                BasicText(desc, style = corps(14.sp, ink.copy(alpha = 0.85f)))
            }
        }
    }
}

@Composable
private fun Toggle(on: Boolean) {
    Box(
        Modifier.size(width = 56.dp, height = 32.dp)
            .background(if (on) C.Menthe else C.Ardoise, RoundedCornerShape(16.dp))
            .border(2.dp, C.Encre, RoundedCornerShape(16.dp))
            .padding(4.dp),
        contentAlignment = if (on) Alignment.CenterEnd else Alignment.CenterStart,
    ) {
        Box(Modifier.size(22.dp).background(C.Papier, CircleShape).border(2.dp, C.Encre, CircleShape))
    }
}
