package com.example.workout_tracker

import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer

/**
 * The sound for the end of a rest. Silent when the phone is: on silent, on
 * vibrate and with Do Not Disturb. Music gets quieter for that moment.
 */
object RestSound {
    /** A little longer than the file. */
    const val MILLIS = 1_500L

    private var player: MediaPlayer? = null

    val isPlaying get() = player != null

    fun play(context: Context) {
        val audio = context.getSystemService(AudioManager::class.java)
        val filter = context.getSystemService(NotificationManager::class.java).currentInterruptionFilter
        if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL) return
        if (filter != NotificationManager.INTERRUPTION_FILTER_ALL) return

        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val next = MediaPlayer.create(context, R.raw.rest_end, attributes, audio.generateAudioSessionId())
            ?: return
        val focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(attributes)
            .build()
        val end = {
            next.release()
            audio.abandonAudioFocusRequest(focus)
            if (player == next) player = null
        }
        next.setOnCompletionListener { end() }
        next.setOnErrorListener { _, _, _ ->
            end()
            true
        }
        player = next
        audio.requestAudioFocus(focus)
        next.start()
    }
}
