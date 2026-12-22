package app.apnedoctors

import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        preferFastestRefreshRate()
    }

    override fun onResume() {
        super.onResume()
        preferFastestRefreshRate()
    }

    // Many 90 and 120 Hz Android phones run apps at 60 Hz unless the app asks. Ask for the fastest mode the screen
    // has at its current resolution, so scrolling and every move are as smooth as the phone allows. Battery saver and
    // the system can still lower it; this only says what we'd like.
    private fun preferFastestRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        val display = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        } ?: return
        val now = display.mode
        val fastest = display.supportedModes
            .filter { it.physicalWidth == now.physicalWidth && it.physicalHeight == now.physicalHeight }
            .maxByOrNull { it.refreshRate } ?: return
        val attributes = window.attributes
        if (attributes.preferredDisplayModeId != fastest.modeId) {
            attributes.preferredDisplayModeId = fastest.modeId
            window.attributes = attributes
        }
    }
}
