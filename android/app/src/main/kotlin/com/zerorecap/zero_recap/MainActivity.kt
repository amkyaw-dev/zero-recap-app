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
