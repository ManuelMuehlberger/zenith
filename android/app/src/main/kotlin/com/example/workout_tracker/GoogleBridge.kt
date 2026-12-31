package com.example.workout_tracker

import android.accounts.Account
import android.app.Activity
import android.content.Intent
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.AuthorizationResult
import com.google.android.gms.auth.api.identity.ClearTokenRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.common.api.Scope
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

private const val GOOGLE = "com.google"

/**
 * The other end of lib/services/sync/phone_google.dart. The phone signs in and keeps what it needs for that, and knows
 * the app by its id and its signing key, so there is nothing secret here.
 *
 * https://developer.android.com/identity/authorization
 */
class GoogleBridge(messenger: BinaryMessenger, private val activity: Activity, private val request: Int) :
    MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "zenith/google")
    private val client = Identity.getAuthorizationClient(activity)
    private var asked: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(this)
    }

    fun close() {
        channel.setMethodCallHandler(null)
        asked?.success(null)
        asked = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val scope = Scope(call.argument<String>("scope") ?: return result.notImplemented())
        when (call.method) {
            "ask" -> ask(scope, result)
            "token" -> token(scope, call, result)
            else -> result.notImplemented()
        }
    }

    private fun ask(scope: Scope, result: MethodChannel.Result) {
        asked?.success(null)
        asked = result
        val wanted = AuthorizationRequest.builder()
            .setRequestedScopes(listOf(scope))
            .setPrompt(AuthorizationRequest.Prompt.SELECT_ACCOUNT)
            .build()
        client.authorize(wanted).addOnSuccessListener { answer ->
            val question = answer.pendingIntent
            if (!answer.hasResolution() || question == null) {
                finish { answer.accessToken }
            } else {
                runCatching {
                    activity.startIntentSenderForResult(question.intentSender, request, null, 0, 0, 0)
                }.onFailure { finish { throw it } }
            }
        }.addOnFailureListener { finish { throw it } }
    }

    /** What the person said. Nothing at all after going back. */
    fun answered(data: Intent?) = finish { data?.let { client.getAuthorizationResultFromIntent(it).accessToken } }

    private fun finish(token: () -> String?) {
        val result = asked ?: return
        asked = null
        runCatching(token).fold(result::success) {
            if ((it as? ApiException)?.statusCode == CommonStatusCodes.CANCELED) result.success(null) else fail(result, it)
        }
    }

    /** For exactly this account. Another one of the phone is never taken instead. */
    private fun token(scope: Scope, call: MethodCall, result: MethodChannel.Result) {
        val account = call.argument<String>("account")
        if (account.isNullOrEmpty()) return result.error("refused", null, null)
        val refused = call.argument<String>("refused")
        val wanted = AuthorizationRequest.builder()
            .setRequestedScopes(listOf(scope))
            .setAccount(Account(account, GOOGLE))
            .build()
        fun authorize() = client.authorize(wanted)
            .addOnSuccessListener { answer: AuthorizationResult ->
                if (answer.hasResolution()) result.error("refused", null, null) else result.success(answer.accessToken)
            }
            .addOnFailureListener { fail(result, it) }
        if (refused == null) {
            authorize()
        } else {
            // Else the phone gives out the same one again.
            client.clearToken(ClearTokenRequest.builder().setToken(refused).build()).addOnCompleteListener { authorize() }
        }
    }

    /** Named like PlaceProblem in Dart. No text, as errors get into the log. */
    private fun fail(result: MethodChannel.Result, error: Throwable) =
        result.error(googleProblem((error as? ApiException)?.statusCode), null, null)
}

internal fun googleProblem(status: Int?): String = when (status) {
    CommonStatusCodes.NETWORK_ERROR, CommonStatusCodes.TIMEOUT, CommonStatusCodes.INTERRUPTED,
    CommonStatusCodes.INTERNAL_ERROR, CommonStatusCodes.RECONNECTION_TIMED_OUT,
    -> "offline"
    CommonStatusCodes.SIGN_IN_REQUIRED, CommonStatusCodes.INVALID_ACCOUNT, CommonStatusCodes.RESOLUTION_REQUIRED,
    -> "refused"
    // No client with this id and key in the project, or no Google services on the phone.
    CommonStatusCodes.DEVELOPER_ERROR, CommonStatusCodes.API_NOT_CONNECTED -> "unsupported"
    else -> "strange"
}
