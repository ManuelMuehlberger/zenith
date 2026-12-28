package com.example.workout_tracker

import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.ZoneId

/**
 * For so long after a tap no other one counts, except after "+30 s": a double
 * tap must not reach the button that took the place.
 */
private const val QUIET_MILLIS = 500L

private const val EXTENSION_MILLIS = 30_000L

class Rest(val start: Long, val end: Long) {
    companion object {
        fun of(json: JSONArray?) = json?.let { Rest(it.getLong(0), it.getLong(1)) }
    }
}

/** [since] is null while the clock is paused. */
class Clock(val elapsed: Long, val since: Long?) {
    fun at(now: Long) = elapsed + if (since == null) 0 else now - since

    /** The clock of the device can move back. */
    fun pausedAt(now: Long) = if (since == null) this else Clock(elapsed + maxOf(0, now - since), null)

    companion object {
        fun of(json: JSONArray?) =
            json?.let { Clock(it.getLong(0), if (it.isNull(1)) null else it.getLong(1)) }
    }
}

/** When to ask whether the workout still goes on, and in what words. */
class Reminder(val at: Long, val last: Long?, private val words: LiveRemind) {
    val title get() = words.title

    fun text(zone: ZoneId): String {
        val time = last?.let { Instant.ofEpochMilli(it).atZone(zone) } ?: return words.none
        return words.logged.replace("{time}", "%02d:%02d".format(null, time.hour, time.minute))
    }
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
) {
    /**
     * Null if another version of the app wrote the card. Right after an update
     * only the taps count, until the app writes a new one.
     */
    private val content = LiveContent.read(card)
    val isReadable = content != null

    /** The steps that are left, with the rest and the clock that count for the first one. */
    private val steps: List<LiveStep>
    val rest: Rest?
    val clock: Clock?
    val reminder: Reminder?

    init {
        val left = content?.steps.orEmpty().toMutableList()
        var rest = content?.rest
        val clocks = left.associateTo(mutableMapOf()) { it.set to it.clock }
        var last = content?.remind?.last
        for (tap in taps) {
            val set = tap.getString("set")
            val at = left.indexOfFirst { it.set == set }
            if (at < 0) continue
            val time = tap.getLong("at")
            // Else the app went on since, and its rest counts.
            if (at == 0 || rest == null || rest.start <= time) rest = Rest.of(tap.optJSONArray("rest"))
            when (tap.getString("do")) {
                "log", "done" -> {
                    left.removeAt(at)
                    last = maxOf(last ?: time, time)
                }
                "pause" -> clocks[set] = Clock.of(tap.optJSONArray("clock"))
                "start" -> if (clocks[set]?.since == null) {
                    clocks.replaceAll { _, clock -> clock?.pausedAt(time) }
                    clocks[set] = Clock.of(tap.optJSONArray("clock"))
                }
            }
        }
        val up = left.firstOrNull()
        steps = left
        clock = if (up?.kind == "cardio") clocks[up.set] else null
        this.rest = rest?.takeIf { up?.kind != "done" && up?.kind != "empty" && clock?.since == null }
        reminder = content?.remind?.let { remind ->
            // Like quietSince in lib/domain/still_on.dart.
            val running = left.mapNotNull { clocks[it.set]?.since }.maxOrNull()
            val since = listOfNotNull(last ?: content.startedAt, running?.plus(remind.cardio), remind.kept).max()
            Reminder(since + remind.quiet, last, remind)
        }
    }

    /** These may only be asked for if [isReadable]. */
    val step get() = steps.first()
    val sets get() = content!!.sets
    val cover get() = content!!.cover
    val vibrates get() = content!!.vibrates
    val sounds get() = content!!.sounds

    fun mode(now: Long) = when {
        step.kind == "done" || step.kind == "empty" -> "work"
        clock?.since != null -> "run"
        rest != null -> if (now < rest.end) "rest" else "over"
        clock != null && clock.elapsed > 0 -> "pause"
        else -> "work"
    }

    fun face(now: Long) = step.face(mode(now))

    /** The end of a rest that is over and was not announced. */
    fun unannounced(now: Long) = rest?.end?.takeIf { mode(now) == "over" && it > announced }

    /**
     * The card of the app, with the taps on top that it does not know yet. One
     * that cannot be read changes nothing.
     */
    fun with(next: JSONObject): LiveState {
        val content = LiveContent.read(next) ?: return this
        return copy(
            card = next,
            taps = taps.filter {
                it.getString("workout") == content.workout && it.getInt("n") > content.applied
            },
        )
    }

    /**
     * A tap on [button] of a card that shows [set]. Null if it does not count:
     * the card was behind, or it hit what a tap just before had put there.
     */
    fun tap(button: String, set: String, now: Long): LiveState? {
        if (content == null || set.isEmpty() || set != step.set) return null
        if (now in quietUntil - QUIET_MILLIS until quietUntil) return null

        var seconds = step.seconds
        var nextRest: Rest? = null
        var nextClock = clock
        when (button) {
            "log" -> {
                nextRest = step.rest.takeIf { it > 0 }?.let { Rest(now, now + it * 1000) }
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
        val number = maxOf(content.applied, taps.lastOrNull()?.getInt("n") ?: 0) + 1
        val tap = JSONObject()
            .put("n", number)
            .put("workout", content.workout)
            .put("do", button)
            .put("exercise", step.exercise)
            .put("set", set)
            .put("reps", step.reps)
            .put("kg", step.kg)
            .put("seconds", seconds)
            .put("level", step.level)
            .put("at", now)
            .put("rest", nextRest?.let { JSONArray(listOf(it.start, it.end)) } ?: JSONObject.NULL)
            .put(
                "clock",
                nextClock?.let { JSONArray(listOf(it.elapsed, it.since ?: JSONObject.NULL)) } ?: JSONObject.NULL,
            )
        return copy(taps = taps + tap, quietUntil = if (button == "extend") 0 else now + QUIET_MILLIS)
    }

    fun announced(end: Long) = copy(announced = end)

    private fun copy(
        card: JSONObject = this.card,
        taps: List<JSONObject> = this.taps,
        quietUntil: Long = this.quietUntil,
        announced: Long = this.announced,
    ) = LiveState(card, taps, quietUntil, announced)

    /** What [read] takes. */
    fun write(): String = JSONObject()
        .put("card", card)
        .put("taps", JSONArray(taps))
        .put("quietUntil", quietUntil)
        .put("announced", announced)
        .toString()

    companion object {
        fun of(card: JSONObject) = LiveState(card, emptyList(), 0, 0)

        fun read(json: String): LiveState = JSONObject(json).let {
            LiveState(
                it.getJSONObject("card"),
                it.getJSONArray("taps").objects(),
                it.getLong("quietUntil"),
                it.getLong("announced"),
            )
        }
    }
}
