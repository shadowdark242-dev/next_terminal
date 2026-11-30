package dev.nextterminal.next_terminal

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

/** Shows the process-wide Flutter engine created by [NextTerminalApp]. */
class MainActivity : FlutterActivity() {
    override fun getCachedEngineId(): String = NextTerminalApp.ENGINE_ID

    // Closing the screen must not end the terminal sessions.
    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        AppChannel.setActivity(this)
    }

    override fun onResume() {
        super.onResume()
        AppChannel.setActivity(this)
    }

    override fun onDestroy() {
        AppChannel.setActivity(null)
        super.onDestroy()
    }
}
