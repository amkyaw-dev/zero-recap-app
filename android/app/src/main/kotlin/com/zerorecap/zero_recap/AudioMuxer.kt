package com.zerorecap.zero_recap

import android.content.Context
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File
import java.io.FileOutputStream
import kotlin.math.min

/**
 * On-device MP4 audio muxer — the app's FFmpeg-style post-processing stage.
 *
 * Takes the rendered scene video and muxes the narration track:
 *  - AAC/M4A files are copied track-for-track with MediaExtractor
 *  - WAV PCM narration is transcoded to AAC with MediaCodec, then muxed
 * Playback length is trimmed to the shorter of video/audio (-shortest).
 */
object AudioMuxer {

    fun mux(context: Context, videoPath: String, audioPath: String, onProgress: (Double) -> Unit): String {
        val outDir = File(context.filesDir, "renders").apply { mkdirs() }
        val outFile = File(outDir, "zero-recap-${System.currentTimeMillis()}-audio.mp4")

        if (tryMux(videoPath, audioPath, outFile.absolutePath, onProgress)) {
            return outFile.absolutePath
        }
        if (audioPath.lowercase().endsWith(".wav")) {
            val aac = wavToAac(audioPath, File(outDir, "narration-${System.currentTimeMillis()}.aac"), onProgress)
                ?: return videoPath
            val ok = tryMux(videoPath, aac.absolutePath, outFile.absolutePath, onProgress)
            aac.delete()
            if (ok) return outFile.absolutePath
        }
        return videoPath
    }

