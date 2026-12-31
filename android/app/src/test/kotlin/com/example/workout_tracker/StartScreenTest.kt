package com.example.workout_tracker

import android.app.UiModeManager
import org.junit.Assert.assertEquals
import org.junit.Test

/** The names are those of lib/domain/appearance.dart. */
class StartScreenTest {
    @Test
    fun `an unknown look follows the phone`() {
        assertEquals(UiModeManager.MODE_NIGHT_NO, nightModeOf("light"))
        assertEquals(UiModeManager.MODE_NIGHT_YES, nightModeOf("dark"))
        for (name in listOf("automatic", "sepia", null)) {
            assertEquals(UiModeManager.MODE_NIGHT_AUTO, nightModeOf(name))
        }
    }
}
