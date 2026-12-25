package com.example.workout_tracker

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.health.connect.HealthConnectException
import android.health.connect.HealthConnectManager
import android.health.connect.HealthPermissions
import android.health.connect.InsertRecordsResponse
import android.health.connect.ReadRecordsRequestUsingFilters
import android.health.connect.ReadRecordsResponse
import android.health.connect.TimeInstantRangeFilter
import android.health.connect.changelog.ChangeLogTokenRequest
import android.health.connect.changelog.ChangeLogTokenResponse
import android.health.connect.changelog.ChangeLogsRequest
import android.health.connect.changelog.ChangeLogsResponse
import android.health.connect.datatypes.Metadata
import android.health.connect.datatypes.WeightRecord
import android.health.connect.datatypes.units.Mass
import android.os.OutcomeReceiver
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.Instant

private const val GRAMS = 1000.0
private const val PAGE = 1000

/** The front page, by the name that the library androidx.health.connect uses. */
private const val HEALTH_HOME = "android.health.connect.action.HEALTH_HOME_SETTINGS"

/** The other end of lib/services/health_bridge.dart: the body weights in Health Connect. */
class HealthBridge(
    messenger: BinaryMessenger,
    private val activity: Activity,
    private val ask: (Array<String>, () -> Unit) -> Unit,
) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "zenith/health")
    private val health = activity.getSystemService(HealthConnectManager::class.java)

    init {
        channel.setMethodCallHandler(this)
    }

    fun close() = channel.setMethodCallHandler(null)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val health = health ?: return if (call.method == "isAvailable") result.success(false) else result.notImplemented()
        when (call.method) {
            "isAvailable" -> result.success(true)
            "ask" -> ask(PERMISSIONS) { result.success(access(activity)) }
            "access" -> result.success(access(activity))
            "changes" -> HealthReading(health, activity, result).start(call.arguments())
            "write" -> write(health, call.arguments<List<Map<String, Any>>>().orEmpty(), result)
            "openSettings" -> result.success(openSettings())
            else -> result.notImplemented()
        }
    }

    /** A weight with the same id and a higher version takes the place of the one before. */
    private fun write(health: HealthConnectManager, entries: List<Map<String, Any>>, result: MethodChannel.Result) {
        val records = entries.map {
            val time = (it["time"] as Number).toLong()
            val metadata = Metadata.Builder()
                .setClientRecordId(it["ownId"] as String)
                .setClientRecordVersion(time)
                .setRecordingMethod(Metadata.RECORDING_METHOD_MANUAL_ENTRY)
                .build()
            val mass = Mass.fromGrams((it["kg"] as Number).toDouble() * GRAMS)
            WeightRecord.Builder(metadata, Instant.ofEpochMilli(time), mass).build()
        }
        writeFrom(health, records.chunked(PAGE).iterator(), result)
    }

    private fun writeFrom(
        health: HealthConnectManager,
        parts: Iterator<List<WeightRecord>>,
        result: MethodChannel.Result,
    ) {
        if (!parts.hasNext()) return result.success(null)
        health.insertRecords(
            parts.next(),
            activity.mainExecutor,
            Answer<InsertRecordsResponse>(result) { writeFrom(health, parts, result) },
        )
    }

    /** Only the system may open the permissions of an app right away. */
    private fun openSettings(): Boolean {
        return try {
            activity.startActivity(Intent(HEALTH_HOME))
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    companion object {
        /** The last one also lets it read what is older than 30 days. */
        val PERMISSIONS = arrayOf(
            HealthPermissions.READ_WEIGHT,
            HealthPermissions.WRITE_WEIGHT,
            HealthPermissions.READ_HEALTH_DATA_HISTORY,
        )

        fun access(context: Context) = mapOf(
            "read" to isGranted(context, HealthPermissions.READ_WEIGHT),
            "write" to isGranted(context, HealthPermissions.WRITE_WEIGHT),
        )

        private fun isGranted(context: Context, permission: String) =
            context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED
    }
}

/** Hands an answer of Health Connect on, or its error to the app. */
private class Answer<T>(
    private val result: MethodChannel.Result,
    private val onError: (() -> Unit)? = null,
    private val then: (T) -> Unit,
) : OutcomeReceiver<T, HealthConnectException> {
    override fun onResult(answer: T) = then(answer)

    override fun onError(error: HealthConnectException) =
        onError?.invoke() ?: result.error("health", "${error.errorCode}: ${error.message}", null)
}

/** Reads what is new since a token, or everything without one. */
private class HealthReading(
    private val health: HealthConnectManager,
    private val context: Context,
    private val result: MethodChannel.Result,
) {
    private val weights = mutableListOf<Map<String, Any?>>()
    private val gone = mutableListOf<String>()
    private var isAll = false

    fun start(token: String?) {
        if (token == null) readAll() else readChanges(token, isFirst = true)
    }

    /** The token comes first, so that nothing written meanwhile is missed. */
    private fun readAll() {
        isAll = true
        val request = ChangeLogTokenRequest.Builder().addRecordType(WeightRecord::class.java).build()
        health.getChangeLogToken(
            request,
            context.mainExecutor,
            Answer<ChangeLogTokenResponse>(result) { readPage(it.token, null) },
        )
    }

    private fun readPage(token: String, page: Long?) {
        val filter = TimeInstantRangeFilter.Builder().setStartTime(Instant.EPOCH).setEndTime(Instant.now()).build()
        val request = ReadRecordsRequestUsingFilters.Builder(WeightRecord::class.java)
            .setTimeRangeFilter(filter)
            .setPageSize(PAGE)
        // Ascending is part of the token, and cannot be set beside it.
        if (page == null) request.setAscending(true) else request.setPageToken(page)
        health.readRecords(
            request.build(),
            context.mainExecutor,
            Answer<ReadRecordsResponse<WeightRecord>>(result) {
                it.records.forEach(::add)
                if (it.nextPageToken == NO_PAGE) finish(token) else readPage(token, it.nextPageToken)
            },
        )
    }

    private fun readChanges(token: String, isFirst: Boolean) {
        health.getChangeLogs(
            ChangeLogsRequest.Builder(token).build(),
            context.mainExecutor,
            // A token ends after 30 days. Then everything is read again.
            Answer<ChangeLogsResponse>(result, if (isFirst) ::readAll else null) {
                val deleted = it.deletedLogs.map { log -> log.deletedRecordId }
                val records = it.upsertedRecords.filterIsInstance<WeightRecord>()
                // The later page counts: one can be deleted, or come back, between two.
                weights.removeAll { weight -> weight["id"] in deleted }
                gone.removeAll(records.map { record -> record.metadata.id })
                gone += deleted
                records.forEach(::add)
                if (it.hasMorePages()) readChanges(it.nextChangesToken, isFirst = false) else finish(it.nextChangesToken)
            },
        )
    }

    private fun add(record: WeightRecord) {
        val metadata = record.metadata
        // Other apps mark their weights too, so only the mark of Zenith counts.
        val isOwn = metadata.dataOrigin.packageName == context.packageName
        weights += mapOf(
            "id" to metadata.id,
            "kg" to record.weight.inGrams / GRAMS,
            "time" to record.time.toEpochMilli(),
            "ownId" to if (isOwn) metadata.clientRecordId else null,
        )
    }

    private fun finish(token: String) =
        result.success(mapOf("weights" to weights, "gone" to gone, "token" to token, "isAll" to isAll))

    private companion object {
        const val NO_PAGE = -1L
    }
}
