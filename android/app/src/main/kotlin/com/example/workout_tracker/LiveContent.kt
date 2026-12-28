package com.example.workout_tracker

import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/** The wire format of the card, see lib/domain/live_card.dart. */
private const val VERSION = 1

class LiveButton(json: JSONObject) {
    val action: String = json.getString("do")
    val label: String = json.getString("label")
    val look: String = json.getString("look")
}

/** The words of one state of a step. */
class LiveFace(json: JSONObject) {
    val text: String = json.getString("text")
    val lead: String = json.getString("lead")

    /** The large words where no time stands. */
    val big: String? = json.text("big")

    /** Beside the cardio clock. */
    val beside: String? = if (json.has("beside")) json.text("beside") else null
    val hasBar = json.optBoolean("bar")
    val chip: String? = json.text("chip")
    val buttons = json.getJSONArray("buttons").objects().map(::LiveButton)
}

/** One open set, or the end of the workout. */
class LiveStep(json: JSONObject) {
    val kind: String = json.getString("kind")
    val title: String = json.getString("title")
    val exercise: String = json.getString("exercise")
    val set: String = json.getString("set")
    val reps = json.getInt("reps")
    val kg = json.getDouble("kg")
    val seconds = json.getLong("seconds")
    val level = json.getInt("level")
    val rest = json.getLong("rest")
    val clock = Clock.of(json.optJSONArray("clock"))
    val done = json.getInt("done")
    private val faces = json.getJSONObject("faces").let { all ->
        all.keys().asSequence().associateWith { LiveFace(all.getJSONObject(it)) }
    }
    private val work = faces["work"] ?: throw JSONException("No face for work")

    /**
     * The app writes a face for every mode that a step can have. One that is
     * missing all the same must not end the app.
     */
    fun face(mode: String) = faces[mode] ?: work
}

/** The notification for a workout in which nothing happens, see lib/domain/still_on.dart. */
class LiveRemind(json: JSONObject) {
    val title: String = json.getString("title")

    /** With "{time}" where the time of the last set goes. */
    val logged: String = json.getString("logged")
    val none: String = json.getString("none")
    val last: Long? = if (json.isNull("last")) null else json.getLong("last")
    val kept: Long? = if (json.isNull("kept")) null else json.getLong("kept")
    val quiet = json.getLong("quiet")
    val cardio = json.getLong("cardio")
}

/** The card that the app wrote. */
class LiveContent private constructor(json: JSONObject) {
    val workout: String = json.getString("workout")
    val applied = json.getInt("applied")

    /** The number of sets of each exercise. */
    val sets = json.getJSONArray("sets").let { List(it.length(), it::getInt) }
    val rest = Rest.of(json.optJSONArray("rest"))
    val steps = json.getJSONArray("steps").objects().map(::LiveStep)
    val cover = json.text("cover")
    val startedAt = json.getLong("startedAt")

    /** Null on a card of the version before. */
    val remind = json.optJSONObject("remind")?.let(::LiveRemind)
    val vibrates = json.getBoolean("vibrate")

    /** Missing on a card of the version before. */
    val sounds = json.optBoolean("sound")

    init {
        // A last step that stays when all sets are logged.
        val isWhole = steps.lastOrNull()?.set == "" && steps.dropLast(1).none { it.set.isEmpty() }
        if (!isWhole) throw JSONException("Not the steps of a workout")
    }

    companion object {
        /** Null if another version of the app wrote it. */
        fun read(json: JSONObject): LiveContent? = try {
            if (json.optInt("v") == VERSION) LiveContent(json) else null
        } catch (_: JSONException) {
            null
        }
    }
}

fun JSONArray.objects(): List<JSONObject> = List(length(), ::getJSONObject)

/** Unlike optString null for null. */
fun JSONObject.text(name: String): String? = if (isNull(name)) null else getString(name)
