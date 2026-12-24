package com.example.workout_tracker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Hears that the live card was swiped away and that a rest ends, and brings the
 * card back after the phone was restarted or the app updated.
 */
class LiveReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            DISMISSED -> LiveStore.get(context)?.let { LiveStore.change(context, it.dismissed(true)) }
            REST_ENDS -> RestEnd.onAlarm(context, System.currentTimeMillis())
        }
        LiveService.update(context)
    }

    companion object {
        const val DISMISSED = "com.example.workout_tracker.LIVE_CARD_DISMISSED"
        const val REST_ENDS = "com.example.workout_tracker.REST_ENDS"
    }
}
