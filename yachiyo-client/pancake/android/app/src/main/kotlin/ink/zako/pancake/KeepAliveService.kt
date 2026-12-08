package ink.zako.pancake

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat

class KeepAliveService : Service() {
    companion object {
        private const val CHANNEL_ID = "pancake_keep_alive"
        private const val NOTIFICATION_ID = -1 // Message notifications use nonnegative IDs.
        private var requested = false
        private var running: KeepAliveService? = null

        fun start(context: Context) {
            if (requested) return
            val intent = Intent(context, KeepAliveService::class.java)
            val component = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
            check(component != null) { "Android declined to start Pancake's keep-alive service." }
            requested = true
        }

        fun stop() {
            requested = false
            // A pending service start must call startForeground before it can stop.
            running?.stopSelf()
            running = null
        }
    }

    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?) = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        running = this
        val notification = buildNotification()
        try {
            ServiceCompat.startForeground(
                this,
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_REMOTE_MESSAGING,
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                check(foregroundServiceType == ServiceInfo.FOREGROUND_SERVICE_TYPE_REMOTE_MESSAGING) {
                    "Android declined to promote Pancake's keep-alive service."
                }
            }
        } catch (error: RuntimeException) {
            Log.w("PancakeKeepAlive", "Could not start the foreground service", error)
            stop()
            return START_NOT_STICKY
        }

        if (!requested) {
            stop()
        } else if (wakeLock == null) {
            val powerManager = getSystemService(PowerManager::class.java)
            wakeLock = powerManager.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Pancake:keep_alive")
            wakeLock?.acquire()
        }
        return START_NOT_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        stop()
    }

    override fun onDestroy() {
        wakeLock?.release()
        if (running === this) {
            running = null
            requested = false
        }
        super.onDestroy()
    }

    private fun buildNotification(): Notification {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL_ID, "Pancake background connection", NotificationManager.IMPORTANCE_LOW),
            )
        }

        val openApp = Intent(this, MainActivity::class.java)
            .setAction(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val pendingIntent = PendingIntent.getActivity(this, 0, openApp, PendingIntent.FLAG_IMMUTABLE)
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_notify_chat)
            .setContentTitle("Pancake")
            .setContentText("Keeping the runtime connection active")
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setSilent(true)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .build()
    }
}
