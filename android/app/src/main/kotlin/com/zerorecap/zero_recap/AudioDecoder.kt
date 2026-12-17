package com.zerorecap.zero_recap

import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteOrder

/** Decodes the first audio track of a media file into 16 kHz mono PCM16. */
object AudioDecoder {
    private const val TARGET_RATE = 16000

    fun decodePcm16k(context: Context, sourcePath: String): File {
        val extractor = MediaExtractor()
        extractor.setDataSource(sourcePath)
        var track = -1
        var format: MediaFormat? = null
        for (i in 0 until extractor.trackCount) {
            val f = extractor.getTrackFormat(i)
            val mime = f.getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("audio/")) {
                track = i
                format = f
                break
            }
        }
        if (track < 0 || format == null) {
            extractor.release()
            throw IllegalStateException("no audio track")
        }
        val mime = format.getString(MediaFormat.KEY_MIME)!!
        val srcRate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        val channels = maxOf(1, format.getInteger(MediaFormat.KEY_CHANNEL_COUNT))
        extractor.selectTrack(track)

        val codec = MediaCodec.createDecoderByType(mime)
        codec.configure(format, null, null, 0)
        codec.start()

        val outDir = File(context.cacheDir, "zero-recap-pcm").apply { mkdirs() }
        val outFile = File(outDir, "zero-recap-${System.currentTimeMillis()}.pcm")
        val out = BufferedOutputStream(FileOutputStream(outFile), 1 shl 16)

        // Linear resampler from the source rate to 16 kHz mono.
        val ratio = srcRate.toDouble() / TARGET_RATE
        var residual = 0.0
        var prev = 0f
        var hasPrev = false
        val pair = ByteArray(2)
        fun emit(sample: Float) {
            val s = (sample.coerceIn(-1f, 1f) * 32767f).toInt()
            pair[0] = (s and 0xFF).toByte()
            pair[1] = ((s shr 8) and 0xFF).toByte()
            out.write(pair)
        }
        fun feed(sample: Float) {
            if (!hasPrev) {
                prev = sample
                hasPrev = true
                return
            }
            while (residual < 1.0) {
                emit(prev + (sample - prev) * residual.toFloat())
                residual += ratio
            }
            residual -= 1.0
            prev = sample
        }

        val info = MediaCodec.BufferInfo()
        var inputDone = false
        var outputDone = false
        try {
            while (!outputDone) {
                if (!inputDone) {
                    val inIdx = codec.dequeueInputBuffer(10_000)
                    if (inIdx >= 0) {
                        val ib = codec.getInputBuffer(inIdx)!!
                        val size = extractor.readSampleData(ib, 0)
                        if (size < 0) {
                            codec.queueInputBuffer(
                                inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM
                            )
                            inputDone = true
                        } else {
                            codec.queueInputBuffer(inIdx, 0, size, extractor.sampleTime, 0)
                            extractor.advance()
                        }
                    }
                }
                val outIdx = codec.dequeueOutputBuffer(info, 10_000)
                if (outIdx >= 0) {
                    val ob = codec.getOutputBuffer(outIdx)!!
                    if (info.size > 0) {
                        ob.position(info.offset)
                        ob.limit(info.offset + info.size)
                        val bb = ob.order(ByteOrder.LITTLE_ENDIAN)
                        while (bb.remaining() >= 2 * channels) {
                            var mix = 0f
                            for (c in 0 until channels) {
                                mix += bb.short.toFloat() / 32768f
                            }
                            feed(mix / channels)
                        }
                    }
                    codec.releaseOutputBuffer(outIdx, false)
                    if ((info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                        outputDone = true
                    }
                }
            }
        } finally {
            try {
                out.close()
            } catch (_: Exception) {
            }
            try {
                codec.stop()
            } catch (_: Exception) {
            }
            codec.release()
            extractor.release()
        }
        return outFile
    }
}
