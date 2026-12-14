package fr.aube.reveil

import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.pow
import kotlin.math.sin

/**
 * Musique de réveil générative, mono, float.
 * Une seule commande : [target] (0..1). Les couches entrent progressivement :
 *  nappes + brise (toujours) → oiseaux (~0,1) → basse (~0,3) → kalimba (~0,45) → cloches (~0,86) → arpège doublé (~0,97).
 * Pure (aucune dépendance Android) pour pouvoir être rendue et vérifiée en JVM.
 */
class Synth(val sampleRate: Int = 44_100, seed: Long = System.nanoTime()) {

    @Volatile var target = 0f
    @Volatile var masterTarget = 1f

    private val sr = sampleRate.toFloat()
    private var level = 0f
    private var master = 0f
    private var t = 0L
    private var rngState = seed xor 0x2545F4914F6CDD1DL or 1L

    private val kLevel = 1f - exp(-1f / (1.5f * sr))
    private val kMaster = 1f - exp(-1f / (0.4f * sr))

    // ---------- utilitaires ----------
    private fun rnd(): Float {
        var x = rngState
        x = x xor (x shl 13); x = x xor (x ushr 7); x = x xor (x shl 17)
        rngState = x
        return ((x ushr 40).toFloat() / (1L shl 24).toFloat())
    }

    private fun smooth(e0: Float, e1: Float, x: Float): Float {
        val v = ((x - e0) / (e1 - e0)).coerceIn(0f, 1f)
        return v * v * (3f - 2f * v)
    }

    // ---------- harmonie ----------
    private val chords = arrayOf(
        intArrayOf(50, 57, 61, 64, 66), // Dmaj9
        intArrayOf(47, 54, 57, 61, 62), // Bm9
        intArrayOf(43, 50, 59, 66, 69), // Gmaj9
        intArrayOf(45, 52, 59, 61, 64), // Aadd9
    )
    private val chordLen = (9.0f * sr).toLong()
    private var chordIdx = -1

    // ---------- nappes ----------
    private class PadVoice(val f: Float, val amp: Float, val bass: Boolean, val lfoRate: Float, var lfo: Float) {
        var p1 = 0f; var p2 = 0f; var p3 = 0f; var env = 0f; var releasing = false
    }
    private val pads = ArrayList<PadVoice>()
    private val kAttack = 1f - exp(-1f / (1.6f * sr))
    private val kRelease = 1f - exp(-1f / (2.2f * sr))

    // ---------- brise ----------
    private var lp1 = 0f; private var lp2 = 0f; private var breezePh = 0f

    // ---------- oiseaux ----------
    private class Chirp(var delay: Int, val len: Int, val f0: Float, val f1: Float, val amp: Float) {
        var i = 0; var ph = 0f; var vib = 0f
    }
    private val chirps = ArrayList<Chirp>()
    private var nextBirdAt = (3f * sr).toLong()

    // ---------- kalimba ----------
    private class Pluck(val f: Float, val amp: Float, sr: Float) {
        var p1 = 0f; var p2 = 0f; var d1 = 1f; var d2 = 1f; var n = 0
        val k1 = exp(-3.0f / sr); val k2 = exp(-13f / sr)
    }
    private val plucks = ArrayList<Pluck>()
    private var nextStep = 0L
    private var stepIdx = 0
    private val pattern = intArrayOf(0, 2, 4, 1, 3, 2, 4, 3)

    // ---------- cloches ----------
    private class Bell(val f: Float, val amp: Float, sr: Float) {
        val ratios = floatArrayOf(1f, 2.76f, 5.40f, 8.93f)
        val amps = floatArrayOf(0.50f, 0.26f, 0.12f, 0.06f)
        val k = floatArrayOf(exp(-1.3f / sr), exp(-2.1f / sr), exp(-3.4f / sr), exp(-5f / sr))
        val ph = FloatArray(4); val d = floatArrayOf(1f, 1f, 1f, 1f); var n = 0
    }
    private val bells = ArrayList<Bell>()
    private var nextBellAt = 0L

    // ---------- réverb (Freeverb allégé) ----------
    private val combLen = intArrayOf(1116, 1188, 1277, 1356, 1422, 1491)
    private val combs = Array(combLen.size) { FloatArray(combLen[it]) }
    private val combIdx = IntArray(combLen.size)
    private val combStore = FloatArray(combLen.size)
    private val apLen = intArrayOf(556, 441, 341)
    private val aps = Array(apLen.size) { FloatArray(apLen[it]) }
    private val apIdx = IntArray(apLen.size)

