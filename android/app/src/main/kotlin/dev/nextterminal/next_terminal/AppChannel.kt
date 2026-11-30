package dev.nextterminal.next_terminal

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

/** The "next_terminal/android" channel between Dart and Android. */
object AppChannel {
    private const val CHANNEL = "next_terminal/android"
    private const val STORAGE_REQUEST = 1

    private var channel: MethodChannel? = null
    private var activity = WeakReference<Activity>(null)

    fun setActivity(value: Activity?) {
        activity = WeakReference(value)
    }

    /** Asks Dart to close every session (notification "Exit" button). */
    fun requestExit() {
        channel?.invokeMethod("exitRequested", null)
    }

    fun attach(context: Context, engine: FlutterEngine) {
        val app = context.applicationContext
        val ch = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "hasStorageAccess" -> result.success(hasStorageAccess(app))
                "requestStorageAccess" -> {
                    requestStorageAccess(app)
                    result.success(null)
                }
                "nativeLibraryDir" -> result.success(app.applicationInfo.nativeLibraryDir)
                "externalStoragePath" ->
                    result.success(Environment.getExternalStorageDirectory().absolutePath)
                "openAppSettings" -> {
                    app.startActivity(
                        Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:${app.packageName}"),
                        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                    result.success(null)
                }
                "updateSessions" -> {
                    val count = call.argument<Int>("count") ?: 0
                    try {
                        TerminalService.update(app, count)
                        result.success(null)
                    } catch (e: Exception) {
                        TerminalService.lastError = e.toString()
                        result.error("service", e.toString(), null)
                    }
                }
                "serviceStatus" -> {
                    val manager = app.getSystemService(Context.NOTIFICATION_SERVICE)
                        as android.app.NotificationManager
                    result.success(
                        mapOf(
                            "running" to TerminalService.running,
                            "error" to TerminalService.lastError,
                            "notificationsEnabled" to
                                (Build.VERSION.SDK_INT < Build.VERSION_CODES.N ||
                                    manager.areNotificationsEnabled()),
                        ),
                    )
                }
                "moveToBack" -> {
                    activity.get()?.moveTaskToBack(true)
                    result.success(null)
                }
                "finish" -> {
                    TerminalService.stop(app)
                    activity.get()?.finishAndRemoveTask()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun hasStorageAccess(context: Context): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            context.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
                PackageManager.PERMISSION_GRANTED
        }

    private fun requestStorageAccess(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val intent = try {
                Intent(
                    Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                    Uri.parse("package:${context.packageName}"),
                )
            } catch (e: Exception) {
                Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION)
            }
            val current = activity.get()
            if (current != null) {
                current.startActivity(intent)
            } else {
                context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }
        } else {
            activity.get()?.requestPermissions(
                arrayOf(
                    Manifest.permission.READ_EXTERNAL_STORAGE,
                    Manifest.permission.WRITE_EXTERNAL_STORAGE,
                ),
                STORAGE_REQUEST,
            )
        }
    }
}
