package com.example.workout_tracker

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator

/** A rest that ended longer ago, while the phone was off, is not announced. */
private const val LATE_MILLIS = 60_000L

/**
 * Announces the end of a rest, once. [LiveService] does it on time. The system
 * may end that and not let it come back, so an alarm looks as well.
 */
object RestEnd {
    /** The end that the alarm is set for, 0 without one. */
    private var alarmFor = 0L

    /** Sets the alarm for the rest of [state], or takes it back. */
    fun follow(context: Context, state: LiveState?, now: Long) {
        val end = state?.rest?.end?.takeIf { state.mode(now) == "rest" } ?: 0
        if (end == alarmFor) return
        alarmFor = end
        val alarms = context.getSystemService(AlarmManager::class.java)
        if (end == 0L) return alarms.cancel(alarm(context))
        alarms.setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME_WAKEUP,
            SystemClock.elapsedRealtime() + untilAlarm(end - now),
            alarm(context),
        )
    }

    /** The alarm went off, maybe too early: then [follow] sets the next one. */
    fun onAlarm(context: Context, now: Long) {
        alarmFor = 0
        LiveStore.get(context)?.let { announce(context, it, now) }
    }

    /** Vibrates and sounds once for each rest. The app itself does neither on Android. */
    fun announce(context: Context, state: LiveState, now: Long) {
        val end = state.unannounced(now) ?: return
        LiveStore.change(context, state.announced(end))
        if (now - end > LATE_MILLIS) return
        if (state.sounds) RestSound.play(context)
        if (state.vibrates) vibrate(context)
    }

    private fun vibrate(context: Context) {
        context.getSystemService(Vibrator::class.java).vibrate(
            VibrationEffect.createWaveform(longArrayOf(0, 250, 150, 250), -1),
            VibrationAttributes.createForUsage(VibrationAttributes.USAGE_NOTIFICATION),
        )
    }

    private fun alarm(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, LiveReceiver::class.java).setAction(LiveReceiver.REST_ENDS),
        PendingIntent.FLAG_IMMUTABLE,
    )
}

/**
 * When to look at a rest that ends in [left]. An exact alarm would need a
 * permission. Any other one comes up to 75 % later than asked, except in the
 * last ten seconds. So this asks for a time that ends up at the end at worst.
 */
fun untilAlarm(left: Long) = if (left < 10_000) left else left * 4 / 7
