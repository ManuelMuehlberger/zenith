package com.example.workout_tracker

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONException
import java.io.IOException

/** The other end of lib/services/live_activity_service.dart. */
class LiveBridge(
    messenger: BinaryMessenger,
    private val context: Context,
    private val askPermission: (MethodChannel.Result) -> Unit,
) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "zenith/live")

    /** Where the card opened the app, until the app asks for it. */
    private var target: String? = null
    private var hasAsked = false

    init {
        channel.setMethodCallHandler(this)
        current = this
    }

    fun close() {
        channel.setMethodCallHandler(null)
        if (current == this) current = null
    }

    fun opened(target: String) {
        if (hasAsked) channel.invokeMethod("opened", target) else this.target = target
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) = try {
        handle(call, result)
    } catch (error: IOException) {
        result.error("live", error.toString(), null)
    } catch (error: JSONException) {
        result.error("live", error.toString(), null)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "show" -> {
                LiveStore.show(context, call.arguments())
                LiveService.update(context)
                result.success(null)
            }
            "keepCover" -> {
                LiveStore.keepCover(context, call.argument("key")!!, call.argument("png")!!)
                result.success(null)
            }
            "taps" -> result.success(LiveStore.taps(context))
            "askPermission" -> askPermission(result)
            "openedWith" -> {
                hasAsked = true
                result.success(target)
                target = null
            }
            else -> result.notImplemented()
        }
    }

    companion object {
        private var current: LiveBridge? = null

        /** Tells the app, if it runs, that something waits in the taps. */
        fun tapped() {
            current?.channel?.invokeMethod("tapped", null)
        }
    }
}
