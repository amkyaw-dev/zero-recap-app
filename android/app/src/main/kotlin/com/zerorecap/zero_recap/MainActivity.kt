package com.zerorecap.zero_recap

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "com.zerorecap/native"
    private val executor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "renderScenes" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    executor.execute {
                        try {
                            val out = Mp4Renderer.renderScenes(applicationContext, args) { progress ->
                                Handler(Looper.getMainLooper()).post {
                                    channel.invokeMethod("renderProgress", progress)
                                }
                            }
                            Handler(Looper.getMainLooper()).post { result.success(out.absolutePath) }
                        } catch (e: Exception) {
                            Handler(Looper.getMainLooper()).post {
                                result.error("render_failed", e.message ?: "render failed", null)
                            }
                        }
                    }
                }
                "transformClip" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    executor.execute {
                        try {
                            val out = Media3VideoRenderer.exportClip(applicationContext, args) { progress ->
                                Handler(Looper.getMainLooper()).post {
                                    channel.invokeMethod("renderProgress", progress)
                                }
                            }
                            Handler(Looper.getMainLooper()).post { result.success(out.absolutePath) }
                        } catch (e: Exception) {
                            Handler(Looper.getMainLooper()).post {
                                result.error("render_failed", e.message ?: "render failed", null)
                            }
                        }
                    }
                }
                "videoFrame" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    val path = args["path"] as? String
                    if (path.isNullOrEmpty()) {
                        result.error("bad_args", "path is required", null)
                    } else {
                        executor.execute {
                            try {
                                val mmr = android.media.MediaMetadataRetriever()
                                mmr.setDataSource(path)
                                val durationMs = mmr.extractMetadata(
                                    android.media.MediaMetadataRetriever.METADATA_KEY_DURATION
                                )?.toLongOrNull() ?: 0L
                                val frame = mmr.getFrameAtTime(
                                    0,
                                    android.media.MediaMetadataRetriever.OPTION_CLOSEST_SYNC
                                )
                                mmr.release()
                                if (frame == null) {
                                    Handler(Looper.getMainLooper()).post {
                                        result.error("no_frame", "Could not read video frame", null)
                                    }
                                } else {
                                    val out = java.io.File(
                                        applicationContext.cacheDir,
                                        "zero-recap-frame-${System.currentTimeMillis()}.jpg"
                                    )
                                    java.io.FileOutputStream(out).use { fos ->
                                        frame.compress(
                                            android.graphics.Bitmap.CompressFormat.JPEG,
                                            88,
                                            fos
                                        )
                                    }
                                    frame.recycle()
                                    Handler(Looper.getMainLooper()).post {
                                        result.success(
                                            mapOf(
                                                "path" to out.absolutePath,
                                                "durationMs" to durationMs
                                            )
                                        )
                                    }
                                }
                            } catch (e: Exception) {
                                Handler(Looper.getMainLooper()).post {
                                    result.error("frame_failed", e.message ?: "frame failed", null)
                                }
                            }
                        }
                    }
                }
                "muxAudio" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    val videoPath = args["videoPath"] as? String
                    val audioPath = args["audioPath"] as? String
                    if (videoPath == null || audioPath == null) {
                        result.error("bad_args", "videoPath and audioPath are required", null)
                    } else {
                        executor.execute {
                            try {
                                val out = AudioMuxer.mux(applicationContext, videoPath, audioPath) { progress ->
                                    Handler(Looper.getMainLooper()).post {
                                        channel.invokeMethod("renderProgress", progress)
                                    }
                                }
                                Handler(Looper.getMainLooper()).post { result.success(out) }
                            } catch (e: Exception) {
                                Handler(Looper.getMainLooper()).post {
                                    result.error("mux_failed", e.message ?: "mux failed", null)
                                }
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        executor.shutdownNow()
        super.onDestroy()
    }
}