    private fun reverb(input: Float): Float {
        var out = 0f
        val inp = input * 0.12f
        for (c in combs.indices) {
            val buf = combs[c]; val i = combIdx[c]
            val y = buf[i]
            combStore[c] = y * 0.72f + combStore[c] * 0.28f
            buf[i] = inp + combStore[c] * 0.83f
            combIdx[c] = if (i + 1 == buf.size) 0 else i + 1
            out += y
        }
        for (a in aps.indices) {
            val buf = aps[a]; val i = apIdx[a]
            val b = buf[i]
            buf[i] = out + b * 0.5f
            out = b - out
            apIdx[a] = if (i + 1 == buf.size) 0 else i + 1
        }
        return out
    }

    // ---------- événements ----------
    private fun onChord(idx: Int) {
        for (v in pads) v.releasing = true
        val c = chords[idx]
        for (m in c) pads += PadVoice(mtof(m.toFloat()), 0.105f, false, 0.08f + 0.2f * rnd(), rnd())
        pads += PadVoice(mtof((c[0] - 12).toFloat()), 0.20f, true, 0.05f, 0f)
        nextBellAt = t
    }

    private fun arpNotes(): IntArray {
        val c = chords[chordIdx.coerceAtLeast(0)]
        return c.map { var m = it; while (m < 62) m += 12; m }.distinct().sorted().toIntArray()
    }

    private fun spawnBirdBurst(birdLevel: Float) {
        val n = 2 + (rnd() * 4).toInt()
        val base = 2500f + rnd() * 1800f
        val up = rnd() > 0.4f
        var delay = 0
        repeat(n) {
            val len = ((0.05f + rnd() * 0.07f) * sr).toInt()
            val f0 = base * (0.92f + rnd() * 0.16f)
            val f1 = if (up) f0 * (1.2f + rnd() * 0.3f) else f0 * (0.65f + rnd() * 0.15f)
            chirps += Chirp(delay, len, f0, f1, (0.05f + rnd() * 0.04f) * birdLevel)
            delay += len + ((0.03f + rnd() * 0.07f) * sr).toInt()
        }
    }

