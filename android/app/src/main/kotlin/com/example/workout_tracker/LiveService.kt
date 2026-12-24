package com.example.workout_tracker

import android.app.KeyguardManager
import android.app.NotificationManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.util.Log

private const val TAG = "LiveService"
private const val NOTIFICATION = 1

/** A rest that ended longer ago, while the phone was off, is not announced. */
private const val LATE_MILLIS = 60_000L

/** Longer than any rest that can be set, for when something goes wrong. */
private const val WAKE_MILLIS = 60 * 60_000L

/**
 * Shows the live card as long as a workout runs, also while the app is closed.
 * It draws the time again each second, announces the end of a rest on time, and
 * takes the taps on the buttons.
 */
class LiveService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val card by lazy { LiveCard(this) }
    private val notifications by lazy { getSystemService(NotificationManager::class.java) }
    private val keyguard by lazy { getSystemService(KeyguardManager::class.java) }
    private val power by lazy { getSystemService(PowerManager::class.java) }
    private val wake by lazy {
        power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "zenith:rest").apply { setReferenceCounted(false) }
    }

    /**
     * While the screen is off the next look is at the lock screen. The keyguard
     * alone still says "locked" for a moment after the phone was unlocked.
     */
    private var isLocked = false

    /** The screen went off or on, or the phone was unlocked. */
    private val screen = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            isLocked = when (intent.action) {
                Intent.ACTION_SCREEN_OFF -> true
                Intent.ACTION_USER_PRESENT -> false
                else -> keyguard.isKeyguardLocked
            }
            refresh()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        running = this
        card.createChannel()
        isLocked = !power.isInteractive || keyguard.isKeyguardLocked
        val changes = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_USER_PRESENT)
        }
        // "Exported", because the system's own user interface sends USER_PRESENT.
        // Only the system may send these three.
        registerReceiver(screen, changes, RECEIVER_EXPORTED)
    }

    override fun onDestroy() {
        running = null
        handler.removeCallbacksAndMessages(null)
        unregisterReceiver(screen)
        wake.release()
        super.onDestroy()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        intent?.action?.let { tap(it, intent.data?.schemeSpecificPart.orEmpty()) }
        val state = LiveStore.get(this)
        // Restarted by the system, which must not bring the card back.
        if (intent == null && state?.isDismissed == true) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (!enterForeground(state)) return START_NOT_STICKY
        refresh()
        return if (state == null) START_NOT_STICKY else START_STICKY
    }

    /** A tap that cannot be kept changes nothing, so the card shows the truth. */
    private fun tap(button: String, set: String) {
        val next = LiveStore.get(this)?.tap(button, set, now()) ?: return
        if (LiveStore.change(this, next)) LiveBridge.tapped()
    }

    /**
     * Also without a workout, because every start asks for it. False if the system
     * refuses, which it may after a restart in the background.
     */
    private fun enterForeground(state: LiveState?): Boolean = try {
        startForeground(
            NOTIFICATION,
            state?.let(::draw) ?: card.none(),
            ServiceInfo.FOREGROUND_SERVICE_TYPE_HEALTH,
        )
        true
    } catch (error: IllegalStateException) {
        Log.w(TAG, "Only the card is left, nobody draws its time", error)
        if (state != null) {
            notifications.notify(NOTIFICATION, card.of(state, now(), isLocked, isDrawn = false))
        }
        stopSelf()
        false
    }

    private fun draw(state: LiveState) = card.of(state, now(), isLocked, isDrawn = power.isInteractive)

    /** Shows what is stored, and looks again when the time on it changes. */
    fun refresh() {
        handler.removeCallbacksAndMessages(null)
        val state = LiveStore.get(this) ?: return stop()
        val now = now()
        val rest = state.rest
        val isResting = state.mode(now) == "rest"
        if (rest != null && !isResting) announce(state, rest, now)
        if (isResting) wake.acquire(WAKE_MILLIS) else wake.release()

        val isShown = !state.isDismissed && notifications.areNotificationsEnabled()
        if (isShown) notifications.notify(NOTIFICATION, draw(state))
        val left = if (isResting) rest!!.end - now else null
        val isTicking = isShown && power.isInteractive
        val next = if (isTicking) untilNextSecond(state, now) ?: left else left
        if (next != null) handler.postDelayed(::refresh, next)
    }

    private fun untilNextSecond(state: LiveState, now: Long): Long? = when (state.mode(now)) {
        // The last second leads to 0:00, which is where the rest ends.
        "rest" -> (state.rest!!.end - now - 1) % 1000 + 1
        "run" -> 1000 - state.clock!!.at(now) % 1000
        else -> null
    }

    /** Vibrates once for each rest. The app itself does not on Android. */
    private fun announce(state: LiveState, rest: Rest, now: Long) {
        if (rest.end <= state.announced) return
        LiveStore.change(this, state.announced(rest.end))
        if (now - rest.end > LATE_MILLIS || !state.vibrates) return
        getSystemService(Vibrator::class.java).vibrate(
            VibrationEffect.createWaveform(longArrayOf(0, 250, 150, 250), -1),
            VibrationAttributes.createForUsage(VibrationAttributes.USAGE_NOTIFICATION),
        )
    }

    private fun now() = System.currentTimeMillis()

    private fun stop() {
        handler.removeCallbacksAndMessages(null)
        stopForeground(STOP_FOREGROUND_REMOVE)
        notifications.cancel(NOTIFICATION)
        stopSelf()
    }

    companion object {
        private var running: LiveService? = null

        /** Shows what is stored now, or nothing if there is no workout. */
        fun update(context: Context) {
            val service = running
            val state = LiveStore.get(context)
            when {
                service != null -> service.refresh()
                state == null || state.isDismissed -> Unit
                else -> start(context)
            }
        }

        private fun start(context: Context) {
            try {
                context.startForegroundService(Intent(context, LiveService::class.java))
            } catch (error: IllegalStateException) {
                Log.w(TAG, "The live card comes back when the app is opened", error)
            }
        }
    }
}
