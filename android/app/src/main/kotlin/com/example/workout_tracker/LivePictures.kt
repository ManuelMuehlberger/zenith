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
import android.graphics.Typeface
import android.graphics.drawable.Icon

private const val ORANGE = 0xFFFF5330.toInt()
private const val DARK_ORANGE = 0xFFB92F0E.toInt()
private const val INK = 0xFF141515.toInt()
private const val WHITE = 0xFFFFFFFF.toInt()

/** The pictures of the live card. Android draws no large text itself. */
class LivePictures(private val context: Context) {
    enum class Look(val ground: Int, val text: Int) {
        LIFTING(INK, WHITE),
        RESTING(INK, ORANGE),
        OVER(ORANGE, INK),
    }

    private val density = context.resources.displayMetrics.density
    private val bold by lazy { font(weight = 850, width = 112) }
    private val plain by lazy { font(weight = 650, width = 100) }

    /** Marks the place in the workout on the progress bar. */
    val plate: Icon by lazy {
        val side = (20 * density * 2).toInt()
        val middle = side / 2f
        draw(side, side) { canvas, paint ->
            for ((color, share) in listOf(DARK_ORANGE to 1f, ORANGE to .86f, DARK_ORANGE to .4f, WHITE to .28f)) {
                paint.color = color
                canvas.drawCircle(middle, middle, middle * share, paint)
            }
        }.let(Icon::createWithBitmap)
    }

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

    /** Large text with an optional second line on a tile, as wide as the place for it. */
    fun tile(look: Look, text: String, below: String?): Icon {
        val width = (85.33f * density * 1.5f).toInt()
        val height = (48 * density * 1.5f).toInt()
        return draw(width, height) { canvas, paint ->
            val corner = 12 * density * 1.5f
            paint.color = look.ground
            canvas.drawRoundRect(0f, 0f, width.toFloat(), height.toFloat(), corner, corner, paint)
            paint.color = look.text
            paint.textAlign = Paint.Align.CENTER
            paint.fontFeatureSettings = "tnum"
            paint.typeface = bold
            paint.fit(text, height * if (below == null) .56f else .42f, width * .84f)
            if (below == null) {
                canvas.drawText(text, width / 2f, height / 2f - (paint.ascent() + paint.descent()) / 2 * .96f, paint)
            } else {
                canvas.drawText(text, width / 2f, height * .5f, paint)
                paint.typeface = plain
                paint.fit(below, height * .27f, width * .84f)
                canvas.drawText(below, width / 2f, height * .82f, paint)
            }
        }.let(Icon::createWithBitmap)
    }

    private fun Paint.fit(text: String, size: Float, width: Float) {
        textSize = size
        val measured = measureText(text)
        if (measured > width) textSize = size * width / measured
    }

    private fun font(weight: Int, width: Int): Typeface = Typeface.Builder(context.assets, FONT)
        .setFontVariationSettings("'wght' $weight,'wdth' $width")
        .build() ?: Typeface.DEFAULT_BOLD

    /**
     * An adaptive icon shows only the middle two thirds, whose corners it cuts.
     * The edges of the picture go on outside.
     */
    private fun padded(picture: Bitmap): Bitmap = draw(ICON, ICON) { canvas, paint ->
        paint.shader = BitmapShader(picture, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
            setLocalMatrix(
                Matrix().apply {
                    setRectToRect(
                        RectF(0f, 0f, picture.width.toFloat(), picture.height.toFloat()),
                        RectF(ICON / 6f, ICON / 6f, ICON * 5 / 6f, ICON * 5 / 6f),
                        Matrix.ScaleToFit.FILL,
                    )
                },
            )
        }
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
        /**
         * The font of the app, "Archivo[wdth,wght].ttf" in pubspec.yaml. Flutter
         * itself cannot be asked: the card is also drawn while it does not run.
         */
        const val FONT = "flutter_assets/assets/fonts/Archivo%5Bwdth,wght%5D.ttf"

        /** The side of an adaptive icon, 108 dp of three pixels each. */
        const val ICON = 324
    }
}
