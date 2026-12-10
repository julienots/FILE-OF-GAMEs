package com.superessence.fenetres.overlay

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.SeekBar
import android.widget.TextView
import android.widget.VideoView
import com.superessence.fenetres.R
import com.superessence.fenetres.ui.MainActivity

class VideoWindow(ctx: Context, wm: android.view.WindowManager, onClosed: (FloatingWindow) -> Unit) :
    FloatingWindow(ctx, WindowKind.VIDEO, wm, onClosed) {

    override val title = "Lecteur vidéo"
    override val iconRes = R.drawable.ic_video
    override val accent = Pal.ARDOISE
    override val accentDark = Pal.ARDOISE_SOMBRE
    override val barText = Pal.PAPIER
    override val tintIcon = true
    override val defaultWdp = 320
    override val defaultHdp = 360
    override val minWdp = 240
    override val minHdp = 300

    private val main = Handler(Looper.getMainLooper())
    private lateinit var video: VideoView
    private lateinit var empty: TextView
    private lateinit var playKey: ReliefKey
    private lateinit var seek: SeekBar
    private lateinit var time: TextView
    private var uri: Uri? = null
    /** Position et état à reprendre : la surface vidéo est recréée quand la fenêtre passe devant ou revient de bulle. */
    private var resumeAt = 0
    private var wantPlay = false
    private var userSeeking = false

    private val tick = object : Runnable {
        override fun run() {
            if (uri != null && video.isPlaying) {
                resumeAt = video.currentPosition
                if (!userSeeking) seek.progress = resumeAt
                time.text = "${fmt(resumeAt)} / ${fmt(video.duration)}"
            }
            main.postDelayed(this, 300)
        }
    }

    override fun createContent(): View {
        val col = LinearLayout(ctx).apply { orientation = LinearLayout.VERTICAL }
        val stage = FrameLayout(ctx).apply { setBackgroundColor(0xFF000000.toInt()) }
        video = VideoView(ctx)
        stage.addView(video, FrameLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.CENTER))
        empty = TextView(ctx).apply {
            text = "Aucune vidéo.\nTouche « Choisir » pour en ouvrir une."
            setTextColor(Pal.PAPIER); textSize = 15f; gravity = Gravity.CENTER
        }
        stage.addView(empty, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        stage.setOnClickListener { if (uri != null) togglePlay() }
        col.addView(stage, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))

        seek = SeekBar(ctx).apply {
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(s: SeekBar, p: Int, fromUser: Boolean) {
                    if (fromUser) time.text = "${fmt(p)} / ${fmt(video.duration)}"
                }
                override fun onStartTrackingTouch(s: SeekBar) { userSeeking = true }
                override fun onStopTrackingTouch(s: SeekBar) { userSeeking = false; resumeAt = s.progress; video.seekTo(s.progress) }
            })
        }
        time = TextView(ctx).apply { setTextColor(Pal.ARDOISE); textSize = 13f; text = "00:00 / 00:00" }
        val seekRow = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
            setPadding(0, 0, ctx.dp(10), 0)
            addView(seek, LinearLayout.LayoutParams(0, ctx.dp(44), 1f))
            addView(time)
        }
        col.addView(seekRow)

        playKey = ReliefKey(ctx, "Lecture", Pal.CORAIL, Pal.CORAIL_SOMBRE, Pal.ENCRE, 16f) { togglePlay() }
        val controls = ctx.row(
            ReliefKey(ctx, "−10 s", Pal.PAPIER, Pal.PAPIER_SOMBRE, Pal.ENCRE, 15f) { jump(-10_000) },
            playKey,
            ReliefKey(ctx, "+10 s", Pal.PAPIER, Pal.PAPIER_SOMBRE, Pal.ENCRE, 15f) { jump(10_000) },
            ReliefKey(ctx, "Choisir", Pal.MENTHE, Pal.MENTHE_SOMBRE, Pal.ENCRE, 15f) { pick() },
            gapDp = 4,
        ).apply { setPadding(ctx.dp(6), 0, ctx.dp(6), ctx.dp(6)) }
        col.addView(controls, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ctx.dp(58)))

        video.setOnPreparedListener { mp ->
            seek.max = video.duration
            if (resumeAt > 0) video.seekTo(resumeAt)
            mp.isLooping = false
            if (wantPlay) video.start()
            updatePlayKey()
        }
        video.setOnCompletionListener { wantPlay = false; resumeAt = 0; updatePlayKey() }
        video.setOnErrorListener { _, _, _ ->
            wantPlay = false
            empty.text = "Impossible de lire cette vidéo.\nTouche « Choisir » pour en prendre une autre."
            empty.visibility = View.VISIBLE
            updatePlayKey()
            true
        }

        prefs.str("video_uri").takeIf { it.isNotEmpty() }?.let {
            resumeAt = prefs.long("video_pos").toInt()
            load(Uri.parse(it), autoplay = false)
        }
        footer.text = "Touche la vidéo pour lecture / pause"
        main.post(tick)
        return col
    }

    fun load(u: Uri, autoplay: Boolean = true) {
        if (u != uri) { if (uri != null) resumeAt = 0; uri = u }
        wantPlay = autoplay
        empty.visibility = View.GONE
        try { video.setVideoURI(u) } catch (_: RuntimeException) { empty.visibility = View.VISIBLE }
        updatePlayKey()
    }

    private fun togglePlay() {
        if (uri == null) { pick(); return }
        if (video.isPlaying) { video.pause(); wantPlay = false; resumeAt = video.currentPosition; savePos() }
        else { video.start(); wantPlay = true }
        updatePlayKey()
    }

    private fun jump(ms: Int) {
        if (uri == null) return
        val d = video.duration.coerceAtLeast(0)
        resumeAt = (video.currentPosition + ms).coerceIn(0, d)
        video.seekTo(resumeAt)
        seek.progress = resumeAt
    }

    private fun pick() {
        val i = Intent(ctx, MainActivity::class.java)
            .putExtra(MainActivity.EXTRA_PICK_VIDEO, true)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        try { ctx.startActivity(i) } catch (_: RuntimeException) {}
    }

    private fun updatePlayKey() { playKey.text = if (wantPlay) "Pause" else "Lecture" }

    private fun savePos() { prefs.putLong("video_pos", resumeAt.toLong()) }

    private fun fmt(ms: Int): String {
        val s = (ms.coerceAtLeast(0)) / 1000
        return if (s >= 3600) "%d:%02d:%02d".format(s / 3600, (s % 3600) / 60, s % 60) else "%02d:%02d".format(s / 60, s % 60)
    }

    override fun onDetached() {
        main.removeCallbacksAndMessages(null)
        if (uri != null) { if (video.isPlaying) resumeAt = video.currentPosition; savePos() }
        video.stopPlayback()
    }
}
