package com.example.workout_tracker

import org.json.JSONArray
import org.json.JSONObject

/** The wire format of the card, see lib/domain/live_card.dart. */
private const val VERSION = 1

/**
 * For so long after a tap no other one counts, except after "+30 s": a double
 * tap must not reach the button that took the place.
 */
private const val QUIET_MILLIS = 500L

private const val EXTENSION_MILLIS = 30_000L

class Rest(val start: Long, val end: Long)

/** [since] is null while the clock is paused. */
class Clock(val elapsed: Long, val since: Long?) {
    fun at(now: Long) = elapsed + if (since == null) 0 else now - since
}

/**
 * What the phone keeps of the running workout: the card that the app wrote, and
 * the taps that the app has not stored yet. Everything is decided by the app;
 * this only leads from one step to the next one. LiveState.swift and
 * test/helpers/fake_phone.dart follow the same rules, and
 * test/fixtures/live_taps.json holds all three to them.
 */
class LiveState private constructor(
    private val card: JSONObject,
    val taps: List<JSONObject>,
    private val quietUntil: Long,
    /** The end of the last rest that was announced. */
    val announced: Long,
    /** Swiped away. It stays away until the app is opened again. */
    val isDismissed: Boolean,
) {
    /**
     * Whether this version of the app wrote the card. Else, right after an
     * update, only the taps count, until the app writes a new one.
     */
    val isReadable = card.optInt("v") == VERSION

    /** The steps that are left, with the rest and the clock of the first one. */
    val steps: List<JSONObject>
    val rest: Rest?
    val clock: Clock?

    init {
        val left = if (isReadable) card.getJSONArray("steps").objects().toMutableList() else mutableListOf()
        var rest = card.optJSONArray("rest")
        var clock = card.optJSONArray("clock")
        for (tap in taps) {
            val at = left.indexOfFirst { it.getString("set") == tap.getString("set") }
            if (at < 0) continue
            rest = tap.optJSONArray("rest")
            clock = tap.optJSONArray("clock")
            if (tap.getString("do") in setOf("log", "done")) {
                left.removeAt(at)
                val next = left.first()
                val elapsed = next.getLong("elapsed")
                clock = if (next.getString("kind") == "cardio" && elapsed > 0) {
                    JSONArray(listOf(elapsed, JSONObject.NULL))
                } else {
                    null
                }
            }
        }
        steps = left
        this.rest = rest?.let { Rest(it.getLong(0), it.getLong(1)) }
        this.clock = clock?.let { Clock(it.getLong(0), if (it.isNull(1)) null else it.getLong(1)) }
    }

    val step get() = steps.first()
    val kind: String get() = step.getString("kind")

    /** The number of sets of each exercise. */
    val sets get() = card.getJSONArray("sets").let { all -> List(all.length(), all::getInt) }
    val cover get() = card.text("cover")
    val vibrates get() = card.getBoolean("vibrate")

    fun mode(now: Long) = when {
        kind == "done" || kind == "empty" -> "work"
        clock?.since != null -> "run"
        rest != null -> if (now < rest.end) "rest" else "over"
        clock != null && clock.elapsed > 0 -> "pause"
        else -> "work"
    }

    fun face(now: Long): JSONObject = step.getJSONObject("faces").getJSONObject(mode(now))

    /** The card of the app, with the taps on top that it does not know yet. */
    fun with(next: JSONObject) = copy(
        card = next,
        taps = taps.filter {
            it.getString("workout") == next.getString("workout") &&
                it.getInt("n") > next.getInt("applied")
        },
    )

    /**
     * A tap on [button] of a card that shows [set]. Null if it does not count:
     * the card was behind, or it hit what a tap just before had put there.
     */
    fun tap(button: String, set: String, now: Long): LiveState? {
        if (set.isEmpty() || set != step.getString("set")) return null
        if (now in quietUntil - QUIET_MILLIS until quietUntil) return null

        var seconds = step.getLong("seconds")
        var nextRest: Rest? = null
        var nextClock = clock
        when (button) {
            "log" -> {
                nextRest = step.getLong("rest").takeIf { it > 0 }?.let { Rest(now, now + it * 1000) }
                nextClock = null
            }
            "done" -> {
                seconds = maxOf(1, (clock?.at(now) ?: 0) / 1000)
                nextClock = null
            }
            "extend" -> {
                val old = rest ?: return null
                nextRest = Rest(old.start, maxOf(old.end, now) + EXTENSION_MILLIS)
            }
            "skip" -> Unit
            "start" -> nextClock = Clock(clock?.elapsed ?: 0, now)
            "pause" -> nextClock = Clock(clock?.at(now) ?: 0, null)
            else -> return null
        }
        val number = maxOf(card.getInt("applied"), taps.lastOrNull()?.getInt("n") ?: 0) + 1
        val tap = JSONObject()
            .put("n", number)
            .put("workout", card.getString("workout"))
            .put("do", button)
            .put("exercise", step.getString("exercise"))
            .put("set", set)
            .put("reps", step.getInt("reps"))
            .put("kg", step.getDouble("kg"))
            .put("seconds", seconds)
            .put("level", step.getInt("level"))
            .put("at", now)
            .put("rest", nextRest?.let { JSONArray(listOf(it.start, it.end)) } ?: JSONObject.NULL)
            .put(
                "clock",
                nextClock?.let { JSONArray(listOf(it.elapsed, it.since ?: JSONObject.NULL)) } ?: JSONObject.NULL,
            )
        return copy(taps = taps + tap, quietUntil = if (button == "extend") 0 else now + QUIET_MILLIS)
    }

    fun announced(end: Long) = copy(announced = end)

    fun dismissed(isDismissed: Boolean) = copy(isDismissed = isDismissed)

    private fun copy(
        card: JSONObject = this.card,
        taps: List<JSONObject> = this.taps,
        quietUntil: Long = this.quietUntil,
        announced: Long = this.announced,
        isDismissed: Boolean = this.isDismissed,
    ) = LiveState(card, taps, quietUntil, announced, isDismissed)

    /** What [read] takes. */
    fun write(): String = JSONObject()
        .put("card", card)
        .put("taps", JSONArray(taps))
        .put("quietUntil", quietUntil)
        .put("announced", announced)
        .put("dismissed", isDismissed)
        .toString()

    companion object {
        fun of(card: JSONObject) = LiveState(card, emptyList(), 0, 0, false)

        fun read(json: String): LiveState = JSONObject(json).let {
            LiveState(
                it.getJSONObject("card"),
                it.getJSONArray("taps").objects(),
                it.getLong("quietUntil"),
                it.getLong("announced"),
                it.getBoolean("dismissed"),
            )
        }
    }
}

fun JSONArray.objects(): List<JSONObject> = List(length(), ::getJSONObject)

/** Unlike optString null for null. */
fun JSONObject.text(name: String): String? = if (isNull(name)) null else getString(name)
