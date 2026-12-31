package com.example.workout_tracker

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import androidx.browser.customtabs.CustomTabsIntent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The other end of lib/services/sync/sign_in_page.dart. Shows the page of a cloud in the browser of the phone, so the
 * app never sees the password.
 *
 * https://developer.chrome.com/docs/android/custom-tabs
 */
class SignInBridge(messenger: BinaryMessenger, private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "zenith/signIn")
    private var asked: MethodChannel.Result? = null
    private var isAway = false

    init {
        channel.setMethodCallHandler(this)
        current = this
    }

    fun close() {
        channel.setMethodCallHandler(null)
        finish(null)
        if (current === this) current = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val page = call.argument<String>("page")
        if (call.method != "open" || page == null) return result.notImplemented()
        finish(null)
        try {
            CustomTabsIntent.Builder().build().launchUrl(activity, Uri.parse(page))
        } catch (_: ActivityNotFoundException) {
            // Named like PlaceProblem in Dart. There is no browser.
            return result.error("unsupported", null, null)
        }
        asked = result
        isAway = false
    }

    /** The app is behind the browser now. */
    fun paused() {
        isAway = asked != null
    }

    /** An answer comes before this, so here the person has closed the page. */
    fun resumed() {
        if (isAway) finish(null)
    }

    private fun finish(answer: String?) {
        asked?.success(answer)
        asked = null
        isAway = false
    }

    companion object {
        private var current: SignInBridge? = null

        /** Any app can send this. Whether it answers the question is looked at in Dart. */
        fun answered(address: Uri) {
            current?.finish(address.toString())
        }
    }
}

/**
 * Where the page of a cloud leads in the end. Hands the answer on and goes back to the app, which closes the browser
 * above it. Only there in a build with an id for OneDrive, see build.gradle.kts.
 */
class SignInActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        intent.data?.let(SignInBridge::answered)
        val back = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        startActivity(Intent(this, MainActivity::class.java).addFlags(back))
        finish()
    }
}
