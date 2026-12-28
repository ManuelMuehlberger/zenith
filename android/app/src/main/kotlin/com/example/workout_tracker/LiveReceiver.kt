package com.example.workout_tracker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper

/**
 * Brings the live card back at once when it was swiped away, which Android
 * allows even for an ongoing one, and after the phone was restarted or the app
 * updated. Hears as well that a rest ends, and that a workout may be left open.
 */
class LiveReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == REST_ENDS) RestEnd.onAlarm(context, System.currentTimeMillis())
        if (intent.action == STILL_ON) StillOn.onAlarm(context, System.currentTimeMillis())
        LiveService.update(context)
        // Without the service, the process may end with this broadcast.
        if (intent.action == REST_ENDS && RestSound.isPlaying) {
            val pending = goAsync()
            Handler(Looper.getMainLooper()).postDelayed(pending::finish, RestSound.MILLIS)
        }
    }

    companion object {
        const val DISMISSED = "com.example.workout_tracker.LIVE_CARD_DISMISSED"
        const val REST_ENDS = "com.example.workout_tracker.REST_ENDS"
        const val STILL_ON = "com.example.workout_tracker.STILL_ON"
    }
}
