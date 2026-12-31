package com.example.workout_tracker

import android.app.UiModeManager
import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The other end of lib/services/start_screen_service.dart. The system draws the
 * start before any code of the app runs, so it has to know the look before.
 */
class StartScreen(messenger: BinaryMessenger, context: Context) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "zenith/start_screen")
    private val modes = context.getSystemService(UiModeManager::class.java)

    init {
        channel.setMethodCallHandler(this)
    }

    fun close() = channel.setMethodCallHandler(null)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "show") return result.notImplemented()
        modes.setApplicationNightMode(nightModeOf(call.arguments as? String))
        result.success(null)
    }
}

/** For the name of an Appearance. AUTO follows the phone, not the time of day. */
fun nightModeOf(appearance: String?): Int = when (appearance) {
    "light" -> UiModeManager.MODE_NIGHT_NO
    "dark" -> UiModeManager.MODE_NIGHT_YES
    else -> UiModeManager.MODE_NIGHT_AUTO
}
