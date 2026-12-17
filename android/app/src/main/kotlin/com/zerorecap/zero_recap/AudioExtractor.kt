package com.zerorecap.zero_recap

import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File
import java.nio.ByteBuffer

/** Copies the first audio track of a movie clip into a standalone M4A. */
object AudioExtractor {
    fun extract(context: Context, sourcePath: String): File {
        val extractor = MediaExtractor()
        extractor.setDataSource(sourcePath)
        var trackIndex = -1
        var format: MediaFormat? = null
        for (i in 0 until extractor.trackCount) {
            val f = extractor.getTrackFormat(i)
            val mime = f.getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("audio/")) {
                trackIndex = i
                format = f
                break
            }
        }
        if (trackIndex < 0 || format == null) {
            extractor.release()
            throw IllegalStateException("no audio track")
        }
        extractor.selectTrack(trackIndex)
        val outDir = File(context.cacheDir, "zero-recap-audio").apply { mkdirs() }
        val out = File(outDir, "zero-recap-audio-${System.currentTimeMillis()}.m4a")
        val muxer = MediaMuxer(out.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        try {
            val outTrack = muxer.addTrack(format)
            muxer.start()
            val buffer = ByteBuffer.allocate(1 shl 20)
            val info = MediaCodec.BufferInfo()
            try {
                while (true) {
                    val size = extractor.readSampleData(buffer, 0)
                    if (size < 0) break
                    info.offset = 0
                    info.size = size
                    info.presentationTimeUs = extractor.sampleTime
                    info.flags = extractor.sampleFlags
                    muxer.writeSampleData(outTrack, buffer, info)
                    extractor.advance()
                }
            } finally {
                try {
                    muxer.stop()
                } catch (_: Exception) {
                }
            }
        } finally {
            muxer.release()
            extractor.release()
        }
        return out
    }
}
