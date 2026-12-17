package com.zerorecap.zero_recap

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import java.io.File
import java.nio.ByteBuffer
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * On-device MP4 renderer.
 *
 * Draws every scene frame with Android Canvas (so Khmer/Myanmar fallback fonts work
 * through the system font engine) and encodes H.264 with MediaCodec + MediaMuxer.
 */
object Mp4Renderer {

    fun renderScenes(context: Context, args: Map<*, *>, onProgress: (Double) -> Unit): File {
        val width = even(((args["width"] as? Number)?.toInt() ?: 1280).coerceAtLeast(160))
        val height = even(((args["height"] as? Number)?.toInt() ?: 720).coerceAtLeast(160))
        val fps = ((args["fps"] as? Number)?.toInt() ?: 30).coerceIn(12, 60)
        val sceneMaps = ((args["scenes"] as? List<*>) ?: emptyList<Any>()).mapNotNull { it as? Map<*, *> }
        if (sceneMaps.isEmpty()) throw IllegalArgumentException("No scenes to render")
        val cues = ((args["cues"] as? List<*>) ?: emptyList<Any>()).filterNotNull()
        val style = (args["style"] as? Map<*, *>) ?: emptyMap<String, Any>()

        val durations = sceneMaps.map {
            ((it["duration"] as? Number)?.toDouble() ?: 1.0).coerceIn(0.5, 60.0)
        }
        val totalDuration = durations.sum()
        val totalFrames = max(1, (totalDuration * fps).toInt())

        val outDir = File(context.filesDir, "renders").apply { mkdirs() }
        val outFile = File(outDir, "zero-recap-${System.currentTimeMillis()}.mp4")

        val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        val colorFormat = pickColorFormat(
            codec.codecInfo.getCapabilitiesForType(MediaFormat.MIMETYPE_VIDEO_AVC).colorFormats
        )
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height)
        format.setInteger(MediaFormat.KEY_COLOR_FORMAT, colorFormat)
        format.setInteger(
            MediaFormat.KEY_BIT_RATE,
            (width * height * 3).coerceIn(2_000_000, 14_000_000)
        )
        format.setInteger(MediaFormat.KEY_FRAME_RATE, fps)
        format.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        codec.start()

        val muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var trackIndex = -1
        var muxerStarted = false
        val bufferInfo = MediaCodec.BufferInfo()
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val pixels = IntArray(width * height)
        val imageCache = HashMap<String, Bitmap?>()

