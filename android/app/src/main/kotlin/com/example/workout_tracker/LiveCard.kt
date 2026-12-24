package com.example.workout_tracker

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import org.json.JSONObject

/** The channel is silent: the end of a rest vibrates by itself, see [LiveService]. */
private const val CHANNEL = "live_workout"

// Constants of Android 16 QPR1 and 17. Older versions ignore them.
private const val EXTRA_REQUEST_PROMOTED_ONGOING = "android.requestPromotedOngoing"
private const val EXTRA_PREFER_SMALL_ICON = "android.app.preferSmallIcon"

/** Units of the progress bar for one set. */
private const val SET_LENGTH = 10

/**
 * The running workout as a Live Update: a card on the lock screen and a chip in
 * the status bar. What it says comes from the app, see lib/domain/live_card.dart.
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
     * @param isLocked shows the cover as the icon, else a symbol: the chip in the
     *   status bar has only that.
     * @param isDrawn whether somebody draws the time again each second. Else the
     *   system counts it, and the picture leaves it out.
     */
    fun of(state: LiveState, now: Long, isLocked: Boolean, isDrawn: Boolean): Notification {
        val mode = state.mode(now)
        val face = state.face(now)
        val builder = Notification.Builder(context, CHANNEL)
            .setContentTitle(state.step.getString("title"))
            .setContentText(face.getString("text"))
            .setColor(context.getColor(R.color.zenith_training))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_WORKOUT)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
            .setContentIntent(open("workout"))
            .setDeleteIntent(dismissed())
        // Android decides with the first notification whether the icon may be
        // the cover, so this is always there.
        builder.extras.putBoolean(EXTRA_PREFER_SMALL_ICON, true)
        builder.extras.putBoolean(EXTRA_REQUEST_PROMOTED_ONGOING, true)
        builder.setSmallIcon(icon(state, mode, isLocked))

        val time = Time.of(state, mode, now)
        if (time != null && time.isCounting && !isDrawn) {
            builder.setShowWhen(true)
                .setWhen(time.zero)
                .setUsesChronometer(true)
                .setChronometerCountDown(mode == "rest")
        } else {
            builder.setShowWhen(false).setShortCriticalText(face.text("chip") ?: time?.chip)
            tile(face, mode, time)?.let(builder::setLargeIcon)
        }
        progress(state)?.let(builder::setStyle)
        val buttons = face.getJSONArray("buttons").objects()
        // One of them stands out: the orange one of an iPhone, else the white one.
        val first = buttons.find { it.getString("look") == "main" }
            ?: buttons.find { it.getString("look") == "light" }
        for (button in buttons) builder.addAction(action(state, button, isFirst = button == first))
        return builder.build()
    }

    private fun icon(state: LiveState, mode: String, isLocked: Boolean): Icon {
        val cover = if (isLocked) pictures.cover(state.cover) else null
        return cover ?: if (mode == "rest" || mode == "run") pictures.stopwatch else pictures.dumbbell
    }

    private fun tile(face: JSONObject, mode: String, time: Time?): Icon? {
        val look = when (mode) {
            "rest" -> LivePictures.Look.RESTING
            "over" -> LivePictures.Look.OVER
            else -> LivePictures.Look.LIFTING
        }
        val lines = face.getJSONArray("tile")
        val text = if (lines.length() > 0) lines.getString(0) else time?.text ?: return null
        return pictures.tile(look, text, if (lines.length() > 1) lines.getString(1) else null)
    }

    /** One piece for each exercise, as long as it has sets. */
    private fun progress(state: LiveState): Notification.ProgressStyle? {
        if (state.sets.isEmpty()) return null
        val color = context.getColor(R.color.zenith_training)
        return Notification.ProgressStyle()
            .setStyledByProgress(true)
            .setProgressSegments(
                state.sets.map { Notification.ProgressStyle.Segment(it * SET_LENGTH).setColor(color) },
            )
            .setProgress(state.step.getInt("done") * SET_LENGTH)
            .setProgressTrackerIcon(pictures.plate)
    }

    private fun action(state: LiveState, button: JSONObject, isFirst: Boolean): Notification.Action {
        val name = button.getString("do")
        val intent = when (name) {
            "finish" -> open("finish")
            "add" -> open("addExercise")
            else -> service(name, state.step.getString("set"))
        }
        val builder = Notification.Action.Builder(null as Icon?, button.getString("label"), intent)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.CINNAMON_BUN) {
            builder.setStyleHint(Notification.Action.STYLE_TEXT_ONLY)
            if (isFirst) builder.setEmphasisHint(Notification.Action.EMPHASIS_PRIMARY)
        }
        return builder.build()
    }

    /** For a service that has to show something before it can stop. */
    fun none(): Notification = Notification.Builder(context, CHANNEL).setSmallIcon(pictures.dumbbell).build()

    private fun dismissed(): PendingIntent = PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, LiveReceiver::class.java).setAction(LiveReceiver.DISMISSED),
        PendingIntent.FLAG_IMMUTABLE,
    )

    /** Opens the app at a LiveTarget. */
    private fun open(target: String): PendingIntent = PendingIntent.getActivity(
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

/** The time that a card shows. It is 0 at [zero]. */
private class Time(val zero: Long, val text: String, val chip: String, val isCounting: Boolean) {
    companion object {
        fun of(state: LiveState, mode: String, now: Long): Time? {
            if (mode == "rest") {
                val end = state.rest!!.end
                val text = clock((end - now + 999) / 1000)
                return Time(end, text, text, isCounting = true)
            }
            if (state.kind != "cardio") return null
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
