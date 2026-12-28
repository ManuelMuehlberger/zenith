package com.example.workout_tracker

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.SystemClock
import android.text.format.DateUtils
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews

/** The channel is silent: the end of a rest vibrates by itself, see [RestEnd]. */
private const val CHANNEL = "live_workout"

// Constants of Android 16 QPR1 and 17. Older versions ignore them.
private const val EXTRA_REQUEST_PROMOTED_ONGOING = "android.requestPromotedOngoing"
private const val EXTRA_PREFER_SMALL_ICON = "android.app.preferSmallIcon"

/**
 * The running workout as two notifications: the card with its own layout on the
 * lock screen, and a small Live Update for the time in the status bar. One with
 * a layout of its own cannot be a Live Update. What they say comes from the app,
 * see lib/domain/live_card.dart.
 */
class LiveCard(private val context: Context) {
    private val pictures = LivePictures(context)

    fun createChannel() {
        val channel = NotificationChannel(CHANNEL, "Workout", NotificationManager.IMPORTANCE_DEFAULT).apply {
            description = "Shows the running workout on the lock screen"
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    /**
     * The card. Android puts it first in the list and paints it dark only for a
     * foreground service.
     *
     * @param isLocked shows the cover as the icon, else a symbol.
     * @param isBacked paints the dark ground itself, for a card without the
     *   service.
     */
    fun of(state: LiveState, now: Long, isLocked: Boolean, isBacked: Boolean): Notification {
        val mode = state.mode(now)
        val face = state.face(now)
        val cover = if (isLocked) pictures.cover(state.cover) else null
        val builder = builder(state, mode, face, cover ?: symbol(mode))
            .setContentText(face.text)
            .setColor(context.getColor(R.color.zenith_ink))
            .setColorized(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setShowWhen(false)
            .setStyle(Notification.DecoratedCustomViewStyle())
            .setCustomContentView(closed(state, mode, face, now, isBacked))
            // The cover is there once: as the icon or in the card.
            .setCustomBigContentView(open(state, mode, face, now, isBacked, hasCover = cover == null))
        // Android decides with the first notification whether the icon may be
        // the cover, so this is always there.
        builder.extras.putBoolean(EXTRA_PREFER_SMALL_ICON, true)
        return builder.build()
    }

    /**
     * The Live Update with the time in the status bar, for the unlocked phone
     * only. The second value changes when it has to be posted again: the system
     * counts its time by itself.
     */
    fun time(state: LiveState, now: Long): Pair<Notification, String> {
        val mode = state.mode(now)
        val face = state.face(now)
        val time = Time.of(state, mode, now)
        val builder = builder(state, mode, face, symbol(mode))
            .setColor(context.getColor(R.color.zenith_training))
            .setVisibility(Notification.VISIBILITY_SECRET)
        builder.extras.putBoolean(EXTRA_REQUEST_PROMOTED_ONGOING, true)
        val chip = face.chip ?: time?.chip
        if (time != null && time.isCounting) {
            builder.setShowWhen(true)
                .setWhen(time.zero)
                .setUsesChronometer(true)
                .setChronometerCountDown(mode == "rest")
        } else {
            builder.setShowWhen(false).setShortCriticalText(chip)
        }
        val shown = if (time?.isCounting == true) time.zero.toString() else chip
        return builder.build() to "${state.step.title}|$mode|$shown"
    }

    private fun builder(state: LiveState, mode: String, face: LiveFace, icon: Icon) =
        Notification.Builder(context, CHANNEL)
            .setSmallIcon(icon)
            .setContentTitle(state.step.title)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_WORKOUT)
            .setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
            .setContentIntent(open("workout"))
            .setDeleteIntent(swiped())

    private fun symbol(mode: String) =
        if (mode == "rest" || mode == "run") pictures.stopwatch else pictures.dumbbell

    /** Left the time or the set, right the one button that counts most. */
    private fun closed(
        state: LiveState,
        mode: String,
        face: LiveFace,
        now: Long,
        isBacked: Boolean,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.live_card_closed)
        if (isBacked) back(views, sides = 10)
        val scale = textScale(1.15f)
        val time = time(views, state, mode, now, size = 22 * scale)
        // Without a time the words are large, and the name or the set is below.
        val below = when {
            time || face.big != null -> face.text
            else -> state.step.title
        }
        if (!time) text(views, R.id.live_big, face.big ?: face.text, size = 22 * scale)
        text(views, R.id.live_line, below, size = 13 * scale)
        val main = face.buttons.find { it.look == "main" }
            ?: face.buttons.find { it.action == "skip" || it.action == "pause" }
            ?: face.buttons.firstOrNull()
        button(views, R.id.live_first, state, main, if (mode == "over") "main" else "light", 15 * scale)
        return views
    }

    /** The cover and the name, the time or the set in large, and the buttons. */
    private fun open(
        state: LiveState,
        mode: String,
        face: LiveFace,
        now: Long,
        isBacked: Boolean,
        hasCover: Boolean,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.live_card_open)
        if (isBacked) back(views, sides = 0)
        val scale = textScale(1.3f)
        val art = if (hasCover) pictures.art(state.cover) else null
        art?.let { views.setImageViewIcon(R.id.live_cover, it) }
        views.setViewVisibility(R.id.live_cover, if (art == null) View.GONE else View.VISIBLE)
        text(views, R.id.live_name, state.step.title, size = 18 * scale)
        // While the clock runs, the goal stands beside it.
        val line = when (mode) {
            "run" -> null
            "pause" -> face.lead
            else -> face.text
        }
        text(views, R.id.live_line, line, size = 14 * scale)

        val time = time(views, state, mode, now, size = 42 * scale)
        val big = if (time) null else face.big
        if (!time) text(views, R.id.live_big, big, size = 42 * scale)
        text(views, R.id.live_beside, face.beside, size = 16 * scale)
        views.setViewVisibility(R.id.live_time_row, if (time || big != null) View.VISIBLE else View.GONE)

        val share = if (face.hasBar) share(state, mode, now) else null
        if (share != null) {
            views.setProgressBar(R.id.live_area, 1000, share, false)
            views.setViewVisibility(R.id.live_area, View.VISIBLE)
        }
        for ((index, id) in listOf(R.id.live_first, R.id.live_second).withIndex()) {
            val button = face.buttons.getOrNull(index)
            button(views, id, state, button, button?.look, 16 * scale)
        }
        return views
    }

