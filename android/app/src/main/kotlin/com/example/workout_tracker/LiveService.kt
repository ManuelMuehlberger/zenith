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
import android.util.Log

private const val TAG = "LiveService"
private const val NOTIFICATION = 1

/** The Live Update with the time. 2 is the one of [StillOn]. */
private const val TIME_NOTIFICATION = 3

/** Longer than any rest that can be set, for when something goes wrong. */
private const val WAKE_MILLIS = 60 * 60_000L

/**
 * Shows the live card as long as a workout runs, also while the app is closed.
 * It moves the area of a rest or a cardio time, announces the end of a rest on
 * time, and takes the taps on the buttons.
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

    /** What the status bar was given last, null if nothing is there. */
    private var timeShown: String? = null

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
        notifications.cancel(TIME_NOTIFICATION)
        wake.release()
        super.onDestroy()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        intent?.action?.let { tap(it, intent.data?.schemeSpecificPart.orEmpty()) }
        val state = LiveStore.get(this)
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
        Log.w(TAG, "The service may not come back", error)
        if (state != null) leave(this, state)
        stopSelf()
        false
    }

    private fun draw(state: LiveState) = card.of(state, now(), isLocked, isBacked = false)

    /**
     * The time in the status bar, only while the phone is unlocked: else the
     * system shrinks the card on the lock screen. Without the permission to be
     * promoted it would only be a second line.
     */
    private fun showTime(state: LiveState, now: Long) {
        if (isLocked || !notifications.canPostPromotedNotifications()) return hideTime()
        val (time, key) = card.time(state, now)
        // Also gone after a swipe.
        val isThere = notifications.activeNotifications.any { it.id == TIME_NOTIFICATION }
        if (isThere && key == timeShown) return
        notifications.notify(TIME_NOTIFICATION, time)
        timeShown = key
    }

    private fun hideTime() {
        notifications.cancel(TIME_NOTIFICATION)
        timeShown = null
    }

    /** Shows what is stored, and looks again when the time on it changes. */
    fun refresh() {
        handler.removeCallbacksAndMessages(null)
        val state = LiveStore.get(this) ?: return stop()
        val now = now()
        val isResting = state.mode(now) == "rest"
        RestEnd.announce(this, state, now)
        RestEnd.follow(this, state, now)
        StillOn.follow(this, state, now)
        if (isResting) wake.acquire(WAKE_MILLIS) else wake.release()

        val isShown = notifications.areNotificationsEnabled()
        if (isShown) {
            notifications.notify(NOTIFICATION, draw(state))
            showTime(state, now)
        }
        val left = if (isResting) state.rest!!.end - now else null
        // Only the area moves, and only while it can be seen.
        val isTicking = isShown && power.isInteractive && state.face(now).hasBar
        val next = if (isTicking) untilNextSecond(state, now) ?: left else left
        if (next != null) handler.postDelayed(::refresh, next)
    }

    private fun untilNextSecond(state: LiveState, now: Long): Long? = when (state.mode(now)) {
        // The last second leads to 0:00, which is where the rest ends.
        "rest" -> (state.rest!!.end - now - 1) % 1000 + 1
        "run" -> 1000 - state.clock!!.at(now) % 1000
        else -> null
    }

    private fun stop() {
        handler.removeCallbacksAndMessages(null)
        RestEnd.follow(this, null, now())
        StillOn.follow(this, null, now())
        stopForeground(STOP_FOREGROUND_REMOVE)
        notifications.cancel(NOTIFICATION)
        hideTime()
        stopSelf()
    }

    companion object {
        private var running: LiveService? = null

        /** Shows what is stored now, or nothing if there is no workout. */
        fun update(context: Context) {
            running?.let { return it.refresh() }
            val state = LiveStore.get(context)
            RestEnd.follow(context, state, now())
            StillOn.follow(context, state, now())
            if (state == null) {
                val notifications = context.getSystemService(NotificationManager::class.java)
                notifications.cancel(NOTIFICATION)
                notifications.cancel(TIME_NOTIFICATION)
            } else {
                start(context, state)
            }
        }

        private fun start(context: Context, state: LiveState) {
            try {
                context.startForegroundService(Intent(context, LiveService::class.java))
            } catch (error: IllegalStateException) {
                Log.w(TAG, "The service comes back when the app is opened", error)
                leave(context, state)
            }
        }

        /**
         * Only the card, when the system does not let the service run. Nobody
         * moves its area, and there is no time in the status bar. A tap on a
         * button brings the service back.
         */
        private fun leave(context: Context, state: LiveState) {
            val card = LiveCard(context)
            card.createChannel()
            val isLocked = context.getSystemService(KeyguardManager::class.java).isKeyguardLocked
            val notifications = context.getSystemService(NotificationManager::class.java)
            notifications.cancel(TIME_NOTIFICATION)
            notifications.notify(NOTIFICATION, card.of(state, now(), isLocked, isBacked = true))
        }

        private fun now() = System.currentTimeMillis()
    }
}
