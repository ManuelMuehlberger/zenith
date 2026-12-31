package com.example.workout_tracker

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.KeyStore
import java.util.concurrent.Executors
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey

private const val KEYSTORE = "AndroidKeyStore"
private const val ALIAS = "zenith.secrets"

/**
 * The other end of lib/services/secret_store.dart. The file is where no backup looks, and the key to it never leaves
 * the keystore of the phone. Both go with the app.
 */
class SecretBridge(messenger: BinaryMessenger, context: Context) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "zenith/secrets")
    private val secrets = SecretFile(File(context.noBackupFilesDir, "secrets"), ::key)

    // The keystore can take a while. One after the other, as both read and write one file.
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    init {
        channel.setMethodCallHandler(this)
    }

    fun close() {
        channel.setMethodCallHandler(null)
        worker.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "clear") return clear(result)
        val name = call.argument<String>("name") ?: return result.notImplemented()
        val value = call.argument<String>("value")
        when (call.method) {
            "read" -> run(result) { secrets.read(name) }
            "write" -> run(result) {
                secrets.write(name, value)
                null
            }
            else -> result.notImplemented()
        }
    }

    /** A key that the keystore can no longer use is made anew with the next text. */
    private fun clear(result: MethodChannel.Result) = run(result) {
        secrets.clear()
        KeyStore.getInstance(KEYSTORE).apply { load(null) }.deleteEntry(ALIAS)
        null
    }

    private fun run(result: MethodChannel.Result, work: () -> String?) = worker.execute {
        val answer = runCatching(work)
        main.post {
            // Only the kind of the error, as it gets into the log.
            answer.fold(result::success) { result.error("secrets", it.javaClass.simpleName, null) }
        }
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val purposes = KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        val spec = KeyGenParameterSpec.Builder(ALIAS, purposes)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE).apply { init(spec) }.generateKey()
    }
}