    /** Of 1000: what is left of a rest, or the cardio time of its goal. */
    private fun share(state: LiveState, mode: String, now: Long): Int? {
        val rest = state.rest
        val (part, whole) = when {
            mode == "rest" && rest != null -> rest.end - now to rest.end - rest.start
            mode == "run" || mode == "pause" -> (state.clock?.at(now) ?: 0) to state.step.seconds * 1000
            else -> return null
        }
        return if (whole <= 0) null else (part * 1000 / whole).coerceIn(0, 1000).toInt()
    }

    /**
     * The time of a rest or of the cardio clock. The system counts it, also with
     * the screen off. False in the other states.
     */
    private fun time(views: RemoteViews, state: LiveState, mode: String, now: Long, size: Float): Boolean {
        if (mode != "rest" && mode != "run" && mode != "pause") return false
        val time = Time.of(state, mode, now) ?: return false
        if (mode == "pause") {
            // A stopped Chronometer would move on when the system draws it again.
            text(views, R.id.live_big, DateUtils.formatElapsedTime((state.clock?.at(now) ?: 0) / 1000), size)
            return true
        }
        views.setViewVisibility(R.id.live_big, View.GONE)
        views.setChronometerCountDown(R.id.live_time, mode == "rest")
        views.setChronometer(R.id.live_time, SystemClock.elapsedRealtime() + time.zero - now, null, true)
        views.setTextViewTextSize(R.id.live_time, TypedValue.COMPLEX_UNIT_DIP, size)
        views.setViewVisibility(R.id.live_time, View.VISIBLE)
        return true
    }

