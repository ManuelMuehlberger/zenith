package com.example.workout_tracker

import android.app.Activity
import android.app.AlertDialog
import android.os.Bundle

/** What Zenith does with the body weight. Health Connect opens it from its own pages. */
class HealthInfoActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        AlertDialog.Builder(this)
            .setTitle(R.string.health_title)
            .setMessage(R.string.health_text)
            .setPositiveButton(android.R.string.ok, null)
            .setOnDismissListener { finish() }
            .show()
    }
}
