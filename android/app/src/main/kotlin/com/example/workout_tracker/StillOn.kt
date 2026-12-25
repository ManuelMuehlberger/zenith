package com.example.workout_tracker

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import java.time.ZoneId

private const val CHANNEL = "workout_reminders"
private const val NOTIFICATION = 2
private const val KEPT = "still_on"

/** The time of the notification that was shown, so that it comes once. */
private const val SHOWN = "shown"

/**
 * One notification when nothing happened in the workout for long, also while the
 * app is closed. An alarm brings it, which may be some minutes late: an exact
 * one would need a permission.
 */
object StillOn {
    /** The time followed last, 0 without a workout, null before the first look. */
    private var followed: Long? = null

    /** Moves the alarm to the time of [state], or takes all of it back. */
    fun follow(context: Context, state: LiveState?, now: Long) {
        val reminder = state?.reminder
        // Also when the phone was off at its time.
        if (reminder != null && reminder.at <= now) return show(context, reminder)
        val at = reminder?.at ?: 0
        if (at == followed) return
        followed = at
        context.getSystemService(NotificationManager::class.java).cancel(NOTIFICATION)
        val alarms = context.getSystemService(AlarmManager::class.java)
        if (at == 0L) return alarms.cancel(alarm(context))
        alarms.setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME_WAKEUP,
            SystemClock.elapsedRealtime() + untilAlarm(at - now),
            alarm(context),
        )
    }

    /** The alarm went off, maybe too early: then [follow] sets the next one. */
    fun onAlarm(context: Context, now: Long) {
        followed = null
        follow(context, LiveStore.get(context), now)
    }

    /** Without permission nothing happens. */
    private fun show(context: Context, reminder: Reminder) {
        val kept = context.getSharedPreferences(KEPT, Context.MODE_PRIVATE)
        if (kept.getLong(SHOWN, 0) == reminder.at) return
        val notifications = context.getSystemService(NotificationManager::class.java)
        if (!notifications.areNotificationsEnabled()) return
        notifications.createNotificationChannel(
            NotificationChannel(CHANNEL, "Workout reminders", NotificationManager.IMPORTANCE_DEFAULT),
        )
        val notification = Notification.Builder(context, CHANNEL)
            .setSmallIcon(LivePictures(context).dumbbell)
            .setColor(context.getColor(R.color.zenith_training))
            .setContentTitle(reminder.title)
            .setContentText(reminder.text(ZoneId.systemDefault()))
            .setCategory(Notification.CATEGORY_REMINDER)
            .setContentIntent(LiveCard(context).open("workout"))
            .setAutoCancel(true)
            .build()
        notifications.notify(NOTIFICATION, notification)
        kept.edit().putLong(SHOWN, reminder.at).apply()
    }

    private fun alarm(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, LiveReceiver::class.java).setAction(LiveReceiver.STILL_ON),
        PendingIntent.FLAG_IMMUTABLE,
    )
}
