package com.example.workout_tracker

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.drawable.Icon

private const val WHITE = 0xFFFFFFFF.toInt()

/** The icons of the live card and its cover. */
class LivePictures(private val context: Context) {
    val stopwatch: Icon by lazy {
        symbol { canvas, paint ->
            canvas.drawRoundRect(70f, 0f, 122f, 20f, 8f, 8f, paint)
            paint.style = Paint.Style.STROKE
            paint.strokeWidth = 22f
            canvas.drawCircle(96f, 110f, 70f, paint)
            paint.strokeCap = Paint.Cap.ROUND
            canvas.drawLine(96f, 110f, 96f, 72f, paint)
        }
    }

    val dumbbell: Icon by lazy {
        symbol { canvas, paint ->
            for ((left, right, half) in listOf(Triple(20f, 56f, 54f), Triple(0f, 18f, 30f))) {
                val round = if (half > 50) 12f else 8f
                canvas.drawRoundRect(left, 96 - half, right, 96 + half, round, round, paint)
                canvas.drawRoundRect(192 - right, 96 - half, 192 - left, 96 + half, round, round, paint)
            }
            canvas.drawRect(50f, 84f, 142f, 108f, paint)
        }
    }

    private var coverKey: String? = null
    private var coverIcon: Icon? = null

    /** The cover as the icon of the notification, null if it is not there. */
    fun cover(key: String?): Icon? {
        if (key == null) return null
        if (key != coverKey) {
            val picture = BitmapFactory.decodeFile(LiveStore.cover(context, key).path) ?: return null
            coverIcon = Icon.createWithAdaptiveBitmap(seeThrough(padded(picture)))
            coverKey = key
        }
        return coverIcon
    }

    private var artKey: String? = null
    private var artIcon: Icon? = null

    /** The cover as a picture inside the card, null if it is not there. */
    fun art(key: String?): Icon? {
        if (key == null) return null
        if (key != artKey) {
            val picture = BitmapFactory.decodeFile(LiveStore.cover(context, key).path) ?: return null
            val density = context.resources.displayMetrics.density
            val side = (44 * density).toInt()
            artIcon = draw(side, side) { canvas, paint ->
                paint.shader = shader(picture, RectF(0f, 0f, side.toFloat(), side.toFloat()))
                canvas.drawRoundRect(0f, 0f, side.toFloat(), side.toFloat(), 12 * density, 12 * density, paint)
            }.let(Icon::createWithBitmap)
            artKey = key
        }
        return artIcon
    }

    /** [picture] stretched over [place], its edges going on outside. */
    private fun shader(picture: Bitmap, place: RectF) =
        BitmapShader(picture, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
            setLocalMatrix(
                Matrix().apply {
                    setRectToRect(
                        RectF(0f, 0f, picture.width.toFloat(), picture.height.toFloat()),
                        place,
                        Matrix.ScaleToFit.FILL,
                    )
                },
            )
        }

    /**
     * An adaptive icon shows only the middle two thirds, whose corners it cuts.
     * The edges of the picture go on outside.
     */
    private fun padded(picture: Bitmap): Bitmap = draw(ICON, ICON) { canvas, paint ->
        paint.shader = shader(picture, RectF(ICON / 6f, ICON / 6f, ICON * 5 / 6f, ICON * 5 / 6f))
        canvas.drawPaint(paint)
    }

    /**
     * The status bar shows an icon in one colour and only looks at how opaque it
     * is. So dark parts become transparent, and over black nothing changes.
     */
    private fun seeThrough(picture: Bitmap): Bitmap {
        val pixels = IntArray(ICON * ICON)
        picture.getPixels(pixels, 0, ICON, 0, 0, ICON, ICON)
        for (index in pixels.indices) {
            val red = pixels[index] shr 16 and 255
            val green = pixels[index] shr 8 and 255
            val blue = pixels[index] and 255
            val alpha = maxOf(red, green, blue)
            pixels[index] = if (alpha <= 24) {
                0
            } else {
                alpha shl 24 or (red * 255 / alpha shl 16) or (green * 255 / alpha shl 8) or blue * 255 / alpha
            }
        }
        return Bitmap.createBitmap(pixels, ICON, ICON, Bitmap.Config.ARGB_8888)
    }

    private fun symbol(content: (Canvas, Paint) -> Unit): Icon =
        draw(192, 192) { canvas, paint ->
            paint.color = WHITE
            content(canvas, paint)
        }.let(Icon::createWithBitmap)

    private fun draw(width: Int, height: Int, content: (Canvas, Paint) -> Unit): Bitmap {
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        content(Canvas(bitmap), Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))
        return bitmap
    }

    private companion object {
        /** The side of an adaptive icon, 108 dp of three pixels each. */
        const val ICON = 324
    }
}
