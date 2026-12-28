package com.example.workout_tracker

import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.time.ZoneOffset

/** The fixture is written by test/domain/live_taps_test.dart. */
class LiveStateTest {
    /** Cards of the app, the taps on them, and what each tap leads to. */
    private val cases = JSONArray(File("../../test/fixtures/live_taps.json").readText()).objects()
    private val card = cases[0].getJSONObject("card")
    private val start = 1_780_000_000_000

    /** Every tap of a case, written and read in between like by a process that ends each time. */
    private fun played(
        case: JSONObject = cases[0],
        check: (LiveState, JSONObject, Boolean) -> Unit = { _, _, _ -> },
    ): LiveState {
        var state = LiveState.of(case.getJSONObject("card"))
        for (tap in case.getJSONArray("taps").objects()) {
            val next = state.tap(tap.getString("do"), tap.getString("set"), tap.getLong("at"))
            state = LiveState.read((next ?: state).write())
            check(state, tap, next != null)
        }
        return state
    }

    private fun check(name: String, state: LiveState, at: Long, then: JSONObject) {
        assertEquals(name, then.getString("mode"), state.mode(at))
        assertEquals(name, then.getString("step"), state.step.set)
        assertEquals(name, then.optJSONArray("rest")?.toString(), state.rest?.let { "[${it.start},${it.end}]" })
        assertEquals(name, then.optJSONArray("clock")?.toString(), state.clock?.let { "[${it.elapsed},${it.since}]" })
        assertEquals(name, then.optJSONArray("remind")?.toString(), state.reminder?.let { "[${it.at},${it.last}]" })
    }

    @Test
    fun `counts taps like the app`() {
        for (case in cases) {
            played(case) { state, tap, counts ->
                val name = "${case.getString("name")}: $tap"
                assertEquals(name, tap.getBoolean("counts"), counts)
                check(name, state, tap.getLong("at"), tap.getJSONObject("then"))
            }
        }
    }

    @Test
    fun `keeps what the app has to store`() {
        for (case in cases) {
            val expected = case.getJSONArray("queue").objects()
            val taps = played(case).taps

            assertEquals(expected.size, taps.size)
            for ((tap, wanted) in taps.zip(expected)) assertEquals(wanted.values(), tap.values())
        }
    }

    private fun JSONObject.values() = keys().asSequence().associateWith { key ->
        (get(key) as? Number)?.toDouble() ?: get(key).toString()
    }

    @Test
    fun `puts what the app has not stored on the next card`() {
        for (case in cases) {
            val next = case.getJSONObject("next")
            val state = played(case).with(next.getJSONObject("card"))

            assertEquals(next.getJSONArray("left").toString(), state.taps.map { it.getInt("n") }.joinToString(",", "[", "]"))
            check(case.getString("name"), state, next.getLong("at"), next.getJSONObject("then"))
        }
        assertTrue(played().with(changed { put("workout", "other") }).taps.isEmpty())
    }

    /** The first card with a mistake. */
    private fun changed(change: JSONObject.() -> Unit) = JSONObject(card.toString()).apply(change)

    private fun JSONObject.step(at: Int) = getJSONArray("steps").getJSONObject(at)

    @Test
    fun `ignores a card without what it needs`() {
        val broken = listOf(
            changed { put("steps", JSONArray()) },
            changed { getJSONArray("steps").apply { remove(length() - 1) } },
            changed { step(0).put("set", "") },
            changed { step(2).put("clock", JSONArray(listOf(JSONObject.NULL, 5))) },
            changed { step(0).getJSONObject("faces").remove("work") },
            changed { put("rest", JSONArray(listOf(1))) },
            changed { remove("sets") },
            changed { put("v", 2) },
        )
        for (next in broken) {
            assertFalse(LiveState.of(next).isReadable)
            assertNull(LiveState.of(next).tap("log", "bench-1", start))
            assertTrue(LiveState.of(card).with(next).isReadable)
        }
    }

    @Test
    fun `a step without the face of its mode shows the usual one`() {
        val next = changed { step(1).getJSONObject("faces").remove("rest") }

        val state = LiveState.of(next).tap("log", "bench-1", start)!!

        assertEquals("rest", state.mode(start))
        assertEquals(state.step.face("work"), state.face(start))
    }

    @Test
    fun `the end of a rest is announced once`() {
        val state = LiveState.of(card).tap("log", "bench-1", start)!!
        val end = start + 90_000

        assertNull(state.unannounced(end - 1))
        assertEquals(end, state.unannounced(end))
        assertNull(LiveState.read(state.announced(end).write()).unannounced(end + 5000))
        assertNull(state.tap("skip", "bench-2", end)!!.unannounced(end + 5000))
    }

    @Test
    fun `a rest that a running cardio clock replaced is not announced`() {
        val running = cases.first { it.getJSONObject("card").step(1).getString("set") == "bench-1" }

        val state = played(running) { state, tap, _ -> assertNull(state.unannounced(tap.getLong("at"))) }

        assertNull(state.unannounced(start + 3_600_000))
    }

    @Test
    fun `the reminder names the time of the last set`() {
        val none = LiveState.of(card).reminder!!
        val logged = LiveState.of(card).tap("log", "bench-1", start)!!.reminder!!

        assertEquals("Push day is still running", none.title)
        assertEquals("Nothing logged yet.", none.text(ZoneOffset.UTC))
        // The start is 20:26 UTC.
        assertEquals("Last set at 20:26. Finish it or keep going.", logged.text(ZoneOffset.UTC))
        assertEquals(start + 3_600_000, logged.at)
    }

    @Test
    fun `a card of the version before has no sound`() {
        assertFalse(LiveState.of(changed { remove("sound") }).sounds)
        assertTrue(LiveState.of(changed { put("sound", true) }).sounds)
    }

    @Test
    fun `a card of the version before has no reminder`() {
        assertNull(LiveState.of(changed { remove("remind") }).reminder)
    }

    @Test
    fun `the alarm is never late, and exact at the end`() {
        // How much later than asked Android may be.
        fun latest(asked: Long) = if (asked < 10_000) asked else asked * 7 / 4
        for (left in listOf(1L, 9_999, 10_000, 90_000, 600_000)) assertTrue(latest(untilAlarm(left)) <= left)
        assertEquals(9_999, untilAlarm(9_999))
        assertEquals(51_428, untilAlarm(90_000))
    }

    @Test
    fun `a clock that is set back does not block the buttons`() {
        val at = start
        val state = LiveState.of(card).tap("log", "bench-1", at)!!

        assertNull(state.tap("skip", "bench-2", at + 100))
        assertEquals("work", state.tap("skip", "bench-2", at - 3_600_000)!!.mode(at))
    }

    @Test
    fun `reads a file of a version that stored more`() {
        val old = JSONObject(played().write()).put("dismissed", true)

        val state = LiveState.read(old.toString())

        assertTrue(state.isReadable)
        assertEquals(played().taps.size, state.taps.size)
    }

    @Test
    fun `keeps the taps of a card that another version wrote`() {
        val old = JSONObject(played().write())
        old.getJSONObject("card").put("v", 0).remove("steps")

        val state = LiveState.read(old.toString())

        assertFalse(state.isReadable)
        assertEquals(played().taps.size, state.taps.size)
        assertTrue(state.with(card).isReadable)
    }
}
