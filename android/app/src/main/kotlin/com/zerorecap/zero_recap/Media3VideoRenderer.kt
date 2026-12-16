package com.zerorecap.zero_recap

import android.content.Context
import android.media.MediaMetadataRetriever
import android.net.Uri
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.ScaleAndRotateTransformation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import java.io.File
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Movie-clip renderer built on Jetpack Media3 Transformer.
 *
 * Takes an imported movie clip and exports it re-scaled to the project
 * resolution so every recap has a consistent delivery size.
 */
object Media3VideoRenderer {

    @androidx.annotation.OptIn(UnstableApi::class)
    fun exportClip(context: Context, args: Map<*, *>, onProgress: (Double) -> Unit): File {
        val sourcePath = args["sourcePath"] as? String
            ?: throw IllegalArgumentException("No source clip provided")
        val width = ((args["width"] as? Number)?.toInt() ?: 1280).coerceAtLeast(2)
        val height = ((args["height"] as? Number)?.toInt() ?: 720).coerceAtLeast(2)

        var durationMs = 0L
        var srcWidth = width
        var srcHeight = height
        runCatching {
            val retriever = MediaMetadataRetriever()
            try {
                retriever.setDataSource(sourcePath)
                durationMs = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                    ?.toLong() ?: 0L
                srcWidth = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
                    ?.toInt() ?: width
                srcHeight = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
                    ?.toInt() ?: height
            } finally {
                retriever.release()
            }
        }

        val outDir = File(context.filesDir, "renders").apply { mkdirs() }
        val outFile = File(outDir, "zero-recap-clip-${System.currentTimeMillis()}.mp4")

        val latch = CountDownLatch(1)
        var failure: ExportException? = null

        val transformer = Transformer.Builder(context)
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                    latch.countDown()
                }

                override fun onError(
                    composition: Composition,
                    exportResult: ExportResult,
                    exportException: ExportException
                ) {
                    failure = exportException
                    latch.countDown()
                }
            })
            .build()

        val mediaItem = MediaItem.fromUri(Uri.fromFile(File(sourcePath)))
        val scaleEffect: Effect = ScaleAndRotateTransformation.Builder()
            .setScale(
                width.toFloat() / srcWidth.coerceAtLeast(1),
                height.toFloat() / srcHeight.coerceAtLeast(1),
            )
            .build()
        val effects = Effects(emptyList(), listOf(scaleEffect))
        val editedItem = EditedMediaItem.Builder(mediaItem).setEffects(effects).build()
        val composition = Composition.Builder(
            EditedMediaItemSequence(listOf(editedItem))
        ).build()

        val progressHolder = ProgressHolder()
        val poller = Thread {
            while (latch.count > 0) {
                runCatching {
                    transformer.getProgress(progressHolder)
                    val percent = progressHolder.progress.coerceIn(0, 100)
                    if (percent > 0) onProgress(percent / 100.0)
                }
                try {
                    Thread.sleep(150)
                } catch (_: InterruptedException) {
                    return@Thread
                }
            }
        }

        poller.start()
        transformer.start(composition, outFile.absolutePath)
        val finished = latch.await(5, TimeUnit.MINUTES)
        poller.join(1000)
        onProgress(if (failure == null) 1.0 else 0.0)

        if (!finished || failure != null) {
            val error = failure
            transformer.cancel()
            if (error != null) throw error
            throw IllegalStateException("Transform was cancelled or timed out")
        }
        return outFile
    }
}