    /** Remplit [out] de [n] échantillons. */
    fun render(out: FloatArray, n: Int = out.size) {
        for (s in 0 until n) {
            level += (target - level) * kLevel
            master += (masterTarget - master) * kMaster
            val lv = level

            // Progression d'accords
            val ci = ((t / chordLen) % chords.size).toInt()
            if (ci != chordIdx) { chordIdx = ci; onChord(ci) }

            val bassLevel = smooth(0.25f, 0.65f, lv)
            val birdLevel = smooth(0.08f, 0.35f, lv) * (1f - 0.45f * smooth(0.9f, 1f, lv))
            val arpLevel = smooth(0.42f, 0.70f, lv)
            val bellLevel = smooth(0.86f, 0.97f, lv)

            // Nappes
            var pad = 0f; var bass = 0f
            var i = 0
            while (i < pads.size) {
                val v = pads[i]
                if (v.releasing) v.env -= v.env * kRelease else v.env += (1f - v.env) * kAttack
                if (v.releasing && v.env < 0.0004f) { pads.removeAt(i); continue }
                v.p1 = wrap(v.p1 + v.f / sr)
                v.p2 = wrap(v.p2 + v.f * 1.0023f / sr)
                v.lfo = wrap(v.lfo + v.lfoRate / sr)
                if (v.bass) {
                    bass += sinp(v.p1) * v.env * v.amp
                } else {
                    v.p3 = wrap(v.p3 + v.f * 2f / sr)
                    val trem = 0.85f + 0.15f * sinp(v.lfo)
                    pad += (sinp(v.p1) * 0.55f + sinp(v.p2) * 0.45f + sinp(v.p3) * 0.12f * lv) * v.env * v.amp * trem
                }
                i++
            }

            // Brise
            val noise = rnd() * 2f - 1f
            lp1 += (noise - lp1) * 0.035f
            lp2 += (lp1 - lp2) * 0.035f
            breezePh = wrap(breezePh + 0.07f / sr)
            val breeze = lp2 * 2.2f * (0.45f + 0.55f * sinp(breezePh)) * (1f - 0.6f * lv)

            // Oiseaux
            if (t >= nextBirdAt) {
                if (birdLevel > 0.02f) spawnBirdBurst(birdLevel)
                nextBirdAt = t + ((1.8f + rnd() * 5f) / (0.35f + birdLevel) * sr).toLong()
            }
            var birds = 0f
            i = 0
            while (i < chirps.size) {
                val c = chirps[i]
                if (c.delay > 0) { c.delay--; i++; continue }
                if (c.i >= c.len) { chirps.removeAt(i); continue }
                val x = c.i.toFloat() / c.len
                val e = sinp(x * 0.5f); val env = e * e
                c.vib = wrap(c.vib + 32f / sr)
                val f = (c.f0 + (c.f1 - c.f0) * x) * (1f + 0.025f * sinp(c.vib))
                c.ph = wrap(c.ph + f / sr)
                birds += sinp(c.ph) * env * c.amp
                c.i++; i++
            }

            // Kalimba
            if (arpLevel > 0.01f && t >= nextStep) {
                val notes = arpNotes()
                val m = notes[pattern[stepIdx % pattern.size] % notes.size] + if (stepIdx % 16 >= 8) 12 else 0
                val accent = if (stepIdx % 8 == 0) 1f else 0.72f + 0.2f * rnd()
                if (rnd() < 0.55f + 0.45f * arpLevel) plucks += Pluck(mtof(m.toFloat()), 0.17f * arpLevel * accent, sr)
                stepIdx++
                val step = 60f / 84f / 2f * (if (lv > 0.97f) 0.5f else 1f)
                nextStep = t + (step * sr).toLong()
            }
            var arp = 0f
            i = 0
            while (i < plucks.size) {
                val p = plucks[i]
                if (p.d1 < 0.0006f) { plucks.removeAt(i); continue }
                p.p1 = wrap(p.p1 + p.f / sr)
                p.p2 = wrap(p.p2 + p.f * 4f / sr)
                val atk = (p.n / (0.004f * sr)).coerceAtMost(1f)
                arp += (sinp(p.p1) * p.d1 + 0.32f * sinp(p.p2) * p.d2) * p.amp * atk
                p.d1 *= p.k1; p.d2 *= p.k2; p.n++
                i++
            }

            // Cloches
            if (bellLevel > 0.01f && t >= nextBellAt) {
                val c = chords[chordIdx]
                var m = c[c.size - 1]; while (m < 78) m += 12
                bells += Bell(mtof(m.toFloat()), 0.16f * bellLevel, sr)
                nextBellAt = t + (4.5f * sr).toLong()
            }
            var bell = 0f
            i = 0
            while (i < bells.size) {
                val b = bells[i]
                if (b.d[0] < 0.0006f) { bells.removeAt(i); continue }
                var v = 0f
                for (k in 0 until 4) {
                    b.ph[k] = wrap(b.ph[k] + b.f * b.ratios[k] / sr)
                    v += sinp(b.ph[k]) * b.amps[k] * b.d[k]
                    b.d[k] *= b.k[k]
                }
                val atk = (b.n / (0.003f * sr)).coerceAtMost(1f)
                bell += v * b.amp * atk
                b.n++; i++
            }

            val dry = pad * (1f - 0.25f * lv) + bass * bassLevel + breeze + birds + arp + bell
            val wet = reverb(dry)
            val amp = lv.pow(1.25f) * 0.95f * master
            out[s] = softClip((dry * 0.78f + wet * 0.5f) * amp * 1.6f)
            t++
        }
    }

    fun isSilent(): Boolean = masterTarget == 0f && master < 0.001f
    val currentLevel: Float get() = level

    companion object {
        private const val TABLE = 4096
        private val SIN = FloatArray(TABLE + 1) { sin(2.0 * PI * it / TABLE).toFloat() }

        fun mtof(m: Float): Float = 440f * 2f.pow((m - 69f) / 12f)

        /** Sinus tabulé, phase en tours [0,1). */
        fun sinp(phase: Float): Float {
            val x = phase * TABLE
            val i = x.toInt() and (TABLE - 1)
            val f = x - x.toInt()
            val a = SIN[i]
            return a + (SIN[i + 1] - a) * f
        }

        private fun wrap(p: Float): Float = if (p >= 1f) p - p.toInt() else p

        private fun softClip(x: Float): Float {
            val c = x.coerceIn(-3f, 3f)
            return c * (27f + c * c) / (27f + 9f * c * c)
        }
    }
}
