package com.example.workout_tracker

import com.google.android.gms.common.api.CommonStatusCodes
import org.junit.Assert.assertEquals
import org.junit.Test

class GoogleBridgeTest {
    @Test
    fun onlyWhatAPersonCanChangeStopsTheBackup() {
        // Named like PlaceProblem in Dart.
        assertEquals("offline", googleProblem(CommonStatusCodes.NETWORK_ERROR))
        assertEquals("offline", googleProblem(CommonStatusCodes.TIMEOUT))
        assertEquals("refused", googleProblem(CommonStatusCodes.SIGN_IN_REQUIRED))
        assertEquals("refused", googleProblem(CommonStatusCodes.INVALID_ACCOUNT))
        assertEquals("unsupported", googleProblem(CommonStatusCodes.DEVELOPER_ERROR))
        assertEquals("strange", googleProblem(CommonStatusCodes.ERROR))
        assertEquals("strange", googleProblem(null))
    }
}