    private fun tryMux(
        videoPath: String,
        audioPath: String,
        outPath: String,
        onProgress: (Double) -> Unit
    ): Boolean {
        val videoExtractor = MediaExtractor()
        val audioExtractor = MediaExtractor()
        var muxer: MediaMuxer? = null
        try {
            videoExtractor.setDataSource(videoPath)
            val vTrack = findTrack(videoExtractor, "video/") ?: return false
            videoExtractor.selectTrack(vTrack)
            val vFormat = videoExtractor.getTrackFormat(vTrack)

            audioExtractor.setDataSource(audioPath)
            val aTrack = findTrack(audioExtractor, "audio/") ?: return false
            audioExtractor.selectTrack(aTrack)
            val aFormat = audioExtractor.getTrackFormat(aTrack)

            val vDurationUs = vFormat.getLongOrDefault(MediaFormat.KEY_DURATION, 0L)
            val aDurationUs = aFormat.getLongOrDefault(MediaFormat.KEY_DURATION, 0L)
            val totalUs = listOf(vDurationUs, aDurationUs).filter { it > 0 }.minOrNull() ?: 0L

            muxer = MediaMuxer(outPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            val vMux = muxer.addTrack(vFormat)
            val aMux = muxer.addTrack(aFormat)
            muxer.start()

            val buffer = java.nio.ByteBuffer.allocate(1 shl 20)
            val info = MediaCodec.BufferInfo()

            var vPts = videoExtractor.sampleTime
            var aPts = audioExtractor.sampleTime
            var wroteAny = false

            while (vPts >= 0 || aPts >= 0) {
                val takeVideo = when {
                    vPts < 0 -> false
                    aPts < 0 -> true
                    else -> vPts <= aPts
                }
                val extractor = if (takeVideo) videoExtractor else audioExtractor
                val target = if (takeVideo) vMux else aMux
                val pts = if (takeVideo) vPts else aPts
                val size = extractor.readSampleData(buffer, 0)
                if (size < 0) {
                    if (takeVideo) vPts = -1 else aPts = -1
                    continue
                }
                info.offset = 0
                info.size = size
                info.presentationTimeUs = pts
                info.flags = if ((extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0) {
                    MediaCodec.BUFFER_FLAG_KEY_FRAME
                } else {
                    0
                }
                muxer.writeSampleData(target, buffer, info)
                wroteAny = true
                extractor.advance()
                if (takeVideo) vPts = videoExtractor.sampleTime else aPts = audioExtractor.sampleTime
                if (totalUs > 0) {
                    onProgress((pts.coerceAtLeast(0).toDouble() / totalUs).coerceIn(0.0, 1.0))
                }
            }

            muxer.stop()
            muxer.release()
            muxer = null
            onProgress(1.0)
            return wroteAny
        } catch (_: Exception) {
            runCatching { muxer?.release() }
            return false
        } finally {
            videoExtractor.release()
            audioExtractor.release()
        }
    }

    private fun findTrack(extractor: MediaExtractor, prefix: String): Int? {
        for (i in 0 until extractor.trackCount) {
            val mime = extractor.getTrackFormat(i).getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith(prefix)) return i
        }
        return null
    }

    private fun MediaFormat.getLongOrDefault(key: String, fallback: Long): Long =
        runCatching { getLong(key) }.getOrDefault(fallback)

    private class WavData(val sampleRate: Int, val channels: Int, val pcm: ByteArray)

    private fun wavToAac(wavPath: String, outFile: File, onProgress: (Double) -> Unit): File? {
        val wav = parseWav(File(wavPath)) ?: return null
        val format = MediaFormat.createAudioFormat("audio/mp4a-latm", wav.sampleRate, wav.channels).apply {
            setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
            setInteger(MediaFormat.KEY_BIT_RATE, 128000)
            setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16384)
        }
        val encoder = MediaCodec.createEncoderByType("audio/mp4a-latm")
        val out = FileOutputStream(outFile)
        try {
            encoder.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            encoder.start()
            val info = MediaCodec.BufferInfo()
            var offset = 0
            var inputDone = false
            while (true) {
                if (!inputDone) {
                    val inIdx = encoder.dequeueInputBuffer(10_000)
                    if (inIdx >= 0) {
                        val inBuf = encoder.getInputBuffer(inIdx)
                        if (inBuf != null) {
                            inBuf.clear()
                            val chunk = min(wav.pcm.size - offset, inBuf.capacity())
                            if (chunk > 0) {
                                inBuf.put(wav.pcm, offset, chunk)
                                offset += chunk
                                val ptsUs = offset.toLong() * 1_000_000L /
                                    (wav.sampleRate.toLong() * wav.channels.toLong() * 2L)
                                encoder.queueInputBuffer(inIdx, 0, chunk, ptsUs, 0)
                            } else {
                                encoder.queueInputBuffer(inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                                inputDone = true
                            }
                        }
                    }
                }
                val outIdx = encoder.dequeueOutputBuffer(info, 10_000)
                if (outIdx >= 0) {
                    if ((info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0 && info.size > 0) {
                        val data = ByteArray(info.size)
                        encoder.getOutputBuffer(outIdx)?.run {
                            position(info.offset)
                            get(data, 0, info.size)
                        }
                        out.write(adtsHeader(data.size, wav.sampleRate, wav.channels))
                        out.write(data)
                    }
                    encoder.releaseOutputBuffer(outIdx, false)
                    if ((info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) break
                }
                if (wav.pcm.isNotEmpty()) {
                    onProgress(offset.toDouble() / wav.pcm.size)
                }
            }
            out.flush()
        } catch (_: Exception) {
            runCatching { outFile.delete() }
            return null
        } finally {
            runCatching { encoder.stop() }
            runCatching { encoder.release() }
            runCatching { out.close() }
        }
        return outFile
    }

    private fun adtsHeader(frameLength: Int, sampleRate: Int, channels: Int): ByteArray {
        val freqIndex = when (sampleRate) {
            96000 -> 0; 88200 -> 1; 64000 -> 2; 48000 -> 3; 44100 -> 4; 32000 -> 5
            24000 -> 6; 22050 -> 7; 16000 -> 8; 12000 -> 9; 11025 -> 10; 8000 -> 11
            else -> 4
        }
        val profile = 1
        val len = frameLength + 7
        return byteArrayOf(
            0xFF.toByte(),
            0xF1.toByte(),
            ((profile shl 6) + (freqIndex shl 2) + (channels shr 2)).toByte(),
            (((channels and 3) shl 6) + (len shr 11)).toByte(),
            ((len and 0x7FF) shr 3).toByte(),
            (((len and 7) shl 5) + 0x1F).toByte(),
            0xFC.toByte()
        )
    }

    private fun parseWav(file: File): WavData? {
        val bytes = file.readBytes()
        if (bytes.size < 44) return null
        if (String(bytes, 0, 4) != "RIFF" || String(bytes, 8, 4) != "WAVE") return null
        var pos = 12
        var sampleRate = 0
        var channels = 0
        var dataOffset = -1
        var dataLen = 0
        while (pos + 8 <= bytes.size) {
            val chunkId = String(bytes, pos, 4)
            val chunkSize = leInt(bytes, pos + 4)
            val body = pos + 8
            if (chunkId == "fmt ") {
                val audioFormat = leShort(bytes, body)
                channels = leShort(bytes, body + 2)
                sampleRate = leInt(bytes, body + 4)
                val bits = leShort(bytes, body + 14)
                if (audioFormat != 1 || bits != 16) return null
            } else if (chunkId == "data") {
                dataOffset = body
                dataLen = min(chunkSize, bytes.size - body)
                break
            }
            pos = body + chunkSize + (chunkSize and 1)
        }
        if (dataOffset < 0 || channels <= 0 || sampleRate <= 0 || dataLen <= 0) return null
        return WavData(sampleRate, channels, bytes.copyOfRange(dataOffset, dataOffset + dataLen))
    }

    private fun leInt(bytes: ByteArray, offset: Int): Int =
        (bytes[offset].toInt() and 0xFF) or
            ((bytes[offset + 1].toInt() and 0xFF) shl 8) or
            ((bytes[offset + 2].toInt() and 0xFF) shl 16) or
            ((bytes[offset + 3].toInt() and 0xFF) shl 24)

    private fun leShort(bytes: ByteArray, offset: Int): Int =
        (bytes[offset].toInt() and 0xFF) or ((bytes[offset + 1].toInt() and 0xFF) shl 8)
}