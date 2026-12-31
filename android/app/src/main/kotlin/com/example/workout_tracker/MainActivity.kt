package com.example.workout_tracker

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

private const val NOTIFICATION_REQUEST = 7201
private const val HEALTH_REQUEST = 7202
private const val GOOGLE_REQUEST = 7203

class MainActivity : FlutterActivity() {
    private var live: LiveBridge? = null
    private var permission: MethodChannel.Result? = null
    private var health: HealthBridge? = null
    private var secrets: SecretBridge? = null
    private var google: GoogleBridge? = null
    private var signIn: SignInBridge? = null
    private var startScreen: StartScreen? = null
    private var onHealthAnswer: (() -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        live = LiveBridge(flutterEngine.dartExecutor.binaryMessenger, applicationContext, ::askPermission)
        health = HealthBridge(flutterEngine.dartExecutor.binaryMessenger, this, ::askHealth)
        secrets = SecretBridge(flutterEngine.dartExecutor.binaryMessenger, applicationContext)
        google = GoogleBridge(flutterEngine.dartExecutor.binaryMessenger, this, GOOGLE_REQUEST)
        signIn = SignInBridge(flutterEngine.dartExecutor.binaryMessenger, this)
        startScreen = StartScreen(flutterEngine.dartExecutor.binaryMessenger, applicationContext)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        live?.close()
        live = null
        health?.close()
        health = null
        secrets?.close()
        secrets = null
        google?.close()
        google = null
        signIn?.close()
        signIn = null
        startScreen?.close()
        startScreen = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Turning the phone or coming back from the recents repeats the intent.
        if (savedInstanceState == null) follow(intent)
    }

    override fun onPause() {
        super.onPause()
        signIn?.paused()
    }

    override fun onResume() {
        super.onResume()
        signIn?.resumed()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        follow(intent)
    }

    private fun follow(intent: Intent) {
        if (intent.action != OPEN_LIVE_TARGET) return
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        intent.data?.schemeSpecificPart?.let { live?.opened(it) }
    }

    @Deprecated("The activity of Flutter has nothing newer")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == GOOGLE_REQUEST) google?.answered(data)
    }

    private fun askPermission(result: MethodChannel.Result) {
        val name = Manifest.permission.POST_NOTIFICATIONS
        if (checkSelfPermission(name) == PackageManager.PERMISSION_GRANTED) return result.success(true)
        permission?.success(false)
        permission = result
        requestPermissions(arrayOf(name), NOTIFICATION_REQUEST)
    }

    private fun askHealth(permissions: Array<String>, answer: () -> Unit) {
        onHealthAnswer?.invoke()
        onHealthAnswer = answer
        requestPermissions(permissions, HEALTH_REQUEST)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == HEALTH_REQUEST) {
            onHealthAnswer?.invoke()
            onHealthAnswer = null
        }
        if (requestCode != NOTIFICATION_REQUEST) return
        val isGranted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        permission?.success(isGranted)
        permission = null
        if (isGranted) LiveService.update(this)
    }

    companion object {
        const val OPEN_LIVE_TARGET = "com.example.workout_tracker.OPEN_LIVE_TARGET"
    }
}