        fun drain(waitForEos: Boolean) {
            while (true) {
                val status = codec.dequeueOutputBuffer(bufferInfo, if (waitForEos) 100_000 else 0)
                when {
                    status == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                        if (!waitForEos) return
                    }
                    status == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        trackIndex = muxer.addTrack(codec.outputFormat)
                        muxer.start()
                        muxerStarted = true
                    }
                    status >= 0 -> {
                        val encoded = codec.getOutputBuffer(status)
                        if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) {
                            bufferInfo.size = 0
                        }
                        if (encoded != null && bufferInfo.size != 0 && muxerStarted) {
                            encoded.position(bufferInfo.offset)
                            encoded.limit(bufferInfo.offset + bufferInfo.size)
                            muxer.writeSampleData(trackIndex, encoded, bufferInfo)
                        }
                        codec.releaseOutputBuffer(status, false)
                        if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) return
                    }
                    else -> return
                }
            }
        }

        try {
            for (frame in 0 until totalFrames) {
                val t = frame.toDouble() / fps
                var acc = 0.0
                var sceneIndex = 0
                for (i in durations.indices) {
                    if (t < acc + durations[i]) {
                        sceneIndex = i
                        break
                    }
                    acc += durations[i]
                    sceneIndex = i
                }
                val localT = (t - acc).coerceAtLeast(0.0)
                drawFrame(
                    canvas = canvas,
                    width = width,
                    height = height,
                    scene = sceneMaps[sceneIndex],
                    sceneDuration = durations[sceneIndex],
                    localT = localT,
                    cues = cues,
                    style = style,
                    globalT = t,
                    imageCache = imageCache
                )
                bitmap.getPixels(pixels, 0, width, 0, 0, width, height)

                val inputIndex = codec.dequeueInputBuffer(100_000)
                if (inputIndex >= 0) {
                    val buffer = codec.getInputBuffer(inputIndex)
                    if (buffer != null) {
                        val size = fillYuv(buffer, pixels, width, height, colorFormat)
                        val ptsUs = frame * 1_000_000L / fps
                        codec.queueInputBuffer(inputIndex, 0, size, ptsUs, 0)
                    }
                }
                drain(false)
                if (frame % 12 == 0) onProgress(frame.toDouble() / totalFrames)
            }

            val eosIndex = codec.dequeueInputBuffer(100_000)
            if (eosIndex >= 0) {
                codec.queueInputBuffer(
                    eosIndex,
                    0,
                    0,
                    totalFrames * 1_000_000L / fps,
                    MediaCodec.BUFFER_FLAG_END_OF_STREAM
                )
            }
            drain(true)
            onProgress(1.0)
        } finally {
            try {
                codec.stop()
            } catch (_: Exception) {
            }
            codec.release()
            try {
                if (muxerStarted) muxer.stop()
            } catch (_: Exception) {
            }
            muxer.release()
            bitmap.recycle()
        }
        return outFile
    }

    @Suppress("DEPRECATION")
    private fun drawHtmlFrame(
        canvas: Canvas,
        width: Int,
        height: Int,
        html: Map<*, *>,
        transition: String,
        localT: Double
    ) {
        val bg1 = numberColor(html["bg1"], 0xFF050608.toInt())
        val bg2 = numberColor(html["bg2"], bg1)
        val tagText = (html["tag"] as? String)?.trim().orEmpty()
        val titleText = (html["title"] as? String)?.trim().orEmpty()
        val bodyText = (html["body"] as? String)?.trim().orEmpty()
        val titleColor = numberColor(html["titleColor"], 0xFFF4ECDD.toInt())
        val bodyColor = numberColor(html["bodyColor"], 0xFFC9C2B4.toInt())
        val tagColor = numberColor(html["tagColor"], 0xFFFF7A57.toInt())
        val titleVw = (html["titleVw"] as? Number)?.toDouble() ?: 7.5
        val bodyVw = (html["bodyVw"] as? Number)?.toDouble() ?: 2.0
        val tagVw = (html["tagVw"] as? Number)?.toDouble() ?: 1.3
        val tagSpacing = (html["tagSpacingEm"] as? Number)?.toDouble() ?: 0.35
        val family = (html["family"] as? String) ?: "serif"
        val italic = html["italicTitle"] as? Boolean ?: false
        val align = if ((html["align"] as? String) == "left") {
            Layout.Alignment.ALIGN_NORMAL
        } else {
            Layout.Alignment.ALIGN_CENTER
        }

        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        if (bg1 == bg2) {
            paint.color = bg1
        } else {
            paint.shader = LinearGradient(
                0f, 0f, width.toFloat(), height.toFloat(),
                bg1, bg2, Shader.TileMode.CLAMP
            )
        }
        canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), paint)
        paint.shader = null

        val baseTf = when (family) {
            "mono" -> Typeface.MONOSPACE
            "sans" -> Typeface.SANS_SERIF
            else -> Typeface.SERIF
        }
        val titleTf = Typeface.create(baseTf, if (italic) Typeface.ITALIC else Typeface.NORMAL)

        val contentWidth = (width * 0.84f).toInt().coerceAtLeast(1)
        val left = (width - contentWidth) / 2f
        val tagSize = (width * tagVw / 100.0).toFloat().coerceAtLeast(height * 0.012f)
        val titleSize = (width * titleVw / 100.0).toFloat()
            .coerceIn(height * 0.04f, height * 0.30f)
        val bodySize = (width * bodyVw / 100.0).toFloat()
            .coerceIn(height * 0.018f, height * 0.10f)

        val tagPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            color = tagColor
            textSize = tagSize
            typeface = Typeface.MONOSPACE
            letterSpacing = tagSpacing.toFloat().coerceIn(0f, 1.5f)
        }
        val titlePaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            color = titleColor
            textSize = titleSize
            typeface = titleTf
        }
        val bodyPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            color = bodyColor
            textSize = bodySize
            typeface = baseTf
        }

        val layouts = ArrayList<StaticLayout>()
        if (tagText.isNotEmpty()) {
            layouts.add(
                StaticLayout(
                    tagText.uppercase(), tagPaint, contentWidth, align, 1.1f, 0f, false
                )
            )
        }
        if (titleText.isNotEmpty()) {
            layouts.add(
                StaticLayout(titleText, titlePaint, contentWidth, align, 1.08f, 0f, false)
            )
        }
        if (bodyText.isNotEmpty()) {
            layouts.add(
                StaticLayout(bodyText, bodyPaint, contentWidth, align, 1.25f, 0f, false)
            )
        }
        val gapTag = height * 0.025f
        val gapBody = height * 0.035f
        var totalH = 0f
        for (i in layouts.indices) {
            if (i > 0) totalH += if (i == layouts.size - 1) gapBody else gapTag
            totalH += layouts[i].height
        }

        val tt = (localT / 0.65).coerceIn(0.0, 1.0).toFloat()
        val eased = 1 - (1 - tt) * (1 - tt)

        canvas.save()
        when (transition) {
            "zoom" -> {
                val s = 1f + (1 - eased) * 0.08f
                canvas.scale(s, s, width / 2f, height / 2f)
            }
            "slide", "push" -> canvas.translate((1 - eased) * width * 0.35f, 0f)
            "rise" -> canvas.translate(0f, (1 - eased) * height * 0.2f)
        }
        var y = (height - totalH) / 2f
        for (i in layouts.indices) {
            if (i > 0) y += if (i == layouts.size - 1) gapBody else gapTag
            canvas.save()
            canvas.translate(left, y)
            layouts[i].draw(canvas)
            canvas.restore()
            y += layouts[i].height
        }
        canvas.restore()

        if (transition == "fade" && tt < 1f) {
            paint.color = Color.argb(((1 - tt) * 160).toInt(), 0, 0, 0)
            canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), paint)
        }
    }

    private fun even(value: Int): Int = if (value % 2 == 0) value else value + 1

    private fun pickColorFormat(formats: IntArray): Int {
        val semi = MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420SemiPlanar
        val planar = MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Planar
        if (formats.contains(semi)) return semi
        if (formats.contains(planar)) return planar
        return MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible
    }

    private fun fillYuv(
        buffer: ByteBuffer,
        pixels: IntArray,
        width: Int,
        height: Int,
        colorFormat: Int
    ): Int {
        val ySize = width * height
        val y = ByteArray(ySize)
        val u = ByteArray(ySize / 4)
        val v = ByteArray(ySize / 4)
        var yIndex = 0
        var uIndex = 0
        var vIndex = 0
        for (py in 0 until height) {
            val row = py * width
            for (px in 0 until width) {
                val c = pixels[row + px]
                val r = (c shr 16) and 0xFF
                val g = (c shr 8) and 0xFF
                val b = c and 0xFF
                val yv = ((66 * r + 129 * g + 25 * b + 128) shr 8) + 16
                y[yIndex++] = yv.coerceIn(0, 255).toByte()
                if (px % 2 == 0 && py % 2 == 0) {
                    val ub = ((-38 * r - 74 * g + 112 * b + 128) shr 8) + 128
                    val vb = ((112 * r - 94 * g - 18 * b + 128) shr 8) + 128
                    u[uIndex++] = ub.coerceIn(0, 255).toByte()
                    v[vIndex++] = vb.coerceIn(0, 255).toByte()
                }
            }
        }
        buffer.clear()
        buffer.put(y)
        if (colorFormat == MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Planar) {
            buffer.put(u)
            buffer.put(v)
        } else {
            val uv = ByteArray(u.size * 2)
            for (i in u.indices) {
                uv[i * 2] = u[i]
                uv[i * 2 + 1] = v[i]
            }
            buffer.put(uv)
        }
        return buffer.position()
    }

    private fun withAlpha(color: Int, alpha: Float): Int {
        val a = (alpha.coerceIn(0f, 1f) * 255f).roundToInt()
        return (a shl 24) or (color and 0x00FFFFFF)
    }

    private fun numberColor(value: Any?, fallback: Int): Int {
        return (value as? Number)?.toInt() ?: fallback
    }

    private fun activeCueText(cues: List<Any>, t: Double): String? {
        for (entry in cues) {
            val map = entry as? Map<*, *> ?: continue
            val start = (map["start"] as? Number)?.toDouble() ?: continue
            val end = (map["end"] as? Number)?.toDouble() ?: continue
            if (t >= start && t <= end) return map["text"] as? String
        }
        return null
    }

    @Suppress("DEPRECATION")
    private fun drawFrame(
        canvas: Canvas,
        width: Int,
        height: Int,
        scene: Map<*, *>,
        sceneDuration: Double,
        localT: Double,
        cues: List<Any>,
        style: Map<*, *>,
        globalT: Double,
        imageCache: MutableMap<String, Bitmap?>
    ) {
        val html = scene["html"] as? Map<*, *>
        if (html != null) {
            drawHtmlFrame(
                canvas,
                width,
                height,
                html,
                (scene["transition"] as? String) ?: "cut",
                localT
            )
            return
        }
        val bg1 = numberColor(scene["bg1"], 0xFF1A0C0A.toInt())
        val bg2 = numberColor(scene["bg2"], 0xFF3B1208.toInt())
        val accent = numberColor(scene["accent"], 0xFFFF5C35.toInt())
        val textColor = numberColor(scene["text"], 0xFFF4ECDD.toInt())
        val bgTint = numberColor(style["background"], 0xFF050608.toInt())
        val overlay = (style["overlay"] as? Number)?.toFloat() ?: 0.32f

        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        paint.shader = LinearGradient(
            0f, 0f, width.toFloat(), height.toFloat(),
            bg1, bg2, Shader.TileMode.CLAMP
        )
        canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), paint)
        paint.shader = null

        val minSide = min(width, height).toFloat()
        val cx = width * 0.72f
        val cy = height * 0.42f
        val ringRadius = minSide * 0.30f
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = max(1f, minSide * 0.005f)
        paint.color = withAlpha(accent, 0.30f)
        canvas.drawCircle(cx, cy, ringRadius, paint)
        paint.color = withAlpha(accent, 0.14f)
        canvas.drawCircle(cx, cy, ringRadius * 0.55f, paint)
        paint.style = Paint.Style.FILL
        paint.color = accent
        canvas.drawCircle(cx, cy, minSide * 0.035f, paint)

        // Uploaded scene still (image upload, or the frame extracted from an
        // imported movie clip) - center-cropped to fill the frame.
        val imagePath = (scene["image"] as? String)?.trim().orEmpty()
        if (imagePath.isNotEmpty()) {
            val still = if (imageCache.containsKey(imagePath)) {
                imageCache[imagePath]
            } else {
                val decoded = try {
                    BitmapFactory.decodeFile(imagePath)
                } catch (e: Exception) {
                    null
                }
                imageCache[imagePath] = decoded
                decoded
            }
            if (still != null && still.width > 0 && still.height > 0) {
                val imgAspect = still.width.toFloat() / still.height.toFloat()
                val dstAspect = width.toFloat() / height.toFloat()
                val src: Rect
                if (imgAspect > dstAspect) {
                    val w = (still.height * dstAspect).toInt().coerceAtLeast(1)
                    val x = (still.width - w) / 2
                    src = Rect(x, 0, x + w, still.height)
                } else {
                    val h = (still.width / dstAspect).toInt().coerceAtLeast(1)
                    val y = (still.height - h) / 2
                    src = Rect(0, y, still.width, y + h)
                }
                val imgPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
                imgPaint.alpha = 235
                canvas.drawBitmap(still, src, Rect(0, 0, width, height), imgPaint)
            }
        }

        paint.color = withAlpha(bgTint, overlay.coerceIn(0f, 0.85f))
        canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), paint)

        val transition = (scene["transition"] as? String) ?: "fade"
        val tt = (localT / 0.65).coerceIn(0.0, 1.0).toFloat()
        val eased = 1 - (1 - tt) * (1 - tt)

        canvas.save()
        when (transition) {
            "slide" -> canvas.translate((1 - eased) * width * 0.35f, 0f)
            "push" -> canvas.translate((1 - eased) * width * 0.5f, 0f)
            "rise" -> canvas.translate(0f, (1 - eased) * height * 0.25f)
            "zoom" -> {
                val s = 1f + (1 - eased) * 0.12f
                canvas.scale(s, s, width / 2f, height / 2f)
            }
            "wipe" -> canvas.clipRect(0f, 0f, width * eased, height.toFloat())
        }

        val title = (scene["title"] as? String) ?: ""
        if (title.isNotBlank()) {
            val titlePaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                color = textColor
                textSize = height * 0.075f
                setShadowLayer(height * 0.012f, 0f, height * 0.004f, Color.argb(140, 0, 0, 0))
            }
            val layout = StaticLayout(
                title,
                titlePaint,
                (width * 0.80f).toInt(),
                Layout.Alignment.ALIGN_CENTER,
                1.05f,
                0f,
                false
            )
            canvas.save()
            canvas.translate((width - layout.width) / 2f, height * 0.31f)
            layout.draw(canvas)
            canvas.restore()
        }

        val subText = activeCueText(cues, globalT) ?: (scene["caption"] as? String) ?: ""
        if (subText.isNotBlank()) {
            val subPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                color = textColor
                textSize = height * 0.044f
            }
            val layout = StaticLayout(
                subText,
                subPaint,
                (width * 0.56f).toInt(),
                Layout.Alignment.ALIGN_NORMAL,
                1.15f,
                0f,
                false
            )
            val pad = width * 0.022f
            val left = width * 0.06f
            val top = height * 0.66f - pad
            val rect = RectF(
                left,
                top,
                left + layout.width + pad * 2 + width * 0.012f,
                top + layout.height + pad * 2
            )
            paint.color = withAlpha(bgTint, (overlay + 0.3f).coerceIn(0f, 0.9f))
            canvas.drawRoundRect(rect, width * 0.012f, width * 0.012f, paint)
            paint.color = accent
            canvas.drawRect(left, top, left + width * 0.004f, rect.bottom, paint)
            canvas.save()
            canvas.translate(left + pad + width * 0.008f, top + pad)
            layout.draw(canvas)
            canvas.restore()
        }

        canvas.restore()

        if (transition == "flash" && tt < 1f) {
            paint.color = Color.argb(((1 - tt) * 150).toInt(), 255, 255, 255)
            canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), paint)
        } else if ((transition == "fade" || transition == "rise") && tt < 1f) {
            paint.color = Color.argb(((1 - tt) * 160).toInt(), 0, 0, 0)
            canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), paint)
        }

        // Progress bar + subtle scene badge.
        val barY = height * 0.92f
        val barLeft = width * 0.06f
        val barWidth = width * 0.88f
        paint.style = Paint.Style.STROKE
        paint.strokeCap = Paint.Cap.ROUND
        paint.strokeWidth = max(2f, height * 0.006f)
        paint.color = withAlpha(textColor, 0.18f)
        canvas.drawLine(barLeft, barY, barLeft + barWidth, barY, paint)
        val progress = if (sceneDuration <= 0.0) 0f else (localT / sceneDuration).coerceIn(0.0, 1.0).toFloat()
        paint.color = accent
        canvas.drawLine(barLeft, barY, barLeft + barWidth * progress, barY, paint)
        paint.style = Paint.Style.FILL
        paint.strokeCap = Paint.Cap.BUTT
    }
}
