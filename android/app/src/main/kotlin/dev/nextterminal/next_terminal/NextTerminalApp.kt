package dev.nextterminal.next_terminal

import android.app.Application
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor

/**
 * Owns the Flutter engine for the whole process, so the terminal sessions
 * (which live in Dart) survive when the activity is closed or recreated.
 * TerminalService keeps the process alive while sessions exist, the same
 * way Termux keeps its sessions in a service.
 */
class NextTerminalApp : Application() {
    override fun onCreate() {
        super.onCreate()
        val engine = FlutterEngine(this)
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint.createDefault(),
        )
        FlutterEngineCache.getInstance().put(ENGINE_ID, engine)
        AppChannel.attach(this, engine)
    }

    companion object {
        const val ENGINE_ID = "main"
    }
}
