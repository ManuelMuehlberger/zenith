package com.example.workout_tracker

import org.json.JSONException
import org.json.JSONObject
import java.io.File
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.util.Base64
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

private const val TAG_BITS = 128

/** A few short texts, each of them locked with [key]. The name of a text is bound to it. */
class SecretFile(private val file: File, private val key: () -> SecretKey) {
    /** Null if there is none, or if it can no longer be opened. */
    fun read(name: String): String? {
        val words = all().optString(name).split(' ')
        if (words.size != 2) return null
        val (nonce, locked) = words.map(Base64.getDecoder()::decode)
        val cipher = cipher()
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(TAG_BITS, nonce))
        cipher.updateAAD(name.toByteArray())
        return try {
            String(cipher.doFinal(locked))
        } catch (_: AEADBadTagException) {
            // The keystore was emptied, and made a new key since.
            null
        }
    }

    fun write(name: String, value: String?) {
        val all = all()
        if (value == null) {
            all.remove(name)
        } else {
            val cipher = cipher()
            // The cipher makes the nonce, the keystore takes none from outside.
            cipher.init(Cipher.ENCRYPT_MODE, key())
            cipher.updateAAD(name.toByteArray())
            val locked = cipher.doFinal(value.toByteArray())
            all.put(name, listOf(cipher.iv, locked).joinToString(" ", transform = Base64.getEncoder()::encodeToString))
        }
        // The old file is there until the new one is whole.
        val next = File(file.path + ".new")
        next.writeText(all.toString())
        Files.move(next.toPath(), file.toPath(), StandardCopyOption.ATOMIC_MOVE)
    }

    private fun cipher() = Cipher.getInstance("AES/GCM/NoPadding")

    private fun all(): JSONObject = try {
        if (file.exists()) JSONObject(file.readText()) else JSONObject()
    } catch (_: JSONException) {
        JSONObject()
    }
}
