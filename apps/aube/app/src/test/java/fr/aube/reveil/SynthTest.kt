package fr.aube.reveil

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.io.RandomAccessFile
import kotlin.math.abs
import kotlin.math.sqrt

/** Rend un réveil accéléré (3 min) et vérifie la qualité du signal ; exporte un WAV d'écoute. */
class SynthTest {

    private fun renderTimeline(seconds: Int, tl: WakeTimeline, synth: Synth, sink: (FloatArray) -> Unit) {
        val buf = FloatArray(synth.sampleRate / 10)
        for (k in 0 until seconds * 10) {
            synth.target = tl.intensity(k * 100L)
            synth.render(buf)
            sink(buf)
        }
    }

    @Test fun cleanAndRising() {
        val synth = Synth(seed = 42)
        val tl = WakeTimeline(0, 60_000L, rampMs = 20_000L, insistAfterMs = 60_000L)
        val rmsPerSec = ArrayList<Double>()
        var peak = 0f
        var acc = 0.0; var n = 0
        val all = ArrayList<FloatArray>()
        renderTimeline(180, tl, synth) { b ->
            all += b.copyOf()
            for (x in b) {
                assertFalse("NaN", x.isNaN())
                peak = maxOf(peak, abs(x))
                acc += x * x; n++
            }
            if (n >= synth.sampleRate) { rmsPerSec += sqrt(acc / n); acc = 0.0; n = 0 }
        }
        val early = rmsPerSec.subList(2, 10).average()
        val atWake = rmsPerSec.subList(62, 70).average()
        val insist = rmsPerSec.subList(150, 178).average()
        println("RMS early=%.4f wake=%.4f insist=%.4f peak=%.3f".format(early, atWake, insist, peak))
        assertTrue("trop fort au début: $early", early < 0.02)
        assertTrue("pas de montée", atWake > early * 4)
        assertTrue("insistance pas plus forte", insist > atWake)
        assertTrue("écrêtage: $peak", peak < 0.99f)
        assertTrue("trop faible en insistance: $insist", insist > 0.08)

        // Export WAV 16 bits pour écoute
        val out = File("build/aube-reveil-accelere.wav")
        writeWav(out, all, synth.sampleRate)
        println("WAV: ${out.absolutePath}")
    }

    @Test fun fadeOutGoesSilent() {
        val s = Synth(seed = 1)
        s.target = 1f
        val buf = FloatArray(4410)
        repeat(30) { s.render(buf) }
        s.masterTarget = 0f
        repeat(30) { s.render(buf) }
        assertTrue(s.isSilent())
        assertTrue(buf.all { abs(it) < 0.01f })
    }

    @Test fun realtimeBudget() {
        val s = Synth(seed = 3)
        s.target = 1f
        val buf = FloatArray(1024)
        repeat(200) { s.render(buf) } // chauffe
        val t0 = System.nanoTime()
        val blocks = 44_100 * 10 / 1024
        repeat(blocks) { s.render(buf) }
        val ms = (System.nanoTime() - t0) / 1e6
        println("10 s d'audio rendues en %.0f ms".format(ms))
        assertTrue("trop lent pour du temps réel: $ms ms", ms < 2_000)
    }

    private fun writeWav(f: File, blocks: List<FloatArray>, sr: Int) {
        f.parentFile.mkdirs()
        val total = blocks.sumOf { it.size }
        RandomAccessFile(f, "rw").use { r ->
            r.setLength(0)
            fun le32(v: Int) { r.write(v and 0xFF); r.write(v shr 8 and 0xFF); r.write(v shr 16 and 0xFF); r.write(v shr 24 and 0xFF) }
            fun le16(v: Int) { r.write(v and 0xFF); r.write(v shr 8 and 0xFF) }
            r.writeBytes("RIFF"); le32(36 + total * 2); r.writeBytes("WAVEfmt ")
            le32(16); le16(1); le16(1); le32(sr); le32(sr * 2); le16(2); le16(16)
            r.writeBytes("data"); le32(total * 2)
            val bytes = ByteArray(total * 2); var i = 0
            for (b in blocks) for (x in b) {
                val v = (x.coerceIn(-1f, 1f) * 32767).toInt()
                bytes[i++] = (v and 0xFF).toByte(); bytes[i++] = (v shr 8 and 0xFF).toByte()
            }
            r.write(bytes)
        }
    }
}
