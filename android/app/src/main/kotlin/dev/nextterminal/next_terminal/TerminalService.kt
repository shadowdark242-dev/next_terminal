package dev.nextterminal.next_terminal

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.net.wifi.WifiManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/**
 * Foreground service that keeps the app (and its terminal sessions) alive in
 * the background and shows the "N sessions" notification with Exit and
 * wake lock buttons, like Termux's TermuxService.
 */
class TerminalService : Service() {
    private var sessions = 0
    private var wakeLock: PowerManager.WakeLock? = null
    private var wifiLock: WifiManager.WifiLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_UPDATE -> sessions = intent.getIntExtra(EXTRA_COUNT, sessions)
            ACTION_EXIT -> {
                AppChannel.requestExit()
                return START_NOT_STICKY
            }
            ACTION_WAKE_LOCK -> acquireWakeLock()
            ACTION_WAKE_UNLOCK -> releaseWakeLock()
        }
        try {
            startForeground(NOTIFICATION_ID, buildNotification())
            running = true
            lastError = null
        } catch (e: Exception) {
            lastError = e.toString()
            stopSelf()
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        running = false
        releaseWakeLock()
        super.onDestroy()
    }

    private fun acquireWakeLock() {
        if (wakeLock == null) {
            val power = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = power.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "NextTerminal::sessions",
            ).apply { acquire() }
        }
        if (wifiLock == null) {
            val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
            @Suppress("DEPRECATION")
            wifiLock = wifi.createWifiLock(
                WifiManager.WIFI_MODE_FULL_HIGH_PERF,
                "NextTerminal::sessions",
            ).apply { acquire() }
        }
    }

    private fun releaseWakeLock() {
        wakeLock?.takeIf { it.isHeld }?.release()
        wakeLock = null
        wifiLock?.takeIf { it.isHeld }?.release()
        wifiLock = null
    }

    private fun buildNotification(): Notification {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Terminal sessions",
                    NotificationManager.IMPORTANCE_LOW,
                ).apply {
                    description = "Shown while terminal sessions are running"
                    setShowBadge(false)
                },
            )
        }

        val immutable =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK),
            immutable or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        fun action(action: String, requestCode: Int) = PendingIntent.getService(
            this,
            requestCode,
            Intent(this, TerminalService::class.java).setAction(action),
            immutable or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        val locked = wakeLock != null
        val text = buildString {
            append(if (sessions == 1) "1 session" else "$sessions sessions")
            if (locked) append(" (wake lock held)")
        }

        @Suppress("DEPRECATION")
        val builder =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(this, CHANNEL_ID)
            } else {
                Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
            }
        @Suppress("DEPRECATION")
        return builder
            .setSmallIcon(R.drawable.ic_stat_terminal)
            .setContentTitle("Next Terminal")
            .setContentText(text)
            .setContentIntent(open)
            .setOngoing(true)
            .setShowWhen(false)
            .addAction(Notification.Action.Builder(null, "Exit", action(ACTION_EXIT, 1)).build())
            .addAction(
                if (locked) {
                    Notification.Action.Builder(null, "Release wakelock", action(ACTION_WAKE_UNLOCK, 2)).build()
                } else {
                    Notification.Action.Builder(null, "Acquire wakelock", action(ACTION_WAKE_LOCK, 3)).build()
                },
            )
            .build()
    }

    companion object {
        private const val CHANNEL_ID = "sessions"
        private const val NOTIFICATION_ID = 1337
        private const val ACTION_UPDATE = "dev.nextterminal.UPDATE"
        private const val ACTION_EXIT = "dev.nextterminal.EXIT"
        private const val ACTION_WAKE_LOCK = "dev.nextterminal.WAKE_LOCK"
        private const val ACTION_WAKE_UNLOCK = "dev.nextterminal.WAKE_UNLOCK"
        private const val EXTRA_COUNT = "count"

        @Volatile var running = false
        @Volatile var lastError: String? = null

        fun update(context: Context, count: Int) {
            if (count <= 0) {
                stop(context)
                return
            }
            val intent = Intent(context, TerminalService::class.java)
                .setAction(ACTION_UPDATE)
                .putExtra(EXTRA_COUNT, count)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, TerminalService::class.java))
        }
    }
}
