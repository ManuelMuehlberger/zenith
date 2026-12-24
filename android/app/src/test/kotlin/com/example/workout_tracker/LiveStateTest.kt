package com.example.workout_tracker

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/** The fixture is written by test/domain/live_taps_test.dart. */
class LiveStateTest {
    private val fixture = JSONObject(File("../../test/fixtures/live_taps.json").readText())
    private val card = fixture.getJSONObject("card")

    /** Every tap of the fixture, written and read in between like by a process that ends each time. */
    private fun played(check: (LiveState, JSONObject, Boolean) -> Unit = { _, _, _ -> }): LiveState {
        var state = LiveState.of(card)
        for (tap in fixture.getJSONArray("taps").objects()) {
            val next = state.tap(tap.getString("do"), tap.getString("set"), tap.getLong("at"))
            state = LiveState.read((next ?: state).write())
            check(state, tap, next != null)
        }
        return state
    }

    @Test
    fun `counts taps like the app`() {
        played { state, tap, counts ->
            val then = tap.getJSONObject("then")
            val at = tap.toString()
            assertEquals(at, tap.getBoolean("counts"), counts)
            assertEquals(at, then.getString("mode"), state.mode(tap.getLong("at")))
            assertEquals(at, then.getString("step"), state.step.getString("set"))
            assertEquals(at, then.optJSONArray("rest")?.toString(), state.rest?.let { "[${it.start},${it.end}]" })
            assertEquals(at, then.optJSONArray("clock")?.toString(), state.clock?.let { "[${it.elapsed},${it.since}]" })
        }
    }

    @Test
    fun `keeps what the app has to store`() {
        val expected = fixture.getJSONArray("queue").objects()
        val taps = played().taps

        assertEquals(expected.size, taps.size)
        for ((tap, wanted) in taps.zip(expected)) assertEquals(wanted.values(), tap.values())
    }

    private fun JSONObject.values() = keys().asSequence().associateWith { key ->
        (get(key) as? Number)?.toDouble() ?: get(key).toString()
    }

    @Test
    fun `drops only what the app has stored`() {
        val next = JSONObject(card.toString()).put("applied", 9)

        val left = played().with(next).taps.map { it.getInt("n") }

        assertEquals(fixture.getJSONArray("left").toString(), left.joinToString(",", "[", "]"))
        assertTrue(played().with(next.put("workout", "other")).taps.isEmpty())
    }

    @Test
    fun `a clock that is set back does not block the buttons`() {
        val at = 1_780_000_000_000
        val state = LiveState.of(card).tap("log", "bench-1", at)!!

        assertNull(state.tap("skip", "bench-2", at + 100))
        assertEquals("work", state.tap("skip", "bench-2", at - 3_600_000)!!.mode(at))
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