    private fun text(views: RemoteViews, id: Int, text: String?, size: Float) {
        views.setViewVisibility(id, if (text.isNullOrEmpty()) View.GONE else View.VISIBLE)
        views.setTextViewText(id, text.orEmpty())
        views.setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_DIP, size)
    }

    private fun button(
        views: RemoteViews,
        id: Int,
        state: LiveState,
        button: LiveButton?,
        look: String?,
        size: Float,
    ) {
        text(views, id, button?.label, size)
        if (button == null) return
        val (ground, color) = when (look) {
            "main" -> R.drawable.live_button_orange to R.color.zenith_ink
            "quiet" -> R.drawable.live_button_quiet to R.color.zenith_on_ink
            else -> R.drawable.live_button_white to R.color.zenith_ink
        }
        views.setInt(id, "setBackgroundResource", ground)
        views.setTextColor(id, context.getColor(color))
        val intent = when (button.action) {
            "finish" -> open("finish")
            "add" -> open("addExercise")
            else -> service(button.action, state.step.set)
        }
        views.setOnClickPendingIntent(id, intent)
    }

    private fun back(views: RemoteViews, sides: Int) {
        views.setInt(R.id.live_root, "setBackgroundResource", R.drawable.live_ink)
        val pixels = (sides * context.resources.displayMetrics.density).toInt()
        views.setViewPadding(R.id.live_root, pixels, 0, pixels, 0)
    }

    /**
     * The text of the phone, but not larger than [most]: the system gives the
     * card a fixed height, and larger text would cut off the buttons.
     */
    private fun textScale(most: Float) = minOf(context.resources.configuration.fontScale, most)

    /** For a service that has to show something before it can stop. */
    fun none(): Notification = Notification.Builder(context, CHANNEL).setSmallIcon(pictures.dumbbell).build()

    /** Posts the card again, see [LiveReceiver]. */
    private fun swiped(): PendingIntent = PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, LiveReceiver::class.java).setAction(LiveReceiver.DISMISSED),
        PendingIntent.FLAG_IMMUTABLE,
    )

    /** Opens the app at a LiveTarget. */
    fun open(target: String): PendingIntent = PendingIntent.getActivity(
        context,
        0,
        Intent(context, MainActivity::class.java)
            .setAction(MainActivity.OPEN_LIVE_TARGET)
            .setData(Uri.fromParts("live", target, null))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_IMMUTABLE,
    )

    /**
     * The set is in the data and not in an extra, so that each button keeps its
     * own: a card that is still on screen must not log the next set.
     */
    private fun service(action: String, set: String): PendingIntent = PendingIntent.getForegroundService(
        context,
        0,
        Intent(context, LiveService::class.java).setAction(action).setData(Uri.fromParts("live", set, null)),
        PendingIntent.FLAG_IMMUTABLE,
    )
}

/** The time of a rest or a cardio clock. It is 0 at [zero]. */
private class Time(val zero: Long, val text: String, val chip: String, val isCounting: Boolean) {
    companion object {
        fun of(state: LiveState, mode: String, now: Long): Time? {
            if (mode == "rest") {
                val end = state.rest!!.end
                val text = clock((end - now + 999) / 1000)
                return Time(end, text, text, isCounting = true)
            }
            if (state.step.kind != "cardio") return null
            val elapsed = state.clock?.at(now) ?: 0
            val text = clock(elapsed / 1000)
            // Under seven characters a chip is always shown whole.
            val chip = if (elapsed < 3_600_000) text else "${elapsed / 60_000} min"
            return Time(now - elapsed, text, chip, isCounting = mode == "run")
        }

        /** Like clockText in lib/domain/wording.dart. */
        private fun clock(seconds: Long): String {
            val rest = "%02d".format(null, seconds % 60)
            if (seconds < 3600) return "${seconds / 60}:$rest"
            return "${seconds / 3600}:${"%02d".format(null, seconds / 60 % 60)}:$rest"
        }
    }
}
