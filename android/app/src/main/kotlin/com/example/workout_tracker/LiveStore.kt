package com.example.workout_tracker

import android.content.Context
import android.util.AtomicFile
import android.util.Log
import org.json.JSONException
import org.json.JSONObject
import java.io.File
import java.io.IOException

/**
 * Keeps the [LiveState] in one file, which is replaced as a whole. A tap is in
 * the file before anything shows it. All calls come from the main thread.
 */
object LiveStore {
    private const val TAG = "LiveStore"

    private var state: LiveState? = null
    private var isRead = false

    /** What can be shown, null without a workout. */
    fun get(context: Context): LiveState? = stored(context)?.takeIf { it.isReadable }

    /** The taps that the app has not stored yet, as JSON. */
    fun taps(context: Context): List<String> = stored(context)?.taps.orEmpty().map { it.toString() }

    private fun stored(context: Context): LiveState? {
        if (!isRead) {
            state = read(context)
            isRead = true
        }
        return state
    }

    /** The card of the app, or null without a workout. */
    fun show(context: Context, json: String?) {
        if (json == null) {
            state = null
            isRead = true
            file(context).delete()
            covers(context).deleteRecursively()
            return
        }
        val card = JSONObject(json)
        set(context, stored(context)?.with(card) ?: LiveState.of(card))
    }

    /** False if it cannot be written: nothing has changed then. */
    fun change(context: Context, next: LiveState) = try {
        set(context, next)
        true
    } catch (error: IOException) {
        Log.e(TAG, "Failed to keep the card", error)
        false
    }

    private fun set(context: Context, next: LiveState) {
        val file = file(context)
        val out = file.startWrite()
        try {
            out.write(next.write().toByteArray())
            file.finishWrite(out)
        } catch (error: IOException) {
            file.failWrite(out)
            throw error
        }
        state = next
        isRead = true
    }

    private fun read(context: Context): LiveState? {
        val file = file(context)
        if (!file.baseFile.exists()) return null
        return try {
            LiveState.read(String(file.readFully()))
        } catch (error: IOException) {
            Log.e(TAG, "Failed to read the card", error)
            null
        } catch (error: JSONException) {
            Log.e(TAG, "Failed to read the card", error)
            null
        }
    }

    /** Only the last cover is kept. */
    fun keepCover(context: Context, key: String, png: ByteArray) {
        val folder = covers(context)
        folder.deleteRecursively()
        folder.mkdirs()
        File(folder, key).writeBytes(png)
    }

    fun cover(context: Context, key: String) = File(covers(context), key)

    private fun file(context: Context) = AtomicFile(File(context.noBackupFilesDir, "live.json"))

    private fun covers(context: Context) = File(context.noBackupFilesDir, "live_cover")
}
