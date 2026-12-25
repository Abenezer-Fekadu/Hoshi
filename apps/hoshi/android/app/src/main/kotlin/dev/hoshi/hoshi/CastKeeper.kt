package dev.hoshi.hoshi

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** The other side is `CastKeeper` in `tv.dart`. */
class CastKeeper(private val context: Context) {
    /** Without it, Android does not pass on what televisions answer. */
    private var search: WifiManager.MulticastLock? = null

    fun listen(messenger: BinaryMessenger) {
        MethodChannel(messenger, "hoshi/cast").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "search" -> search(call.arguments == true)
                    "keep" -> keep(
                        Intent(context, CastService::class.java)
                            .putExtra("tv", call.argument<String>("tv"))
                            .putExtra("title", call.argument<String>("title")),
                    )
                    "release" -> context.stopService(Intent(context, CastService::class.java))
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(null)
            } catch (e: Exception) {
                result.error("cast", e.message, null)
            }
        }
    }

    /** From the background, Android refuses to start it, but not to update it. */
    private fun keep(intent: Intent) {
        if (CastService.isRunning) {
            context.startService(intent)
        } else {
            ContextCompat.startForegroundService(context, intent)
        }
    }

    private fun search(on: Boolean) {
        search?.takeIf { it.isHeld }?.release()
        search = null
        if (!on) return
        val wifi = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
        search = wifi.createMulticastLock("hoshi:cast").apply {
            setReferenceCounted(false)
            acquire()
        }
    }
}

/**
 * Keeps the app going while it passes a video on to a television. Android
 * would stop it soon after another app is opened.
 */
class CastService : Service() {
    private var wake: PowerManager.WakeLock? = null
    private var wifi: WifiManager.WifiLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE
        } else {
            0
        }
        ServiceCompat.startForeground(
            this,
            NOTIFICATION,
            notification(intent?.getStringExtra("tv").orEmpty(), intent?.getStringExtra("title").orEmpty()),
            type,
        )
        isRunning = true
        if (wake == null) hold()
        return START_NOT_STICKY
    }

    private fun hold() {
        val power = getSystemService(Context.POWER_SERVICE) as PowerManager
        wake = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "hoshi:cast").apply {
            setReferenceCounted(false)
            // Longer than any film. It ends with the service.
            acquire(6 * 60 * 60 * 1000L)
        }
        val manager = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
        @Suppress("DEPRECATION")
        wifi = manager.createWifiLock(WifiManager.WIFI_MODE_FULL_HIGH_PERF, "hoshi:cast").apply {
            setReferenceCounted(false)
            acquire()
        }
    }

    private fun notification(tv: String, title: String): Notification {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL, "Playing on a TV", NotificationManager.IMPORTANCE_LOW),
            )
        }
        val open = PendingIntent.getActivity(
            this,
            0,
            packageManager.getLaunchIntentForPackage(packageName),
            PendingIntent.FLAG_IMMUTABLE,
        )
        return NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("Playing on $tv")
            .setContentText(title)
            .setContentIntent(open)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .build()
    }

    /** Nothing is left to pass the video on. */
    override fun onTaskRemoved(rootIntent: Intent?) = stopSelf()

    override fun onDestroy() {
        isRunning = false
        wake?.takeIf { it.isHeld }?.release()
        wifi?.takeIf { it.isHeld }?.release()
        super.onDestroy()
    }

    companion object {
        var isRunning = false
            private set

        private const val CHANNEL = "cast"
        private const val NOTIFICATION = 7300
    }
}
